//! JSON-RPC 2.0 and the slice of MCP this server speaks: `initialize`, `notifications/initialized`,
//! `ping`, `tools/list` and `tools/call`. One message per line; batches are not supported (MCP
//! 2025-06-18 removed them).

use std::panic::{AssertUnwindSafe, catch_unwind};

use serde_json::{Map, Value, json};

use crate::pack::PackState;
use crate::tools::{self, Context};

/// Protocol versions this server can speak, newest first. A client asking for one of these gets it
/// echoed; anything else gets the newest.
pub const SUPPORTED_VERSIONS: [&str; 3] = ["2025-06-18", "2025-03-26", "2024-11-05"];

const PARSE_ERROR: i64 = -32700;
const INVALID_REQUEST: i64 = -32600;
const METHOD_NOT_FOUND: i64 = -32601;
const INVALID_PARAMS: i64 = -32602;

const INSTRUCTIONS: &str = "Muslimn tools: Quran text (verbatim from a signed pack, always cite the \
`citation` field), Quran search, surah info, prayer times, qibla and Hijri date. They compute and \
quote; they never give religious rulings. Say \"not a fatwa\" and point to a qualified scholar for \
rulings. Hijri dates are a tabular calculation and can differ by a day from a country's announcement.";

/// The MCP server: holds the pack (if any) and answers messages.
pub struct Server {
    ctx: Context,
}

impl Server {
    /// A server over the given pack state.
    #[must_use]
    pub fn new(pack: PackState) -> Self {
        Self {
            ctx: Context::new(pack),
        }
    }

    /// A server that also serves verified edition packs (translations and tafsir).
    #[must_use]
    pub fn with_editions(pack: PackState, editions: Vec<muslimn_pack::Pack>) -> Self {
        Self {
            ctx: Context::with_editions(pack, editions),
        }
    }

    /// Handles one line of input and returns the line to send back, or `None` for notifications.
    /// Never panics and never fails: every problem becomes a JSON-RPC error.
    #[must_use]
    pub fn handle_line(&self, line: &str) -> Option<String> {
        let message: Value = match serde_json::from_str(line) {
            Ok(v) => v,
            Err(e) => return Some(parse_error(&format!("invalid JSON: {e}"))),
        };
        self.handle_value(message).map(|v| v.to_string())
    }

    fn handle_value(&self, message: Value) -> Option<Value> {
        let Value::Object(obj) = message else {
            return Some(error(
                &Value::Null,
                INVALID_REQUEST,
                "expected a JSON-RPC request object (batches are not supported)",
            ));
        };
        // A response to a request we never sent (we send none): ignore it.
        if obj.get("method").is_none() && (obj.contains_key("result") || obj.contains_key("error"))
        {
            return None;
        }
        let id = obj.get("id").cloned();
        if let Some(id) = &id
            && !(id.is_string() || id.is_number())
        {
            return Some(error(
                &Value::Null,
                INVALID_REQUEST,
                "id must be a string or a number",
            ));
        }
        let reply_id = id.clone().unwrap_or(Value::Null);
        if obj.get("jsonrpc").and_then(Value::as_str) != Some("2.0") {
            return Some(error(&reply_id, INVALID_REQUEST, "jsonrpc must be \"2.0\""));
        }
        let Some(method) = obj.get("method").and_then(Value::as_str) else {
            return Some(error(&reply_id, INVALID_REQUEST, "missing method"));
        };
        let params = match obj.get("params") {
            None | Some(Value::Null) => Map::new(),
            Some(Value::Object(m)) => m.clone(),
            Some(_) => {
                return id.map(|id| error(&id, INVALID_PARAMS, "params must be an object"));
            }
        };
        // No id: a notification. None of them gets an answer, known or not.
        let id = id?;
        Some(match self.dispatch(method, &params) {
            Ok(result) => json!({ "jsonrpc": "2.0", "id": id, "result": result }),
            Err((code, message)) => error(&id, code, &message),
        })
    }

    fn dispatch(&self, method: &str, params: &Map<String, Value>) -> Result<Value, (i64, String)> {
        match method {
            "initialize" => initialize(params),
            "ping" => Ok(json!({})),
            "tools/list" => Ok(json!({ "tools": tools::definitions() })),
            "tools/call" => self.call_tool(params),
            other => Err((METHOD_NOT_FOUND, format!("method not found: {other}"))),
        }
    }

