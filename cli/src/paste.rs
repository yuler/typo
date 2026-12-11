use std::io::{self, IsTerminal, Read};
use std::time::Duration;

use serde::Serialize;

use crate::cli::PasteArgs;
use crate::desktop::Environment;
use crate::error::{Result, TypoError};
use crate::output::emit_json;
use crate::system::{self, FocusedWindow, PasteOutcome};

#[derive(Serialize)]
struct DoneEvent {
    event: &'static str,
    /// pasted | copied
    delivery: &'static str,
}

/// Paste already-refined text into the focused window (Quick Pick accept, etc.).
pub async fn run(args: PasteArgs, json: bool) -> Result<()> {
    let copy = args.copy;
    let window_id = args.window.clone().filter(|s| !s.trim().is_empty());
    let text = resolve_text(args)?;
    if text.is_empty() {
        return Err(TypoError::InvalidInput("No text to paste.".into()));
    }

    let to_paste = text.clone();
    let outcome = tokio::task::spawn_blocking(move || {
        if let Some(id) = window_id {
            let env = Environment::current();
            system::refocus(
                &env,
                &FocusedWindow {
                    app: None,
                    id: Some(id),
                },
            );
            std::thread::sleep(Duration::from_millis(120));
        }
        system::paste_text(&to_paste)
    })
    .await
    .map_err(|e| TypoError::System(e.to_string()))??;

    if copy && outcome != PasteOutcome::Copied {
        let to_copy = text;
        tokio::task::spawn_blocking(move || system::copy_to_clipboard(&to_copy))
            .await
            .map_err(|e| TypoError::System(e.to_string()))??;
    }

    let delivery = match outcome {
        PasteOutcome::Pasted => "pasted",
        PasteOutcome::Copied => "copied",
    };

    if json {
        emit_json(&DoneEvent {
            event: "done",
            delivery,
        });
    } else {
        println!("{delivery}");
    }

    Ok(())
}

fn resolve_text(args: PasteArgs) -> Result<String> {
    if let Some(text) = args.input.or(args.text) {
        return Ok(text);
    }
    if !io::stdin().is_terminal() {
        let mut buf = String::new();
        io::stdin().read_to_string(&mut buf)?;
        return Ok(buf);
    }
    Err(TypoError::InvalidInput(
        "No text provided. Pass text as an argument, --input, or pipe via stdin.".into(),
    ))
}
