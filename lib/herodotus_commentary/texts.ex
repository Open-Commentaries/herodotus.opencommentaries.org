defmodule HerodotusCommentary.Texts do
  require Logger

  @json_dir "priv/static/json/tlg0016"

  # work_id => display title
  @collection_titles %{"tlg001" => "Histories"}

  # Guards against path traversal: partial_urn ends up embedded in a
  # Path.join/File.ls call below, so reject anything but the characters a
  # real CTS URN segment can contain (no "/", "..", or encoded separators).
  @valid_urn ~r/^[\w.:@-]+$/

  def collections do
    @collection_titles
    |> Enum.map(fn {work_id, title} -> load_collection(work_id, title) end)
    |> Enum.reject(&is_nil/1)
  end

  # Accepts a partial URN like "tlg0016.tlg001.perseus-grc2:1.1".
  # Returns {:ok, chapter_data} or :error.
  def get_chapter(partial_urn) do
    with true <- Regex.match?(@valid_urn, partial_urn),
         [work_version, n] <- String.split(partial_urn, ":", parts: 2),
         [_author, work_id, _version] <- String.split(work_version, "."),
         path when not is_nil(path) <- json_path_for(work_version),
         {:ok, data} <- File.read(path),
         {:ok, decoded} <- Jason.decode(data),
         chapter when not is_nil(chapter) <- find_chapter(decoded["textparts"], decoded["urn"], n) do
      elements = elements_for_chapter(decoded, chapter)

      {:ok,
       %{
         title: Map.get(@collection_titles, work_id, work_id),
         urn: chapter["urn"],
         textpart: chapter,
         elements: elements
       }}
    else
      _ -> :error
    end
  end

  defp find_chapter(textparts, doc_urn, n) do
    target_urn = "#{doc_urn}:#{n}"
    Enum.find(textparts, &(&1["urn"] == target_urn and &1["subtype"] == "chapter"))
  end

  # Elements are attached to whichever textpart directly contains them —
  # for Herodotus that's the "section" div, not the "chapter" div — so we
  # gather every section under this chapter (by location prefix) plus any
  # elements attached to the chapter div itself.
  defp elements_for_chapter(decoded, chapter) do
    location_prefix = chapter["location"]
    prefix_len = length(location_prefix)

    section_indices =
      decoded["textparts"]
      |> Enum.filter(fn tp ->
        tp["subtype"] == "section" and Enum.take(tp["location"], prefix_len) == location_prefix
      end)
      |> Enum.map(& &1["index"])

    index_set = MapSet.new([chapter["index"] | section_indices])

    Enum.filter(decoded["elements"], &MapSet.member?(index_set, &1["textpart_index"]))
  end

  defp json_path_for(work_version) do
    # work_version is e.g. "tlg0016.tlg001.perseus-grc2"
    case String.split(work_version, ".") do
      [_author, work_id, _version] ->
        candidate = Path.join([@json_dir, work_id, "#{work_version}.json"])
        # Fall back to searching the directory if the exact file doesn't exist
        if File.exists?(candidate) do
          candidate
        else
          @json_dir
          |> Path.join(work_id)
          |> then(fn dir ->
            case File.ls(dir) do
              {:ok, files} ->
                files
                |> Enum.find(&(Path.basename(&1, ".json") == work_version))
                |> then(&if(&1, do: Path.join(dir, &1)))

              _ ->
                nil
            end
          end)
        end

      _ ->
        nil
    end
  end

  defp load_collection(work_id, title) do
    dir = Path.join(@json_dir, work_id)

    with {:ok, files} <- File.ls(dir),
         filename when not is_nil(filename) <- Enum.find(files, &String.contains?(&1, "grc")),
         {:ok, raw} <- dir |> Path.join(filename) |> File.read(),
         {:ok, data} <- Jason.decode(raw) do
      books =
        data["textparts"]
        |> Enum.filter(&(&1["subtype"] == "book"))
        |> Enum.sort_by(& &1["index"])
        |> Enum.map(&build_book(&1, data["textparts"]))

      %{title: title, urn: data["urn"], books: books}
    else
      error ->
        Logger.warning("Failed to load collection #{work_id}: #{inspect(error)}")
        nil
    end
  end

  defp build_book(book, textparts) do
    chapters =
      textparts
      |> Enum.filter(&(&1["subtype"] == "chapter" and List.first(&1["location"]) == book["n"]))
      |> Enum.sort_by(&(&1["n"] |> Integer.parse() |> elem(0)))

    Map.put(book, "chapters", chapters)
  end
end
