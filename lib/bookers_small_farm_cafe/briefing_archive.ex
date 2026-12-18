defmodule BookersSmallFarmCafe.BriefingArchive do
  @moduledoc """
  Reads the briefing Markdown files written by `BriefingStore` back into
  structs, newest first. The site builder works only from this archive, so
  the site can be rebuilt at any time without re-fetching anything.
  """

  defmodule Entry do
    @moduledoc "One archived briefing."
    defstruct [
      :id,
      :slug,
      :title,
      :subtitle,
      :date,
      :classification,
      :author,
      :abstract,
      :body_markdown
    ]

    @type t :: %__MODULE__{
            id: String.t(),
            slug: String.t(),
            title: String.t(),
            subtitle: String.t(),
            date: String.t(),
            classification: String.t(),
            author: String.t(),
            abstract: String.t(),
            body_markdown: String.t()
          }
  end

  @spec list(Path.t()) :: [Entry.t()]
  def list(briefings_dir) do
    briefings_dir
    |> Path.join("*.md")
    |> Path.wildcard()
    |> Enum.map(&read_entry/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1.id, :desc)
  end

  @doc "Parses one briefing file; returns nil when it has no frontmatter or id."
  @spec read_entry(Path.t()) :: Entry.t() | nil
  def read_entry(briefing_path) do
    with "---\n" <> after_opening_fence <- File.read!(briefing_path),
         [frontmatter_text, body_markdown] <-
           String.split(after_opening_fence, "\n---\n", parts: 2),
         frontmatter = parse_frontmatter(frontmatter_text),
         id when is_binary(id) <- frontmatter["id"] do
      %Entry{
        id: id,
        slug: Path.basename(briefing_path, ".md"),
        title: Map.get(frontmatter, "title", id),
        subtitle: Map.get(frontmatter, "subtitle", ""),
        date: Map.get(frontmatter, "date", ""),
        classification: Map.get(frontmatter, "classification", ""),
        author: Map.get(frontmatter, "author", ""),
        abstract: Map.get(frontmatter, "abstract", ""),
        body_markdown: String.trim(body_markdown)
      }
    else
      _not_a_briefing -> nil
    end
  end

  defp parse_frontmatter(frontmatter_text) do
    frontmatter_text
    |> String.split("\n", trim: true)
    |> Enum.flat_map(fn frontmatter_line ->
      case String.split(frontmatter_line, ": ", parts: 2) do
        [key, value] -> [{String.trim(key), String.trim(value)}]
        _no_value -> []
      end
    end)
    |> Map.new()
  end
end
