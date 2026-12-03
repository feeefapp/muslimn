//! The tools: definitions (name, description, JSON schema, annotations) and their handlers.
//!
//! Every handler is a thin adapter: it validates arguments, calls `muslimn-core` or `muslimn-pack` (the same
//! functions the app reaches through the bridge) and shapes the answer. No religious logic lives
//! here, and nothing here gives rulings.

use muslimn_core::hijri::HijriDate;
use muslimn_core::prayer::{self, Asr, Method, Params, PrayerTimes};
use muslimn_core::{Coordinates, Date, UnixSeconds, qibla};
use muslimn_pack::{Ayah, Pack, SearchOptions, Surah};
use serde_json::{Map, Value, json};

use crate::pack::PackState;

/// Added to every result that touches religious content or calculation.
pub const NOTICE: &str =
    "Not a fatwa. Verbatim text and calculations only; ask a qualified scholar for rulings.";

/// Most ayat one `quran_get_ayah` call returns; keeps answers a sensible size.
const MAX_RANGE: i64 = 50;
/// Hard cap on `quran_search` results.
const MAX_SEARCH: i64 = 50;

type Args = Map<String, Value>;
type ToolResult = Result<Value, String>;

/// What handlers can see: the pack, or the reason there is none.
pub struct Context {
    pack: PackState,
    editions: Vec<Pack>,
}

impl Context {
    /// A context over the given pack state.
    #[must_use]
    pub fn new(pack: PackState) -> Self {
        Self {
            pack,
            editions: Vec::new(),
        }
    }

    /// A context that also serves these verified edition packs (translations and tafsir).
    #[must_use]
    pub fn with_editions(pack: PackState, editions: Vec<Pack>) -> Self {
        Self { pack, editions }
    }

    fn edition(&self, id: &str) -> Result<&Pack, String> {
        self.editions
            .iter()
            .find(|p| p.manifest().id == id)
            .ok_or_else(|| {
                let ids: Vec<&str> = self
                    .editions
                    .iter()
                    .map(|p| p.manifest().id.as_str())
                    .collect();
                if ids.is_empty() {
                    "no editions are loaded (start muslimn-mcp with --editions <dir> or set \
                     MUSLIMN_EDITIONS)"
                        .to_owned()
                } else {
                    format!("unknown edition {id:?}; available: {}", ids.join(", "))
                }
            })
    }

    fn pack(&self) -> Result<&Pack, String> {
        match &self.pack {
            PackState::Ready(pack) => Ok(pack),
            PackState::Unavailable(reason) => Err(format!(
                "The Quran pack is not available: {reason}. Start muslimn-mcp with --pack <dir> or \
                 set MUSLIMN_PACK to a verified Muslimn base pack. The prayer_times, qibla and \
                 hijri_date tools work without it."
            )),
        }
    }
}

struct Tool {
    name: &'static str,
    title: &'static str,
    description: &'static str,
    schema: fn() -> Value,
    run: fn(&Context, &Args) -> ToolResult,
}

