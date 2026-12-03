# Contributing to Muslimn

Thank you for helping. Muslimn carries the words of Allah and of His Messenger ﷺ, so the rules here are stricter
about content than a typical project, and equally strict about code quality. Read this page once; it saves
everyone review time.

By taking part you agree to the [Code of Conduct](CODE_OF_CONDUCT.md). Security problems go to
[SECURITY.md](SECURITY.md), never to a public issue.

## Ways to help

- **Report a bug or a data error.** Use the issue templates. A wrong letter in a verse is a high-priority
  bug: give the reference (`quran:2:255`) and what the source says.
- **Fix or add code** (Rust core, packer, later the app shells).
- **Review data and sources.** Check a license, a hadith grading source, a method's parameters against an
  official publication.
- **Translate the interface** (Arabic, French and English first).
- **Improve docs.**

For anything bigger than a small fix, open an issue first so the approach can be agreed before you invest
time. Anything that changes a public format, a trust decision or a dependency needs an
[ADR](docs/adr/README.md).

## Ground rules for religious content

These are not negotiable and apply to every pull request that touches texts, translations, hadith, tafsir,
prayer calculation or rulings.

1. **No text from memory.** Quran, hadith and tafsir text comes only from a registered, pinned source. Never
   retype, "fix" or normalize it by hand. If a source looks wrong, open a data issue with evidence; the fix
   goes upstream or into an explicit, tested exception in the packer (see the surah 95 and 97 basmala note
   in `packer/src/assemble.rs`).
2. **Every dataset is registered in [`data/sources.json`](data/sources.json)** with its license, verdict,
   conditions, attribution, evidence URL and a sha256 pin. The packer refuses datasets whose verdict is not
   `ok` or `ok-with-conditions`. "Free to read online" is not a license.
3. **Verbatim means verbatim.** If a license says copy verbatim, store it verbatim. Search normalization is
   a separate column and never replaces stored text.
4. **Hadith carry a grading and its source** or are shown as ungraded. Never invent or soften a grading.
5. **No fatwas.** The app shows what a cited scholar or text says, with its reference. Code and copy must
   not issue rulings in the app's own voice. Where scholars differ (calculation methods, asr, madhhab
   choices) the setting is exposed and the default is documented with its source.
6. **A scholar reviews anything user-facing and new in kind** (a new tafsir, a new ruling-like feature).
   Until a named reviewer is recorded in [GOVERNANCE.md](GOVERNANCE.md), such features stay behind a
   "preview" label.
7. **State uncertainty.** Unverified parameters are marked as such in code, docs and UI.

## Development setup

```bash
git clone https://github.com/feeefapp/muslimn && cd muslimn
rustup show                      # installs the toolchain pinned in rust-toolchain.toml
cargo test --workspace
```

Optional tools used by CI (`cargo install --locked cargo-deny cargo-nextest`):

```bash
make check        # fmt + clippy + tests + deny: what CI runs
make test         # cargo nextest, then doctests
make conformance  # regenerate the adhan reference vectors and fail if they changed (needs Node 22+, pnpm)
make design       # verify the committed icon font and fonts rebuild identically (see design/README.md)
```

### The raw Quran data

The Tanzil Quran text cannot be downloaded by a script: its page asks a person to accept the Terms of Use.
Do that yourself at <https://tanzil.net/download/>: Quran text type Uthmani, plain `sura|aya|text` output,
no pause marks, no sajdah signs, version 1.1. Save the file as `data/raw/tanzil-uthmani/quran-uthmani.txt`.
`muslimn-packer fetch` checks it against the sha256 pinned in `data/sources.json`, so you will know at once
if you got different bytes. Then:

```bash
cargo run -p muslimn-packer -- fetch      # downloads the rest, verifies every sha256 pin
```

A hash mismatch means the file is not the reviewed one: do not edit the pin to make it pass without a
review (see "Adding or updating a dataset"). Without the raw files, the end-to-end test
`packer/tests/real_base_pack.rs` reports `SKIPPED` and passes.

