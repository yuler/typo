# Typo Linux (Qt)

Qt 6 + C++ + QML client for Omarchy / Hyprland. Lives at repo-root `linux/`
(alongside `macos/` and the Vue + Tauri app in `desktop/`). The Tauri client
remains the cross-platform product default and is untouched.

Typo is a **selected-text AI helper**: capture a selection, rewrite it with Typo
Cloud, paste it back. It is not a document editor.

## Requirements

- Qt 6: `qt6-base`, `qt6-declarative`, `qt6-wayland`
- `xdg-desktop-portal` (+ a portal backend)
- Wayland selection/paste helpers: `wl-clipboard`, `ydotool` (optional `copyq`)

## Build & test

```sh
cd linux
./bin/test
./build/typo
```

Or from the repo root: `mise run linux:test` / `mise run linux:dev`.

`bin/test` configures a Release build and runs the offscreen Qt tests.

## Run

```sh
./build/typo                 # resident background app
./build/typo --settings      # open settings
./build/typo --selection     # capture selection → cloud rewrite → paste
./build/typo --quick-pick    # capture selection → Quick Pick slash menu
./build/typo --version
./build/typo --help
```

A second invocation talks to the already-running instance (single-instance socket).

## Hyprland binds (recommended on Wayland)

In-process global shortcuts use the XDG GlobalShortcuts portal when available, but
on Hyprland they are often flaky. Prefer CLI binds:

```ini
# hyprland.conf / hyprland.lua equivalent
exec-once = typo
bind = CTRL SHIFT, X, exec, typo --selection
bind = CTRL SHIFT, SPACE, exec, typo --quick-pick
```

Default in-app shortcut strings match the Tauri client: `Ctrl+Shift+X` and
`Ctrl+Shift+Space`.

### Window rules (frameless popovers)

```ini
windowrulev2 = float, class:^(typo)$
windowrulev2 = pin, title:^(Typo)$
windowrulev2 = noborder, title:^(Typo)$
windowrulev2 = float, title:^(Typo Quick Pick)$
windowrulev2 = pin, title:^(Typo Quick Pick)$
```

## Cloud API (v1)

Only Typo Cloud (`https://app.typo.yuler.cc`) is implemented:

- `POST /api/v1/device/authorization` / `POST /api/v1/device/token` — device login
- `POST /api/v1/completions` — rewrite
- `GET /api/v1/default_prompt`, `GET /api/v1/slash_prompts` — sync when signed in
- `DELETE /api/v1/session`, heartbeat

Ollama and DeepSeek are intentionally deferred.

## Theming & i18n

- Follows system dark/light and GNOME/Omarchy text scaling (portal), same approach as omawrite.
- Material Quick Controls; no hardcoded zinc palette.
- English source strings + `zh-CN` catalog; follows `~/.config/omarchy/language` when present.

## Packaging (omarchy-pkgs ready)

See `pkgbuild/PKGBUILD`, `pkgbuild/typo.desktop`, and `pkgbuild/typo.svg`.

Depends: `qt6-base`, `qt6-declarative`, `qt6-wayland`, `xdg-desktop-portal`,
`wl-clipboard`, `ydotool`.

## Wayland selection / paste

Port of the Tauri Linux strategy (logic only):

1. Write a clipboard sentinel, simulate Ctrl+C with `ydotool` (keycode chord), reject stale clipboard.
2. Fall back to `wl-paste --primary`.
3. Paste via `copyq paste` or `ydotool` Ctrl+V, restoring the previous clipboard.

## CI

Repo workflow: `.github/workflows/linux-ci.yml` (Arch container, path-filtered to
`linux/**`). `desktop-release.yml` builds Qt artifacts alongside Tauri.

## In-app updater (sideload)

Sideload/direct-download builds check the shared Tauri feed:

`https://github.com/yuler/typo/releases/latest/download/latest.json`

looking for `linux-x86_64-qt` / `linux-aarch64-qt`. The archive is
**minisign**-verified with the same public key as the Tauri desktop, then
extracted under `~/.local/share/typo/sideload/` and relaunched.

Requirements for applying an update: `minisign`, `tar`.

Managed installs (`/usr/...`, pacman, omarchy-pkgs) skip the in-app updater.

Package a release tarball:

```sh
./bin/package
minisign -S -s /path/to/typo.key -m build/typo-qt_*_linux_*.tar.gz
```

See `docs/updater-feed.md` for feed keys and release wiring.
