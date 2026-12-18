defmodule BookersSmallFarmCafe.Fixtures do
  @moduledoc "Sample feeds, sources and fake HTTP functions shared by tests."

  alias BookersSmallFarmCafe.{Item, Source}

  def source(overrides \\ []) do
    struct!(
      %Source{
        id: "test-source",
        name: "Test Source",
        url: "https://example.test/feed",
        category: :think_tank
      },
      overrides
    )
  end

  def item(overrides \\ []) do
    struct!(
      %Item{
        source_id: "test-source",
        source_name: "Test Source",
        category: :think_tank,
        title: "Deterrence in the Taiwan Strait",
        link: "https://example.test/articles/1",
        published_at: ~U[2026-12-17 10:00:00Z],
        summary: "An assessment of deterrence."
      },
      overrides
    )
  end

  def rss_feed(items) do
    item_xml =
      Enum.map_join(items, "\n", fn {title, link, pub_date} ->
        """
        <item>
          <title>#{title}</title>
          <link>#{link}</link>
          <pubDate>#{pub_date}</pubDate>
          <description><![CDATA[<p>Summary of <b>#{title}</b>&nbsp;here.</p>]]></description>
        </item>
        """
      end)

    """
    <?xml version="1.0" encoding="UTF-8"?>
    <rss version="2.0" xmlns:dc="http://purl.org/dc/elements/1.1/">
      <channel>
        <title>Example</title>
        #{item_xml}
      </channel>
    </rss>
    """
  end

  def atom_feed do
    """
    <?xml version="1.0" encoding="utf-8"?>
    <feed xmlns="http://www.w3.org/2005/Atom">
      <title>Example Atom</title>
      <entry>
        <title type="html">Sanctions &amp;amp; Shipping</title>
        <link rel="self" href="https://example.test/self/1"/>
        <link rel="alternate" href="https://example.test/atom/1"/>
        <published>2026-12-17T08:30:00-05:00</published>
        <summary>Tankers rerouted.</summary>
      </entry>
    </feed>
    """
  end

  def rdf_feed do
    """
    <?xml version="1.0"?>
    <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" xmlns="http://purl.org/rss/1.0/" xmlns:dc="http://purl.org/dc/elements/1.1/">
      <channel rdf:about="https://example.test"><title>RDF</title></channel>
      <item rdf:about="https://example.test/rdf/1">
        <title>Arctic Basing</title>
        <link>https://example.test/rdf/1</link>
        <dc:date>2026-12-16T12:00:00Z</dc:date>
      </item>
    </rdf:RDF>
    """
  end

  @doc "An http_get function that serves `responses_by_url` (url => {:ok, map} | {:error, term})."
  def fake_http_get(responses_by_url) do
    fn url, _headers -> Map.get(responses_by_url, url, {:ok, %{status: 404, body: ""}}) end
  end
end
