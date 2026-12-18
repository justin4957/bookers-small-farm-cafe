# Bookers Small Farm Cafe

Reads the public output of intelligence, security and strategic-forecasting publishers and writes periodic strategic briefings about what that community is paying attention to.

```
SourceCatalog → Collector → Summarizer → BriefingRenderer → BriefingStore
  46 sources    fetch, parse,  Claude or     Markdown with       briefings/*.md
  7 regions     window, dedupe offline       rand_briefings
                                             frontmatter
```

## Quick start

```sh
mix deps.get
mix cafe.sources                                  # check every source is readable
mix cafe.brief --summarizer extractive            # offline briefing, no API key needed
ANTHROPIC_API_KEY=... mix cafe.brief              # Claude-written briefing (Haiku by default)
```

Briefings are written to `briefings/` as `BSFC-<yyyymmdd-hhmm>-<title-slug>.md`.

### `mix cafe.brief` options

| Option | Meaning |
|--------|---------|
| `--window-hours 168` | How far back to read (default 24) |
| `--summarizer anthropic\|extractive` | Claude (default) or the offline keyword summarizer |
| `--model claude-sonnet-5-5` | Claude model (default `claude-haiku-5-5`) |
| `--sources rand,lawfare,metaculus` | Only these source ids (see `mix cafe.sources`) |
| `--output path/` | Output directory |
| `--no-fallback` | Fail instead of writing an offline briefing when Claude is unavailable |

## Periodic briefings

The scheduler writes a briefing immediately, then every interval, each covering the time since the last one:

```sh
CAFE_SCHEDULE_ENABLED=true CAFE_SCHEDULE_INTERVAL_HOURS=24 mix run --no-halt
```

Other environment settings: `CAFE_OUTPUT_DIR`, `CAFE_MODEL`, `CAFE_SUMMARIZER`, `CAFE_WINDOW_HOURS`.

## Sources

46 sources across seven regions, all checked to return a current, parseable feed:

| Region | Sources |
|--------|---------|
| North America | RAND, RAND News, Atlantic Council, Stimson, Hudson, War on the Rocks, Defense One, Breaking Defense, Modern War Institute, Small Wars Journal, The Cipher Brief, Just Security, Lawfare, Foreign Affairs, Foreign Policy, Responsible Statecraft |
| Europe & Transatlantic | ECFR, EUISS, GMF, Elcano, OSW (Poland), ICDS (Estonia), UK FCDO, UK Ministry of Defence |
| Russia & Eurasia | Meduza (English), Riddle Russia |
| Asia-Pacific | Lowy Interpreter, ASPI Strategist, ISEAS Fulcrum, The Diplomat, Asia Times, SCMP China, Sixth Tone, Japan Forward |
| South Asia | Gateway House |
| Africa | African Arguments |
| Global | International Crisis Group, UN News (Peace and Security), The War Zone, Arms Control Wonk, Geopolitical Monitor, Bellingcat, PIIE, Good Judgment, Sentinel, Metaculus |

Publishers that block automated readers (CSIS, Chatham House, ISW, Bulletin of the Atomic Scientists, RSIS, East Asia Forum, CIGI, IFRI, Clingendael, Jamestown, Al Jazeera Centre for Studies, Middle East Institute, Washington Institute) are left out rather than scraped. The full list of exclusions and reasons is in `SourceCatalog`.

Metaculus returns question titles to anonymous readers but not community probabilities, so the forecasting section reports what is being asked, not the odds.

Add sources without code changes:

```elixir
# config/config.exs
config :bookers_small_farm_cafe,
  extra_sources: [
    [id: "my-feed", name: "My Feed", url: "https://example.org/feed.xml", category: :think_tank]
  ]
```

## Website and deployment

`mix cafe.site` builds a static site in `_site/` from everything in `briefings/`: the latest briefing on the front page, an archive, and a page per briefing. It is served by a Cloudflare static-assets Worker at **https://cafe.notspies.org** (`wrangler.toml`).

`.github/workflows/briefing.yml` runs daily at 06:00 UTC (or on demand from the Actions tab):

1. `mix cafe.brief` writes the briefing (Claude, falling back to the offline summarizer)
2. `mix cafe.site` rebuilds the site
3. the new briefing is committed to `briefings/`, which is the archive
4. `wrangler deploy` publishes the site

Required repository secrets: `ANTHROPIC_API_KEY`, `CLOUDFLARE_API_TOKEN` (a token with the "Edit Cloudflare Workers" template), `CLOUDFLARE_ACCOUNT_ID`.

Manual deploy from a machine logged in to wrangler: `mix cafe.site && npx wrangler deploy`.

## Using a briefing on bran.notspies.org

The frontmatter matches rand_briefings, so a briefing can be copied into `rand_briefings/priv/briefings/` and deployed as usual. Nothing is published automatically.

## Design notes

- Every network call goes through injectable `http_get` / `http_post` functions (`HttpClient`), so all stages are testable without the network.
- Summarizers implement `BookersSmallFarmCafe.Summarizer`. They cite items as `[n]`. The renderer builds the source list and links itself, so the model never writes a URL.
- One broken feed never stops a run: failures are listed in the briefing's Coverage table.
- The Anthropic API key is only placed in a request header. It is never logged or included in errors.
