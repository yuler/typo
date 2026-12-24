use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::error::{Result, TypoError};

pub const DEFAULT_GLOBAL_SHORTCUT: &str = "CommandOrControl+Shift+X";
pub const DEFAULT_QUICK_PICK_SHORTCUT: &str = "CommandOrControl+Shift+Space";
/// `{prompt}` is replaced with the shell-quoted context label (e.g. "Firefox · 3 lines").
pub const DEFAULT_PICKER: &str = "typo-gui --pick -p {prompt}";
const LEGACY_TAURI_IDENTIFIER: &str = "cc.yuler.typo";

/// Where refine progress is reported while a selection is being rewritten.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum StatusMode {
    /// Omarchy status bar when available, desktop notifications otherwise.
    #[default]
    Auto,
    Notify,
    Off,
}

impl StatusMode {
    pub fn as_str(&self) -> &'static str {
        match self {
            StatusMode::Auto => "auto",
            StatusMode::Notify => "notify",
            StatusMode::Off => "off",
        }
    }

    pub fn parse(value: &str) -> Result<Self> {
        match value.trim().to_ascii_lowercase().as_str() {
            "auto" => Ok(StatusMode::Auto),
            "notify" => Ok(StatusMode::Notify),
            "off" => Ok(StatusMode::Off),
            other => Err(TypoError::InvalidInput(format!(
                "Invalid status '{other}'. Expected one of: auto, notify, off"
            ))),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum AiProvider {
    Typo,
    Deepseek,
    Bailian,
    Ollama,
    Custom,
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
            AiProvider::Bailian => "bailian",
            AiProvider::Ollama => "ollama",
            AiProvider::Custom => "custom",
        }
    }

    pub fn parse(value: &str) -> Result<Self> {
        match value.trim().to_ascii_lowercase().as_str() {
            "typo" => Ok(AiProvider::Typo),
            "deepseek" => Ok(AiProvider::Deepseek),
            "bailian" => Ok(AiProvider::Bailian),
            "ollama" => Ok(AiProvider::Ollama),
            "custom" => Ok(AiProvider::Custom),
            other => Err(TypoError::InvalidInput(format!(
                "Invalid ai_provider '{other}'. Expected one of: typo, deepseek, bailian, ollama, custom"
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

fn default_true() -> bool {
    true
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
    /// Legacy field kept only so older settings.json files can be migrated into auth.json.
    /// Never written back to settings.json.
    #[serde(default, skip_serializing)]
    pub deepseek_api_key: String,
    pub deepseek_model: String,
    pub bailian_model: String,
    pub custom_base_url: String,
    pub custom_model: String,
    #[serde(default = "default_true")]
    pub sync_history: bool,
    pub ollama_model: String,
    pub slash_prompts: Vec<SlashPrompt>,
    pub global_shortcut: String,
    pub quick_pick_shortcut: String,
    pub locale: String,
    pub picker: String,
    pub status: StatusMode,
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
            deepseek_model: String::new(),
            bailian_model: String::new(),
            custom_base_url: String::new(),
            custom_model: String::new(),
            sync_history: true,
            ollama_model: String::new(),
            slash_prompts: Vec::new(),
            global_shortcut: DEFAULT_GLOBAL_SHORTCUT.to_string(),
            quick_pick_shortcut: DEFAULT_QUICK_PICK_SHORTCUT.to_string(),
            locale: "auto".to_string(),
            picker: DEFAULT_PICKER.to_string(),
            status: StatusMode::Auto,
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
            "deepseek_model" => Value::String(self.deepseek_model.clone()),
            "bailian_model" => Value::String(self.bailian_model.clone()),
            "custom_base_url" => Value::String(self.custom_base_url.clone()),
            "custom_model" => Value::String(self.custom_model.clone()),
            "sync_history" => Value::Bool(self.sync_history),
            "ollama_model" => Value::String(self.ollama_model.clone()),
            "slash_prompts" => serde_json::to_value(&self.slash_prompts)?,
            "global_shortcut" => Value::String(self.global_shortcut.clone()),
            "quick_pick_shortcut" => Value::String(self.quick_pick_shortcut.clone()),
            "locale" => Value::String(self.locale.clone()),
            "picker" => Value::String(self.picker.clone()),
            "status" => Value::String(self.status.as_str().to_string()),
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
            "deepseek_model" => {
                self.deepseek_model = raw_value.trim().to_string();
            }
            "bailian_model" => {
                self.bailian_model = raw_value.trim().to_string();
            }
            "custom_base_url" => {
                self.custom_base_url = raw_value.trim().to_string();
            }
            "custom_model" => {
                self.custom_model = raw_value.trim().to_string();
            }
            "sync_history" => {
                self.sync_history = parse_bool(key, raw_value)?;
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
                self.locale = raw_value.trim().to_string();
            }
            "picker" => {
                let trimmed = raw_value.trim();
                self.picker = if trimmed.is_empty() {
                    DEFAULT_PICKER.to_string()
                } else {
                    trimmed.to_string()
                };
            }
            "status" => {
                self.status = StatusMode::parse(raw_value)?;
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

/// Resolve the configured locale; `auto` follows LC_ALL / LC_MESSAGES / LANG.
pub fn resolve_locale(configured: &str, env_var: impl Fn(&str) -> Option<String>) -> String {
    let configured = configured.trim();
    if !configured.is_empty() && !configured.eq_ignore_ascii_case("auto") {
        return configured.to_string();
    }
    let system = ["LC_ALL", "LC_MESSAGES", "LANG"]
        .iter()
        .find_map(|key| env_var(key).filter(|v| !v.is_empty() && v != "C" && v != "POSIX"))
        .unwrap_or_default();
    let tag = system.split(['.', '@']).next().unwrap_or("");
    let language = tag.split(['_', '-']).next().unwrap_or("").to_ascii_lowercase();
    match language.as_str() {
        "" => "en".to_string(),
        "zh" => "zh-CN".to_string(),
        other => other.to_string(),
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
    /// Provider secrets live here so they inherit auth.json private (0600) permissions.
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub deepseek_api_key: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub bailian_api_key: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub custom_api_key: String,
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

    /// Clear session credentials while preserving provider secrets.
    pub fn clear_session(&mut self) {
        self.access_token.clear();
        self.email.clear();
        self.user_info = None;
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
        let mut settings = if !path.exists() {
            Settings::default()
        } else {
            let content = fs::read_to_string(&path)?;
            if content.trim().is_empty() {
                Settings::default()
            } else {
                serde_json::from_str(&content)?
            }
        };
        self.migrate_provider_secrets(&mut settings)?;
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
            set_private_permissions(&path);
            return Ok(AuthData::default());
        }
        let mut auth: AuthData = serde_json::from_str(&content)?;
        if auth.migrate_legacy_user_info() {
            let _ = self.save_auth(&auth);
        } else {
            // Tighten permissions even when the file content did not need rewriting.
            set_private_permissions(&path);
        }
        Ok(auth)
    }

    pub fn save_auth(&self, auth: &AuthData) -> Result<()> {
        fs::create_dir_all(&self.dir)?;
        let content = serde_json::to_string_pretty(auth)?;
        write_atomic(&self.auth_path(), content.as_bytes(), true)
    }

    /// Move provider secrets out of settings.json into the private auth store.
    fn migrate_provider_secrets(&self, settings: &mut Settings) -> Result<()> {
        let mut migrated_key = settings.deepseek_api_key.trim().to_string();
        if migrated_key.is_empty() {
            match settings.extra.remove("deepseek_api_key") {
                Some(Value::String(value)) => migrated_key = value.trim().to_string(),
                Some(_) => {}
                None => return Ok(()),
            }
        } else {
            settings.extra.remove("deepseek_api_key");
        }

        if migrated_key.is_empty() {
            if !settings.deepseek_api_key.is_empty() {
                settings.deepseek_api_key.clear();
                self.save_settings(settings)?;
            }
            return Ok(());
        }

        let mut auth = self.load_auth()?;
        if auth.deepseek_api_key.trim().is_empty() {
            auth.deepseek_api_key = migrated_key;
            self.save_auth(&auth)?;
        }
        settings.deepseek_api_key.clear();
        self.save_settings(settings)?;
        Ok(())
    }

    pub fn get_secret_key(&self, key: &str) -> Result<String> {
        // Ensure any legacy settings.json secret has been migrated first.
        let _ = self.load_settings()?;
        let auth = self.load_auth()?;
        match key {
            "deepseek_api_key" => Ok(auth.deepseek_api_key),
            "bailian_api_key" => Ok(auth.bailian_api_key),
            "custom_api_key" => Ok(auth.custom_api_key),
            other => Err(TypoError::InvalidInput(format!(
                "Unknown secret config key: '{other}'"
            ))),
        }
    }

    pub fn set_secret_key(&self, key: &str, value: &str) -> Result<()> {
        let mut settings = self.load_settings()?;
        let mut dirty_settings = false;
        if key == "deepseek_api_key" && !settings.deepseek_api_key.is_empty() {
            settings.deepseek_api_key.clear();
            dirty_settings = true;
        }
        if settings.extra.remove(key).is_some() {
            dirty_settings = true;
        }
        if dirty_settings {
            self.save_settings(&settings)?;
        }

        let mut auth = self.load_auth()?;
        match key {
            "deepseek_api_key" => auth.deepseek_api_key = value.to_string(),
            "bailian_api_key" => auth.bailian_api_key = value.to_string(),
            "custom_api_key" => auth.custom_api_key = value.to_string(),
            other => {
                return Err(TypoError::InvalidInput(format!(
                    "Unknown secret config key: '{other}'"
                )));
            }
        }
        self.save_auth(&auth)
    }
}

/// Redact a secret for config list/get output. Empty values stay empty.
pub fn redact_secret_value(value: &str) -> String {
    if value.trim().is_empty() {
        String::new()
    } else {
        "***".to_string()
    }
}

pub fn is_secret_config_key(key: &str) -> bool {
    matches!(key, "deepseek_api_key" | "bailian_api_key" | "custom_api_key")
}

/// Build the public config object with secrets redacted by default.
pub fn config_list_value(settings: &Settings, auth: &AuthData) -> Result<Value> {
    let mut value = serde_json::to_value(settings)?;
    if let Some(obj) = value.as_object_mut() {
        obj.insert(
            "deepseek_api_key".to_string(),
            Value::String(redact_secret_value(&auth.deepseek_api_key)),
        );
        obj.insert(
            "bailian_api_key".to_string(),
            Value::String(redact_secret_value(&auth.bailian_api_key)),
        );
        obj.insert(
            "custom_api_key".to_string(),
            Value::String(redact_secret_value(&auth.custom_api_key)),
        );
    }
    Ok(value)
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
    fn picker_and_status_keys() {
        let mut settings = Settings::default();
        assert_eq!(settings.get_key("status").unwrap(), Value::from("auto"));
        assert_eq!(settings.get_key("picker").unwrap(), Value::from(DEFAULT_PICKER));
        assert_eq!(settings.get_key("locale").unwrap(), Value::from("auto"));

        settings.set_key("status", "Notify").unwrap();
        assert_eq!(settings.status, StatusMode::Notify);
        assert!(settings.set_key("status", "loud").is_err());

        settings.set_key("picker", "fuzzel --dmenu").unwrap();
        assert_eq!(settings.picker, "fuzzel --dmenu");
        settings.set_key("picker", "  ").unwrap();
        assert_eq!(settings.picker, DEFAULT_PICKER);

        let legacy: Settings = serde_json::from_str(r#"{"locale":"en"}"#).unwrap();
        assert_eq!(legacy.status, StatusMode::Auto);
        assert_eq!(legacy.picker, DEFAULT_PICKER);
        assert_eq!(legacy.locale, "en");
    }

    #[test]
    fn resolves_auto_locale_from_environment() {
        let env = |pairs: &'static [(&'static str, &'static str)]| {
            move |key: &str| pairs.iter().find(|(k, _)| *k == key).map(|(_, v)| v.to_string())
        };
        assert_eq!(resolve_locale("auto", env(&[("LANG", "zh_CN.UTF-8")])), "zh-CN");
        assert_eq!(
            resolve_locale("auto", env(&[("LC_ALL", "de_DE.UTF-8"), ("LANG", "zh_CN.UTF-8")])),
            "de"
        );
        assert_eq!(resolve_locale("auto", env(&[("LANG", "C")])), "en");
        assert_eq!(resolve_locale("", env(&[])), "en");
        assert_eq!(resolve_locale("zh-CN", env(&[("LANG", "en_US.UTF-8")])), "zh-CN");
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

    #[test]
    fn migrates_deepseek_api_key_out_of_settings() {
        let dir = tempdir().unwrap();
        let storage = Storage::from_dir(dir.path().to_path_buf());
        fs::write(
            storage.settings_path(),
            r#"{"ai_provider":"deepseek","deepseek_api_key":"sk-secret","custom_flag":1}"#,
        )
        .unwrap();

        let settings = storage.load_settings().unwrap();
        assert!(settings.deepseek_api_key.is_empty());
        assert_eq!(settings.extra.get("custom_flag"), Some(&Value::from(1)));

        let auth = storage.load_auth().unwrap();
        assert_eq!(auth.deepseek_api_key, "sk-secret");

        let settings_raw = fs::read_to_string(storage.settings_path()).unwrap();
        assert!(!settings_raw.contains("sk-secret"));
        assert!(!settings_raw.contains("deepseek_api_key"));

        let auth_raw = fs::read_to_string(storage.auth_path()).unwrap();
        assert!(auth_raw.contains("sk-secret"));
    }

    #[test]
    fn config_list_redacts_all_provider_api_keys() {
        let settings = Settings::default();
        let auth = AuthData {
            deepseek_api_key: "sk-secret".into(),
            bailian_api_key: "sk-bailian".into(),
            custom_api_key: "sk-custom".into(),
            ..AuthData::default()
        };
        let value = config_list_value(&settings, &auth).unwrap();
        assert_eq!(
            value.get("deepseek_api_key"),
            Some(&Value::String("***".into()))
        );
        assert_eq!(
            value.get("bailian_api_key"),
            Some(&Value::String("***".into()))
        );
        assert_eq!(
            value.get("custom_api_key"),
            Some(&Value::String("***".into()))
        );
        assert_eq!(redact_secret_value("sk-secret"), "***");
        assert_eq!(redact_secret_value(""), "");
        assert!(is_secret_config_key("deepseek_api_key"));
        assert!(is_secret_config_key("bailian_api_key"));
        assert!(is_secret_config_key("custom_api_key"));
    }

    #[test]
    fn new_provider_keys_and_sync_history_defaults() {
        let legacy: Settings = serde_json::from_str(r#"{"ai_provider":"bailian"}"#).unwrap();
        assert_eq!(legacy.ai_provider, AiProvider::Bailian);
        assert!(legacy.sync_history);

        let mut settings = Settings::default();
        settings.set_key("ai_provider", "custom").unwrap();
        assert_eq!(settings.ai_provider, AiProvider::Custom);
        settings.set_key("deepseek_model", "deepseek-reasoner").unwrap();
        settings.set_key("bailian_model", "qwen-turbo").unwrap();
        settings.set_key("custom_base_url", "https://api.example.com/v1").unwrap();
        settings.set_key("custom_model", "gpt-4o-mini").unwrap();
        settings.set_key("sync_history", "false").unwrap();

        assert_eq!(settings.get_key("deepseek_model").unwrap(), Value::from("deepseek-reasoner"));
        assert_eq!(settings.get_key("bailian_model").unwrap(), Value::from("qwen-turbo"));
        assert_eq!(settings.get_key("custom_base_url").unwrap(), Value::from("https://api.example.com/v1"));
        assert_eq!(settings.get_key("custom_model").unwrap(), Value::from("gpt-4o-mini"));
        assert_eq!(settings.get_key("sync_history").unwrap(), Value::from(false));
    }

    #[cfg(unix)]
    #[test]
    fn load_auth_tightens_world_readable_permissions() {
        use std::os::unix::fs::PermissionsExt;

        let dir = tempdir().unwrap();
        let storage = Storage::from_dir(dir.path().to_path_buf());
        fs::write(
            storage.auth_path(),
            r#"{"access_token":"tok_123","email":"a@b.com"}"#,
        )
        .unwrap();
        fs::set_permissions(storage.auth_path(), fs::Permissions::from_mode(0o644)).unwrap();

        let auth = storage.load_auth().unwrap();
        assert_eq!(auth.access_token, "tok_123");

        let mode = fs::metadata(storage.auth_path()).unwrap().permissions().mode() & 0o777;
        assert_eq!(mode, 0o600);
    }

    #[cfg(unix)]
    #[test]
    fn save_auth_uses_private_permissions() {
        use std::os::unix::fs::PermissionsExt;

        let dir = tempdir().unwrap();
        let storage = Storage::from_dir(dir.path().to_path_buf());
        let auth = AuthData {
            access_token: "tok".into(),
            deepseek_api_key: "sk".into(),
            ..AuthData::default()
        };
        storage.save_auth(&auth).unwrap();
        let mode = fs::metadata(storage.auth_path()).unwrap().permissions().mode() & 0o777;
        assert_eq!(mode, 0o600);
    }
}
