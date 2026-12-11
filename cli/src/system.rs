use std::io::Write;
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

use enigo::Keyboard;

use crate::desktop::{self, Desktop, Environment};
use crate::error::{Result, TypoError};

/// Sentinel written before simulated Ctrl+C so we can tell "copy failed,
/// clipboard unchanged" from "copy succeeded".
const SELECTION_CLIPBOARD_SENTINEL: &str = "\u{FEFF}\u{200B}typo-sel\u{200B}";

// Linux input-event-codes.h — used by ydotool 1.0+ (`keycode:pressed`).
const KEY_A: u16 = 30;
const KEY_C: u16 = 46;
const KEY_V: u16 = 47;
const KEY_LEFTCTRL: u16 = 29;
const KEY_LEFTSHIFT: u16 = 42;
const KEY_LEFTALT: u16 = 56;
const KEY_LEFTMETA: u16 = 125;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PasteOutcome {
    Pasted,
    /// No way to simulate Ctrl+V here: the result was left on the clipboard instead.
    Copied,
}

/// Window that had focus when typo was triggered, so it can be refocused after a picker.
#[derive(Debug, Clone, Default)]
pub struct FocusedWindow {
    pub app: Option<String>,
    pub id: Option<String>,
}

pub fn capture_selection(autoselect: bool) -> Result<String> {
    let env = Environment::current();
    if env.is_wayland() {
        if let Some(text) = capture_wayland(&env) {
            return Ok(text);
        }
        if autoselect && can_inject_keys(&env) && select_all_wayland(&env) {
            std::thread::sleep(Duration::from_millis(80));
            if let Some(text) = capture_wayland(&env) {
                return Ok(text);
            }
        }
        return Err(TypoError::EmptySelection);
    }

    if let Some(text) = capture_non_wayland() {
        return Ok(text);
    }
    if autoselect && enigo_select_all().is_ok() {
        std::thread::sleep(Duration::from_millis(80));
        if let Some(text) = capture_non_wayland() {
            return Ok(text);
        }
    }
    Err(TypoError::EmptySelection)
}

pub fn copy_to_clipboard(text: &str) -> Result<()> {
    if Environment::current().is_wayland() {
        if wl_copy_text(text) {
            return Ok(());
        }
        return Err(TypoError::System(
            "Failed to write clipboard via wl-copy (is wl-clipboard installed?)".into(),
        ));
    }

    let mut clipboard =
        arboard::Clipboard::new().map_err(|e| TypoError::System(e.to_string()))?;
    clipboard
        .set_text(text.to_string())
        .map_err(|e| TypoError::System(e.to_string()))
}

pub fn paste_text(text: &str) -> Result<PasteOutcome> {
    let env = Environment::current();
    if env.is_wayland() {
        return paste_wayland(&env, text);
    }

    let mut clipboard =
        arboard::Clipboard::new().map_err(|e| TypoError::System(e.to_string()))?;
    let previous = clipboard.get_text().ok();
    clipboard
        .set_text(text.to_string())
        .map_err(|e| TypoError::System(e.to_string()))?;

    std::thread::sleep(Duration::from_millis(50));
    if enigo_paste().is_err() {
        return Ok(PasteOutcome::Copied);
    }
    std::thread::sleep(Duration::from_millis(50));

    if let Some(prev) = previous.filter(|s| !s.is_empty()) {
        let _ = clipboard.set_text(prev);
    }
    Ok(PasteOutcome::Pasted)
}

/// Whether typo can simulate key presses (Ctrl+C / Ctrl+V) in the focused window.
pub fn can_inject_keys(env: &Environment) -> bool {
    if !env.is_wayland() {
        return true;
    }
    env.desktop.is_hyprland() || desktop::ydotool_ready()
}

pub fn focused_window(env: &Environment) -> FocusedWindow {
    match env.desktop {
        Desktop::Omarchy | Desktop::Hyprland => {
            let Some(window) = hyprland_active_window() else {
                return FocusedWindow::default();
            };
            FocusedWindow {
                app: window
                    .get("class")
                    .and_then(|v| v.as_str())
                    .map(display_app_name),
                id: window.get("address").and_then(|v| v.as_str()).map(String::from),
            }
        }
        Desktop::Sway => {
            let Some(node) = sway_focused_node() else {
                return FocusedWindow::default();
            };
            let app = node
                .get("app_id")
                .and_then(|v| v.as_str())
                .or_else(|| {
                    node.pointer("/window_properties/class")
                        .and_then(|v| v.as_str())
                })
                .map(display_app_name);
            FocusedWindow {
                app,
                id: node.get("id").and_then(|v| v.as_i64()).map(|id| id.to_string()),
            }
        }
        _ => FocusedWindow::default(),
    }
}

