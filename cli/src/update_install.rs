use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use reqwest::{Client, StatusCode};
use sha2::{Digest, Sha256};

use crate::error::{Result, TypoError};
use crate::output::emit_json;
use crate::update::{repo_slug, SemVer};

pub async fn install(http: &Client, target_version: Option<&str>, json: bool) -> Result<()> {
    let exe_path = std::env::current_exe()?.canonicalize()?;
    ensure_writable_install_dir(&exe_path)?;

    if json {
        emit_json(&serde_json::json!({ "event": "checking" }));
    } else {
        eprintln!("Checking for typo CLI update...");
    }

    let (target_triple, ext) = platform_archive()?;
    let archive_name = format!("typo-cli-{target_triple}.{ext}");
    let repo = repo_slug();
    let base_urls = release_base_urls(&repo, target_version)?;

    let (archive_bytes, resolved_base, resolved_version) =
        download_archive(http, &archive_name, &base_urls, json).await?;

    if json {
        emit_json(&serde_json::json!({ "event": "verifying" }));
    } else {
        eprintln!("Verifying SHA-256 checksum...");
    }

    let expected = fetch_expected_checksum(http, &archive_name, &resolved_base).await?;
    let actual = sha256_hex(&archive_bytes);
    if actual != expected {
        return Err(TypoError::System(
            "Downloaded archive failed SHA-256 verification.".to_string(),
        ));
    }

    if json {
        emit_json(&serde_json::json!({ "event": "extracting" }));
    } else {
        eprintln!("Installing update...");
    }

    extract_and_replace(&archive_bytes, &archive_name, &exe_path)?;

    if json {
        emit_json(&serde_json::json!({
            "event": "done",
            "version": resolved_version,
            "path": exe_path.to_string_lossy(),
        }));
    } else {
        let ver_label = resolved_version
            .as_deref()
            .map(|v| format!(" v{v}"))
            .unwrap_or_default();
        println!("Updated typo{ver_label} at {}", exe_path.display());
    }

    Ok(())
}

fn platform_archive() -> Result<(&'static str, &'static str)> {
    match (std::env::consts::OS, std::env::consts::ARCH) {
        ("macos", "aarch64") => Ok(("aarch64-apple-darwin", "tar.gz")),
        ("macos", "x86_64") => Ok(("x86_64-apple-darwin", "tar.gz")),
        ("linux", "x86_64") => Ok(("x86_64-unknown-linux-gnu", "tar.gz")),
        ("linux", "aarch64") => Ok(("aarch64-unknown-linux-gnu", "tar.gz")),
        ("windows", "x86_64") => Ok(("x86_64-pc-windows-msvc", "zip")),
        (os, arch) => Err(TypoError::System(format!(
            "Self-update is not supported on {os}/{arch}."
        ))),
    }
}

fn release_base_urls(repo: &str, version: Option<&str>) -> Result<Vec<(String, Option<String>)>> {
    let mut urls = Vec::new();
    if let Some(raw) = version.map(str::trim).filter(|s| !s.is_empty()) {
        let parsed = SemVer::parse(raw)
            .ok_or_else(|| TypoError::InvalidInput(format!("Invalid --to version: {raw}")))?;
        if !parsed.is_dev() {
            let ver = parsed.to_string();
            urls.push((
                format!("https://github.com/{repo}/releases/download/v{ver}"),
                Some(ver),
            ));
        }
    }
    urls.push((
        format!("https://github.com/{repo}/releases/latest/download"),
        None,
    ));
    Ok(urls)
}

fn ensure_writable_install_dir(exe_path: &Path) -> Result<()> {
    let dir = exe_path.parent().ok_or_else(|| {
        TypoError::System(format!("Cannot determine parent directory of {}", exe_path.display()))
    })?;
    let probe = dir.join(format!(".typo-update-probe-{}", std::process::id()));
    match fs::OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(&probe)
    {
        Ok(_) => {
            let _ = fs::remove_file(&probe);
            Ok(())
        }
        Err(_) => Err(TypoError::System(format!(
            "Cannot update {}: directory {} is not writable. If typo was installed via a package manager (apt, rpm, pacman, brew), upgrade it using your package manager.",
            exe_path.display(),
            dir.display()
        ))),
    }
}

