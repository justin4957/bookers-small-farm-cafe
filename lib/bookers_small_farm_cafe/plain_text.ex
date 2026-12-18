defmodule BookersSmallFarmCafe.PlainText do
  @moduledoc """
  Turns the HTML fragments feeds put in descriptions into short plain text.
  """

  @named_entities %{
    "amp" => "&",
    "lt" => "<",
    "gt" => ">",
    "quot" => "\"",
    "apos" => "'",
    "nbsp" => " ",
    "ndash" => "–",
    "mdash" => "—",
    "hellip" => "…",
    "rsquo" => "’",
    "lsquo" => "‘",
    "rdquo" => "”",
    "ldquo" => "“"
  }

  @doc "Strips tags, decodes common entities, collapses whitespace and truncates to `max_length`."
  @spec from_html(String.t() | nil, pos_integer()) :: String.t()
  def from_html(html, max_length \\ 400)
  def from_html(nil, _max_length), do: ""

  def from_html(html, max_length) do
    html
    |> String.replace(~r/<(script|style)[^>]*>.*?<\/\1>/is, " ")
    |> String.replace(~r/<[^>]*>/s, " ")
    |> decode_entities()
    |> String.replace(~r/\s+/u, " ")
    |> String.trim()
    |> truncate(max_length)
  end

  @doc "Decodes named and numeric character references."
  @spec decode_entities(String.t()) :: String.t()
  def decode_entities(text) do
    Regex.replace(~r/&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);/, text, fn original_reference,
                                                                     entity_name ->
      decode_entity(entity_name) || original_reference
    end)
  end

  defp decode_entity("#x" <> hex_digits),
    do: codepoint_to_string(String.to_integer(hex_digits, 16))

  defp decode_entity("#" <> decimal_digits),
    do: codepoint_to_string(String.to_integer(decimal_digits))

  defp decode_entity(entity_name), do: Map.get(@named_entities, entity_name)

  defp codepoint_to_string(codepoint) when codepoint in 0..0x10FFFF do
    <<codepoint::utf8>>
  rescue
    ArgumentError -> nil
  end

  defp codepoint_to_string(_out_of_range), do: nil

  defp truncate(text, max_length) do
    if String.length(text) <= max_length do
      text
    else
      text
      |> String.slice(0, max_length)
      |> String.replace(~r/\s+\S*$/u, "")
      |> Kernel.<>("…")
    end
  end
end
