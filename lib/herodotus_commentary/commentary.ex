defmodule HerodotusCommentary.Commentary do
  require Logger

  @commentary_dir "priv/static/commentary"

  @valid_urn ~r/^[\w.:@-]+$/

  # Returns comments for a chapter, given a partial URN like
  # "tlg0016.tlg001.perseus-grc2:1.1". Matches against all commentary files,
  # ignoring version identifiers.
  def get_comments_for_chapter(partial_urn) do
    if Regex.match?(@valid_urn, partial_urn) do
      do_get_comments_for_chapter(partial_urn)
    else
      []
    end
  end

  defp do_get_comments_for_chapter(partial_urn) do
    {work_id, chapter_n} = parse_partial_urn(partial_urn)

    case File.ls(@commentary_dir) do
      {:ok, filenames} ->
        filenames
        |> Enum.flat_map(fn filename ->
          @commentary_dir |> Path.join(filename) |> parse_file()
        end)
        |> Enum.filter(&matches_chapter?(&1.urn, work_id, chapter_n))
        |> Enum.sort_by(& &1.citation_start)

      {:error, reason} ->
        Logger.warning("Failed to list commentary dir #{@commentary_dir}: #{inspect(reason)}")
        []
    end
  end

  defp parse_partial_urn(partial_urn) do
    case String.split(partial_urn, ":", parts: 2) do
      [work_version, chapter_n] -> {strip_version(work_version), chapter_n}
      _ -> {partial_urn, nil}
    end
  end

  # "tlg0016.tlg001.perseus-grc2" -> "tlg0016.tlg001"
  # "tlg0016.tlg001" -> "tlg0016.tlg001"
  defp strip_version(work_version) do
    work_version |> String.split(".") |> Enum.take(2) |> Enum.join(".")
  end

  defp matches_chapter?(urn, work_id, chapter_n) do
    # urn like "urn:cts:greekLit:tlg0016.tlg001:1.1"
    # or       "urn:cts:greekLit:tlg0016.tlg001.perseus-grc2:1.1.2@token"
    with [_, rest] <- String.split(urn, "greekLit:", parts: 2),
         [work_version, citation] <- String.split(rest, ":", parts: 2) do
      strip_version(work_version) == work_id and chapter_n_from_citation(citation) == chapter_n
    else
      _ -> false
    end
  end

  # "1.1-1.2" -> "1.1", "1.1.3" -> "1.1", "1.1.2@token" -> "1.1"
  defp chapter_n_from_citation(citation) do
    citation
    |> String.split("-")
    |> List.first()
    |> String.split("@")
    |> List.first()
    |> String.split(".")
    |> Enum.take(2)
    |> Enum.join(".")
  end

  defp parse_file(path) do
    case File.read(path) do
      {:ok, content} ->
        case String.split(content, "\n---\n") do
          [frontmatter_chunk | comment_chunks] ->
            frontmatter = frontmatter_chunk |> String.trim_leading("---\n") |> parse_frontmatter()

            comment_chunks
            |> Enum.map(&parse_comment_block(&1, frontmatter))
            |> Enum.reject(&is_nil/1)

          _ ->
            []
        end

      {:error, reason} ->
        Logger.warning("Failed to read commentary file #{path}: #{inspect(reason)}")
        []
    end
  end

  defp parse_frontmatter(text) do
    text
    |> String.split("\n")
    |> Enum.reduce(%{}, fn line, acc ->
      case String.split(line, ": ", parts: 2) do
        [k, v] -> Map.put(acc, String.trim(k), String.trim(v))
        _ -> acc
      end
    end)
  end

  defp parse_comment_block(block, frontmatter) do
    case String.trim(block) do
      "" ->
        nil

      trimmed ->
        case String.split(trimmed, "\n") do
          ["@urn:" <> _ = urn_line | rest] ->
            urn = String.trim_leading(urn_line, "@")
            {meta_lines, body_lines} = Enum.split_while(rest, &String.starts_with?(&1, ":"))
            meta = parse_metadata(meta_lines)
            body = body_lines |> Enum.join("\n") |> String.trim()

            %{
              urn: urn,
              citation_urn: meta["citation_urn"],
              body: body,
              author: frontmatter["author"],
              shortname: frontmatter["shortname"],
              citation_start: citation_start_from_urn(urn)
            }

          _ ->
            nil
        end
    end
  end

  defp parse_metadata(lines) do
    Enum.reduce(lines, %{}, fn line, acc ->
      case Regex.run(~r/^:(\w+): (.*)$/, line) do
        [_, key, value] -> Map.put(acc, key, value)
        _ -> acc
      end
    end)
  end

  defp citation_start_from_urn(urn) do
    # Extract {book, chapter, section} for sorting, e.g.
    # "...tlg001:1.1.2" -> {1, 1, 2}, "...tlg001:1.1-1.2" -> {1, 1, 0}
    with [_, _, _, citation_part] <- String.split(urn, ":", parts: 4),
         first_ref <- citation_part |> String.split("-") |> List.first(),
         clean <- first_ref |> String.split("@") |> List.first(),
         parts <- clean |> String.split(".") |> Enum.map(&parse_int/1) do
      case parts do
        [book, chapter, section] -> {book, chapter, section}
        [book, chapter] -> {book, chapter, 0}
        [book] -> {book, 0, 0}
        _ -> {0, 0, 0}
      end
    else
      _ -> {0, 0, 0}
    end
  rescue
    _ -> {0, 0, 0}
  end

  defp parse_int(s) do
    case Integer.parse(s) do
      {n, _} -> n
      :error -> 0
    end
  end

  def render_body(markdown) do
    MDEx.to_html!(markdown, extension: [strikethrough: true, autolink: true])
  rescue
    error ->
      Logger.warning("Failed to render commentary markdown: #{inspect(error)}")
      markdown |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string()
  end

  # "urn:cts:greekLit:tlg0016.tlg001:1.1-1.2" -> "1.1–1.2"
  # "urn:cts:greekLit:tlg0016.tlg001.perseus-grc2:1.1.2@token" -> "1.1.2"
  def citation_from_urn(urn) do
    urn
    |> String.split(":", parts: 5)
    |> List.last()
    |> String.split("@")
    |> List.first()
    |> String.replace("-", "–")
  end
end
