//! Spawns the real binary, speaks MCP over its stdin/stdout and calls every tool against a pack
//! signed with the public development key (built the way muslimn-bridge's tests build one).

#![allow(
    clippy::unwrap_used,
    clippy::expect_used,
    clippy::panic,
    clippy::indexing_slicing
)]

use std::io::Write;
use std::path::Path;
use std::process::{Command, Stdio};

use muslimn_pack::build::{PackSpec, dev_signing_key, write_base_pack, write_edition_pack};
use muslimn_pack::{Ayah, Entry, PackKind, Place, Surah};
use serde_json::{Value, json};

fn surah(id: u16, name_ar: &str, translit: &str, count: u16) -> Surah {
    Surah {
        id,
        name_ar: name_ar.into(),
        name_translit: translit.into(),
        name_meaning: format!("meaning of {translit}"),
        place: Place::Meccan,
        revelation_order: id,
        ayah_count: count,
    }
}

fn ayah(
    surah: u16,
    number: u16,
    ordinal: u16,
    page: u16,
    sajdah: Option<&str>,
    text: &str,
) -> Ayah {
    Ayah {
        surah,
        number,
        ordinal,
        juz: 1 + u8::try_from(surah - 1).unwrap(),
        hizb_quarter: 5,
        page,
        sajdah: sajdah.map(str::to_owned),
        text: text.into(),
    }
}

/// Texts carry diacritics so the tests can prove they come back byte for byte.
const FATIHA_1: &str = "بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ";
const FATIHA_2: &str = "ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَـٰلَمِينَ";
const FATIHA_3: &str = "ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ";

fn build_pack(dir: &Path) {
    let spec = PackSpec {
        id: "base".into(),
        version: "2026.12.1".into(),
        language: Some("ar".into()),
        sources: vec![],
        extra_meta: [
            ("basmala".to_owned(), "bismillah".to_owned()),
            ("license_notice".to_owned(), "fixture notice".to_owned()),
        ]
        .into(),
    };
    let surahs = vec![
        surah(1, "الفاتحة", "Al-Fatihah", 3),
        surah(2, "البقرة", "Al-Baqarah", 2),
    ];
    let ayat = vec![
        ayah(1, 1, 1, 1, None, FATIHA_1),
        ayah(1, 2, 2, 1, None, FATIHA_2),
        ayah(1, 3, 3, 1, None, FATIHA_3),
        ayah(2, 1, 4, 2, None, "الٓمٓ"),
        ayah(2, 2, 5, 3, Some("recommended"), "ذَٰلِكَ ٱلْكِتَـٰبُ"),
    ];
    std::fs::create_dir_all(dir).unwrap();
    write_base_pack(&spec, &surahs, &ayat, dir, &dev_signing_key()).unwrap();
}

/// Runs the binary with `args`, feeds it `requests` (one per line), and returns the parsed answers
/// plus stderr. Checks that stdout holds nothing but JSON-RPC answers.
fn session(args: &[&str], requests: &[Value]) -> (Vec<Value>, String) {
    let mut child = Command::new(env!("CARGO_BIN_EXE_muslimn-mcp"))
        .args(args)
        .env_remove("MUSLIMN_PACK")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    let mut stdin = child.stdin.take().unwrap();
    for r in requests {
        writeln!(stdin, "{r}").unwrap();
    }
    drop(stdin);
    let out = child.wait_with_output().unwrap();
    assert!(out.status.success(), "{:?}", out.status);
    let answers = String::from_utf8(out.stdout)
        .unwrap()
        .lines()
        .map(|l| {
            let v: Value = serde_json::from_str(l).unwrap_or_else(|e| panic!("{e}: {l}"));
            assert_eq!(v["jsonrpc"], "2.0", "{l}");
            v
        })
        .collect();
    (answers, String::from_utf8(out.stderr).unwrap())
}

fn call(id: u64, name: &str, arguments: Value) -> Value {
    json!({"jsonrpc": "2.0", "id": id, "method": "tools/call",
           "params": {"name": name, "arguments": arguments}})
}