    fn call_tool(&self, params: &Map<String, Value>) -> Result<Value, (i64, String)> {
        let name = params.get("name").and_then(Value::as_str).ok_or((
            INVALID_PARAMS,
            "tools/call needs a string `name`".to_owned(),
        ))?;
        let arguments = match params.get("arguments") {
            None | Some(Value::Null) => Map::new(),
            Some(Value::Object(m)) => m.clone(),
            Some(_) => {
                return Err((INVALID_PARAMS, "`arguments` must be an object".to_owned()));
            }
        };
        if !tools::exists(name) {
            return Err((INVALID_PARAMS, format!("unknown tool: {name}")));
        }
        // A bug in a handler must come back as a tool error, not take the server down.
        let outcome = catch_unwind(AssertUnwindSafe(|| {
            tools::call(&self.ctx, name, &arguments)
        }))
        .unwrap_or_else(|_| Err("internal error: the tool crashed".to_owned()));
        Ok(match outcome {
            Ok(value) => json!({
                "content": [{ "type": "text", "text": value.to_string() }],
                "structuredContent": value,
                "isError": false,
            }),
            Err(message) => json!({
                "content": [{ "type": "text", "text": message }],
                "isError": true,
            }),
        })
    }
}

fn initialize(params: &Map<String, Value>) -> Result<Value, (i64, String)> {
    let requested = params
        .get("protocolVersion")
        .and_then(Value::as_str)
        .ok_or((
            INVALID_PARAMS,
            "initialize needs a string `protocolVersion`".to_owned(),
        ))?;
    let version = SUPPORTED_VERSIONS
        .iter()
        .find(|v| **v == requested)
        .copied()
        .unwrap_or(SUPPORTED_VERSIONS[0]);
    Ok(json!({
        "protocolVersion": version,
        "capabilities": { "tools": { "listChanged": false } },
        "serverInfo": {
            "name": "muslimn-mcp",
            "title": "Muslimn",
            "version": env!("CARGO_PKG_VERSION"),
        },
        "instructions": INSTRUCTIONS,
    }))
}

fn error(id: &Value, code: i64, message: &str) -> Value {
    json!({ "jsonrpc": "2.0", "id": id, "error": { "code": code, "message": message } })
}

