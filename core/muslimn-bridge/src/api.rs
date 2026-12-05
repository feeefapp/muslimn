//! Request routing and the handlers behind every method. See `docs/bridge.md` for the contract.

use std::panic::{AssertUnwindSafe, catch_unwind};
use std::path::PathBuf;

use muslimn_core::hijri::HijriDate;
use muslimn_core::prayer::{self, Method, Params};
use muslimn_core::{Coordinates, Date, magnetic, qibla, text};
use muslimn_pack::quran::AyahRange;
use muslimn_pack::{Pack, SearchOptions, Verifier, install};
use serde::Deserialize;
use serde_json::{Value, json};

use crate::error::BridgeError;
use crate::state::{self, State};

type Reply = Result<Value, BridgeError>;

#[derive(Deserialize)]
struct Request {
    method: String,
    #[serde(default)]
    params: Value,
}

/// Parses `request_json`, runs it, and renders `{"ok": ...}` or `{"error": ...}`.
pub(crate) fn handle(request_json: &str) -> String {
    let outcome = catch_unwind(AssertUnwindSafe(|| run(request_json)))
        .unwrap_or_else(|_| Err(BridgeError::new("internal", "a handler panicked")));
    let body = match outcome {
        Ok(value) => json!({ "ok": value }),
        Err(e) => json!({ "error": { "code": e.code, "message": e.message } }),
    };
    body.to_string()
}

fn run(request_json: &str) -> Reply {
    let request: Request = serde_json::from_str(request_json)?;
    let params = request.params;
    match request.method.as_str() {
        "version" => Ok(version()),
        "trust.configure" => trust_configure(&params),
        "pack.install" => pack_install(&params),
        "pack.open" => pack_open(&params),
        "pack.info" => pack_info(&params),
        "quran.surahs" => with_pack(&params, |p| Ok(json!(p.surahs()?))),
        "quran.surah" => {
            let surah: u16 = field(&params, "surah")?;
            with_pack(&params, |p| Ok(json!(p.surah_ayat(surah)?)))
        }
        "quran.ayah" => {
            let (surah, number): (u16, u16) = (field(&params, "surah")?, field(&params, "number")?);
            with_pack(&params, |p| Ok(json!(p.ayah(surah, number)?)))
        }
        "quran.resolve" => {
            let reference: String = field(&params, "reference")?;
            let range = AyahRange::parse(&reference)?;
            with_pack(&params, |p| Ok(json!(p.resolve(&range)?)))
        }
        "quran.page" => {
            let page: u16 = field(&params, "page")?;
            with_pack(&params, |p| Ok(json!(p.page(page)?)))
        }
        "quran.juz" => {
            let juz: u8 = field(&params, "juz")?;
            with_pack(&params, |p| Ok(json!(p.juz(juz)?)))
        }
        "quran.search" => quran_search(&params),
        "edition.entry" => {
            let (surah, number): (u16, u16) = (field(&params, "surah")?, field(&params, "number")?);
            with_edition(&params, |p| Ok(json!(p.edition_entry(surah, number)?)))
        }
        "edition.surah" => {
            let surah: u16 = field(&params, "surah")?;
            with_edition(&params, |p| Ok(json!(p.edition_surah(surah)?)))
        }
        "edition.search" => edition_search(&params),
        "mosques.nearest" => {
            let (lat, lon): (f64, f64) = (field(&params, "lat")?, field(&params, "lon")?);
            let limit: usize = opt(&params, "limit")?.unwrap_or(20);
            let max_km: f64 = opt(&params, "max_km")?.unwrap_or(25.0);
            with_edition(&params, |p| {
                Ok(json!(p.nearest_mosques(lat, lon, limit, max_km)?))
            })
        }
        "map.features" => {
            let (south, west, north, east): (f64, f64, f64, f64) = (
                field(&params, "south")?,
                field(&params, "west")?,
                field(&params, "north")?,
                field(&params, "east")?,
            );
            let zoom: f64 = opt(&params, "zoom")?.unwrap_or(10.0);
            // Fewer, bigger things when zoomed out.
            let road_max = if zoom < 7.0 {
                1
            } else if zoom < 9.0 {
                2
            } else {
                3
            };
            let place_max = if zoom < 8.0 {
                0
            } else if zoom < 10.0 {
                1
            } else {
                2
            };
            with_edition(&params, |p| {
                Ok(json!(p.map_features(
                    (south, west, north, east),
                    road_max,
                    place_max
                )?))
            })
        }
        "tajweed.surah" => {
            let surah: u16 = field(&params, "surah")?;
            with_edition(&params, |p| Ok(json!(p.tajweed_surah(surah)?)))
        }
        "adhkar.sections" => with_edition(&params, |p| Ok(json!(p.adhkar_sections()?))),
        "adhkar.items" => {
            let section: String = field(&params, "section")?;
            with_edition(&params, |p| Ok(json!(p.adhkar_items(&section)?)))
        }
        "hadith.get" => {
            let number: u32 = field(&params, "number")?;
            with_edition(&params, |p| Ok(json!(p.hadith(number)?)))
        }
        "hadith.range" => {
            let from: u32 = opt(&params, "from")?.unwrap_or(1);
            let limit: u32 = opt(&params, "limit")?.unwrap_or(50);
            with_edition(&params, |p| Ok(json!(p.hadith_range(from, limit)?)))
        }
        "hadith.search" => hadith_search(&params),
        "prayer.methods" => Ok(prayer_methods()),
        "prayer.times" => prayer_times(&params),
        "qibla.compute" => qibla_compute(&params),
        "hijri.from_gregorian" => hijri_from_gregorian(&params),
        "text.normalize" => {
            let input: String = field(&params, "text")?;
            Ok(json!(text::normalize_arabic(&input)))
        }
        other => Err(BridgeError::new(
            "unknown_method",
            format!("no method {other:?}"),
        )),
    }
}

