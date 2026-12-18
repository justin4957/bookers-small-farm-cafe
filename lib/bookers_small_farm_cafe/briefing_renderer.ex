defmodule BookersSmallFarmCafe.BriefingRenderer do
  @moduledoc """
  Renders a briefing as Markdown with the frontmatter used by the
  rand_briefings site (`id`, `title`, `subtitle`, `date`, `classification`,
  `author`, `doc_type`, `abstract`), so a briefing can be dropped into
  `priv/briefings/` there unchanged.

  Citation markers `[n]` in the summarizer's text become reference links to
  the numbered source list, which this module builds from the collected items.
  """

  alias BookersSmallFarmCafe.{Collector, Item, Source}
  alias BookersSmallFarmCafe.Summarizer.Draft

  @author "Bookers Small Farm Cafe, Strategic Reading Desk"
  @classification "UNCLASSIFIED // OPEN SOURCE // SERVED DAILY"
  @doc_type "Periodic Strategic Briefing"

  @spec briefing_id(DateTime.t()) :: String.t()
  def briefing_id(window_end), do: "BSFC-" <> Calendar.strftime(window_end, "%Y%m%d-%H%M")

  @spec render(Draft.t(), Collector.Report.t()) :: String.t()
  def render(%Draft{} = draft, %Collector.Report{} = report) do
    """
    ---
    id: #{briefing_id(report.window_end)}
    title: #{single_line(draft.title)}
    subtitle: Periodic strategic briefing, #{format_window(report)}
    date: #{Date.to_iso8601(DateTime.to_date(report.window_end))}
    classification: #{@classification}
    author: #{@author}
    doc_type: #{@doc_type}
    abstract: #{single_line(draft.abstract)}
    ---

    **BOOKERS SMALL FARM CAFE** · Strategic Reading Desk

    **REPORTING WINDOW:** #{format_window(report)} (UTC)

    **PREPARED BY:** #{draft.generated_by || "unknown summarizer"}

    *Fresh from the farm: a briefing on what the strategic-analysis community published this period. It summarises public sources and is only as good as they are.*

    ---

    #{normalize_citations(draft.body_markdown, length(report.items))}

    ---

    ## Coverage

    #{coverage_table(report)}

    ---

    ## Sources

    #{source_list(report.items)}

    #{reference_definitions(report.items)}
    """
  end

  @doc """
  Separates adjacent markers (`[1][2]` would otherwise parse as one reference
  link) and unwraps numbers that point past the end of the source list.
  """
  @spec normalize_citations(String.t(), non_neg_integer()) :: String.t()
  def normalize_citations(body_markdown, item_count) do
    body_markdown
    |> String.replace(~r/\](?=\[\d+\])/, "], ")
    |> then(fn separated_body ->
      Regex.replace(~r/\[(\d+)\](?![(:\[])/, separated_body, fn citation, citation_number ->
        if String.to_integer(citation_number) in 1..item_count//1,
          do: citation,
          else: "(#{citation_number})"
      end)
    end)
    |> String.trim()
  end

  defp coverage_table(report) do
    table_rows =
      Enum.map_join(report.source_results, "\n", fn {source, outcome} ->
        status_text =
          case outcome do
            {:ok, item_count} -> "#{item_count} in window"
            {:error, reason} -> "unavailable (#{describe_failure(reason)})"
          end

        "| #{source.name} | #{source.region} | #{Source.category_label(source.category)} | #{status_text} |"
      end)

    "| Source | Region | Category | Status |\n|--------|--------|----------|--------|\n" <>
      table_rows
  end

  defp source_list([]), do: "*No items were published in this window.*"

  defp source_list(items) do
    items
    |> Enum.with_index(1)
    |> Enum.map_join("\n", fn {%Item{} = item, item_number} ->
      "#{item_number}. [#{escape_link_text(item.title)}](#{item.link}) · #{item.source_name}, #{format_date(item.published_at)}"
    end)
  end

  defp reference_definitions(items) do
    items
    |> Enum.with_index(1)
    |> Enum.map_join("\n", fn {item, item_number} -> "[#{item_number}]: #{item.link}" end)
  end

  defp describe_failure({:http_status, status}), do: "HTTP #{status}"
  defp describe_failure(:timeout), do: "timed out"
  defp describe_failure({:invalid_xml, _details}), do: "unreadable feed"
  defp describe_failure({:invalid_json, _details}), do: "unreadable response"
  defp describe_failure({:transport, _details}), do: "connection failed"
  defp describe_failure(_other_reason), do: "error"

  defp format_window(report),
    do:
      "#{Calendar.strftime(report.window_start, "%Y-%m-%d %H:%M")} to #{Calendar.strftime(report.window_end, "%Y-%m-%d %H:%M")}"

  defp format_date(nil), do: "undated"
  defp format_date(datetime), do: Calendar.strftime(datetime, "%Y-%m-%d")

  defp escape_link_text(text), do: String.replace(text, ~r/([\[\]])/, "\\\\\\1")

  defp single_line(text), do: text |> String.replace(~r/\s+/, " ") |> String.trim()
end
