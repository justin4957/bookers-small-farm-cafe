defmodule BookersSmallFarmCafe.Source do
  @moduledoc """
  A publication the cafe reads from.

  `format` decides which parser handles the response body:

    * `:feed` - RSS 2.0, RSS 1.0 (RDF) or Atom
    * `:metaculus` - the Metaculus public posts API (JSON)

  `region` is the publisher's home region or focus (e.g. "Europe",
  "Asia-Pacific", "Global"), used to show the briefing's geographic spread.
  """

  @enforce_keys [:id, :name, :url, :category]
  defstruct [:id, :name, :url, :category, format: :feed, region: "Global"]

  @type format :: :feed | :metaculus
  @type category ::
          :think_tank
          | :defense_security
          | :foreign_affairs
          | :government
          | :osint
          | :forecasting
          | :economics

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          url: String.t(),
          category: category(),
          format: format(),
          region: String.t()
        }

  @category_labels %{
    think_tank: "Think Tanks & Policy Research",
    defense_security: "Defense & Security",
    foreign_affairs: "Foreign Affairs & Diplomacy",
    government: "Governments & Multilateral Bodies",
    osint: "Open-Source Investigation",
    forecasting: "Forecasting",
    economics: "Geoeconomics"
  }

  @doc "Human-readable heading for a source category."
  @spec category_label(category()) :: String.t()
  def category_label(category), do: Map.fetch!(@category_labels, category)

  @doc "All categories in display order."
  @spec categories() :: [category()]
  def categories,
    do: [
      :think_tank,
      :defense_security,
      :foreign_affairs,
      :government,
      :osint,
      :economics,
      :forecasting
    ]
end