fn handshake() -> Vec<Value> {
    vec![
        json!({"jsonrpc": "2.0", "id": 0, "method": "initialize",
               "params": {"protocolVersion": "2025-06-18", "capabilities": {},
                          "clientInfo": {"name": "test", "version": "0"}}}),
        json!({"jsonrpc": "2.0", "method": "notifications/initialized"}),
    ]
}

fn result(answers: &[Value], id: u64) -> &Value {
    let a = answers.iter().find(|a| a["id"] == id).unwrap();
    assert!(a.get("error").is_none(), "{a}");
    &a["result"]
}

fn ok_content(answers: &[Value], id: u64) -> &Value {
    let r = result(answers, id);
    assert_eq!(r["isError"], false, "{r}");
    // The text block and structuredContent carry the same JSON.
    let text: Value = serde_json::from_str(r["content"][0]["text"].as_str().unwrap()).unwrap();
    assert_eq!(&text, &r["structuredContent"]);
    &r["structuredContent"]
}

fn err_text(answers: &[Value], id: u64) -> String {
    let r = result(answers, id);
    assert_eq!(r["isError"], true, "{r}");
    r["content"][0]["text"].as_str().unwrap().to_owned()
}

#[test]
fn every_tool_works_over_stdio_against_a_dev_signed_pack() {
    let dir = tempfile::tempdir().unwrap();
    build_pack(dir.path());
    let pack_dir = dir.path().to_str().unwrap();

    let mut requests = handshake();
    requests.extend([
        json!({"jsonrpc": "2.0", "id": 1, "method": "ping"}),
        json!({"jsonrpc": "2.0", "id": 2, "method": "tools/list"}),
        call(10, "quran_get_ayah", json!({"surah": 1, "ayah": 2})),
        call(
            11,
            "quran_get_ayah",
            json!({"surah": 1, "ayah": 1, "to_ayah": 3}),
        ),
        call(12, "quran_get_ayah", json!({"surah": 1, "ayah": 4})),
        call(13, "quran_get_ayah", json!({"surah": 115, "ayah": 1})),
        call(14, "quran_get_ayah", json!({"surah": 2, "ayah": 2})),
        call(
            20,
            "quran_search",
            json!({"query": "الحمد لله", "limit": 5}),
        ),
        call(
            21,
            "quran_search",
            json!({"query": "الرحمن الرحيم", "phrase": true}),
        ),
        call(22, "quran_search", json!({"query": "mercy"})),
        call(30, "quran_surah_info", json!({"surah": 2})),
        call(
            40,
            "prayer_times",
            json!({"latitude": 36.7538, "longitude": 3.0588,
            "date": "2026-12-02", "utc_offset": "+01:00", "method": "algeria"}),
        ),
        call(
            41,
            "prayer_times",
            json!({"latitude": 36.7538, "longitude": 3.0588,
            "date": "2026-12-02", "utc_offset": "+01:00", "method": "algeria", "hanafi_asr": true}),
        ),
        call(
            42,
            "prayer_times",
            json!({"latitude": 36.7538, "longitude": 3.0588,
            "date": "2026-12-02", "utc_offset": "Europe/Algiers"}),
        ),
        call(
            43,
            "prayer_times",
            json!({"latitude": 89.0, "longitude": 0.0, "date": "2026-06-21"}),
        ),
        call(
            50,
            "qibla",
            json!({"latitude": 36.7538, "longitude": 3.0588}),
        ),
        call(51, "qibla", json!({"latitude": 120, "longitude": 0})),
        call(60, "hijri_date", json!({"date": "2026-12-02"})),
        call(61, "hijri_date", json!({"date": "2026-12-02", "adjust": 1})),
        call(62, "hijri_date", json!({"date": "2026-13-02"})),
        call(70, "no_such_tool", json!({})),
    ]);
    let (answers, stderr) = session(&["--pack", pack_dir, "--dev-key"], &requests);

    // Exactly one answer per request, none for the notification.
    assert_eq!(answers.len(), requests.len() - 1);
    assert!(stderr.contains("pack base 2026.12.1 verified"), "{stderr}");
    assert_eq!(result(&answers, 0)["protocolVersion"], "2025-06-18");
    assert_eq!(result(&answers, 1), &json!({}));

    let tools = result(&answers, 2)["tools"].as_array().unwrap();
    assert_eq!(tools.len(), 8);

    // quran_get_ayah: verbatim text and citation.
    let a = ok_content(&answers, 10);
    assert_eq!(a["citation"], "Quran 1:2");
    assert_eq!(a["ayat"][0]["text_ar"], FATIHA_2);
    assert_eq!(a["ayat"][0]["page"], 1);
    assert_eq!(a["ayat"][0]["juz"], 1);
    assert_eq!(a["ayat"][0]["hizb"], 2);
    assert_eq!(a["ayat"][0]["sajdah"], Value::Null);
    assert_eq!(a["surah"]["name_translit"], "Al-Fatihah");
    assert_eq!(a["source"]["license_notice"], "fixture notice");
    assert!(a["notice"].as_str().unwrap().contains("Not a fatwa"));
    let r = ok_content(&answers, 11);
    assert_eq!(r["citation"], "Quran 1:1-3");
    assert_eq!(r["ayat"].as_array().unwrap().len(), 3);
    assert_eq!(r["ayat"][2]["text_ar"], FATIHA_3);
    assert!(err_text(&answers, 12).contains("has 3 ayat"));
    assert!(err_text(&answers, 13).contains("between 1 and 114"));
    assert_eq!(ok_content(&answers, 14)["ayat"][0]["sajdah"], "recommended");

    // quran_search.
    let s = ok_content(&answers, 20);
    assert_eq!(s["count"], 1);
    assert_eq!(s["results"][0]["citation"], "Quran 1:2");
    assert_eq!(s["results"][0]["text_ar"], FATIHA_2);
    let p = ok_content(&answers, 21);
    assert_eq!(p["count"], 2);
    assert!(err_text(&answers, 22).contains("Arabic"));

    // quran_surah_info.
    let i = ok_content(&answers, 30);
    assert_eq!(i["name_translit"], "Al-Baqarah");
    assert_eq!(i["ayah_count"], 2);
    assert_eq!(i["first_page"], 2);
    assert_eq!(i["last_page"], 3);
    assert_eq!(i["sajdah_ayat"][0]["reference"], "2:2");
    assert!(i.get("ayat").is_none(), "surah info carries no Quran text");

    // prayer_times: ordered, local offset applied, Hanafi later, bad zone and polar are tool errors.
    let t = ok_content(&answers, 40);
    assert_eq!(t["method"], "algeria");
    assert_eq!(t["utc_offset"], "+01:00");
    let times = t["times"].as_array().unwrap();
    let names: Vec<&str> = times.iter().map(|x| x["name"].as_str().unwrap()).collect();
    assert_eq!(
        names,
        ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"]
    );
    let unix = |x: &Value| x["unix"].as_i64().unwrap();
    assert!(times.windows(2).all(|w| unix(&w[0]) < unix(&w[1])));
    // Solar noon at Algiers in early December is about 12:37 local (UTC+1).
    let dhuhr = times[2]["local"].as_str().unwrap();
    assert!(("12:30".."12:45").contains(&dhuhr), "{dhuhr}");
    assert!(
        times[2]["iso"]
            .as_str()
            .unwrap()
            .starts_with("2026-12-02T12:")
    );
    assert!(times[2]["iso"].as_str().unwrap().ends_with("+01:00"));
    assert!(
        unix(&t["night"]["last_third_of_the_night"]) > unix(&t["night"]["middle_of_the_night"])
    );
    assert!(t["notice"].as_str().unwrap().contains("Not a fatwa"));
    let standard_asr = unix(&times[3]);
    let hanafi = ok_content(&answers, 41);
    assert_eq!(hanafi["asr"], "hanafi");
    assert!(unix(&hanafi["times"][3]) > standard_asr);
    assert!(err_text(&answers, 42).contains("IANA"));
    assert!(err_text(&answers, 43).contains("sun does not rise or set"));

    // qibla: reference bearing from conformance/qibla.json (adhan).
    let q = ok_content(&answers, 50);
    assert!(
        (q["bearing_deg"].as_f64().unwrap() - 105.410_233_3).abs() < 1e-4,
        "{q}"
    );
    assert!(q["distance_km"].as_f64().unwrap() > 1000.0);
    assert_eq!(q["bearing_basis"], "true_north");
    assert!(err_text(&answers, 51).contains("invalid coordinates"));

    // hijri_date.
    let h = ok_content(&answers, 60);
    assert_eq!(h["basis"], "tabular_civil");
    assert_eq!(h["hijri"]["year"], 1448);
    assert!(h["formatted"].as_str().unwrap().ends_with("1448 AH"));
    let shifted = ok_content(&answers, 61);
    assert_ne!(shifted["hijri"]["day"], h["hijri"]["day"]);
    assert!(err_text(&answers, 62).contains("invalid date"));

    // An unknown tool is a protocol error, not a tool result.
    let unknown = answers.iter().find(|a| a["id"] == 70).unwrap();
    assert_eq!(unknown["error"]["code"], -32602);
}

