use std::io::{self, IsTerminal, Read};

use serde::Serialize;

use crate::ai;
use crate::api::ApiClient;
use crate::cli::RefineArgs;
use crate::desktop::Environment;
use crate::error::{Result, TypoError};
use crate::notify::Notifier;
use crate::output::emit_json;
use crate::slash_prompts::{parse_slash_prompts, resolve_slash_prompt};
use crate::storage::{AiProvider, AuthData, Settings, Storage};
use crate::system::{self, PasteOutcome};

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
    /// pasted | copied | stdout
    delivery: &'static str,
}

/// Prompt to apply to the captured text.
pub enum PromptChoice {
    /// Resolve a leading/trailing slash command inside the text, else the default prompt.
    FromText,
    /// Slash key (e.g. /t) or raw instruction text.
    Explicit(String),
}

pub struct Job {
    pub input: String,
    pub prompt: PromptChoice,
    pub provider: AiProvider,
    pub paste: bool,
    pub copy: bool,
}

pub async fn run(
    storage: &Storage,
    api: &ApiClient,
    args: RefineArgs,
    json: bool,
) -> Result<()> {
    let settings = storage.load_settings()?;
    let auth = storage.load_auth()?;
    let env = Environment::current();

    let provider = match &args.provider {
        Some(p) => AiProvider::parse(p)?,
        None => settings.ai_provider.clone(),
    };

    let mut notifier = Notifier::new(
        &settings,
        &env,
        !args.no_notify && (args.selection || args.paste),
    );

    let input = if args.selection {
        capture(&settings, args.autoselect, json, &mut notifier).await?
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

    let job = Job {
        input,
        prompt: args.prompt.map_or(PromptChoice::FromText, PromptChoice::Explicit),
        provider,
        paste: args.paste,
        copy: args.copy || (args.selection && settings.copy_result),
    };
    execute(api, &settings, &auth, job, json, &mut notifier).await
}

/// Capture the current selection, reporting failures through the notifier.
pub async fn capture(
    settings: &Settings,
    autoselect: bool,
    json: bool,
    notifier: &mut Notifier,
) -> Result<String> {
    if json {
        emit_json(&CapturingEvent { event: "capturing" });
    }
    let autoselect = autoselect || settings.autoselect;
    let captured = tokio::task::spawn_blocking(move || system::capture_selection(autoselect))
        .await
        .map_err(|e| TypoError::System(e.to_string()))
        .and_then(|r| r)
        .and_then(|text| {
            if text.trim().is_empty() {
                Err(TypoError::EmptySelection)
            } else {
                Ok(text)
            }
        });
    if let Err(err) = &captured {
        notifier.error(err);
    }
    captured
}

/// Rewrite the job input and deliver the result (paste / copy / stdout).
pub async fn execute(
    api: &ApiClient,
    settings: &Settings,
    auth: &AuthData,
    job: Job,
    json: bool,
    notifier: &mut Notifier,
) -> Result<()> {
    let result = execute_inner(api, settings, auth, job, json, notifier).await;
    if let Err(err) = &result {
        notifier.error(err);
    }
    result
}

async fn execute_inner(
    api: &ApiClient,
    settings: &Settings,
    auth: &AuthData,
    job: Job,
    json: bool,
    notifier: &mut Notifier,
) -> Result<()> {
    if job.input.trim().is_empty() {
        return Err(TypoError::EmptySelection);
    }

    let prompt_map = parse_slash_prompts(&settings.slash_prompts);
    let (text, prompt, command) = match job.prompt {
        PromptChoice::Explicit(explicit) => {
            let trimmed = explicit.trim();
            match prompt_map.get(trimmed) {
                Some(mapped) => (job.input, mapped.clone(), Some(trimmed.to_string())),
                None => (job.input, explicit, None),
            }
        }
        PromptChoice::FromText => {
            let resolved = resolve_slash_prompt(&job.input, &settings.default_prompt, &prompt_map);
            (resolved.text, resolved.prompt, resolved.command)
        }
    };

    notifier.processing(command.as_deref());
    if json {
        emit_json(&ProcessingEvent {
            event: "processing",
            input: &text,
            command: command.as_deref(),
            provider: job.provider.as_str(),
        });
    }

    let outcome = ai::refine_text(
        api,
        settings,
        auth,
        &job.provider,
        &text,
        &prompt,
        command.as_deref(),
    )
    .await?;
    let result = outcome.text.clone();

    let mut paste_outcome = None;
    if job.paste {
        let to_paste = result.clone();
        paste_outcome = Some(
            tokio::task::spawn_blocking(move || system::paste_text(&to_paste))
                .await
                .map_err(|e| TypoError::System(e.to_string()))??,
        );
    }

    if job.copy && paste_outcome != Some(PasteOutcome::Copied) {
        let to_copy = result.clone();
        tokio::task::spawn_blocking(move || system::copy_to_clipboard(&to_copy))
            .await
            .map_err(|e| TypoError::System(e.to_string()))??;
    }

    notifier.success(paste_outcome);

    let delivery = match paste_outcome {
        Some(PasteOutcome::Pasted) => "pasted",
        Some(PasteOutcome::Copied) => "copied",
        None if job.copy => "copied",
        None => "stdout",
    };

    if json {
        emit_json(&DoneEvent {
            event: "done",
            result: &result,
            command: command.as_deref(),
            provider: job.provider.as_str(),
            delivery,
        });
    } else {
        println!("{result}");
    }

    if job.provider != AiProvider::Typo && settings.sync_history && auth.is_logged_in() {
        ai::report_direct_completion(
            api,
            auth,
            &job.provider,
            &text,
            &prompt,
            command.as_deref(),
            &outcome,
        )
        .await;
    }

    Ok(())
}
