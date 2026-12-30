# typo for macOS

Menu bar UI shell over the **`typo` CLI engine**. Select text in any app, press a shortcut; the CLI captures, rewrites (via Typo Cloud), and pastes back. Auth, prompts, history, and local config live in the CLI (`~/.config/typo`), not in this app.

- **⇧⌘X** → `typo refine --selection --paste --json`
- **⇧⌘/** opens Quick Pick next to the selection; refine runs without paste, preview in the overlay, then `typo paste` on accept.

Requires macOS 14+ and Accessibility permission. Release builds bundle a universal **`typo` CLI** binary inside `Typo.app/Contents/Helpers/typo` (and still support a custom CLI path in Settings or an external `typo` on `PATH` for local development). The helper lives outside `Contents/MacOS` because default APFS is case-insensitive, and `MacOS/typo` would overwrite the GUI executable `MacOS/Typo`.

## Bundled CLI

Release packages embed the universal `typo` CLI at `Typo.app/Contents/Helpers/typo` so the app works out of the box and updates atomically with Sparkle. For standalone terminal use, install the CLI separately from [GitHub Releases](https://github.com/yuler/typo/releases) (`typo-cli-*-apple-darwin*.tar.gz`); both share `~/.config/typo`.

## Layout

```
macos/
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
mise run macos:gen           # generate Typo.xcodeproj
mise run macos:dev           # build Typo Dev (Debug) and launch it from macos/build
mise run macos:build         # build Typo Dev (Debug)
mise run macos:install       # build Typo Dev (Release) into /Applications/Typo Dev.app and launch
mise run macos:install:prod  # install the latest signed Typo.app from GitHub Releases
mise run macos:test          # TypoKit unit tests
mise run macos:icon:dev      # regenerate the DEV icon from AppIcon (ImageMagick)
```

### Typo Dev vs Typo

Local builds use the **Typo Dev** variant so they can be installed and run next to the released app (Chrome Canary style). `project.yml` holds the prod identity; [`Dev.xcconfig`](Dev.xcconfig) overrides only the `TYPO_*` variables:

| What                 | Typo (prod, `macos:package` / `macos:install:prod`) | Typo Dev (`macos:dev` / `macos:install`)        |
| -------------------- | --------------------------------------------------- | ----------------------------------------------- |
| App                  | `/Applications/Typo.app`                            | `/Applications/Typo Dev.app` (or `macos/build`) |
| Bundle ID / defaults | `cc.yuler.typo.macos`                               | `cc.yuler.typo.macos.dev`                       |
| Icon                 | `AppIcon`                                           | `AppIconDev` (amber + DEV banner), menu bar dot |
| Logs                 | `~/Library/Logs/Typo/`                              | `~/Library/Logs/Typo-dev/`                      |
| Default shortcuts    | ⇧⌘X, ⇧⌘/                                            | ⌥⇧⌘X, ⌥⇧⌘/                                      |
| Sparkle updates      | Signed release builds only                          | Off (version `0.0.0`)                           |
| `typo` CLI           | Bundled in `Contents/Helpers/typo`                  | `typo` on `PATH` (`mise run cli:install`)       |

Both apps share the CLI's `~/.config/typo` (auth, prompts, settings): the GUI is a shell over the CLI, so there is no separate dev data store. Accessibility is granted per bundle ID, so grant it to Typo Dev separately. The app has no URL scheme or keychain items to isolate.

Point the CLI at a local `mise run core:dev` with whatever env/`typo config` the CLI already supports — this app no longer talks to the HTTP API directly.

Debug builds are ad-hoc signed. Grant Accessibility to both **Typo** (overlay anchor) and the **`typo` CLI** binary after rebuilds if shortcuts stop working.

## Data

| What                                                                          | Where                                                                                                         |
| ----------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| Access token, prompts, settings                                               | CLI: `~/.config/typo/` (`auth.json`, `settings.json`)                                                         |
| History                                                                       | Typo Cloud via `typo history` (signed in)                                                                     |
| Flashcards                                                                    | Typo Cloud via `typo flashcard` (signed in)                                                                   |
| GUI-only prefs (indicator, launch at login, skipped sign-in, custom CLI path) | `UserDefaults` (`cc.yuler.typo.macos`; Typo Dev: `cc.yuler.typo.macos.dev`)                                   |
| Notch preview (hidden; non-notched displays only)                             | `defaults write cc.yuler.typo.macos forceNotchPreview -bool true`, or Option-click **Indicator:** in Settings |
| Logs                                                                          | `~/Library/Logs/Typo/typo.log` (Typo Dev: `~/Library/Logs/Typo-dev/typo.log`)                                 |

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
