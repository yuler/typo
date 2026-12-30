use std::fs;
use std::io::{self, Write};
use std::path::{Path, PathBuf};

use clap::CommandFactory;
use serde::Serialize;

use crate::cli::{Cli, CompletionShell};
use crate::error::{Result, TypoError};
use crate::output::emit_json;

const MARKER_START: &str = "# >>> typo completion >>>";
const MARKER_END: &str = "# <<< typo completion <<<";

#[derive(Serialize)]
struct CompletionActionOutput<'a> {
    action: &'a str,
    shell: &'a str,
    path: String,
    changed: bool,
}

pub fn generate(shell: CompletionShell) -> Result<()> {
    let mut cmd = Cli::command();
    let mut buf = Vec::new();
    clap_complete::generate(shell.to_clap_shell(), &mut cmd, "typo", &mut buf);
    let mut stdout = io::stdout().lock();
    if let Err(err) = stdout.write_all(&buf) {
        if err.kind() != io::ErrorKind::BrokenPipe {
            return Err(err.into());
        }
    }
    Ok(())
}

pub fn install(shell: Option<CompletionShell>, json: bool) -> Result<()> {
    let shell = match shell {
        Some(s) => s,
        None => detect_shell()?,
    };
    let path = rc_path(shell)?;
    let changed = install_into_path(shell, &path)?;

    if json {
        emit_json(&CompletionActionOutput {
            action: "install",
            shell: shell.as_str(),
            path: path.to_string_lossy().into_owned(),
            changed,
        });
    } else if changed {
        println!(
            "Installed {} completion in {}",
            shell.as_str(),
            path.display()
        );
        println!(
            "Restart your shell or run `{}` to enable it.",
            reload_hint(shell, &path)
        );
    } else {
        println!(
            "{} completion is already installed in {}",
            shell.as_str(),
            path.display()
        );
    }

    Ok(())
}

pub fn uninstall(shell: Option<CompletionShell>, json: bool) -> Result<()> {
    let shell = match shell {
        Some(s) => s,
        None => detect_shell()?,
    };
    let path = rc_path(shell)?;
    let changed = uninstall_from_path(&path)?;

    if json {
        emit_json(&CompletionActionOutput {
            action: "uninstall",
            shell: shell.as_str(),
            path: path.to_string_lossy().into_owned(),
            changed,
        });
    } else if changed {
        println!(
            "Removed {} completion from {}",
            shell.as_str(),
            path.display()
        );
    } else {
        println!(
            "No {} completion block found in {}",
            shell.as_str(),
            path.display()
        );
    }

    Ok(())
}

fn detect_shell() -> Result<CompletionShell> {
    if let Ok(shell_env) = std::env::var("SHELL") {
        if let Some(detected) = parse_shell_path(&shell_env) {
            return Ok(detected);
        }
    }

    if std::env::var_os("PSModulePath").is_some() {
        return Ok(CompletionShell::Powershell);
    }

    Err(TypoError::InvalidInput(
        "Could not detect shell from $SHELL. Specify one explicitly: bash, zsh, fish, powershell."
            .to_string(),
    ))
}

fn parse_shell_path(value: &str) -> Option<CompletionShell> {
    let trimmed = value.trim();
    if trimmed.is_empty() {
        return None;
    }
    let name = Path::new(trimmed)
        .file_name()
        .and_then(|n| n.to_str())
        .unwrap_or(trimmed)
        .to_ascii_lowercase();
    let name = name.strip_suffix(".exe").unwrap_or(&name);

    match name {
        "bash" => Some(CompletionShell::Bash),
        "zsh" => Some(CompletionShell::Zsh),
        "fish" => Some(CompletionShell::Fish),
        "pwsh" | "powershell" => Some(CompletionShell::Powershell),
        _ => None,
    }
}

