defmodule Mix.Tasks.Cafe.Brief do
  @shortdoc "Writes one strategic briefing from all sources"

  @moduledoc """
  Collects recent items from every source and writes a briefing.

      mix cafe.brief
      mix cafe.brief --window-hours 168 --summarizer extractive
      mix cafe.brief --sources rand,war-on-the-rocks,metaculus --output tmp/briefings

  Options:

    * `--window-hours` - how far back to read (default from config, 24)
    * `--summarizer` - `anthropic` (needs `ANTHROPIC_API_KEY`) or `extractive` (offline)
    * `--model` - Claude model id for the anthropic summarizer
    * `--sources` - comma-separated source ids (see `mix cafe.sources`)
    * `--output` - output directory (default from config, `briefings/`)
    * `--no-fallback` - fail instead of falling back to the extractive summarizer
  """

  use Mix.Task

  alias BookersSmallFarmCafe.SourceCatalog

  @switches [
    window_hours: :integer,
    summarizer: :string,
    model: :string,
    sources: :string,
    output: :string,
    fallback: :boolean
  ]

  @impl Mix.Task
  def run(command_line_arguments) do
    Mix.Task.run("app.start")

    {parsed_options, _positional, _invalid} =
      OptionParser.parse(command_line_arguments, strict: @switches)

    selected_sources =
      SourceCatalog.select(
        SourceCatalog.all_sources(),
        parsed_options |> Keyword.get(:sources, "") |> String.split(",", trim: true)
      )

    pipeline_options =
      [
        sources: selected_sources,
        window_hours: parsed_options[:window_hours],
        summarizer: parse_summarizer(parsed_options[:summarizer]),
        output_dir: parsed_options[:output],
        fallback_to_extractive: Keyword.get(parsed_options, :fallback, true),
        summarizer_options:
          if(parsed_options[:model], do: [model: parsed_options[:model]], else: [])
      ]
      |> Enum.reject(fn {_option_name, value} -> is_nil(value) end)

    Mix.shell().info("Reading #{length(selected_sources)} sources…")

    case BookersSmallFarmCafe.brief(pipeline_options) do
      {:ok, result} ->
        failed_count = length(BookersSmallFarmCafe.Collector.Report.failures(result.report))

        if result.summarizer_error do
          Mix.shell().error(
            "Summarizer failed (#{inspect(result.summarizer_error)}); wrote an extractive briefing instead."
          )
        end

        Mix.shell().info("""
        #{result.draft.title}
          items:    #{length(result.report.items)} (#{failed_count} sources unavailable)
          written:  #{result.path}
          by:       #{result.draft.generated_by}
        """)

      {:error, reason} ->
        Mix.raise("Briefing failed: #{inspect(reason)}")
    end
  end

  defp parse_summarizer(nil), do: nil
  defp parse_summarizer("anthropic"), do: :anthropic
  defp parse_summarizer("extractive"), do: :extractive

  defp parse_summarizer(other),
    do: Mix.raise("Unknown summarizer #{inspect(other)}; use anthropic or extractive")
end