#[test]
fn without_a_pack_quran_tools_explain_and_the_rest_still_work() {
    let mut requests = handshake();
    requests.extend([
        call(1, "quran_get_ayah", json!({"surah": 1, "ayah": 1})),
        call(2, "quran_search", json!({"query": "الحمد"})),
        call(3, "quran_surah_info", json!({"surah": 1})),
        call(4, "qibla", json!({"latitude": 0, "longitude": 0})),
        call(5, "hijri_date", json!({"date": "2026-12-02"})),
        call(6, "prayer_times", json!({"latitude": 21.4, "longitude": 39.8, "date": "2026-12-02", "utc_offset": "+03:00"})),
    ]);
    let (answers, stderr) = session(&[], &requests);
    assert!(stderr.contains("Quran tools disabled"), "{stderr}");
    for id in 1..=3 {
        let text = err_text(&answers, id);
        assert!(
            text.contains("--pack") && text.contains("MUSLIMN_PACK"),
            "{text}"
        );
    }
    for id in 4..=6 {
        ok_content(&answers, id);
    }
}

#[test]
fn an_untrusted_or_tampered_pack_is_never_used() {
    let dir = tempfile::tempdir().unwrap();
    build_pack(dir.path());
    let pack_dir = dir.path().to_str().unwrap();
    let requests = {
        let mut r = handshake();
        r.push(call(1, "quran_get_ayah", json!({"surah": 1, "ayah": 1})));
        r
    };

    // Signed with the dev key but --dev-key not given: the release keys do not match.
    let (answers, stderr) = session(&["--pack", pack_dir], &requests);
    assert!(stderr.contains("failed verification"), "{stderr}");
    assert!(err_text(&answers, 1).contains("not available"));

    // Trusted key, but the database was changed after signing: the hash check refuses it.
    let db = dir.path().join("base.db");
    let mut bytes = std::fs::read(&db).unwrap();
    let last = bytes.len() - 1;
    bytes[last] ^= 0xff;
    std::fs::write(&db, bytes).unwrap();
    let (answers, stderr) = session(&["--pack", pack_dir, "--dev-key"], &requests);
    assert!(stderr.contains("failed verification"), "{stderr}");
    assert!(err_text(&answers, 1).contains("not available"));
}