const TOOLS: [Tool; 8] = [
    Tool {
        name: "quran_get_ayah",
        title: "Quran: get ayah",
        description: "Fetch one ayah, or a consecutive range within one surah, of the Quran in the \
            Arabic Uthmani text, quoted verbatim from a signature-verified pack. Returns the \
            citation (for example \"Quran 2:255\"), the surah name, and per ayah the juz, hizb \
            quarter, mushaf page and sajdah marker. Always quote the text unchanged and cite it. \
            Gives no translation, tafsir or rulings.",
        schema: schema_get_ayah,
        run: quran_get_ayah,
    },
    Tool {
        name: "quran_search",
        title: "Quran: search",
        description: "Search the Quran by Arabic words (diacritics and letter variants are ignored; \
            the last word matches as a prefix). Returns the best matching ayat, most relevant \
            first, each with its verbatim Arabic text and citation. The query must be Arabic; \
            transliteration and other languages are not supported.",
        schema: schema_search,
        run: quran_search,
    },
    Tool {
        name: "quran_surah_info",
        title: "Quran: surah info",
        description: "Metadata for one surah: Arabic name, transliteration, English meaning, Meccan or \
            Medinan classification, order of revelation, number of ayat, first and last page and \
            juz, and the ayat with a sajdah marker. Contains no Quran text.",
        schema: schema_surah_info,
        run: quran_surah_info,
    },
    Tool {
        name: "edition_get",
        title: "Translation or tafsir: get ayah",
        description: "Fetch what a translation or tafsir edition says about one ayah, quoted verbatim \
            from a signature-verified pack, with its source credit. Editions are named by id, for \
            example tr-fr-hamidullah, tr-en-saheeh (translations) or tafsir-ar-muyassar (tafsir); a \
            tafsir entry may cover several ayat, and the range is returned. Always quote unchanged, \
            name the edition, and never present a translation as the Quran itself.",
        schema: schema_edition_get,
        run: edition_get,
    },
    Tool {
        name: "edition_search",
        title: "Translation or tafsir: search",
        description: "Search the text of one translation or tafsir edition by words in its own \
            language. Returns the best matching entries, most relevant first, each verbatim with \
            its citation. Use quran_search for the Arabic Quran text.",
        schema: schema_edition_search,
        run: edition_search,
    },
    Tool {
        name: "prayer_times",
        title: "Prayer times",
        description: "Compute the five daily prayer times, sunrise and the Sunnah night markers \
            (middle and last third of the night) for a place and a civil date, using a published \
            calculation method. Times are returned as local clock times at the given UTC offset \
            plus ISO 8601 and Unix seconds. The offset is not looked up from the location, so \
            pass the one in force there on that date. Polar summer or winter can make some times \
            impossible; that is reported as an error.",
        schema: schema_prayer_times,
        run: prayer_times,
    },
    Tool {
        name: "qibla",
        title: "Qibla direction",
        description: "Direction of the Qibla (the Kaaba in Makkah) from a place: the initial \
            great-circle bearing in degrees clockwise from true north, and the distance in \
            kilometres. True north, not magnetic: a compass needs the local declination added.",
        schema: schema_qibla,
        run: qibla_tool,
    },
    Tool {
        name: "hijri_date",
        title: "Hijri date",
        description: "Convert a Gregorian date to the Hijri date using the tabular Islamic civil \
            calendar, a fixed rule. It can differ by a day from the date a country announces from \
            moon sighting, and it does not decide Ramadan, Eid or any other observance.",
        schema: schema_hijri,
        run: hijri_date,
    },
];

/// True if `name` is one of the tools.
#[must_use]
pub fn exists(name: &str) -> bool {
    TOOLS.iter().any(|t| t.name == name)
}

/// Runs a tool. `Err` is a message for the assistant (becomes an `isError` result).
///
/// # Errors
///
/// A human-readable message for bad arguments or a failed lookup.
pub fn call(ctx: &Context, name: &str, args: &Args) -> ToolResult {
    let tool = TOOLS
        .iter()
        .find(|t| t.name == name)
        .ok_or_else(|| format!("unknown tool: {name}"))?;
    (tool.run)(ctx, args)
}

/// The `tools/list` entries.
#[must_use]
pub fn definitions() -> Vec<Value> {
    TOOLS
        .iter()
        .map(|t| {
            json!({
                "name": t.name,
                "title": t.title,
                "description": t.description,
                "inputSchema": (t.schema)(),
                "annotations": {
                    "title": t.title,
                    "readOnlyHint": true,
                    "destructiveHint": false,
                    "idempotentHint": true,
                    "openWorldHint": false,
                },
            })
        })
        .collect()
}

// ---------------------------------------------------------------------------------------------
// Schemas
// ---------------------------------------------------------------------------------------------

