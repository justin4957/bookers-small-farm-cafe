defmodule BookersSmallFarmCafe.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    Supervisor.start_link(scheduler_children(),
      strategy: :one_for_one,
      name: BookersSmallFarmCafe.Supervisor
    )
  end

  defp scheduler_children do
    if Application.get_env(:bookers_small_farm_cafe, :schedule_enabled, false) do
      [
        {BookersSmallFarmCafe.Scheduler,
         interval_hours:
           Application.fetch_env!(:bookers_small_farm_cafe, :schedule_interval_hours)}
      ]
    else
      []
    end
  end
end
