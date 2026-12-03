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
cargo run -p muslimn-packer -- keygen --out release-2026.key    # writes the secret (hex, mode 0600), prints the public key
```

- Store at least two encrypted copies in separate places (maintainers' hardware tokens or an encrypted
  offline drive). Record who holds each copy in a private maintainers' note, not in the repo.
- Add the **public** key and key id to `core/muslimn-pack/release_keys.json` and ship it in the app. The app
  trusts a set of keys, so a new key is added in one app release and the old one retired in a later one.
- Rotation: generate a new key, ship an app version trusting both, sign new packs with the new key, retire
  the old key after the supported app versions have moved on. A suspected leak means: stop signing, ship an
  app trusting only the new key, republish packs.

## Building a release pack

1. Check out the release commit; confirm `cargo deny check` and the full test suite pass.
2. Fetch and verify the raw data (`muslimn-packer fetch`), review any changed pin, check Tanzil's
   <https://tanzil.net/updates/> and each source's terms for changes (conditions are in `data/sources.json`).
3. Build on two machines and compare:

   ```bash
   cargo run -p muslimn-packer --locked -- build-base --key-file /secure/release.key --out out/base
   sha256sum out/base/*
   ```

   (For the unsigned comparison use `--dev-key` on both, then sign once on the offline machine.)
4. `cargo run -p muslimn-packer -- verify out/base --pubkey <release public key hex>`.
   Build the three bundled editions the same way (ids and datasets are `EDITIONS` in the Makefile) into
   `out/release-editions/`: `muslimn-packer build-edition --key-file /secure/release.key --pack-id <id> --out <dir> <dataset>`,
   then publish each `<id>.db.zst`, `<id>.manifest.json`, `<id>.manifest.sig` with the base pack (the release
   scripts read them from `<pack dir>/editions/`, `scripts/editions.sh`). QuranEnc's terms apply: keep the
   notice in the pack, state the version, no modification.
5. Publish `base.db.zst`, `manifest.json` and `manifest.sig` to the content host; tag the commit.
6. Bump the pack `version` in `data/packs.json` (`YYYY.MM.N`) *before* building; the installer refuses to
   install an older version over a newer one.

## Releasing the macOS app

The app trusts only the public keys in `core/muslimn-pack/release_keys.json`, passed to the build as
`--dart-define=MUSLIMN_PACK_KEYS` by the script. Releases trust `release-2026`, a first key made on the
maintainer's own Mac (its secret is in `~/.muslimn/`, outside the repository). Moving it to an offline machine
or a hardware token, and the two-maintainer reproducible build above, are still to do; until then treat the
key as a first key and rotate it as described in the ceremony.

1. Build and verify the pack as above, then publish `base.db.zst`, `manifest.json` and `manifest.sig` as a
   release named `packs-<pack version>` (for example `packs-2026.12.0`): that is the content host for now,
   and the workflow below reads it.
2. `scripts/release-macos.sh <pack dir>` builds the universal app, signs it with the Developer ID in the
   keychain, and writes the DMG, a zip, the pack files and `SHA256SUMS.txt` to `out/release/`. It puts the
   dev-signed pack that local runs bundle back afterwards.
3. Notarize: store credentials once (`xcrun notarytool store-credentials <profile>`, with an App Store Connect
   API key: `--key AuthKey_X.p8 --key-id X --issuer <issuer id>`) and run the script with
   `MUSLIMN_NOTARY_PROFILE=<profile>`. The DMG is submitted and stapled. Without it the DMG is signed only and
   macOS asks on the first open. The macOS releases are notarized (profile `muslimn-notary`, on the maintainer's Mac).
4. Tag `vX.Y.Z`, create the release and upload `out/release/*` (the pack assets belong to the `packs-` release).

### Android

`scripts/release-android.sh <pack dir>` builds the APK (GitHub) and the AAB (Google Play), bundling the same
release pack and trusting only the release keys. Signing uses the upload key from the file named by
`MUSLIMN_ANDROID_KEYS` (`~/.muslimn/android-keys.properties`, key in `~/.muslimn/muslimn-upload.jks`, both outside
the repository, made once with `keytool`). **Back that key up**: for Google Play use Play App Signing and enrol this as
the upload key, and a lost upload key needs a reset through Play support. Without the variable the build is
debug-signed and must not be shipped.

### iOS (TestFlight)

Bundle `org.feeef.muslimn`, team `97L93HH6B4`, profile "Muslimn App Store" (App Store type, made through the App Store
Connect API for the Apple Distribution certificate in the keychain). The build is local; Codemagic is not set up
because it would need the API key pasted into its web form (`codemagic.yaml` is in the repository for when it is).

1. Bundle the release pack and keys exactly as `scripts/release-android.sh` does, then
   `flutter build ipa --release --build-name <v> --build-number <n> --export-options-plist <plist> --dart-define=MUSLIMN_PACK_KEYS=<keys>`
   (plist: method `app-store-connect`, manual signing, the profile above). Needs the iOS platform component
   (`xcodebuild -downloadPlatform iOS`) and `LANG=en_US.UTF-8` for CocoaPods.
2. If the export fails with "Copy failed", Homebrew's `rsync` is shadowing the system one: export with
   `PATH=/usr/bin:/bin:/usr/sbin:/sbin:/Applications/Xcode.app/Contents/Developer/usr/bin xcodebuild -exportArchive ...`.
3. Upload: `xcrun altool --upload-app -f <ipa> -t ios --apiKey <id> --apiIssuer <issuer>` (key file in
   `~/.appstoreconnect/private_keys`, removed afterwards). Then set the build's export compliance
   (`usesNonExemptEncryption`: false, the app only verifies ed25519 signatures) and add testers to a TestFlight group.
4. Build numbers must rise on every upload; Android's own counter is separate.

`.github/workflows/release-macos.yml` does the macOS steps 2 to 4 when started by hand (never on a tag: it replaces the release's files). It needs the secrets listed at its top
(the Developer ID certificate and, optionally, the notarization credentials).
It never signs a pack: the signing key stays out of CI.

## What a release must show to users

The attribution lines of every included dataset, the Tanzil notice, the license of each pack, and the pack
version. These come from the manifest; the app renders them.

## Open items

- Choose and document where release packs are hosted (a plain object store plus a CDN is enough; no server
  logic is needed).
- The offline signing helper (today `muslimn-packer build-base --key-file` does it on whichever machine holds the key).
- Make CI notarize (it needs the Developer ID certificate and the API key as secrets; today releases are
  built and notarized on the maintainer's Mac).

### Windows

`scripts/release-windows.ps1 -Pack <pack-dir>` (on Windows: Rust, Flutter, Visual Studio Desktop C++, Inno Setup 6)
builds `muslimn_bridge.dll`, the app and `Muslimn-<version>-windows-x64.exe` (per-user install, no admin rights,
English and French wizard) plus a portable `.zip`. CI: run the "Release Windows" workflow with the tag. The
installer is not code-signed, so SmartScreen warns until the app has reputation or a certificate is added.
Windows has no menu-bar panel (macOS only). Not yet built or run on a real Windows machine: run it once and
smoke-test before announcing, then set `STATUS["windows"] = "ready"` in `site/build.py`.

### DMG look

`installer/macos/` holds the DMG background (`make_background.py` redraws it) and the `dmgbuild` layout; the
macOS release script uses them (no Finder session needed).