fn schema_get_ayah() -> Value {
    json!({
        "type": "object",
        "properties": {
            "surah": { "type": "integer", "minimum": 1, "maximum": 114, "description": "Surah number." },
            "ayah": { "type": "integer", "minimum": 1, "maximum": 286, "description": "Ayah number within the surah (first ayah of the range)." },
            "to_ayah": { "type": "integer", "minimum": 1, "maximum": 286, "description": "Optional last ayah of a range in the same surah, inclusive. At most 50 ayat per call." }
        },
        "required": ["surah", "ayah"],
        "additionalProperties": false
    })
}

fn schema_search() -> Value {
    json!({
        "type": "object",
        "properties": {
            "query": { "type": "string", "minLength": 1, "maxLength": 200, "description": "Arabic words to search for." },
            "limit": { "type": "integer", "minimum": 1, "maximum": 50, "default": 10, "description": "Maximum number of ayat to return." },
            "phrase": { "type": "boolean", "default": false, "description": "Require the words to appear next to each other, in order." }
        },
        "required": ["query"],
        "additionalProperties": false
    })
}

fn schema_edition_get() -> Value {
    json!({
        "type": "object",
        "properties": {
            "edition": { "type": "string", "minLength": 1, "maxLength": 64, "description": "Edition id, for example tr-en-saheeh." },
            "surah": { "type": "integer", "minimum": 1, "maximum": 114, "description": "Surah number." },
            "ayah": { "type": "integer", "minimum": 1, "maximum": 286, "description": "Ayah number within the surah." }
        },
        "required": ["edition", "surah", "ayah"],
        "additionalProperties": false
    })
}

fn schema_edition_search() -> Value {
    json!({
        "type": "object",
        "properties": {
            "edition": { "type": "string", "minLength": 1, "maxLength": 64, "description": "Edition id, for example tafsir-ar-muyassar." },
            "query": { "type": "string", "minLength": 1, "maxLength": 200, "description": "Words to search for, in the edition's language." },
            "limit": { "type": "integer", "minimum": 1, "maximum": 50, "default": 10, "description": "Maximum number of entries to return." }
        },
        "required": ["edition", "query"],
        "additionalProperties": false
    })
}

fn schema_surah_info() -> Value {
    json!({
        "type": "object",
        "properties": {
            "surah": { "type": "integer", "minimum": 1, "maximum": 114, "description": "Surah number." }
        },
        "required": ["surah"],
        "additionalProperties": false
    })
}

fn schema_prayer_times() -> Value {
    let methods: Vec<&str> = Method::ALL.iter().map(|m| m.id()).collect();
    json!({
        "type": "object",
        "properties": {
            "latitude": { "type": "number", "minimum": -90, "maximum": 90, "description": "Degrees north (negative south)." },
            "longitude": { "type": "number", "minimum": -180, "maximum": 180, "description": "Degrees east (negative west)." },
            "date": { "type": "string", "pattern": "^\\d{4}-\\d{2}-\\d{2}$", "description": "Civil date at the location, YYYY-MM-DD." },
            "utc_offset": { "type": "string", "default": "+00:00", "description": "UTC offset in force at the location on that date, such as \"+01:00\", \"-05:00\", \"+0530\" or \"Z\". IANA zone names are not supported." },
            "method": { "type": "string", "enum": methods, "default": "muslim_world_league", "description": "Calculation method (an authority's published angles)." },
            "hanafi_asr": { "type": "boolean", "default": false, "description": "Use the Hanafi Asr (shadow twice the object's height) instead of the standard one." }
        },
        "required": ["latitude", "longitude", "date"],
        "additionalProperties": false
    })
}

fn schema_qibla() -> Value {
    json!({
        "type": "object",
        "properties": {
            "latitude": { "type": "number", "minimum": -90, "maximum": 90, "description": "Degrees north (negative south)." },
            "longitude": { "type": "number", "minimum": -180, "maximum": 180, "description": "Degrees east (negative west)." }
        },
        "required": ["latitude", "longitude"],
        "additionalProperties": false
    })
}

