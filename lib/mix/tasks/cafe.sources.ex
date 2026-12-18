defmodule Mix.Tasks.Cafe.Sources do
  @shortdoc "Lists sources and checks that each one is readable"

  @moduledoc """
  Fetches every source once and prints its status and item count.

      mix cafe.sources
  """

  use Mix.Task

  alias BookersSmallFarmCafe.Source

  @impl Mix.Task
  def run(_command_line_arguments) do
    Mix.Task.run("app.start")
    source_statuses = BookersSmallFarmCafe.check_sources()

    Enum.each(source_statuses, fn {source, status} ->
      status_text =
        case status do
          {:ok, item_count} ->
            "ok    #{String.pad_leading(Integer.to_string(item_count), 3)} items"

          {:error, reason} ->
            "FAIL  #{inspect(reason, limit: 3, printable_limit: 80)}"
        end

      Mix.shell().info(
        "#{String.pad_trailing(source.id, 24)} #{String.pad_trailing(Source.category_label(source.category), 32)} #{status_text}"
      )
    end)

    readable_count = Enum.count(source_statuses, &match?({_source, {:ok, _count}}, &1))
    Mix.shell().info("\n#{readable_count}/#{length(source_statuses)} sources readable")
  end
end
