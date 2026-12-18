defmodule BookersSmallFarmCafe.Summarizer.Extractive do
  @moduledoc """
  An offline summarizer that needs no API key: it counts recurring terms
  across headlines and lays out the top items per category. Useful for
  testing, for runs without network access to an LLM, and as a fallback.
  """

  @behaviour BookersSmallFarmCafe.Summarizer

  alias BookersSmallFarmCafe.Source
  alias BookersSmallFarmCafe.Summarizer.Draft

  @stopwords ~w(the a an and or of to in on for with at by from as is are was were be been it its this that
    these those how why what who when where will would can could should may might not no new into over after
    about than more most its their they them we our us you your his her he she than amid against between
    under during says say said report reports vs via up out s t de la el y en le les des un una)

  @headlines_per_category 6
  @theme_count 8

  @impl true
  def summarize(items, context, _options \\ []) do
    numbered_items = Enum.with_index(items, 1)
    themes = recurring_themes(numbered_items)

    {:ok,
     %Draft{
       title: title_for(themes),
       abstract: abstract_for(items, themes, context),
       body_markdown:
         Enum.join(
           [
             bottom_line_section(items, themes, context),
             themes_section(themes),
             category_sections(numbered_items),
             "## Analyst Note on Coverage\n\nThis edition was assembled by keyword frequency, without an analyst model. Theme counts reflect how often a term appears in headlines, not how important it is."
           ],
           "\n\n"
         ),
       generated_by: "Extractive keyword summarizer (offline)"
     }}
  end

  @doc "The most frequent headline terms, each with the numbers of the items that use it."
  @spec recurring_themes([{BookersSmallFarmCafe.Item.t(), pos_integer()}]) :: [
          {String.t(), [pos_integer()]}
        ]
  def recurring_themes(numbered_items) do
    numbered_items
    |> Enum.flat_map(fn {item, item_number} ->
      item.title |> headline_terms() |> Enum.uniq() |> Enum.map(&{&1, item_number})
    end)
    |> Enum.group_by(fn {term, _item_number} -> term end, fn {_term, item_number} ->
      item_number
    end)
    |> Enum.filter(fn {_term, item_numbers} -> length(item_numbers) >= 2 end)
    |> Enum.sort_by(fn {term, item_numbers} -> {-length(item_numbers), term} end)
    |> Enum.take(@theme_count)
  end

  defp headline_terms(headline) do
    headline
    |> String.downcase()
    |> String.split(~r/[^\p{L}\p{N}]+/u, trim: true)
    |> Enum.reject(&(&1 in @stopwords or String.length(&1) < 3 or String.match?(&1, ~r/^\d+$/)))
  end

  defp title_for([]), do: "Strategic Reading Digest"

  defp title_for(themes) do
    themes
    |> Enum.take(3)
    |> Enum.map_join(", ", fn {term, _item_numbers} -> String.capitalize(term) end)
    |> then(&"Strategic Reading Digest: #{&1}")
  end

  defp abstract_for(items, themes, context) do
    theme_phrase =
      case themes do
        [] ->
          "No term recurred across headlines."

        _ ->
          "The most frequent headline terms were " <>
            Enum.map_join(Enum.take(themes, 5), ", ", &elem(&1, 0)) <> "."
      end

    "#{length(items)} items from #{context.source_count} sources in the reporting window. #{theme_phrase}"
  end

  defp bottom_line_section(items, themes, context) do
    publishing_source_count = items |> Enum.map(& &1.source_id) |> Enum.uniq() |> length()

    lead_theme_sentence =
      case themes do
        [{lead_term, lead_item_numbers} | _rest] ->
          " The most repeated term was **#{lead_term}**, appearing in #{length(lead_item_numbers)} headlines (#{citations(lead_item_numbers)})."

        [] ->
          ""
      end

    "## Bottom Line\n\n#{length(items)} items were published by #{publishing_source_count} of #{context.source_count} sources read." <>
      lead_theme_sentence
  end

  defp themes_section([]),
    do: "## Recurring Themes\n\nNo term appeared in more than one headline."

  defp themes_section(themes) do
    table_rows =
      Enum.map_join(themes, "\n", fn {term, item_numbers} ->
        "| #{term} | #{length(item_numbers)} | #{citations(item_numbers)} |"
      end)

    "## Recurring Themes\n\n| Term | Headlines | Citations |\n|------|-----------|-----------|\n" <>
      table_rows
  end

  defp category_sections(numbered_items) do
    items_by_category =
      Enum.group_by(numbered_items, fn {item, _item_number} -> item.category end)

    Source.categories()
    |> Enum.filter(&Map.has_key?(items_by_category, &1))
    |> Enum.map_join("\n\n", fn category ->
      headline_lines =
        items_by_category
        |> Map.fetch!(category)
        |> Enum.take(@headlines_per_category)
        |> Enum.map_join("\n", fn {item, item_number} ->
          "- **#{item.source_name}:** #{item.title} [#{item_number}]"
        end)

      "## #{Source.category_label(category)}\n\n#{headline_lines}"
    end)
  end

  defp citations(item_numbers),
    do: item_numbers |> Enum.take(6) |> Enum.map_join(", ", &"[#{&1}]")
end
