use std::time::{Duration, Instant};

use reqwest::Method;
use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::api::ApiClient;
use crate::error::{Result, TypoError};
use crate::output::emit_json;
use crate::storage::{AiProvider, AuthData, Settings};

const DEEPSEEK_API_URL: &str = "https://api.deepseek.com/v1/chat/completions";
const DEFAULT_DEEPSEEK_MODEL: &str = "deepseek-chat";
const BAILIAN_API_URL: &str = "https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions";
const DEFAULT_BAILIAN_MODEL: &str = "qwen-plus";
const DEFAULT_OLLAMA_HOST: &str = "http://localhost:11434";
const SYNC_RECORD_TIMEOUT: Duration = Duration::from_secs(3);

#[derive(Debug, Clone)]
pub struct RefineOutcome {
    pub text: String,
    pub model: Option<String>,
    pub duration_ms: i64,
    pub tokens: Option<Value>,
}

#[derive(Debug, Deserialize)]
struct TypoCompletionResponse {
    result: String,
}

#[derive(Debug, Deserialize)]
struct OpenAiChatResponse {
    choices: Vec<OpenAiChoice>,
    #[serde(default)]
    model: Option<String>,
    #[serde(default)]
    usage: Option<Value>,
}

#[derive(Debug, Deserialize)]
struct OpenAiChoice {
    message: OpenAiMessage,
}

#[derive(Debug, Deserialize)]
struct OpenAiMessage {
    content: String,
}

#[derive(Debug, Deserialize)]
struct OllamaChatResponse {
    message: OllamaMessage,
    #[serde(default)]
    prompt_eval_count: Option<u64>,
    #[serde(default)]
    eval_count: Option<u64>,
}

