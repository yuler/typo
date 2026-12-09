use serde::Serialize;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum TypoError {
    #[error("{0}")]
    InvalidInput(String),

    #[error("Not authenticated. Run `typo auth login` first.")]
    Unauthorized,

    #[error("Upgrade required: {0}")]
    UpgradeRequired(String),

    #[error("Rate limited: {0}")]
    RateLimited(String),

    #[error("Selection capture returned no text")]
    EmptySelection,

    #[error("Configuration error: {0}")]
    Config(String),

    #[error("API error ({status}): {message}")]
    Api { status: u16, message: String },

    #[error("Network error: {0}")]
    Network(#[from] reqwest::Error),

    #[error("I/O error: {0}")]
    Io(#[from] std::io::Error),

    #[error("JSON error: {0}")]
    Json(#[from] serde_json::Error),

    #[error("System error: {0}")]
    System(String),

    #[error("Auth error: {0}")]
    Auth(String),

    #[error("Cancelled")]
    Cancelled,
}

impl TypoError {
    pub fn code(&self) -> &'static str {
        match self {
            TypoError::InvalidInput(_) => "invalid_input",
            TypoError::Unauthorized => "unauthorized",
            TypoError::UpgradeRequired(_) => "upgrade_required",
            TypoError::RateLimited(_) => "rate_limited",
            TypoError::EmptySelection => "empty_selection",
            TypoError::Config(_) => "config_error",
            TypoError::Api { .. } => "api_error",
            TypoError::Network(_) => "network_error",
            TypoError::Io(_) => "io_error",
            TypoError::Json(_) => "json_error",
            TypoError::System(_) => "system_error",
            TypoError::Auth(_) => "auth_error",
            TypoError::Cancelled => "cancelled",
        }
    }

    pub fn exit_code(&self) -> i32 {
        match self {
            TypoError::Unauthorized => 2,
            TypoError::EmptySelection => 3,
            TypoError::InvalidInput(_) | TypoError::Config(_) => 4,
            TypoError::UpgradeRequired(_) => 5,
            TypoError::RateLimited(_) => 6,
            TypoError::Cancelled => 130,
            _ => 1,
        }
    }
}

#[derive(Serialize)]
pub struct ErrorPayload<'a> {
    pub event: &'static str,
    pub code: &'a str,
    pub message: String,
}

pub type Result<T> = std::result::Result<T, TypoError>;
