# Releasing packs

Release packs are signed with the project's **release key**. The key's custody is the project's most
important security process: everything the app trusts hangs off it. See
[ADR 0002](adr/0002-pack-format-and-signing.md) for the design.

## Rules

1. The release **secret key never touches CI, a cloud machine or a shared laptop.** It lives on an offline
   machine (or a hardware token) held by maintainers.
2. Packs built with `--dev-key` are for tests and are rejected by release apps, which trust only release
   public keys.
3. Every release is a reproducible build: two maintainers build the same pack on separate machines and the
   `manifest.json` files are byte-identical before anyone signs.
4. Releases are published together with their sha256 and the source commit.

## Key ceremony (once, then on rotation)

On an offline machine:

```bash
cargo run -p deen-packer -- keygen --out release-2026.key    # writes the secret (hex, mode 0600), prints the public key
```

- Store at least two encrypted copies in separate places (maintainers' hardware tokens or an encrypted
  offline drive). Record who holds each copy in a private maintainers' note, not in the repo.
- Add the **public** key and key id to `core/deen-pack/release_keys.json` (to be created with the app crate in
  phase 2) and ship it in the app. The app trusts a set of keys, so a new key is added in one app release and
  the old one retired in a later one.
- Rotation: generate a new key, ship an app version trusting both, sign new packs with the new key, retire
  the old key after the supported app versions have moved on. A suspected leak means: stop signing, ship an
  app trusting only the new key, republish packs.

## Building a release pack

1. Check out the release commit; confirm `cargo deny check` and the full test suite pass.
2. Fetch and verify the raw data (`deen-packer fetch`), review any changed pin, check Tanzil's
   <https://tanzil.net/updates/> and each source's terms for changes (conditions are in `data/sources.json`).
3. Build on two machines and compare:

   ```bash
   cargo run -p deen-packer --locked -- build-base --key-file /secure/release.key --out out/base
   sha256sum out/base/*
   ```

   (For the unsigned comparison use `--dev-key` on both, then sign once on the offline machine.)
4. `cargo run -p deen-packer -- verify out/base --pubkey <release public key hex>`.
5. Publish `base.db.zst`, `manifest.json` and `manifest.sig` to the content host; tag the commit.
6. Bump the pack `version` in `data/packs.json` (`YYYY.MM.N`) *before* building; the installer refuses to
   install an older version over a newer one.

## What a release must show to users

The attribution lines of every included dataset, the Tanzil notice, the license of each pack, and the pack
version. These come from the manifest; the app renders them.

## Open items

- Choose and document where release packs are hosted (a plain object store plus a CDN is enough; no server
  logic is needed).
- Create `release_keys.json` and the offline signing helper once the app crate exists.