## Code standards

The workspace lint table in `Cargo.toml` is the contract; CI runs it with `-D warnings`.

- **Safe Rust only** (`unsafe_code = forbid`). No `unwrap`, `expect`, `panic!`, `todo!` or `dbg!` in
  non-test code. Return an error or restructure.
- **`muslimn-core` stays pure:** no I/O, no clock, no network, no global state, no randomness. Callers pass
  the date, location and parameters in. That is what makes it portable to WASM and testable to the second.
- **Time is explicit.** Instants are `UnixSeconds` (UTC); local time and time zones are the caller's job.
- **Public items are documented** (`missing_docs` is on) and public errors are `thiserror` enums marked
  `#[non_exhaustive]`.
- **Format with `cargo fmt`**, lint with `cargo clippy --all-targets`. No new `allow` without a comment
  saying why.
- **Dependencies are a liability.** Prefer the standard library. A new dependency needs a reason in the PR,
  a permissive license (see `deny.toml`) and an acceptable size and maintenance record. No OpenSSL.
- **Commits:** small and focused, imperative subject (`prayer: clamp high-latitude fajr`), body explaining
  *why*. Reference the issue.

## Tests

- Every behavior change comes with a test. Bug fixes start with a failing test.
- **Conformance vectors** (`conformance/`) come from independent implementations. If your change moves an
  existing vector, you are probably wrong; if the reference is wrong, say why in the vector file and the PR.
- Tests that mirror a published reference use the reference's own numbers, never numbers worked out by hand
  from the code under test.
- Pack and packer changes keep the tamper tests (`core/muslimn-pack/tests/roundtrip.rs`) green: wrong
  signature, wrong hash, swapped file, oversize download, interrupted install.
- Property tests (`proptest`) are welcome for parsers and numeric code.

## Adding or updating a dataset

1. Open an issue with the source, its license text URL and what you want to ship.
2. Add an entry to `data/sources.json` (validated by `data/sources.schema.json` and `muslimn-packer
   check-sources`): `status: "candidate"`, license `verdict`, every condition, the exact attribution line,
   evidence URL with the date you read it, `sha256: null`.
3. A maintainer (and for non-Quran content the scholar reviewer, once named) sets `status: "selected"`.
   Verdicts of `unclear` or `blocked` cannot be selected; permission must be obtained and recorded first.
4. `muslimn-packer fetch --pin` stores the hash; add the integrity facts the packer should assert (counts,
   numbering quirks) and the code that checks them.
5. Mirror the conditions in the UI (About, source screens) and in `THIRD_PARTY.md`.

## Adding a calculation method

Add a `Method` variant with its parameters in `core/muslimn-core/src/prayer/method.rs`, cite an **official
publication** (not another app) in the doc comment, add conformance vectors from an independent
implementation if one exists, and say plainly if the parameters are unverified. Do not add a method whose
authority you cannot name.

## Adding or changing an icon or font

Follow [design/README.md](design/README.md): icons live as SVG sources, the font is generated, `make design`
must produce a byte-identical result. New fonts need an SIL OFL (or equivalent) license and an entry in
`design/THIRD_PARTY.md`.

## Pull requests

1. Fork, branch from `main`, keep the change focused.
2. `make check` passes locally.
3. Fill in the PR template: what and why, how you tested, data/license impact, risk.
4. One approval from a maintainer is required; changes to trust (signing, verification, install), licenses
   or the religious-content rules need two, and an ADR.
5. We squash-merge. Your commit message becomes the history, so write it well.

Maintainers aim to respond within a week. Silence is not rejection; ping the PR after that.

## Licensing of contributions

Unless you state otherwise, contributions are licensed under the project's terms (MIT OR Apache-2.0), as in
the Apache-2.0 license's section 5. We do not require a CLA. Do not submit code or data you do not have the
right to submit, and never paste from a source with an incompatible license (including Sunnah.com, Quran.com
and similar services whose terms forbid redistribution).
