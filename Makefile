# Short names for the commands CI runs. `make help` lists them.
.DEFAULT_GOAL := help
.PHONY: help build fmt lint test deny check conformance design pack verify-pack editions app-pack app-test doc clean

help: ## list targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-12s %s\n", $$1, $$2}'

build: ## compile everything
	cargo build --workspace --all-targets

fmt: ## format all Rust code
	cargo fmt --all

lint: ## rustfmt check + clippy with warnings denied
	cargo fmt --all --check
	cargo clippy --workspace --all-targets -- -D warnings

test: ## unit, integration and doc tests (nextest if installed)
	@if command -v cargo-nextest >/dev/null; then cargo nextest run --workspace && cargo test --workspace --doc; else cargo test --workspace; fi

deny: ## licenses, advisories, bans, sources
	cargo deny check

check: lint test deny ## everything CI checks for Rust

conformance: ## regenerate the reference vectors (adhan, ICU Hijri); fail if they changed
	cd conformance/tools && pnpm install --frozen-lockfile && TZ=UTC pnpm run gen:prayer && pnpm run gen:hijri
	git diff --exit-code -- conformance/prayer-times.json conformance/qibla.json conformance/hijri.json

design: ## rebuild icon font and verify it is byte-identical
	cd design && pnpm install --frozen-lockfile && pnpm run check

pack: ## build the Quran base pack with the PUBLIC dev key (testing only)
	cargo run -q -p muslimn-packer -- build-base --dev-key --out out/base

verify-pack: ## verify out/base
	cargo run -q -p muslimn-packer -- verify --dev-key out/base

EDITIONS = tr-fr-hamidullah:translation-quranenc-fr-hamidullah tr-en-saheeh:translation-quranenc-en-saheeh tafsir-ar-muyassar:tafsir-quranenc-muyassar-ar

editions: ## build the bundled translation and tafsir packs with the PUBLIC dev key (testing only)
	cargo run -q -p muslimn-packer -- fetch --pin $(foreach e,$(EDITIONS),$(word 2,$(subst :, ,$(e))))
	$(foreach e,$(EDITIONS),cargo run -q -p muslimn-packer -- build-edition --dev-key --pack-id $(word 1,$(subst :, ,$(e))) --out out/editions/$(word 1,$(subst :, ,$(e))) $(word 2,$(subst :, ,$(e)));)

HADITH = Sahih_Al-Bukhari:hadith-bukhari Sahih_Muslim:hadith-muslim Sunan_Abu-Dawud:hadith-abudawud Sunan_Al-Tirmidhi:hadith-tirmidhi Sunan_Al-Nasai:hadith-nasai Sunan_Ibn-Maja:hadith-ibnmajah Maliks_Muwataa:hadith-malik Musnad_Ahmad_Ibn-Hanbal:hadith-ahmad Sunan_Al-Darimi:hadith-darimi

HADITH_BUNDLED = hadith-bukhari hadith-muslim hadith-abudawud hadith-tirmidhi hadith-nasai hadith-ibnmajah hadith-malik hadith-darimi

define bundle_hadith
cp out/hadith/$(1)/$(1).db.zst app/assets/editions/$(1).db.zst && cp out/hadith/$(1)/manifest.json app/assets/editions/$(1).manifest.json && cp out/hadith/$(1)/manifest.sig app/assets/editions/$(1).manifest.sig
endef

hadith: ## build the nine hadith packs with the PUBLIC dev key (needs data/raw/hadith-open-hadith-data/repo, see docs/hadith.md)
	$(foreach h,$(HADITH),cargo run -q -p muslimn-packer -- build-hadith --dev-key --pack-id $(word 2,$(subst :, ,$(h))) --out out/hadith/$(word 2,$(subst :, ,$(h))) $(word 1,$(subst :, ,$(h)));)

adhkar: ## build the adhkar pack from data/adhkar/adhkar.json with the PUBLIC dev key
	cargo run -q -p muslimn-packer -- build-adhkar --dev-key --out out/adhkar/adhkar

define bundle_adhkar
cp out/adhkar/adhkar/adhkar.db.zst app/assets/editions/adhkar.db.zst && cp out/adhkar/adhkar/manifest.json app/assets/editions/adhkar.manifest.json && cp out/adhkar/adhkar/manifest.sig app/assets/editions/adhkar.manifest.sig
endef

mosques: ## build the Algeria mosques pack from the pinned OSM extract with the PUBLIC dev key (needs data/raw/mosques-osm-geofabrik-algeria, see docs/mosques.md)
	cargo run -q --release -p muslimn-packer -- build-mosques --dev-key --out out/mosques/mosques-dz

map: ## build the Algeria offline map pack from the pinned OSM extract with the PUBLIC dev key
	cargo run -q --release -p muslimn-packer -- build-map --dev-key --out out/map/map-dz

tajweed: ## build the tajweed pack from data/tajweed/tajweed.json with the PUBLIC dev key (rebuild the json with data/scripts/build_tajweed.py)
	cargo run -q --release -p muslimn-packer -- build-tajweed --dev-key --out out/tajweed/tajweed-hafs

define bundle_tajweed
cp out/tajweed/tajweed-hafs/tajweed-hafs.db.zst app/assets/editions/tajweed-hafs.db.zst && cp out/tajweed/tajweed-hafs/manifest.json app/assets/editions/tajweed-hafs.manifest.json && cp out/tajweed/tajweed-hafs/manifest.sig app/assets/editions/tajweed-hafs.manifest.sig
endef

define bundle_map
cp out/map/map-dz/map-dz.db.zst app/assets/editions/map-dz.db.zst && cp out/map/map-dz/manifest.json app/assets/editions/map-dz.manifest.json && cp out/map/map-dz/manifest.sig app/assets/editions/map-dz.manifest.sig
endef

define bundle_mosques
cp out/mosques/mosques-dz/mosques-dz.db.zst app/assets/editions/mosques-dz.db.zst && cp out/mosques/mosques-dz/manifest.json app/assets/editions/mosques-dz.manifest.json && cp out/mosques/mosques-dz/manifest.sig app/assets/editions/mosques-dz.manifest.sig
endef

app-pack: pack editions hadith adhkar mosques map tajweed ## put the dev-signed packs where the Flutter app bundles them (never committed)
	cp out/base/base.db.zst out/base/manifest.json out/base/manifest.sig app/assets/packs/
	$(foreach e,$(EDITIONS),$(call bundle_edition,$(word 1,$(subst :, ,$(e))));)
	$(foreach h,$(HADITH_BUNDLED),$(call bundle_hadith,$(h));)
	$(call bundle_adhkar)
	$(call bundle_mosques)
	$(call bundle_map)
	$(call bundle_tajweed)

define bundle_edition
cp out/editions/$(1)/$(1).db.zst app/assets/editions/$(1).db.zst && cp out/editions/$(1)/manifest.json app/assets/editions/$(1).manifest.json && cp out/editions/$(1)/manifest.sig app/assets/editions/$(1).manifest.sig
endef

app-test: app-pack ## Flutter analyze and the full app test suite (also renders docs/screenshots)
	cargo build -p muslimn-bridge --features dev-key
	cd app && flutter pub get && flutter analyze && flutter test

doc: ## API docs, warnings denied
	RUSTDOCFLAGS="-D warnings" cargo doc --workspace --no-deps

clean: ## remove build output
	cargo clean
	rm -rf out
