//! `data/sources.json`: provenance and license record of every dataset, and the gate that keeps
//! unlicensed data out of packs.

use std::collections::HashSet;
use std::path::Path;

use anyhow::{Context, Result, bail, ensure};
use serde::{Deserialize, Serialize};

/// The file as a whole. Unknown fields are rejected so typos do not silently disable a check.
#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct SourcesFile {
    #[serde(rename = "$schema", default, skip_serializing_if = "Option::is_none")]
    pub(crate) schema: Option<String>,
    pub(crate) version: u32,
    pub(crate) retrieved: String,
    pub(crate) datasets: Vec<Dataset>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct Dataset {
    pub(crate) id: String,
    pub(crate) kind: String,
    pub(crate) name: String,
    pub(crate) language: String,
    pub(crate) homepage: String,
    #[serde(default)]
    pub(crate) download: Option<String>,
    #[serde(default)]
    pub(crate) file: Option<String>,
    #[serde(default)]
    pub(crate) format: Option<String>,
    #[serde(default)]
    pub(crate) version: Option<String>,
    #[serde(default)]
    pub sha256: Option<String>,
    pub(crate) license: License,
    #[serde(default)]
    pub(crate) integrity: Option<serde_json::Value>,
    #[serde(default)]
    pub(crate) used_in: Vec<String>,
    pub(crate) status: Status,
    pub(crate) phase: u8,
    #[serde(default)]
    pub(crate) reason: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub(crate) struct License {
    pub(crate) spdx: String,
    #[serde(default)]
    pub(crate) url: Option<String>,
    pub(crate) verdict: Verdict,
    #[serde(default)]
    pub(crate) conditions: Vec<String>,
    #[serde(default)]
    pub(crate) attribution: Option<String>,
    #[serde(default)]
    pub(crate) evidence: Option<String>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub(crate) enum Verdict {
    Ok,
    OkWithConditions,
    Blocked,
    Unclear,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub(crate) enum Status {
    Selected,
    Candidate,
    Rejected,
}

impl Verdict {
    /// Whether data under this verdict may enter a pack.
    pub(crate) fn is_cleared(self) -> bool {
        matches!(self, Verdict::Ok | Verdict::OkWithConditions)
    }
}

impl SourcesFile {
    pub(crate) fn load(path: &Path) -> Result<Self> {
        let text =
            std::fs::read_to_string(path).with_context(|| format!("reading {}", path.display()))?;
        let file: SourcesFile =
            serde_json::from_str(&text).with_context(|| format!("parsing {}", path.display()))?;
        file.validate()?;
        Ok(file)
    }

    pub(crate) fn dataset(&self, id: &str) -> Result<&Dataset> {
        self.datasets
            .iter()
            .find(|d| d.id == id)
            .with_context(|| format!("dataset {id:?} is not in sources.json"))
    }

    /// Structural and policy checks that run before anything is fetched or built.
    pub(crate) fn validate(&self) -> Result<()> {
        ensure!(
            self.version == 1,
            "sources.json version {} is not supported",
            self.version
        );
        ensure!(
            is_date(&self.retrieved),
            "`retrieved` must be YYYY-MM-DD, got {:?}",
            self.retrieved
        );
        let mut seen = HashSet::new();
        for d in &self.datasets {
            ensure!(is_kebab(&d.id), "dataset id {:?} must be kebab-case", d.id);
            ensure!(
                seen.insert(d.id.as_str()),
                "duplicate dataset id {:?}",
                d.id
            );
            if let Some(hash) = &d.sha256 {
                ensure!(
                    is_sha256(hash),
                    "{}: sha256 must be 64 lowercase hex characters",
                    d.id
                );
            }
            if let Some(file) = &d.file {
                ensure!(
                    is_plain_file_name(file),
                    "{}: file {file:?} must be a plain file name",
                    d.id
                );
            }
            if d.status == Status::Selected {
                ensure!(
                    d.license.verdict.is_cleared(),
                    "{}: selected but its license verdict is {:?}; clear the license or deselect it",
                    d.id,
                    d.license.verdict
                );
            }
            if d.license.verdict == Verdict::OkWithConditions {
                ensure!(
                    !d.license.conditions.is_empty(),
                    "{}: ok-with-conditions needs its conditions listed",
                    d.id
                );
                ensure!(
                    d.license
                        .attribution
                        .as_deref()
                        .is_some_and(|a| !a.trim().is_empty()),
                    "{}: ok-with-conditions needs an attribution line",
                    d.id
                );
            }
            if d.status == Status::Selected && d.download.is_some() {
                ensure!(
                    d.file.is_some(),
                    "{}: selected datasets with a download need a `file` name",
                    d.id
                );
            }
        }
        Ok(())
    }
}

impl Dataset {
    /// Refuses to hand out data whose license is not cleared.
    pub(crate) fn require_cleared(&self) -> Result<()> {
        if !self.license.verdict.is_cleared() {
            bail!(
                "{}: license verdict is {:?}; it cannot enter a pack until a human clears it in data/sources.json",
                self.id,
                self.license.verdict
            );
        }
        Ok(())
    }

    /// Where the raw download lives under `raw_root`.
    pub(crate) fn raw_path(&self, raw_root: &Path) -> Result<std::path::PathBuf> {
        let file = self
            .file
            .as_deref()
            .with_context(|| format!("{}: no `file` name in sources.json", self.id))?;
        Ok(raw_root.join(&self.id).join(file))
    }

    /// A string from this dataset's `integrity` object, if present.
    pub(crate) fn integrity_str(&self, key: &str) -> Option<&str> {
        self.integrity.as_ref()?.get(key)?.as_str()
    }
}

fn is_kebab(s: &str) -> bool {
    !s.is_empty()
        && !s.starts_with('-')
        && !s.ends_with('-')
        && !s.contains("--")
        && s.bytes()
            .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-')
}

fn is_sha256(s: &str) -> bool {
    s.len() == 64
        && s.bytes()
            .all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
}

fn is_date(s: &str) -> bool {
    let b = s.as_bytes();
    b.len() == 10
        && b.iter().enumerate().all(|(i, c)| {
            if i == 4 || i == 7 {
                *c == b'-'
            } else {
                c.is_ascii_digit()
            }
        })
}

fn is_plain_file_name(s: &str) -> bool {
    !s.is_empty() && s != "." && s != ".." && !s.contains('/') && !s.contains('\\')
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample(verdict: &str, status: &str, extra: &str) -> String {
        format!(
            r#"{{"version":1,"retrieved":"2026-12-02","datasets":[{{
              "id":"quran-text-x","kind":"quran-text","name":"X","language":"ar","homepage":"https://example.org",
              "download":"https://example.org/x.txt","file":"x.txt",
              "license":{{"spdx":"CC-BY-3.0","verdict":"{verdict}"{extra}}},
              "status":"{status}","phase":1}}]}}"#
        )
    }

    fn load(json: &str) -> Result<SourcesFile> {
        let file: SourcesFile = serde_json::from_str(json)?;
        file.validate()?;
        Ok(file)
    }

    #[test]
    fn accepts_a_cleared_selected_dataset() {
        load(&sample("ok", "selected", "")).unwrap();
        load(&sample(
            "ok-with-conditions",
            "selected",
            r#","conditions":["verbatim"],"attribution":"Tanzil""#,
        ))
        .unwrap();
    }

    #[test]
    fn selected_needs_a_cleared_license() {
        for verdict in ["blocked", "unclear"] {
            let err = load(&sample(verdict, "selected", ""))
                .unwrap_err()
                .to_string();
            assert!(err.contains("selected but its license verdict"), "{err}");
        }
        load(&sample("unclear", "candidate", "")).unwrap();
        load(&sample("blocked", "rejected", "")).unwrap();
    }

    #[test]
    fn conditions_need_conditions_and_attribution() {
        assert!(load(&sample("ok-with-conditions", "candidate", "")).is_err());
        assert!(
            load(&sample(
                "ok-with-conditions",
                "candidate",
                r#","conditions":["x"]"#
            ))
            .is_err()
        );
    }

    #[test]
    fn rejects_typos_duplicates_and_bad_values() {
        assert!(load(&sample("ok", "selected", r#","spdix":"x""#)).is_err());
        // Two datasets with the same id.
        let one = sample("ok", "selected", "");
        let start = one.find("[{").unwrap() + 1;
        let end = one.rfind("}]").unwrap() + 1;
        let dup = format!(
            "{}{},{}{}",
            &one[..start],
            &one[start..end],
            &one[start..end],
            &one[end..]
        );
        assert!(load(&dup).unwrap_err().to_string().contains("duplicate"));
        assert!(load(&sample("ok", "selected", "").replace("quran-text-x", "Bad_Id")).is_err());
        assert!(load(&sample("ok", "selected", "").replace("x.txt\"", "../x.txt\"")).is_err());
        assert!(load(&sample("ok", "selected", "").replace("2026-12-02", "yesterday")).is_err());
    }

    #[test]
    fn the_gate_refuses_uncleared_data() {
        let f = load(&sample("unclear", "candidate", "")).unwrap();
        assert!(
            f.dataset("quran-text-x")
                .unwrap()
                .require_cleared()
                .is_err()
        );
        assert!(f.dataset("nope").is_err());
    }
}
