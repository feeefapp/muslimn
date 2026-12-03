# Security policy

## Reporting a vulnerability

Report privately through GitHub: **Security → Report a vulnerability** on the repository
(<https://github.com/feeefapp/muslimn/security/advisories/new>). Do not open a public issue or pull request.
Include what you found, how to reproduce it, and the impact you expect.

You will get an acknowledgement within 3 working days and a status update within 14 days. We credit
reporters in the advisory unless asked not to.

## What is in scope

Muslimn is offline-first, so the interesting attack surface is small and local:

| Area | Examples |
|---|---|
| Pack verification and install (`muslimn-pack`) | accepting a pack with a bad or missing signature, a swapped file, a hash collision shortcut, path traversal, a decompression bomb, a half-installed pack after interruption, downgrade to an older pack |
| Signing | key handling in the packer, a release pack signed by the public development key |
| Parsers (`packer`, `muslimn-pack`) | crashes or hangs on hostile input |
| Content integrity | any path by which the stored Quran or hadith text can differ from the pinned source without the build failing |
| App and bridges (later phases) | secrets in logs, insecure storage of the optional Feeef session, injection through deep links or notification payloads |

Out of scope: findings that need a rooted device or a malicious OS, denial of service by running the app on
a very old phone, and issues in third-party datasets themselves (report those upstream, and tell us).

## The trust model in one paragraph

Packs are signed with ed25519 over the exact bytes of `manifest.json`; the manifest holds the sha256 and
size of the database and of the compressed download. The app ships release public keys and checks the
signature, then both hashes, before a pack is used, and installs by atomic directory swap with rollback. An older
validly signed pack is refused at install (rollback protection) unless the user explicitly asks for it. The
public development key in `muslimn-pack` exists only for tests: release builds trust only the release public
keys, so a pack signed with the dev key is rejected ([docs/releasing.md](docs/releasing.md)). Details: [docs/architecture.md](docs/architecture.md).

## Supported versions

The project is pre-release. Fixes land on `main`; once releases exist, the latest release and `main` are
supported.

## Hardening already in CI

`cargo deny` (RustSec advisories, licenses, bans, sources), `cargo clippy -D warnings`, `unsafe_code =
forbid` across the workspace, reproducible pack builds, and tamper tests on every pack operation.
