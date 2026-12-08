use std::io::Write;
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

use enigo::Keyboard;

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

pub fn in_linux_wayland() -> bool {
    if !cfg!(target_os = "linux") {
        return false;
    }
    let wayland_display = std::env::var_os("WAYLAND_DISPLAY").is_some();
    let session_type = std::env::var("XDG_SESSION_TYPE").unwrap_or_default();
    wayland_display || session_type.eq_ignore_ascii_case("wayland")
}

pub fn on_hyprland() -> bool {
    std::env::var_os("HYPRLAND_INSTANCE_SIGNATURE").is_some()
}

pub fn on_omarchy() -> bool {
    on_hyprland() && std::env::var_os("OMARCHY_PATH").is_some()
}

pub fn notify_omarchy_status(status: &str) {
    if !on_omarchy() {
        return;
    }
    let _ = Command::new("omarchy-shell")
        .args(["-q", "typo", "setStatus", status])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status();
}

pub fn capture_selection(autoselect: bool) -> Result<String> {
    if in_linux_wayland() {
        if let Some(text) = get_selected_text_wayland() {
            if !text.trim().is_empty() {
                return Ok(text);
            }
        }
        if autoselect {
            let _ = wayland_select_all_shortcut();
            std::thread::sleep(Duration::from_millis(80));
            if let Some(text) = get_selected_text_wayland() {
                if !text.trim().is_empty() {
                    return Ok(text);
                }
            }
        }
        return Err(TypoError::EmptySelection);
    }

    if let Some(text) = get_selected_text_non_wayland() {
        if !text.trim().is_empty() {
            return Ok(text);
        }
    }

    if autoselect {
        let _ = enigo_select_all();
        std::thread::sleep(Duration::from_millis(80));
        if let Some(text) = get_selected_text_non_wayland() {
            if !text.trim().is_empty() {
                return Ok(text);
            }
        }
    }

    Err(TypoError::EmptySelection)
}

pub fn copy_to_clipboard(text: &str) -> Result<()> {
    if in_linux_wayland() {
        if wl_copy_text(text) {
            return Ok(());
        }
        return Err(TypoError::System("Failed to write clipboard via wl-copy".into()));
    }

    let mut clipboard =
        arboard::Clipboard::new().map_err(|e| TypoError::System(e.to_string()))?;
    clipboard
        .set_text(text.to_string())
        .map_err(|e| TypoError::System(e.to_string()))
}

pub fn paste_text(text: &str) -> Result<()> {
    if in_linux_wayland() {
        return paste_text_wayland(text);
    }

    let mut clipboard =
        arboard::Clipboard::new().map_err(|e| TypoError::System(e.to_string()))?;
    let previous = clipboard.get_text().ok();

    clipboard
        .set_text(text.to_string())
        .map_err(|e| TypoError::System(e.to_string()))?;

    std::thread::sleep(Duration::from_millis(50));
    enigo_paste().map_err(TypoError::System)?;
    std::thread::sleep(Duration::from_millis(50));

    if let Some(prev) = previous.filter(|s| !s.is_empty()) {
        let _ = clipboard.set_text(prev);
    }

    Ok(())
}

fn paste_text_wayland(text: &str) -> Result<()> {
    let xwayland = focused_xwayland();
    let previous = read_clipboard_wayland(xwayland);

    if !wl_copy_text(text) {
        return Err(TypoError::System("Failed to write clipboard via wl-copy".into()));
    }

    std::thread::sleep(Duration::from_millis(50));

    let pasted = copyq_paste() || ydotool_paste_shortcut() || enigo_paste().is_ok();
    if !pasted {
        return Err(TypoError::System(
            "Failed to trigger paste shortcut (copyq/ydotool/enigo)".into(),
        ));
    }

    std::thread::sleep(Duration::from_millis(80));

    if let Some(prev) = previous.filter(|s| !s.is_empty()) {
        let _ = wl_copy_text(&prev);
    }

    Ok(())
}

