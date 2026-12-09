use serde::Serialize;

use crate::desktop::{self, Desktop, Distro, Environment, PackageManager, Session};
use crate::error::Result;
use crate::output::emit_json;
use crate::storage::{AiProvider, Storage};

#[derive(Debug, Serialize)]
pub struct Report {
    pub session: Session,
    pub desktop: String,
    pub distro: Distro,
    pub checks: Vec<Check>,
}

#[derive(Debug, Serialize)]
pub struct Check {
    pub id: &'static str,
    pub ok: bool,
    /// A failing required check breaks refine/pick on this desktop.
    pub required: bool,
    pub detail: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub fix: Option<String>,
}

/// What the checks look at, gathered up front so `build` stays pure and testable.
pub struct Probe {
    pub env: Environment,
    pub distro: Distro,
    pub has: Box<dyn Fn(&str) -> bool>,
    /// `None` on non-Linux (no DT_NEEDED for libxkbcommon). `Some(ok)` on Linux.
    pub libxkbcommon: Option<bool>,
    pub ydotool_socket: bool,
    pub uinput_writable: bool,
    pub picker: String,
    pub provider: AiProvider,
    pub logged_in: bool,
}

pub fn run(storage: &Storage, json: bool) -> Result<()> {
    let settings = storage.load_settings()?;
    let auth = storage.load_auth()?;
    let probe = Probe {
        env: Environment::current(),
        distro: Distro::current(),
        has: Box::new(desktop::has_program),
        libxkbcommon: cfg!(target_os = "linux").then(libxkbcommon_present),
        ydotool_socket: desktop::ydotool_socket().exists(),
        uinput_writable: uinput_writable(),
        picker: settings.picker.clone(),
        provider: settings.ai_provider.clone(),
        logged_in: auth.is_logged_in(),
    };
    let report = build(&probe);

    if json {
        emit_json(&report);
    } else {
        print_human(&report);
    }
    Ok(())
}

