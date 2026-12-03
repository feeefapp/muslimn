//! `muslimn-mcp`: a Model Context Protocol server over stdio for Muslimn.
//!
//! It exposes a handful of read-only tools (Quran ayah lookup and search, surah info, prayer times,
//! qibla, Hijri date) backed by `muslimn-core` and a signature-verified `muslimn-pack`. The protocol is
//! newline-delimited JSON-RPC 2.0 written by hand on `serde_json`; there is no async runtime, no
//! HTTP and no network access anywhere. stdout carries protocol messages only; logs go to stderr.
//!
//! The pieces: [`protocol`] (JSON-RPC and MCP lifecycle), [`tools`] (the tool definitions and
//! handlers), [`pack`] (finding and verifying the pack) and [`serve`] (the line loop).

pub mod pack;
pub mod protocol;
pub mod tools;

use std::io::{self, BufRead, Write};

pub use protocol::Server;

/// Reads one JSON-RPC message per line from `input` and writes one answer per line to `output`,
/// until `input` ends. Blank lines are skipped. Only I/O errors on `output` end the loop early.
///
/// # Errors
///
/// An I/O error while writing the answer or reading the input.
pub fn serve<R: BufRead, W: Write>(server: &Server, input: R, mut output: W) -> io::Result<()> {
    let mut input = input;
    let mut buf = Vec::new();
    loop {
        buf.clear();
        if input.read_until(b'\n', &mut buf)? == 0 {
            return Ok(());
        }
        let answer = match std::str::from_utf8(&buf) {
            Ok(line) if line.trim().is_empty() => continue,
            Ok(line) => server.handle_line(line),
            Err(_) => Some(protocol::parse_error("the message is not valid UTF-8")),
        };
        if let Some(answer) = answer {
            output.write_all(answer.as_bytes())?;
            output.write_all(b"\n")?;
            output.flush()?;
        }
    }
}
