defmodule BookersSmallFarmCafe.FeedParser do
  @moduledoc """
  Parses RSS 2.0, RSS 1.0 (RDF) and Atom documents into `Item` structs.

  Uses Saxy, which keeps element names as strings, so hostile or unusual
  feeds cannot exhaust the atom table and never trigger external entity
  resolution.
  """

  alias BookersSmallFarmCafe.{FeedDate, Item, PlainText, Source}

  @type xml_element :: {String.t(), [{String.t(), String.t()}], [xml_element() | String.t()]}

  @doc "Parses a feed body for `source`."
  @spec parse(String.t(), Source.t()) :: {:ok, [Item.t()]} | {:error, term()}
  def parse(feed_body, %Source{} = source) do
    case Saxy.SimpleForm.parse_string(strip_byte_order_mark(feed_body), expand_entity: :keep) do
      {:ok, root_element} -> {:ok, extract_items(root_element, source)}
      {:error, parse_error} -> {:error, {:invalid_xml, Exception.message(parse_error)}}
    end
  end

  # Some publishers (e.g. Lawfare) prefix the document with a UTF-8 BOM or blank lines.
  defp strip_byte_order_mark(<<0xEF, 0xBB, 0xBF, rest::binary>>), do: strip_byte_order_mark(rest)
  defp strip_byte_order_mark(feed_body), do: String.trim_leading(feed_body)

  defp extract_items(root_element, source) do
    root_element
    |> entry_elements()
    |> Enum.map(&to_item(&1, source))
    |> Enum.filter(&(&1.title != "" and String.match?(&1.link, ~r/^https?:\/\//i)))
  end

  # RSS 2.0 nests items in <channel>; RDF and Atom place them at the top level.
  defp entry_elements({_root_name, _attributes, _children} = root_element) do
    case local_name(root_element) do
      "feed" ->
        child_elements(root_element, "entry")

      "rss" ->
        root_element |> child_elements("channel") |> Enum.flat_map(&child_elements(&1, "item"))

      "RDF" ->
        child_elements(root_element, "item")

      _unknown_root ->
        []
    end
  end

  defp to_item(entry_element, source) do
    %Item{
      source_id: source.id,
      source_name: source.name,
      category: source.category,
      region: source.region,
      title: entry_element |> child_text("title") |> PlainText.from_html(300),
      link: entry_link(entry_element),
      published_at: entry_date(entry_element),
      summary:
        PlainText.from_html(
          child_text(entry_element, "description") || child_text(entry_element, "summary") ||
            child_text(entry_element, "content")
        )
    }
  end

  # Atom links live in href attributes; prefer rel="alternate" (or no rel).
  defp entry_link(entry_element) do
    link_elements = child_elements(entry_element, "link")

    atom_link =
      Enum.find_value(link_elements, fn link_element ->
        attribute_map = attributes(link_element)

        if Map.has_key?(attribute_map, "href") and
             Map.get(attribute_map, "rel", "alternate") == "alternate" do
          attribute_map["href"]
        end
      end)

    (atom_link || child_text(entry_element, "link") || child_text(entry_element, "guid") || "")
    |> String.trim()
    |> String.replace(" ", "%20")
  end

  defp entry_date(entry_element) do
    ["pubDate", "published", "updated", "date"]
    |> Enum.find_value(&child_text(entry_element, &1))
    |> FeedDate.parse()
  end

  defp child_elements({_name, _attributes, children}, wanted_local_name) do
    Enum.filter(children, &(is_tuple(&1) and local_name(&1) == wanted_local_name))
  end

  defp child_text(parent_element, wanted_local_name) do
    case child_elements(parent_element, wanted_local_name) do
      [first_match | _rest] ->
        first_match |> element_text() |> PlainText.decode_entities() |> blank_to_nil()

      [] ->
        nil
    end
  end

  defp element_text({_name, _attributes, children}) do
    children
    |> Enum.map(fn
      text when is_binary(text) -> text
      nested_element -> element_text(nested_element)
    end)
    |> Enum.join()
  end

  defp local_name({qualified_name, _attributes, _children}) do
    qualified_name |> String.split(":") |> List.last()
  end

  defp attributes({_name, attribute_pairs, _children}), do: Map.new(attribute_pairs)

  defp blank_to_nil(text) do
    case String.trim(text) do
      "" -> nil
      trimmed_text -> trimmed_text
    end
  end
end
