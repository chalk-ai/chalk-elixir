defmodule Chalk.QueryTest do
  use ExUnit.Case, async: true

  defmodule Stub do
    def send_request(%{body: %{inputs: {status, body}}}, _client) do
      {:ok, %Tesla.Env{status: status, body: body}}
    end

    defdelegate handle_response(response, mapper), to: Chalk
  end

  test "only matching 503s include startup guidance" do
    for {status, body, hint} <- [
          {503, "NO HEALTHY UPSTREAM", true},
          {503, "proxy: upstream connect error", true},
          {502, "no healthy upstream", false},
          {503, "unavailable", false},
          {503, %{"message" => "suspended", "detail" => "suspended"}, false},
          {503, %{"detail" => "no healthy upstream", "trace" => "abc"}, true},
          {503, String.duplicate("x", 512) <> "no healthy upstream", false}
        ] do
      params = %{inputs: {status, body}, outputs: []}
      assert {:error, result} = Chalk.Query.online(params, %{client: Stub})

      if hint do
        assert %{
                 "status" => 503,
                 "message" =>
                   "This query engine is scaling up from zero. Please retry in a moment."
               } = result

        if is_map(body), do: assert(result["trace"] == body["trace"])
      else
        assert result == body
      end
    end
  end
end
