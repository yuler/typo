# typo-gui (Linux, Qt 6)

`typo-gui` is the desktop window for the [`typo` CLI](../../cli). Every action runs
`typo --json …` and the window renders the result: Home, History, Flashcards,
Prompts and Settings tabs, plus a small dmenu-style quick-pick panel (`typo-gui --pick`).

The CLI does the actual work (selection capture, AI calls, pasting, sign-in).
There is no daemon and no tray: global shortcuts are bound by your desktop
straight to the CLI, and this window opens on demand. A second launch raises the
running window.

## Requirements

- Qt 6.4 or newer: Core, Gui, Network, Qml, Quick, QuickControls2, DBus
- The `typo` CLI on `PATH` (package `typo-cli`), or `TYPO_CLI=/path/to/typo`
- Optional: `xdg-desktop-portal` to follow the system colour scheme and accent

## Build, test and run

```sh
cd desktop/linux
./bin/build              # cmake configure + build into build/
./bin/test               # QtTest suites + offscreen QML smoke test (fake CLI)
./bin/package            # .deb, plus .rpm when rpmbuild is installed
./build/typo-gui
```

From the repo root: `mise run linux:build`, `linux:dev`, `linux:test`,
`linux:package`, `linux:clean`.

```sh
typo-gui                         # open the window (or raise the running one)
typo-gui --pick -p "Firefox"     # read lines on stdin, print the chosen one
typo-gui --version
```

## Shortcuts

Bind these in your desktop; Settings → Shortcuts shows the same snippets and,
on GNOME, can add them for you through `gsettings`.

| Action               | Command             | Default keys |
| -------------------- | ------------------- | ------------ |
| Refine the selection | `typo refine -s -p` | Ctrl+Shift+X |
| Quick pick a prompt  | `typo pick`         | Ctrl+Shift+/ |

Hyprland (`~/.config/hypr/bindings.lua` on Omarchy, or `hyprland.conf`):

```lua
o.bind("CTRL + SHIFT + X", "Typo: refine selection", "typo refine -s -p", { release = true })
o.bind("CTRL + SHIFT + SLASH", "Typo: quick pick", "typo pick", { release = true })
```

```ini
bind = CTRL SHIFT, X, exec, typo refine -s -p
bind = CTRL SHIFT, SLASH, exec, typo pick
windowrule = float, class:^(typo-pick)$
```

## Quick pick (`--pick`)

`typo pick` runs the configured picker, `typo-gui --pick -p {prompt}` by
default. It speaks the dmenu protocol: one choice per stdin line, the chosen
line (or the typed text) on stdout, exit 0 on a choice and 1 on Esc or focus
loss. Pick mode never calls the CLI and never touches the single-instance
socket. Its Wayland app id is `typo-pick`.

Keys: Up/Down, Tab, Ctrl+J/K to move; Enter to choose; Esc to cancel. Matches
on the prompt key come first, case-insensitive.

## Window

- Keys: `1`–`5` switch tabs, `?` shows every shortcut, `q`/Esc closes. Lists
  use `j`/`k`; History adds `g`/`G`, `/`, Tab, `y` and `dd`; Flashcards adds
  Space, `a`/`m`/`d`, Tab and `r`; Prompts adds
  `n`, `e`, `o`, `dd` and Ctrl+S.
- Settings are read with `typo config list` and written with `typo config set`.
  The window watches `settings.json`, so edits made in `$EDITOR` or by the CLI
  show up live.
- "Open in $EDITOR" uses `$VISUAL`, then` $EDITOR`, inside `xdg-terminal-exec`
  or `$TERMINAL`, and falls back to`xdg-open`.
- Native decorations everywhere except GNOME, where the tab bar is the title bar.
- Colours and accent follow the desktop portal (`color-scheme`, `accent-color`),
  falling back to the Qt palette. Fonts and sizes follow the system font.
- English and Simplified Chinese; `auto` follows `LC_ALL`, `LC_MESSAGES`, `LANG`.

Environment overrides, mostly for development:

| Variable                  | Effect                                        |
| ------------------------- | --------------------------------------------- |
| `TYPO_CLI`                | Path (or name on `PATH`) of the `typo` binary |
| `TYPO_GUI_COLOR_SCHEME`   | `dark` or `light`, ignoring the portal        |
| `TYPO_GUI_FRAMELESS`      | `1` or `0`, overriding the GNOME detection    |
| `TYPO_GUI_REDUCED_MOTION` | `1` disables animations                       |

## Layout

```
desktop/linux/
├── CMakeLists.txt       # typo-gui, typo_gui_core, tests, install + CPack
├── bin/                 # build, test, package
├── data/                # .desktop files and the icon
├── pkgbuild/PKGBUILD    # Arch package (typo-gui), built from the release tarball
├── src/                 # C++ models and helpers
│   ├── qml/             # Main window, pages, PickWindow, component set
│   └── i18n/zh-CN.json
└── tests/               # fake-typo script, QtTest suites, QML smoke test
```

## Packaging

- `cmake --install` puts `bin/typo-gui`, `share/applications/typo-gui.desktop`,
  `typo-pick.desktop` and `share/icons/hicolor/scalable/apps/typo.svg` under the
  prefix.
- `./bin/package` builds the `.deb` and `.rpm` with CPack. They depend on
  `typo-cli` and the Qt 6 QML runtime modules.
- `pkgbuild/PKGBUILD` builds `typo-gui` for Arch from the GitHub release tarball.
- CI: `.github/workflows/ci.yml` (`desktop-linux` job) builds and tests on Ubuntu 24.04 (Qt 6.4). `.github/workflows/release.yml` (`desktop-linux` job) attaches `typo-gui_<version>_amd64.deb`, `typo-gui-<version>-1.x86_64.rpm` and their `.sha256` files to each release. A failed Linux build blocks the release.
- This replaces the Tauri Linux build (`typo_*.deb`, `typo_*.AppImage`), which
  stopped shipping after v1.7.9. Users remove the old `typo` package (or
  AppImage) before installing `typo-cli` and `typo-gui`. There is no in-app
  updater; new versions come from GitHub Releases.