fn rc_path(shell: CompletionShell) -> Result<PathBuf> {
    let home = dirs::home_dir().ok_or_else(|| {
        TypoError::Config("Could not determine home directory for shell config".to_string())
    })?;

    match shell {
        CompletionShell::Bash => {
            let bashrc = home.join(".bashrc");
            if cfg!(target_os = "macos") && !bashrc.exists() {
                Ok(home.join(".bash_profile"))
            } else {
                Ok(bashrc)
            }
        }
        CompletionShell::Zsh => {
            if let Ok(zdotdir) = std::env::var("ZDOTDIR") {
                if !zdotdir.trim().is_empty() {
                    return Ok(PathBuf::from(zdotdir).join(".zshrc"));
                }
            }
            Ok(home.join(".zshrc"))
        }
        CompletionShell::Fish => {
            if let Ok(xdg) = std::env::var("XDG_CONFIG_HOME") {
                if !xdg.trim().is_empty() {
                    return Ok(PathBuf::from(xdg).join("fish/config.fish"));
                }
            }
            Ok(home.join(".config/fish/config.fish"))
        }
        CompletionShell::Powershell => {
            if let Ok(profile) = std::env::var("PROFILE") {
                if !profile.trim().is_empty() {
                    return Ok(PathBuf::from(profile));
                }
            }
            if cfg!(target_os = "windows") {
                let docs = dirs::document_dir().unwrap_or_else(|| home.join("Documents"));
                Ok(docs.join("PowerShell/Microsoft.PowerShell_profile.ps1"))
            } else {
                let config = std::env::var("XDG_CONFIG_HOME")
                    .ok()
                    .filter(|v| !v.trim().is_empty())
                    .map(PathBuf::from)
                    .unwrap_or_else(|| home.join(".config"));
                Ok(config.join("powershell/Microsoft.PowerShell_profile.ps1"))
            }
        }
    }
}

fn snippet(shell: CompletionShell) -> String {
    let body = match shell {
        CompletionShell::Bash => {
            "if command -v typo >/dev/null 2>&1; then\n  eval \"$(typo completion generate bash)\"\nfi"
        }
        CompletionShell::Zsh => {
            "if command -v typo >/dev/null 2>&1; then\n  (( $+functions[compdef] )) || { autoload -Uz compinit && compinit; }\n  eval \"$(typo completion generate zsh)\"\nfi"
        }
        CompletionShell::Fish => {
            "if type -q typo\n  typo completion generate fish | source\nend"
        }
        CompletionShell::Powershell => {
            "if (Get-Command typo -ErrorAction SilentlyContinue) {\n  typo completion generate powershell | Out-String | Invoke-Expression\n}"
        }
    };

    format!("{MARKER_START}\n{body}\n{MARKER_END}")
}

fn reload_hint(shell: CompletionShell, path: &Path) -> String {
    match shell {
        CompletionShell::Bash | CompletionShell::Zsh | CompletionShell::Fish => {
            format!("source {}", path.display())
        }
        CompletionShell::Powershell => format!(". \"{}\"", path.display()),
    }
}

fn install_into_path(shell: CompletionShell, path: &Path) -> Result<bool> {
    let existing = if path.exists() {
        fs::read_to_string(path)?
    } else {
        String::new()
    };

    let (updated, changed) = upsert_block(&existing, &snippet(shell));
    if !changed {
        return Ok(false);
    }

    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent)?;
    }
    fs::write(path, updated)?;
    Ok(true)
}

fn uninstall_from_path(path: &Path) -> Result<bool> {
    if !path.exists() {
        return Ok(false);
    }
    let existing = fs::read_to_string(path)?;
    let (updated, changed) = remove_block(&existing);
    if !changed {
        return Ok(false);
    }
    fs::write(path, updated)?;
    Ok(true)
}

fn find_block_range(content: &str) -> Option<(usize, usize)> {
    let start = content.find(MARKER_START)?;
    let after_start = start + MARKER_START.len();
    let rel_end = content[after_start..].find(MARKER_END)?;
    let end = after_start + rel_end + MARKER_END.len();
    Some((start, end))
}

fn upsert_block(existing: &str, block: &str) -> (String, bool) {
    if let Some((start, end)) = find_block_range(existing) {
        let mut out = String::with_capacity(existing.len() + block.len());
        out.push_str(&existing[..start]);
        out.push_str(block);
        out.push_str(&existing[end..]);
        let changed = out != existing;
        return (out, changed);
    }

    let mut out = String::with_capacity(existing.len() + block.len() + 3);
    if existing.is_empty() {
        out.push_str(block);
        out.push('\n');
    } else {
        out.push_str(existing);
        if !existing.ends_with('\n') {
            out.push('\n');
        }
        if !existing.ends_with("\n\n") {
            out.push('\n');
        }
        out.push_str(block);
        out.push('\n');
    }
    (out, true)
}

