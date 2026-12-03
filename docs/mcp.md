# MCP server

`muslimn-mcp` is a [Model Context Protocol](https://modelcontextprotocol.io) server over stdio. It lets an AI
assistant (Claude Desktop, Claude Code, any MCP client) look up Quran ayat, search the Quran, get prayer times,
the Qibla and the Hijri date from Muslimn's own verified data and code. It runs locally, reads only the pack
directory it is given, and uses no network. Decision record: [ADR 0008](adr/0008-mcp-server.md).

State: built and tested, stdio only. There is no hosted variant yet.

## Tools

All tools are read-only (`readOnlyHint: true`, `openWorldHint: false`). Results are JSON in the `content` text
block and in `structuredContent`. A bad argument or an unavailable pack is an `isError: true` result with an
explanation, not a protocol error.

| Tool | Arguments | Returns |
|---|---|---|
| `quran_get_ayah` | `surah` 1-114, `ayah`, optional `to_ayah` (same surah, at most 50 ayat) | `citation` (`"Quran 2:255"`), surah names, per ayah the verbatim Uthmani `text_ar`, `juz`, `hizb`, `hizb_quarter`, `page`, `sajdah`, plus pack `source` and `license_notice` |
| `quran_search` | `query` (Arabic), optional `limit` 1-50 (default 10), `phrase` | ayat best first, each with `citation`, `text_ar`, position metadata and `rank` |
| `quran_surah_info` | `surah` | names, Meccan/Medinan, revelation order, ayah count, first/last page and juz, sajdah ayat. No Quran text |
| `edition_get` | `edition`, `surah`, `ayah` | what a translation or tafsir edition says about one ayah (a tafsir entry may cover several; the range is returned), verbatim with its source credit. Needs `--editions <dir>` |
| `edition_search` | `edition`, `query`, `limit` | full-text search inside one edition, in its own language |
| `prayer_times` | `latitude`, `longitude`, `date` (`YYYY-MM-DD`), optional `utc_offset` (`+01:00`, `-0500`, `Z`; default UTC), `method` (default `muslim_world_league`; the ids of `muslimn-core`), `hanafi_asr` | fajr, sunrise, dhuhr, asr, maghrib, isha and the middle and last third of the night, each as local `HH:MM`, ISO 8601 and Unix seconds; the parameters used |
| `qibla` | `latitude`, `longitude` | bearing in degrees from true north, distance in km |
| `hijri_date` | `date`, optional `adjust` -2..2 | tabular civil Hijri date with Arabic and English month names, `basis: "tabular_civil"` and a caveat |

Notes:

- **Time zones.** `muslimn-core` never reads time zones, so the caller passes the UTC offset in force at the place
  on that date. IANA names such as `Europe/Algiers` are refused with an explanation.
- **Hijri.** A fixed rule that can differ by a day from a country's announcement; it never decides Ramadan or Eid.
- **Not a fatwa.** Quran, prayer, Qibla and Hijri results carry `notice`: "Not a fatwa. Verbatim text and
  calculations only; ask a qualified scholar for rulings." The server gives no rulings, no translation and no
  tafsir, and quotes the Quran only from the pack, with a citation.

## Install

**Download (macOS, universal, signed and notarized):** `muslimn-mcp-0.1.1-macos-universal.tar.gz` from the
[`mcp-0.1.1` release](https://github.com/feeefapp/muslimn/releases/tag/mcp-0.1.1), together with the signed pack
(`base.db.zst`, `manifest.json`, `manifest.sig` from the `packs-2026.12.0` release; the pack is verified before use).
Claude Code was checked against this binary (`claude mcp list` shows it connected).

Or build it (Rust toolchain pinned by `rust-toolchain.toml`):

```sh
cargo build --release -p muslimn-mcp
# binary: target/release/muslimn-mcp
```

You also need the Quran base pack (the files above in one directory), such as `cargo run -p muslimn-packer` output
signed with the release key
([releasing.md](releasing.md)). Without a pack the Quran tools answer with an error that says so, and the prayer,
Qibla and Hijri tools still work.

### Claude Desktop

Add to `claude_desktop_config.json` (macOS: `~/Library/Application Support/Claude/`) and restart Claude Desktop:

```json
{
  "mcpServers": {
    "muslimn": {
      "command": "/absolute/path/to/muslimn-mcp",
      "args": ["--pack", "/absolute/path/to/packs/base"]
    }
  }
}
```

### Claude Code

```sh
claude mcp add muslimn -- /absolute/path/to/muslimn-mcp --pack /absolute/path/to/packs/base
# or through the environment:
claude mcp add muslimn --env MUSLIMN_PACK=/absolute/path/to/packs/base -- /absolute/path/to/muslimn-mcp
```

## How the pack is found and trusted

1. `--pack <dir>` (or `--pack=<dir>`), else the `MUSLIMN_PACK` environment variable. There is no search path and
   nothing is downloaded.
2. At startup the pack is opened with `muslimn_pack::Pack::open`: the manifest signature is checked against the
   release public keys in `core/muslimn-pack/release_keys.json` (embedded at build time, so a binary trusts exactly
   the keys it was built with), then the database hash is checked against the signed manifest. A pack that fails
   either check is not used; the reason is logged to stderr and returned by the Quran tools.
3. `--dev-key` additionally trusts the public, insecure development key, for tests and local packs. It only
   works in a build with `--features dev-key`; a release build refuses it.

Logs go to stderr; stdout carries protocol messages only.

## Example calls

```jsonc
// tools/call
{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"quran_get_ayah","arguments":{"surah":2,"ayah":255}}}
// result.structuredContent (text_ar elided)
{"citation":"Quran 2:255","surah":{"number":2,"name_ar":"البقرة","name_translit":"Al-Baqara","name_meaning":"The Cow"},
 "ayat":[{"reference":"2:255","text_ar":"…","juz":3,"hizb":5,"hizb_quarter":17,"page":42,"sajdah":null}],
 "source":{"pack":"base","version":"2026.12.0","license_notice":"…"},"notice":"Not a fatwa. …"}

{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"prayer_times","arguments":
  {"latitude":36.7538,"longitude":3.0588,"date":"2026-12-02","utc_offset":"+01:00","method":"algeria"}}}

{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"qibla","arguments":{"latitude":36.7538,"longitude":3.0588}}}
```

Try it by hand:

```sh
printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}' \
  '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' | target/release/muslimn-mcp --pack out/release-base
```

## Protocol support

`initialize` (echoes 2025-06-18, 2025-03-26 or 2024-11-05, else answers 2025-06-18), `notifications/initialized`,
`ping`, `tools/list`, `tools/call`. Unknown methods get `-32601`, malformed input `-32700` or `-32600`, an unknown
tool or malformed `tools/call` `-32602`. Batches, resources, prompts and logging are not offered.

## Tests

`cargo test -p muslimn-mcp`: unit tests for the protocol and helpers, and an integration test that spawns the binary,
builds a dev-signed fixture pack and calls every tool, plus the no-pack, wrong-key and tampered-pack cases.

## Editions

`--editions <dir>` (or `MUSLIMN_EDITIONS`) points at a directory with one installed edition per subfolder (`manifest.json`, `manifest.sig`, `<id>.db`). Each is verified like the base pack; one that fails is skipped with a line on stderr and never served.
