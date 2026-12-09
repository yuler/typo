use std::path::{Path, PathBuf};

use serde::Serialize;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "lowercase")]
pub enum Session {
    Wayland,
    X11,
    Unknown,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "lowercase")]
pub enum Desktop {
    Omarchy,
    Hyprland,
    Sway,
    Gnome,
    Kde,
    Other(String),
    Unknown,
}

impl Desktop {
    pub fn is_hyprland(&self) -> bool {
        matches!(self, Desktop::Omarchy | Desktop::Hyprland)
    }

    pub fn name(&self) -> String {
        match self {
            Desktop::Omarchy => "omarchy".into(),
            Desktop::Hyprland => "hyprland".into(),
            Desktop::Sway => "sway".into(),
            Desktop::Gnome => "gnome".into(),
            Desktop::Kde => "kde".into(),
            Desktop::Other(name) => name.to_lowercase(),
            Desktop::Unknown => "unknown".into(),
        }
    }
}

#[derive(Debug, Clone)]
pub struct Environment {
    pub session: Session,
    pub desktop: Desktop,
}

impl Environment {
    pub fn current() -> Self {
        Self::from_vars(|key| std::env::var(key).ok().filter(|v| !v.is_empty()))
    }

    pub fn from_vars(var: impl Fn(&str) -> Option<String>) -> Self {
        Self {
            session: detect_session(&var),
            desktop: detect_desktop(&var),
        }
    }

    pub fn is_wayland(&self) -> bool {
        self.session == Session::Wayland
    }
}

fn detect_session(var: &impl Fn(&str) -> Option<String>) -> Session {
    if !cfg!(target_os = "linux") {
        return Session::Unknown;
    }
    let session_type = var("XDG_SESSION_TYPE").unwrap_or_default();
    if var("WAYLAND_DISPLAY").is_some() || session_type.eq_ignore_ascii_case("wayland") {
        Session::Wayland
    } else if var("DISPLAY").is_some() || session_type.eq_ignore_ascii_case("x11") {
        Session::X11
    } else {
        Session::Unknown
    }
}

fn detect_desktop(var: &impl Fn(&str) -> Option<String>) -> Desktop {
    if var("HYPRLAND_INSTANCE_SIGNATURE").is_some() {
        return if var("OMARCHY_PATH").is_some() {
            Desktop::Omarchy
        } else {
            Desktop::Hyprland
        };
    }
    if var("SWAYSOCK").is_some() {
        return Desktop::Sway;
    }

    let current = var("XDG_CURRENT_DESKTOP")
        .or_else(|| var("XDG_SESSION_DESKTOP"))
        .or_else(|| var("DESKTOP_SESSION"))
        .unwrap_or_default();
    let names: Vec<String> = current
        .split(':')
        .map(|s| s.trim().to_ascii_lowercase())
        .filter(|s| !s.is_empty())
        .collect();

    if names.iter().any(|n| n == "gnome" || n.ends_with("-gnome")) {
        Desktop::Gnome
    } else if names.iter().any(|n| n == "kde" || n == "plasma") {
        Desktop::Kde
    } else if names.iter().any(|n| n == "hyprland") {
        Desktop::Hyprland
    } else if names.iter().any(|n| n == "sway") {
        Desktop::Sway
    } else if let Some(first) = names.first() {
        Desktop::Other(first.clone())
    } else {
        Desktop::Unknown
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize)]
#[serde(rename_all = "lowercase")]
pub enum PackageManager {
    Pacman,
    Apt,
    Dnf,
    Zypper,
    Unknown,
}

impl PackageManager {
    pub fn install_command(&self, package: &str) -> Option<String> {
        match self {
            PackageManager::Pacman => Some(format!("sudo pacman -S --needed {package}")),
            PackageManager::Apt => Some(format!("sudo apt install {package}")),
            PackageManager::Dnf => Some(format!("sudo dnf install {package}")),
            PackageManager::Zypper => Some(format!("sudo zypper install {package}")),
            PackageManager::Unknown => None,
        }
    }
}

#[derive(Debug, Clone, Serialize)]
pub struct Distro {
    pub id: String,
    pub name: String,
    pub package_manager: PackageManager,
}

impl Distro {
    pub fn current() -> Self {
        let content = std::fs::read_to_string("/etc/os-release")
            .or_else(|_| std::fs::read_to_string("/usr/lib/os-release"))
            .unwrap_or_default();
        Self::from_os_release(&content)
    }

    pub fn from_os_release(content: &str) -> Self {
        let field = |key: &str| {
            content.lines().find_map(|line| {
                let (k, v) = line.split_once('=')?;
                (k.trim() == key).then(|| v.trim().trim_matches('"').trim_matches('\'').to_string())
            })
        };
        let id = field("ID").unwrap_or_else(|| "unknown".into());
        let name = field("PRETTY_NAME").or_else(|| field("NAME")).unwrap_or_else(|| id.clone());
        let mut family = vec![id.clone()];
        family.extend(field("ID_LIKE").unwrap_or_default().split_whitespace().map(String::from));

        let package_manager = if family.iter().any(|f| f == "arch") {
            PackageManager::Pacman
        } else if family.iter().any(|f| f == "debian" || f == "ubuntu") {
            PackageManager::Apt
        } else if family.iter().any(|f| f == "fedora" || f == "rhel") {
            PackageManager::Dnf
        } else if family.iter().any(|f| f.contains("suse")) {
            PackageManager::Zypper
        } else {
            PackageManager::Unknown
        };

        Self { id, name, package_manager }
    }
}

