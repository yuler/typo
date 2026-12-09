# typo for macOS

Native SwiftUI client. It lives in the menu bar: select text in any app, press a shortcut, and the refined text replaces the selection.

- **⇧⌘X** refines the selection in place, using the default prompt or a `/key` written at the start or end of the text.
- **⇧⌘/** opens Quick Pick next to the selection to choose a slash prompt or type one; the result previews before it is pasted.

Requires macOS 14 or later and Accessibility access (to read the selection and paste back).

## Layout

```
macos/
├── project.yml       # XcodeGen spec; Typo.xcodeproj is generated, not committed
├── TypoKit/          # SwiftPM package: API client, slash prompts, history, diff (no AppKit; tested on Linux and macOS)
└── Typo/
    ├── App/          # @main, menu bar scene, environment
    ├── Models/       # @Observable state: preferences, account, prompts, history, refiner
    ├── System/       # Accessibility, selection/paste bridge, Keychain, shortcuts, login item, logs
    ├── Overlay/      # Non-activating panels: status capsule and Quick Pick
    ├── UI/           # Menu bar popover, History window, Settings tabs
    └── Resources/    # Assets and Localizable.xcstrings (en, zh-Hans)
```

## Develop

Needs Xcode 16+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
mise run macos:gen     # generate Typo.xcodeproj
mise run macos:dev     # build Debug and launch
mise run macos:build   # build Debug
mise run macos:test    # TypoKit unit tests
```

Point a Debug build at a local `mise run core:dev`:

```sh
TYPO_API_BASE_URL=http://localhost:3000 open macos/build/Build/Products/Debug/Typo.app
```

Debug builds are ad-hoc signed, so macOS may ask for Accessibility access again after a rebuild. Remove the old Typo entry in System Settings → Privacy & Security → Accessibility if the toggle looks on but shortcuts do nothing.

## Data

| What                             | Where                                   |
| -------------------------------- | --------------------------------------- |
| Access token                     | Keychain, service `cc.yuler.typo.macos` |
| Prompts, local history, identity | `~/Library/Application Support/Typo/`   |
| Preferences                      | `UserDefaults` (`cc.yuler.typo.macos`)  |
| Logs                             | `~/Library/Logs/Typo/typo.log`          |

Signed in, prompts and history come from Typo Cloud. Signed out, prompts are local and the last 200 refinements are kept on this Mac; anonymous use is limited to 5 refinements every 15 minutes.

Requests use the User-Agent `Typo macOS/<version> (macOS; <host>)`. The server's `Typo Desktop` minimum-version gate does not apply to this client.

## Not yet

Auto-update, Developer ID signing and notarization, and a release job are planned for a follow-up.
