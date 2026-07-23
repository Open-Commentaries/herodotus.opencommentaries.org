defmodule HerodotusCommentaryWeb.PageControllerTest do
  use HerodotusCommentaryWeb.ConnCase

  test "GET /", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert html_response(conn, 200) =~ "Herodotus"
  end
end