pub fn find_in_path(program: &str) -> Option<PathBuf> {
    if program.contains('/') {
        let path = PathBuf::from(program);
        return is_executable(&path).then_some(path);
    }
    let paths = std::env::var_os("PATH")?;
    std::env::split_paths(&paths)
        .map(|dir| dir.join(program))
        .find(|candidate| is_executable(candidate))
}

pub fn has_program(program: &str) -> bool {
    find_in_path(program).is_some()
}

fn is_executable(path: &Path) -> bool {
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        path.metadata()
            .map(|m| m.is_file() && m.permissions().mode() & 0o111 != 0)
            .unwrap_or(false)
    }
    #[cfg(not(unix))]
    {
        path.is_file()
    }
}

/// Socket ydotool talks to; ydotoold must be listening here for key injection to work.
pub fn ydotool_socket() -> PathBuf {
    if let Some(path) = std::env::var_os("YDOTOOL_SOCKET").filter(|v| !v.is_empty()) {
        return PathBuf::from(path);
    }
    if let Some(runtime) = std::env::var_os("XDG_RUNTIME_DIR").filter(|v| !v.is_empty()) {
        let candidate = PathBuf::from(runtime).join(".ydotool_socket");
        if candidate.exists() {
            return candidate;
        }
    }
    PathBuf::from("/tmp/.ydotool_socket")
}

pub fn ydotool_ready() -> bool {
    has_program("ydotool") && ydotool_socket().exists()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashMap;

    fn env(pairs: &[(&str, &str)]) -> Environment {
        let map: HashMap<String, String> =
            pairs.iter().map(|(k, v)| (k.to_string(), v.to_string())).collect();
        Environment::from_vars(|key| map.get(key).cloned())
    }

    #[test]
    fn detects_desktops() {
        let omarchy = env(&[
            ("WAYLAND_DISPLAY", "wayland-1"),
            ("HYPRLAND_INSTANCE_SIGNATURE", "abc"),
            ("OMARCHY_PATH", "/x"),
        ]);
        assert_eq!(omarchy.desktop, Desktop::Omarchy);
        assert!(omarchy.desktop.is_hyprland());

        let gnome = env(&[("XDG_SESSION_TYPE", "wayland"), ("XDG_CURRENT_DESKTOP", "ubuntu:GNOME")]);
        assert_eq!(gnome.desktop, Desktop::Gnome);
        assert!(gnome.is_wayland());

        let kde = env(&[("WAYLAND_DISPLAY", "w"), ("XDG_CURRENT_DESKTOP", "KDE")]);
        assert_eq!(kde.desktop, Desktop::Kde);

        let sway = env(&[("WAYLAND_DISPLAY", "w"), ("SWAYSOCK", "/run/sway")]);
        assert_eq!(sway.desktop, Desktop::Sway);

        let xfce = env(&[("DISPLAY", ":0"), ("XDG_CURRENT_DESKTOP", "XFCE")]);
        assert_eq!(xfce.desktop, Desktop::Other("xfce".into()));
        assert_eq!(xfce.session, Session::X11);

        assert_eq!(env(&[]).desktop, Desktop::Unknown);
        assert_eq!(env(&[]).session, Session::Unknown);
    }

    #[test]
    fn detects_package_manager_from_os_release() {
        let ubuntu = Distro::from_os_release("ID=ubuntu\nID_LIKE=debian\nPRETTY_NAME=\"Ubuntu 24.04 LTS\"\n");
        assert_eq!(ubuntu.package_manager, PackageManager::Apt);
        assert_eq!(ubuntu.name, "Ubuntu 24.04 LTS");

        let endeavour = Distro::from_os_release("ID=endeavouros\nID_LIKE=arch\n");
        assert_eq!(endeavour.package_manager, PackageManager::Pacman);

        let fedora = Distro::from_os_release("ID=fedora\nNAME=Fedora Linux\n");
        assert_eq!(fedora.package_manager, PackageManager::Dnf);

        let alma = Distro::from_os_release("ID=\"almalinux\"\nID_LIKE=\"rhel centos fedora\"\n");
        assert_eq!(alma.package_manager, PackageManager::Dnf);

        let tumbleweed = Distro::from_os_release("ID=\"opensuse-tumbleweed\"\nID_LIKE=\"opensuse suse\"\n");
        assert_eq!(tumbleweed.package_manager, PackageManager::Zypper);

        assert_eq!(Distro::from_os_release("").package_manager, PackageManager::Unknown);
    }
}
