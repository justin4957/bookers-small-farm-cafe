defmodule BookersSmallFarmCafe.SiteBuilder do
  @moduledoc """
  Builds the static website from the briefing archive:

    * `index.html` - the latest briefing in full, plus the archive
    * `briefings/<slug>.html` - every briefing
    * `archive.html` - every briefing, newest first
    * `_headers` - security headers for Cloudflare's static asset server

  Briefing bodies contain text that originated in third-party feeds, so raw
  HTML in the Markdown is escaped before conversion and the pages run with a
  Content Security Policy that allows no scripts.
  """

  alias BookersSmallFarmCafe.BriefingArchive
  alias BookersSmallFarmCafe.BriefingArchive.Entry

  @site_name "Bookers Small Farm Cafe"
  @less_than_placeholder "\uE000"
  @tagline "Strategic briefings, served daily from the world's open-source intelligence"

  @security_headers """
  /*
    Content-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; img-src 'self' data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'
    X-Content-Type-Options: nosniff
    Referrer-Policy: strict-origin-when-cross-origin
  """

  @doc "Writes the site to `site_dir` and returns the number of briefings published."
  @spec build(Path.t(), Path.t()) :: {:ok, non_neg_integer()}
  def build(briefings_dir, site_dir) do
    archive_entries = BriefingArchive.list(briefings_dir)

    File.rm_rf!(site_dir)
    File.mkdir_p!(Path.join(site_dir, "briefings"))

    File.write!(Path.join(site_dir, "index.html"), render_index(archive_entries))
    File.write!(Path.join(site_dir, "archive.html"), render_archive(archive_entries))
    File.write!(Path.join(site_dir, "404.html"), render_not_found())
    File.write!(Path.join(site_dir, "_headers"), @security_headers)

    Enum.each(archive_entries, fn entry ->
      File.write!(
        Path.join([site_dir, "briefings", "#{entry.slug}.html"]),
        render_briefing_page(entry)
      )
    end)

    {:ok, length(archive_entries)}
  end

  @doc "Converts briefing Markdown to HTML with any raw HTML escaped."
  @spec markdown_to_html(String.t()) :: String.t()
  def markdown_to_html(markdown) do
    # Earmark passes raw HTML through and has no way to escape it, so every "<"
    # is swapped for a private-use placeholder before conversion and becomes
    # "&lt;" afterwards: no tag can survive, and readers still see "<".
    markdown
    |> String.replace(@less_than_placeholder, "")
    |> String.replace("<", @less_than_placeholder)
    |> Earmark.as_html!(compact_output: true)
    |> String.replace(@less_than_placeholder, "&lt;")
    |> String.replace(~r/<table>/, ~s(<div class="table-scroll"><table>))
    |> String.replace("</table>", "</table></div>")
    |> String.replace(~r/<a href="(https?:)/, ~s(<a rel="noopener noreferrer" href="\\1))
  end

  defp render_index([]) do
    layout(@site_name, """
    <section class="empty">
      <h1>The kitchen is warming up</h1>
      <p>No briefings have been served yet. The first one arrives with the next scheduled run.</p>
    </section>
    """)
  end

  defp render_index([latest_entry | earlier_entries]) do
    layout(@site_name, """
    <p class="eyebrow">Today's briefing · #{escape(latest_entry.date)}</p>
    #{briefing_article(latest_entry)}
    <section class="archive">
      <h2>Earlier briefings</h2>
      #{archive_list(Enum.take(earlier_entries, 14))}
      #{if length(earlier_entries) > 14, do: ~s(<p><a href="/archive">Full archive →</a></p>), else: ""}
    </section>
    """)
  end

  defp render_archive(archive_entries) do
    layout("Archive · #{@site_name}", """
    <h1>Archive</h1>
    #{archive_list(archive_entries)}
    """)
  end

  defp render_briefing_page(%Entry{} = entry) do
    layout("#{entry.title} · #{@site_name}", briefing_article(entry))
  end

  defp render_not_found do
    layout("Not found · #{@site_name}", """
    <section class="empty">
      <h1>Not on the menu</h1>
      <p>That page doesn't exist. <a href="/">Back to today's briefing</a>.</p>
    </section>
    """)
  end

  defp briefing_article(%Entry{} = entry) do
    """
    <article class="briefing">
      <div class="classification">#{escape(entry.classification)}</div>
      <h1><a href="/briefings/#{escape(entry.slug)}">#{escape(entry.title)}</a></h1>
      <p class="subtitle">#{escape(entry.subtitle)}</p>
      <p class="meta">#{escape(entry.id)} · #{escape(entry.author)}</p>
      <div class="abstract"><strong>Abstract</strong> #{escape(entry.abstract)}</div>
      <div class="body">#{markdown_to_html(entry.body_markdown)}</div>
    </article>
    """
  end

  defp archive_list([]), do: "<p>No earlier briefings yet.</p>"

  defp archive_list(archive_entries) do
    list_items =
      Enum.map_join(archive_entries, "\n", fn entry ->
        """
        <li>
          <a href="/briefings/#{escape(entry.slug)}">#{escape(entry.title)}</a>
          <span class="date">#{escape(entry.date)}</span>
          <p>#{escape(entry.abstract)}</p>
        </li>
        """
      end)

    ~s(<ul class="archive-list">#{list_items}</ul>)
  end

  defp layout(page_title, main_html) do
    """
    <!doctype html>
    <html lang="en">
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>#{escape(page_title)}</title>
    <meta name="description" content="#{@tagline}">
    <style>#{stylesheet()}</style>
    </head>
    <body>
    <header class="masthead">
      <a class="brand" href="/">#{@site_name}</a>
      <span class="tagline">#{@tagline}</span>
      <nav><a href="/">Today</a> <a href="/archive">Archive</a></nav>
    </header>
    <main>
    #{main_html}
    </main>
    <footer>
      <p>Briefings are written by a language model from public RSS feeds and APIs, and can be wrong. Each briefing lists every source it used. Nothing here is classified, despite appearances.</p>
    </footer>
    </body>
    </html>
    """
  end

  defp stylesheet do
    """
    :root{--ground:#f7f1e3;--paper:#fffdf7;--ink:#2b2418;--muted:#6f6352;--rule:#e2d6bd;--accent:#3f6b35;--accent-soft:#e6eedb;--stamp:#9c3b25}
    @media (prefers-color-scheme:dark){:root{--ground:#1c1a15;--paper:#25221b;--ink:#efe7d6;--muted:#b3a68e;--rule:#3d372b;--accent:#9cc48a;--accent-soft:#2c3626;--stamp:#e0846b;color-scheme:dark}}
    *{box-sizing:border-box}
    body{margin:0;background:var(--ground);color:var(--ink);font:17px/1.6 Georgia,"Iowan Old Style","Times New Roman",serif}
    a{color:var(--accent)}
    .masthead{display:flex;flex-wrap:wrap;align-items:baseline;gap:.4rem 1.2rem;padding:1.2rem max(16px,calc((100% - 860px)/2));border-bottom:3px double var(--rule);background:var(--paper)}
    .brand{font-size:1.5rem;font-weight:700;color:var(--ink);text-decoration:none;letter-spacing:.01em}
    .tagline{color:var(--muted);font-style:italic;font-size:.95rem;flex:1 1 16rem}
    nav a{margin-left:1rem;font-family:system-ui,sans-serif;font-size:.9rem}
    main{max-width:860px;margin:0 auto;padding:1.5rem 16px 3rem}
    .eyebrow{font-family:system-ui,sans-serif;text-transform:uppercase;letter-spacing:.12em;font-size:.75rem;color:var(--muted);margin:0 0 .5rem}
    .briefing{background:var(--paper);border:1px solid var(--rule);border-radius:6px;padding:1.5rem clamp(1rem,4vw,2.5rem)}
    .classification{font-family:system-ui,sans-serif;font-size:.72rem;letter-spacing:.14em;color:var(--stamp);border:1px solid var(--stamp);display:inline-block;padding:.15rem .5rem;border-radius:3px}
    .briefing h1{font-size:clamp(1.6rem,4vw,2.3rem);line-height:1.2;margin:.8rem 0 .3rem}
    .briefing h1 a{color:inherit;text-decoration:none}
    .subtitle{color:var(--muted);font-style:italic;margin:0}
    .meta{font-family:system-ui,sans-serif;font-size:.8rem;color:var(--muted)}
    .abstract{background:var(--accent-soft);border-left:4px solid var(--accent);padding:.8rem 1rem;margin:1.2rem 0;border-radius:0 4px 4px 0}
    .body h2{font-size:1.3rem;margin-top:2rem;border-bottom:1px solid var(--rule);padding-bottom:.2rem}
    .body hr{border:0;border-top:1px solid var(--rule);margin:2rem 0}
    .body ol li,.body ul li{margin:.35rem 0}
    .table-scroll{overflow-x:auto;margin:1rem 0}
    table{border-collapse:collapse;width:100%;font-size:.9rem;font-family:system-ui,sans-serif}
    th,td{border:1px solid var(--rule);padding:.4rem .6rem;text-align:left;vertical-align:top}
    th{background:var(--accent-soft)}
    .archive{margin-top:2.5rem}
    .archive-list{list-style:none;padding:0}
    .archive-list li{padding:.8rem 0;border-bottom:1px solid var(--rule)}
    .archive-list a{font-weight:700;font-size:1.05rem}
    .archive-list .date{font-family:system-ui,sans-serif;font-size:.8rem;color:var(--muted);margin-left:.6rem}
    .archive-list p{margin:.3rem 0 0;color:var(--muted);font-size:.95rem}
    .empty{text-align:center;padding:4rem 1rem}
    footer{max-width:860px;margin:0 auto;padding:1rem 16px 3rem;color:var(--muted);font-size:.85rem;border-top:1px solid var(--rule)}
    """
  end

  defp escape(nil), do: ""

  defp escape(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end
end
