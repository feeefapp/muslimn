//! The bridge as a shell sees it: JSON requests in, JSON answers out.

#![allow(
    clippy::unwrap_used,
    clippy::expect_used,
    clippy::panic,
    clippy::indexing_slicing
)]
#![allow(unsafe_code)]

use std::ffi::{CStr, CString};

use muslimn_bridge::{call, ffi};
use muslimn_pack::build::{PackSpec, dev_signing_key, write_base_pack};
use muslimn_pack::{Ayah, Place, Surah};
use serde_json::{Value, json};

/// Sends `{method, params}` and returns the parsed answer.
fn ask(method: &str, params: Value) -> Value {
    let answer = call(&json!({ "method": method, "params": params }).to_string());
    serde_json::from_str(&answer).unwrap()
}

fn ok(method: &str, params: Value) -> Value {
    let answer = ask(method, params);
    assert!(answer.get("error").is_none(), "{method}: {answer}");
    answer["ok"].clone()
}

fn err_code(method: &str, params: Value) -> String {
    let answer = ask(method, params);
    answer["error"]["code"]
        .as_str()
        .unwrap_or_else(|| panic!("{method} should fail: {answer}"))
        .to_owned()
}

const ALGIERS: (f64, f64) = (36.7538, 3.0588);

fn at_algiers(extra: Value) -> Value {
    let mut base = json!({
        "latitude": ALGIERS.0,
        "longitude": ALGIERS.1,
        "date": "2026-12-02",
        "method": "algeria",
    });
    if let (Some(base), Some(extra)) = (base.as_object_mut(), extra.as_object()) {
        base.extend(extra.clone());
    }
    base
}

#[test]
fn malformed_and_unknown_requests_are_errors_not_crashes() {
    let bad = serde_json::from_str::<Value>(&call("not json")).unwrap();
    assert_eq!(bad["error"]["code"], "bad_request");
    assert_eq!(err_code("no.such.method", json!({})), "unknown_method");
    assert_eq!(err_code("qibla.compute", json!({})), "bad_request");
    assert_eq!(
        err_code(
            "qibla.compute",
            json!({"latitude": 120, "longitude": 0, "date": "2026-12-02"})
        ),
        "core"
    );
    assert_eq!(
        err_code("quran.surahs", json!({"pack": "absent"})),
        "no_pack"
    );
}

#[test]
fn version_reports_the_build() {
    let v = ok("version", json!({}));
    assert!(v["bridge"].as_str().is_some());
}

#[test]
fn qibla_for_algiers_matches_the_reference() {
    let q = ok("qibla.compute", at_algiers(json!({})));
    // Reference value from adhan (conformance/qibla.json).
    assert!(
        (q["bearing_deg"].as_f64().unwrap() - 105.410_233_3).abs() < 1e-4,
        "{q}"
    );
    assert!(q["distance_m"].as_f64().unwrap() > 1_000_000.0);
    assert_eq!(q["at_kaaba"], false);
    // Algiers declination is a few degrees east in 2026.
    assert!(
        (0.0..5.0).contains(&q["declination_deg"].as_f64().unwrap()),
        "{q}"
    );
}

#[test]
fn prayer_methods_are_listed_with_their_parameters() {
    let methods = ok("prayer.methods", json!({}));
    let methods = methods.as_array().unwrap();
    assert_eq!(methods.len(), 12);
    assert_eq!(methods[0]["id"], "algeria");
    assert_eq!(methods[0]["params"]["fajr_angle"], 18.0);
}

#[test]
fn prayer_times_for_algiers_are_ordered_and_have_night_markers() {
    let r = ok("prayer.times", at_algiers(json!({})));
    let t = &r["today"];
    let at = |name: &str| t[name].as_i64().unwrap();
    assert!(at("fajr") < at("sunrise") && at("sunrise") < at("dhuhr"));
    assert!(at("dhuhr") < at("asr") && at("asr") < at("maghrib") && at("maghrib") < at("isha"));
    assert_eq!(t["date"], "2026-12-02");
    assert_eq!(r["tomorrow"]["date"], "2026-12-03");
    let sunnah = &r["sunnah"];
    let middle = sunnah["middle_of_the_night"].as_i64().unwrap();
    let last_third = sunnah["last_third_of_the_night"].as_i64().unwrap();
    assert!(middle > at("isha") && last_third > middle);

    // Early December, Algiers (3.06 E): solar noon is about 11:48 UTC (12:48 local, UTC+1).
    #[allow(clippy::cast_precision_loss)]
    let utc_hour = (at("dhuhr") % 86_400) as f64 / 3600.0;
    assert!((11.5..12.1).contains(&utc_hour), "dhuhr at {utc_hour} UTC");
}

