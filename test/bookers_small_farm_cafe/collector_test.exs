defmodule BookersSmallFarmCafe.CollectorTest do
  use ExUnit.Case, async: true

  import BookersSmallFarmCafe.Fixtures

  alias BookersSmallFarmCafe.Collector

  @now ~U[2026-12-17 12:00:00Z]

  test "keeps items inside the window, newest first, and drops duplicate links across sources" do
    first_source = source(id: "first", url: "https://example.test/first")
    second_source = source(id: "second", name: "Second", url: "https://example.test/second")

    http_get =
      fake_http_get(%{
        "https://example.test/first" =>
          {:ok,
           %{
             status: 200,
             body:
               rss_feed([
                 {"Fresh", "https://example.test/fresh", "Wed, 17 Dec 2026 11:00:00 +0000"},
                 {"Stale", "https://example.test/stale", "Mon, 15 Dec 2026 11:00:00 +0000"},
                 {"Future event", "https://example.test/future",
                  "Wed, 06 Jan 2027 11:00:00 +0000"}
               ])
           }},
        "https://example.test/second" =>
          {:ok,
           %{
             status: 200,
             body:
               rss_feed([
                 {"Fresh again", "http://EXAMPLE.test/fresh/", "Wed, 17 Dec 2026 10:00:00 +0000"},
                 {"Newest", "https://example.test/newest", "Wed, 17 Dec 2026 11:30:00 +0000"}
               ])
           }}
      })

    report =
      Collector.collect([first_source, second_source],
        now: @now,
        window_hours: 24,
        http_get: http_get
      )

    assert Enum.map(report.items, & &1.title) == ["Newest", "Fresh"]
    assert report.window_start == ~U[2026-12-16 12:00:00Z]
    assert report.source_results == [{first_source, {:ok, 1}}, {second_source, {:ok, 2}}]
  end

  test "records failing sources without stopping the run" do
    working_source = source(id: "working", url: "https://example.test/working")
    blocked_source = source(id: "blocked", url: "https://example.test/blocked")
    offline_source = source(id: "offline", url: "https://example.test/offline")

    http_get =
      fake_http_get(%{
        "https://example.test/working" =>
          {:ok,
           %{
             status: 200,
             body: rss_feed([{"Works", "https://example.test/w", "17 Dec 2026 11:00 GMT"}])
           }},
        "https://example.test/blocked" => {:ok, %{status: 403, body: "Forbidden"}},
        "https://example.test/offline" => {:error, {:transport, "nxdomain"}}
      })

    report =
      Collector.collect([working_source, blocked_source, offline_source],
        now: @now,
        http_get: http_get
      )

    assert [%{title: "Works"}] = report.items

    assert Collector.Report.failures(report) == [
             {blocked_source, {:http_status, 403}},
             {offline_source, {:transport, "nxdomain"}}
           ]
  end

  test "caps the number of items any single source contributes" do
    many_items =
      for hour <- 1..9,
          do: {"Item #{hour}", "https://example.test/#{hour}", "17 Dec 2026 0#{hour}:00 GMT"}

    http_get =
      fake_http_get(%{
        "https://example.test/feed" => {:ok, %{status: 200, body: rss_feed(many_items)}}
      })

    report = Collector.collect([source()], now: @now, http_get: http_get, max_items_per_source: 3)

    assert Enum.map(report.items, & &1.title) == ["Item 9", "Item 8", "Item 7"]
  end

  test "reports a source that hangs as timed out" do
    slow_http_get = fn _url, _headers -> Process.sleep(:infinity) end

    report = Collector.collect([source()], now: @now, http_get: slow_http_get, source_timeout: 50)

    assert report.source_results == [{source(), {:error, :timeout}}]
  end
end
