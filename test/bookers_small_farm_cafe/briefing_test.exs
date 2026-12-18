defmodule BookersSmallFarmCafe.BriefingTest do
  use ExUnit.Case, async: true

  import BookersSmallFarmCafe.Fixtures

  alias BookersSmallFarmCafe.{BriefingRenderer, BriefingStore, Collector, Pipeline, Scheduler}
  alias BookersSmallFarmCafe.Summarizer.Draft

  @now ~U[2026-12-17 12:00:00Z]

  defp sample_report do
    working_source = source()
    blocked_source = source(id: "blocked", name: "Blocked Institute")

    %Collector.Report{
      items: [
        item(title: "Strait [analysis]", link: "https://example.test/1"),
        item(title: "Grain", link: "https://example.test/2")
      ],
      source_results: [
        {working_source, {:ok, 2}},
        {blocked_source, {:error, {:http_status, 403}}}
      ],
      window_start: ~U[2026-12-16 12:00:00Z],
      window_end: @now
    }
  end

  describe "BriefingRenderer" do
    test "writes rand_briefings frontmatter, coverage, numbered sources and reference links" do
      draft = %Draft{
        title: "Strait\nPressure",
        abstract: "Bottom line.",
        body_markdown: "## Bottom Line\n\nSee [1][2] and [9].",
        generated_by: "Claude (claude-haiku-5-5)"
      }

      briefing_markdown = BriefingRenderer.render(draft, sample_report())

      assert briefing_markdown =~ "---\nid: BSFC-20261217-1200\ntitle: Strait Pressure\n"
      assert briefing_markdown =~ "date: 2026-12-17\n"
      assert briefing_markdown =~ "doc_type: Periodic Strategic Briefing\n"
      assert briefing_markdown =~ "See [1], [2] and (9)."

      assert briefing_markdown =~
               "| Blocked Institute | Global | Think Tanks & Policy Research | unavailable (HTTP 403) |"

      assert briefing_markdown =~
               "1. [Strait \\[analysis\\]](https://example.test/1) · Test Source, 2026-12-17"

      assert briefing_markdown =~ "[2]: https://example.test/2"
    end
  end

  describe "BriefingStore" do
    @tag :tmp_dir
    test "writes to a slugged file name", %{tmp_dir: tmp_dir} do
      assert {:ok, path} =
               BriefingStore.write(
                 tmp_dir,
                 "BSFC-20261217-1200",
                 "Strait Pressure: What's Next?",
                 "body"
               )

      assert Path.basename(path) == "BSFC-20261217-1200-strait-pressure-what-s-next.md"
      assert File.read!(path) == "body"
    end
  end

  describe "Pipeline" do
    defp pipeline_http_get do
      fake_http_get(%{
        "https://example.test/feed" =>
          {:ok,
           %{
             status: 200,
             body:
               rss_feed([
                 {"Taiwan deterrence", "https://example.test/a", "17 Dec 2026 10:00 GMT"},
                 {"Taiwan shipping", "https://example.test/b", "17 Dec 2026 09:00 GMT"}
               ])
           }}
      })
    end

    @tag :tmp_dir
    test "collects, summarizes and writes a briefing end to end", %{tmp_dir: tmp_dir} do
      assert {:ok, result} =
               Pipeline.run(
                 sources: [source()],
                 now: @now,
                 window_hours: 24,
                 http_get: pipeline_http_get(),
                 summarizer: :extractive,
                 output_dir: tmp_dir
               )

      assert result.briefing_id == "BSFC-20261217-1200"
      assert result.summarizer_error == nil
      briefing_markdown = File.read!(result.path)
      assert briefing_markdown =~ "title: Strategic Reading Digest: Taiwan"
      assert briefing_markdown =~ "[1]: https://example.test/a"
    end

    @tag :tmp_dir
    test "falls back to the extractive summarizer when Claude fails", %{tmp_dir: tmp_dir} do
      failing_http_post = fn _url, _headers, _body -> {:error, {:transport, "econnrefused"}} end

      assert {:ok, result} =
               Pipeline.run(
                 sources: [source()],
                 now: @now,
                 http_get: pipeline_http_get(),
                 summarizer: :anthropic,
                 summarizer_options: [api_key: "test-key-not-real", http_post: failing_http_post],
                 output_dir: tmp_dir
               )

      assert result.summarizer_error == {:transport, "econnrefused"}
      assert result.draft.generated_by =~ "Extractive"
    end

    @tag :tmp_dir
    test "can be told not to fall back", %{tmp_dir: tmp_dir} do
      assert {:error, {:summarizer_failed, :missing_anthropic_api_key}} =
               Pipeline.run(
                 sources: [source()],
                 now: @now,
                 http_get: pipeline_http_get(),
                 summarizer: :anthropic,
                 summarizer_options: [api_key: ""],
                 fallback_to_extractive: false,
                 output_dir: tmp_dir
               )
    end
  end

  describe "Scheduler" do
    test "runs immediately with a window matching the interval" do
      test_process = self()

      fake_run_pipeline = fn pipeline_options ->
        send(test_process, {:ran, pipeline_options})
        {:ok, %Pipeline.Result{path: "unused"}}
      end

      start_supervised!(
        {Scheduler,
         name: :test_scheduler,
         interval_hours: 6,
         pipeline_options: [summarizer: :extractive],
         run_pipeline: fake_run_pipeline}
      )

      assert_receive {:ran, pipeline_options}
      assert pipeline_options[:window_hours] == 6
      assert pipeline_options[:summarizer] == :extractive
    end
  end
end