#[test]
fn hanafi_asr_is_later_and_manual_adjustments_apply() {
    let standard = ok("prayer.times", at_algiers(json!({})))["today"]["asr"]
        .as_i64()
        .unwrap();
    let hanafi = ok("prayer.times", at_algiers(json!({"asr": "hanafi"})))["today"]["asr"]
        .as_i64()
        .unwrap();
    assert!(hanafi > standard);

    let plain = ok("prayer.times", at_algiers(json!({})))["today"]["dhuhr"]
        .as_i64()
        .unwrap();
    let shifted = ok(
        "prayer.times",
        at_algiers(json!({
            "adjustments": {"fajr": 0, "sunrise": 0, "dhuhr": 3, "asr": 0, "maghrib": 0, "isha": 0}
        })),
    )["today"]["dhuhr"]
        .as_i64()
        .unwrap();
    assert_eq!(shifted - plain, 180);
}

#[test]
fn polar_night_is_reported_as_its_own_error() {
    assert_eq!(
        err_code(
            "prayer.times",
            json!({"latitude": 78.2, "longitude": 15.6, "date": "2026-12-21", "method": "muslim_world_league"})
        ),
        "polar"
    );
    assert_eq!(
        err_code(
            "prayer.times",
            json!({"latitude": 1.0, "longitude": 1.0, "date": "2026-12-21", "method": "nope"})
        ),
        "bad_request"
    );
}

#[test]
fn normalize_drops_marks() {
    let n = ok("text.normalize", json!({"text": "ٱلرَّحْمَٰنِ"}));
    assert_eq!(n, "الرحمن");
}

fn surah(id: u16, name: &str, count: u16) -> Surah {
    Surah {
        id,
        name_ar: name.into(),
        name_translit: name.into(),
        name_meaning: name.into(),
        place: Place::Meccan,
        revelation_order: id,
        ayah_count: count,
    }
}

fn ayah(surah: u16, number: u16, ordinal: u16, text: &str) -> Ayah {
    Ayah {
        surah,
        number,
        ordinal,
        juz: 1,
        hizb_quarter: 1,
        page: 1,
        sajdah: None,
        text: text.into(),
    }
}

/// Everything that touches the global key set and open packs lives in one test, because the state
/// is process-wide and tests run in parallel.
#[test]
fn trust_install_open_and_read_a_pack() {
    let dir = tempfile::tempdir().unwrap();
    let out = dir.path().join("out");
    let root = dir.path().join("packs");
    let spec = PackSpec {
        id: "base".into(),
        version: "2026.12.1".into(),
        language: Some("ar".into()),
        sources: vec![],
        extra_meta: [("basmala".to_owned(), "bismillah".to_owned())].into(),
    };
    let surahs = vec![surah(1, "alpha", 2), surah(2, "beta", 1)];
    let ayat = vec![
        ayah(1, 1, 1, "alpha one"),
        ayah(1, 2, 2, "alpha two"),
        ayah(2, 1, 3, "beta one"),
    ];
    std::fs::create_dir_all(&out).unwrap();
    write_base_pack(&spec, &surahs, &ayat, &out, &dev_signing_key()).unwrap();
    let install = || {
        ask(
            "pack.install",
            json!({
                "download": out.join("base.db.zst"),
                "manifest": out.join("manifest.json"),
                "signature": out.join("manifest.sig"),
                "root": root,
            }),
        )
    };

    // Nothing is trusted yet: installing fails on the signature.
    assert_eq!(install()["error"]["code"], "bad_signature");

    // A key we did not sign with: still refused. The development key: accepted.
    let other = "00".repeat(32);
    let wrong = ask("trust.configure", json!({"keys": [other]}));
    assert!(wrong.get("error").is_some() || install()["error"]["code"] == "bad_signature");
    assert_eq!(
        ok("trust.configure", json!({"dev": true}))["trusted_keys"],
        1
    );
    let installed = install();
    let pack_dir = installed["ok"]["dir"].as_str().unwrap().to_owned();

    let manifest = ok("pack.open", json!({"dir": pack_dir}));
    assert_eq!(manifest["id"], "base");
    assert_eq!(manifest["counts"]["ayat"], 3);

    let info = ok("pack.info", json!({}));
    assert_eq!(info["basmala"], "bismillah");

    assert_eq!(ok("quran.surahs", json!({})).as_array().unwrap().len(), 2);
    assert_eq!(
        ok("quran.surah", json!({"surah": 1}))
            .as_array()
            .unwrap()
            .len(),
        2
    );
    assert_eq!(
        ok("quran.ayah", json!({"surah": 2, "number": 1}))["text"],
        "beta one"
    );
    assert_eq!(
        ok("quran.resolve", json!({"reference": "quran:1:1-2"}))
            .as_array()
            .unwrap()
            .len(),
        2
    );
    assert_eq!(
        err_code("quran.ayah", json!({"surah": 2, "number": 9})),
        "not_found"
    );
    assert_eq!(
        err_code("quran.resolve", json!({"reference": "nonsense"})),
        "bad_request"
    );

    let hits = ok("quran.search", json!({"query": "alpha", "limit": 5}));
    let hits = hits.as_array().unwrap();
    assert_eq!(hits.len(), 2);
    assert_eq!(hits[0]["ayah"]["surah"], 1);
    assert_eq!(
        ok("quran.search", json!({"query": "", "limit": 5}))
            .as_array()
            .unwrap()
            .len(),
        0
    );

    edition_pack_is_readable_through_the_bridge();
}

