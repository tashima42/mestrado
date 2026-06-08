defmodule DealsWeb.LojaLive do
  use DealsWeb, :live_view

  alias Deals.DealsApi

  def mount(%{"user_id" => uid}, _session, socket) do
    email = "store@store.com"
    store_form = to_form(%{"id" => uid, "email" => email}, as: :store)
    form = to_form(%{"title" => "", "category" => ""}, as: :deal)

    DealsApi.register_store(uid, email)

    {:ok,
     socket |> assign(form: form, result: nil) |> assign(store_form: store_form, result_loja: nil)}
  end

  def handle_event("validate", %{"deal" => params}, socket) do
    form = to_form(params, as: :deal)
    {:noreply, assign(socket, form: form)}
  end

  def handle_event("submit", %{"deal" => %{"title" => title, "category" => category}}, socket) do
    case DealsApi.add_deal(title, category) do
      {:ok, _} ->
        form = to_form(%{"title" => "", "category" => ""}, as: :deal)

        {:noreply,
         assign(socket,
           form: form,
           result: {:ok, "Promoção \"#{title}\" adicionada com sucesso!"}
         )}

      {:error, reason} ->
        {:noreply, assign(socket, result: {:error, "Erro: #{reason}"})}
    end
  end

  def handle_event("validate", %{"store" => params}, socket) do
    store_form = to_form(params, as: :store)
    {:noreply, assign(socket, store_form: store_form)}
  end

  def handle_event("submit", %{"store" => %{"id" => id, "email" => email}}, socket) do
    case(DealsApi.register_store(id, email)) do
      {:ok, _} ->
        store_form = to_form(%{"id" => id, "email" => email}, as: :store)

        {:noreply,
         assign(socket,
           store_form: store_form,
           result_loja: {:ok, "Loja atualizada ou registrada com sucesso!"}
         )}

      {:error, reason} ->
        {:noreply, assign(socket, result_loja: {:error, "Erro: #{reason}"})}
    end
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div>
        <h1 class="text-2xl font-bold mb-6">Adicionar Promoção</h1>

        <%= if @result do %>
          <div class={[
            "mb-4 p-3 rounded",
            if(elem(@result, 0) == :ok,
              do: "bg-green-100 text-green-800",
              else: "bg-red-100 text-red-800"
            )
          ]}>
            {elem(@result, 1)}
          </div>
        <% end %>

        <.form for={@form} id="deal-form" phx-change="validate" phx-submit="submit">
          <.input
            field={@form[:title]}
            type="text"
            label="Título da promoção"
            placeholder="Ex: 50% off em eletrônicos"
          />

          <.input
            field={@form[:category]}
            type="text"
            label="Categoria"
            placeholder="Ex: eletrônicos"
          />

          <.button type="submit" variant="primary">Adicionar Promoção</.button>
        </.form>
      </div>

      <div>
        <h1 class="text-2xl font-bold mb-6">Atualizar loja</h1>

        <%= if @result_loja do %>
          <div class={[
            "mb-4 p-3 rounded",
            if(elem(@result_loja, 0) == :ok,
              do: "bg-green-100 text-green-800",
              else: "bg-red-100 text-red-800"
            )
          ]}>
            {elem(@result_loja, 1)}
          </div>
        <% end %>

        <.form for={@store_form} id="store-form" phx-change="validate" phx-submit="submit">
          <.input
            field={@store_form[:id]}
            type="text"
            label="ID"
            placeholder="1"
            disabled
          />

          <.input
            field={@store_form[:email]}
            type="text"
            label="Email"
            placeholder="store@store.com"
          />

          <.button type="submit" variant="primary">Atualizar loja</.button>
        </.form>
      </div>
    </Layouts.app>
    """
  end
end