fn schema_hijri() -> Value {
    json!({
        "type": "object",
        "properties": {
            "date": { "type": "string", "pattern": "^\\d{4}-\\d{2}-\\d{2}$", "description": "Gregorian date, YYYY-MM-DD." },
            "adjust": { "type": "integer", "minimum": -2, "maximum": 2, "default": 0, "description": "Shift the result by whole days (to follow a local announcement)." }
        },
        "required": ["date"],
        "additionalProperties": false
    })
}

// ---------------------------------------------------------------------------------------------
// Argument helpers
// ---------------------------------------------------------------------------------------------

/// Rejects arguments the schema does not list, so a misspelled name is caught, not ignored.
fn only(args: &Args, allowed: &[&str]) -> Result<(), String> {
    match args.keys().find(|k| !allowed.contains(&k.as_str())) {
        Some(extra) => Err(format!(
            "unknown argument {extra:?}; allowed: {}",
            allowed.join(", ")
        )),
        None => Ok(()),
    }
}

fn opt_int(args: &Args, name: &str, min: i64, max: i64) -> Result<Option<i64>, String> {
    match args.get(name) {
        None | Some(Value::Null) => Ok(None),
        Some(v) => {
            let n = v
                .as_i64()
                .ok_or_else(|| format!("{name} must be an integer"))?;
            if (min..=max).contains(&n) {
                Ok(Some(n))
            } else {
                Err(format!("{name} must be between {min} and {max}, got {n}"))
            }
        }
    }
}

fn int(args: &Args, name: &str, min: i64, max: i64) -> Result<i64, String> {
    opt_int(args, name, min, max)?.ok_or_else(|| format!("missing required argument {name}"))
}

fn number(args: &Args, name: &str) -> Result<f64, String> {
    args.get(name)
        .ok_or_else(|| format!("missing required argument {name}"))?
        .as_f64()
        .ok_or_else(|| format!("{name} must be a number"))
}

fn string<'a>(args: &'a Args, name: &str) -> Result<&'a str, String> {
    args.get(name)
        .ok_or_else(|| format!("missing required argument {name}"))?
        .as_str()
        .ok_or_else(|| format!("{name} must be a string"))
}

fn opt_bool(args: &Args, name: &str) -> Result<Option<bool>, String> {
    match args.get(name) {
        None | Some(Value::Null) => Ok(None),
        Some(v) => v
            .as_bool()
            .map(Some)
            .ok_or_else(|| format!("{name} must be true or false")),
    }
}

fn coordinates(args: &Args) -> Result<Coordinates, String> {
    Coordinates::new(number(args, "latitude")?, number(args, "longitude")?)
        .map_err(|e| e.to_string())
}

fn date(args: &Args) -> Result<Date, String> {
    Date::try_from(string(args, "date")?.to_owned()).map_err(|e| e.to_string())
}

fn small(n: i64) -> Result<u16, String> {
    u16::try_from(n).map_err(|_| format!("{n} is out of range"))
}

// ---------------------------------------------------------------------------------------------
// Quran
// ---------------------------------------------------------------------------------------------

fn surah_meta(pack: &Pack, id: u16) -> Result<Surah, String> {
    pack.surahs()
        .map_err(|e| e.to_string())?
        .into_iter()
        .find(|s| s.id == id)
        .ok_or_else(|| format!("surah {id} does not exist (surahs are numbered 1 to 114)"))
}

fn reference(surah: u16, from: u16, to: u16) -> String {
    if from == to {
        format!("{surah}:{from}")
    } else {
        format!("{surah}:{from}-{to}")
    }
}

/// An ayah as returned to the assistant. `text_ar` is the pack's text, untouched.
fn ayah_json(a: &Ayah) -> Value {
    json!({
        "reference": format!("{}:{}", a.surah, a.number),
        "surah": a.surah,
        "ayah": a.number,
        "text_ar": a.text,
        "juz": a.juz,
        "hizb": (a.hizb_quarter.saturating_sub(1)) / 4 + 1,
        "hizb_quarter": a.hizb_quarter,
        "page": a.page,
        "sajdah": a.sajdah,
    })
}

