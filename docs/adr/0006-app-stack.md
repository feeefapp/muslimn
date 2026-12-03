# 0006. App stack: own widgets, JSON bridge

- Status: Accepted; the own-widgets and no-`feeef_ui` parts are superseded by [0007](0007-feeef-ui-kit.md), the JSON bridge, state and localization parts stand
- Date: 2026-12-02
- Deciders: project maintainers

## Context

The Flutter app has to start fast, work fully offline, look like Muslimn and not like a stock Material app,
render Arabic and Quranic text correctly, and stay small enough for a first-time contributor to read. Two
shared building blocks were on the table: the Feeef `feeef_ui` kit (used by the merchant app) and
`flutter_rust_bridge` for calling the Rust core.

## Decision

- **Own widgets on `WidgetsApp`.** `uses-material-design` is off; there is no Material or Cupertino import.
  The app has a small kit of its own (`app/lib/src/ui/`): palettes, type roles per script, a scaffold with
  floating glass bars, rows, groups, segmented controls, sheets. Fonts and the thin icon font come from the
  `design/` package, so the whole look comes from one place.
- **No `feeef_ui` dependency.** Muslimn is open source and must build without access to private Feeef
  repositories. The look was designed for Muslimn (lab-green, thin strokes, Arabic-first type) rather than
  copied; the sign-in is the only Feeef touchpoint and it is optional ([ADR 0003](0003-optional-feeef-sign-in.md)).
- **A JSON protocol over a two-function C ABI, not generated bindings** ([bridge.md](../bridge.md)). Dart
  calls `muslimn_call` synchronously through `dart:ffi`; every call takes well under a millisecond, so there is
  no isolate and no async plumbing in the UI.
- **State in `ChangeNotifier`s, services through one `InheritedWidget`.** No state-management package.
- **Localization with `gen-l10n`** (`ar`, `fr`, `en`), with numerals decided by the user setting and a regional
  default (Maghreb 0-9, elsewhere ٠-٩).

## Alternatives considered

- **Material 3.** Fastest to build, but every screen then needs overriding to stop looking like Material, and
  the Arabic type rules do not fit its text theme.
- **`feeef_ui`.** Would share work with the merchant app but makes the repository unbuildable for the public
  and ties Muslimn's look to another product's release cycle.
- **`flutter_rust_bridge`.** Typed bindings are nice, but a code generator in the build, a larger toolchain
  for contributors and a Dart API that mirrors Rust types are a poor trade for about twenty small calls.

## Consequences

- We maintain a small widget kit and must keep it accessible: semantic labels on every control, tap targets
  of at least 36 points, text that scales, contrast checked in both themes.
- Screenshots are rendered by tests (`app/test/screenshots`) from the real code, real bridge and real pack,
  so the kit cannot drift from the documentation unnoticed.
- Every new bridge method is added in Rust, listed in [bridge.md](../bridge.md) and wrapped once in a
  repository on the Dart side.