pub fn build(p: &Probe) -> Report {
    let pm = p.distro.package_manager;
    let install = |package: &str| {
        pm.install_command(package)
            .or_else(|| Some(format!("Install `{package}` with your package manager")))
    };
    let wayland = p.env.session == Session::Wayland;
    let hyprland = p.env.desktop.is_hyprland();
    let needs_ydotool = wayland && !hyprland;
    let mut checks = Vec::new();

    if let Some(ok) = p.libxkbcommon {
        let package = match pm {
            PackageManager::Apt => "libxkbcommon0",
            PackageManager::Zypper => "libxkbcommon0",
            _ => "libxkbcommon",
        };
        checks.push(Check {
            id: "libxkbcommon",
            ok,
            required: true,
            detail: if ok {
                "libxkbcommon found".into()
            } else {
                "Required shared library; without it typo cannot start".into()
            },
            fix: (!ok).then(|| install(package)).flatten(),
        });
    }

    if wayland {
        let ok = (p.has)("wl-copy") && (p.has)("wl-paste");
        checks.push(Check {
            id: "wl-clipboard",
            ok,
            required: true,
            detail: if ok {
                "wl-copy and wl-paste found".into()
            } else {
                "Needed to read the selection and write the result on Wayland".into()
            },
            fix: (!ok).then(|| install("wl-clipboard")).flatten(),
        });

        let installed = (p.has)("ydotool");
        checks.push(Check {
            id: "ydotool",
            ok: installed,
            required: needs_ydotool,
            detail: if installed {
                "ydotool found".into()
            } else if hyprland {
                "Optional on Hyprland (Ctrl+C / Ctrl+V are sent through hyprctl)".into()
            } else {
                "Needed to press Ctrl+C / Ctrl+V for you; without it typo reads the primary selection and copies the result".into()
            },
            fix: (!installed).then(|| install("ydotool")).flatten(),
        });

        if installed {
            checks.push(Check {
                id: "ydotoold",
                ok: p.ydotool_socket,
                required: needs_ydotool,
                detail: if p.ydotool_socket {
                    "ydotoold is running".into()
                } else {
                    "The ydotoold daemon is not running".into()
                },
                fix: (!p.ydotool_socket).then(|| match pm {
                    PackageManager::Pacman => "systemctl --user enable --now ydotool".into(),
                    _ => "Run `ydotoold` at login (e.g. a systemd --user service)".into(),
                }),
            });

            checks.push(Check {
                id: "uinput",
                ok: p.uinput_writable,
                required: needs_ydotool,
                detail: if p.uinput_writable {
                    "/dev/uinput is writable".into()
                } else {
                    "ydotoold needs write access to /dev/uinput".into()
                },
                fix: (!p.uinput_writable).then(|| {
                    "echo 'KERNEL==\"uinput\", GROUP=\"input\", MODE=\"0660\", OPTIONS+=\"static_node=uinput\"' | sudo tee /etc/udev/rules.d/80-uinput.rules && sudo usermod -aG input $USER  # then log out and back in".into()
                }),
            });
        }
    }

    if p.env.desktop == Desktop::Omarchy {
        let ok = (p.has)("omarchy-shell");
        checks.push(Check {
            id: "omarchy-shell",
            ok,
            required: false,
            detail: if ok {
                "Status shows in the Omarchy bar".into()
            } else {
                "omarchy-shell not found; falling back to notifications".into()
            },
            fix: None,
        });
    }

    let notify = (p.has)("notify-send");
    let libnotify = match pm {
        PackageManager::Apt => "libnotify-bin",
        PackageManager::Zypper => "libnotify-tools",
        _ => "libnotify",
    };
    checks.push(Check {
        id: "notifications",
        ok: notify,
        required: false,
        detail: if notify {
            "notify-send found".into()
        } else {
            "Without notify-send typo can't show progress outside the terminal".into()
        },
        fix: (!notify).then(|| install(libnotify)).flatten(),
    });

    let picker_program = p.picker.split_whitespace().next().unwrap_or("");
    let picker_ok = !picker_program.is_empty() && (p.has)(picker_program);
    checks.push(Check {
        id: "picker",
        ok: picker_ok,
        required: true,
        detail: if picker_ok {
            format!("Quick pick uses `{}`", p.picker)
        } else {
            format!("Quick pick command `{picker_program}` not found")
        },
        fix: (!picker_ok).then(|| {
            if picker_program == "typo-gui" {
                "Install the Typo desktop app (typo-gui), or run `typo config set picker \"fuzzel --dmenu --prompt {prompt}\"`".into()
            } else {
                format!("Install `{picker_program}` or run `typo config set picker \"<dmenu-compatible command>\"`")
            }
        }),
    });

    let needs_auth = p.provider == AiProvider::Typo;
    checks.push(Check {
        id: "auth",
        ok: p.logged_in || !needs_auth,
        required: needs_auth,
        detail: if p.logged_in {
            "Signed in to Typo Cloud".into()
        } else if needs_auth {
            "Not signed in to Typo Cloud".into()
        } else {
            format!("Using {} (no sign-in needed)", p.provider.as_str())
        },
        fix: (needs_auth && !p.logged_in).then(|| "typo auth login".into()),
    });

    Report {
        session: p.env.session,
        desktop: p.env.desktop.name(),
        distro: p.distro.clone(),
        checks,
    }
}

fn uinput_writable() -> bool {
    std::fs::OpenOptions::new()
        .write(true)
        .open("/dev/uinput")
        .is_ok()
}

fn libxkbcommon_present() -> bool {
    if let Ok(output) = std::process::Command::new("ldconfig").arg("-p").output() {
        let text = String::from_utf8_lossy(&output.stdout);
        if text.contains("libxkbcommon.so") {
            return true;
        }
    }

    [
        "/usr/lib/libxkbcommon.so.0",
        "/usr/lib64/libxkbcommon.so.0",
        "/usr/lib/x86_64-linux-gnu/libxkbcommon.so.0",
        "/usr/lib/aarch64-linux-gnu/libxkbcommon.so.0",
        "/lib/x86_64-linux-gnu/libxkbcommon.so.0",
        "/lib/aarch64-linux-gnu/libxkbcommon.so.0",
    ]
    .iter()
    .any(|path| std::path::Path::new(path).exists())
}