/// A required field of `params`, with a clear error naming it.
fn field<T: for<'de> Deserialize<'de>>(params: &Value, name: &str) -> Result<T, BridgeError> {
    let value = params
        .get(name)
        .ok_or_else(|| BridgeError::bad(format!("missing parameter {name:?}")))?;
    serde_json::from_value(value.clone())
        .map_err(|e| BridgeError::bad(format!("parameter {name:?}: {e}")))
}

/// An optional field of `params`.
fn opt<T: for<'de> Deserialize<'de>>(params: &Value, name: &str) -> Result<Option<T>, BridgeError> {
    match params.get(name) {
        None | Some(Value::Null) => Ok(None),
        Some(value) => serde_json::from_value(value.clone())
            .map(Some)
            .map_err(|e| BridgeError::bad(format!("parameter {name:?}: {e}"))),
    }
}

fn version() -> Value {
    json!({
        "bridge": env!("CARGO_PKG_VERSION"),
        "dev_key_available": cfg!(feature = "dev-key"),
    })
}

// ---------------------------------------------------------------------------------------------
// Trust and packs
// ---------------------------------------------------------------------------------------------

/// Replaces the set of trusted signing keys. `keys` are 64-hex-character ed25519 public keys;
/// `dev: true` additionally trusts the public development key (only in `dev-key` builds).
fn trust_configure(params: &Value) -> Reply {
    let keys: Vec<String> = opt(params, "keys")?.unwrap_or_default();
    let dev: bool = opt(params, "dev")?.unwrap_or(false);
    #[allow(unused_mut)]
    let mut verifier = Verifier::from_hex_keys(&keys)?;
    if dev {
        #[cfg(feature = "dev-key")]
        {
            verifier = verifier.trusting(muslimn_pack::build::dev_signing_key().verifying_key());
        }
        #[cfg(not(feature = "dev-key"))]
        return Err(BridgeError::bad(
            "this build cannot trust the development key",
        ));
    }
    let count = keys.len() + usize::from(dev);
    state::lock().verifier = verifier;
    Ok(json!({ "trusted_keys": count }))
}