fn get_selected_text_wayland() -> Option<String> {
    let xwayland = focused_xwayland();
    let previous_clipboard = read_clipboard_wayland(xwayland);
    let _ = wl_copy_text(SELECTION_CLIPBOARD_SENTINEL);
    std::thread::sleep(Duration::from_millis(40));

    let copied = if ydotool_copy_shortcut() {
        read_copied_text_after_shortcut(xwayland, Duration::from_millis(1000))
    } else {
        None
    };

    if let Some(previous) = previous_clipboard.as_deref() {
        let _ = wl_copy_text(previous);
    }

    if let Some(text) = copied.filter(|t| t != SELECTION_CLIPBOARD_SENTINEL) {
        return Some(text);
    }

    if let Some(text) = copyq_selection() {
        return Some(text);
    }

    None
}

fn get_selected_text_non_wayland() -> Option<String> {
    if let Ok(text) = get_selected_text::get_selected_text() {
        if !text.trim().is_empty() {
            return Some(text);
        }
    }

    let mut clipboard = arboard::Clipboard::new().ok()?;
    let previous = clipboard.get_text().ok();
    let _ = clipboard.set_text(SELECTION_CLIPBOARD_SENTINEL.to_string());

    if enigo_copy().is_err() {
        if let Some(prev) = previous {
            let _ = clipboard.set_text(prev);
        }
        return None;
    }

    std::thread::sleep(Duration::from_millis(100));
    let copied = clipboard.get_text().ok();

    if let Some(prev) = previous {
        let _ = clipboard.set_text(prev);
    }

    copied.filter(|t| !t.is_empty() && t != SELECTION_CLIPBOARD_SENTINEL)
}

