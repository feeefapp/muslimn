//! Signatures and hashes: the chain of trust from a release key to the bytes in the database.

use std::io::Read;
use std::path::Path;

use ed25519_dalek::{Signature, VerifyingKey};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

use crate::error::Error;

/// `manifest.sig`: a detached ed25519 signature over the exact bytes of `manifest.json`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SignatureFile {
    /// Always `ed25519`.
    pub alg: String,
    /// [`key_id`] of the signing key, to pick the right trusted key quickly.
    pub key_id: String,
    /// Lowercase hex of the 64 signature bytes.
    pub signature: String,
}

impl SignatureFile {
    /// Serializes as pretty JSON with a trailing newline.
    ///
    /// # Errors
    ///
    /// [`Error::Json`] on serialization failure (cannot happen for this type).
    pub fn to_bytes(&self) -> Result<Vec<u8>, Error> {
        let mut bytes = serde_json::to_vec_pretty(self).map_err(|source| Error::Json {
            what: "manifest.sig",
            source,
        })?;
        bytes.push(b'\n');
        Ok(bytes)
    }

    /// Parses `manifest.sig`.
    ///
    /// # Errors
    ///
    /// [`Error::Json`] for malformed JSON.
    pub fn from_bytes(bytes: &[u8]) -> Result<Self, Error> {
        serde_json::from_slice(bytes).map_err(|source| Error::Json {
            what: "manifest.sig",
            source,
        })
    }
}

/// Short stable id of a public key: the first 8 bytes of its sha256, in hex.
#[must_use]
pub fn key_id(key: &VerifyingKey) -> String {
    hex::encode(Sha256::digest(key.as_bytes()).get(..8).unwrap_or_default())
}

/// A set of public keys the app trusts (normally the release keys compiled into the binary).
#[derive(Debug, Clone, Default)]
pub struct Verifier {
    keys: Vec<VerifyingKey>,
}

impl Verifier {
    /// A verifier trusting exactly `keys`. An empty list trusts nothing.
    #[must_use]
    pub fn new(keys: Vec<VerifyingKey>) -> Self {
        Self { keys }
    }

    /// This verifier plus one more trusted key.
    #[must_use]
    pub fn trusting(mut self, key: VerifyingKey) -> Self {
        self.keys.push(key);
        self
    }

    /// Builds a verifier from hex-encoded 32-byte public keys.
    ///
    /// # Errors
    ///
    /// [`Error::MalformedSignature`] if a key is not valid hex of a valid ed25519 point.
    pub fn from_hex_keys<S: AsRef<str>>(keys: &[S]) -> Result<Self, Error> {
        let parsed = keys
            .iter()
            .map(|k| {
                let bytes: [u8; 32] = hex::decode(k.as_ref())
                    .ok()
                    .and_then(|v| v.try_into().ok())
                    .ok_or_else(|| {
                        Error::MalformedSignature("public key must be 64 hex characters".into())
                    })?;
                VerifyingKey::from_bytes(&bytes)
                    .map_err(|e| Error::MalformedSignature(format!("public key: {e}")))
            })
            .collect::<Result<Vec<_>, _>>()?;
        Ok(Self::new(parsed))
    }

    /// Checks that `signature` is a valid signature of `manifest_bytes` by a trusted key.
    ///
    /// # Errors
    ///
    /// [`Error::MalformedSignature`] for a bad algorithm, hex or length; [`Error::BadSignature`]
    /// when no trusted key verifies it.
    pub fn verify(&self, manifest_bytes: &[u8], signature: &SignatureFile) -> Result<(), Error> {
        if signature.alg != "ed25519" {
            return Err(Error::MalformedSignature(format!(
                "unsupported algorithm {:?}",
                signature.alg
            )));
        }
        let raw: [u8; 64] = hex::decode(&signature.signature)
            .ok()
            .and_then(|v| v.try_into().ok())
            .ok_or_else(|| {
                Error::MalformedSignature("signature must be 128 hex characters".into())
            })?;
        let sig = Signature::from_bytes(&raw);
        let ok = self
            .keys
            .iter()
            .filter(|k| key_id(k) == signature.key_id)
            .any(|k| k.verify_strict(manifest_bytes, &sig).is_ok());
        if ok {
            Ok(())
        } else {
            Err(Error::BadSignature {
                key_id: signature.key_id.clone(),
            })
        }
    }
}

