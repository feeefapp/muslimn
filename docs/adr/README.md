# Architecture decision records

An ADR records a decision that is expensive to reverse, with the reasons, so the next contributor does not
have to rediscover them or quietly undo them. Write one when you change a public format, a trust decision
(signing, verification, install), a license, the dependency policy, or the religious-content rules (see
[CONTRIBUTING.md](../../CONTRIBUTING.md)).

Copy [`template.md`](template.md), number it next, set the status, open a pull request. Accepted ADRs are not
edited except for typos; to change a decision, write a new ADR that supersedes it.

| ADR | Decision | Status |
|---|---|---|
| [0001](0001-crate-split.md) | Pure `muslimn-core`, separate `muslimn-pack` and `muslimn-packer`, bridge in its own crate | Accepted |
| [0002](0002-pack-format-and-signing.md) | SQLite packs, ed25519-signed manifest, atomic install | Accepted |
| [0003](0003-optional-feeef-sign-in.md) | Optional Sign in with Feeef; the app never needs an account | Accepted |
| [0004](0004-quran-text-handling.md) | Verbatim Tanzil text, basmala split, explicit exceptions only | Accepted |
| [0005](0005-licensing.md) | Code `MIT OR Apache-2.0`; content and fonts keep their own licenses | Accepted, pending owner confirmation |
| [0006](0006-app-stack.md) | JSON bridge, `ChangeNotifier` state, gen-l10n (own-widgets part superseded by 0007) | Accepted, partly superseded |
| [0007](0007-feeef-ui-kit.md) | The app is built on the Feeef UI kit (`feeef_ui`), Muslimn keeps its type, icons and drawings | Accepted |
| [0008](0008-mcp-server.md) | MCP server: stdio first, hand-written protocol, no network, hosted variant deferred | Accepted |
