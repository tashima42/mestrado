defmodule DealsWeb.PageController do
  use DealsWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
