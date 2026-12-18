defmodule Mix.Tasks.Cafe.Site do
  @shortdoc "Builds the static website from the briefing archive"

  @moduledoc """
  Renders every briefing in the archive into a static site.

      mix cafe.site
      mix cafe.site --briefings briefings --output _site

  Deploy the output with `npx wrangler deploy`.
  """

  use Mix.Task

  @impl Mix.Task
  def run(command_line_arguments) do
    {parsed_options, _positional, _invalid} =
      OptionParser.parse(command_line_arguments, strict: [briefings: :string, output: :string])

    briefings_dir =
      parsed_options[:briefings] ||
        Application.get_env(:bookers_small_farm_cafe, :output_dir, "briefings")

    site_dir = parsed_options[:output] || "_site"

    {:ok, briefing_count} = BookersSmallFarmCafe.SiteBuilder.build(briefings_dir, site_dir)
    Mix.shell().info("Built #{site_dir}/ with #{briefing_count} briefings")
  end
end
