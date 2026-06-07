defmodule DealsWeb.LojaLive do
  use DealsWeb, :live_view

  alias Deals.DealsApi

  def mount(_params, _session, socket) do
    form = to_form(%{"title" => "", "category" => ""}, as: :deal)
    {:ok, assign(socket, form: form, result: nil)}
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
    </Layouts.app>
    """
  end
end
