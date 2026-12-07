use std::collections::{HashMap, HashSet};

use reqwest::Method;
use serde::{Deserialize, Serialize};

use crate::api::ApiClient;
use crate::error::{Result, TypoError};
use crate::output::emit_json;
use crate::storage::{SlashPrompt, Storage};

#[derive(Debug, Deserialize)]
struct DefaultPromptResponse {
    value: Option<String>,
}

#[derive(Debug, Serialize)]
struct SlashPromptPayload<'a> {
    slash_prompt: SlashPromptFields<'a>,
}

#[derive(Debug, Serialize)]
struct SlashPromptFields<'a> {
    key: &'a str,
    value: &'a str,
    aliases: &'a [String],
}

pub fn list(storage: &Storage, plain: bool, json: bool) -> Result<()> {
    let settings = storage.load_settings()?;

    if json {
        emit_json(&settings.slash_prompts);
        return Ok(());
    }

    if plain {
        for p in &settings.slash_prompts {
            let aliases = p.aliases.as_deref().unwrap_or(&[]).join(",");
            let value_single_line = p.value.replace(['\r', '\n'], " ");
            println!("{}\t{}\t{}", p.key, aliases, value_single_line);
        }
        return Ok(());
    }

    if settings.slash_prompts.is_empty() {
        println!("No slash prompts configured.");
        return Ok(());
    }

    for p in &settings.slash_prompts {
        let aliases = p
            .aliases
            .as_deref()
            .filter(|a| !a.is_empty())
            .map(|a| format!(" ({})", a.join(", ")))
            .unwrap_or_default();
        println!("{}{}\n  {}", p.key, aliases, p.value);
    }

    Ok(())
}

pub async fn add(
    storage: &Storage,
    api: &ApiClient,
    key: String,
    value: String,
    aliases: Vec<String>,
    json: bool,
) -> Result<()> {
    let key = normalize_key(&key)?;
    let value = value.trim().to_string();
    if value.is_empty() {
        return Err(TypoError::InvalidInput("Prompt value cannot be empty".into()));
    }
    let aliases = normalize_aliases(aliases)?;

    let mut settings = storage.load_settings()?;
    if settings.slash_prompts.iter().any(|p| p.key == key) {
        return Err(TypoError::InvalidInput(format!(
            "Slash prompt '{key}' already exists"
        )));
    }

    settings.slash_prompts.push(SlashPrompt {
        id: None,
        key: key.clone(),
        aliases: if aliases.is_empty() { None } else { Some(aliases) },
        value,
    });

    persist_slash_prompts(storage, api, &mut settings).await?;

    let created = settings
        .slash_prompts
        .iter()
        .find(|p| p.key == key)
        .cloned();

    if json {
        emit_json(&created);
    } else {
        println!("Added slash prompt {key}");
    }
    Ok(())
}

pub async fn update(
    storage: &Storage,
    api: &ApiClient,
    target: String,
    new_key: Option<String>,
    new_value: Option<String>,
    new_aliases: Option<Vec<String>>,
    json: bool,
) -> Result<()> {
    let mut settings = storage.load_settings()?;
    let idx = find_prompt_index(&settings.slash_prompts, &target).ok_or_else(|| {
        TypoError::InvalidInput(format!("Slash prompt '{target}' not found"))
    })?;

    if let Some(k) = new_key {
        settings.slash_prompts[idx].key = normalize_key(&k)?;
    }
    if let Some(v) = new_value {
        let v = v.trim().to_string();
        if v.is_empty() {
            return Err(TypoError::InvalidInput("Prompt value cannot be empty".into()));
        }
        settings.slash_prompts[idx].value = v;
    }
    if let Some(a) = new_aliases {
        let aliases = normalize_aliases(a)?;
        settings.slash_prompts[idx].aliases = if aliases.is_empty() {
            None
        } else {
            Some(aliases)
        };
    }

    let updated_key = settings.slash_prompts[idx].key.clone();
    persist_slash_prompts(storage, api, &mut settings).await?;

    let updated = settings
        .slash_prompts
        .iter()
        .find(|p| p.key == updated_key)
        .cloned();

    if json {
        emit_json(&updated);
    } else {
        println!("Updated slash prompt {updated_key}");
    }
    Ok(())
}

pub async fn delete(
    storage: &Storage,
    api: &ApiClient,
    target: String,
    json: bool,
) -> Result<()> {
    let mut settings = storage.load_settings()?;
    let idx = find_prompt_index(&settings.slash_prompts, &target).ok_or_else(|| {
        TypoError::InvalidInput(format!("Slash prompt '{target}' not found"))
    })?;

    let removed = settings.slash_prompts.remove(idx);
    persist_slash_prompts(storage, api, &mut settings).await?;

    if json {
        emit_json(&serde_json::json!({ "deleted": removed }));
    } else {
        println!("Deleted slash prompt {}", removed.key);
    }
    Ok(())
}

pub async fn sync(storage: &Storage, api: &ApiClient, json: bool) -> Result<()> {
    let settings = sync_from_server(storage, api).await?;
    if json {
        emit_json(&serde_json::json!({
            "default_prompt": settings.default_prompt,
            "slash_prompts": settings.slash_prompts,
        }));
    } else {
        println!(
            "Synced {} slash prompt(s) and default prompt from server.",
            settings.slash_prompts.len()
        );
    }
    Ok(())
}

