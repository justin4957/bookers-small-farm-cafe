defmodule BookersSmallFarmCafe.Scheduler do
  @moduledoc """
  Runs the pipeline on a fixed interval.

  Started by the application only when `schedule_enabled` is true
  (`CAFE_SCHEDULE_ENABLED=true`). The first run happens immediately; each
  later run covers the interval since the previous one, so consecutive
  briefings do not overlap.
  """

  use GenServer
  require Logger

  alias BookersSmallFarmCafe.Pipeline

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(options) do
    GenServer.start_link(__MODULE__, options, name: Keyword.get(options, :name, __MODULE__))
  end

  @impl true
  def init(options) do
    interval_hours = Keyword.fetch!(options, :interval_hours)
    send(self(), :run_briefing)

    {:ok,
     %{
       interval_milliseconds: interval_hours * 3_600_000,
       pipeline_options:
         Keyword.put(Keyword.get(options, :pipeline_options, []), :window_hours, interval_hours),
       run_pipeline: Keyword.get(options, :run_pipeline, &Pipeline.run/1)
     }}
  end

  @impl true
  def handle_info(:run_briefing, state) do
    case state.run_pipeline.(state.pipeline_options) do
      {:ok, result} -> Logger.info("Briefing written to #{result.path}")
      {:error, reason} -> Logger.error("Briefing run failed: #{inspect(reason)}")
    end

    Process.send_after(self(), :run_briefing, state.interval_milliseconds)
    {:noreply, state}
  end
end