fn source_json(pack: &Pack) -> Result<Value, String> {
    let m = pack.manifest();
    let license = pack.meta("license_notice").map_err(|e| e.to_string())?;
    Ok(json!({
        "pack": m.id,
        "version": m.version,
        "license_notice": license,
    }))
}

fn quran_get_ayah(ctx: &Context, args: &Args) -> ToolResult {
    only(args, &["surah", "ayah", "to_ayah"])?;
    let surah = small(int(args, "surah", 1, 114)?)?;
    let from = small(int(args, "ayah", 1, 286)?)?;
    let to = small(opt_int(args, "to_ayah", 1, 286)?.unwrap_or_else(|| i64::from(from)))?;
    if to < from {
        return Err(format!("to_ayah ({to}) must not be before ayah ({from})"));
    }
    if i64::from(to - from) + 1 > MAX_RANGE {
        return Err(format!(
            "a range may hold at most {MAX_RANGE} ayat; split the request"
        ));
    }
    let pack = ctx.pack()?;
    let meta = surah_meta(pack, surah)?;
    if to > meta.ayah_count {
        return Err(format!(
            "surah {surah} ({}) has {} ayat; there is no ayah {to}",
            meta.name_translit, meta.ayah_count
        ));
    }
    let ayat = pack.range(surah, from, to).map_err(|e| e.to_string())?;
    Ok(json!({
        "citation": format!("Quran {}", reference(surah, from, to)),
        "surah": {
            "number": meta.id,
            "name_ar": meta.name_ar,
            "name_translit": meta.name_translit,
            "name_meaning": meta.name_meaning,
        },
        "ayat": ayat.iter().map(ayah_json).collect::<Vec<_>>(),
        "source": source_json(pack)?,
        "notice": NOTICE,
    }))
}

fn quran_search(ctx: &Context, args: &Args) -> ToolResult {
    only(args, &["query", "limit", "phrase"])?;
    let query = string(args, "query")?;
    if query.chars().count() > 200 {
        return Err("query is longer than 200 characters".into());
    }
    if !query
        .chars()
        .any(|c| ('\u{0600}'..='\u{06FF}').contains(&c))
    {
        return Err(
            "query must contain Arabic text; transliteration and other languages are not supported"
                .into(),
        );
    }
    let limit = opt_int(args, "limit", 1, MAX_SEARCH)?.unwrap_or(10);
    let options = SearchOptions {
        limit: usize::try_from(limit).unwrap_or(10),
        phrase: opt_bool(args, "phrase")?.unwrap_or(false),
        ..SearchOptions::default()
    };
    let pack = ctx.pack()?;
    let hits = pack
        .search_quran(query, &options)
        .map_err(|e| e.to_string())?;
    let surahs = pack.surahs().map_err(|e| e.to_string())?;
    let mut results = Vec::with_capacity(hits.len());
    for hit in &hits {
        let ayah = pack
            .ayah(hit.surah, hit.number)
            .map_err(|e| e.to_string())?;
        let mut entry = ayah_json(&ayah);
        if let (Some(obj), Some(s)) = (
            entry.as_object_mut(),
            surahs.iter().find(|s| s.id == hit.surah),
        ) {
            obj.insert(
                "citation".into(),
                json!(format!("Quran {}:{}", ayah.surah, ayah.number)),
            );
            obj.insert("surah_name_translit".into(), json!(s.name_translit));
            obj.insert("rank".into(), json!(hit.rank));
        }
        results.push(entry);
    }
    Ok(json!({
        "query": query,
        "count": results.len(),
        "results": results,
        "source": source_json(pack)?,
        "notice": NOTICE,
    }))
}

fn entry_json(e: &muslimn_pack::Entry) -> Value {
    json!({
        "citation": format!("Quran {}", reference(e.surah, e.first_ayah, e.last_ayah)),
        "surah": e.surah,
        "first_ayah": e.first_ayah,
        "last_ayah": e.last_ayah,
        "text": e.text,
        "footnotes": e.footnotes,
    })
}

