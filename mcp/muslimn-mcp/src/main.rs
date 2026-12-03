//! `muslimn-mcp`: the stdio MCP server binary. See `docs/mcp.md`.

use std::io::{self, Write};
use std::path::PathBuf;
use std::process::ExitCode;

use muslimn_mcp::pack::{self, PackState};
use muslimn_mcp::{Server, serve};

const USAGE: &str = "\
muslimn-mcp: Model Context Protocol server (stdio) for Muslimn

USAGE:
    muslimn-mcp [--pack <dir>] [--editions <dir>] [--dev-key]

OPTIONS:
    --pack <dir>   Directory of a Muslimn base pack (manifest.json, manifest.sig, base.db).
                   Default: the MUSLIMN_PACK environment variable. Verified against the
                   embedded release keys before use.
    --editions <dir>
                   Directory of installed edition packs, one subdirectory each (translations and
                   tafsir). Default: MUSLIMN_EDITIONS. Each is verified like the base pack.
    --dev-key      Also trust the PUBLIC development key (tests only; needs a dev-key build).
    -h, --help     Show this help.
    -V, --version  Show the version.

Speaks newline-delimited JSON-RPC 2.0 on stdin/stdout; logs go to stderr.
";

struct Options {
    pack: Option<PathBuf>,
    editions: Option<PathBuf>,
    dev_key: bool,
}

enum Parsed {
    Run(Options),
    Exit(ExitCode),
}

fn log(message: &str) {
    // Best effort: a closed stderr must not stop the server.
    let _ = writeln!(io::stderr(), "muslimn-mcp: {message}");
}

fn parse_args() -> Parsed {
    let mut pack = std::env::var_os("MUSLIMN_PACK")
        .filter(|v| !v.is_empty())
        .map(PathBuf::from);
    let mut editions = std::env::var_os("MUSLIMN_EDITIONS")
        .filter(|v| !v.is_empty())
        .map(PathBuf::from);
    let mut dev_key = false;
    let mut args = std::env::args_os().skip(1);
    while let Some(arg) = args.next() {
        let text = arg.to_string_lossy().into_owned();
        match text.as_str() {
            "-h" | "--help" => {
                let _ = io::stdout().write_all(USAGE.as_bytes());
                return Parsed::Exit(ExitCode::SUCCESS);
            }
            "-V" | "--version" => {
                let _ = writeln!(io::stdout(), "muslimn-mcp {}", env!("CARGO_PKG_VERSION"));
                return Parsed::Exit(ExitCode::SUCCESS);
            }
            "--dev-key" => dev_key = true,
            "--editions" => match args.next() {
                Some(dir) => editions = Some(PathBuf::from(dir)),
                None => {
                    log("--editions needs a directory");
                    return Parsed::Exit(ExitCode::from(2));
                }
            },
            "--pack" => match args.next() {
                Some(dir) => pack = Some(PathBuf::from(dir)),
                None => {
                    log("--pack needs a directory");
                    return Parsed::Exit(ExitCode::from(2));
                }
            },
            other => {
                if let Some(dir) = other.strip_prefix("--pack=") {
                    pack = Some(PathBuf::from(dir));
                } else {
                    log(&format!("unknown argument {other:?} (see --help)"));
                    return Parsed::Exit(ExitCode::from(2));
                }
            }
        }
    }
    Parsed::Run(Options {
        pack,
        editions,
        dev_key,
    })
}

fn main() -> ExitCode {
    let options = match parse_args() {
        Parsed::Run(o) => o,
        Parsed::Exit(code) => return code,
    };
    if options.dev_key {
        log("WARNING: trusting the public development key; for tests only");
    }
    let state = pack::open(options.pack.as_deref(), options.dev_key);
    match &state {
        PackState::Ready(p) => log(&format!(
            "pack {} {} verified",
            p.manifest().id,
            p.manifest().version
        )),
        PackState::Unavailable(why) => log(&format!("Quran tools disabled: {why}")),
    }
    let editions = match options.editions.as_deref() {
        Some(dir) => {
            let (packs, problems) = pack::open_editions(dir, options.dev_key);
            for p in &problems {
                log(&format!("edition skipped: {p}"));
            }
            for p in &packs {
                log(&format!(
                    "edition {} {} verified",
                    p.manifest().id,
                    p.manifest().version
                ));
            }
            packs
        }
        None => Vec::new(),
    };
    let server = Server::with_editions(state, editions);
    match serve(&server, io::stdin().lock(), io::stdout().lock()) {
        Ok(()) => ExitCode::SUCCESS,
        Err(e) => {
            log(&format!("i/o error: {e}"));
            ExitCode::FAILURE
        }
    }
}