fn pack_install(params: &Value) -> Reply {
    let download: PathBuf = field(params, "download")?;
    let manifest: PathBuf = field(params, "manifest")?;
    let signature: PathBuf = field(params, "signature")?;
    let root: PathBuf = field(params, "root")?;
    let allow_downgrade: bool = opt(params, "allow_downgrade")?.unwrap_or(false);

    let read = |path: &PathBuf| {
        std::fs::read(path).map_err(|e| BridgeError::bad(format!("{}: {e}", path.display())))
    };
    let (manifest_bytes, signature_bytes) = (read(&manifest)?, read(&signature)?);
    let policy = if allow_downgrade {
        install::Downgrade::Allow
    } else {
        install::Downgrade::Refuse
    };
    let st = state::lock();
    let dir = install::install_with(
        &download,
        &manifest_bytes,
        &signature_bytes,
        &root,
        &st.verifier,
        policy,
    )?;
    Ok(json!({ "dir": dir }))
}

fn pack_open(params: &Value) -> Reply {
    let dir: PathBuf = field(params, "dir")?;
    let quick: bool = opt(params, "quick")?.unwrap_or(false);
    let mut st = state::lock();
    let pack = if quick {
        Pack::open_quick(&dir, &st.verifier)?
    } else {
        Pack::open(&dir, &st.verifier)?
    };
    let manifest = json!(pack.manifest());
    st.packs.insert(pack.manifest().id.clone(), pack);
    Ok(manifest)
}

fn pack_info(params: &Value) -> Reply {
    with_pack(params, |pack| {
        let meta = |key: &str| -> Result<Value, BridgeError> { Ok(json!(pack.meta(key)?)) };
        Ok(json!({
            "manifest": pack.manifest(),
            "basmala": meta("basmala")?,
            "license_notice": meta("license_notice")?,
        }))
    })
}

/// Runs `f` on the open pack named by `params.pack` (default `base`).
fn with_pack(params: &Value, f: impl FnOnce(&Pack) -> Reply) -> Reply {
    let id: String = opt(params, "pack")?.unwrap_or_else(|| "base".to_owned());
    let st: std::sync::MutexGuard<'_, State> = state::lock();
    let pack = st
        .packs
        .get(&id)
        .ok_or_else(|| BridgeError::new("no_pack", format!("pack {id:?} is not open")))?;
    f(pack)
}

/// Runs `f` on the open edition pack named by the required `params.pack` (a translation or tafsir).
fn with_edition(params: &Value, f: impl FnOnce(&Pack) -> Reply) -> Reply {
    let id: String = field(params, "pack")?;
    let st: std::sync::MutexGuard<'_, State> = state::lock();
    let pack = st
        .packs
        .get(&id)
        .ok_or_else(|| BridgeError::new("no_pack", format!("pack {id:?} is not open")))?;
    f(pack)
}

fn edition_search(params: &Value) -> Reply {
    let query: String = field(params, "query")?;
    let defaults = SearchOptions::default();
    let options = SearchOptions {
        limit: opt(params, "limit")?.unwrap_or(defaults.limit),
        prefix: opt(params, "prefix")?.unwrap_or(defaults.prefix),
        phrase: opt(params, "phrase")?.unwrap_or(defaults.phrase),
    };
    with_edition(params, |pack| {
        let mut results = Vec::new();
        for hit in pack.search_edition(&query, &options)? {
            let spans = text::match_spans(&hit.entry.text, &query, options.prefix);
            results.push(json!({ "entry": hit.entry, "rank": hit.rank, "spans": spans }));
        }
        Ok(Value::Array(results))
    })
}

fn hadith_search(params: &Value) -> Reply {
    let query: String = field(params, "query")?;
    let defaults = SearchOptions::default();
    let options = SearchOptions {
        limit: opt(params, "limit")?.unwrap_or(defaults.limit),
        prefix: opt(params, "prefix")?.unwrap_or(defaults.prefix),
        phrase: opt(params, "phrase")?.unwrap_or(defaults.phrase),
    };
    with_edition(params, |pack| {
        let mut results = Vec::new();
        for hit in pack.search_hadith(&query, &options)? {
            let spans = text::match_spans(&hit.hadith.text, &query, options.prefix);
            results.push(json!({ "hadith": hit.hadith, "rank": hit.rank, "spans": spans }));
        }
        Ok(Value::Array(results))
    })
}