fn edition_get(ctx: &Context, args: &Args) -> ToolResult {
    only(args, &["edition", "surah", "ayah"])?;
    let id = string(args, "edition")?;
    let surah = small(int(args, "surah", 1, 114)?)?;
    let ayah = small(int(args, "ayah", 1, 286)?)?;
    let pack = ctx.edition(id)?;
    let entry = pack
        .edition_entry(surah, ayah)
        .map_err(|e| e.to_string())?
        .ok_or_else(|| format!("edition {id} has no text for {surah}:{ayah}"))?;
    Ok(json!({
        "edition": id,
        "entry": entry_json(&entry),
        "source": source_json(pack)?,
        "notice": NOTICE,
    }))
}

fn edition_search(ctx: &Context, args: &Args) -> ToolResult {
    only(args, &["edition", "query", "limit"])?;
    let id = string(args, "edition")?;
    let query = string(args, "query")?;
    if query.chars().count() > 200 {
        return Err("query is longer than 200 characters".into());
    }
    let limit = opt_int(args, "limit", 1, MAX_SEARCH)?.unwrap_or(10);
    let options = SearchOptions {
        limit: usize::try_from(limit).unwrap_or(10),
        ..SearchOptions::default()
    };
    let pack = ctx.edition(id)?;
    let hits = pack
        .search_edition(query, &options)
        .map_err(|e| e.to_string())?;
    let results: Vec<Value> = hits
        .iter()
        .map(|h| {
            let mut v = entry_json(&h.entry);
            if let Some(o) = v.as_object_mut() {
                o.insert("rank".into(), json!(h.rank));
            }
            v
        })
        .collect();
    Ok(json!({
        "edition": id,
        "query": query,
        "count": results.len(),
        "results": results,
        "source": source_json(pack)?,
        "notice": NOTICE,
    }))
}

fn quran_surah_info(ctx: &Context, args: &Args) -> ToolResult {
    only(args, &["surah"])?;
    let surah = small(int(args, "surah", 1, 114)?)?;
    let pack = ctx.pack()?;
    let meta = surah_meta(pack, surah)?;
    let ayat = pack.surah_ayat(surah).map_err(|e| e.to_string())?;
    let pages = ayat.iter().map(|a| a.page);
    let juz = ayat.iter().map(|a| a.juz);
    let sajdah: Vec<Value> = ayat
        .iter()
        .filter_map(|a| {
            a.sajdah.as_ref().map(
                |kind| json!({ "reference": format!("{}:{}", a.surah, a.number), "kind": kind }),
            )
        })
        .collect();
    Ok(json!({
        "surah": meta.id,
        "name_ar": meta.name_ar,
        "name_translit": meta.name_translit,
        "name_meaning": meta.name_meaning,
        "place": meta.place,
        "revelation_order": meta.revelation_order,
        "ayah_count": meta.ayah_count,
        "first_page": pages.clone().min(),
        "last_page": pages.max(),
        "first_juz": juz.clone().min(),
        "last_juz": juz.max(),
        "sajdah_ayat": sajdah,
        "citation": format!("Quran {surah}:1-{}", meta.ayah_count),
        "source": source_json(pack)?,
        "notice": NOTICE,
    }))
}

// ---------------------------------------------------------------------------------------------
// Prayer times, qibla, Hijri
// ---------------------------------------------------------------------------------------------