fn print_human(report: &Report) {
    let session = serde_json::to_value(report.session)
        .ok()
        .and_then(|v| v.as_str().map(String::from))
        .unwrap_or_default();
    let pm = serde_json::to_value(report.distro.package_manager)
        .ok()
        .and_then(|v| v.as_str().map(String::from))
        .unwrap_or_default();
    println!("session  {session}");
    println!("desktop  {}", report.desktop);
    println!("distro   {} ({pm})", report.distro.name);
    println!();
    for check in &report.checks {
        let mark = match (check.ok, check.required) {
            (true, _) => "✓",
            (false, true) => "✗",
            (false, false) => "!",
        };
        println!("{mark} {:<14} {}", check.id, check.detail);
        if let Some(fix) = &check.fix {
            println!("  {:<14} {fix}", "");
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn probe(vars: &'static [(&'static str, &'static str)], programs: &'static [&'static str]) -> Probe {
        Probe {
            env: Environment::from_vars(|k| vars.iter().find(|(key, _)| *key == k).map(|(_, v)| v.to_string())),
            distro: Distro::from_os_release("ID=ubuntu\nID_LIKE=debian\n"),
            has: Box::new(move |p| programs.contains(&p)),
            libxkbcommon: Some(true),
            ydotool_socket: false,
            uinput_writable: false,
            picker: "typo-gui --pick -p {prompt}".into(),
            provider: AiProvider::Typo,
            logged_in: false,
        }
    }

    fn check<'a>(report: &'a Report, id: &str) -> Option<&'a Check> {
        report.checks.iter().find(|c| c.id == id)
    }

    #[test]
    fn gnome_wayland_without_tools_suggests_apt_fixes() {
        let report = build(&probe(&[("WAYLAND_DISPLAY", "w"), ("XDG_CURRENT_DESKTOP", "GNOME")], &["ydotool"]));
        assert_eq!(report.desktop, "gnome");

        let wl = check(&report, "wl-clipboard").unwrap();
        assert!(!wl.ok && wl.required);
        assert_eq!(wl.fix.as_deref(), Some("sudo apt install wl-clipboard"));

        let daemon = check(&report, "ydotoold").unwrap();
        assert!(!daemon.ok && daemon.required);

        let notify = check(&report, "notifications").unwrap();
        assert_eq!(notify.fix.as_deref(), Some("sudo apt install libnotify-bin"));

        let auth = check(&report, "auth").unwrap();
        assert_eq!(auth.fix.as_deref(), Some("typo auth login"));
        assert!(!check(&report, "picker").unwrap().ok);
    }

    #[test]
    fn hyprland_does_not_require_ydotool() {
        let report = build(&probe(
            &[("WAYLAND_DISPLAY", "w"), ("HYPRLAND_INSTANCE_SIGNATURE", "x")],
            &["wl-copy", "wl-paste", "typo-gui", "notify-send"],
        ));
        let ydotool = check(&report, "ydotool").unwrap();
        assert!(!ydotool.ok && !ydotool.required);
        assert!(check(&report, "ydotoold").is_none());
        assert!(check(&report, "picker").unwrap().ok);
    }

    #[test]
    fn x11_skips_wayland_checks() {
        let report = build(&probe(&[("DISPLAY", ":0")], &[]));
        assert!(check(&report, "wl-clipboard").is_none());
        assert!(check(&report, "ydotool").is_none());
        assert!(check(&report, "notifications").is_some());
    }

    #[test]
    fn missing_libxkbcommon_is_required_with_apt_fix() {
        let mut p = probe(&[("DISPLAY", ":0")], &[]);
        p.libxkbcommon = Some(false);
        let report = build(&p);
        let lib = check(&report, "libxkbcommon").unwrap();
        assert!(!lib.ok && lib.required);
        assert_eq!(lib.fix.as_deref(), Some("sudo apt install libxkbcommon0"));
    }

    #[test]
    fn non_linux_skips_libxkbcommon_check() {
        let mut p = probe(&[("DISPLAY", ":0")], &[]);
        p.libxkbcommon = None;
        let report = build(&p);
        assert!(check(&report, "libxkbcommon").is_none());
    }
}