#[test]
fn the_c_abi_round_trips_and_survives_bad_input() {
    let request = CString::new(r#"{"method":"version"}"#).unwrap();
    // SAFETY: `request` is a valid NUL-terminated string that outlives the call; the returned
    // pointer comes from `muslimn_call` and is freed exactly once.
    let answer = unsafe {
        let ptr = ffi::muslimn_call(request.as_ptr());
        assert!(!ptr.is_null());
        let text = CStr::from_ptr(ptr).to_str().unwrap().to_owned();
        ffi::muslimn_free(ptr);
        text
    };
    assert!(answer.contains("\"ok\""), "{answer}");

    // SAFETY: a null request is allowed and yields null; freeing null is a no-op.
    unsafe {
        assert!(ffi::muslimn_call(std::ptr::null()).is_null());
        ffi::muslimn_free(std::ptr::null_mut());
    }

    // Invalid UTF-8 is an error answer, not undefined behaviour.
    let bad = CString::new(vec![0xff, 0xfe]).unwrap();
    // SAFETY: as above.
    let answer = unsafe {
        let ptr = ffi::muslimn_call(bad.as_ptr());
        let text = CStr::from_ptr(ptr).to_str().unwrap().to_owned();
        ffi::muslimn_free(ptr);
        text
    };
    assert!(answer.contains("bad_request"), "{answer}");
}

/// Called from the trust test: it shares that test's process-wide key set and open packs.
fn edition_pack_is_readable_through_the_bridge() {
    use muslimn_pack::build::write_edition_pack;
    use muslimn_pack::{Entry, PackKind};
    let dir = tempfile::tempdir().unwrap();
    let key = dev_signing_key();
    let entries = vec![
        Entry {
            surah: 1,
            first_ayah: 1,
            last_ayah: 1,
            text: "Au nom d'Allah".into(),
            footnotes: None,
        },
        Entry {
            surah: 1,
            first_ayah: 2,
            last_ayah: 3,
            text: "Louange à Allah, le Miséricordieux".into(),
            footnotes: Some("n".into()),
        },
    ];
    let spec = PackSpec {
        id: "tr-fr-bridge-test".into(),
        version: "2026.12.0".into(),
        language: Some("fr".into()),
        sources: Vec::new(),
        extra_meta: std::collections::BTreeMap::new(),
    };
    write_edition_pack(&spec, PackKind::Translation, &entries, dir.path(), &key).unwrap();
    ok("trust.configure", json!({ "dev": true }));
    let manifest = ok("pack.open", json!({ "dir": dir.path() }));
    assert_eq!(manifest["id"], "tr-fr-bridge-test");

    let entry = ok(
        "edition.entry",
        json!({ "pack": "tr-fr-bridge-test", "surah": 1, "number": 3 }),
    );
    assert_eq!(entry["first_ayah"], 2);
    assert_eq!(entry["footnotes"], "n");
    assert_eq!(
        ok(
            "edition.entry",
            json!({ "pack": "tr-fr-bridge-test", "surah": 2, "number": 1 })
        ),
        Value::Null
    );
    assert_eq!(
        ok(
            "edition.surah",
            json!({ "pack": "tr-fr-bridge-test", "surah": 1 })
        )
        .as_array()
        .unwrap()
        .len(),
        2
    );
    let hits = ok(
        "edition.search",
        json!({ "pack": "tr-fr-bridge-test", "query": "miseric" }),
    );
    assert_eq!(hits.as_array().unwrap().len(), 1);
    assert_eq!(
        err_code(
            "edition.entry",
            json!({ "pack": "nope", "surah": 1, "number": 1 })
        ),
        "no_pack"
    );
    assert_eq!(
        err_code("edition.entry", json!({ "surah": 1, "number": 1 })),
        "bad_request"
    );
}
