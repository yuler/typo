use std::process::Command;

fn resolve_version() -> (String, bool) {
    if let Ok(version) = std::env::var("TYPO_VERSION") {
        let trimmed = version.trim().trim_start_matches('v');
        if !trimmed.is_empty() {
            return (trimmed.to_string(), false);
        }
    }

    let base = resolve_git_tag_version()
        .or_else(|| std::env::var("CARGO_PKG_VERSION").ok())
        .unwrap_or_else(|| "0.0.0".to_string());

    (format!("{base}-local"), true)
}

fn resolve_git_tag_version() -> Option<String> {
    let output = Command::new("git")
        .args(["tag", "--list", "v[0-9]*.[0-9]*.[0-9]*", "--sort=-v:refname"])
        .output()
        .ok()?;
    if !output.status.success() {
        return None;
    }

    let stdout = String::from_utf8_lossy(&output.stdout);
    for line in stdout.lines() {
        let candidate = line.trim();
        if let Some(ver) = candidate.strip_prefix('v') {
            let parts: Vec<&str> = ver.split('.').collect();
            if parts.len() == 3
                && parts
                    .iter()
                    .all(|p| !p.is_empty() && p.chars().all(|c| c.is_ascii_digit()))
            {
                return Some(ver.to_string());
            }
        }
    }

    None
}

fn main() {
    println!("cargo:rerun-if-env-changed=TYPO_VERSION");
    let (version, is_local) = resolve_version();
    println!("cargo:rustc-env=TYPO_APP_VERSION={version}");
    println!(
        "cargo:rustc-env=TYPO_BUILD_LOCAL={}",
        if is_local { "1" } else { "0" }
    );
}