fn read_clipboard_wayland(xwayland: bool) -> Option<String> {
    if xwayland {
        x11_clipboard_text(Duration::from_millis(200))
    } else {
        wl_paste_clipboard()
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

fn enigo_copy() -> std::result::Result<(), String> {
    let (mut enigo, modifier) = new_enigo()?;
    let _ = enigo.key(modifier, enigo::Direction::Press);
    let _ = enigo.key(enigo::Key::Unicode('c'), enigo::Direction::Click);
    let _ = enigo.key(modifier, enigo::Direction::Release);
    Ok(())
}

fn enigo_paste() -> std::result::Result<(), String> {
    let (mut enigo, modifier) = new_enigo()?;
    let _ = enigo.key(modifier, enigo::Direction::Press);
    let _ = enigo.key(enigo::Key::Unicode('v'), enigo::Direction::Click);
    let _ = enigo.key(modifier, enigo::Direction::Release);
    Ok(())
}

fn enigo_select_all() -> std::result::Result<(), String> {
    let (mut enigo, modifier) = new_enigo()?;
    let _ = enigo.key(modifier, enigo::Direction::Press);
    let _ = enigo.key(enigo::Key::Unicode('a'), enigo::Direction::Click);
    let _ = enigo.key(modifier, enigo::Direction::Release);
    Ok(())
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

fn wl_paste_clipboard() -> Option<String> {
    wl_paste_args(&["--no-newline", "--type", "text"])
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

fn copyq_selection() -> Option<String> {
    let _ = Command::new("copyq")
        .arg("--start-server")
        .stderr(Stdio::null())
        .stdout(Stdio::null())
        .status();

    let output = Command::new("copyq")
        .args(["selection", "text/plain"])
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

fn copyq_paste() -> bool {
    Command::new("copyq")
        .arg("paste")
        .stderr(Stdio::null())
        .stdout(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn active_window_json() -> Option<String> {
    let output = Command::new("hyprctl")
        .args(["activewindow", "-j"])
        .stderr(Stdio::null())
        .output()
        .ok()?;
    if !output.status.success() {
        return None;
    }
    Some(String::from_utf8_lossy(&output.stdout).to_string())
}

fn focused_window_class() -> Option<String> {
    let json = active_window_json()?;
    let parsed: serde_json::Value = serde_json::from_str(&json).ok()?;
    parsed.get("class")?.as_str().map(String::from)
}

fn focused_xwayland() -> bool {
    active_window_json()
        .and_then(|json| serde_json::from_str::<serde_json::Value>(&json).ok())
        .and_then(|v| v.get("xwayland")?.as_bool())
        .unwrap_or(false)
}

fn focused_terminal() -> bool {
    let Some(class) = focused_window_class() else {
        return false;
    };
    let class = class.to_lowercase();
    matches!(
        class.as_str(),
        "herdr"
            | "foot"
            | "kitty"
            | "alacritty"
            | "wezterm"
            | "ghostty"
            | "xterm"
            | "kgx"
            | "gnome-terminal"
    ) || class.contains("wezterm")
        || class.contains("ghostty")
}

fn ydotool_key(key_events: &[&str]) -> bool {
    Command::new("ydotool")
        .args(["key", "-d", "40"])
        .args(key_events)
        .stderr(Stdio::null())
        .stdout(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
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
    let _ = ydotool_chord(&[
        (KEY_LEFTCTRL, 0),
        (KEY_LEFTSHIFT, 0),
        (KEY_LEFTALT, 0),
    ]);
}

fn omarchy_super_shortcut(key: u16) -> bool {
    ydotool_chord(&[(KEY_LEFTMETA, 1), (key, 1), (key, 0), (KEY_LEFTMETA, 0)])
}

fn hyprland_send_key_state(mods: &str, key: &str, state: &str) -> bool {
    let lua = format!(
        "hl.dispatch(hl.dsp.send_key_state({{ mods = \"{mods}\", key = \"{key}\", state = \"{state}\" }}))"
    );
    let output = Command::new("hyprctl")
        .args(["repl", &lua])
        .stderr(Stdio::piped())
        .stdout(Stdio::piped())
        .output();
    match output {
        Ok(output) if output.status.success() => {
            let stdout = String::from_utf8_lossy(&output.stdout);
            let stderr = String::from_utf8_lossy(&output.stderr);
            !(stdout.to_lowercase().contains("error") || stderr.to_lowercase().contains("error"))
        }
        _ => false,
    }
}

fn hyprland_tap(mods: &str, key: &str) -> bool {
    if !hyprland_send_key_state(mods, key, "down") {
        return false;
    }
    std::thread::sleep(Duration::from_millis(50));
    hyprland_send_key_state(mods, key, "up")
}

fn ydotool_copy_shortcut() -> bool {
    ydotool_release_modifiers();
    std::thread::sleep(Duration::from_millis(50));

    if on_omarchy() && omarchy_super_shortcut(KEY_C) {
        return true;
    }

    if on_hyprland() {
        let (mods, key) = if focused_terminal() {
            ("CTRL + SHIFT", "C")
        } else {
            ("CTRL", "C")
        };
        if hyprland_tap(mods, key) {
            return true;
        }
    }

    let chord: &[(u16, u8)] = if focused_terminal() {
        &[
            (KEY_LEFTCTRL, 1),
            (KEY_LEFTSHIFT, 1),
            (KEY_C, 1),
            (KEY_C, 0),
            (KEY_LEFTSHIFT, 0),
            (KEY_LEFTCTRL, 0),
        ]
    } else {
        &[
            (KEY_LEFTCTRL, 1),
            (KEY_C, 1),
            (KEY_C, 0),
            (KEY_LEFTCTRL, 0),
        ]
    };

    ydotool_chord(chord) || ydotool_key(&["CTRL+c"])
}

fn ydotool_paste_shortcut() -> bool {
    ydotool_release_modifiers();

    if on_omarchy() && omarchy_super_shortcut(KEY_V) {
        return true;
    }

    if on_hyprland() && hyprland_tap("CTRL", "V") {
        return true;
    }

    ydotool_chord(&[
        (KEY_LEFTCTRL, 1),
        (KEY_V, 1),
        (KEY_V, 0),
        (KEY_LEFTCTRL, 0),
    ]) || ydotool_key(&["CTRL+v"])
}

fn wayland_select_all_shortcut() -> bool {
    ydotool_release_modifiers();
    if on_hyprland() && hyprland_tap("CTRL", "A") {
        return true;
    }
    ydotool_chord(&[
        (KEY_LEFTCTRL, 1),
        (KEY_A, 1),
        (KEY_A, 0),
        (KEY_LEFTCTRL, 0),
    ]) || ydotool_key(&["CTRL+a"])
}