fn remove_block(existing: &str) -> (String, bool) {
    let Some((start, end)) = find_block_range(existing) else {
        return (existing.to_string(), false);
    };

    let before = &existing[..start];
    let after = &existing[end..];
    let after = after.strip_prefix("\r\n").or_else(|| after.strip_prefix('\n')).unwrap_or(after);

    let trimmed_before = before
        .strip_suffix("\r\n\r\n")
        .or_else(|| before.strip_suffix("\n\n"))
        .map(|s| format!("{s}\n"))
        .unwrap_or_else(|| before.to_string());

    let mut out = String::with_capacity(trimmed_before.len() + after.len());
    out.push_str(&trimmed_before);
    out.push_str(after);
    (out, true)
}

#[cfg(test)]
mod tests {
    use super::*;
    use clap::Parser;
    use tempfile::TempDir;

    #[test]
    fn parses_shell_from_path() {
        assert_eq!(parse_shell_path("/bin/bash"), Some(CompletionShell::Bash));
        assert_eq!(parse_shell_path("/opt/homebrew/bin/zsh"), Some(CompletionShell::Zsh));
        assert_eq!(parse_shell_path("/usr/bin/fish"), Some(CompletionShell::Fish));
        assert_eq!(parse_shell_path("pwsh.exe"), Some(CompletionShell::Powershell));
        assert_eq!(parse_shell_path("/bin/sh"), None);
    }

    #[test]
    fn install_is_idempotent_and_uninstall_restores_content() {
        let dir = TempDir::new().unwrap();
        let rc = dir.path().join(".zshrc");
        let original = "export PATH=\"$HOME/.local/bin:$PATH\"\n";
        fs::write(&rc, original).unwrap();

        assert!(install_into_path(CompletionShell::Zsh, &rc).unwrap());
        let installed = fs::read_to_string(&rc).unwrap();
        assert!(installed.contains(MARKER_START));
        assert!(installed.contains("typo completion generate zsh"));
        assert!(installed.contains(MARKER_END));

        // Second install is a no-op.
        assert!(!install_into_path(CompletionShell::Zsh, &rc).unwrap());
        assert_eq!(fs::read_to_string(&rc).unwrap(), installed);

        // Uninstall removes the block cleanly and preserves original content.
        assert!(uninstall_from_path(&rc).unwrap());
        assert_eq!(fs::read_to_string(&rc).unwrap(), original);

        // Second uninstall is a no-op.
        assert!(!uninstall_from_path(&rc).unwrap());
    }

    #[test]
    fn install_updates_stale_block_in_place() {
        let dir = TempDir::new().unwrap();
        let rc = dir.path().join("config.fish");
        let stale = format!("set -gx EDITOR nvim\n\n{MARKER_START}\nold line\n{MARKER_END}\n\necho hi\n");
        fs::write(&rc, &stale).unwrap();

        assert!(install_into_path(CompletionShell::Fish, &rc).unwrap());
        let updated = fs::read_to_string(&rc).unwrap();
        assert!(updated.contains("set -gx EDITOR nvim"));
        assert!(updated.contains("typo completion generate fish | source"));
        assert!(updated.contains("echo hi"));
        assert!(!updated.contains("old line"));
    }

    #[test]
    fn singular_commands_and_aliases_parse() {
        assert!(Cli::try_parse_from(["typo", "prompt", "list"]).is_ok());
        assert!(Cli::try_parse_from(["typo", "prompts", "list"]).is_ok());
        assert!(Cli::try_parse_from(["typo", "flashcard", "daily"]).is_ok());
        assert!(Cli::try_parse_from(["typo", "flashcards", "daily"]).is_ok());
        assert!(Cli::try_parse_from(["typo", "update", "--check"]).is_ok());
        assert!(Cli::try_parse_from(["typo", "upgrade", "--check"]).is_ok());
        assert!(Cli::try_parse_from(["typo", "completion", "install"]).is_ok());
        assert!(Cli::try_parse_from(["typo", "completions", "generate", "zsh"]).is_ok());
    }
}
