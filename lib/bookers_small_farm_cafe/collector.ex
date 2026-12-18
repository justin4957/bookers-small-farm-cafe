defmodule BookersSmallFarmCafe.Collector do
  @moduledoc """
  Fetches every source concurrently, parses it, and returns the items
  published inside the reporting window, newest first, with duplicate links
  removed. Failed sources are reported, not raised, so one broken feed never
  stops a briefing.
  """

  alias BookersSmallFarmCafe.{FeedParser, HttpClient, Item, MetaculusParser, Source}

  defmodule Report do
    @moduledoc "What a collection run produced."
    defstruct items: [], source_results: [], window_start: nil, window_end: nil

    @type source_result ::
            {BookersSmallFarmCafe.Source.t(), {:ok, non_neg_integer()} | {:error, term()}}

    @type t :: %__MODULE__{
            items: [BookersSmallFarmCafe.Item.t()],
            source_results: [source_result()],
            window_start: DateTime.t(),
            window_end: DateTime.t()
          }

    @doc "Sources that could not be read, with the reason."
    def failures(%__MODULE__{source_results: source_results}) do
      for {source, {:error, reason}} <- source_results, do: {source, reason}
    end
  end

  @default_concurrency 8

  @doc """
  Options:

    * `:window_hours` - how far back to look (default 24)
    * `:now` - end of the window (default `DateTime.utc_now/0`)
    * `:http_get` - see `BookersSmallFarmCafe.HttpClient`
    * `:max_items_per_source` - cap per source so one prolific feed cannot dominate (default 15)
    * `:source_timeout` - milliseconds before a source is abandoned (default 60_000)
  """
  @spec collect([Source.t()], keyword()) :: Report.t()
  def collect(sources, options \\ []) do
    window_end = Keyword.get_lazy(options, :now, &DateTime.utc_now/0)

    window_start =
      DateTime.add(window_end, -Keyword.get(options, :window_hours, 24) * 3600, :second)

    http_get = Keyword.get(options, :http_get, &HttpClient.get/2)
    max_items_per_source = Keyword.get(options, :max_items_per_source, 15)

    source_outcomes =
      sources
      |> Task.async_stream(&fetch_source(&1, http_get),
        max_concurrency: Keyword.get(options, :concurrency, @default_concurrency),
        timeout: Keyword.get(options, :source_timeout, 60_000),
        on_timeout: :kill_task,
        ordered: true
      )
      |> Enum.zip(sources)
      |> Enum.map(fn
        {{:ok, parse_result}, source} -> {source, parse_result}
        {{:exit, :timeout}, source} -> {source, {:error, :timeout}}
        {{:exit, exit_reason}, source} -> {source, {:error, {:crashed, exit_reason}}}
      end)

    windowed_items_by_source =
      Enum.map(source_outcomes, fn
        {source, {:ok, source_items}} ->
          {source,
           source_items
           |> within_window(window_start, window_end)
           |> newest_first()
           |> Enum.take(max_items_per_source)}

        {source, {:error, _reason}} ->
          {source, []}
      end)

    %Report{
      items:
        windowed_items_by_source
        |> Enum.flat_map(fn {_source, source_items} -> source_items end)
        |> Enum.uniq_by(&normalize_link(&1.link))
        |> newest_first(),
      source_results:
        Enum.zip_with(source_outcomes, windowed_items_by_source, fn
          {source, {:error, reason}}, _windowed ->
            {source, {:error, reason}}

          {source, {:ok, _all_items}}, {_source, windowed_items} ->
            {source, {:ok, length(windowed_items)}}
        end),
      window_start: window_start,
      window_end: window_end
    }
  end

  @doc "Fetches and parses a single source."
  @spec fetch_source(Source.t(), HttpClient.http_get()) :: {:ok, [Item.t()]} | {:error, term()}
  def fetch_source(%Source{} = source, http_get) do
    case http_get.(source.url, [{"accept", accept_header(source.format)}]) do
      {:ok, %{status: 200, body: response_body}} ->
        parser_for(source.format).parse(response_body, source)

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parser_for(:feed), do: FeedParser
  defp parser_for(:metaculus), do: MetaculusParser

  defp accept_header(:metaculus), do: "application/json"

  defp accept_header(:feed),
    do: "application/rss+xml, application/atom+xml, application/xml;q=0.9, */*;q=0.5"

  # Undated items are dropped: a periodic briefing cannot tell whether they are new.
  defp within_window(source_items, window_start, window_end) do
    Enum.filter(source_items, fn
      %Item{published_at: nil} ->
        false

      %Item{published_at: published_at} ->
        DateTime.compare(published_at, window_start) != :lt and
          DateTime.compare(published_at, window_end) != :gt
    end)
  end

  defp newest_first(items), do: Enum.sort_by(items, & &1.published_at, {:desc, DateTime})

  defp normalize_link(link) do
    link
    |> String.trim()
    |> String.trim_trailing("/")
    |> String.replace(~r/^https?:\/\//, "")
    |> String.downcase()
  end
end
