//! Muslimn content packs: a read-only SQLite database plus a signed manifest.
//!
//! A pack is three files that always travel together:
//!
//! | File | What |
//! |---|---|
//! | `<id>.db` | SQLite, schema in [`schema`], opened read-only |
//! | `manifest.json` | what the pack is, sha256 of the database, sources and licenses |
//! | `manifest.sig` | ed25519 signature over the exact bytes of `manifest.json` |
//!
//! Distribution adds `<id>.db.zst` (zstd) for download; [`install`] decompresses it, checks it
//! against the signed manifest and moves it into place atomically.
//!
//! # Trust
//!
//! The app embeds a list of release public keys. [`Verifier`] checks the signature; the manifest
//! pins the sha256 of the database; [`Pack::open`] refuses anything that does not chain back to a
//! trusted key. Nothing in a pack is executed: it is data, read through SQLite with `query_only`.
//!
//! # Reading
//!
//! ```no_run
//! use muslimn_pack::{Pack, Verifier};
//! # fn main() -> Result<(), muslimn_pack::Error> {
//! let trusted = Verifier::new(vec![/* release public keys */]);
//! let pack = Pack::open("packs/base".as_ref(), &trusted)?;
//! let fatiha = pack.ayah(1, 1)?;
//! let hits = pack.search_quran("الرحمن الرحيم", &Default::default())?;
//! # let _ = (fatiha, hits);
//! # Ok(())
//! # }
//! ```

pub mod adhkar;
pub mod edition;
pub mod error;
pub mod hadith;
pub mod manifest;
pub mod map;
pub mod mosque;
pub mod quran;
pub mod reader;
pub mod schema;
pub mod tajweed;
pub mod verify;

#[cfg(feature = "build")]
pub mod build;
#[cfg(feature = "install")]
pub mod install;

pub use adhkar::{AdhkarItem, AdhkarSection, AdhkarSet, HadithSource, Titles};
pub use ed25519_dalek::{SigningKey, VerifyingKey};
pub use edition::{EditionHit, Entry};
pub use error::Error;
pub use hadith::{Hadith, HadithHit};
pub use manifest::{FileInfo, Manifest, PackKind, SourceRef};
pub use map::{MapFeature, decode_points, encode_points, map_cell};
pub use mosque::{Mosque, NearMosque};
pub use quran::{Ayah, Place, SearchHit, SearchOptions, Surah};
pub use reader::Pack;
pub use tajweed::{TajweedSet, TajweedSurah};
pub use verify::{SignatureFile, Verifier};
