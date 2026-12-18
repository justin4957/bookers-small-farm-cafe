defmodule BookersSmallFarmCafe do
  @moduledoc """
  Bookers Small Farm Cafe reads the public output of intelligence, security
  and strategic-forecasting publishers and writes periodic strategic
  briefings about it.

  The pieces compose in one direction and can be used on their own:

      SourceCatalog → Collector → Summarizer → BriefingRenderer → BriefingStore

  `Pipeline` runs them in order; `Scheduler` runs the pipeline on a timer.
  """

  alias BookersSmallFarmCafe.{Collector, Pipeline, SourceCatalog}

  @doc "Writes one briefing now. See `BookersSmallFarmCafe.Pipeline` for options."
  @spec brief(keyword()) :: {:ok, Pipeline.Result.t()} | {:error, term()}
  def brief(options \\ []), do: Pipeline.run(options)

  @doc "Fetches every source once and reports which are readable and how many items each has."
  @spec check_sources(keyword()) :: [
          {BookersSmallFarmCafe.Source.t(), {:ok, non_neg_integer()} | {:error, term()}}
        ]
  def check_sources(options \\ []) do
    http_get = Keyword.get(options, :http_get, &BookersSmallFarmCafe.HttpClient.get/2)

    options
    |> Keyword.get_lazy(:sources, &SourceCatalog.all_sources/0)
    |> Task.async_stream(&{&1, Collector.fetch_source(&1, http_get)},
      max_concurrency: 8,
      timeout: 60_000
    )
    |> Enum.map(fn {:ok, {source, fetch_result}} ->
      case fetch_result do
        {:ok, items} -> {source, {:ok, length(items)}}
        {:error, reason} -> {source, {:error, reason}}
      end
    end)
  end
end
