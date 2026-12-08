use reqwest::{Client, Method, Response, StatusCode};
use serde::de::DeserializeOwned;
use serde::Serialize;

use crate::error::{Result, TypoError};

pub const DEFAULT_API_BASE_URL: &str = "https://app.typo.yuler.cc";

#[derive(Clone)]
pub struct ApiClient {
    base_url: String,
    http: Client,
    user_agent: String,
}

impl ApiClient {
    pub fn new() -> Result<Self> {
        let base_url = std::env::var("TYPO_API_BASE_URL")
            .ok()
            .filter(|s| !s.trim().is_empty())
            .unwrap_or_else(|| DEFAULT_API_BASE_URL.to_string())
            .trim_end_matches('/')
            .to_string();

        let user_agent = build_user_agent();
        let http = Client::builder().build()?;

        Ok(Self {
            base_url,
            http,
            user_agent,
        })
    }

    pub fn http(&self) -> &Client {
        &self.http
    }

    pub async fn request_raw(
        &self,
        method: Method,
        path: &str,
        token: Option<&str>,
        body: Option<serde_json::Value>,
    ) -> Result<Response> {
        let url = format!("{}{}", self.base_url, path);
        let mut req = self
            .http
            .request(method, &url)
            .header("Content-Type", "application/json")
            .header("User-Agent", &self.user_agent);

        if let Some(tok) = token.filter(|t| !t.trim().is_empty()) {
            req = req.header("Authorization", format!("Bearer {tok}"));
        }

        if let Some(json_body) = body {
            req = req.json(&json_body);
        }

        let response = req.send().await?;
        check_response_status(response).await
    }

    pub async fn request_json<T: DeserializeOwned>(
        &self,
        method: Method,
        path: &str,
        token: Option<&str>,
        body: Option<serde_json::Value>,
    ) -> Result<T> {
        let response = self.request_raw(method, path, token, body).await?;
        let data = response.json::<T>().await?;
        Ok(data)
    }

    pub async fn post_json<B: Serialize, T: DeserializeOwned>(
        &self,
        path: &str,
        token: Option<&str>,
        body: &B,
    ) -> Result<T> {
        let value = serde_json::to_value(body)?;
        self.request_json(Method::POST, path, token, Some(value))
            .await
    }

    pub async fn patch_json<B: Serialize, T: DeserializeOwned>(
        &self,
        path: &str,
        token: Option<&str>,
        body: &B,
    ) -> Result<T> {
        let value = serde_json::to_value(body)?;
        self.request_json(Method::PATCH, path, token, Some(value))
            .await
    }

    pub async fn delete(&self, path: &str, token: Option<&str>) -> Result<()> {
        let _ = self
            .request_raw(Method::DELETE, path, token, None)
            .await?;
        Ok(())
    }
}

async fn check_response_status(response: Response) -> Result<Response> {
    let status = response.status();
    if status.is_success() {
        return Ok(response);
    }

    let message = extract_error_message(response, status).await;

    match status {
        StatusCode::UNAUTHORIZED => Err(TypoError::Unauthorized),
        StatusCode::UPGRADE_REQUIRED => Err(TypoError::UpgradeRequired(message)),
        StatusCode::TOO_MANY_REQUESTS => Err(TypoError::RateLimited(message)),
        _ => Err(TypoError::Api {
            status: status.as_u16(),
            message,
        }),
    }
}

async fn extract_error_message(response: Response, status: StatusCode) -> String {
    let text = response.text().await.unwrap_or_default();
    if let Ok(json) = serde_json::from_str::<serde_json::Value>(&text) {
        if let Some(msg) = json.get("error").and_then(|v| v.as_str()) {
            return msg.to_string();
        }
        if let Some(msg) = json.get("message").and_then(|v| v.as_str()) {
            return msg.to_string();
        }
    }
    if !text.trim().is_empty() {
        text
    } else {
        format!("HTTP error! status: {}", status.as_u16())
    }
}

fn build_user_agent() -> String {
    let platform = match std::env::consts::OS {
        "macos" => "macOS",
        "windows" => "Windows",
        "linux" => "Linux",
        other => other,
    };
    let host = hostname::get()
        .ok()
        .map(|h| {
            let sanitized: String = h
                .to_string_lossy()
                .chars()
                .filter(|c| c.is_ascii() && !c.is_control() && *c != '(' && *c != ')')
                .collect();
            if sanitized.is_empty() {
                "Unknown".to_string()
            } else {
                sanitized
            }
        })
        .unwrap_or_else(|| "Unknown".to_string());

    format!(
        "Typo CLI/{} ({}; {})",
        env!("CARGO_PKG_VERSION"),
        platform,
        host
    )
}