pub fn refocus(env: &Environment, window: &FocusedWindow) {
    let Some(id) = window.id.as_deref() else {
        return;
    };
    match env.desktop {
        Desktop::Omarchy | Desktop::Hyprland => {
            let lua = format!("hl.dispatch(hl.dsp.focus({{ window = \"address:{id}\" }}))");
            if !hyprctl_repl(&lua) {
                let _ = quiet(Command::new("hyprctl").args([
                    "dispatch",
                    "focuswindow",
                    &format!("address:{id}"),
                ]));
            }
        }
        Desktop::Sway => {
            let _ = quiet(Command::new("swaymsg").arg(format!("[con_id={id}] focus")));
        }
        _ => {}
    }
}

/// "org.gnome.TextEditor" → "TextEditor", "firefox" → "Firefox".
fn display_app_name(class: &str) -> String {
    let base = class.rsplit('.').next().unwrap_or(class);
    let mut chars = base.chars();
    match chars.next() {
        Some(first) => first.to_uppercase().chain(chars).collect(),
        None => class.to_string(),
    }
}

// ---------- Wayland ----------

fn capture_wayland(env: &Environment) -> Option<String> {
    if can_inject_keys(env) {
        if let Some(text) = copy_selection_via_shortcut(env) {
            return Some(text);
        }
    }
    if let Some(text) = wl_paste_args(&["--primary", "--no-newline", "--type", "text"]) {
        if !text.trim().is_empty() {
            return Some(text);
        }
    }
    copyq_selection()
}

fn copy_selection_via_shortcut(env: &Environment) -> Option<String> {
    let xwayland = focused_xwayland(env);
    let previous_clipboard = read_clipboard_wayland(xwayland);
    let _ = wl_copy_text(SELECTION_CLIPBOARD_SENTINEL);
    std::thread::sleep(Duration::from_millis(40));

    let copied = if copy_shortcut(env) {
        read_copied_text_after_shortcut(xwayland, Duration::from_millis(1000))
    } else {
        None
    };

    if let Some(previous) = previous_clipboard.as_deref() {
        let _ = wl_copy_text(previous);
    }

    copied.filter(|t| t != SELECTION_CLIPBOARD_SENTINEL && !t.trim().is_empty())
}

fn paste_wayland(env: &Environment, text: &str) -> Result<PasteOutcome> {
    let xwayland = focused_xwayland(env);
    let previous = read_clipboard_wayland(xwayland);

    if !wl_copy_text(text) {
        return Err(TypoError::System(
            "Failed to write clipboard via wl-copy (is wl-clipboard installed?)".into(),
        ));
    }

    std::thread::sleep(Duration::from_millis(50));

    let pasted = copyq_paste() || (can_inject_keys(env) && paste_shortcut(env));
    if !pasted {
        return Ok(PasteOutcome::Copied);
    }

    std::thread::sleep(Duration::from_millis(80));

    if let Some(prev) = previous.filter(|s| !s.is_empty()) {
        let _ = wl_copy_text(&prev);
    }

    Ok(PasteOutcome::Pasted)
}

fn copy_shortcut(env: &Environment) -> bool {
    let ydotool = desktop::ydotool_ready();
    if ydotool {
        ydotool_release_modifiers();
        std::thread::sleep(Duration::from_millis(50));
    }

    if env.desktop == Desktop::Omarchy && ydotool && omarchy_super_shortcut(KEY_C) {
        return true;
    }

    let terminal = focused_terminal(env);
    if env.desktop.is_hyprland() {
        let mods = if terminal { "CTRL + SHIFT" } else { "CTRL" };
        if hyprland_tap(mods, "C") {
            return true;
        }
    }

    if !ydotool {
        return false;
    }
    let chord: &[(u16, u8)] = if terminal {
        &[
            (KEY_LEFTCTRL, 1),
            (KEY_LEFTSHIFT, 1),
            (KEY_C, 1),
            (KEY_C, 0),
            (KEY_LEFTSHIFT, 0),
            (KEY_LEFTCTRL, 0),
        ]
    } else {
        &[(KEY_LEFTCTRL, 1), (KEY_C, 1), (KEY_C, 0), (KEY_LEFTCTRL, 0)]
    };
    ydotool_chord(chord) || ydotool_key(&["CTRL+c"])
}

