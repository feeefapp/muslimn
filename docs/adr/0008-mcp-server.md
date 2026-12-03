# 0008. MCP server: stdio first, hand-written protocol, no network

- Status: Accepted
- Date: 2026-12-03
- Deciders: project maintainers

## Context

Phase 4 puts Muslimn's Quran text, search, prayer times, qibla and Hijri date in reach of AI assistants through the
Model Context Protocol. The content is religious, so what an assistant quotes must be exact and verifiable, and
the server must not widen the project's trust or attack surface: Muslimn has no server, no accounts and no network
dependency in its core, and the dependency policy (`deny.toml`) keeps the tree small.

## Decision

- **Transport: stdio.** One local process per client, newline-delimited JSON-RPC 2.0, started by Claude Desktop,
  Claude Code or any MCP client. Nothing listens on a port.
- **Protocol written by hand** on `serde_json`: `initialize`, `notifications/initialized`, `ping`, `tools/list`
  and `tools/call`, about 200 lines. No MCP SDK, no async runtime, no HTTP stack. The server needs five methods,
  and an SDK would bring a runtime and a large dependency tree for them. The protocol versions 2025-06-18,
  2025-03-26 and 2024-11-05 are echoed; batches are not supported (removed from the spec in 2025-06-18).
- **No network at all.** The crate has no HTTP or socket dependency and reads only the pack directory it is given.
- **Reuse, not reimplementation.** Tools call `muslimn-core` and `muslimn-pack` exactly as the app does through the
  bridge. The pack must verify (manifest signature plus hashes) against the release keys embedded from
  `core/muslimn-pack/release_keys.json` before any Quran tool answers; `--dev-key` exists only in builds with the
  `dev-key` feature, as in `muslimn-bridge`.
- **Content rules.** Quran text only verbatim from the pack and always with a citation; no rulings, no
  translation, no paraphrase; results carry a fixed "Not a fatwa" notice.
- **Failures are data.** A bad argument, a missing pack or a polar-night error comes back as an `isError`
  tool result, never a crash and never noise on stdout.

## Alternatives considered

- *An MCP SDK crate.* Less code to write, but an async runtime and many transitive crates for five methods, and
  a moving API to track.
- *HTTP/SSE hosted from the start.* Needed for Feeef Cloud and for assistants that cannot spawn processes, but it
  brings authentication, rate limiting, hosting cost and a public endpoint serving religious text. Deferred.
- *Reimplementing lookups in the server.* Rejected: two copies of prayer and pack logic would drift.

## Consequences

- Works offline wherever the binary and a pack are installed; the client controls the process.
- A hosted variant (the "works from Feeef Cloud" half of the phase 4 exit criterion) is still to do. It should
  reuse `muslimn_mcp::Server` behind an HTTP transport, in its own decision.
- Protocol behaviour is covered by unit tests and an integration test that spawns the binary against a
  dev-signed pack. When the MCP spec changes, re-check `initialize` and the tool result shape.
- Timezones are a plain UTC offset, because `muslimn-core` never reads time zones; IANA names are refused with a
  clear message rather than guessed.
