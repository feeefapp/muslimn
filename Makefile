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

app-pack: pack editions ## put the dev-signed packs where the Flutter app bundles them (never committed)
	cp out/base/base.db.zst out/base/manifest.json out/base/manifest.sig app/assets/packs/
	$(foreach e,$(EDITIONS),$(call bundle_edition,$(word 1,$(subst :, ,$(e))));)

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
