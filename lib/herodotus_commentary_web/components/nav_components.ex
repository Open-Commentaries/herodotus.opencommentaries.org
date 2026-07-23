defmodule HerodotusCommentaryWeb.NavComponents do
  use Phoenix.Component

  attr :collection, :map, required: true
  attr :current_urn, :string, required: true

  def nav_collection(assigns) do
    ~H"""
    <li>
      <details open={String.starts_with?(@current_urn, @collection.urn)}>
        <summary class="font-semibold">{@collection.title}</summary>
        <ul>
          <%= for book <- @collection.books do %>
            <.nav_book book={book} current_urn={@current_urn} />
          <% end %>
        </ul>
      </details>
    </li>
    """
  end

  attr :book, :map, required: true
  attr :current_urn, :string, required: true

  def nav_book(assigns) do
    ~H"""
    <li>
      <details open={book_open?(@current_urn, @book["urn"])}>
        <summary>Book {@book["n"]}</summary>
        <ul>
          <%= for chapter <- @book["chapters"] do %>
            <.nav_chapter chapter={chapter} book_n={@book["n"]} current_urn={@current_urn} />
          <% end %>
        </ul>
      </details>
    </li>
    """
  end

  attr :chapter, :map, required: true
  attr :book_n, :string, required: true
  attr :current_urn, :string, required: true

  def nav_chapter(assigns) do
    ~H"""
    <li>
      <a
        href={"/" <> @chapter["urn"]}
        class={if @chapter["urn"] == @current_urn, do: "menu-active", else: ""}
      >
        {@book_n}.{@chapter["n"]}
      </a>
    </li>
    """
  end

  # A chapter urn like "...:10.1" must not be treated as belonging to book
  # "1" just because "10.1" starts with the string "1" — require the
  # book urn to be followed by a "." boundary (or be an exact match).
  defp book_open?(current_urn, book_urn) do
    current_urn == book_urn or String.starts_with?(current_urn, book_urn <> ".")
  end
end