/// Parses `Z`, `UTC`, `+HH`, `+HH:MM` or `+HHMM` into minutes east of UTC (within +-14 hours).
fn parse_offset(raw: &str) -> Result<i32, String> {
    let bad = || {
        format!(
            "utc_offset {raw:?} is not an offset like \"+01:00\", \"-05:00\" or \"Z\" (IANA zone names are not supported)"
        )
    };
    let raw = raw.trim();
    if raw.eq_ignore_ascii_case("z") || raw.eq_ignore_ascii_case("utc") {
        return Ok(0);
    }
    let (sign, rest) = match raw.as_bytes().first() {
        Some(b'+') => (1, raw.get(1..).ok_or_else(bad)?),
        Some(b'-') => (-1, raw.get(1..).ok_or_else(bad)?),
        _ => return Err(bad()),
    };
    let digits: String = rest.chars().filter(|c| *c != ':').collect();
    if !digits.chars().all(|c| c.is_ascii_digit()) || rest.matches(':').count() > 1 {
        return Err(bad());
    }
    let (h, m) = match digits.len() {
        1 | 2 => (digits.as_str(), "0"),
        3 | 4 => digits.split_at(digits.len() - 2),
        _ => return Err(bad()),
    };
    let (h, m): (i32, i32) = (h.parse().map_err(|_| bad())?, m.parse().map_err(|_| bad())?);
    let minutes = sign * (h * 60 + m);
    if m > 59 || minutes.abs() > 14 * 60 {
        return Err(bad());
    }
    Ok(minutes)
}

fn offset_label(minutes: i32) -> String {
    let sign = if minutes < 0 { '-' } else { '+' };
    format!("{sign}{:02}:{:02}", minutes.abs() / 60, minutes.abs() % 60)
}

/// An instant as `{local, iso, unix}` at `offset_min` minutes east of UTC.
fn instant(unix: UnixSeconds, offset_min: i32) -> Result<Value, String> {
    let shifted = unix + i64::from(offset_min) * 60;
    let day = Date::from_days_since_epoch(shifted.div_euclid(86_400)).map_err(|e| e.to_string())?;
    let sod = shifted.rem_euclid(86_400);
    let (h, m, s) = (sod / 3600, sod % 3600 / 60, sod % 60);
    let day = String::from(day);
    Ok(json!({
        "local": format!("{h:02}:{m:02}"),
        "iso": format!("{day}T{h:02}:{m:02}:{s:02}{}", offset_label(offset_min)),
        "unix": unix,
    }))
}

fn times_json(t: &PrayerTimes, offset_min: i32) -> Result<Vec<Value>, String> {
    t.all()
        .into_iter()
        .map(|(prayer, at)| {
            let mut v = instant(at, offset_min)?;
            if let Some(obj) = v.as_object_mut() {
                obj.insert("name".into(), json!(prayer));
            }
            Ok(v)
        })
        .collect()
}

fn prayer_times(_ctx: &Context, args: &Args) -> ToolResult {
    only(
        args,
        &[
            "latitude",
            "longitude",
            "date",
            "utc_offset",
            "method",
            "hanafi_asr",
        ],
    )?;
    let at = coordinates(args)?;
    let day = date(args)?;
    let offset = match args.get("utc_offset") {
        None | Some(Value::Null) => 0,
        Some(v) => parse_offset(v.as_str().ok_or("utc_offset must be a string")?)?,
    };
    let method = match args.get("method") {
        None | Some(Value::Null) => Method::MuslimWorldLeague,
        Some(v) => {
            let id = v.as_str().ok_or("method must be a string")?;
            Method::from_id(id).ok_or_else(|| {
                let ids: Vec<&str> = Method::ALL.iter().map(|m| m.id()).collect();
                format!("unknown method {id:?}; choose one of: {}", ids.join(", "))
            })?
        }
    };
    let mut params = Params::for_method(method);
    if opt_bool(args, "hanafi_asr")?.unwrap_or(false) {
        params.asr = Asr::Hanafi;
    }
    let today = prayer::prayer_times(day, at, &params).map_err(|e| e.to_string())?;
    let next = day.add_days(1).map_err(|e| e.to_string())?;
    let tomorrow = prayer::prayer_times(next, at, &params).map_err(|e| e.to_string())?;
    let sunnah = prayer::sunnah_times(&today, &tomorrow);
    Ok(json!({
        "date": day,
        "location": { "latitude": at.latitude(), "longitude": at.longitude() },
        "utc_offset": offset_label(offset),
        "method": method.id(),
        "asr": params.asr,
        "parameters": params,
        "times": times_json(&today, offset)?,
        "night": {
            "middle_of_the_night": instant(sunnah.middle_of_the_night, offset)?,
            "last_third_of_the_night": instant(sunnah.last_third_of_the_night, offset)?,
        },
        "notice": NOTICE,
    }))
}

