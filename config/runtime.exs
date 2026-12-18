import Config

# Every setting can be overridden from the environment so the scheduler can be
# started on a server without editing config files.
environment_overrides =
  [
    output_dir: System.get_env("CAFE_OUTPUT_DIR"),
    anthropic_model: System.get_env("CAFE_MODEL"),
    window_hours: System.get_env("CAFE_WINDOW_HOURS") |> then(&(&1 && String.to_integer(&1))),
    summarizer:
      case System.get_env("CAFE_SUMMARIZER") do
        "anthropic" -> :anthropic
        "extractive" -> :extractive
        _unset_or_unknown -> nil
      end,
    schedule_enabled: System.get_env("CAFE_SCHEDULE_ENABLED") |> then(&(&1 && &1 == "true")),
    schedule_interval_hours:
      System.get_env("CAFE_SCHEDULE_INTERVAL_HOURS") |> then(&(&1 && String.to_integer(&1)))
  ]
  |> Enum.reject(fn {_setting, value} -> is_nil(value) end)

if environment_overrides != [] do
  config :bookers_small_farm_cafe, environment_overrides
end
