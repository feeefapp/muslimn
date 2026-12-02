# 0004. Quran text: verbatim, pinned, split once, exceptions explicit

- Status: Accepted
- Date: 2026-12-02
- Deciders: project lead

## Context

The Quran text comes from the Tanzil Project (Uthmani, version 1.1), whose terms allow redistribution only
verbatim, with the copyright block and credit. It prefixes the basmala to ayah 1 of every surah except
al-Fatiha and at-Tawba. Running the packer on the real file also showed two upstream typos: the basmala in
surahs 95 and 97 has a stray shadda on the ba.

## Decision

1. **Verbatim.** `ayah.text` stores the upstream text byte for byte (minus the prefixed basmala, below).
   Search uses a separate normalized column; stored text is never normalized.
2. **Pinned.** The raw file is pinned by sha256 in `data/sources.json`, and the assembled text by a digest of
   every ayah (`integrity.ayat_text_sha256`). A change upstream fails the build until a person reviews it.
3. **Basmala split once.** The packer removes the prefixed basmala from ayah 1 of surahs 2-114 (except 9) and
   stores it once in `meta`. Al-Fatiha 1:1 *is* the basmala and keeps it; at-Tawba never had it. Anything
   else (basmala missing, basmala in a later ayah, wrong surah) fails the build.
4. **Explicit exceptions only.** Surahs 95 and 97 are accepted with the stray-shadda spelling of the basmala,
   in one function (`known_basmala_variant`) with a test. The ayah text after the basmala is untouched. Any
   other deviation is an error to investigate, not to patch.
5. **Independent checks.** Counts per surah, 30 juz starts, 15 sajdah ayat including 41:38, monotonic
   divisions and five spot-check ayat run on every build. The spot checks compare letters and marks
   regardless of the order in which stacked marks are written (Tanzil writes shadda before the vowel).
6. **Credit and notice.** The Tanzil copyright block is stored in `meta` (`license_notice`) and the
   attribution line in the manifest; the app shows it.

## Alternatives considered

- *Fix the typo in the text.* The ayah text is unaffected (the basmala is removed anyway), and silently
  "correcting" a verbatim-only text is exactly what its license forbids.
- *Keep the basmala in every first ayah.* Makes ayah text wrong for search, copy and sharing.
- *Hand-copied reference texts as tests.* Rejected as the primary check: from-memory text is the failure we
  are guarding against. Spot checks are a secondary guard; the digest is the pin.

## Consequences

- A new Tanzil release means: fetch, review, update the pins; the build tells you precisely what changed.
- It is an open question for Tanzil whether a SQLite pack counts as a "verbatim copy"
  ([docs/data-licenses.md](../data-licenses.md), question 4a); we believe it does because the text and
  notice are unchanged and the notice is carried in the pack.
