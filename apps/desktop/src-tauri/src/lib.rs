use serde::Serialize;
use tauri::Manager;
use tauri::Emitter;
use tauri_plugin_clipboard_manager::ClipboardExt;
use tauri_plugin_opener::OpenerExt;
use std::sync::{Mutex, OnceLock};

mod autostart;
mod cli;
mod keyboard;
mod logging;
mod quick_pick;
mod tray;
mod upgrade;
mod windows;

#[cfg(target_os = "macos")]
use macos_accessibility_client;

#[tauri::command]
fn request_mac_accessibility_permissions() -> Result<bool, String> {
    #[cfg(target_os = "macos")]
    {
        let trusted =
            macos_accessibility_client::accessibility::application_is_trusted_with_prompt();
        if trusted {
            log::info!("application is totally trusted");
        } else {
            log::warn!("application is not trusted");
        }
        Ok(trusted)
    }

    #[cfg(not(target_os = "macos"))]
    {
        Ok(true)
    }
}

#[derive(Serialize)]
struct SystemInfo {
    os: String,
    version: String,
    is_wayland: bool,
}

#[tauri::command]
fn get_system_info(app: tauri::AppHandle) -> SystemInfo {
    SystemInfo {
        os: std::env::consts::OS.to_string(),
        version: app.package_info().version.to_string(),
        is_wayland: in_linux_wayland(),
    }
}

#[tauri::command]
fn get_hostname() -> String {
    hostname::get()
        .map(|h| {
            let sanitized: String = h
                .to_string_lossy()
                .chars()
                .filter(|c| c.is_ascii() && !c.is_control() && *c != '(' && *c != ')')
                .collect();
            if sanitized.is_empty() {
                "Unknown".to_string()
            } else {
                sanitized
            }
        })
        .unwrap_or_else(|_| "Unknown".to_string())
}

#[tauri::command]
async fn get_selected_text() -> Result<String, String> {
    let text = get_selected_text::get_selected_text().map_err(|e| e.to_string())?;
    Ok(text)
}

pub(crate) fn in_linux_wayland() -> bool {
    if !cfg!(target_os = "linux") {
        return false;
    }

    let wayland_display = std::env::var_os("WAYLAND_DISPLAY").is_some();
    let session_type = std::env::var("XDG_SESSION_TYPE").unwrap_or_default();
    wayland_display || session_type.eq_ignore_ascii_case("wayland")
}

#[derive(Clone, Serialize, serde::Deserialize)]
pub(crate) struct SetInputPayload {
    text: String,
    mode: String,
}

fn pending_selection_payload() -> &'static Mutex<Option<SetInputPayload>> {
    static PENDING_SELECTION_PAYLOAD: OnceLock<Mutex<Option<SetInputPayload>>> = OnceLock::new();
    PENDING_SELECTION_PAYLOAD.get_or_init(|| Mutex::new(None))
}

fn app_cli_selection_trigger(app: &tauri::AppHandle) {
    log::debug!("app_cli_selection_trigger");
    // Return immediately. Selection capture shells out to ydotool / wl-paste,
    // and doing that on the single-instance thread wedges every later hotkey.
    capture_selection_async(app.clone(), false);
}

/// Sentinel written before simulated Ctrl+C so we can tell "copy failed,
/// clipboard unchanged" from "copy succeeded". Without this, a failed Ctrl+C
/// (e.g. Shift still held from Ctrl+Shift+X) returns the *previous* clipboard
/// as if it were the selection.
const SELECTION_CLIPBOARD_SENTINEL: &str = "\u{FEFF}\u{200B}typo-sel\u{200B}";

fn selection_capture_lock() -> &'static Mutex<()> {
    static LOCK: OnceLock<Mutex<()>> = OnceLock::new();
    LOCK.get_or_init(|| Mutex::new(()))
}

