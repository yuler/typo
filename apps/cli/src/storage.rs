use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::error::{Result, TypoError};

pub const DEFAULT_GLOBAL_SHORTCUT: &str = "CommandOrControl+Shift+X";
pub const DEFAULT_QUICK_PICK_SHORTCUT: &str = "CommandOrControl+Shift+Space";
const LEGACY_TAURI_IDENTIFIER: &str = "cc.yuler.typo";

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum AiProvider {
    Typo,
    Deepseek,
    Ollama,
}

impl Default for AiProvider {
    fn default() -> Self {
        Self::Typo
    }
}

impl AiProvider {
    pub fn as_str(&self) -> &'static str {
        match self {
            AiProvider::Typo => "typo",
            AiProvider::Deepseek => "deepseek",
            AiProvider::Ollama => "ollama",
        }
    }

    pub fn parse(value: &str) -> Result<Self> {
        match value.trim().to_ascii_lowercase().as_str() {
            "typo" => Ok(AiProvider::Typo),
            "deepseek" => Ok(AiProvider::Deepseek),
            "ollama" => Ok(AiProvider::Ollama),
            other => Err(TypoError::InvalidInput(format!(
                "Invalid ai_provider '{other}'. Expected one of: typo, deepseek, ollama"
            ))),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct SlashPrompt {
    #[serde(skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    pub key: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub aliases: Option<Vec<String>>,
    pub value: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(default)]
pub struct Settings {
    pub autoselect: bool,
    pub copy_result: bool,
    pub pin_indicator: bool,
    pub hide_indicator: bool,
    pub ai_provider: AiProvider,
    pub default_prompt: String,
    pub deepseek_api_key: String,
    pub ollama_model: String,
    pub slash_prompts: Vec<SlashPrompt>,
    pub global_shortcut: String,
    pub quick_pick_shortcut: String,
    pub locale: String,
    #[serde(flatten)]
    pub extra: BTreeMap<String, Value>,
}

impl Default for Settings {
    fn default() -> Self {
        Self {
            autoselect: false,
            copy_result: false,
            pin_indicator: false,
            hide_indicator: true,
            ai_provider: AiProvider::Typo,
            default_prompt: String::new(),
            deepseek_api_key: String::new(),
            ollama_model: String::new(),
            slash_prompts: Vec::new(),
            global_shortcut: DEFAULT_GLOBAL_SHORTCUT.to_string(),
            quick_pick_shortcut: DEFAULT_QUICK_PICK_SHORTCUT.to_string(),
            locale: "en".to_string(),
            extra: BTreeMap::new(),
        }
    }
}

impl Settings {
    pub fn get_key(&self, key: &str) -> Result<Value> {
        let value = match key {
            "autoselect" => Value::Bool(self.autoselect),
            "copy_result" => Value::Bool(self.copy_result),
            "pin_indicator" => Value::Bool(self.pin_indicator),
            "hide_indicator" => Value::Bool(self.hide_indicator),
            "ai_provider" => Value::String(self.ai_provider.as_str().to_string()),
            "default_prompt" => Value::String(self.default_prompt.clone()),
            "deepseek_api_key" => Value::String(self.deepseek_api_key.clone()),
            "ollama_model" => Value::String(self.ollama_model.clone()),
            "slash_prompts" => serde_json::to_value(&self.slash_prompts)?,
            "global_shortcut" => Value::String(self.global_shortcut.clone()),
            "quick_pick_shortcut" => Value::String(self.quick_pick_shortcut.clone()),
            "locale" => Value::String(self.locale.clone()),
            other => {
                if let Some(v) = self.extra.get(other) {
                    v.clone()
                } else {
                    return Err(TypoError::InvalidInput(format!(
                        "Unknown config key: '{other}'"
                    )));
                }
            }
        };
        Ok(value)
    }

    pub fn set_key(&mut self, key: &str, raw_value: &str) -> Result<Value> {
        match key {
            "autoselect" => {
                self.autoselect = parse_bool(key, raw_value)?;
            }
            "copy_result" => {
                self.copy_result = parse_bool(key, raw_value)?;
            }
            "pin_indicator" => {
                self.pin_indicator = parse_bool(key, raw_value)?;
            }
            "hide_indicator" => {
                self.hide_indicator = parse_bool(key, raw_value)?;
            }
            "ai_provider" => {
                self.ai_provider = AiProvider::parse(raw_value)?;
            }
            "default_prompt" => {
                self.default_prompt = raw_value.to_string();
            }
            "deepseek_api_key" => {
                self.deepseek_api_key = raw_value.to_string();
            }
            "ollama_model" => {
                self.ollama_model = raw_value.to_string();
            }
            "global_shortcut" => {
                self.global_shortcut = raw_value.to_string();
            }
            "quick_pick_shortcut" => {
                self.quick_pick_shortcut = raw_value.to_string();
            }
            "locale" => {
                self.locale = raw_value.to_string();
            }
            "slash_prompts" => {
                let parsed: Vec<SlashPrompt> = serde_json::from_str(raw_value).map_err(|e| {
                    TypoError::InvalidInput(format!("Invalid JSON for slash_prompts: {e}"))
                })?;
                self.slash_prompts = parsed;
            }
            other => {
                return Err(TypoError::InvalidInput(format!(
                    "Unknown or unsupported config key: '{other}'"
                )));
            }
        }
        self.get_key(key)
    }
}

fn parse_bool(key: &str, raw: &str) -> Result<bool> {
    match raw.trim().to_ascii_lowercase().as_str() {
        "true" | "1" | "yes" | "on" => Ok(true),
        "false" | "0" | "no" | "off" => Ok(false),
        _ => Err(TypoError::InvalidInput(format!(
            "Invalid boolean value '{raw}' for '{key}'. Expected true or false."
        ))),
    }
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct AuthData {
    pub access_token: String,
    pub email: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub user_info: Option<Value>,
}

impl AuthData {
    pub fn is_logged_in(&self) -> bool {
        !self.access_token.trim().is_empty()
    }

    pub fn token(&self) -> Option<&str> {
        let token = self.access_token.trim();
        if token.is_empty() {
            None
        } else {
            Some(token)
        }
    }

    fn migrate_legacy_user_info(&mut self) -> bool {
        if let Some(info) = self.user_info.take() {
            if self.email.is_empty() {
                if let Some(email) = info.get("email").and_then(|v| v.as_str()) {
                    self.email = email.to_string();
                }
            }
            return true;
        }
        false
    }
}

#[derive(Debug, Clone)]
pub struct Storage {
    dir: PathBuf,
}

impl Storage {
    pub fn open() -> Result<Self> {
        let dir = resolve_config_dir()?;
        let storage = Self { dir };
        storage.ensure_migrated()?;
        Ok(storage)
    }

    #[cfg(test)]
    pub fn from_dir(dir: PathBuf) -> Self {
        Self { dir }
    }

    pub fn dir(&self) -> &Path {
        &self.dir
    }

    pub fn settings_path(&self) -> PathBuf {
        self.dir.join("settings.json")
    }

    pub fn auth_path(&self) -> PathBuf {
        self.dir.join("auth.json")
    }

    fn ensure_migrated(&self) -> Result<()> {
        let Some(legacy_dir) = legacy_tauri_dir() else {
            return Ok(());
        };
        if legacy_dir == self.dir || !legacy_dir.exists() {
            return Ok(());
        }

        let settings_target = self.settings_path();
        let legacy_settings = legacy_dir.join("settings.json");
        if !settings_target.exists() && legacy_settings.exists() {
            fs::create_dir_all(&self.dir)?;
            let _ = fs::copy(&legacy_settings, &settings_target);
        }

        let auth_target = self.auth_path();
        let legacy_auth = legacy_dir.join("auth.json");
        if !auth_target.exists() && legacy_auth.exists() {
            fs::create_dir_all(&self.dir)?;
            if fs::copy(&legacy_auth, &auth_target).is_ok() {
                set_private_permissions(&auth_target);
            }
        }

        Ok(())
    }

    pub fn load_settings(&self) -> Result<Settings> {
        let path = self.settings_path();
        if !path.exists() {
            return Ok(Settings::default());
        }
        let content = fs::read_to_string(&path)?;
        if content.trim().is_empty() {
            return Ok(Settings::default());
        }
        let settings: Settings = serde_json::from_str(&content)?;
        Ok(settings)
    }

    pub fn save_settings(&self, settings: &Settings) -> Result<()> {
        fs::create_dir_all(&self.dir)?;
        let content = serde_json::to_string_pretty(settings)?;
        write_atomic(&self.settings_path(), content.as_bytes(), false)
    }

    pub fn load_auth(&self) -> Result<AuthData> {
        let path = self.auth_path();
        if !path.exists() {
            return Ok(AuthData::default());
        }
        let content = fs::read_to_string(&path)?;
        if content.trim().is_empty() {
            return Ok(AuthData::default());
        }
        let mut auth: AuthData = serde_json::from_str(&content)?;
        if auth.migrate_legacy_user_info() {
            let _ = self.save_auth(&auth);
        }
        Ok(auth)
    }

    pub fn save_auth(&self, auth: &AuthData) -> Result<()> {
        fs::create_dir_all(&self.dir)?;
        let content = serde_json::to_string_pretty(auth)?;
        write_atomic(&self.auth_path(), content.as_bytes(), true)
    }
}

pub fn resolve_config_dir() -> Result<PathBuf> {
    if let Some(override_dir) = std::env::var_os("TYPO_CONFIG_DIR").filter(|v| !v.is_empty()) {
        return Ok(PathBuf::from(override_dir));
    }

    if let Some(xdg) = std::env::var_os("XDG_CONFIG_HOME").filter(|v| !v.is_empty()) {
        return Ok(PathBuf::from(xdg).join("typo"));
    }

    #[cfg(not(target_os = "windows"))]
    {
        if let Some(home) = dirs::home_dir() {
            return Ok(home.join(".config").join("typo"));
        }
    }

    dirs::config_dir()
        .map(|d| d.join("typo"))
        .ok_or_else(|| TypoError::Config("Could not determine configuration directory".into()))
}

fn legacy_tauri_dir() -> Option<PathBuf> {
    dirs::data_dir().map(|d| d.join(LEGACY_TAURI_IDENTIFIER))
}

fn write_atomic(path: &Path, bytes: &[u8], private: bool) -> Result<()> {
    let tmp_path = path.with_extension("json.tmp");
    fs::write(&tmp_path, bytes)?;
    if private {
        set_private_permissions(&tmp_path);
    }
    fs::rename(&tmp_path, path)?;
    if private {
        set_private_permissions(path);
    }
    Ok(())
}

fn set_private_permissions(path: &Path) {
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let _ = fs::set_permissions(path, fs::Permissions::from_mode(0o600));
    }
    #[cfg(not(unix))]
    {
        let _ = path;
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use tempfile::tempdir;

    #[test]
    fn settings_roundtrip_and_unknown_fields_preserved() {
        let dir = tempdir().unwrap();
        let storage = Storage::from_dir(dir.path().to_path_buf());
        fs::write(
            storage.settings_path(),
            r#"{"ai_provider":"deepseek","autoselect":true,"custom_flag":42}"#,
        )
        .unwrap();

        let mut settings = storage.load_settings().unwrap();
        assert_eq!(settings.ai_provider, AiProvider::Deepseek);
        assert!(settings.autoselect);
        assert_eq!(settings.extra.get("custom_flag"), Some(&Value::from(42)));

        settings.set_key("copy_result", "true").unwrap();
        storage.save_settings(&settings).unwrap();

        let reloaded = storage.load_settings().unwrap();
        assert!(reloaded.copy_result);
        assert_eq!(reloaded.extra.get("custom_flag"), Some(&Value::from(42)));
    }

    #[test]
    fn auth_migrates_legacy_user_info() {
        let dir = tempdir().unwrap();
        let storage = Storage::from_dir(dir.path().to_path_buf());
        fs::write(
            storage.auth_path(),
            r#"{"access_token":"tok_123","user_info":{"email":"a@b.com"}}"#,
        )
        .unwrap();

        let auth = storage.load_auth().unwrap();
        assert_eq!(auth.access_token, "tok_123");
        assert_eq!(auth.email, "a@b.com");
        assert!(auth.user_info.is_none());
    }
}
