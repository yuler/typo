use std::process::{Command, Stdio};

use crate::desktop::{self, Desktop, Environment};
use crate::error::TypoError;
use crate::storage::{resolve_locale, Settings, StatusMode};
use crate::system::PasteOutcome;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Channel {
    Omarchy,
    Desktop,
    Off,
}

/// Reports refine progress through the Omarchy status bar or freedesktop notifications.
pub struct Notifier {
    channel: Channel,
    zh: bool,
    replace_id: Option<String>,
}

impl Notifier {
    pub fn new(settings: &Settings, env: &Environment, enabled: bool) -> Self {
        let channel = if !enabled || cfg!(not(target_os = "linux")) {
            Channel::Off
        } else {
            choose_channel(
                settings.status,
                &env.desktop,
                desktop::has_program("omarchy-shell"),
                desktop::has_program("notify-send"),
            )
        };
        let locale = resolve_locale(&settings.locale, |key| std::env::var(key).ok());
        Self {
            channel,
            zh: locale.starts_with("zh"),
            replace_id: None,
        }
    }

    pub fn processing(&mut self, command: Option<&str>) {
        match self.channel {
            Channel::Omarchy => omarchy_status("processing"),
            Channel::Desktop => {
                let body = match (command, self.zh) {
                    (Some(cmd), true) => format!("正在处理选中文本 · {cmd}"),
                    (Some(cmd), false) => format!("Refining selection · {cmd}"),
                    (None, true) => "正在处理选中文本…".to_string(),
                    (None, false) => "Refining selection…".to_string(),
                };
                self.send(&body, Urgency::Low, 0, true);
            }
            Channel::Off => {}
        }
    }

    pub fn success(&mut self, outcome: Option<PasteOutcome>) {
        let copied_only = outcome == Some(PasteOutcome::Copied);
        let copied_body = if self.zh {
            "结果已复制，按 Ctrl+V 粘贴"
        } else {
            "Result copied — press Ctrl+V to paste"
        };
        match self.channel {
            Channel::Omarchy => {
                omarchy_status("success");
                if copied_only && desktop::has_program("notify-send") {
                    self.send(copied_body, Urgency::Normal, 6000, false);
                }
            }
            Channel::Desktop => {
                if copied_only {
                    self.send(copied_body, Urgency::Normal, 6000, false);
                } else {
                    let body = if self.zh { "完成" } else { "Done" };
                    self.send(body, Urgency::Low, 1500, true);
                }
            }
            Channel::Off => {}
        }
    }

    pub fn error(&mut self, err: &TypoError) {
        match self.channel {
            Channel::Omarchy => omarchy_status("error"),
            Channel::Desktop => {
                let body = match (err, self.zh) {
                    (TypoError::EmptySelection, true) => "没有选中文本".to_string(),
                    (TypoError::EmptySelection, false) => "No text selected".to_string(),
                    _ => err.to_string(),
                };
                self.send(&body, Urgency::Critical, 6000, false);
            }
            Channel::Off => {}
        }
    }

    fn send(&mut self, body: &str, urgency: Urgency, timeout_ms: u32, transient: bool) {
        let mut args: Vec<String> = vec![
            "--app-name=typo".into(),
            "--icon=typo".into(),
            format!("--urgency={}", urgency.as_str()),
        ];
        if timeout_ms > 0 {
            args.push(format!("--expire-time={timeout_ms}"));
        }
        if transient {
            args.push("--transient".into());
        }
        args.push("--print-id".into());
        if let Some(id) = &self.replace_id {
            args.push(format!("--replace-id={id}"));
        }
        args.push("typo".into());
        args.push(body.into());

        let output = Command::new("notify-send")
            .args(&args)
            .stderr(Stdio::null())
            .output();
        match output {
            Ok(out) if out.status.success() => {
                let id = String::from_utf8_lossy(&out.stdout).trim().to_string();
                if !id.is_empty() {
                    self.replace_id = Some(id);
                }
            }
            // libnotify < 0.7.9 lacks --print-id / --replace-id / --transient.
            _ => {
                let _ = Command::new("notify-send")
                    .args(["--app-name=typo", "--icon=typo", "typo", body])
                    .stdout(Stdio::null())
                    .stderr(Stdio::null())
                    .status();
            }
        }
    }
}

#[derive(Debug, Clone, Copy)]
enum Urgency {
    Low,
    Normal,
    Critical,
}

impl Urgency {
    fn as_str(&self) -> &'static str {
        match self {
            Urgency::Low => "low",
            Urgency::Normal => "normal",
            Urgency::Critical => "critical",
        }
    }
}

fn choose_channel(mode: StatusMode, desktop: &Desktop, omarchy_shell: bool, notify_send: bool) -> Channel {
    match mode {
        StatusMode::Off => Channel::Off,
        StatusMode::Auto if *desktop == Desktop::Omarchy && omarchy_shell => Channel::Omarchy,
        StatusMode::Auto | StatusMode::Notify if notify_send => Channel::Desktop,
        _ => Channel::Off,
    }
}

fn omarchy_status(status: &str) {
    let _ = Command::new("omarchy-shell")
        .args(["-q", "typo", "setStatus", status])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn channel_follows_status_mode_and_desktop() {
        assert_eq!(choose_channel(StatusMode::Auto, &Desktop::Omarchy, true, true), Channel::Omarchy);
        assert_eq!(choose_channel(StatusMode::Auto, &Desktop::Omarchy, false, true), Channel::Desktop);
        assert_eq!(choose_channel(StatusMode::Auto, &Desktop::Gnome, true, true), Channel::Desktop);
        assert_eq!(choose_channel(StatusMode::Notify, &Desktop::Omarchy, true, true), Channel::Desktop);
        assert_eq!(choose_channel(StatusMode::Auto, &Desktop::Kde, false, false), Channel::Off);
        assert_eq!(choose_channel(StatusMode::Off, &Desktop::Omarchy, true, true), Channel::Off);
    }
}