#[test]
fn the_muslimn_pack_variable_is_an_alternative_to_the_flag() {
    let dir = tempfile::tempdir().unwrap();
    build_pack(dir.path());
    let child = Command::new(env!("CARGO_BIN_EXE_muslimn-mcp"))
        .arg("--dev-key")
        .env("MUSLIMN_PACK", dir.path())
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    let out = child.wait_with_output().unwrap();
    assert!(out.stdout.is_empty(), "nothing but protocol on stdout");
    let stderr = String::from_utf8(out.stderr).unwrap();
    assert!(stderr.contains("pack base 2026.12.1 verified"), "{stderr}");
}

#[test]
fn garbage_on_stdin_gets_errors_and_the_server_keeps_going() {
    let mut child = Command::new(env!("CARGO_BIN_EXE_muslimn-mcp"))
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .unwrap();
    let mut stdin = child.stdin.take().unwrap();
    stdin.write_all(b"not json\n\n").unwrap();
    stdin.write_all(&[0xff, 0xfe, b'\n']).unwrap();
    stdin
        .write_all(b"{\"jsonrpc\":\"2.0\",\"id\":5,\"method\":\"ping\"}")
        .unwrap();
    drop(stdin);
    let out = child.wait_with_output().unwrap();
    let lines: Vec<Value> = String::from_utf8(out.stdout)
        .unwrap()
        .lines()
        .map(|l| serde_json::from_str(l).unwrap())
        .collect();
    assert_eq!(lines.len(), 3);
    assert_eq!(lines[0]["error"]["code"], -32700);
    assert_eq!(lines[1]["error"]["code"], -32700);
    assert_eq!(lines[2]["id"], 5);
}

