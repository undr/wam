defmodule WAM.MixProject do
  use Mix.Project

  def project do
    [
      app: :wam,
      version: "0.3.1",
      elixir: "~> 1.18",
      start_permanent: Mix.env() == :prod,
      name: "WAM",
      source_url: "https://github.com/undr/wam",
      description: description(),
      package: package(),
      docs: docs(),
      deps: deps()
    ]
  end

  def docs do
    [
      main: "WAM",
      extras: ["README.md"]
    ]
  end

  def package do
    [
      maintainers: ["Andrei Lepeshkin"],
      licenses: ["MIT"],
      links: %{"GitHub" => "https://github.com/undr/wam"}
    ]
  end

  def description do
    "Pure Elixir implementation of Walker's Alias Method (WAM). It's method for performing weighted random sampling."
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:ex_doc, ">= 0.0.0", only: :dev, runtime: false}
    ]
  end
end
