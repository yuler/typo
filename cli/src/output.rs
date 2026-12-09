use std::io::{self, Write};

use serde::Serialize;

use crate::error::{ErrorPayload, TypoError};

/// Emit a single JSON object as one line (used for both one-shot JSON and NDJSON streams).
pub fn emit_json<T: Serialize>(value: &T) {
    if let Ok(line) = serde_json::to_string(value) {
        let mut stdout = io::stdout().lock();
        let _ = writeln!(stdout, "{line}");
        let _ = stdout.flush();
    }
}

pub fn emit_error(err: &TypoError, json: bool) {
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
