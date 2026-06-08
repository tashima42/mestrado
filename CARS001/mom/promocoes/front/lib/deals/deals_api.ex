defmodule Deals.DealsApi do
  def add_category(user_id, category) do
    case Req.post("http://localhost:8790/client/category/#{category}",
           headers: [{"client-id", user_id}]
         ) do
      {:ok, %{status: 200}} -> {:ok, category}
      {:ok, %{status: status}} -> {:error, "API returned #{status}"}
      {:error, reason} -> {:error, reason}
    end
  end

  def remove_category(user_id, category) do
    case Req.delete("http://localhost:8790/client/category/#{category}",
           headers: [{"client-id", user_id}]
         ) do
      {:ok, %{status: 200}} -> {:ok, category}
      {:ok, %{status: status}} -> {:error, "API returned #{status}"}
      {:error, reason} -> {:error, reason}
    end
  end

  def stream_notifications(user_id, pid) do
    Task.start(fn ->
      Req.get("http://localhost:8790/notifications",
        headers: [{"client-id", user_id}],
        receive_timeout: :infinity,
        into: fn {:data, chunk}, acc ->
          require Logger
          Logger.debug("[SSE] raw chunk: #{inspect(chunk)}")

          parsed = parse_sse_chunk(chunk)
          Logger.debug("[SSE] parsed events: #{inspect(parsed)}")

          Enum.each(parsed, fn event ->
            Logger.debug("[SSE] sending event to LiveView: #{inspect(event)}")
            send(pid, {:sse_event, event})
          end)

          {:cont, acc}
        end
      )
    end)
  end

  def list_deals() do
    case Req.get("http://localhost:8790/deals") do
      {:ok, %{status: 200, body: body}} -> {:ok, body["deals"]}
      {:ok, %{status: status}} -> {:error, "API returned #{status}"}
      {:error, reason} -> {:error, reason}
    end
  end

  defp parse_sse_chunk(chunk) do
    chunk
    |> String.split("\n\n", trim: true)
    |> Enum.flat_map(fn line ->
      case Jason.decode(line) do
        {:ok, event} -> [event]
        _ -> []
      end
    end)
  end

  def vote_on_deal(deal_id, up) do
    case Req.post("http://localhost:8790/deal/vote",
           json: %{id: deal_id, up: up}
         ) do
      {:ok, %{status: 200}} -> {:ok, deal_id}
      {:ok, %{status: status}} -> {:error, "API returned #{status}"}
      {:error, reason} -> {:error, reason}
    end
  end

  def register_store(id, email) do
    case Req.post("http://localhost:8790/store",
           json: %{id: id, email: email}
         ) do
      {:ok, %{status: 200}} -> {:ok, id}
      {:ok, %{status: status}} -> {:error, "API returned #{status}"}
      {:error, reason} -> {:error, reason}
    end
  end

  def add_deal(title, category) do
    body = Jason.encode!(%{titulo: title, categoria: category, destaque: false})
    signature = sign(body)

    case Req.post("http://localhost:8790/deal",
           body: body,
           headers: [{"content-type", "application/json"}, {"x-signature", signature}]
         ) do
      {:ok, %{status: 200}} -> {:ok, title}
      {:ok, %{status: status}} -> {:error, "API returned #{status}"}
      {:error, reason} -> {:error, reason}
    end
  end

  defp sign(data) do
    private_key = load_private_key()
    # hash = :crypto.hash(:sha256, data)
    signature = :public_key.sign(data, :sha256, private_key)
    Base.encode64(signature)
  end

  defp load_private_key do
    path = Application.fetch_env!(:deals, :private_key_path)
    pem = File.read!(path)
    [pem_entry] = :public_key.pem_decode(pem)
    :public_key.pem_entry_decode(pem_entry)
  end
end
