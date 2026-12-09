use std::io::{self, IsTerminal, Write};

use serde::Serialize;

use crate::error::{ErrorPayload, TypoError};

/// Print a dim stderr banner when running a local (non-release) build in human-readable mode.
pub fn emit_local_banner(json: bool) {
    if json || env!("TYPO_BUILD_LOCAL") != "1" {
        return;
    }

    let version = env!("TYPO_APP_VERSION");
    let mut stderr = io::stderr().lock();
    if stderr.is_terminal() {
        let _ = writeln!(stderr, "\x1b[2m[typo {version}]\x1b[0m");
    } else {
        let _ = writeln!(stderr, "[typo {version}]");
    }
}

/// Emit a single JSON object as one line (used for both one-shot JSON and NDJSON streams).
pub fn emit_json<T: Serialize>(value: &T) {
    if let Ok(line) = serde_json::to_string(value) {
        let mut stdout = io::stdout().lock();
        let _ = writeln!(stdout, "{line}");
        let _ = stdout.flush();
    }
}

pub fn emit_error(err: &TypoError, json: bool) {
    if matches!(err, TypoError::Cancelled) {
        if json {
            emit_json(&serde_json::json!({ "event": "cancelled" }));
        }
        return;
    }
    if json {
        emit_json(&ErrorPayload {
            event: "error",
            code: err.code(),
            message: err.to_string(),
        });
    } else {
        eprintln!("Error [{}]: {}", err.code(), err);
    }
}
