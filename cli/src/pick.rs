use std::io::Write;
use std::process::{Command, Stdio};
use std::time::Duration;

use serde::Serialize;

use crate::api::ApiClient;
use crate::cli::PickArgs;
use crate::desktop::Environment;
use crate::error::{Result, TypoError};
use crate::notify::Notifier;
use crate::output::emit_json;
use crate::refine::{self, Job, PromptChoice};
use crate::slash_prompts::parse_slash_prompts;
use crate::storage::{resolve_locale, AiProvider, Settings, SlashPrompt, Storage};
use crate::system;

#[derive(Serialize)]
struct PickingEvent<'a> {
    event: &'static str,
    context: &'a str,
    picker: &'a str,
}

pub async fn run(storage: &Storage, api: &ApiClient, args: PickArgs, json: bool) -> Result<()> {
    let settings = storage.load_settings()?;
    let auth = storage.load_auth()?;
    let env = Environment::current();

    let provider = match &args.provider {
        Some(p) => AiProvider::parse(p)?,
        None => settings.ai_provider.clone(),
    };
    let picker = args.picker.unwrap_or_else(|| settings.picker.clone());
    let mut notifier = Notifier::new(&settings, &env, !args.no_notify);

    let window = {
        let env = env.clone();
        tokio::task::spawn_blocking(move || system::focused_window(&env))
            .await
            .unwrap_or_default()
    };
    let input = refine::capture(&settings, args.autoselect, json, &mut notifier).await?;

    let zh = resolve_locale(&settings.locale, |k| std::env::var(k).ok()).starts_with("zh");
    let context = context_label(window.app.as_deref(), &input, zh);
    if json {
        emit_json(&PickingEvent {
            event: "picking",
            context: &context,
            picker: &picker,
        });
    }

    let lines = prompt_lines(&settings.slash_prompts);
    let picked = {
        let (picker, context) = (picker.clone(), context.clone());
        tokio::task::spawn_blocking(move || run_picker(&picker, &context, &lines))
            .await
            .map_err(|e| TypoError::System(e.to_string()))?
    };
    let picked = match picked {
        Ok(picked) => picked,
        Err(err) => {
            notifier.error(&err);
            return Err(err);
        }
    };
    let Some(prompt) = choice_prompt(&picked, &settings) else {
        return Err(TypoError::Cancelled);
    };

    {
        let env = env.clone();
        tokio::task::spawn_blocking(move || {
            system::refocus(&env, &window);
            std::thread::sleep(Duration::from_millis(150));
        })
        .await
        .map_err(|e| TypoError::System(e.to_string()))?;
    }

    let job = Job {
        input,
        prompt,
        provider,
        paste: true,
        copy: settings.copy_result,
    };
    refine::execute(api, &settings, &auth, job, json, &mut notifier).await
}

/// One dmenu line per slash prompt: "<key>  <instruction>".
pub fn prompt_lines(prompts: &[SlashPrompt]) -> Vec<String> {
    prompts
        .iter()
        .filter(|p| p.key.trim().starts_with('/') && !p.value.trim().is_empty())
        .map(|p| {
            let value = p.value.split_whitespace().collect::<Vec<_>>().join(" ");
            format!("{}  {}", p.key.trim(), value)
        })
        .collect()
}

/// Map the picker's stdout back to a prompt: a known slash key/alias, or the typed text itself.
pub fn choice_prompt(picked: &str, settings: &Settings) -> Option<PromptChoice> {
    let line = picked.lines().next().unwrap_or("").trim();
    if line.is_empty() {
        return None;
    }
    let map = parse_slash_prompts(&settings.slash_prompts);
    let first = line.split_whitespace().next().unwrap_or("");
    if map.contains_key(first) {
        return Some(PromptChoice::Explicit(first.to_string()));
    }
    Some(PromptChoice::Explicit(line.to_string()))
}

pub fn context_label(app: Option<&str>, input: &str, zh: bool) -> String {
    let count = input.trim().lines().count().max(1);
    let lines = match (zh, count) {
        (true, n) => format!("{n} 行"),
        (false, 1) => "1 line".to_string(),
        (false, n) => format!("{n} lines"),
    };
    match app {
        Some(app) if !app.is_empty() => format!("{app} · {lines}"),
        _ => lines,
    }
}

