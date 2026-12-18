defmodule BookersSmallFarmCafe.Pipeline do
  @moduledoc """
  One briefing run: collect → summarize → render → write.

  Every stage is passed in through options, so the same pipeline serves the
  mix task, the scheduler and the tests.

  Options (all optional; defaults come from application config):

    * `:sources` - list of `Source` structs (default: `SourceCatalog.all_sources/0`)
    * `:window_hours`, `:now`, `:http_get`, `:max_items_per_source` - passed to `Collector`
    * `:summarizer` - `:anthropic`, `:extractive` or a module implementing `Summarizer`
    * `:summarizer_options` - passed to the summarizer (e.g. `model:`, `http_post:`)
    * `:fallback_to_extractive` - if the chosen summarizer fails, write an extractive briefing instead (default true)
    * `:max_items_for_summary` - cap on items sent to the summarizer (default 150)
    * `:output_dir` - where briefings are written
  """

  require Logger

  alias BookersSmallFarmCafe.{
    BriefingRenderer,
    BriefingStore,
    Collector,
    SourceCatalog,
    Summarizer
  }

  defmodule Result do
    @moduledoc "What a run produced."
    defstruct [:path, :briefing_id, :report, :draft, :summarizer_error]
  end

  @spec run(keyword()) :: {:ok, Result.t()} | {:error, term()}
  def run(options \\ []) do
    sources = Keyword.get_lazy(options, :sources, &SourceCatalog.all_sources/0)

    report =
      Collector.collect(sources,
        window_hours: setting(options, :window_hours),
        now: Keyword.get_lazy(options, :now, &DateTime.utc_now/0),
        http_get: Keyword.get(options, :http_get, &BookersSmallFarmCafe.HttpClient.get/2),
        max_items_per_source: Keyword.get(options, :max_items_per_source, 15)
      )

    summary_items = Enum.take(report.items, Keyword.get(options, :max_items_for_summary, 150))
    summarized_report = %{report | items: summary_items}

    summary_context = %{
      window_start: report.window_start,
      window_end: report.window_end,
      source_count: length(sources)
    }

    with {:ok, draft, summarizer_error} <- summarize(summary_items, summary_context, options),
         briefing_id = BriefingRenderer.briefing_id(report.window_end),
         briefing_markdown = BriefingRenderer.render(draft, summarized_report),
         {:ok, output_path} <-
           BriefingStore.write(
             setting(options, :output_dir),
             briefing_id,
             draft.title,
             briefing_markdown
           ) do
      {:ok,
       %Result{
         path: output_path,
         briefing_id: briefing_id,
         report: summarized_report,
         draft: draft,
         summarizer_error: summarizer_error
       }}
    end
  end

  defp summarize(items, summary_context, options) do
    summarizer_module = Summarizer.implementation(setting(options, :summarizer))
    summarizer_options = Keyword.get(options, :summarizer_options, [])

    case summarizer_module.summarize(items, summary_context, summarizer_options) do
      {:ok, draft} ->
        {:ok, draft, nil}

      {:error, summarizer_error} ->
        if Keyword.get(options, :fallback_to_extractive, true) do
          Logger.warning(
            "Summarizer failed (#{inspect(summarizer_error)}); falling back to extractive summary"
          )

          {:ok, draft} = Summarizer.Extractive.summarize(items, summary_context, [])
          {:ok, draft, summarizer_error}
        else
          {:error, {:summarizer_failed, summarizer_error}}
        end
    end
  end

  defp setting(options, setting_name) do
    Keyword.get_lazy(options, setting_name, fn ->
      Application.fetch_env!(:bookers_small_farm_cafe, setting_name)
    end)
  end
end
