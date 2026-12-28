# typo for macOS

Menu bar UI shell over the **`typo` CLI engine**. Select text in any app, press a shortcut; the CLI captures, rewrites (via Typo Cloud), and pastes back. Auth, prompts, history, and local config live in the CLI (`~/.config/typo`), not in this app.

- **⇧⌘X** → `typo refine --selection --paste --json`
- **⇧⌘/** opens Quick Pick next to the selection; refine runs without paste, preview in the overlay, then `typo paste` on accept.

Requires macOS 14+ and Accessibility permission. Release builds bundle a universal **`typo` CLI** binary inside `Typo.app/Contents/Helpers/typo` (and still support a custom CLI path in Settings or an external `typo` on `PATH` for local development). The helper lives outside `Contents/MacOS` because default APFS is case-insensitive, and `MacOS/typo` would overwrite the GUI executable `MacOS/Typo`.

## Bundled CLI

Release packages embed the universal `typo` CLI at `Typo.app/Contents/Helpers/typo` so the app works out of the box and updates atomically with Sparkle. For standalone terminal use, install the CLI separately from [GitHub Releases](https://github.com/yuler/typo/releases) (`typo-cli-*-apple-darwin*.tar.gz`); both share `~/.config/typo`.

## Layout

```
desktop/macos/
├── project.yml       # XcodeGen spec; Typo.xcodeproj is generated, not committed
├── TypoKit/          # SwiftPM: CLI process bridge, slash prompts, history helpers, diff
└── Typo/
    ├── App/          # @main, menu bar scene, environment
    ├── Models/       # @Observable state over CliEngine
    ├── System/       # Accessibility (anchor), shortcuts, login item, logs
    ├── Overlay/      # Status capsule and Quick Pick
    ├── UI/           # Menu bar popover, History, Flashcards, Settings
    └── Resources/    # Assets and Localizable.xcstrings (en, zh-Hans)
```

## Develop

Needs Xcode 16+, [XcodeGen](https://github.com/yonaskolb/XcodeGen), and a local CLI (`mise run cli:build` then symlink, or point Settings at `cli/target/debug/typo`).

```sh
mise run macos:gen     # generate Typo.xcodeproj
mise run macos:dev     # build Debug and launch
mise run macos:build   # build Debug
mise run macos:test    # TypoKit unit tests
```

Point the CLI at a local `mise run core:dev` with whatever env/`typo config` the CLI already supports — this app no longer talks to the HTTP API directly.

Debug builds are ad-hoc signed. Grant Accessibility to both **Typo** (overlay anchor) and the **`typo` CLI** binary after rebuilds if shortcuts stop working.

## Data

| What                                                                          | Where                                                                                                         |
| ----------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| Access token, prompts, settings                                               | CLI: `~/.config/typo/` (`auth.json`, `settings.json`)                                                         |
| History                                                                       | Typo Cloud via `typo history` (signed in)                                                                     |
| Flashcards                                                                    | Typo Cloud via `typo flashcards` (signed in)                                                                  |
| GUI-only prefs (indicator, launch at login, skipped sign-in, custom CLI path) | `UserDefaults` (`cc.yuler.typo.macos`)                                                                        |
| Notch preview (hidden; non-notched displays only)                             | `defaults write cc.yuler.typo.macos forceNotchPreview -bool true`, or Option-click **Indicator:** in Settings |
| Logs                                                                          | `~/Library/Logs/Typo/typo.log`                                                                                |

## Release package

CI (`.github/workflows/release.yml`, `desktop-macos` job) builds a **universal** Developer ID–signed, notarized DMG:

`typo_<version>_macos.dmg`

Local (unsigned / ad-hoc):

```sh
VERSION=1.8.0 mise run macos:package
```

With a local Developer ID identity and notarization secrets in the environment, set `SIGN_IDENTITY`, `TEAM_ID`, and `NOTARIZE=1` (see `DEV.md`).

## Not yet

In-app auto-update (e.g. Sparkle) is still a follow-up; users install new versions from GitHub Releases / the downloads page.