pub fn render_picker_command(picker: &str, context: &str) -> String {
    picker.replace("{prompt}", &shell_quote(context))
}

fn shell_quote(value: &str) -> String {
    format!("'{}'", value.replace('\'', r"'\''"))
}

/// Run a dmenu-style picker: prompts on stdin, chosen line on stdout. Ok(empty) means cancelled.
fn run_picker(picker: &str, context: &str, lines: &[String]) -> Result<String> {
    let command = render_picker_command(picker, context);
    let mut child = Command::new("sh")
        .args(["-c", &command])
        .env("TYPO_PICK_CONTEXT", context)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::inherit())
        .spawn()
        .map_err(|e| TypoError::System(format!("Failed to start picker: {e}")))?;

    if let Some(mut stdin) = child.stdin.take() {
        let _ = stdin.write_all(lines.join("\n").as_bytes());
        let _ = stdin.write_all(b"\n");
    }

    let output = child
        .wait_with_output()
        .map_err(|e| TypoError::System(format!("Picker failed: {e}")))?;

    if output.status.code() == Some(127) {
        return Err(TypoError::Config(format!(
            "Picker command not found: `{picker}`. Install it or run `typo config set picker \"<command>\"`."
        )));
    }
    if !output.status.success() {
        return Ok(String::new());
    }
    Ok(String::from_utf8_lossy(&output.stdout).to_string())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn settings() -> Settings {
        Settings {
            slash_prompts: vec![
                SlashPrompt {
                    id: None,
                    key: "/t".into(),
                    aliases: Some(vec!["/tr".into()]),
                    value: "Translate\nto English".into(),
                },
                SlashPrompt {
                    id: None,
                    key: "/s".into(),
                    aliases: None,
                    value: "Make it shorter".into(),
                },
            ],
            ..Settings::default()
        }
    }

    #[test]
    fn prompt_lines_are_single_line() {
        assert_eq!(
            prompt_lines(&settings().slash_prompts),
            vec!["/t  Translate to English", "/s  Make it shorter"]
        );
    }

    #[test]
    fn choice_maps_lines_aliases_and_typed_text() {
        let s = settings();
        let explicit = |picked: &str| match choice_prompt(picked, &s) {
            Some(PromptChoice::Explicit(p)) => Some(p),
            Some(PromptChoice::FromText) => panic!("unexpected"),
            None => None,
        };
        assert_eq!(explicit("/t  Translate to English\n").as_deref(), Some("/t"));
        assert_eq!(explicit("/tr").as_deref(), Some("/tr"));
        assert_eq!(explicit("make it funny").as_deref(), Some("make it funny"));
        assert_eq!(explicit("/unknown words").as_deref(), Some("/unknown words"));
        assert!(explicit("  \n").is_none());
    }

    #[test]
    fn context_label_counts_lines() {
        assert_eq!(context_label(Some("Firefox"), "a\nb\nc", false), "Firefox · 3 lines");
        assert_eq!(context_label(None, "one", false), "1 line");
        assert_eq!(context_label(Some("Notes"), "a\nb", true), "Notes · 2 行");
    }

    #[test]
    fn picker_command_quotes_context() {
        assert_eq!(
            render_picker_command("typo-gui --pick -p {prompt}", "Bob's app · 2 lines"),
            r"typo-gui --pick -p 'Bob'\''s app · 2 lines'"
        );
        assert_eq!(render_picker_command("fuzzel --dmenu", "x"), "fuzzel --dmenu");
    }

    #[cfg(unix)]
    #[test]
    fn runs_dmenu_style_picker() {
        let lines = vec!["/t  Translate".to_string(), "/s  Shorter".to_string()];
        assert_eq!(run_picker("tail -n 1", "ctx", &lines).unwrap().trim(), "/s  Shorter");
        assert_eq!(run_picker("echo \"$TYPO_PICK_CONTEXT\"", "ctx", &lines).unwrap().trim(), "ctx");
        assert_eq!(run_picker("exit 1", "ctx", &lines).unwrap(), "");
        assert!(matches!(
            run_picker("definitely-not-a-typo-picker", "ctx", &lines),
            Err(TypoError::Config(_))
        ));
    }
}
