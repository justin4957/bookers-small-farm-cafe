import Config

config :bookers_small_farm_cafe,
  output_dir: "briefings",
  window_hours: 24,
  summarizer: :anthropic,
  anthropic_model: "claude-haiku-5-5",
  schedule_enabled: false,
  schedule_interval_hours: 24

import_config "#{config_env()}.exs"
