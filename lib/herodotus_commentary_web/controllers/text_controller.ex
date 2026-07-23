defmodule HerodotusCommentaryWeb.TextController do
  use HerodotusCommentaryWeb, :controller

  def show(conn, %{"cts_urn" => full_urn}) do
    partial_urn = String.replace_leading(full_urn, "urn:cts:greekLit:", "")

    case HerodotusCommentary.Texts.get_chapter(partial_urn) do
      {:ok, chapter} ->
        comments = HerodotusCommentary.Commentary.get_comments_for_chapter(partial_urn)
        collections = HerodotusCommentary.Texts.collections()
        render(conn, :show, chapter: chapter, comments: comments, collections: collections)

      :error ->
        conn
        |> put_status(:not_found)
        |> put_view(HerodotusCommentaryWeb.ErrorHTML)
        |> render(:"404")
    end
  end
end
