use std::io::{self, IsTerminal, Read};

use serde::Serialize;

use crate::ai;
use crate::api::ApiClient;
use crate::cli::RefineArgs;
use crate::error::{Result, TypoError};
use crate::output::emit_json;
use crate::slash_prompts::{parse_slash_prompts, resolve_slash_prompt};
use crate::storage::{AiProvider, Storage};
use crate::system;

#[derive(Serialize)]
struct CapturingEvent {
    event: &'static str,
}

#[derive(Serialize)]
struct ProcessingEvent<'a> {
    event: &'static str,
    input: &'a str,
    #[serde(skip_serializing_if = "Option::is_none")]
    command: Option<&'a str>,
    provider: &'a str,
}

#[derive(Serialize)]
struct DoneEvent<'a> {
    event: &'static str,
    result: &'a str,
    #[serde(skip_serializing_if = "Option::is_none")]
    command: Option<&'a str>,
    provider: &'a str,
}

pub async fn run(
    storage: &Storage,
    api: &ApiClient,
    args: RefineArgs,
    json: bool,
) -> Result<()> {
    let settings = storage.load_settings()?;
    let auth = storage.load_auth()?;

    let provider = match &args.provider {
        Some(p) => AiProvider::parse(p)?,
        None => settings.ai_provider.clone(),
    };

    let should_notify = !args.no_notify && (args.selection || args.paste) && system::on_omarchy();

    let raw_input = if args.selection {
        if json {
            emit_json(&CapturingEvent { event: "capturing" });
        }
        let autoselect = args.autoselect || settings.autoselect;
        match tokio::task::spawn_blocking(move || system::capture_selection(autoselect)).await {
            Ok(Ok(text)) => text,
            Ok(Err(err)) => {
                if should_notify {
                    system::notify_omarchy_status("error");
                }
                return Err(err);
            }
            Err(join_err) => {
                if should_notify {
                    system::notify_omarchy_status("error");
                }
                return Err(TypoError::System(join_err.to_string()));
            }
        }
    } else if let Some(text) = args.input.or(args.text) {
        text
    } else if !io::stdin().is_terminal() {
        let mut buf = String::new();
        io::stdin().read_to_string(&mut buf)?;
        buf
    } else {
        return Err(TypoError::InvalidInput(
            "No input text provided. Pass text as an argument, pipe via stdin, or use --selection."
                .into(),
        ));
    };

    if raw_input.trim().is_empty() {
        if should_notify {
            system::notify_omarchy_status("error");
        }
        return Err(TypoError::EmptySelection);
    }

    let prompt_map = parse_slash_prompts(&settings.slash_prompts);
    let (resolved_text, resolved_prompt, resolved_command) = if let Some(explicit) = args.prompt {
        let trimmed = explicit.trim();
        if let Some(mapped) = prompt_map.get(trimmed) {
            (raw_input, mapped.clone(), Some(trimmed.to_string()))
        } else {
            (raw_input, explicit, None)
        }
    } else {
        let resolved = resolve_slash_prompt(&raw_input, &settings.default_prompt, &prompt_map);
        (resolved.text, resolved.prompt, resolved.command)
    };

    if should_notify {
        system::notify_omarchy_status("processing");
    }

    if json {
        emit_json(&ProcessingEvent {
            event: "processing",
            input: &resolved_text,
            command: resolved_command.as_deref(),
            provider: provider.as_str(),
        });
    }

    let result = match ai::refine_text(
        api,
        &settings,
        &auth,
        &provider,
        &resolved_text,
        &resolved_prompt,
        resolved_command.as_deref(),
    )
    .await
    {
        Ok(res) => res,
        Err(err) => {
            if should_notify {
                system::notify_omarchy_status("error");
            }
            return Err(err);
        }
    };

    if args.paste {
        let to_paste = result.clone();
        let paste_res = tokio::task::spawn_blocking(move || system::paste_text(&to_paste))
            .await
            .map_err(|e| TypoError::System(e.to_string()))?;
        if let Err(err) = paste_res {
            if should_notify {
                system::notify_omarchy_status("error");
            }
            return Err(err);
        }
    }

    if args.copy || (args.selection && settings.copy_result) {
        let to_copy = result.clone();
        let copy_res = tokio::task::spawn_blocking(move || system::copy_to_clipboard(&to_copy))
            .await
            .map_err(|e| TypoError::System(e.to_string()))?;
        if let Err(err) = copy_res {
            if should_notify {
                system::notify_omarchy_status("error");
            }
            return Err(err);
        }
    }

    if should_notify {
        system::notify_omarchy_status("success");
    }

    if json {
        emit_json(&DoneEvent {
            event: "done",
            result: &result,
            command: resolved_command.as_deref(),
            provider: provider.as_str(),
        });
    } else {
        println!("{result}");
    }

    Ok(())
}
