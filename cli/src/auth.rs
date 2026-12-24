use std::process::Command;
use std::time::{Duration, Instant};

use reqwest::Method;
use serde::{Deserialize, Serialize};

use crate::api::ApiClient;
use crate::error::{Result, TypoError};
use crate::output::emit_json;
use crate::prompts;
use crate::storage::{AuthData, Storage};

#[derive(Debug, Deserialize)]
struct DeviceCodeResponse {
    device_code: String,
    user_code: String,
    verification_uri: String,
    interval: u64,
    expires_in: u64,
}

#[derive(Debug, Deserialize)]
struct DeviceTokenResponse {
    access_token: String,
    identity: Identity,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct Identity {
    #[serde(default)]
    pub name: String,
    #[serde(default)]
    pub email: String,
    #[serde(default)]
    pub avatar_url: Option<String>,
}

#[derive(Serialize)]
struct CodeEvent<'a> {
    event: &'static str,
    verification_uri: &'a str,
    user_code: &'a str,
    expires_in: u64,
}

#[derive(Serialize)]
struct AuthenticatedEvent<'a> {
    event: &'static str,
    email: &'a str,
    name: &'a str,
    #[serde(skip_serializing_if = "Option::is_none")]
    avatar_url: Option<&'a str>,
}

#[derive(Serialize)]
struct AuthStatusOutput {
    logged_in: bool,
    #[serde(skip_serializing_if = "Option::is_none")]
    email: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    name: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    avatar_url: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    verified: Option<bool>,
}

pub async fn login(storage: &Storage, api: &ApiClient, no_open: bool, json: bool) -> Result<()> {
    let data: DeviceCodeResponse = api
        .request_json(Method::POST, "/api/v1/device/authorization", None, None)
        .await?;

    if json {
        emit_json(&CodeEvent {
            event: "code",
            verification_uri: &data.verification_uri,
            user_code: &data.user_code,
            expires_in: data.expires_in,
        });
    } else {
        println!("Open this URL in your browser to sign in:");
        println!("  {}", data.verification_uri);
        println!("Enter code: {}", data.user_code);
    }

    if !no_open {
        open_browser(&data.verification_uri);
    }

    let deadline = Instant::now() + Duration::from_secs(data.expires_in);
    let mut interval = Duration::from_secs(data.interval.max(1));

    loop {
        if Instant::now() >= deadline {
            return Err(TypoError::Auth("Device authorization timed out".into()));
        }

        let remaining = deadline.saturating_duration_since(Instant::now());
        tokio::time::sleep(interval.min(remaining)).await;

        if Instant::now() >= deadline {
            return Err(TypoError::Auth("Device authorization timed out".into()));
        }

        let body = serde_json::json!({ "device_code": data.device_code });
        match api
            .request_json::<DeviceTokenResponse>(Method::POST, "/api/v1/device/token", None, Some(body))
            .await
        {
            Ok(token_resp) => {
                let existing = storage.load_auth()?;
                let auth = AuthData {
                    access_token: token_resp.access_token,
                    email: token_resp.identity.email.clone(),
                    deepseek_api_key: existing.deepseek_api_key,
                    bailian_api_key: existing.bailian_api_key,
                    custom_api_key: existing.custom_api_key,
                    user_info: None,
                };
                storage.save_auth(&auth)?;

                // Best-effort initial sync of prompts from server
                let _ = prompts::sync_from_server(storage, api).await;

                let display_name = if token_resp.identity.name.is_empty() {
                    token_resp
                        .identity
                        .email
                        .split('@')
                        .next()
                        .unwrap_or_default()
                        .to_string()
                } else {
                    token_resp.identity.name
                };

                if json {
                    emit_json(&AuthenticatedEvent {
                        event: "authenticated",
                        email: &token_resp.identity.email,
                        name: &display_name,
                        avatar_url: token_resp.identity.avatar_url.as_deref(),
                    });
                } else {
                    println!("Signed in as {} ({})", display_name, token_resp.identity.email);
                }
                return Ok(());
            }
            Err(TypoError::Api { message, .. }) => match message.as_str() {
                "authorization_pending" => continue,
                "slow_down" => {
                    interval += Duration::from_secs(5);
                    continue;
                }
                "expired_token" => {
                    return Err(TypoError::Auth("Device code expired".into()));
                }
                other => {
                    return Err(TypoError::Auth(other.to_string()));
                }
            },
            Err(err) => return Err(err),
        }
    }
}

pub async fn status(storage: &Storage, api: &ApiClient, verify: bool, json: bool) -> Result<()> {
    let mut auth = storage.load_auth()?;

    if !auth.is_logged_in() {
        if json {
            emit_json(&AuthStatusOutput {
                logged_in: false,
                email: None,
                name: None,
                avatar_url: None,
                verified: if verify { Some(false) } else { None },
            });
        } else {
            println!("Not signed in.");
        }
        return Ok(());
    }

    let mut name: Option<String> = None;
    let mut avatar_url: Option<String> = None;
    let mut verified: Option<bool> = None;

    if verify {
        let token = auth.access_token.clone();
        match api
            .request_json::<Identity>(Method::GET, "/api/v1/session", Some(&token), None)
            .await
        {
            Ok(identity) => {
                verified = Some(true);
                if !identity.email.is_empty() && identity.email != auth.email {
                    auth.email = identity.email.clone();
                    let _ = storage.save_auth(&auth);
                }
                if !identity.name.is_empty() {
                    name = Some(identity.name);
                }
                avatar_url = identity.avatar_url;
            }
            Err(TypoError::Unauthorized) => {
                // Token is expired/revoked; clear local session, keep provider secrets
                auth.clear_session();
                storage.save_auth(&auth)?;
                if json {
                    emit_json(&AuthStatusOutput {
                        logged_in: false,
                        email: None,
                        name: None,
                        avatar_url: None,
                        verified: Some(false),
                    });
                } else {
                    println!("Session expired. Please run `typo auth login`.");
                }
                return Ok(());
            }
            Err(err) => return Err(err),
        }
    }

    if json {
        emit_json(&AuthStatusOutput {
            logged_in: true,
            email: if auth.email.is_empty() {
                None
            } else {
                Some(auth.email)
            },
            name,
            avatar_url,
            verified,
        });
    } else if auth.email.is_empty() {
        println!("Signed in.");
    } else {
        println!("Signed in as {}", auth.email);
    }

    Ok(())
}

pub async fn logout(storage: &Storage, api: &ApiClient, json: bool) -> Result<()> {
    let mut auth = storage.load_auth()?;
    if let Some(token) = auth.token() {
        let _ = api.delete("/api/v1/session", Some(token)).await;
    }

    auth.clear_session();
    storage.save_auth(&auth)?;

    if json {
        emit_json(&serde_json::json!({ "logged_out": true }));
    } else {
        println!("Signed out.");
    }

    Ok(())
}

fn open_browser(url: &str) {
    #[cfg(target_os = "macos")]
    let _ = Command::new("open").arg(url).spawn();

    #[cfg(target_os = "linux")]
    let _ = Command::new("xdg-open").arg(url).spawn();

    #[cfg(target_os = "windows")]
    let _ = Command::new("cmd").args(["/C", "start", "", url]).spawn();
}