/// A serialized JSON-RPC parse error (id `null`), for input that is not even JSON.
#[must_use]
pub fn parse_error(message: &str) -> String {
    error(&Value::Null, PARSE_ERROR, message).to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn server() -> Server {
        Server::new(PackState::Unavailable("none in unit tests".into()))
    }

    fn ask(server: &Server, line: &str) -> Value {
        let answer = server.handle_line(line).expect("an answer");
        assert!(!answer.contains('\n'), "answers are single lines");
        serde_json::from_str(&answer).expect("answer is json")
    }

    #[test]
    fn initialize_echoes_supported_versions_and_falls_back_to_newest() {
        let s = server();
        for v in SUPPORTED_VERSIONS {
            let r = ask(
                &s,
                &format!(
                    r#"{{"jsonrpc":"2.0","id":1,"method":"initialize","params":{{"protocolVersion":"{v}"}}}}"#
                ),
            );
            assert_eq!(r["result"]["protocolVersion"], v);
            assert_eq!(r["result"]["serverInfo"]["name"], "muslimn-mcp");
            assert_eq!(r["id"], 1);
        }
        let r = ask(
            &s,
            r#"{"jsonrpc":"2.0","id":"a","method":"initialize","params":{"protocolVersion":"1999-01-01"}}"#,
        );
        assert_eq!(r["result"]["protocolVersion"], "2025-06-18");
        assert_eq!(r["id"], "a");
    }

    #[test]
    fn initialize_without_a_version_is_invalid_params() {
        let r = ask(
            &server(),
            r#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}"#,
        );
        assert_eq!(r["error"]["code"], INVALID_PARAMS);
    }

    #[test]
    fn notifications_get_no_answer() {
        let s = server();
        assert!(
            s.handle_line(r#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#)
                .is_none()
        );
        assert!(
            s.handle_line(r#"{"jsonrpc":"2.0","method":"something/unknown"}"#)
                .is_none()
        );
        assert!(
            s.handle_line(r#"{"jsonrpc":"2.0","id":3,"result":{}}"#)
                .is_none()
        );
    }

    #[test]
    fn ping_answers_an_empty_object() {
        let r = ask(&server(), r#"{"jsonrpc":"2.0","id":7,"method":"ping"}"#);
        assert_eq!(r["result"], json!({}));
    }

    #[test]
    fn bad_input_gets_proper_json_rpc_errors() {
        let s = server();
        assert_eq!(ask(&s, "{nope")["error"]["code"], PARSE_ERROR);
        assert_eq!(ask(&s, "[]")["error"]["code"], INVALID_REQUEST);
        assert_eq!(ask(&s, "42")["error"]["code"], INVALID_REQUEST);
        assert_eq!(
            ask(&s, r#"{"id":1,"method":"ping"}"#)["error"]["code"],
            INVALID_REQUEST
        );
        assert_eq!(
            ask(&s, r#"{"jsonrpc":"2.0","id":1}"#)["error"]["code"],
            INVALID_REQUEST
        );
        assert_eq!(
            ask(&s, r#"{"jsonrpc":"2.0","id":{},"method":"ping"}"#)["error"]["code"],
            INVALID_REQUEST
        );
        let r = ask(&s, r#"{"jsonrpc":"2.0","id":9,"method":"nope"}"#);
        assert_eq!(r["error"]["code"], METHOD_NOT_FOUND);
        assert_eq!(r["id"], 9);
        assert_eq!(
            ask(
                &s,
                r#"{"jsonrpc":"2.0","id":1,"method":"ping","params":[1]}"#
            )["error"]["code"],
            INVALID_PARAMS
        );
    }

    #[test]
    fn tools_list_has_eight_read_only_tools_with_schemas() {
        let r = ask(
            &server(),
            r#"{"jsonrpc":"2.0","id":1,"method":"tools/list"}"#,
        );
        let tools = r["result"]["tools"].as_array().unwrap();
        let names: Vec<&str> = tools.iter().map(|t| t["name"].as_str().unwrap()).collect();
        assert_eq!(
            names,
            [
                "quran_get_ayah",
                "quran_search",
                "quran_surah_info",
                "edition_get",
                "edition_search",
                "prayer_times",
                "qibla",
                "hijri_date"
            ]
        );
        for t in tools {
            assert_eq!(t["inputSchema"]["type"], "object", "{t}");
            assert_eq!(t["inputSchema"]["additionalProperties"], false, "{t}");
            assert_eq!(t["annotations"]["readOnlyHint"], true, "{t}");
            assert_eq!(t["annotations"]["openWorldHint"], false, "{t}");
            assert!(t["description"].as_str().unwrap().len() > 40, "{t}");
        }
    }

    #[test]
    fn unknown_tool_is_a_protocol_error_but_bad_arguments_are_tool_errors() {
        let s = server();
        let r = ask(
            &s,
            r#"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"nope"}}"#,
        );
        assert_eq!(r["error"]["code"], INVALID_PARAMS);
        let r = ask(
            &s,
            r#"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{}}"#,
        );
        assert_eq!(r["error"]["code"], INVALID_PARAMS);

        let r = ask(
            &s,
            r#"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"qibla","arguments":{"latitude":"x"}}}"#,
        );
        assert_eq!(r["result"]["isError"], true);
        assert!(r["result"].get("error").is_none());
    }

    #[test]
    fn quran_tools_explain_a_missing_pack_while_the_others_work() {
        let s = server();
        let r = ask(
            &s,
            r#"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"quran_get_ayah","arguments":{"surah":1,"ayah":1}}}"#,
        );
        assert_eq!(r["result"]["isError"], true);
        let text = r["result"]["content"][0]["text"].as_str().unwrap();
        assert!(
            text.contains("pack") && text.contains("none in unit tests"),
            "{text}"
        );

        let r = ask(
            &s,
            r#"{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"qibla","arguments":{"latitude":36.7538,"longitude":3.0588}}}"#,
        );
        assert_eq!(r["result"]["isError"], false);
        let bearing = r["result"]["structuredContent"]["bearing_deg"]
            .as_f64()
            .unwrap();
        assert!((bearing - 105.41).abs() < 0.01, "{bearing}");
    }
}
