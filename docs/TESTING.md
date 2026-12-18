# Testing

```sh
mix test                          # 34 tests, no network or API key needed
mix format --check-formatted
mix compile --warnings-as-errors
```

## Strategy

- **No mocks library.** Everything that touches the network takes an `http_get` or `http_post` function. Tests pass fakes from `test/support/fixtures.ex`, e.g. `fake_http_get(%{url => {:ok, %{status: 200, body: rss_feed(...)}}})`.
- **Parsers** (`parsing_test.exs`) use inline RSS 2.0, Atom and RDF fixtures plus edge cases seen in real feeds: a UTF-8 BOM (Lawfare), Drupal long-form dates (Crisis Group), escaped HTML titles, and CDATA descriptions.
- **Collector** (`collector_test.exs`) covers the window filter, cross-source de-duplication, per-source caps, HTTP failures and hung sources (`source_timeout:`).
- **Summarizers** (`summarizer_test.exs`) check the exact Anthropic request (headers, model, numbered prompt) and that API errors never contain the key.
- **Site builder** (`site_builder_test.exs`) checks that raw HTML from feeds or the model is rendered as text, links get `rel=noopener`, and the CSP `_headers` file is written.
- **Pipeline and scheduler** (`briefing_test.exs`) run end to end into `@tag :tmp_dir` directories, including fallback to the offline summarizer.

## Live checks (network)

```sh
mix cafe.sources                          # every source should print "ok"
mix cafe.brief --summarizer extractive    # full run, no API cost
mix cafe.brief --no-fallback              # Claude run; fails loudly on a bad key
mix cafe.site && npx wrangler dev         # preview the site locally
```

Feeds change format without notice. When `mix cafe.sources` shows a `FAIL`, save the feed body as a fixture and add a parser test before fixing it.