pub(crate) fn get_selected_text_wayland(_app: &tauri::AppHandle) -> Option<String> {
    // Overlapping Ctrl+Shift+X presses used to race the sentinel: the second
    // press sometimes observed the first press's late XWayland sync and looked
    // like "mashing makes it work".
    let _guard = selection_capture_lock()
        .lock()
        .unwrap_or_else(|err| err.into_inner());

    // 1. Ctrl+C, reject stale clipboard with a sentinel.
    // Write with wl-copy, not arboard: writing then reading the clipboard
    // through arboard deadlocks on Wayland, so set-input never fires.
    let xwayland = keyboard::focused_xwayland();
    let previous_clipboard = read_clipboard(xwayland);
    if !keyboard::wl_copy_text(SELECTION_CLIPBOARD_SENTINEL) {
        log::warn!("failed to write selection sentinel to clipboard");
    }
    std::thread::sleep(std::time::Duration::from_millis(40));

    let copied = if keyboard::ydotool_copy_shortcut() {
        read_copied_text_after_shortcut(xwayland, std::time::Duration::from_millis(1000))
    } else {
        None
    };
    if copied.is_none() {
        log::debug!("copy shortcut sent but clipboard never changed (xwayland={xwayland})");
    }

    if let Some(previous) = previous_clipboard.as_deref() {
        if !keyboard::wl_copy_text(previous) {
            log::warn!("failed to restore previous clipboard");
        }
    }

    if let Some(text) = copied.filter(|text| text != SELECTION_CLIPBOARD_SENTINEL) {
        return Some(text);
    }

    // Do not fall back to the Wayland primary selection. It keeps the last
    // highlight (here, "日") after Ctrl+C/Ctrl+Shift+C fails to copy.

    // 2. Fallback to copyq selection
    // TODO: remove this
    if let Some(text) = keyboard::copyq_selection() {
        return Some(text);
    }

    None
}

/// XWayland apps own the X11 clipboard, and reading it through the Wayland
/// bridge with `wl-paste` hangs, so ask X11 directly.
fn read_clipboard(xwayland: bool) -> Option<String> {
    if xwayland {
        keyboard::x11_clipboard_text(std::time::Duration::from_millis(200))
    } else {
        keyboard::wl_paste_clipboard()
    }
}

fn read_copied_text_after_shortcut(
    xwayland: bool,
    budget: std::time::Duration,
) -> Option<String> {
    let started = std::time::Instant::now();
    while started.elapsed() < budget {
        if let Some(text) = read_clipboard(xwayland) {
            if text != SELECTION_CLIPBOARD_SENTINEL && !text.contains('\0') {
                return Some(text);
            }
        }
        std::thread::sleep(std::time::Duration::from_millis(40));
    }
    None
}

pub(crate) fn get_selected_text_enigo(app: &tauri::AppHandle) -> Option<String> {
    keyboard::enigo_copy(app).ok()?;

    std::thread::sleep(std::time::Duration::from_millis(100));

    let text = app.clipboard().read_text().unwrap_or_default();
    if text.is_empty() {
        None
    } else {
        Some(text)
    }
}

fn app_cli_startup_selection_trigger(app: &tauri::AppHandle) {
    capture_selection_async(app.clone(), true);
}

fn capture_selection_async(app: tauri::AppHandle, store_pending: bool) {
    tauri::async_runtime::spawn(async move {
        let app_for_capture = app.clone();
        let text = tauri::async_runtime::spawn_blocking(move || {
            if in_linux_wayland() {
                get_selected_text_wayland(&app_for_capture)
            } else {
                get_selected_text_enigo(&app_for_capture)
            }
        })
        .await
        .ok()
        .flatten();

        let Some(text) = text else {
            log::debug!("selection capture returned no text");
            return;
        };

        log::debug!("selected text: {}", text);
        let payload = SetInputPayload {
            text,
            mode: "selected".to_string(),
        };
        if store_pending {
            if let Ok(mut pending) = pending_selection_payload().lock() {
                *pending = Some(payload.clone());
            }
        }
        if let Err(error) = app.emit("set-input", payload) {
            log::error!("failed to emit set-input event: {}", error);
        }
    });
}

#[tauri::command]
fn consume_pending_selection_input() -> Option<SetInputPayload> {
    match pending_selection_payload().lock() {
        Ok(mut pending) => pending.take(),
        Err(error) => {
            log::error!("failed to access pending selection payload: {}", error);
            None
        }
    }
}

#[tauri::command]
fn set_pending_selection_input(payload: SetInputPayload) {
    if let Ok(mut pending) = pending_selection_payload().lock() {
        *pending = Some(payload);
    }
}

pub(crate) fn desktop_log_dir(app: &tauri::AppHandle) -> Result<std::path::PathBuf, String> {
    app.path()
        .app_log_dir()
        .map_err(|err| format!("failed to resolve app log dir: {err}"))
}

pub(crate) fn open_log_folder_inner(app: &tauri::AppHandle) -> Result<(), String> {
    let dir = desktop_log_dir(app)?;

    std::fs::create_dir_all(&dir)
        .map_err(|err| format!("failed to create log dir {}: {err}", dir.display()))?;

    app.opener()
        .open_path(dir.to_string_lossy(), None::<&str>)
        .map_err(|err| format!("failed to open log folder {}: {err}", dir.display()))?;

    log::info!("opened log folder: {}", dir.display());
    Ok(())
}

