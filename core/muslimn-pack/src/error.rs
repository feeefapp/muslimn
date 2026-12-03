//! The error type of the crate.

/// Everything that can go wrong reading, verifying, installing or building a pack.
#[derive(Debug, thiserror::Error)]
#[non_exhaustive]
pub enum Error {
    /// A file could not be read or written.
    #[error("i/o error on {path}: {source}")]
    Io {
        /// File involved.
        path: String,
        /// Underlying error.
        #[source]
        source: std::io::Error,
    },
    /// `manifest.json` or `manifest.sig` is not valid JSON of the expected shape.
    #[error("invalid json in {what}: {source}")]
    Json {
        /// Which file.
        what: &'static str,
        /// Underlying error.
        #[source]
        source: serde_json::Error,
    },
    /// SQLite reported an error.
    #[error("database error: {0}")]
    Sqlite(#[from] rusqlite::Error),
    /// The signature does not verify against any trusted key.
    #[error("manifest signature is not valid for any trusted key (key id {key_id})")]
    BadSignature {
        /// Key id claimed by the signature file.
        key_id: String,
    },
    /// The signature file is malformed (wrong algorithm, bad hex, wrong length).
    #[error("malformed signature file: {0}")]
    MalformedSignature(String),
    /// The database does not match the hash the signed manifest pins.
    #[error("{what} hash mismatch: manifest says {expected}, file is {actual}")]
    HashMismatch {
        /// Which file.
        what: &'static str,
        /// Hash from the manifest.
        expected: String,
        /// Hash of the file on disk.
        actual: String,
    },
    /// The manifest and the database disagree, or the schema is unsupported.
    #[error("invalid pack: {0}")]
    Invalid(String),
    /// The pack offered is older than the one installed (a replay of an old signed pack).
    #[error("pack {id} {offered} is older than the installed {installed}; refusing to downgrade")]
    Downgrade {
        /// Pack id.
        id: String,
        /// Version installed.
        installed: String,
        /// Version offered.
        offered: String,
    },
    /// A lookup that should find exactly one row found none.
    #[error("not found: {0}")]
    NotFound(String),
    /// A caller supplied an argument that makes no sense (empty query, bad range).
    #[error("invalid argument: {0}")]
    InvalidArgument(String),
}

impl Error {
    pub(crate) fn io(path: &std::path::Path, source: std::io::Error) -> Self {
        Error::Io {
            path: path.display().to_string(),
            source,
        }
    }
}
