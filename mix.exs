defmodule BookersSmallFarmCafe.MixProject do
  use Mix.Project

  def project do
    [
      app: :bookers_small_farm_cafe,
      version: "0.1.0",
      elixir: "~> 1.18",
      start_permanent: Mix.env() == :prod,
      elixirc_paths: elixirc_paths(Mix.env()),
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger],
      mod: {BookersSmallFarmCafe.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_environment), do: ["lib"]

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:req, "~> 0.5"},
      {:saxy, "~> 1.6"},
      {:jason, "~> 1.4"},
      {:earmark, "~> 1.4"}
    ]
  end
end
