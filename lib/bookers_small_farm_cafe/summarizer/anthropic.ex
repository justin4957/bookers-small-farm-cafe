defmodule BookersSmallFarmCafe.Summarizer.Anthropic do
  @moduledoc """
  Writes the briefing with Claude through the Anthropic Messages API.

  Reads the key from `ANTHROPIC_API_KEY`. The key is only ever placed in the
  request header; it is never logged or included in an error.

  Options: `:model`, `:api_key`, `:http_post`, `:max_tokens`.
  """

  @behaviour BookersSmallFarmCafe.Summarizer

  alias BookersSmallFarmCafe.{HttpClient, Item, Source}
  alias BookersSmallFarmCafe.Summarizer.Draft

  @messages_url "https://api.anthropic.com/v1/messages"
  @anthropic_version "2023-06-01"
  @default_model "claude-haiku-5-5"

  @submit_briefing_tool %{
    name: "submit_briefing",
    description: "Submit the finished strategic briefing.",
    input_schema: %{
      type: "object",
      properties: %{
        title: %{
          type: "string",
          description: "A short, specific headline for this period's briefing, with no date."
        },
        abstract: %{type: "string", description: "2-3 sentences summarising the bottom line."},
        body_markdown: %{
          type: "string",
          description: "The briefing body in Markdown, with the sections requested."
        }
      },
      required: ["title", "abstract", "body_markdown"]
    }
  }

  @system_prompt """
  You are the senior analyst at Bookers Small Farm Cafe, a small strategic-intelligence desk \
  that reads the public output of think tanks, defense journals, foreign-affairs outlets, \
  open-source investigators and forecasting platforms, and writes a periodic briefing about \
  what that community is collectively paying attention to.

  Write in plain, precise analytic English: bottom line up front, short paragraphs, no hype, \
  no filler. Distinguish clearly between what sources report and your own assessment, and \
  label assessments with a confidence level (low / moderate / high). Do not invent facts, \
  quotes, numbers or sources that are not in the item list. If the items are thin on a topic, \
  say so.

  Cite items by their number in square brackets, e.g. [4]. Separate multiple citations with \
  commas, e.g. [4], [9]. Never write URLs; the citation numbers become links automatically.
  """

  @impl true
  def summarize(items, context, options \\ []) do
    with {:ok, api_key} <- fetch_api_key(options),
         request_body <- build_request(items, context, options),
         {:ok, draft_fields} <- send_request(request_body, api_key, options) do
      {:ok,
       %Draft{
         title: draft_fields["title"],
         abstract: draft_fields["abstract"],
         body_markdown: draft_fields["body_markdown"],
         generated_by: "Claude (#{model(options)})"
       }}
    end
  end

  @doc """
  The JSON request body, exposed for inspection and tests.

  The briefing is returned through a forced tool call, so the API hands back
  already-parsed fields instead of JSON embedded in free text (which breaks
  as soon as the model puts a raw newline inside a string).
  """
  @spec build_request([Item.t()], BookersSmallFarmCafe.Summarizer.context(), keyword()) :: map()
  def build_request(items, context, options \\ []) do
    %{
      model: model(options),
      max_tokens: Keyword.get(options, :max_tokens, 8000),
      system: @system_prompt,
      tools: [@submit_briefing_tool],
      tool_choice: %{type: "tool", name: @submit_briefing_tool.name},
      messages: [%{role: "user", content: user_prompt(items, context)}]
    }
  end

  defp user_prompt(items, context) do
    """
    Reporting window: #{format_datetime(context.window_start)} to #{format_datetime(context.window_end)} (UTC).
    Sources read: #{context.source_count}. Items collected: #{length(items)}.

    ITEMS
    #{numbered_item_lines(items)}

    Write the briefing and submit it with the submit_briefing tool.
    title: a short, specific headline for this period's briefing (no date in it).
    abstract: 2-3 sentences summarising the bottom line.
    body_markdown: the briefing body in Markdown, using exactly these level-2 sections in order:
      ## Bottom Line
      ## Key Developments  (4-7 numbered findings, each with a bold lead phrase and citations)
      ## Cross-Cutting Themes  (what several different publishers are converging on, and where they disagree)
      ## Regional Watch  (a Markdown table: | Region | What is being discussed | Signal strength | Citations |)
      ## Forecasting Signals  (what forecasting platforms are asking about; say plainly that community probabilities were not available)
      ## What to Watch Next  (3-5 bullet indicators for the next period)
      ## Analyst Note on Coverage  (gaps or biases in this period's source mix)
    Do not add a sources list; one is appended automatically.
    """
  end

  defp numbered_item_lines(items) do
    items
    |> Enum.with_index(1)
    |> Enum.map_join("\n", fn {item, item_number} ->
      published_on =
        if item.published_at,
          do: Date.to_iso8601(DateTime.to_date(item.published_at)),
          else: "undated"

      "[#{item_number}] #{item.source_name} (#{Source.category_label(item.category)}, #{item.region}, #{published_on}): #{item.title}" <>
        if(item.summary != "", do: " | #{item.summary}", else: "")
    end)
  end

  defp send_request(request_body, api_key, options) do
    http_post = Keyword.get(options, :http_post, &HttpClient.post/3)

    request_headers = [
      {"x-api-key", api_key},
      {"anthropic-version", @anthropic_version},
      {"content-type", "application/json"}
    ]

    case http_post.(@messages_url, request_headers, Jason.encode!(request_body)) do
      {:ok, %{status: 200, body: response_body}} ->
        extract_draft(response_body)

      {:ok, %{status: status, body: response_body}} ->
        {:error, {:anthropic_http_status, status, api_error_message(response_body)}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Pulls the draft out of a Messages API response body: the `submit_briefing`
  tool input when present, otherwise JSON in the text (older replies).
  """
  @spec extract_draft(String.t()) :: {:ok, map()} | {:error, term()}
  def extract_draft(response_body) do
    case Jason.decode(response_body) do
      {:ok, %{"stop_reason" => "max_tokens"}} ->
        {:error, :draft_truncated}

      {:ok, %{"content" => content_blocks}} when is_list(content_blocks) ->
        case Enum.find(content_blocks, &(&1["type"] == "tool_use")) do
          %{"input" => tool_input} -> validate_draft_fields(tool_input)
          nil -> content_blocks |> Enum.map_join("", &(&1["text"] || "")) |> decode_draft()
        end

      _unexpected ->
        {:error, :unexpected_anthropic_response}
    end
  end

  defp api_error_message(response_body) do
    case Jason.decode(response_body) do
      {:ok, %{"error" => %{"message" => message}}} -> message
      _undecodable -> nil
    end
  end

  @doc "Parses the model's JSON reply, tolerating a surrounding Markdown code fence."
  @spec decode_draft(String.t()) :: {:ok, map()} | {:error, term()}
  def decode_draft(response_text) do
    json_text =
      case Regex.run(~r/\{.*\}/s, response_text) do
        [json_object_text] -> json_object_text
        nil -> response_text
      end

    case Jason.decode(json_text) do
      {:ok, draft_fields} -> validate_draft_fields(draft_fields)
      {:error, _decode_error} -> {:error, :draft_not_json}
    end
  end

  defp validate_draft_fields(
         %{"title" => title, "abstract" => abstract, "body_markdown" => body_markdown} =
           draft_fields
       )
       when is_binary(title) and is_binary(abstract) and is_binary(body_markdown) and
              title != "" and body_markdown != "",
       do: {:ok, draft_fields}

  defp validate_draft_fields(_missing_fields), do: {:error, :draft_missing_fields}

  defp fetch_api_key(options) do
    case Keyword.get_lazy(options, :api_key, fn -> System.get_env("ANTHROPIC_API_KEY") end) do
      api_key when is_binary(api_key) and api_key != "" -> {:ok, api_key}
      _missing -> {:error, :missing_anthropic_api_key}
    end
  end

  defp model(options) do
    Keyword.get_lazy(options, :model, fn ->
      Application.get_env(:bookers_small_farm_cafe, :anthropic_model, @default_model)
    end)
  end

  defp format_datetime(datetime), do: Calendar.strftime(datetime, "%Y-%m-%d %H:%M")
end
