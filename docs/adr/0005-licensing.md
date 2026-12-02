# 0005. Licensing: code MIT OR Apache-2.0, content and fonts keep their own

- Status: Accepted, pending owner confirmation
- Date: 2026-12-02
- Deciders: project lead

## Context

The project is open source and meant to be forked, packaged and contributed to. The content it ships
(Quran text, translations, hadith) and the fonts are not ours to relicense, and some terms (verbatim only,
ODbL share-alike) are stricter than a code license.

## Decision

- **Code:** dual-licensed `MIT OR Apache-2.0`, the Rust ecosystem convention: simple for most users,
  with Apache-2.0's patent grant for those who need it. No CLA; contributions are under the same terms.
- **Content and fonts keep their upstream licenses**, are recorded in `data/sources.json` with evidence and
  conditions, and are never described as part of the code license. The packer refuses datasets that are not
  cleared.
- **Dependencies are permissive-only** (`deny.toml`), so the whole app can ship under the code license.
- Packs that contain share-alike material (ODbL: hadith, mosques) are separate downloads, so that
  obligation applies to the pack and not to the app.

## Alternatives considered

- *GPL or AGPL.* Would keep forks open but conflicts with permissive-only dependencies and with app-store
  distribution; the sensitive part (content) is already protected by its own terms.
- *MIT only or Apache-2.0 only.* Either works; the dual license costs nothing and avoids a debate.

## Consequences

- The owner can change this before the first public release; after that, relicensing needs every
  contributor's consent. **Confirm it now.**
