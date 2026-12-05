//! `muslimn-packer`: builds signed Muslimn packs from the raw datasets listed in `data/sources.json`.
//!
//! ```text
//! muslimn-packer check-sources            validate sources.json and print the license report
//! muslimn-packer fetch [--pin] [ID...]    download raw datasets, verify pinned hashes
//! muslimn-packer keygen --out FILE        create a signing key
//! muslimn-packer build-base --out DIR     build, check and sign the Quran base pack
//! muslimn-packer build-edition ID --pack-id P --out DIR   build a translation or tafsir pack from a QuranEnc edition
//! muslimn-packer verify DIR               re-verify a pack: signature, hashes, and the Quran checks
//! ```

// A command-line tool: stdout/stderr are its user interface.
#![allow(clippy::print_stdout, clippy::print_stderr)]

mod assemble;
mod edition;
mod fetch;
mod hadith;
mod integrity;
mod osm;
mod osm_map;
mod sources;
mod tanzil;

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use anyhow::{Context, Result, bail, ensure};
use clap::{Args, Parser, Subcommand};
use muslimn_pack::build::{
    PackSpec, dev_signing_key, generate_signing_key, signing_key_from_hex, write_adhkar_pack,
    write_base_pack, write_edition_pack, write_hadith_pack, write_map_pack, write_mosques_pack,
    write_tajweed_pack,
};
use muslimn_pack::{Pack, PackKind, SigningKey, SourceRef, Verifier};
use serde::Deserialize;

use sources::{Dataset, SourcesFile};

#[derive(Parser)]
#[command(
    name = "muslimn-packer",
    version,
    about = "Builds signed Muslimn content packs"
)]
struct Cli {
    /// Provenance and license record.
    #[arg(long, default_value = "data/sources.json", global = true)]
    sources: PathBuf,
    /// Where raw datasets live (git-ignored).
    #[arg(long, default_value = "data/raw", global = true)]
    raw: PathBuf,
    /// Which datasets each pack is built from.
    #[arg(long, default_value = "data/packs.json", global = true)]
    packs: PathBuf,
    #[command(subcommand)]
    command: Command,
}