fn paste_shortcut(env: &Environment) -> bool {
    let ydotool = desktop::ydotool_ready();
    if ydotool {
        ydotool_release_modifiers();
    }

    if env.desktop == Desktop::Omarchy && ydotool && omarchy_super_shortcut(KEY_V) {
        return true;
    }
    if env.desktop.is_hyprland() && hyprland_tap("CTRL", "V") {
        return true;
    }

    ydotool
        && (ydotool_chord(&[(KEY_LEFTCTRL, 1), (KEY_V, 1), (KEY_V, 0), (KEY_LEFTCTRL, 0)])
            || ydotool_key(&["CTRL+v"]))
}

fn select_all_wayland(env: &Environment) -> bool {
    let ydotool = desktop::ydotool_ready();
    if ydotool {
        ydotool_release_modifiers();
    }
    if env.desktop.is_hyprland() && hyprland_tap("CTRL", "A") {
        return true;
    }
    ydotool
        && (ydotool_chord(&[(KEY_LEFTCTRL, 1), (KEY_A, 1), (KEY_A, 0), (KEY_LEFTCTRL, 0)])
            || ydotool_key(&["CTRL+a"]))
}

fn read_clipboard_wayland(xwayland: bool) -> Option<String> {
    if xwayland {
        x11_clipboard_text(Duration::from_millis(200))
    } else {
        wl_paste_args(&["--no-newline", "--type", "text"])
    }
}

fn read_copied_text_after_shortcut(xwayland: bool, budget: Duration) -> Option<String> {
    let started = Instant::now();
    while started.elapsed() < budget {
        if let Some(text) = read_clipboard_wayland(xwayland) {
            if text != SELECTION_CLIPBOARD_SENTINEL && !text.contains('\0') {
                return Some(text);
            }
        }
        std::thread::sleep(Duration::from_millis(40));
    }
    None
}

fn wl_paste_args(args: &[&str]) -> Option<String> {
    let output = Command::new("timeout")
        .arg("--signal=KILL")
        .arg("0.2")
        .arg("wl-paste")
        .args(args)
        .stderr(Stdio::null())
        .output()
        .ok()?;

    if output.status.success() {
        let text = String::from_utf8_lossy(&output.stdout).to_string();
        if !text.is_empty() {
            return Some(text);
        }
    }
    None
}

fn wl_copy_text(text: &str) -> bool {
    let mut child = match Command::new("wl-copy")
        .stdin(Stdio::piped())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
    {
        Ok(child) => child,
        Err(_) => return false,
    };

    if let Some(mut stdin) = child.stdin.take() {
        let _ = stdin.write_all(text.as_bytes());
    }

    child.wait().map(|s| s.success()).unwrap_or(false)
}

fn copyq_selection() -> Option<String> {
    if !desktop::has_program("copyq") {
        return None;
    }
    let _ = quiet(Command::new("copyq").arg("--start-server"));
    let output = Command::new("copyq")
        .args(["selection", "text/plain"])
        .stderr(Stdio::null())
        .output()
        .ok()?;
    let text = String::from_utf8_lossy(&output.stdout).to_string();
    (output.status.success() && !text.trim().is_empty()).then_some(text)
}

fn copyq_paste() -> bool {
    desktop::has_program("copyq") && quiet(Command::new("copyq").arg("paste"))
}

// ---------- Window info ----------

fn hyprland_active_window() -> Option<serde_json::Value> {
    let output = Command::new("hyprctl")
        .args(["activewindow", "-j"])
        .stderr(Stdio::null())
        .output()
        .ok()?;
    if !output.status.success() {
        return None;
    }
    serde_json::from_slice(&output.stdout).ok()
}

fn sway_focused_node() -> Option<serde_json::Value> {
    let output = Command::new("swaymsg")
        .args(["-t", "get_tree", "-r"])
        .stderr(Stdio::null())
        .output()
        .ok()?;
    if !output.status.success() {
        return None;
    }
    let tree: serde_json::Value = serde_json::from_slice(&output.stdout).ok()?;
    find_focused(&tree).cloned()
}

fn find_focused(node: &serde_json::Value) -> Option<&serde_json::Value> {
    if node.get("focused").and_then(|v| v.as_bool()) == Some(true) {
        return Some(node);
    }
    ["nodes", "floating_nodes"]
        .iter()
        .filter_map(|key| node.get(key)?.as_array())
        .flatten()
        .find_map(find_focused)
}

