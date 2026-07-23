defmodule HerodotusCommentary.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      HerodotusCommentaryWeb.Telemetry,
      {DNSCluster, query: Application.get_env(:herodotus_commentary, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: HerodotusCommentary.PubSub},
      # Start a worker by calling: HerodotusCommentary.Worker.start_link(arg)
      # {HerodotusCommentary.Worker, arg},
      # Start to serve requests, typically the last entry
      HerodotusCommentaryWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: HerodotusCommentary.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    HerodotusCommentaryWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
