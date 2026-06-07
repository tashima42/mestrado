defmodule DealsWeb.HomeLive do
  use DealsWeb, :live_view

  def mount(_params, _session, socket) do
    form = to_form(%{"user_id" => "", "tipo" => ""}, as: :identificacao)
    {:ok, assign(socket, form: form)}
  end

  def handle_event("validate", %{"identificacao" => params}, socket) do
    form = to_form(params, as: :identificacao)
    {:noreply, assign(socket, form: form)}
  end

  def handle_event("submit", %{"identificacao" => %{"user_id" => uid, "tipo" => tipo}}, socket) do
    path =
      case tipo do
        "loja" -> ~p"/loja?#{[user_id: uid, tipo: tipo]}"
        _ -> ~p"/dashboard?#{[user_id: uid, tipo: tipo]}"
      end

    {:noreply, push_navigate(socket, to: path)}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div>
        <h1>Promoções</h1>

        <.form for={@form} id="identificacao-form" phx-change="validate" phx-submit="submit">
          <.input
            field={@form[:user_id]}
            type="text"
            label="ID do usuário"
            placeholder="Digite seu ID"
          />

          <.input
            field={@form[:tipo]}
            type="select"
            label="Tipo"
            options={[{"Selecione...", ""}, {"Usuário", "usuario"}, {"Loja", "loja"}]}
          />

          <.button variant="primary" type="submit">Entrar</.button>
        </.form>
      </div>
    </Layouts.app>
    """
  end
end
