use clap::ValueEnum;
use reqwest::Method;
use serde::{Deserialize, Serialize};

use crate::api::ApiClient;
use crate::cli::{FlashcardCategory, FlashcardDecision, FlashcardStatus};
use crate::error::{Result, TypoError};
use crate::history::{parse_next_page_from_link, single_line_preview};
use crate::output::emit_json;
use crate::storage::Storage;

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct Flashcard {
    pub id: String,
    pub language: String,
    pub category: String,
    pub front: String,
    pub back: String,
    pub explanation: Option<String>,
    pub widget_snippet: Option<String>,
    pub fingerprint: String,
    pub occurrences_count: u32,
    pub status: String,
    pub reviews_count: u32,
    pub last_reviewed_at: Option<String>,
    #[serde(default)]
    pub source_completion_ids: Vec<String>,
    pub created_at: String,
    pub updated_at: String,
}

#[derive(Debug, Deserialize, Serialize)]
pub struct DeckMeta {
    pub active_count: u64,
    pub mastered_count: u64,
    pub reviewed_today_count: u64,
    pub pending_completions_count: u64,
}

#[derive(Debug, Deserialize, Serialize)]
pub struct Deck {
    pub cards: Vec<Flashcard>,
    pub meta: DeckMeta,
}

#[derive(Debug, Serialize)]
pub struct FlashcardsPage {
    pub flashcards: Vec<Flashcard>,
    pub total_count: Option<u64>,
    pub next_page: Option<u32>,
}

#[derive(Debug, Default)]
pub struct ListFilters {
    pub status: Option<FlashcardStatus>,
    pub category: Option<FlashcardCategory>,
    pub language: Option<String>,
    pub page: Option<u32>,
}

pub async fn daily(
    storage: &Storage,
    api: &ApiClient,
    language: Option<&str>,
    limit: Option<u32>,
    json: bool,
) -> Result<()> {
    let token = auth_token(storage)?;
    let limit = limit.map(|l| l.to_string());
    let query = query_string(&[("language", language), ("limit", limit.as_deref())]);

    let deck: Deck = api
        .request_json(Method::GET, &format!("/api/v1/flashcards/daily{query}"), Some(&token), None)
        .await?;

    if json {
        emit_json(&deck);
        return Ok(());
    }

    if deck.cards.is_empty() {
        if deck.meta.pending_completions_count > 0 {
            println!(
                "No cards yet. {} records will be turned into cards tonight.",
                deck.meta.pending_completions_count
            );
        } else {
            println!("No cards to review today.");
        }
    }
    for card in &deck.cards {
        print_card(card);
    }
    println!(
        "Active: {} · Mastered: {} · Reviewed today: {}",
        deck.meta.active_count, deck.meta.mastered_count, deck.meta.reviewed_today_count
    );
    Ok(())
}

pub async fn list(storage: &Storage, api: &ApiClient, filters: ListFilters, json: bool) -> Result<()> {
    let token = auth_token(storage)?;
    let status = filters.status.map(value_name);
    let category = filters.category.map(value_name);
    let page = filters.page.map(|p| p.to_string());
    let query = query_string(&[
        ("status", status.as_deref()),
        ("category", category.as_deref()),
        ("language", filters.language.as_deref()),
        ("page", page.as_deref()),
    ]);

    let response = api
        .request_raw(Method::GET, &format!("/api/v1/flashcards{query}"), Some(&token), None)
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

    let result = FlashcardsPage {
        flashcards: response.json().await?,
        total_count,
        next_page,
    };

    if json {
        emit_json(&result);
    } else if result.flashcards.is_empty() {
        println!("No flashcards found.");
    } else {
        for card in &result.flashcards {
            print_card(card);
        }
        if let Some(next) = result.next_page {
            println!("Next page: --page {next}");
        }
    }
    Ok(())
}

pub async fn show(storage: &Storage, api: &ApiClient, id: &str, json: bool) -> Result<()> {
    let token = auth_token(storage)?;
    let card: Flashcard = api
        .request_json(Method::GET, &card_path(id, ""), Some(&token), None)
        .await?;

    if json {
        emit_json(&card);
    } else {
        print_card(&card);
    }
    Ok(())
}