#[derive(Subcommand)]
enum Command {
    /// Validate sources.json and print the license report.
    CheckSources,
    /// Download selected datasets and verify their pinned sha256.
    Fetch {
        /// Write the sha256 of datasets that are not pinned yet into sources.json.
        #[arg(long)]
        pin: bool,
        /// Dataset ids (default: every selected dataset with a download).
        ids: Vec<String>,
    },
    /// Generate an ed25519 signing key. The secret is written hex-encoded; keep it offline.
    Keygen {
        #[arg(long)]
        out: PathBuf,
    },
    /// Build, check and sign the Quran base pack.
    BuildBase {
        #[command(flatten)]
        signing: Signing,
        /// Output directory.
        #[arg(long)]
        out: PathBuf,
        /// Pin the Quran text digest in sources.json if it is not pinned yet.
        #[arg(long)]
        pin: bool,
    },
    /// Build, check and sign a translation or tafsir pack from a QuranEnc edition.
    BuildEdition {
        #[command(flatten)]
        signing: Signing,
        /// Dataset id in sources.json (a QuranEnc translation or tafsir).
        dataset: String,
        /// Pack id (kebab-case), for example `tr-fr-hamidullah`.
        #[arg(long)]
        pack_id: String,
        /// Content version, `YYYY.MM.N`.
        #[arg(long, default_value = "2026.12.0")]
        version: String,
        /// Output directory.
        #[arg(long)]
        out: PathBuf,
    },
    /// Build, check and sign one hadith collection pack from Open-Hadith-Data.
    BuildHadith {
        #[command(flatten)]
        signing: Signing,
        /// Collection folder name in the upstream repo (for example `Sahih_Al-Bukhari`).
        collection: String,
        /// Pack id (kebab-case), for example `hadith-bukhari`.
        #[arg(long)]
        pack_id: String,
        /// Content version, `YYYY.MM.N`.
        #[arg(long, default_value = "2026.12.0")]
        version: String,
        /// Output directory.
        #[arg(long)]
        out: PathBuf,
    },
    /// Build and sign the mosques pack from an OpenStreetMap extract (`data/raw/<dataset>/<file>`).
    BuildMosques {
        #[command(flatten)]
        signing: Signing,
        /// Pack id.
        #[arg(long, default_value = "mosques-dz")]
        pack_id: String,
        /// Content version, `YYYY.MM.N`.
        #[arg(long, default_value = "2026.12.0")]
        version: String,
        /// Output directory.
        #[arg(long)]
        out: PathBuf,
    },
    /// Build and sign the offline map pack (main roads, coastline, places) from the pinned OSM extract.
    BuildMap {
        #[command(flatten)]
        signing: Signing,
        /// Pack id.
        #[arg(long, default_value = "map-dz")]
        pack_id: String,
        /// Content version, `YYYY.MM.N`.
        #[arg(long, default_value = "2026.12.0")]
        version: String,
        /// Output directory.
        #[arg(long)]
        out: PathBuf,
    },
    /// Build and sign the tajweed pack from data/tajweed/tajweed.json (see data/scripts/build_tajweed.py).
    BuildTajweed {
        #[command(flatten)]
        signing: Signing,
        /// The mapped marks file.
        #[arg(long, default_value = "data/tajweed/tajweed.json")]
        input: PathBuf,
        /// Pack id.
        #[arg(long, default_value = "tajweed-hafs")]
        pack_id: String,
        /// Content version, `YYYY.MM.N`.
        #[arg(long, default_value = "2026.12.0")]
        version: String,
        /// Output directory.
        #[arg(long)]
        out: PathBuf,
    },
    /// Build and sign the adhkar pack from data/adhkar/adhkar.json.
    BuildAdhkar {
        #[command(flatten)]
        signing: Signing,
        /// The curated set (written by `data/scripts/build_adhkar.py`).
        #[arg(long, default_value = "data/adhkar/adhkar.json")]
        input: PathBuf,
        /// Pack id.
        #[arg(long, default_value = "adhkar")]
        pack_id: String,
        /// Output directory.
        #[arg(long)]
        out: PathBuf,
    },
    /// Re-verify a built pack (signature, hashes) and re-run the Quran integrity checks on its contents.
    Verify {
        /// Pack directory.
        dir: PathBuf,
        /// Trusted public keys, hex. The dev key is added with --dev-key.
        #[arg(long = "pubkey")]
        pubkeys: Vec<String>,
        /// Also trust the public development key (never for releases).
        #[arg(long)]
        dev_key: bool,
    },
}

