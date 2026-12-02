# 0007. The app is built on the Feeef UI kit

- Status: Accepted
- Date: 2026-12-02
- Deciders: project maintainers

## Context

[ADR 0006](0006-app-stack.md) chose to draw every control ourselves and keep `feeef_ui` out so the repository
builds without private Feeef code. In practice that produced a lookalike of the kit (glass bars, rows, groups,
segmented controls, sheets) that would drift from it, and it ignored the glass container, navigation stack,
tab view and list components the Feeef apps already share and test (tokens and geometry are checked against
the web kit).

## Decision

- **Deen's chrome and controls are `feeef_ui` widgets**: `ThemeProvider` and `I18nProvider` at the root
  (`app/lib/src/ui/kit.dart`, `DeenKit`), `TabView` for the four destinations, a `NavigationStack` per tab
  with `NavigationPage` for every screen, `ListSection` and `ListRow` for lists and settings, `Button`,
  `IconButton`, `SegmentedControl`, `SlideSwitch`, `Sheet` through `showSheet`, glass through the kit's own
  containers. The app's palette is the kit's `lab` palette with Feeef green as the primary, so Deen and the
  other Feeef apps cannot disagree on colour.
- **What stays Deen's**: the type (Deen Sans in weights 200, 300 and 500, Amiri Quran with its line-height
  floor), the thin icon font (`Icon(DeenIcons.x)` goes into kit widgets as their icon), numerals and bidi
  helpers, the Quran reader, the qibla dial and the other drawings. Kit text falls back to the kit's face
  only for glyphs Deen Sans lacks.
- **How it is pulled in**: a git dependency pinned to a commit of `github.com/feeefapp/ui` (path `flutter`),
  the same way the merchant app does it. A developer who has the monorepo checked out adds a git-ignored
  `app/pubspec_overrides.yaml` pointing at `../../ui/flutter` to work on both at once. Bump the pinned commit
  after pushing kit changes the app needs.
- **No second widget set.** The old `app/lib/src/ui/widgets.dart` and `chrome.dart` are deleted; there is no
  shim layer between Deen and the kit.

## Alternatives considered

- **Keep our own kit (ADR 0006).** Public-friendly, but it duplicates tested work and drifts.
- **Vendor a copy of the kit into this repository.** Builds anywhere, but the copy forks the day it lands, and
  the kit has no license file yet, so we could not redistribute it honestly.
- **Material 3.** Rejected for the reasons in ADR 0006.

## Consequences

- **The repository does not build for the public until the kit is.** `feeef_ui` is private and has no license.
  Before Deen is announced, the owner must either open-source the kit under a compatible license (then the git
  dependency just works) or we vendor a licensed copy. Until then CI authenticates with a read-only token
  (`FEEEF_UI_TOKEN`, scoped to `feeefapp/ui`) and runs the app job only where that secret exists.
- The kit's glass refraction needs Impeller; without it the kit falls back to flat glass. Tests render the
  fallback; the real macOS window shows the bend.
- Widget tests cannot `pumpAndSettle`: the kit paints an ambient pixel field forever. The test harness pumps a
  fixed second instead (`settle`).
- Every screen is a `NavigationPage`. Pushing a screen is `context.push(page)` on the nearest `DeenStack`.
