# Short names for the commands CI runs. `make help` lists them.
.DEFAULT_GOAL := help
.PHONY: help build fmt lint test deny check conformance design pack verify-pack app-pack app-test doc clean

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

app-pack: pack ## put the dev-signed base pack where the Flutter app bundles it (never committed)
	cp out/base/base.db.zst out/base/manifest.json out/base/manifest.sig app/assets/packs/

app-test: app-pack ## Flutter analyze and the full app test suite (also renders docs/screenshots)
	cargo build -p muslimn-bridge --features dev-key
	cd app && flutter pub get && flutter analyze && flutter test

doc: ## API docs, warnings denied
	RUSTDOCFLAGS="-D warnings" cargo doc --workspace --no-deps

clean: ## remove build output
	cargo clean
	rm -rf out