async fn download_archive(
    http: &Client,
    archive_name: &str,
    base_urls: &[(String, Option<String>)],
    json: bool,
) -> Result<(Vec<u8>, String, Option<String>)> {
    for (idx, (base_url, version)) in base_urls.iter().enumerate() {
        let url = format!("{base_url}/{archive_name}");
        let mut response = http
            .get(&url)
            .header(
                "User-Agent",
                format!("Typo-CLI/{}", env!("TYPO_APP_VERSION")),
            )
            .send()
            .await?;

        let status = response.status();
        if status == StatusCode::NOT_FOUND && idx + 1 < base_urls.len() {
            continue;
        }
        if !status.is_success() {
            return Err(TypoError::Api {
                status: status.as_u16(),
                message: format!("Failed to download {archive_name} (HTTP {})", status.as_u16()),
            });
        }

        let resolved_version = version
            .clone()
            .or_else(|| version_from_final_url(response.url().as_str()));

        let total = response.content_length();
        let mut data = match total {
            Some(len) if len <= 200 * 1024 * 1024 => Vec::with_capacity(len as usize),
            _ => Vec::new(),
        };

        if json {
            emit_json(&serde_json::json!({
                "event": "downloading",
                "version": resolved_version,
                "progress": 0.0,
            }));
        }

        let mut last_reported: f64 = 0.0;
        while let Some(chunk) = response.chunk().await? {
            data.extend_from_slice(&chunk);
            if let Some(len) = total.filter(|&l| l > 0) {
                let fraction = (data.len() as f64 / len as f64).clamp(0.0, 1.0);
                if json && (fraction - last_reported >= 0.02 || data.len() as u64 == len) {
                    last_reported = fraction;
                    emit_json(&serde_json::json!({
                        "event": "downloading",
                        "version": resolved_version,
                        "progress": fraction,
                    }));
                }
            }
        }

        return Ok((data, base_url.clone(), resolved_version));
    }

    Err(TypoError::System("Failed to download CLI archive.".to_string()))
}

fn version_from_final_url(url: &str) -> Option<String> {
    let (_, after) = url.split_once("/releases/download/")?;
    let tag = after.split('/').next()?;
    SemVer::parse(tag).map(|v| v.to_string())
}

async fn fetch_expected_checksum(
    http: &Client,
    archive_name: &str,
    base_url: &str,
) -> Result<String> {
    let url = format!("{base_url}/{archive_name}.sha256");
    let response = http
        .get(&url)
        .header(
            "User-Agent",
            format!("Typo-CLI/{}", env!("TYPO_APP_VERSION")),
        )
        .send()
        .await?;

    let status = response.status();
    if !status.is_success() {
        return Err(TypoError::System(format!(
            "Could not download SHA-256 checksum (HTTP {}).",
            status.as_u16()
        )));
    }

    let text = response.text().await?;
    let expected = text
        .split_whitespace()
        .next()
        .map(str::to_lowercase)
        .unwrap_or_default();

    if expected.len() != 64 || !expected.chars().all(|c| c.is_ascii_hexdigit()) {
        return Err(TypoError::System(
            "SHA-256 checksum file was empty or malformed.".to_string(),
        ));
    }
    Ok(expected)
}

fn sha256_hex(bytes: &[u8]) -> String {
    let digest = Sha256::digest(bytes);
    let mut hex = String::with_capacity(64);
    for b in digest {
        use std::fmt::Write;
        let _ = write!(&mut hex, "{b:02x}");
    }
    hex
}

pub fn is_unsafe_archive_member(member: &str) -> bool {
    let normalized = member.replace('\\', "/");
    if normalized.starts_with('/') {
        return true;
    }
    let bytes = normalized.as_bytes();
    if bytes.len() >= 2 && bytes[0].is_ascii_alphabetic() && bytes[1] == b':' {
        return true;
    }
    normalized.split('/').any(|part| part == "..")
}

fn extract_and_replace(archive_bytes: &[u8], archive_name: &str, exe_path: &Path) -> Result<()> {
    let temp_dir = std::env::temp_dir().join(format!(
        "typo-self-update-{}-{}",
        std::process::id(),
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0)
    ));
    fs::create_dir_all(&temp_dir)?;
    let result = extract_and_replace_inner(&temp_dir, archive_bytes, archive_name, exe_path);
    let _ = fs::remove_dir_all(&temp_dir);
    result
}