fn qibla_tool(_ctx: &Context, args: &Args) -> ToolResult {
    only(args, &["latitude", "longitude"])?;
    let at = coordinates(args)?;
    let q = qibla::qibla(at);
    Ok(json!({
        "location": { "latitude": at.latitude(), "longitude": at.longitude() },
        "bearing_deg": q.bearing_deg,
        "bearing_basis": "true_north",
        "distance_km": q.distance_m / 1000.0,
        "at_kaaba": q.is_at_kaaba(),
        "notice": NOTICE,
    }))
}

const HIJRI_MONTHS: [(&str, &str); 12] = [
    ("Muharram", "محرم"),
    ("Safar", "صفر"),
    ("Rabi' al-awwal", "ربيع الأول"),
    ("Rabi' al-thani", "ربيع الآخر"),
    ("Jumada al-awwal", "جمادى الأولى"),
    ("Jumada al-thani", "جمادى الآخرة"),
    ("Rajab", "رجب"),
    ("Sha'ban", "شعبان"),
    ("Ramadan", "رمضان"),
    ("Shawwal", "شوال"),
    ("Dhu al-Qi'dah", "ذو القعدة"),
    ("Dhu al-Hijjah", "ذو الحجة"),
];

fn hijri_date(_ctx: &Context, args: &Args) -> ToolResult {
    only(args, &["date", "adjust"])?;
    let day = date(args)?;
    let adjust = i32::try_from(opt_int(args, "adjust", -2, 2)?.unwrap_or(0)).unwrap_or(0);
    let h = HijriDate::from_gregorian(day, adjust).map_err(|e| e.to_string())?;
    let (name_en, name_ar) = usize::from(h.month())
        .checked_sub(1)
        .and_then(|i| HIJRI_MONTHS.get(i))
        .copied()
        .unwrap_or(("", ""));
    Ok(json!({
        "gregorian": day,
        "hijri": {
            "year": h.year(),
            "month": h.month(),
            "day": h.day(),
            "month_name_en": name_en,
            "month_name_ar": name_ar,
        },
        "formatted": format!("{} {name_en} {} AH", h.day(), h.year()),
        "adjust_days": adjust,
        "basis": "tabular_civil",
        "caveat": "A calculated rule; it can differ by a day from a country's announcement and does not decide Ramadan or Eid.",
        "notice": NOTICE,
    }))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn offsets_parse_in_the_common_forms() {
        assert_eq!(parse_offset("Z"), Ok(0));
        assert_eq!(parse_offset("+01:00"), Ok(60));
        assert_eq!(parse_offset("-05:00"), Ok(-300));
        assert_eq!(parse_offset("+0530"), Ok(330));
        assert_eq!(parse_offset("+3"), Ok(180));
        assert_eq!(parse_offset("+14:00"), Ok(840));
        for bad in [
            "",
            "01:00",
            "+15:00",
            "+01:60",
            "Europe/Paris",
            "+1:2:3",
            "+",
        ] {
            assert!(parse_offset(bad).is_err(), "{bad:?}");
        }
    }

    #[test]
    fn instants_roll_over_midnight_with_the_offset() {
        // 2026-12-02T23:30:00Z at +01:00 is 00:30 the next day.
        let unix = Date::new(2026, 12, 2).unwrap().unix_midnight_utc() + 23 * 3600 + 1800;
        let v = instant(unix, 60).unwrap();
        assert_eq!(v["iso"], "2026-12-03T00:30:00+01:00");
        assert_eq!(v["local"], "00:30");
    }
}
