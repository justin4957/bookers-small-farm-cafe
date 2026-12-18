defmodule BookersSmallFarmCafe.MetaculusParser do
  @moduledoc """
  Parses the Metaculus public posts API (`/api/posts/`) into `Item` structs.

  Anonymous requests receive question titles and dates but not community
  forecasts, so items describe what forecasters are being asked, not the odds.
  """

  alias BookersSmallFarmCafe.{FeedDate, Item, PlainText, Source}

  @question_base_url "https://www.metaculus.com/questions/"

  @spec parse(String.t(), Source.t()) :: {:ok, [Item.t()]} | {:error, term()}
  def parse(response_body, %Source{} = source) do
    case Jason.decode(response_body) do
      {:ok, %{"results" => posts}} when is_list(posts) ->
        {:ok, posts |> Enum.map(&to_item(&1, source)) |> Enum.reject(&is_nil/1)}

      {:ok, _unexpected_shape} ->
        {:error, :unexpected_metaculus_response}

      {:error, decode_error} ->
        {:error, {:invalid_json, Exception.message(decode_error)}}
    end
  end

  defp to_item(%{"id" => post_id, "title" => title} = post, source) when is_binary(title) do
    %Item{
      source_id: source.id,
      source_name: source.name,
      category: source.category,
      region: source.region,
      title: PlainText.from_html(title, 300),
      link: "#{@question_base_url}#{post_id}/",
      published_at: FeedDate.parse(post["published_at"] || post["open_time"]),
      summary: closing_summary(post)
    }
  end

  defp to_item(_malformed_post, _source), do: nil

  defp closing_summary(post) do
    forecaster_count = post["nr_forecasters"] || 0

    case FeedDate.parse(post["scheduled_close_time"]) do
      nil ->
        "Open forecasting question with #{forecaster_count} forecasters."

      close_datetime ->
        "Open forecasting question with #{forecaster_count} forecasters; closes #{Date.to_iso8601(DateTime.to_date(close_datetime))}."
    end
  end
end