#[derive(Debug, Deserialize)]
struct OllamaMessage {
    content: String,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct OllamaModel {
    pub name: String,
    #[serde(default)]
    pub details: Option<OllamaModelDetails>,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct OllamaModelDetails {
    #[serde(default)]
    pub parameter_size: Option<String>,
}

#[derive(Debug, Deserialize)]
struct OllamaTagsResponse {
    #[serde(default)]
    models: Vec<OllamaModel>,
}

pub async fn refine_text(
    api: &ApiClient,
    settings: &Settings,
    auth: &AuthData,
    provider: &AiProvider,
    text: &str,
    prompt: &str,
    command: Option<&str>,
) -> Result<RefineOutcome> {
    let started = Instant::now();
    let mut outcome = match provider {
        AiProvider::Typo => typo_process(api, auth, text, prompt, command).await?,
        AiProvider::Deepseek => deepseek_process(api, settings, auth, text, prompt).await?,
        AiProvider::Bailian => bailian_process(api, settings, auth, text, prompt).await?,
        AiProvider::Ollama => ollama_process(api, settings, text, prompt).await?,
        AiProvider::Custom => custom_process(api, settings, auth, text, prompt).await?,
    };
    outcome.duration_ms = started.elapsed().as_millis().min(i64::MAX as u128) as i64;
    Ok(outcome)
}

/// Best-effort sync of a completed direct-provider refinement to Typo Cloud.
/// Never fails or blocks the user's refine result.
pub async fn report_direct_completion(
    api: &ApiClient,
    auth: &AuthData,
    provider: &AiProvider,
    input: &str,
    prompt: &str,
    command: Option<&str>,
    outcome: &RefineOutcome,
) {
    if *provider == AiProvider::Typo {
        return;
    }
    let Some(token) = auth.token() else {
        return;
    };

    let mut body = serde_json::json!({
        "input": input,
        "output": outcome.text,
        "prompt": prompt,
        "prompt_key": command.unwrap_or("/default"),
        "provider": provider.as_str(),
        "duration_ms": outcome.duration_ms,
        "status": "success",
    });

    if let Some(obj) = body.as_object_mut() {
        if let Some(model) = &outcome.model {
            obj.insert("model".to_string(), Value::String(model.clone()));
        }
        if let Some(tokens) = &outcome.tokens {
            obj.insert("tokens".to_string(), tokens.clone());
        }
    }

    let _ = tokio::time::timeout(
        SYNC_RECORD_TIMEOUT,
        api.request_raw(
            Method::POST,
            "/api/v1/completions/records",
            Some(token),
            Some(body),
        ),
    )
    .await;
}

async fn typo_process(
    api: &ApiClient,
    auth: &AuthData,
    text: &str,
    prompt: &str,
    command: Option<&str>,
) -> Result<RefineOutcome> {
    let prompt_key = command.unwrap_or("/default");
    let body = serde_json::json!({
        "text": text,
        "prompt": prompt,
        "prompt_key": prompt_key,
    });

    let resp: TypoCompletionResponse = api
        .post_json("/api/v1/completions", auth.token(), &body)
        .await?;

    Ok(RefineOutcome {
        text: resp.result,
        model: None,
        duration_ms: 0,
        tokens: None,
    })
}

async fn deepseek_process(
    api: &ApiClient,
    settings: &Settings,
    auth: &AuthData,
    text: &str,
    prompt: &str,
) -> Result<RefineOutcome> {
    let api_key = auth.deepseek_api_key.trim();
    if api_key.is_empty() {
        return Err(TypoError::Config(
            "deepseek_api_key is not configured. Run `typo config set deepseek_api_key <key>`."
                .into(),
        ));
    }

    let model = non_empty_or(&settings.deepseek_model, DEFAULT_DEEPSEEK_MODEL);
    openai_compatible_process(
        api,
        DEEPSEEK_API_URL,
        Some(api_key),
        model,
        text,
        prompt,
        "DeepSeek",
    )
    .await
}

async fn bailian_process(
    api: &ApiClient,
    settings: &Settings,
    auth: &AuthData,
    text: &str,
    prompt: &str,
) -> Result<RefineOutcome> {
    let api_key = auth.bailian_api_key.trim();
    if api_key.is_empty() {
        return Err(TypoError::Config(
            "bailian_api_key is not configured. Run `typo config set bailian_api_key <key>`.".into(),
        ));
    }

    let model = non_empty_or(&settings.bailian_model, DEFAULT_BAILIAN_MODEL);
    openai_compatible_process(
        api,
        BAILIAN_API_URL,
        Some(api_key),
        model,
        text,
        prompt,
        "Alibaba Bailian",
    )
    .await
}

async fn custom_process(
    api: &ApiClient,
    settings: &Settings,
    auth: &AuthData,
    text: &str,
    prompt: &str,
) -> Result<RefineOutcome> {
    let base_url = settings.custom_base_url.trim();
    if base_url.is_empty() {
        return Err(TypoError::Config(
            "custom_base_url is not configured. Run `typo config set custom_base_url <url>`.".into(),
        ));
    }
    let model = settings.custom_model.trim();
    if model.is_empty() {
        return Err(TypoError::Config(
            "custom_model is not configured. Run `typo config set custom_model <model>`.".into(),
        ));
    }

    let url = normalize_chat_completions_url(base_url);
    let api_key = auth.custom_api_key.trim();
    let auth_key = if api_key.is_empty() {
        None
    } else {
        Some(api_key)
    };

    openai_compatible_process(api, &url, auth_key, model, text, prompt, "Custom provider").await
}

async fn openai_compatible_process(
    api: &ApiClient,
    url: &str,
    api_key: Option<&str>,
    model: &str,
    text: &str,
    prompt: &str,
    label: &str,
) -> Result<RefineOutcome> {
    let body = serde_json::json!({
        "model": model,
        "messages": [
            { "role": "system", "content": prompt },
            { "role": "user", "content": text }
        ]
    });

    let mut req = api
        .http()
        .post(url)
        .header("Content-Type", "application/json")
        .json(&body);

    if let Some(key) = api_key {
        req = req.header("Authorization", format!("Bearer {key}"));
    }

    let response = req.send().await?;
    let status = response.status();
    if !status.is_success() {
        let message = response.text().await.unwrap_or_default();
        return Err(TypoError::Api {
            status: status.as_u16(),
            message,
        });
    }

    let parsed: OpenAiChatResponse = response.json().await?;
    let content = parsed
        .choices
        .into_iter()
        .next()
        .map(|c| c.message.content)
        .ok_or_else(|| TypoError::Api {
            status: 200,
            message: format!("{label} returned empty choices"),
        })?;

    Ok(RefineOutcome {
        text: content,
        model: parsed.model.or_else(|| Some(model.to_string())),
        duration_ms: 0,
        tokens: parsed.usage,
    })
}

async fn ollama_process(
    api: &ApiClient,
    settings: &Settings,
    text: &str,
    prompt: &str,
) -> Result<RefineOutcome> {
    let model = settings.ollama_model.trim();
    if model.is_empty() {
        return Err(TypoError::Config(
            "ollama_model is not configured. Run `typo config set ollama_model <model>`.".into(),
        ));
    }

    let url = format!("{}/api/chat", ollama_host());
    let body = serde_json::json!({
        "model": model,
        "stream": false,
        "messages": [
            { "role": "system", "content": prompt },
            { "role": "user", "content": text }
        ]
    });

    let response = api.http().post(&url).json(&body).send().await?;
    let status = response.status();
    if !status.is_success() {
        let message = response.text().await.unwrap_or_default();
        return Err(TypoError::Api {
            status: status.as_u16(),
            message,
        });
    }

    let parsed: OllamaChatResponse = response.json().await?;
    let tokens = match (parsed.prompt_eval_count, parsed.eval_count) {
        (Some(prompt_tokens), Some(completion_tokens)) => Some(serde_json::json!({
            "prompt_tokens": prompt_tokens,
            "completion_tokens": completion_tokens,
            "total_tokens": prompt_tokens + completion_tokens,
        })),
        (None, Some(completion_tokens)) => Some(serde_json::json!({
            "completion_tokens": completion_tokens,
        })),
        _ => None,
    };

    Ok(RefineOutcome {
        text: parsed.message.content,
        model: Some(model.to_string()),
        duration_ms: 0,
        tokens,
    })
}

pub async fn ollama_status(api: &ApiClient, json: bool) -> Result<()> {
    let host = ollama_host();
    let available = api
        .http()
        .get(&host)
        .send()
        .await
        .map(|r| r.status().is_success())
        .unwrap_or(false);

    if json {
        emit_json(&serde_json::json!({
            "available": available,
            "host": host,
        }));
    } else if available {
        println!("Ollama is running at {host}");
    } else {
        println!("Ollama is not reachable at {host}");
    }
    Ok(())
}

pub async fn ollama_models(api: &ApiClient, json: bool) -> Result<()> {
    let url = format!("{}/api/tags", ollama_host());
    let models = match api.http().get(&url).send().await {
        Ok(resp) if resp.status().is_success() => resp
            .json::<OllamaTagsResponse>()
            .await
            .map(|r| r.models)
            .unwrap_or_default(),
        _ => Vec::new(),
    };

    if json {
        emit_json(&models);
    } else if models.is_empty() {
        println!("No Ollama models found.");
    } else {
        for m in models {
            let size = m
                .details
                .and_then(|d| d.parameter_size)
                .map(|s| format!(" ({s})"))
                .unwrap_or_default();
            println!("{}{}", m.name, size);
        }
    }
    Ok(())
}

fn ollama_host() -> String {
    std::env::var("OLLAMA_HOST")
        .ok()
        .filter(|s| !s.trim().is_empty())
        .unwrap_or_else(|| DEFAULT_OLLAMA_HOST.to_string())
        .trim_end_matches('/')
        .to_string()
}

fn non_empty_or<'a>(value: &'a str, fallback: &'a str) -> &'a str {
    let trimmed = value.trim();
    if trimmed.is_empty() {
        fallback
    } else {
        trimmed
    }
}

pub fn normalize_chat_completions_url(base_url: &str) -> String {
    let trimmed = base_url.trim().trim_end_matches('/');
    if trimmed.ends_with("/chat/completions") {
        trimmed.to_string()
    } else {
        format!("{trimmed}/chat/completions")
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normalizes_custom_chat_completions_url() {
        assert_eq!(
            normalize_chat_completions_url("https://api.openai.com/v1"),
            "https://api.openai.com/v1/chat/completions"
        );
        assert_eq!(
            normalize_chat_completions_url("https://api.openai.com/v1/"),
            "https://api.openai.com/v1/chat/completions"
        );
        assert_eq!(
            normalize_chat_completions_url("https://example.com/v1/chat/completions"),
            "https://example.com/v1/chat/completions"
        );
    }

    #[test]
    fn non_empty_or_uses_fallback() {
        assert_eq!(non_empty_or("", "deepseek-chat"), "deepseek-chat");
        assert_eq!(non_empty_or("   ", "qwen-plus"), "qwen-plus");
        assert_eq!(non_empty_or(" qwen-turbo ", "qwen-plus"), "qwen-turbo");
    }
}
