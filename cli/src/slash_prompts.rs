use std::collections::HashMap;

use crate::storage::SlashPrompt;

pub type SlashPromptMap = HashMap<String, String>;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ResolvedSlashPrompt {
    pub text: String,
    pub prompt: String,
    pub command: Option<String>,
}

/// Parses slash prompts into a lookup map keyed by command (including aliases).
pub fn parse_slash_prompts(slash_prompts: &[SlashPrompt]) -> SlashPromptMap {
    let mut map = HashMap::new();

    for item in slash_prompts {
        let key = item.key.trim();
        let value = item.value.trim();
        if !key.starts_with('/') || value.is_empty() {
            continue;
        }

        map.insert(key.to_string(), value.to_string());
        if let Some(aliases) = &item.aliases {
            for alias in aliases {
                let trimmed = alias.trim();
                if trimmed.starts_with('/') {
                    map.insert(trimmed.to_string(), value.to_string());
                }
            }
        }
    }

    map
}

/// Resolves slash prompts from the input text (leading or trailing line only).
pub fn resolve_slash_prompt(
    text: &str,
    default_prompt: &str,
    slash_prompts: &SlashPromptMap,
) -> ResolvedSlashPrompt {
    let trimmed_text = text.trim();
    if trimmed_text.is_empty() {
        return ResolvedSlashPrompt {
            text: text.to_string(),
            prompt: default_prompt.to_string(),
            command: None,
        };
    }

    let lines: Vec<&str> = trimmed_text.split('\n').map(|l| l.trim_end_matches('\r')).collect();
    let first_line = lines.first().map(|s| s.trim()).unwrap_or("");
    let last_line = lines.last().map(|s| s.trim()).unwrap_or("");

    let mut sorted_keys: Vec<&String> = slash_prompts.keys().collect();
    sorted_keys.sort_by(|a, b| b.len().cmp(&a.len()).then_with(|| a.cmp(b)));

    for key in sorted_keys {
        let Some(def) = slash_prompts.get(key).map(|v| v.trim()).filter(|v| !v.is_empty()) else {
            continue;
        };

        let matches = |line: &str| {
            line == key.as_str()
                || (line.starts_with(key.as_str())
                    && line[key.len()..].starts_with(' '))
        };

        let (command_line, content_lines): (&str, Vec<&str>) = if matches(first_line) {
            (first_line, lines[1..].to_vec())
        } else if matches(last_line) {
            (last_line, lines[..lines.len() - 1].to_vec())
        } else {
            let needle = format!(" {key}");
            if let Some(idx) = last_line.rfind(&needle) {
                let potential_command = &last_line[idx + 1..];
                if !matches(potential_command) {
                    continue;
                }
                let prefix = &last_line[..idx];
                let mut content = lines[..lines.len() - 1].to_vec();
                content.push(prefix);
                (potential_command, content)
            } else {
                continue;
            }
        };

        let args = command_line[key.len()..].trim();
        let content = content_lines.join("\n").trim().to_string();

        let final_text = if !args.is_empty() {
            if content.is_empty() {
                args.to_string()
            } else {
                format!("{args}\n{content}").trim().to_string()
            }
        } else {
            content
        };

        return ResolvedSlashPrompt {
            text: final_text,
            prompt: def.to_string(),
            command: Some(key.clone()),
        };
    }

    ResolvedSlashPrompt {
        text: text.to_string(),
        prompt: default_prompt.to_string(),
        command: None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample_map() -> SlashPromptMap {
        parse_slash_prompts(&[
            SlashPrompt {
                id: None,
                key: "/fix".into(),
                aliases: Some(vec!["/f".into()]),
                value: "Fix grammar".into(),
            },
            SlashPrompt {
                id: None,
                key: "/fix-pro".into(),
                aliases: None,
                value: "Fix grammar professionally".into(),
            },
        ])
    }

    #[test]
    fn resolves_leading_line_and_args() {
        let res = resolve_slash_prompt("/fix hello world\nsecond line", "default", &sample_map());
        assert_eq!(res.command.as_deref(), Some("/fix"));
        assert_eq!(res.prompt, "Fix grammar");
        assert_eq!(res.text, "hello world\nsecond line");
    }

    #[test]
    fn resolves_longest_key_first() {
        let res = resolve_slash_prompt("/fix-pro test", "default", &sample_map());
        assert_eq!(res.command.as_deref(), Some("/fix-pro"));
        assert_eq!(res.prompt, "Fix grammar professionally");
        assert_eq!(res.text, "test");
    }

    #[test]
    fn resolves_trailing_inline_command() {
        let res = resolve_slash_prompt("please polish this /f", "default", &sample_map());
        assert_eq!(res.command.as_deref(), Some("/f"));
        assert_eq!(res.prompt, "Fix grammar");
        assert_eq!(res.text, "please polish this");
    }

    #[test]
    fn falls_back_to_default_prompt() {
        let res = resolve_slash_prompt("plain text", "default", &sample_map());
        assert_eq!(res.command, None);
        assert_eq!(res.prompt, "default");
        assert_eq!(res.text, "plain text");
    }
}
