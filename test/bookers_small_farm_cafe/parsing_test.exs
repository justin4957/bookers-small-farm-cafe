defmodule BookersSmallFarmCafe.ParsingTest do
  use ExUnit.Case, async: true

  import BookersSmallFarmCafe.Fixtures

  alias BookersSmallFarmCafe.{FeedDate, FeedParser, MetaculusParser, PlainText}

  describe "FeedDate.parse/1" do
    test "reads RFC 822 dates with numeric offsets, named zones and two-digit years" do
      assert FeedDate.parse("Tue, 16 Dec 2026 14:00:00 +0000") == ~U[2026-12-16 14:00:00Z]
      assert FeedDate.parse("Tue, 16 Dec 2026 09:00:00 -0500") == ~U[2026-12-16 14:00:00Z]
      assert FeedDate.parse("16 Dec 2026 09:00:00 EST") == ~U[2026-12-16 14:00:00Z]
      assert FeedDate.parse("Tue, 16 Dec 26 14:00 GMT") == ~U[2026-12-16 14:00:00Z]
    end

    test "reads ISO 8601, naive ISO 8601, date-only and Drupal long form" do
      assert FeedDate.parse("2026-12-17T08:30:00-05:00") == ~U[2026-12-17 13:30:00Z]
      assert FeedDate.parse("2026-12-17T08:30:00") == ~U[2026-12-17 08:30:00Z]
      assert FeedDate.parse("2026-12-17") == ~U[2026-12-17 00:00:00Z]
      assert FeedDate.parse("Friday, December 11, 2026 - 20:44") == ~U[2026-12-11 20:44:00Z]
      assert FeedDate.parse("Dec 17, 2026") == ~U[2026-12-17 00:00:00Z]
    end

    test "returns nil for missing or unrecognised text" do
      assert FeedDate.parse(nil) == nil
      assert FeedDate.parse("sometime last week") == nil
      assert FeedDate.parse("Tue, 16 Foo 2026 14:00:00 +0000") == nil
    end
  end

  describe "PlainText.from_html/2" do
    test "strips tags and scripts, decodes entities, collapses whitespace" do
      html = "<p>Ships&nbsp;&amp; <b>ports</b></p>\n<script>alert(1)</script> &#8212; &#x2019;s"
      assert PlainText.from_html(html) == "Ships & ports — ’s"
    end

    test "truncates on a word boundary" do
      assert PlainText.from_html("alpha beta gamma delta", 12) == "alpha beta…"
    end
  end

  describe "FeedParser.parse/2" do
    test "parses RSS 2.0 items with CDATA HTML descriptions" do
      feed_body =
        rss_feed([
          {"Grain Corridors", "https://example.test/a", "Tue, 16 Dec 2026 14:00:00 +0000"}
        ])

      assert {:ok, [item]} = FeedParser.parse(feed_body, source())
      assert item.title == "Grain Corridors"
      assert item.link == "https://example.test/a"
      assert item.published_at == ~U[2026-12-16 14:00:00Z]
      assert item.summary == "Summary of Grain Corridors here."
      assert item.source_id == "test-source"
      assert item.category == :think_tank
    end

    test "parses Atom, preferring the alternate link and decoding escaped HTML titles" do
      assert {:ok, [item]} = FeedParser.parse(atom_feed(), source())
      assert item.title == "Sanctions & Shipping"
      assert item.link == "https://example.test/atom/1"
      assert item.published_at == ~U[2026-12-17 13:30:00Z]
    end

    test "parses RSS 1.0 (RDF) with Dublin Core dates" do
      assert {:ok, [item]} = FeedParser.parse(rdf_feed(), source())
      assert item.title == "Arctic Basing"
      assert item.published_at == ~U[2026-12-16 12:00:00Z]
    end

    test "tolerates a UTF-8 byte-order mark and leading whitespace" do
      feed_body =
        <<0xEF, 0xBB, 0xBF>> <>
          "\n  " <> rss_feed([{"BOM", "https://example.test/b", "16 Dec 2026 14:00 GMT"}])

      assert {:ok, [%{title: "BOM"}]} = FeedParser.parse(feed_body, source())
    end

    test "copies the source region, escapes spaces in links and drops non-http links" do
      feed_body =
        rss_feed([
          {"Temples", "https://example.test/news/1/For Just $1.50", "Dec 17, 2026"},
          {"Bad link", "javascript:alert(1)", "Dec 17, 2026"}
        ])

      assert {:ok, [item]} = FeedParser.parse(feed_body, source(region: "Asia-Pacific"))
      assert item.link == "https://example.test/news/1/For%20Just%20$1.50"
      assert item.region == "Asia-Pacific"
    end

    test "skips entries without a title or link" do
      feed_body = rss_feed([{"", "https://example.test/c", "16 Dec 2026 14:00 GMT"}])
      assert {:ok, []} = FeedParser.parse(feed_body, source())
    end

    test "reports invalid XML instead of raising" do
      assert {:error, {:invalid_xml, _details}} =
               FeedParser.parse("<html><body>Blocked", source())
    end

    test "returns no items for an unknown root element" do
      assert {:ok, []} = FeedParser.parse("<html><body>Not a feed</body></html>", source())
    end
  end

  describe "MetaculusParser.parse/2" do
    test "turns posts into question items with links and closing dates" do
      response_body =
        Jason.encode!(%{
          "results" => [
            %{
              "id" => 47033,
              "title" => "Will Congress pass an FY2027 NDAA before 2027?",
              "published_at" => "2026-12-15T22:24:36Z",
              "scheduled_close_time" => "2026-12-31T00:00:00Z",
              "nr_forecasters" => 42
            },
            %{"malformed" => true}
          ]
        })

      assert {:ok, [item]} =
               MetaculusParser.parse(response_body, source(id: "metaculus", format: :metaculus))

      assert item.link == "https://www.metaculus.com/questions/47033/"
      assert item.published_at == ~U[2026-12-15 22:24:36Z]
      assert item.summary == "Open forecasting question with 42 forecasters; closes 2026-12-31."
    end

    test "reports unexpected or invalid responses" do
      assert {:error, :unexpected_metaculus_response} =
               MetaculusParser.parse(~s({"detail": "nope"}), source())

      assert {:error, {:invalid_json, _details}} = MetaculusParser.parse("<html>", source())
    end
  end
end