/// Streams a file through sha256: returns `(lowercase hex, size in bytes)`.
///
/// # Errors
///
/// [`Error::Io`] if the file cannot be read.
pub fn sha256_file(path: &Path) -> Result<(String, u64), Error> {
    let mut file = std::fs::File::open(path).map_err(|e| Error::io(path, e))?;
    let mut hasher = Sha256::new();
    let mut buf = vec![0u8; 64 * 1024];
    let mut size = 0u64;
    loop {
        let n = file.read(&mut buf).map_err(|e| Error::io(path, e))?;
        if n == 0 {
            break;
        }
        hasher.update(buf.get(..n).unwrap_or_default());
        size += n as u64;
    }
    Ok((hex::encode(hasher.finalize()), size))
}

/// Hex sha256 of a byte slice.
#[must_use]
pub fn sha256_hex(bytes: &[u8]) -> String {
    hex::encode(Sha256::digest(bytes))
}

#[cfg(test)]
mod tests {
    use super::*;
    use ed25519_dalek::{Signer, SigningKey};

    fn signing_key(seed: u8) -> SigningKey {
        SigningKey::from_bytes(&[seed; 32])
    }

    fn sign(key: &SigningKey, bytes: &[u8]) -> SignatureFile {
        SignatureFile {
            alg: "ed25519".into(),
            key_id: key_id(&key.verifying_key()),
            signature: hex::encode(key.sign(bytes).to_bytes()),
        }
    }

    #[test]
    fn valid_signature_verifies() {
        let key = signing_key(1);
        let verifier = Verifier::new(vec![key.verifying_key()]);
        verifier
            .verify(b"manifest", &sign(&key, b"manifest"))
            .unwrap();
    }

    #[test]
    fn tampered_bytes_fail() {
        let key = signing_key(1);
        let verifier = Verifier::new(vec![key.verifying_key()]);
        let sig = sign(&key, b"manifest");
        assert!(matches!(
            verifier.verify(b"manifesT", &sig),
            Err(Error::BadSignature { .. })
        ));
    }

    #[test]
    fn untrusted_key_fails() {
        let (good, evil) = (signing_key(1), signing_key(2));
        let verifier = Verifier::new(vec![good.verifying_key()]);
        assert!(matches!(
            verifier.verify(b"m", &sign(&evil, b"m")),
            Err(Error::BadSignature { .. })
        ));
        // An attacker claiming the trusted key id but signing with their own key still fails.
        let mut forged = sign(&evil, b"m");
        forged.key_id = key_id(&good.verifying_key());
        assert!(matches!(
            verifier.verify(b"m", &forged),
            Err(Error::BadSignature { .. })
        ));
    }

    #[test]
    fn empty_verifier_trusts_nothing() {
        let key = signing_key(1);
        assert!(Verifier::default().verify(b"m", &sign(&key, b"m")).is_err());
    }

    #[test]
    fn malformed_signature_files_are_rejected() {
        let verifier = Verifier::new(vec![signing_key(1).verifying_key()]);
        let mut sig = sign(&signing_key(1), b"m");
        sig.alg = "rsa".into();
        assert!(matches!(
            verifier.verify(b"m", &sig),
            Err(Error::MalformedSignature(_))
        ));
        let mut sig = sign(&signing_key(1), b"m");
        sig.signature = "zz".into();
        assert!(matches!(
            verifier.verify(b"m", &sig),
            Err(Error::MalformedSignature(_))
        ));
        sig.signature = "ab".repeat(10);
        assert!(matches!(
            verifier.verify(b"m", &sig),
            Err(Error::MalformedSignature(_))
        ));
    }

    #[test]
    fn hex_keys_round_trip() {
        let key = signing_key(7).verifying_key();
        let v = Verifier::from_hex_keys(&[hex::encode(key.as_bytes())]).unwrap();
        assert_eq!(v.keys, vec![key]);
        assert!(Verifier::from_hex_keys(&["nothex"]).is_err());
        assert!(Verifier::from_hex_keys(&["ab"]).is_err());
    }

    #[test]
    fn sha256_known_vector() {
        assert_eq!(
            sha256_hex(b"abc"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
    }
}