#[derive(Args)]
struct Signing {
    /// File with the hex-encoded signing key (see `keygen`). Or set MUSLIMN_SIGNING_KEY.
    #[arg(long, conflicts_with = "dev_key")]
    key_file: Option<PathBuf>,
    /// Sign with the public development key. Packs signed this way are only trusted by debug builds.
    #[arg(long)]
    dev_key: bool,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct PacksFile {
    base: BaseRecipe,
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct BaseRecipe {
    version: String,
    language: String,
    /// Dataset id of the Quran text.
    text: String,
    /// Dataset id of the metadata (names, juz, pages).
    metadata: String,
}

fn main() -> Result<()> {
    let cli = Cli::parse();
    match cli.command {
        Command::CheckSources => check_sources(&cli.sources),
        Command::Fetch { pin, ref ids } => fetch::run(&cli.sources, &cli.raw, ids, pin),
        Command::Keygen { ref out } => keygen(out),
        Command::BuildBase {
            ref signing,
            ref out,
            pin,
        } => build_base(&cli, signing, out, pin),
        Command::BuildMosques {
            ref signing,
            ref pack_id,
            ref version,
            ref out,
        } => build_mosques(&cli, signing, pack_id, version, out),
        Command::BuildMap {
            ref signing,
            ref pack_id,
            ref version,
            ref out,
        } => build_map(&cli, signing, pack_id, version, out),
        Command::BuildTajweed {
            ref signing,
            ref input,
            ref pack_id,
            ref version,
            ref out,
        } => build_tajweed(&cli, signing, input, pack_id, version, out),
        Command::BuildAdhkar {
            ref signing,
            ref input,
            ref pack_id,
            ref out,
        } => build_adhkar(&cli, signing, input, pack_id, out),
        Command::BuildHadith {
            ref signing,
            ref collection,
            ref pack_id,
            ref version,
            ref out,
        } => build_hadith(&cli, signing, collection, pack_id, version, out),
        Command::BuildEdition {
            ref signing,
            ref dataset,
            ref pack_id,
            ref version,
            ref out,
        } => build_edition(&cli, signing, dataset, pack_id, version, out),
        Command::Verify {
            ref dir,
            ref pubkeys,
            dev_key,
        } => verify(dir, pubkeys, dev_key),
    }
}

fn check_sources(path: &Path) -> Result<()> {
    let sources = SourcesFile::load(path)?;
    println!(
        "{} datasets, license facts checked {}\n",
        sources.datasets.len(),
        sources.retrieved
    );
    println!("{:<10} {:<20} {:<10} id", "status", "verdict", "phase");
    for d in &sources.datasets {
        println!(
            "{:<10} {:<20} {:<10} {}",
            format!("{:?}", d.status).to_lowercase(),
            format!("{:?}", d.license.verdict),
            d.phase,
            d.id
        );
    }
    println!("\nsources.json is valid");
    Ok(())
}

fn keygen(out: &Path) -> Result<()> {
    ensure!(
        !out.exists(),
        "{} already exists; refusing to overwrite a key",
        out.display()
    );
    let key = generate_signing_key().map_err(|e| anyhow::anyhow!("{e}"))?;
    write_secret(out, &hex::encode(key.to_bytes()))?;
    println!(
        "secret key written to {} (keep it offline, never commit it)",
        out.display()
    );
    println!(
        "public key: {}",
        hex::encode(key.verifying_key().as_bytes())
    );
    Ok(())
}

#[cfg(unix)]
fn write_secret(path: &Path, contents: &str) -> Result<()> {
    use std::io::Write;
    use std::os::unix::fs::OpenOptionsExt;
    let mut file = std::fs::OpenOptions::new()
        .write(true)
        .create_new(true)
        .mode(0o600)
        .open(path)?;
    writeln!(file, "{contents}")?;
    Ok(())
}

#[cfg(not(unix))]
fn write_secret(path: &Path, contents: &str) -> Result<()> {
    std::fs::write(path, format!("{contents}\n"))?;
    Ok(())
}

fn load_signer(signing: &Signing) -> Result<SigningKey> {
    if signing.dev_key {
        eprintln!("warning: signing with the public development key; this pack is not a release");
        return Ok(dev_signing_key());
    }
    let hex_key = match (&signing.key_file, std::env::var("MUSLIMN_SIGNING_KEY")) {
        (Some(path), _) => {
            std::fs::read_to_string(path).with_context(|| format!("reading {}", path.display()))?
        }
        (None, Ok(value)) => value,
        (None, Err(_)) => {
            bail!("no signing key: pass --key-file, set MUSLIMN_SIGNING_KEY, or use --dev-key")
        }
    };
    signing_key_from_hex(&hex_key).map_err(|e| anyhow::anyhow!("{e}"))
}

fn read_raw(dataset: &Dataset, raw_root: &Path) -> Result<String> {
    dataset.require_cleared()?;
    let path = dataset.raw_path(raw_root)?;
    ensure!(
        path.exists(),
        "{}: {} is missing; run `muslimn-packer fetch`",
        dataset.id,
        path.display()
    );
    let pinned = dataset.sha256.as_deref().with_context(|| {
        format!(
            "{}: sha256 is not pinned in sources.json; run `muslimn-packer fetch --pin`",
            dataset.id
        )
    })?;
    let actual = fetch::sha256_of_file(&path)?;
    ensure!(
        actual == pinned,
        "{}: {} has sha256 {actual}, sources.json pins {pinned}",
        dataset.id,
        path.display()
    );
    std::fs::read_to_string(&path).with_context(|| format!("reading {}", path.display()))
}

fn source_ref(d: &Dataset) -> SourceRef {
    SourceRef {
        id: d.id.clone(),
        name: d.name.clone(),
        license: d.license.spdx.clone(),
        attribution: d.license.attribution.clone(),
        sha256: d.sha256.clone(),
    }
}

fn build_base(cli: &Cli, signing: &Signing, out: &Path, pin: bool) -> Result<()> {
    let mut sources = SourcesFile::load(&cli.sources)?;
    let recipe: PacksFile = serde_json::from_str(
        &std::fs::read_to_string(&cli.packs)
            .with_context(|| format!("reading {}", cli.packs.display()))?,
    )
    .with_context(|| format!("parsing {}", cli.packs.display()))?;
    let recipe = recipe.base;
    let signer = load_signer(signing)?;

    let text_ds = sources.dataset(&recipe.text)?.clone();
    let meta_ds = sources.dataset(&recipe.metadata)?.clone();
    let text = tanzil::parse_text(&read_raw(&text_ds, &cli.raw)?)?;
    let meta = tanzil::parse_metadata(&read_raw(&meta_ds, &cli.raw)?)?;
    let quran = assemble::assemble(&text, &meta)?;

    let problems = integrity::check_quran(&quran.surahs, &quran.ayat);
    if !problems.is_empty() {
        for p in &problems {
            eprintln!("integrity: {p}");
        }
        bail!(
            "{} integrity check(s) failed; refusing to build",
            problems.len()
        );
    }
    let digest = integrity::text_digest(&quran.ayat);
    match text_ds.integrity_str("ayat_text_sha256") {
        Some(pinned) => ensure!(
            pinned == digest,
            "the Quran text digest changed.\n  pinned  {pinned}\n  actual  {digest}\nThe upstream text differs from the reviewed one. Have it reviewed, then update `integrity.ayat_text_sha256` in sources.json."
        ),
        None if pin => {
            let target = sources
                .datasets
                .iter_mut()
                .find(|d| d.id == text_ds.id)
                .context("dataset vanished")?;
            let mut integrity = target
                .integrity
                .take()
                .unwrap_or_else(|| serde_json::json!({}));
            if let Some(map) = integrity.as_object_mut() {
                map.insert("ayat_text_sha256".into(), digest.clone().into());
            }
            target.integrity = Some(integrity);
            write_sources(&cli.sources, &sources)?;
            println!("pinned ayat_text_sha256 {digest}");
        }
        None => bail!(
            "ayat_text_sha256 is not pinned in sources.json (digest {digest}); review the text and re-run with --pin"
        ),
    }

    let extra_meta: BTreeMap<String, String> = [
        ("basmala".to_owned(), quran.basmala.clone()),
        ("basmala_note".to_owned(), "Opens every surah except at-Tawba (9). It is ayah 1 of al-Fatiha and not an ayah of the other surahs, so it is stored here once and removed from their first ayah.".to_owned()),
        ("license_notice".to_owned(), text.notice.clone()),
    ]
    .into();
    let spec = PackSpec {
        id: "base".into(),
        version: recipe.version,
        language: Some(recipe.language),
        sources: vec![source_ref(&text_ds), source_ref(&meta_ds)],
        extra_meta,
    };
    let manifest = write_base_pack(&spec, &quran.surahs, &quran.ayat, out, &signer)
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    println!(
        "built {} {} ({} surahs, {} ayat)",
        manifest.id,
        manifest.version,
        manifest.counts.get("surahs").copied().unwrap_or_default(),
        manifest.counts.get("ayat").copied().unwrap_or_default()
    );
    println!(
        "  database  {} bytes  sha256 {}",
        manifest.database.size, manifest.database.sha256
    );
    if let Some(d) = &manifest.download {
        println!("  download  {} bytes  sha256 {}", d.size, d.sha256);
    }
    println!(
        "  public key {}",
        hex::encode(signer.verifying_key().as_bytes())
    );
    Ok(())
}

fn build_edition(
    cli: &Cli,
    signing: &Signing,
    dataset_id: &str,
    pack_id: &str,
    version: &str,
    out: &Path,
) -> Result<()> {
    let sources = SourcesFile::load(&cli.sources)?;
    let signer = load_signer(signing)?;
    let ds = sources.dataset(dataset_id)?.clone();
    ds.require_cleared()?;
    let kind = match ds.kind.as_str() {
        "translation" => PackKind::Translation,
        "tafsir" => PackKind::Tafsir,
        other => bail!("{dataset_id} is a {other} dataset, not a translation or tafsir"),
    };
    let path = ds.raw_path(&cli.raw)?;
    ensure!(
        path.exists(),
        "{}: {} is missing; run `muslimn-packer fetch {}`",
        ds.id,
        path.display(),
        ds.id
    );
    let pinned = ds.sha256.as_deref().with_context(|| {
        format!(
            "{}: sha256 is not pinned; run `muslimn-packer fetch --pin {}`",
            ds.id, ds.id
        )
    })?;
    let actual = fetch::sha256_of_file(&path)?;
    ensure!(
        actual == pinned,
        "{}: raw file has sha256 {actual}, sources.json pins {pinned}",
        ds.id
    );

    // The Quran the edition explains: ayah counts per surah come from the reviewed Tanzil record.
    let text_ds = sources.dataset("tanzil-uthmani")?;
    let counts: Vec<u16> = text_ds
        .integrity
        .as_ref()
        .and_then(|i| i.get("ayat_per_surah"))
        .and_then(|a| serde_json::from_value(a.clone()).ok())
        .context("tanzil-uthmani has no integrity.ayat_per_surah")?;
    let entries = edition::read_quranenc(&path, &counts)?;

    let mut extra_meta = BTreeMap::new();
    extra_meta.insert(
        "license_notice".to_owned(),
        ds.license.attribution.clone().unwrap_or_default(),
    );
    for key in ["quranenc_key", "edition_version", "last_update"] {
        if let Some(value) = ds.integrity_str(key) {
            extra_meta.insert(key.to_owned(), value.to_owned());
        }
    }
    let spec = PackSpec {
        id: pack_id.to_owned(),
        version: version.to_owned(),
        language: Some(ds.language.clone()),
        sources: vec![source_ref(&ds)],
        extra_meta,
    };
    let manifest = write_edition_pack(&spec, kind, &entries, out, &signer)
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    println!(
        "built {} {} ({} entries, {} bytes, download {} bytes)",
        manifest.id,
        manifest.version,
        manifest.counts.get("entries").copied().unwrap_or_default(),
        manifest.database.size,
        manifest.download.as_ref().map_or(0, |d| d.size)
    );
    Ok(())
}

/// The pinned OpenStreetMap extract of Algeria: its dataset entry and its path, checked against
/// the sha256 in `sources.json`.
fn verified_extract(cli: &Cli, sources: &SourcesFile) -> Result<(sources::Dataset, PathBuf)> {
    let ds = sources.dataset("mosques-osm-geofabrik-algeria")?.clone();
    ds.require_cleared()?;
    let path = ds.raw_path(&cli.raw)?;
    ensure!(
        path.exists(),
        "{} is missing: download {}",
        path.display(),
        ds.download.as_deref().unwrap_or("the extract")
    );
    let pinned = ds.sha256.as_deref().with_context(|| {
        format!(
            "{}: sha256 is not pinned; run `muslimn-packer fetch --pin {}`",
            ds.id, ds.id
        )
    })?;
    let actual = fetch::sha256_of_file(&path)?;
    ensure!(
        actual == pinned,
        "{}: extract has sha256 {actual}, sources.json pins {pinned}",
        ds.id
    );
    Ok((ds, path))
}

fn build_mosques(
    cli: &Cli,
    signing: &Signing,
    pack_id: &str,
    version: &str,
    out: &Path,
) -> Result<()> {
    let sources = SourcesFile::load(&cli.sources)?;
    let signer = load_signer(signing)?;
    let (ds, path) = verified_extract(cli, &sources)?;
    let mosques = osm::read_mosques(&path)?;
    let named = mosques
        .iter()
        .filter(|m| m.name.is_some() || m.name_ar.is_some())
        .count();
    println!("{} mosques ({named} named)", mosques.len());
    let mut extra_meta = BTreeMap::new();
    extra_meta.insert(
        "license_notice".to_owned(),
        ds.license.attribution.clone().unwrap_or_default(),
    );
    extra_meta.insert("extract".to_owned(), ds.version.clone().unwrap_or_default());
    let spec = PackSpec {
        id: pack_id.to_owned(),
        version: version.to_owned(),
        language: None,
        sources: vec![source_ref(&ds)],
        extra_meta,
    };
    let manifest =
        write_mosques_pack(&spec, &mosques, out, &signer).map_err(|e| anyhow::anyhow!("{e}"))?;
    println!(
        "built {} {} ({} mosques, {} bytes, download {} bytes)",
        manifest.id,
        manifest.version,
        manifest.counts.get("mosques").copied().unwrap_or_default(),
        manifest.database.size,
        manifest.download.as_ref().map_or(0, |d| d.size)
    );
    Ok(())
}

fn build_map(cli: &Cli, signing: &Signing, pack_id: &str, version: &str, out: &Path) -> Result<()> {
    let sources = SourcesFile::load(&cli.sources)?;
    let signer = load_signer(signing)?;
    let (ds, path) = verified_extract(cli, &sources)?;
    let features = osm_map::read_map(&path)?;
    let count = |l: u8| features.iter().filter(|f| f.layer == l).count();
    println!(
        "{} roads, {} coast lines, {} places",
        count(muslimn_pack::map::layer::ROAD),
        count(muslimn_pack::map::layer::COAST),
        count(muslimn_pack::map::layer::PLACE)
    );
    let mut extra_meta = BTreeMap::new();
    extra_meta.insert(
        "license_notice".to_owned(),
        ds.license.attribution.clone().unwrap_or_default(),
    );
    extra_meta.insert("extract".to_owned(), ds.version.clone().unwrap_or_default());
    let spec = PackSpec {
        id: pack_id.to_owned(),
        version: version.to_owned(),
        language: None,
        sources: vec![source_ref(&ds)],
        extra_meta,
    };
    let manifest =
        write_map_pack(&spec, &features, out, &signer).map_err(|e| anyhow::anyhow!("{e}"))?;
    println!(
        "built {} {} ({} features, {} bytes, download {} bytes)",
        manifest.id,
        manifest.version,
        manifest.counts.get("features").copied().unwrap_or_default(),
        manifest.database.size,
        manifest.download.as_ref().map_or(0, |d| d.size)
    );
    Ok(())
}

fn build_tajweed(
    cli: &Cli,
    signing: &Signing,
    input: &Path,
    pack_id: &str,
    version: &str,
    out: &Path,
) -> Result<()> {
    let sources = SourcesFile::load(&cli.sources)?;
    let signer = load_signer(signing)?;
    let ds = sources.dataset("tajweed-cpfair")?.clone();
    ds.require_cleared()?;
    let upstream = ds.raw_path(&cli.raw)?;
    ensure!(
        upstream.exists(),
        "{} is missing: clone {}",
        upstream.display(),
        ds.download.as_deref().unwrap_or("the repository")
    );
    let pinned = ds
        .sha256
        .as_deref()
        .context("tajweed-cpfair: sha256 is not pinned")?;
    let actual = fetch::sha256_of_file(&upstream)?;
    ensure!(
        actual == pinned,
        "tajweed-cpfair: file has sha256 {actual}, sources.json pins {pinned}"
    );
    let text_ds = sources.dataset("tanzil-uthmani")?.clone();
    let text_sha = text_ds
        .sha256
        .clone()
        .context("tanzil-uthmani: sha256 is not pinned")?;
    let set: muslimn_pack::TajweedSet = serde_json::from_str(
        &std::fs::read_to_string(input).with_context(|| format!("reading {}", input.display()))?,
    )
    .with_context(|| format!("parsing {}", input.display()))?;
    let mut extra_meta = BTreeMap::new();
    extra_meta.insert(
        "license_notice".to_owned(),
        ds.license.attribution.clone().unwrap_or_default(),
    );
    let spec = PackSpec {
        id: pack_id.to_owned(),
        version: version.to_owned(),
        language: Some("ar".to_owned()),
        sources: vec![source_ref(&ds), source_ref(&text_ds)],
        extra_meta,
    };
    let manifest = write_tajweed_pack(&spec, &set, &text_sha, out, &signer)
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    println!(
        "built {} {} ({} rules, {} marks, {} bytes, download {} bytes)",
        manifest.id,
        manifest.version,
        manifest.counts.get("rules").copied().unwrap_or_default(),
        manifest.counts.get("marks").copied().unwrap_or_default(),
        manifest.database.size,
        manifest.download.as_ref().map_or(0, |d| d.size)
    );
    Ok(())
}

fn build_adhkar(
    cli: &Cli,
    signing: &Signing,
    input: &Path,
    pack_id: &str,
    out: &Path,
) -> Result<()> {
    let sources = SourcesFile::load(&cli.sources)?;
    let signer = load_signer(signing)?;
    let set: muslimn_pack::AdhkarSet = serde_json::from_str(
        &std::fs::read_to_string(input).with_context(|| format!("reading {}", input.display()))?,
    )
    .with_context(|| format!("parsing {}", input.display()))?;
    let text_ds = sources.dataset("tanzil-uthmani")?;
    let counts: Vec<u16> = text_ds
        .integrity
        .as_ref()
        .and_then(|i| i.get("ayat_per_surah"))
        .and_then(|a| serde_json::from_value(a.clone()).ok())
        .context("tanzil-uthmani has no integrity.ayat_per_surah")?;
    // The texts come from the Quran (Tanzil) and the hadith packs (Open-Hadith-Data): both credits
    // travel with the pack.
    let mut refs = Vec::new();
    let mut notice = Vec::new();
    for id in ["tanzil-uthmani", "hadith-open-hadith-data-ar"] {
        let ds = sources.dataset(id)?.clone();
        ds.require_cleared()?;
        if let Some(a) = &ds.license.attribution {
            notice.push(a.clone());
        }
        refs.push(source_ref(&ds));
    }
    let mut extra_meta = BTreeMap::new();
    extra_meta.insert("license_notice".to_owned(), notice.join(" "));
    let spec = PackSpec {
        id: pack_id.to_owned(),
        version: set.version.clone(),
        language: None,
        sources: refs,
        extra_meta,
    };
    let manifest = write_adhkar_pack(&spec, &set, &counts, out, &signer)
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    println!(
        "built {} {} ({} items in {} sections, {} bytes)",
        manifest.id,
        manifest.version,
        manifest.counts.get("items").copied().unwrap_or_default(),
        manifest.counts.get("sections").copied().unwrap_or_default(),
        manifest.database.size
    );
    Ok(())
}

fn build_hadith(
    cli: &Cli,
    signing: &Signing,
    collection: &str,
    pack_id: &str,
    version: &str,
    out: &Path,
) -> Result<()> {
    const DATASET: &str = "hadith-open-hadith-data-ar";
    let sources = SourcesFile::load(&cli.sources)?;
    let signer = load_signer(signing)?;
    let ds = sources.dataset(DATASET)?.clone();
    ds.require_cleared()?;
    let pins = ds
        .integrity
        .as_ref()
        .and_then(|i| i.get("csv"))
        .and_then(|c| c.get(collection))
        .with_context(|| format!("{DATASET}: no integrity.csv.{collection} in sources.json"))?;
    let file = pins["file"].as_str().context("integrity.csv: no file")?;
    let sha = pins["sha256"]
        .as_str()
        .context("integrity.csv: no sha256")?;
    let count = usize::try_from(pins["count"].as_u64().context("integrity.csv: no count")?)?;
    let path = cli
        .raw
        .join(DATASET)
        .join("repo")
        .join(collection)
        .join(file);
    ensure!(
        path.exists(),
        "{} is missing: clone Open-Hadith-Data at the pinned commit into {}",
        path.display(),
        cli.raw.join(DATASET).join("repo").display()
    );
    let actual = fetch::sha256_of_file(&path)?;
    ensure!(
        actual == sha,
        "{collection}: raw file has sha256 {actual}, sources.json pins {sha}"
    );
    let hadiths = hadith::read_collection(&path, count)?;

    let mut extra_meta = BTreeMap::new();
    extra_meta.insert(
        "license_notice".to_owned(),
        ds.license.attribution.clone().unwrap_or_default(),
    );
    extra_meta.insert("collection".to_owned(), collection.to_owned());
    extra_meta.insert("grades".to_owned(), "none".to_owned());
    let mut source = source_ref(&ds);
    source.sha256 = Some(sha.to_owned());
    let spec = PackSpec {
        id: pack_id.to_owned(),
        version: version.to_owned(),
        language: Some(ds.language.clone()),
        sources: vec![source],
        extra_meta,
    };
    let manifest =
        write_hadith_pack(&spec, &hadiths, out, &signer).map_err(|e| anyhow::anyhow!("{e}"))?;
    println!(
        "built {} {} ({} hadith, {} bytes, download {} bytes)",
        manifest.id,
        manifest.version,
        manifest.counts.get("hadith").copied().unwrap_or_default(),
        manifest.database.size,
        manifest.download.as_ref().map_or(0, |d| d.size)
    );
    Ok(())
}

fn verify(dir: &Path, pubkeys: &[String], dev_key: bool) -> Result<()> {
    let mut keys = Verifier::from_hex_keys(pubkeys).map_err(|e| anyhow::anyhow!("{e}"))?;
    if dev_key {
        keys = keys.trusting(dev_signing_key().verifying_key());
    }
    let pack = Pack::open(dir, &keys).map_err(|e| anyhow::anyhow!("{e}"))?;
    let surahs = pack.surahs().map_err(|e| anyhow::anyhow!("{e}"))?;
    let mut ayat = Vec::new();
    for s in &surahs {
        ayat.extend(pack.surah_ayat(s.id).map_err(|e| anyhow::anyhow!("{e}"))?);
    }
    ayat.sort_by_key(|a| a.ordinal);
    let problems = integrity::check_quran(&surahs, &ayat);
    for p in &problems {
        eprintln!("integrity: {p}");
    }
    ensure!(
        problems.is_empty(),
        "{} integrity check(s) failed",
        problems.len()
    );
    println!(
        "ok: {} {} verified (signature, sha256, {} surahs, {} ayat, text digest {})",
        pack.manifest().id,
        pack.manifest().version,
        surahs.len(),
        ayat.len(),
        integrity::text_digest(&ayat)
    );
    Ok(())
}

/// Rewrites sources.json with stable, reviewable formatting.
pub(crate) fn write_sources(path: &Path, sources: &SourcesFile) -> Result<()> {
    let mut text = serde_json::to_string_pretty(sources)?;
    text.push('\n');
    std::fs::write(path, text).with_context(|| format!("writing {}", path.display()))
}
