use std::process::Command;

fn resolve_version() -> String {
    if let Ok(version) = std::env::var("TYPO_VERSION") {
        let trimmed = version.trim().trim_start_matches('v');
        if !trimmed.is_empty() {
            return trimmed.to_string();
        }
    }

    if let Ok(output) = Command::new("git")
        .args(["tag", "--list", "v[0-9]*.[0-9]*.[0-9]*", "--sort=-v:refname"])
        .output()
    {
        if output.status.success() {
            let stdout = String::from_utf8_lossy(&output.stdout);
            for line in stdout.lines() {
                let candidate = line.trim();
                if let Some(ver) = candidate.strip_prefix('v') {
                    let parts: Vec<&str> = ver.split('.').collect();
                    if parts.len() == 3 && parts.iter().all(|p| !p.is_empty() && p.chars().all(|c| c.is_ascii_digit())) {
                        return ver.to_string();
                    }
                }
            }
        }
    }

    std::env::var("CARGO_PKG_VERSION").unwrap_or_else(|_| "0.0.0".to_string())
}

fn main() {
    println!("cargo:rerun-if-env-changed=TYPO_VERSION");
    println!("cargo:rustc-env=TYPO_APP_VERSION={}", resolve_version());
    tauri_build::build()
}
