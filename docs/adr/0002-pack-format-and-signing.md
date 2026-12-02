# 0002. Pack format: SQLite, signed manifest, atomic install

- Status: Accepted
- Date: 2026-12-02
- Deciders: project lead

## Context

Content (Quran now; Hadith, Tafsir, translations, mosques later) is downloaded and must work offline, open
instantly, be searchable, be verifiable, and update without ever leaving a broken state. Content can be
religiously sensitive, so a tampered or corrupted pack is a serious failure, not a cosmetic one.

## Decision

A pack is `<id>.db` (SQLite, read-only), `<id>.db.zst` (the download), `manifest.json` and `manifest.sig`.

- **SQLite** with FTS5: one dependency every platform already has, random access, indexes, and full-text
  search with no server. Fixed page size and `VACUUM` make builds reproducible.
- **Manifest** carries id, kind, version `YYYY.MM.N`, schema version, counts, the sources with license and
  attribution, and size plus sha256 of both files.
- **ed25519 detached signature** over the exact manifest bytes; the signature file names the key by the
  first 8 bytes of the sha256 of the public key. The app trusts a compiled-in set of release keys.
- **Install** verifies the signature, the download hash, decompresses with a cap taken from the signed
  manifest, verifies the database hash, then swaps directories atomically keeping the previous version until
  the swap succeeds. Older versions are refused unless the caller opts in (rollback protection).
- A public **development key** exists for tests and local builds only.

## Alternatives considered

- *JSON or flat files.* Simple, but search and random access would need extra indexes and memory.
- *A custom binary format.* Faster in theory, no tooling, and a new place for bugs.
- *HTTPS only, no signatures.* Protects transport, not a compromised mirror or CDN, and nothing once the file
  is on disk.
- *minisign or GPG.* Fine tools, but a detached ed25519 signature over a small manifest is a few lines with a
  maintained crate and no external binary.
- *Hash pinned in the app binary.* Would force an app release for every content update.

## Consequences

- Every content type reuses the same verification and install code.
- Key custody becomes a process we must run well ([releasing.md](../releasing.md)); key rotation means
  shipping a new key in an app update, so the trusted set supports several keys.
- A schema change needs a `SCHEMA_VERSION` bump and a reader that handles both.