fn extract_and_replace_inner(
    temp_dir: &Path,
    archive_bytes: &[u8],
    archive_name: &str,
    exe_path: &Path,
) -> Result<()> {
    let archive_path = temp_dir.join(archive_name);
    fs::write(&archive_path, archive_bytes)?;

    let list_flag = if archive_name.ends_with(".tar.gz") {
        "-tzf"
    } else {
        "-tf"
    };
    let list_out = Command::new("tar")
        .arg(list_flag)
        .arg(&archive_path)
        .output()?;
    if !list_out.status.success() {
        let stderr = String::from_utf8_lossy(&list_out.stderr);
        return Err(TypoError::System(format!(
            "Could not inspect downloaded archive: {}",
            stderr.trim()
        )));
    }

    for line in String::from_utf8_lossy(&list_out.stdout).lines() {
        let member = line.trim();
        if !member.is_empty() && is_unsafe_archive_member(member) {
            return Err(TypoError::System(format!(
                "Downloaded archive contains an unsafe path: {member}"
            )));
        }
    }

    let extract_flag = if archive_name.ends_with(".tar.gz") {
        "-xzf"
    } else {
        "-xf"
    };
    let extract_out = Command::new("tar")
        .arg(extract_flag)
        .arg(&archive_path)
        .arg("-C")
        .arg(temp_dir)
        .output()?;
    if !extract_out.status.success() {
        let stderr = String::from_utf8_lossy(&extract_out.stderr);
        return Err(TypoError::System(format!(
            "Could not extract downloaded archive: {}",
            stderr.trim()
        )));
    }

    let bin_name = if cfg!(windows) { "typo.exe" } else { "typo" };
    let extracted = find_binary(temp_dir, bin_name).ok_or_else(|| {
        TypoError::System(format!(
            "Downloaded archive did not contain the {bin_name} binary."
        ))
    })?;

    let install_dir = exe_path.parent().ok_or_else(|| {
        TypoError::System(format!("Invalid executable path: {}", exe_path.display()))
    })?;
    let staged = install_dir.join(format!(".typo.tmp-{}", std::process::id()));
    fs::copy(&extracted, &staged)?;

    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        fs::set_permissions(&staged, fs::Permissions::from_mode(0o755))?;
        fs::rename(&staged, exe_path)?;
    }

    #[cfg(windows)]
    {
        let backup = install_dir.join(format!(".typo.old-{}", std::process::id()));
        let _ = fs::remove_file(&backup);
        fs::rename(exe_path, &backup)?;
        if let Err(err) = fs::rename(&staged, exe_path) {
            let _ = fs::rename(&backup, exe_path);
            let _ = fs::remove_file(&staged);
            return Err(err.into());
        }
        let _ = fs::remove_file(&backup);
    }

    Ok(())
}

fn find_binary(dir: &Path, name: &str) -> Option<PathBuf> {
    let entries = fs::read_dir(dir).ok()?;
    for entry in entries.flatten() {
        let path = entry.path();
        if path.is_file() && path.file_name().and_then(|n| n.to_str()) == Some(name) {
            return Some(path);
        }
        if path.is_dir() {
            if let Some(found) = find_binary(&path, name) {
                return Some(found);
            }
        }
    }
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rejects_unsafe_archive_members() {
        assert!(is_unsafe_archive_member("/etc/passwd"));
        assert!(is_unsafe_archive_member("../typo"));
        assert!(is_unsafe_archive_member("a/../../typo"));
        assert!(is_unsafe_archive_member("C:\\Windows\\typo.exe"));
        assert!(!is_unsafe_archive_member("typo"));
        assert!(!is_unsafe_archive_member("./typo"));
        assert!(!is_unsafe_archive_member("bin/typo"));
    }

    #[test]
    fn parses_version_from_redirect_url() {
        assert_eq!(
            version_from_final_url(
                "https://github.com/yuler/typo/releases/download/v2.0.7/typo-cli-aarch64-apple-darwin.tar.gz"
            ),
            Some("2.0.7".to_string())
        );
        assert_eq!(version_from_final_url("https://example.com/file.tar.gz"), None);
    }

    #[test]
    fn computes_sha256_hex() {
        assert_eq!(
            sha256_hex(b"hello"),
            "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824"
        );
    }
}
