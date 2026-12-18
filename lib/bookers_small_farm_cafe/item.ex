defmodule BookersSmallFarmCafe.Item do
  @moduledoc "One article, report or forecasting question taken from a source."

  @enforce_keys [:source_id, :source_name, :category, :title, :link]
  defstruct [
    :source_id,
    :source_name,
    :category,
    :title,
    :link,
    :published_at,
    summary: "",
    region: "Global"
  ]

  @type t :: %__MODULE__{
          source_id: String.t(),
          source_name: String.t(),
          category: BookersSmallFarmCafe.Source.category(),
          title: String.t(),
          link: String.t(),
          published_at: DateTime.t() | nil,
          summary: String.t(),
          region: String.t()
        }
end