fn focused_xwayland(env: &Environment) -> bool {
    env.desktop.is_hyprland()
        && hyprland_active_window()
            .and_then(|v| v.get("xwayland")?.as_bool())
            .unwrap_or(false)
}

fn focused_terminal(env: &Environment) -> bool {
    let class = match env.desktop {
        Desktop::Omarchy | Desktop::Hyprland => hyprland_active_window()
            .and_then(|v| v.get("class")?.as_str().map(String::from)),
        Desktop::Sway => sway_focused_node()
            .and_then(|v| v.get("app_id")?.as_str().map(String::from)),
        _ => None,
    };
    class.is_some_and(|c| is_terminal_class(&c))
}

fn is_terminal_class(class: &str) -> bool {
    let class = class.to_lowercase();
    matches!(
        class.as_str(),
        "herdr"
            | "foot"
            | "kitty"
            | "alacritty"
            | "xterm"
            | "kgx"
            | "gnome-terminal"
            | "org.gnome.console"
            | "org.gnome.ptyxis"
            | "konsole"
            | "org.kde.konsole"
    ) || class.contains("wezterm")
        || class.contains("ghostty")
}

// ---------- Key injection backends ----------

fn quiet(command: &mut Command) -> bool {
    command
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn ydotool_key(key_events: &[&str]) -> bool {
    quiet(Command::new("ydotool").args(["key", "-d", "40"]).args(key_events))
}

fn ydotool_chord(events: &[(u16, u8)]) -> bool {
    let args: Vec<String> = events
        .iter()
        .map(|(code, pressed)| format!("{code}:{pressed}"))
        .collect();
    let refs: Vec<&str> = args.iter().map(String::as_str).collect();
    ydotool_key(&refs)
}

fn ydotool_release_modifiers() {
    let _ = ydotool_chord(&[(KEY_LEFTCTRL, 0), (KEY_LEFTSHIFT, 0), (KEY_LEFTALT, 0)]);
}

fn omarchy_super_shortcut(key: u16) -> bool {
    ydotool_chord(&[(KEY_LEFTMETA, 1), (key, 1), (key, 0), (KEY_LEFTMETA, 0)])
}

fn hyprctl_repl(lua: &str) -> bool {
    match Command::new("hyprctl").args(["repl", lua]).output() {
        Ok(output) if output.status.success() => {
            let stdout = String::from_utf8_lossy(&output.stdout).to_lowercase();
            let stderr = String::from_utf8_lossy(&output.stderr).to_lowercase();
            !(stdout.contains("error") || stderr.contains("error"))
        }
        _ => false,
    }
}

fn hyprland_tap(mods: &str, key: &str) -> bool {
    let send = |state: &str| {
        hyprctl_repl(&format!(
            "hl.dispatch(hl.dsp.send_key_state({{ mods = \"{mods}\", key = \"{key}\", state = \"{state}\" }}))"
        ))
    };
    if !send("down") {
        return false;
    }
    std::thread::sleep(Duration::from_millis(50));
    send("up")
}

// ---------- X11 / macOS / Windows ----------

fn capture_non_wayland() -> Option<String> {
    #[cfg(target_os = "macos")]
    if let Ok(text) = get_selected_text::get_selected_text() {
        if !text.trim().is_empty() {
            return Some(text);
        }
    }

    let mut clipboard = arboard::Clipboard::new().ok()?;
    let previous = clipboard.get_text().ok();
    let _ = clipboard.set_text(SELECTION_CLIPBOARD_SENTINEL.to_string());

    let copied = if enigo_copy().is_ok() {
        std::thread::sleep(Duration::from_millis(100));
        clipboard.get_text().ok()
    } else {
        None
    };

    if let Some(prev) = previous {
        let _ = clipboard.set_text(prev);
    }

    copied.filter(|t| !t.trim().is_empty() && t != SELECTION_CLIPBOARD_SENTINEL)
}

fn new_enigo() -> std::result::Result<(enigo::Enigo, enigo::Key), String> {
    let mut enigo =
        enigo::Enigo::new(&enigo::Settings::default()).map_err(|e| e.to_string())?;
    let modifier = if cfg!(target_os = "macos") {
        enigo::Key::Meta
    } else {
        enigo::Key::Control
    };

    let _ = enigo.key(enigo::Key::Control, enigo::Direction::Release);
    let _ = enigo.key(enigo::Key::Alt, enigo::Direction::Release);
    let _ = enigo.key(enigo::Key::Shift, enigo::Direction::Release);
    let _ = enigo.key(enigo::Key::Space, enigo::Direction::Release);
    let _ = enigo.key(enigo::Key::Tab, enigo::Direction::Release);

    Ok((enigo, modifier))
}

fn enigo_chord(key: char) -> std::result::Result<(), String> {
    let (mut enigo, modifier) = new_enigo()?;
    enigo
        .key(modifier, enigo::Direction::Press)
        .map_err(|e| e.to_string())?;
    let click = enigo.key(enigo::Key::Unicode(key), enigo::Direction::Click);
    let _ = enigo.key(modifier, enigo::Direction::Release);
    click.map_err(|e| e.to_string())
}

fn enigo_copy() -> std::result::Result<(), String> {
    enigo_chord('c')
}

fn enigo_paste() -> std::result::Result<(), String> {
    enigo_chord('v')
}

fn enigo_select_all() -> std::result::Result<(), String> {
    enigo_chord('a')
}

#[cfg(target_os = "linux")]
fn x11_clipboard_text(timeout: Duration) -> Option<String> {
    use x11rb::connection::Connection;
    use x11rb::protocol::xproto::{AtomEnum, ConnectionExt as _, CreateWindowAux, WindowClass};
    use x11rb::protocol::Event;

    let (conn, screen_num) = x11rb::connect(None).ok()?;
    let root = conn.setup().roots.get(screen_num)?.root;
    let window = conn.generate_id().ok()?;
    conn.create_window(
        x11rb::COPY_DEPTH_FROM_PARENT,
        window,
        root,
        0,
        0,
        1,
        1,
        0,
        WindowClass::INPUT_OUTPUT,
        x11rb::COPY_FROM_PARENT,
        &CreateWindowAux::new(),
    )
    .ok()?;

    let atom = |name: &[u8]| Some(conn.intern_atom(false, name).ok()?.reply().ok()?.atom);
    let clipboard = atom(b"CLIPBOARD")?;
    let utf8 = atom(b"UTF8_STRING")?;
    let property = atom(b"TYPO_SELECTION")?;

    conn.convert_selection(window, clipboard, utf8, property, x11rb::CURRENT_TIME)
        .ok()?;
    conn.flush().ok()?;

    let started = Instant::now();
    while started.elapsed() < timeout {
        match conn.poll_for_event() {
            Ok(Some(Event::SelectionNotify(event))) if event.requestor == window => {
                if event.property == x11rb::NONE {
                    return None;
                }
                let reply = conn
                    .get_property(true, window, property, AtomEnum::ANY, 0, u32::MAX / 4)
                    .ok()?
                    .reply()
                    .ok()?;
                if reply.type_ != utf8 {
                    return None;
                }
                return String::from_utf8(reply.value).ok().filter(|t| !t.is_empty());
            }
            Ok(Some(_)) => {}
            Ok(None) => std::thread::sleep(Duration::from_millis(5)),
            Err(_) => return None,
        }
    }
    None
}

#[cfg(not(target_os = "linux"))]
fn x11_clipboard_text(_timeout: Duration) -> Option<String> {
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn display_app_name_strips_reverse_dns() {
        assert_eq!(display_app_name("org.gnome.TextEditor"), "TextEditor");
        assert_eq!(display_app_name("firefox"), "Firefox");
        assert_eq!(display_app_name(""), "");
    }

    #[test]
    fn find_focused_walks_sway_tree() {
        let tree = serde_json::json!({
            "focused": false,
            "nodes": [{ "focused": false, "nodes": [], "floating_nodes": [
                { "focused": true, "id": 42, "app_id": "foot" }
            ]}]
        });
        assert_eq!(find_focused(&tree).and_then(|n| n.get("id")?.as_i64()), Some(42));
    }

    #[test]
    fn recognises_terminals() {
        assert!(is_terminal_class("org.gnome.Ptyxis"));
        assert!(is_terminal_class("com.mitchellh.ghostty"));
        assert!(!is_terminal_class("firefox"));
    }

    #[test]
    fn x11_sessions_can_always_inject() {
        let env = Environment::from_vars(|k| (k == "DISPLAY").then(|| ":0".to_string()));
        assert!(can_inject_keys(&env));
    }
}