fn quran_search(params: &Value) -> Reply {
    let query: String = field(params, "query")?;
    let defaults = SearchOptions::default();
    let options = SearchOptions {
        limit: opt(params, "limit")?.unwrap_or(defaults.limit),
        prefix: opt(params, "prefix")?.unwrap_or(defaults.prefix),
        phrase: opt(params, "phrase")?.unwrap_or(defaults.phrase),
    };
    with_pack(params, |pack| {
        let mut results = Vec::new();
        for hit in pack.search_quran(&query, &options)? {
            let ayah = pack.ayah(hit.surah, hit.number)?;
            let spans = text::match_spans(&ayah.text, &query, options.prefix);
            results.push(json!({ "ayah": ayah, "rank": hit.rank, "spans": spans }));
        }
        Ok(Value::Array(results))
    })
}

// ---------------------------------------------------------------------------------------------
// Prayer times and qibla
// ---------------------------------------------------------------------------------------------

fn prayer_methods() -> Value {
    Value::Array(
        Method::ALL
            .iter()
            .map(|&m| json!({ "id": m.id(), "params": Params::for_method(m) }))
            .collect(),
    )
}

fn coordinates(params: &Value) -> Result<Coordinates, BridgeError> {
    Ok(Coordinates::new(
        field(params, "latitude")?,
        field(params, "longitude")?,
    )?)
}

fn date(params: &Value) -> Result<Date, BridgeError> {
    let raw: String = field(params, "date")?;
    Date::try_from(raw).map_err(BridgeError::from)
}

/// Today's and tomorrow's times plus the night markers. `params` is either a full `Params` object
/// under `"params"`, or `"method": "<id>"` for the method's published parameters; `"adjustments"`
/// (whole minutes per prayer) are added on top in the second form.
fn prayer_times(params: &Value) -> Reply {
    let at = coordinates(params)?;
    let day = date(params)?;
    let calc: Params = match opt::<Params>(params, "params")? {
        Some(full) => full,
        None => {
            let id: String = field(params, "method")?;
            let method = Method::from_id(&id)
                .ok_or_else(|| BridgeError::bad(format!("unknown method {id:?}")))?;
            let mut base = Params::for_method(method);
            if let Some(adjustments) = opt(params, "adjustments")? {
                base.adjustments = adjustments;
            }
            if let Some(asr) = opt(params, "asr")? {
                base.asr = asr;
            }
            base
        }
    };
    let today = prayer::prayer_times(day, at, &calc)?;
    let tomorrow = prayer::prayer_times(day.add_days(1)?, at, &calc)?;
    Ok(json!({
        "today": today,
        "tomorrow": tomorrow,
        "sunnah": prayer::sunnah_times(&today, &tomorrow),
    }))
}

/// The tabular Islamic civil date of a Gregorian date, moved by `adjust` days (0 by default).
/// `basis` says what the answer is, so callers never present it as an official date.
fn hijri_from_gregorian(params: &Value) -> Reply {
    let day = date(params)?;
    let adjust: i32 = opt(params, "adjust")?.unwrap_or(0);
    let h = HijriDate::from_gregorian(day, adjust)?;
    Ok(json!({
        "year": h.year(),
        "month": h.month(),
        "day": h.day(),
        "basis": "tabular_civil",
    }))
}

fn qibla_compute(params: &Value) -> Reply {
    let at = coordinates(params)?;
    let day = date(params)?;
    let q = qibla::qibla(at);
    Ok(json!({
        "bearing_deg": q.bearing_deg,
        "distance_m": q.distance_m,
        "at_kaaba": q.is_at_kaaba(),
        "declination_deg": magnetic::declination(at, day),
    }))
}
