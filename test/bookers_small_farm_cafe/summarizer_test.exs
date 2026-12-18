defmodule BookersSmallFarmCafe.SummarizerTest do
  use ExUnit.Case, async: true

  import BookersSmallFarmCafe.Fixtures

  alias BookersSmallFarmCafe.Summarizer.{Anthropic, Draft, Extractive}

  @context %{
    window_start: ~U[2026-12-16 12:00:00Z],
    window_end: ~U[2026-12-17 12:00:00Z],
    source_count: 3
  }
  @fake_api_key "test-key-not-real"

  defp sample_items do
    [
      item(title: "Taiwan Strait deterrence after the exercises", link: "https://example.test/1"),
      item(
        title: "Shipping insurers and Taiwan contingencies",
        link: "https://example.test/2",
        category: :economics,
        source_id: "piie",
        source_name: "PIIE"
      ),
      item(
        title: "Will the strait see a blockade before 2028?",
        link: "https://example.test/3",
        category: :forecasting,
        source_id: "metaculus",
        source_name: "Metaculus"
      )
    ]
  end

  defp anthropic_reply(reply_text) do
    {:ok,
     %{
       status: 200,
       body: Jason.encode!(%{"content" => [%{"type" => "text", "text" => reply_text}]})
     }}
  end

  describe "Extractive" do
    test "finds terms shared across headlines and cites the items" do
      assert {:ok, %Draft{} = draft} = Extractive.summarize(sample_items(), @context)

      assert draft.title == "Strategic Reading Digest: Strait, Taiwan"
      assert draft.body_markdown =~ "| strait | 2 | [1], [3] |"
      assert draft.body_markdown =~ "| taiwan | 2 | [1], [2] |"

      assert draft.body_markdown =~
               "## Forecasting\n\n- **Metaculus:** Will the strait see a blockade before 2028? [3]"

      assert draft.generated_by =~ "offline"
    end

    test "handles an empty window" do
      assert {:ok, draft} = Extractive.summarize([], @context)
      assert draft.title == "Strategic Reading Digest"
      assert draft.abstract =~ "0 items from 3 sources"
    end
  end

  describe "Anthropic" do
    test "sends numbered items, the model and the key header, and parses the JSON draft" do
      test_process = self()

      http_post = fn url, headers, request_body ->
        send(test_process, {:request, url, headers, Jason.decode!(request_body)})

        anthropic_reply("""
        ```json
        {"title": "Strait Pressure", "abstract": "Deterrence dominates.", "body_markdown": "## Bottom Line\\n\\nPressure is rising [1], [2]."}
        ```
        """)
      end

      assert {:ok, draft} =
               Anthropic.summarize(sample_items(), @context,
                 api_key: @fake_api_key,
                 model: "claude-haiku-5-5",
                 http_post: http_post
               )

      assert draft.title == "Strait Pressure"
      assert draft.body_markdown =~ "[1], [2]"
      assert draft.generated_by == "Claude (claude-haiku-5-5)"

      assert_received {:request, "https://api.anthropic.com/v1/messages", headers, request_json}
      assert {"x-api-key", @fake_api_key} in headers
      assert {"anthropic-version", "2023-06-01"} in headers
      assert request_json["model"] == "claude-haiku-5-5"
      [%{"content" => user_prompt}] = request_json["messages"]

      assert user_prompt =~
               "[1] Test Source (Think Tanks & Policy Research, Global, 2026-12-17): Taiwan Strait deterrence"

      assert user_prompt =~ "[3] Metaculus (Forecasting, Global, 2026-12-17)"
    end

    test "forces the submit_briefing tool and reads the draft from its input" do
      test_process = self()

      http_post = fn _url, _headers, request_body ->
        send(test_process, {:request_json, Jason.decode!(request_body)})

        {:ok,
         %{
           status: 200,
           body:
             Jason.encode!(%{
               "stop_reason" => "tool_use",
               "content" => [
                 %{
                   "type" => "tool_use",
                   "name" => "submit_briefing",
                   "input" => %{
                     "title" => "Strait Pressure",
                     "abstract" => "Deterrence dominates.",
                     "body_markdown" => "## Bottom Line\n\nLine one\nline \"two\" [1]."
                   }
                 }
               ]
             })
         }}
      end

      assert {:ok, draft} =
               Anthropic.summarize(sample_items(), @context,
                 api_key: @fake_api_key,
                 http_post: http_post
               )

      assert draft.body_markdown == "## Bottom Line\n\nLine one\nline \"two\" [1]."

      assert_received {:request_json, request_json}
      assert request_json["tool_choice"] == %{"type" => "tool", "name" => "submit_briefing"}
      assert [%{"name" => "submit_briefing", "input_schema" => schema}] = request_json["tools"]
      assert schema["required"] == ["title", "abstract", "body_markdown"]
    end

    test "reports a reply cut off by the token limit" do
      truncated_body =
        Jason.encode!(%{
          "stop_reason" => "max_tokens",
          "content" => [%{"type" => "tool_use", "input" => %{"title" => "Half"}}]
        })

      assert {:error, :draft_truncated} = Anthropic.extract_draft(truncated_body)
    end

    test "returns API errors without the key in them" do
      http_post = fn _url, _headers, _body ->
        {:ok,
         %{
           status: 401,
           body: ~s({"error": {"type": "authentication_error", "message": "invalid x-api-key"}})
         }}
      end

      assert {:error, {:anthropic_http_status, 401, "invalid x-api-key"} = error} =
               Anthropic.summarize(sample_items(), @context,
                 api_key: @fake_api_key,
                 http_post: http_post
               )

      refute inspect(error) =~ @fake_api_key
    end

    test "requires an API key" do
      assert {:error, :missing_anthropic_api_key} =
               Anthropic.summarize(sample_items(), @context, api_key: "")
    end

    test "rejects replies that are not a complete draft" do
      assert {:error, :draft_not_json} = Anthropic.decode_draft("I could not do that.")

      assert {:error, :draft_missing_fields} =
               Anthropic.decode_draft(~s({"title": "Only a title"}))
    end
  end
end
