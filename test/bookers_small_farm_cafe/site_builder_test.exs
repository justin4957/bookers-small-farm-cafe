defmodule BookersSmallFarmCafe.SiteBuilderTest do
  use ExUnit.Case, async: true

  alias BookersSmallFarmCafe.{BriefingArchive, SiteBuilder}

  defp write_briefing(briefings_dir, file_name, id, title, body_markdown) do
    File.write!(Path.join(briefings_dir, file_name), """
    ---
    id: #{id}
    title: #{title}
    subtitle: Periodic strategic briefing
    date: #{String.slice(id, 5, 8)}
    classification: UNCLASSIFIED // OPEN SOURCE // SERVED DAILY
    author: Bookers Small Farm Cafe, Strategic Reading Desk
    abstract: Abstract for #{title}.
    ---

    #{body_markdown}
    """)
  end

  @tag :tmp_dir
  test "reads the archive newest first and ignores files without frontmatter", %{tmp_dir: tmp_dir} do
    write_briefing(tmp_dir, "BSFC-20261216-0600-older.md", "BSFC-20261216-0600", "Older", "Body")
    write_briefing(tmp_dir, "BSFC-20261217-0600-newer.md", "BSFC-20261217-0600", "Newer", "Body")
    File.write!(Path.join(tmp_dir, "notes.md"), "just notes")

    assert [%{title: "Newer", slug: "BSFC-20261217-0600-newer"}, %{title: "Older"}] =
             BriefingArchive.list(tmp_dir)
  end

  @tag :tmp_dir
  test "builds the front page, briefing pages, archive and security headers", %{tmp_dir: tmp_dir} do
    briefings_dir = Path.join(tmp_dir, "briefings")
    site_dir = Path.join(tmp_dir, "_site")
    File.mkdir_p!(briefings_dir)

    write_briefing(
      briefings_dir,
      "BSFC-20261216-0600-older.md",
      "BSFC-20261216-0600",
      "Older",
      "Body"
    )

    write_briefing(
      briefings_dir,
      "BSFC-20261217-0600-newer.md",
      "BSFC-20261217-0600",
      "Newer <b>&</b>",
      "## Bottom Line\n\n> A quoted assessment.\n\nSee [1].\n\n<script>alert(1)</script>\n\n[1]: https://example.test/1"
    )

    assert {:ok, 2} = SiteBuilder.build(briefings_dir, site_dir)

    front_page = File.read!(Path.join(site_dir, "index.html"))
    assert front_page =~ "Newer &lt;b&gt;&amp;&lt;/b&gt;"
    assert front_page =~ "<blockquote>"

    assert front_page =~
             ~s(<a rel="noopener noreferrer" href="https://example.test/1" title="">1</a>)

    assert front_page =~ "&lt;script&gt;alert(1)&lt;/script&gt;"
    refute front_page =~ "<script>"
    assert front_page =~ ~s(href="/briefings/BSFC-20261216-0600-older")

    assert File.exists?(Path.join([site_dir, "briefings", "BSFC-20261216-0600-older.html"]))
    assert File.read!(Path.join(site_dir, "archive.html")) =~ "Older"
    assert File.read!(Path.join(site_dir, "_headers")) =~ "default-src 'none'"
  end

  @tag :tmp_dir
  test "shows a placeholder before the first briefing", %{tmp_dir: tmp_dir} do
    site_dir = Path.join(tmp_dir, "_site")
    assert {:ok, 0} = SiteBuilder.build(Path.join(tmp_dir, "missing"), site_dir)
    assert File.read!(Path.join(site_dir, "index.html")) =~ "The kitchen is warming up"
  end
end