#[test]
fn edition_tools_serve_verified_translations_and_tafsir() {
    let base = tempfile::tempdir().unwrap();
    build_pack(base.path());
    let editions = tempfile::tempdir().unwrap();
    let spec = |id: &str, language: &str| PackSpec {
        id: id.into(),
        version: "2026.12.1".into(),
        language: Some(language.into()),
        sources: vec![],
        extra_meta: [("license_notice".to_owned(), "fixture credit".to_owned())].into(),
    };
    let entry = |first: u16, last: u16, text: &str| Entry {
        surah: 1,
        first_ayah: first,
        last_ayah: last,
        text: text.into(),
        footnotes: None,
    };
    let fr = editions.path().join("tr-fr-test");
    std::fs::create_dir_all(&fr).unwrap();
    write_edition_pack(
        &spec("tr-fr-test", "fr"),
        PackKind::Translation,
        &[
            entry(1, 1, "Au nom d'Allah"),
            entry(2, 2, "Louange a Allah"),
            entry(3, 3, "Le Misericordieux"),
        ],
        &fr,
        &dev_signing_key(),
    )
    .unwrap();
    let tafsir = editions.path().join("tafsir-ar-test");
    std::fs::create_dir_all(&tafsir).unwrap();
    write_edition_pack(
        &spec("tafsir-ar-test", "ar"),
        PackKind::Tafsir,
        &[entry(1, 3, "شرح السورة")],
        &tafsir,
        &dev_signing_key(),
    )
    .unwrap();

    let mut requests = handshake();
    requests.push(call(
        1,
        "edition_get",
        json!({"edition": "tr-fr-test", "surah": 1, "ayah": 2}),
    ));
    requests.push(call(
        2,
        "edition_get",
        json!({"edition": "tafsir-ar-test", "surah": 1, "ayah": 3}),
    ));
    requests.push(call(
        3,
        "edition_search",
        json!({"edition": "tr-fr-test", "query": "misericordieux"}),
    ));
    requests.push(call(
        4,
        "edition_get",
        json!({"edition": "nope", "surah": 1, "ayah": 1}),
    ));
    requests.push(call(
        5,
        "edition_get",
        json!({"edition": "tr-fr-test", "surah": 2, "ayah": 1}),
    ));
    let (answers, stderr) = session(
        &[
            "--dev-key",
            "--pack",
            base.path().to_str().unwrap(),
            "--editions",
            editions.path().to_str().unwrap(),
        ],
        &requests,
    );
    assert!(stderr.contains("edition tr-fr-test"), "{stderr}");
    let one = ok_content(&answers, 1);
    assert_eq!(one["entry"]["text"], "Louange a Allah");
    assert_eq!(one["entry"]["citation"], "Quran 1:2");
    assert_eq!(one["source"]["license_notice"], "fixture credit");
    let two = ok_content(&answers, 2);
    assert_eq!(two["entry"]["citation"], "Quran 1:1-3");
    assert_eq!(ok_content(&answers, 3)["count"], 1);
    assert!(err_text(&answers, 4).contains("available: tafsir-ar-test, tr-fr-test"));
    assert!(err_text(&answers, 5).contains("no text"));
}
