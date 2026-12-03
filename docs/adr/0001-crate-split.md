# 0001. Crate split: a pure core, a pack crate, a packer

- Status: Accepted
- Date: 2026-12-02
- Deciders: project lead

## Context

The first plan was a single `muslimn-core` crate holding prayer times, qibla, the pack reader, search and the
build tooling. Two things pull against that. The same logic must run on phones, desktops and in WebAssembly,
where SQLite, the file system and the network either do not exist or differ. And the Flutter bridge needs
`unsafe`, which we want to forbid everywhere else.

## Decision

- **`muslimn-core`**: pure computation. No file system, clock, network, global state or randomness. Callers pass
  dates, coordinates and parameters; results are UTC instants. Compiles for wasm and mobile.
- **`muslimn-pack`**: the pack format, reader, search and installer (SQLite, zstd, ed25519). The pack *writer*
  sits behind an optional `build` feature so apps do not compile it.
- **`muslimn-packer`**: a command-line tool that fetches pinned sources and builds packs. Never in an app.
- Later: **`muslimn-bridge`** (FFI for Flutter) is the only crate allowed `unsafe`, and **`muslimn-wasm`** wraps the
  core for the web. The workspace sets `unsafe_code = "forbid"` and these crates opt out individually.

## Alternatives considered

- *One crate with feature flags.* Keeps one `Cargo.toml` but makes it easy for I/O to leak into the pure
  code, and a wasm build would need a thicket of `cfg`s.
- *Core depends on the pack crate.* Rejected: prayer times do not need a database.
- *Pack crate depends on the core for text normalization.* Accepted: the one shared function is Arabic
  normalization, so the index and the query always agree.

## Consequences

- The determinism guarantee is enforceable: a reviewer can see in `Cargo.toml` that `muslimn-core` has two
  dependencies (`serde`, `thiserror`).
- A bridge or wasm crate is a small, auditable wrapper.
- Slightly more crates to publish and version. Acceptable.
