defmodule BookersSmallFarmCafe.Summarizer do
  @moduledoc """
  Turns a numbered list of collected items into the analytic part of a
  briefing.

  Implementations cite items as `[n]`, where `n` is the item's 1-based
  position in the list they were given. The renderer turns those markers into
  links and appends the source list itself, so a summarizer never has to
  (and never gets to) invent a URL.
  """

  alias BookersSmallFarmCafe.Item

  defmodule Draft do
    @moduledoc "A summarizer's output."
    @enforce_keys [:title, :abstract, :body_markdown]
    defstruct [:title, :abstract, :body_markdown, :generated_by]

    @type t :: %__MODULE__{
            title: String.t(),
            abstract: String.t(),
            body_markdown: String.t(),
            generated_by: String.t() | nil
          }
  end

  @type context :: %{
          window_start: DateTime.t(),
          window_end: DateTime.t(),
          source_count: non_neg_integer()
        }

  @callback summarize([Item.t()], context(), keyword()) :: {:ok, Draft.t()} | {:error, term()}

  @doc "Looks up the implementation for a configured name."
  @spec implementation(:anthropic | :extractive | module()) :: module()
  def implementation(:anthropic), do: BookersSmallFarmCafe.Summarizer.Anthropic
  def implementation(:extractive), do: BookersSmallFarmCafe.Summarizer.Extractive
  def implementation(summarizer_module) when is_atom(summarizer_module), do: summarizer_module
end