#[tauri::command]
fn open_log_folder(app: tauri::AppHandle) -> Result<(), String> {
    open_log_folder_inner(&app)
}

#[tauri::command]
fn notify_indicator_status(status: String) {
    if keyboard::on_omarchy() {
        std::thread::spawn(move || {
            let _ = std::process::Command::new("omarchy-shell")
                .args(["-q", "typo", "setStatus", &status])
                .status();
        });
    }
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    let startup_selection = cli::has_selection_flag(std::env::args());
    let startup_quick_pick = cli::has_quick_pick_flag(std::env::args());
    let startup_show = std::env::args().any(|a| a == "--show" || a == "-s");
    let startup_settings = std::env::args().any(|a| a == "--settings");
    let startup_quit = cli::has_quit_flag(std::env::args());

    tauri::Builder::default()
        .plugin(tauri_plugin_http::init())
        .plugin(logging::log_plugin_builder().build())
        .plugin(tauri_plugin_autostart::init(tauri_plugin_autostart::MacosLauncher::LaunchAgent, None))
        .plugin(tauri_plugin_updater::Builder::new().build())
        .plugin(tauri_plugin_process::init())
        .plugin(tauri_plugin_global_shortcut::Builder::new().build())
        .plugin(tauri_plugin_clipboard_manager::init())
        .plugin(tauri_plugin_store::Builder::new().build())
        .plugin(tauri_plugin_opener::init())
        .plugin(tauri_plugin_notification::init())
        .plugin(tauri_plugin_single_instance::init(|app, argv, _cwd| {
            cli::handle_single_instance_event(
                app,
                &argv,
                in_linux_wayland(),
                app_cli_selection_trigger,
                quick_pick::app_cli_quick_pick_trigger,
            );
        }))
        .setup(move |app| {
            // `--quit` with no running instance becomes the primary process. Exit
            // immediately so it does not steal the single-instance lock from `tauri dev`.
            if startup_quit {
                app.handle().exit(0);
                return Ok(());
            }

            if startup_quick_pick {
                quick_pick::store_pending_cli_quick_pick();
            }

            log::info!("in_linux_wayland={}", in_linux_wayland());
            upgrade::init(app.handle().clone());
            // The main window is opened from the tray or the indicator.
            // Creating it here puts a second window on screen at every launch.
            windows::create_indicator_window(&app.handle(), false);
            windows::preload_quick_pick_windows(&app.handle());
            if let Err(error) = tray::init(app) {
                log::error!("failed to initialize system tray: {}", error);
            }
            #[cfg(target_os = "macos")]
            app.set_activation_policy(tauri::ActivationPolicy::Accessory);

            notify_indicator_status("idle".into());

            if startup_show {
                windows::show_and_focus_main(&app.handle());
            } else if startup_settings {
                windows::show_and_focus_main_settings(&app.handle());
            }

            if startup_selection && in_linux_wayland() {
                app_cli_startup_selection_trigger(&app.handle());
            }

            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            request_mac_accessibility_permissions,
            autostart::cleanup_legacy_macos_login_item,
            autostart::ensure_legacy_macos_login_item,
            autostart::is_legacy_macos_login_item_enabled,
            autostart::is_autostart_enabled,
            autostart::set_autostart,
            get_system_info,
            get_hostname,
            get_selected_text,
            set_pending_selection_input,
            quick_pick::set_quick_pick_input,
            quick_pick::get_local_slash_prompts,
            quick_pick::get_local_ai_provider,
            quick_pick::get_local_locale,
            open_log_folder,
            keyboard::keyboard_select_all,
            keyboard::keyboard_paste_text,
            consume_pending_selection_input,
            quick_pick::consume_quick_pick_input,
            quick_pick::consume_quick_pick_selection,
            quick_pick::open_quick_pick_with_selection,
            quick_pick::notify_quick_pick_window_ready,
            quick_pick::capture_quick_pick_selection,
            windows::consume_pending_open_settings,
            tray::update_tray_menu,
            windows::open_upgrade_window,
            upgrade::open_forced_upgrade_window,
            upgrade::is_forced_upgrade,
            windows::open_indicator_window,
            windows::open_main_window,
            windows::open_quick_pick_window,
            windows::get_cursor_position,
            upgrade::ignore_version,
            upgrade::increment_activity,
            notify_indicator_status,
        ])
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
