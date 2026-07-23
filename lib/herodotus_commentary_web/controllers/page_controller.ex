defmodule HerodotusCommentaryWeb.PageController do
  use HerodotusCommentaryWeb, :controller

  def home(conn, _params) do
    collections = HerodotusCommentary.Texts.collections()
    render(conn, :home, collections: collections)
  end
end