pub async fn sync_from_server(
    storage: &Storage,
    api: &ApiClient,
) -> Result<crate::storage::Settings> {
    let auth = storage.load_auth()?;
    let token = auth.token().ok_or(TypoError::Unauthorized)?;

    let mut settings = storage.load_settings()?;

    let server_prompts: Vec<SlashPrompt> = api
        .request_json(Method::GET, "/api/v1/slash_prompts", Some(token), None)
        .await?;
    settings.slash_prompts = server_prompts;

    if let Ok(default_resp) = api
        .request_json::<DefaultPromptResponse>(
            Method::GET,
            "/api/v1/default_prompt",
            Some(token),
            None,
        )
        .await
    {
        if let Some(val) = default_resp.value {
            if !val.is_empty() {
                settings.default_prompt = val;
            }
        }
    }

    storage.save_settings(&settings)?;
    Ok(settings)
}

pub async fn default_prompt(
    storage: &Storage,
    api: &ApiClient,
    value: Option<String>,
    json: bool,
) -> Result<()> {
    let mut settings = storage.load_settings()?;

    if let Some(new_value) = value {
        settings.default_prompt = new_value.clone();
        storage.save_settings(&settings)?;

        let auth = storage.load_auth()?;
        if let Some(token) = auth.token() {
            let body = serde_json::json!({
                "default_prompt": { "value": new_value }
            });
            let _ = api
                .request_raw(Method::PATCH, "/api/v1/default_prompt", Some(token), Some(body))
                .await?;
        }
    }

    if json {
        emit_json(&serde_json::json!({ "default_prompt": settings.default_prompt }));
    } else {
        println!("{}", settings.default_prompt);
    }
    Ok(())
}

pub async fn sync_default_prompt_if_logged_in(
    storage: &Storage,
    api: &ApiClient,
    value: &str,
) -> Result<()> {
    let auth = storage.load_auth()?;
    if let Some(token) = auth.token() {
        let body = serde_json::json!({
            "default_prompt": { "value": value }
        });
        let _ = api
            .request_raw(Method::PATCH, "/api/v1/default_prompt", Some(token), Some(body))
            .await?;
    }
    Ok(())
}

pub async fn persist_slash_prompts(
    storage: &Storage,
    api: &ApiClient,
    settings: &mut crate::storage::Settings,
) -> Result<()> {
    storage.save_settings(settings)?;

    let auth = storage.load_auth()?;
    let Some(token) = auth.token() else {
        return Ok(());
    };

    let server_prompts: Vec<SlashPrompt> = api
        .request_json(Method::GET, "/api/v1/slash_prompts", Some(token), None)
        .await?;

    let server_map: HashMap<String, SlashPrompt> = server_prompts
        .iter()
        .filter_map(|p| p.id.clone().map(|id| (id, p.clone())))
        .collect();

    let new_ids: HashSet<String> = settings
        .slash_prompts
        .iter()
        .filter_map(|p| p.id.clone())
        .collect();

    for server_prompt in &server_prompts {
        if let Some(id) = &server_prompt.id {
            if !new_ids.contains(id) {
                api.delete(&format!("/api/v1/slash_prompts/{id}"), Some(token))
                    .await?;
            }
        }
    }

    let mut synced = Vec::with_capacity(settings.slash_prompts.len());
    for prompt in &settings.slash_prompts {
        let aliases = prompt.aliases.clone().unwrap_or_default();
        let payload = SlashPromptPayload {
            slash_prompt: SlashPromptFields {
                key: &prompt.key,
                value: &prompt.value,
                aliases: &aliases,
            },
        };

        if let Some(id) = &prompt.id {
            if let Some(existing) = server_map.get(id) {
                let existing_aliases = existing.aliases.clone().unwrap_or_default();
                let changed = existing.key != prompt.key
                    || existing.value != prompt.value
                    || existing_aliases != aliases;

                if changed {
                    let updated: SlashPrompt = api
                        .patch_json(&format!("/api/v1/slash_prompts/{id}"), Some(token), &payload)
                        .await?;
                    synced.push(updated);
                } else {
                    synced.push(existing.clone());
                }
                continue;
            }
        }

        let created: SlashPrompt = api
            .post_json("/api/v1/slash_prompts", Some(token), &payload)
            .await?;
        synced.push(created);
    }

    settings.slash_prompts = synced;
    storage.save_settings(settings)?;
    Ok(())
}

fn find_prompt_index(prompts: &[SlashPrompt], target: &str) -> Option<usize> {
    let trimmed = target.trim();
    prompts.iter().position(|p| {
        p.id.as_deref() == Some(trimmed) || p.key == trimmed
    })
}

fn normalize_key(key: &str) -> Result<String> {
    let trimmed = key.trim();
    if trimmed.is_empty() {
        return Err(TypoError::InvalidInput("Prompt key cannot be empty".into()));
    }
    if trimmed.starts_with('/') {
        Ok(trimmed.to_string())
    } else {
        Ok(format!("/{trimmed}"))
    }
}

fn normalize_aliases(aliases: Vec<String>) -> Result<Vec<String>> {
    let mut out = Vec::new();
    for alias in aliases {
        let trimmed = alias.trim();
        if trimmed.is_empty() {
            continue;
        }
        out.push(normalize_key(trimmed)?);
    }
    Ok(out)
}
