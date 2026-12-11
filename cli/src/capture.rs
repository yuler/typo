use serde::Serialize;

use crate::cli::CaptureArgs;
use crate::desktop::Environment;
use crate::error::{Result, TypoError};
use crate::output::emit_json;
use crate::storage::Storage;
use crate::system;

#[derive(Serialize)]
struct CaptureOutput {
    text: String,
    lines: usize,
    #[serde(skip_serializing_if = "Option::is_none")]
    app: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    window_id: Option<String>,
}

/// Capture the current selection and focused window metadata for desktop quick pickers.
pub async fn run(storage: &Storage, args: CaptureArgs, json: bool) -> Result<()> {
    let settings = storage.load_settings()?;
    let autoselect = args.autoselect || settings.autoselect;
    let env = Environment::current();

    let (window, text) = tokio::task::spawn_blocking(move || {
        let window = system::focused_window(&env);
        let text = system::capture_selection(autoselect)?;
        Ok::<_, TypoError>((window, text))
    })
    .await
    .map_err(|e| TypoError::System(e.to_string()))??;

    if text.trim().is_empty() {
        return Err(TypoError::EmptySelection);
    }

    if json {
        let lines = text.trim().lines().count().max(1);
        emit_json(&CaptureOutput {
            text,
            lines,
            app: window.app,
            window_id: window.id,
        });
    } else {
        print!("{text}");
    }

    Ok(())
}
