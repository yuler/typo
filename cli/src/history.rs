use reqwest::Method;
use serde::{Deserialize, Serialize};

use crate::api::ApiClient;
use crate::error::{Result, TypoError};
use crate::output::emit_json;
use crate::storage::Storage;

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct CompletionRecord {
    pub id: String,
    pub input: String,
    pub output: String,
    pub prompt: Option<String>,
    pub prompt_key: String,
    #[serde(default)]
    pub provider: Option<String>,
    #[serde(default)]
    pub model: Option<String>,
    pub duration_ms: Option<i64>,
    pub status: String,
    pub created_at: String,
}

#[derive(Debug, Serialize)]
pub struct CompletionsPage {
    pub completions: Vec<CompletionRecord>,
    pub total_count: Option<u64>,
    pub next_page: Option<u32>,
}

pub async fn list(
    storage: &Storage,
    api: &ApiClient,
    page: Option<u32>,
    json: bool,
) -> Result<()> {
    let auth = storage.load_auth()?;
    let token = auth.token().ok_or(TypoError::Unauthorized)?;

    let path = match page {
        Some(p) => format!("/api/v1/completions?page={p}"),
        None => "/api/v1/completions".to_string(),
    };

    let response = api
        .request_raw(Method::GET, &path, Some(token), None)
        .await?;

    let total_count = response
        .headers()
        .get("X-Total-Count")
        .and_then(|v| v.to_str().ok())
        .and_then(|s| s.parse::<u64>().ok());

    let next_page = response
        .headers()
        .get("Link")
        .and_then(|v| v.to_str().ok())
        .and_then(parse_next_page_from_link);

    let completions: Vec<CompletionRecord> = response.json().await?;

    let result = CompletionsPage {
        completions,
        total_count,
        next_page,
    };

    if json {
        emit_json(&result);
    } else if result.completions.is_empty() {
        println!("No completion history found.");
    } else {
        for item in &result.completions {
            println!(
                "[{}] {} ({}) {}",
                item.id, item.prompt_key, item.status, item.created_at
            );
            println!("  in : {}", single_line_preview(&item.input, 80));
            println!("  out: {}", single_line_preview(&item.output, 80));
        }
        if let Some(next) = result.next_page {
            println!("Next page: --page {next}");
        }
    }

    Ok(())
}

pub async fn delete(
    storage: &Storage,
    api: &ApiClient,
    id: &str,
    json: bool,
) -> Result<()> {
    let auth = storage.load_auth()?;
    let token = auth.token().ok_or(TypoError::Unauthorized)?;

    api.delete(&format!("/api/v1/completions/{id}"), Some(token))
        .await?;

    if json {
        emit_json(&serde_json::json!({ "deleted": id }));
    } else {
        println!("Deleted completion {id}");
    }

    Ok(())
}

pub(crate) fn parse_next_page_from_link(link: &str) -> Option<u32> {
    for part in link.split(',') {
        if !part.contains("rel=\"next\"") {
            continue;
        }
        let start = part.find('<')? + 1;
        let end = part.find('>')?;
        let url = &part[start..end];
        let query = url.split('?').nth(1)?;
        for kv in query.split('&') {
            if let Some(val) = kv.strip_prefix("page=") {
                return val.parse::<u32>().ok();
            }
        }
    }
    None
}

pub(crate) fn single_line_preview(text: &str, max_chars: usize) -> String {
    let cleaned = text.replace(['\r', '\n'], " ");
    let mut chars = cleaned.chars();
    let preview: String = chars.by_ref().take(max_chars).collect();
    if chars.next().is_some() {
        format!("{preview}...")
    } else {
        preview
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_next_page_from_link_header() {
        let link = r#"<https://app.typo.yuler.cc/api/v1/completions?page=3>; rel="next", <https://app.typo.yuler.cc/api/v1/completions?page=10>; rel="last""#;
        assert_eq!(parse_next_page_from_link(link), Some(3));
    }
}
