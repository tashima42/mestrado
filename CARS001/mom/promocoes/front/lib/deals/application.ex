defmodule Deals.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      DealsWeb.Telemetry,
      {DNSCluster, query: Application.get_env(:deals, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Deals.PubSub},
      # Start a worker by calling: Deals.Worker.start_link(arg)
      # {Deals.Worker, arg},
      # Start to serve requests, typically the last entry
      DealsWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Deals.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    DealsWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
