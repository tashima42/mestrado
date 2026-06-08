defmodule DealsWeb.Dashboard do
  require Logger
  use DealsWeb, :live_view

  def mount(%{"user_id" => uid, "tipo" => tipo}, _session, socket) do
    user = %{"id" => uid, "tipo" => tipo}

    if connected?(socket) do
      Deals.DealsApi.stream_notifications(uid, self())
    end

    promos = []
    categorias = []

    {:ok,
     socket
     |> assign(user: user)
     |> stream(:promos, promos)
     |> stream(:categorias, categorias)}
  end

  # def handle_event("validate", %{"identificacao" => params}, socket) do
  #   form = to_form(params, as: :identificacao)
  #   {:noreply, assign(socket, form: form)}
  # end

  def handle_event("adicionar_categoria", %{"nome" => nome}, socket) do
    user_id = socket.assigns.user["id"]

    case Deals.DealsApi.add_category(user_id, nome) do
      {:ok, _} ->
        categoria = %{id: nome, nome: nome}
        {:noreply, stream_insert(socket, :categorias, categoria)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Erro ao adicionar categoria: #{reason}")}
    end
  end

  def handle_event("remover_categoria", %{"nome" => nome}, socket) do
    user_id = socket.assigns.user["id"]

    case Deals.DealsApi.remove_category(user_id, nome) do
      {:ok, _} ->
        categoria = %{id: nome, nome: nome}
        {:noreply, stream_delete(socket, :categorias, categoria)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Erro ao remover categoria: #{reason}")}
    end
  end

  def handle_event("load_all_deals", _, socket) do
    case Deals.DealsApi.list_deals() do
      {:ok, deals} ->
        {:noreply,
         Enum.reduce(deals, socket, fn deal, acc ->
           stream_insert(acc, :promos, to_promo(deal))
         end)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Erro ao carregar todas as promos: #{reason}")}
    end
  end

  def handle_event("votar", %{"id" => id, "up" => up}, socket) do
    case Deals.DealsApi.vote_on_deal(id, up == "true") do
      {:ok, _} -> {:noreply, socket}
      {:error, reason} -> {:noreply, put_flash(socket, :error, "Erro ao votar: #{reason}")}
    end
  end

  def handle_info({:sse_event, %{"event" => "verified-promo", "promocao" => promo}}, socket) do
    require Logger
    Logger.debug("[Dashboard] inserting promo into stream: #{inspect(promo)}")

    item = to_promo(promo)

    {:noreply, stream_insert(socket, :promos, item, at: 0)}
  end

  def handle_info({:sse_event, event}, socket) do
    require Logger
    Logger.debug("[Dashboard] ignoring SSE event: #{inspect(event)}")
    {:noreply, socket}
  end

  defp to_promo(promo) do
    %{
      id: promo["id"],
      titulo: promo["titulo"],
      categoria: promo["categoria"],
      destaque: promo["destaque"] == true
    }
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div>
        <div id="interesses">
          <p>Categorias</p>
          <form id="form-categoria" phx-submit="adicionar_categoria">
            <input type="text" name="nome" placeholder="Type here" class="input" />
            <.button variant="primary" id="adicionar-categoria" type="submit">
              Adicionar interesse
            </.button>
          </form>
          <div id="categorias" phx-update="stream" class="flex flex-row flex-wrap gap-2">
            <div :for={{id, categoria} <- @streams.categorias} id={id}>
              <button
                class="btn btn-square"
                phx-click="remover_categoria"
                phx-value-nome={categoria.nome}
              >
                <span>{categoria.nome}</span>
                <svg
                  viewBox="0 0 1024 1024"
                  fill="#000000"
                  class="size-[1.2em]"
                  version="1.1"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <g stroke-width="0"></g>
                  <g stroke-linecap="round" stroke-linejoin="round"></g>
                  <g>
                    <path
                      d="M512 897.6c-108 0-209.6-42.4-285.6-118.4-76-76-118.4-177.6-118.4-285.6 0-108 42.4-209.6 118.4-285.6 76-76 177.6-118.4 285.6-118.4 108 0 209.6 42.4 285.6 118.4 157.6 157.6 157.6 413.6 0 571.2-76 76-177.6 118.4-285.6 118.4z m0-760c-95.2 0-184.8 36.8-252 104-67.2 67.2-104 156.8-104 252s36.8 184.8 104 252c67.2 67.2 156.8 104 252 104 95.2 0 184.8-36.8 252-104 139.2-139.2 139.2-364.8 0-504-67.2-67.2-156.8-104-252-104z"
                      fill=""
                    >
                    </path>
                    <path d="M707.872 329.392L348.096 689.16l-31.68-31.68 359.776-359.768z" fill="">
                    </path>
                    <path d="M328 340.8l32-31.2 348 348-32 32z" fill=""></path>
                  </g>
                </svg>
              </button>
            </div>
          </div>
        </div>

        <div>
          <p>Promoções</p>
          <button class="btn btn-square" phx-click="load_all_deals">
            Carregar todas as promoções
          </button>
          <ul id="promos" phx-update="stream" class="list bg-base-100 rounded-box shadow-md">
            <li :for={{id, promo} <- @streams.promos} id={id} class="list-row">
              <div></div>
              <div class="indicator">
                <span :if={promo.destaque} class="indicator-middle badge badge-warning">
                  Hot deal 🔥
                </span>
                <div>{promo.titulo}</div>
              </div>
              <div class="text-xs uppercase font-semibold opacity-60">{promo.categoria}</div>
              <button
                class="btn btn-square btn-ghost"
                phx-click="votar"
                phx-value-id={promo.id}
                phx-value-up="true"
              >
                <svg
                  viewBox="0 0 24 24"
                  class="size-[1.2em]"
                  fill="none"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <g stroke-width="0"></g>
                  <g stroke-linecap="round" stroke-linejoin="round"></g>
                  <g>
                    <path
                      d="M12.0703 22V2"
                      stroke="#000000"
                      stroke-width="1.5"
                      stroke-linecap="round"
                      stroke-linejoin="round"
                    >
                    </path>

                    <path
                      d="M5 8L10 2.84009C10.2571 2.5677 10.5671 2.35047 10.911 2.20215C11.2549 2.05383 11.6255 1.97754 12 1.97754C12.3745 1.97754 12.7451 2.05383 13.089 2.20215C13.4329 2.35047 13.7429 2.5677 14 2.84009L19 8"
                      stroke="#000000"
                      stroke-width="1.5"
                      stroke-linecap="round"
                      stroke-linejoin="round"
                    >
                    </path>
                  </g>
                </svg>
              </button>
              <button
                class="btn btn-square btn-ghost"
                phx-click="votar"
                phx-value-id={promo.id}
                phx-value-up="false"
              >
                <svg
                  viewBox="0 0 24 24"
                  fill="none"
                  class="size-[1.2em]"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <g stroke-width="0"></g>
                  <g stroke-linecap="round" stroke-linejoin="round"></g>
                  <g>
                    <path
                      d="M11.9297 2V22"
                      stroke="#000000"
                      stroke-width="1.5"
                      stroke-linecap="round"
                      stroke-linejoin="round"
                    >
                    </path>

                    <path
                      d="M19 16L14 21.1599C13.7437 21.4336 13.434 21.6519 13.0899 21.801C12.7459 21.9502 12.375 22.0271 12 22.0271C11.625 22.0271 11.2541 21.9502 10.9101 21.801C10.566 21.6519 10.2563 21.4336 10 21.1599L5 16"
                      stroke="#000000"
                      stroke-width="1.5"
                      stroke-linecap="round"
                      stroke-linejoin="round"
                    >
                    </path>
                  </g>
                </svg>
              </button>
            </li>
          </ul>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
