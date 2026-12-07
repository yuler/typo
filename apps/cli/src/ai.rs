use serde::{Deserialize, Serialize};

use crate::api::ApiClient;
use crate::error::{Result, TypoError};
use crate::output::emit_json;
use crate::storage::{AiProvider, AuthData, Settings};

const DEEPSEEK_API_URL: &str = "https://api.deepseek.com/v1/chat/completions";
const DEFAULT_OLLAMA_HOST: &str = "http://localhost:11434";

#[derive(Debug, Deserialize)]
struct TypoCompletionResponse {
    result: String,
}

#[derive(Debug, Deserialize)]
struct OpenAiChatResponse {
    choices: Vec<OpenAiChoice>,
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
) -> Result<String> {
    match provider {
        AiProvider::Typo => typo_process(api, auth, text, prompt, command).await,
        AiProvider::Deepseek => deepseek_process(api, settings, text, prompt).await,
        AiProvider::Ollama => ollama_process(api, settings, text, prompt).await,
    }
}

async fn typo_process(
    api: &ApiClient,
    auth: &AuthData,
    text: &str,
    prompt: &str,
    command: Option<&str>,
) -> Result<String> {
    let prompt_key = command.unwrap_or("/default");
    let body = serde_json::json!({
        "text": text,
        "prompt": prompt,
        "prompt_key": prompt_key,
    });

    let resp: TypoCompletionResponse = api
        .post_json("/api/v1/completions", auth.token(), &body)
        .await?;

    Ok(resp.result)
}

async fn deepseek_process(
    api: &ApiClient,
    settings: &Settings,
    text: &str,
    prompt: &str,
) -> Result<String> {
    let api_key = settings.deepseek_api_key.trim();
    if api_key.is_empty() {
        return Err(TypoError::Config(
            "deepseek_api_key is not configured. Run `typo config set deepseek_api_key <key>`."
                .into(),
        ));
    }

    let body = serde_json::json!({
        "model": "deepseek-chat",
        "messages": [
            { "role": "system", "content": prompt },
            { "role": "user", "content": text }
        ]
    });

    let response = api
        .http()
        .post(DEEPSEEK_API_URL)
        .header("Authorization", format!("Bearer {api_key}"))
        .header("Content-Type", "application/json")
        .json(&body)
        .send()
        .await?;

    let status = response.status();
    if !status.is_success() {
        let message = response.text().await.unwrap_or_default();
        return Err(TypoError::Api {
            status: status.as_u16(),
            message,
        });
    }

    let parsed: OpenAiChatResponse = response.json().await?;
    parsed
        .choices
        .into_iter()
        .next()
        .map(|c| c.message.content)
        .ok_or_else(|| TypoError::Api {
            status: 200,
            message: "DeepSeek returned empty choices".into(),
        })
}

async fn ollama_process(
    api: &ApiClient,
    settings: &Settings,
    text: &str,
    prompt: &str,
) -> Result<String> {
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
    Ok(parsed.message.content)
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
