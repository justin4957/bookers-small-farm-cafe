defmodule BookersSmallFarmCafe.HttpClient do
  @moduledoc """
  The single place the app talks to the network.

  Everything that makes requests takes `:http_get` / `:http_post` functions
  with these signatures, so tests (or another transport) can be swapped in
  without mocks.
  """

  @user_agent "BookersSmallFarmCafe/0.1 (periodic strategic briefing reader)"

  @type headers :: [{String.t(), String.t()}]
  @type response :: {:ok, %{status: pos_integer(), body: String.t()}} | {:error, term()}
  @type http_get :: (String.t(), headers() -> response())
  @type http_post :: (String.t(), headers(), iodata() -> response())

  @spec get(String.t(), headers()) :: response()
  def get(url, headers \\ []) do
    url
    |> Req.get(
      headers: [{"user-agent", @user_agent} | headers],
      receive_timeout: 20_000,
      retry: :transient,
      max_retries: 2,
      decode_body: false
    )
    |> to_response()
  end

  @spec post(String.t(), headers(), iodata()) :: response()
  def post(url, headers, request_body) do
    url
    |> Req.post(
      headers: [{"user-agent", @user_agent} | headers],
      body: request_body,
      receive_timeout: 180_000,
      retry: :transient,
      max_retries: 2,
      decode_body: false
    )
    |> to_response()
  end

  # Only status and body leave this module; request headers (which may carry
  # an API key) are never returned or logged.
  defp to_response({:ok, %Req.Response{status: status, body: body}}),
    do: {:ok, %{status: status, body: body}}

  defp to_response({:error, exception}), do: {:error, {:transport, Exception.message(exception)}}
end
