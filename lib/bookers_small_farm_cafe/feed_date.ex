defmodule BookersSmallFarmCafe.FeedDate do
  @moduledoc """
  Parses the timestamp formats feeds actually use: RFC 822/1123 (`pubDate`,
  e.g. `Tue, 16 Dec 2026 14:00:00 +0000`) and ISO 8601 (Atom, Dublin Core).
  """

  @month_numbers %{
    "jan" => 1,
    "feb" => 2,
    "mar" => 3,
    "apr" => 4,
    "may" => 5,
    "jun" => 6,
    "jul" => 7,
    "aug" => 8,
    "sep" => 9,
    "oct" => 10,
    "nov" => 11,
    "dec" => 12
  }

  @zone_offsets_in_minutes %{
    "GMT" => 0,
    "UT" => 0,
    "UTC" => 0,
    "Z" => 0,
    "EST" => -300,
    "EDT" => -240,
    "CST" => -360,
    "CDT" => -300,
    "MST" => -420,
    "MDT" => -360,
    "PST" => -480,
    "PDT" => -420
  }

  @rfc822_pattern ~r/^(?:[A-Za-z]{3},\s*)?(\d{1,2})\s+([A-Za-z]{3})[a-z]*\s+(\d{2,4})\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([+-]\d{4}|[A-Za-z]{1,5})?$/

  # Drupal's default, used by Crisis Group: "Friday, December 11, 2026 - 20:44" (no zone; read as UTC).
  @long_form_pattern ~r/^[A-Za-z]+,\s+([A-Za-z]+)\s+(\d{1,2}),\s+(\d{4})\s+-\s+(\d{1,2}):(\d{2})$/

  # Date only, as used by Sixth Tone: "Dec 17, 2026" (read as midnight UTC).
  @month_day_year_pattern ~r/^([A-Za-z]{3,9})\.?\s+(\d{1,2}),\s+(\d{4})$/

  @doc "Returns a UTC `DateTime`, or `nil` when the text is missing or unrecognised."
  @spec parse(String.t() | nil) :: DateTime.t() | nil
  def parse(nil), do: nil

  def parse(date_text) when is_binary(date_text) do
    trimmed_date_text = String.trim(date_text)

    case DateTime.from_iso8601(trimmed_date_text) do
      {:ok, parsed_datetime, _offset} ->
        parsed_datetime

      {:error, _reason} ->
        parse_rfc822(trimmed_date_text) || parse_long_form(trimmed_date_text) ||
          parse_month_day_year(trimmed_date_text) ||
          parse_naive_iso8601(trimmed_date_text)
    end
  end

  defp parse_rfc822(date_text) do
    with [_match, day, month_name, year, hour, minute | optional_parts] <-
           Regex.run(@rfc822_pattern, date_text),
         {:ok, month} <- Map.fetch(@month_numbers, String.downcase(month_name)),
         {:ok, offset_minutes} <- zone_offset(Enum.at(optional_parts, 1)),
         {:ok, date} <- Date.new(full_year(year), month, String.to_integer(day)),
         {:ok, time} <-
           Time.new(String.to_integer(hour), String.to_integer(minute), seconds(optional_parts)),
         {:ok, local_datetime} <- DateTime.new(date, time, "Etc/UTC") do
      DateTime.add(local_datetime, -offset_minutes * 60, :second)
    else
      _unparseable -> nil
    end
  end

  defp parse_long_form(date_text) do
    with [_match, month_name, day, year, hour, minute] <-
           Regex.run(@long_form_pattern, date_text),
         {:ok, month} <-
           Map.fetch(@month_numbers, month_name |> String.slice(0, 3) |> String.downcase()),
         {:ok, date} <- Date.new(String.to_integer(year), month, String.to_integer(day)),
         {:ok, time} <- Time.new(String.to_integer(hour), String.to_integer(minute), 0) do
      DateTime.new!(date, time, "Etc/UTC")
    else
      _unparseable -> nil
    end
  end

  defp parse_month_day_year(date_text) do
    with [_match, month_name, day, year] <- Regex.run(@month_day_year_pattern, date_text),
         {:ok, month} <-
           Map.fetch(@month_numbers, month_name |> String.slice(0, 3) |> String.downcase()),
         {:ok, date} <- Date.new(String.to_integer(year), month, String.to_integer(day)) do
      DateTime.new!(date, ~T[00:00:00], "Etc/UTC")
    else
      _unparseable -> nil
    end
  end

  defp parse_naive_iso8601(date_text) do
    case NaiveDateTime.from_iso8601(date_text) do
      {:ok, naive_datetime} -> DateTime.from_naive!(naive_datetime, "Etc/UTC")
      {:error, _reason} -> parse_date_only(date_text)
    end
  end

  defp parse_date_only(date_text) do
    case Date.from_iso8601(date_text) do
      {:ok, date} -> DateTime.new!(date, ~T[00:00:00], "Etc/UTC")
      {:error, _reason} -> nil
    end
  end

  defp seconds([second_text | _rest]) when second_text not in [nil, ""],
    do: String.to_integer(second_text)

  defp seconds(_no_seconds), do: 0

  defp full_year(year_text) when byte_size(year_text) == 2,
    do: 2000 + String.to_integer(year_text)

  defp full_year(year_text), do: String.to_integer(year_text)

  defp zone_offset(nil), do: {:ok, 0}
  defp zone_offset(""), do: {:ok, 0}

  defp zone_offset(<<sign, hours::binary-size(2), minutes::binary-size(2)>>)
       when sign in [?+, ?-] do
    magnitude = String.to_integer(hours) * 60 + String.to_integer(minutes)
    {:ok, if(sign == ?-, do: -magnitude, else: magnitude)}
  end

  defp zone_offset(zone_name), do: Map.fetch(@zone_offsets_in_minutes, String.upcase(zone_name))
end
