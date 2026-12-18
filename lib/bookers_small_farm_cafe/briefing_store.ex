defmodule BookersSmallFarmCafe.BriefingStore do
  @moduledoc "Writes rendered briefings to the output directory."

  @spec write(String.t(), String.t(), String.t(), String.t()) ::
          {:ok, Path.t()} | {:error, term()}
  def write(output_dir, briefing_id, title, briefing_markdown) do
    output_path = Path.join(output_dir, "#{briefing_id}-#{slugify(title)}.md")

    with :ok <- File.mkdir_p(output_dir),
         :ok <- File.write(output_path, briefing_markdown) do
      {:ok, output_path}
    end
  end

  @doc "Lowercase, hyphenated, at most eight words."
  @spec slugify(String.t()) :: String.t()
  def slugify(title) do
    title
    |> String.downcase()
    |> String.split(~r/[^a-z0-9]+/, trim: true)
    |> Enum.take(8)
    |> Enum.join("-")
  end
end