pub async fn review(
    storage: &Storage,
    api: &ApiClient,
    id: &str,
    decision: FlashcardDecision,
    json: bool,
) -> Result<()> {
    let token = auth_token(storage)?;
    let body = serde_json::json!({ "decision": value_name(decision) });
    let card: Flashcard = api
        .post_json(&card_path(id, "/review"), Some(&token), &body)
        .await?;

    if json {
        emit_json(&card);
    } else {
        println!("Flashcard {} is now {}", card.id, card.status);
    }
    Ok(())
}

pub async fn delete(storage: &Storage, api: &ApiClient, id: &str, json: bool) -> Result<()> {
    let token = auth_token(storage)?;
    api.delete(&card_path(id, ""), Some(&token)).await?;

    if json {
        emit_json(&serde_json::json!({ "deleted": id }));
    } else {
        println!("Deleted flashcard {id}");
    }
    Ok(())
}

fn auth_token(storage: &Storage) -> Result<String> {
    let auth = storage.load_auth()?;
    auth.token().map(str::to_string).ok_or(TypoError::Unauthorized)
}

fn print_card(card: &Flashcard) {
    println!("[{}] {} · {} · {}", card.id, card.language, card.category, card.status);
    println!("  front: {}", single_line_preview(&card.front, 80));
    println!("  back : {}", single_line_preview(&card.back, 80));
    if let Some(explanation) = card.explanation.as_deref().filter(|e| !e.is_empty()) {
        println!("  why  : {}", single_line_preview(explanation, 80));
    }
}

fn card_path(id: &str, suffix: &str) -> String {
    format!("/api/v1/flashcards/{}{suffix}", encode(id))
}

fn value_name<T: ValueEnum>(value: T) -> String {
    value
        .to_possible_value()
        .map(|v| v.get_name().to_string())
        .unwrap_or_default()
}

fn query_string(params: &[(&str, Option<&str>)]) -> String {
    let pairs: Vec<String> = params
        .iter()
        .filter_map(|(key, value)| {
            let value = (*value)?.trim();
            (!value.is_empty()).then(|| format!("{key}={}", encode(value)))
        })
        .collect();

    if pairs.is_empty() {
        String::new()
    } else {
        format!("?{}", pairs.join("&"))
    }
}

/// Percent-encodes everything except RFC 3986 unreserved characters.
fn encode(value: &str) -> String {
    value
        .bytes()
        .map(|b| match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => (b as char).to_string(),
            _ => format!("%{b:02X}"),
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn builds_query_string_from_present_params() {
        assert_eq!(query_string(&[("language", None), ("limit", None)]), "");
        assert_eq!(
            query_string(&[("status", Some("active")), ("language", Some(" ja ")), ("page", None)]),
            "?status=active&language=ja"
        );
        assert_eq!(query_string(&[("language", Some("a&b=c"))]), "?language=a%26b%3Dc");
    }

    #[test]
    fn encodes_card_path_segments() {
        assert_eq!(card_path("0195-ab", "/review"), "/api/v1/flashcards/0195-ab/review");
        assert_eq!(card_path("../x", ""), "/api/v1/flashcards/..%2Fx");
    }

    #[test]
    fn value_names_match_server_values() {
        assert_eq!(value_name(FlashcardDecision::Master), "master");
        assert_eq!(value_name(FlashcardStatus::Dismissed), "dismissed");
        assert_eq!(value_name(FlashcardCategory::Vocabulary), "vocabulary");
    }

    #[test]
    fn parses_daily_deck() {
        let raw = r#"{"cards":[{"id":"1","language":"ja","category":"grammar","front":"行きて","back":"行って","explanation":null,"widget_snippet":null,"fingerprint":"grammar:te_form","occurrences_count":2,"status":"active","reviews_count":0,"last_reviewed_at":null,"source_completion_ids":["c1"],"created_at":"t","updated_at":"t"}],"meta":{"active_count":1,"mastered_count":0,"reviewed_today_count":0,"pending_completions_count":3}}"#;
        let deck: Deck = serde_json::from_str(raw).unwrap();
        assert_eq!(deck.cards[0].language, "ja");
        assert_eq!(deck.meta.pending_completions_count, 3);
    }
}
