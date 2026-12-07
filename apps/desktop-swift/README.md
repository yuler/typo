# Typo Desktop (Swift / SwiftUI)

Native macOS client in `apps/desktop-swift/`. Does **not** replace `apps/desktop`
(Tauri) or `apps/desktop-qt`.

Typo is a selected-text AI helper: capture → Typo Cloud rewrite → paste back.

## Requirements

- macOS 14+
- Xcode 15+
- Accessibility permission (System Settings → Privacy & Security → Accessibility)
- For applying updates: `minisign` (Homebrew: `brew install minisign`)

## Build & run

```sh
cd apps/desktop-swift
xcodebuild -project Typo.xcodeproj -scheme Typo -configuration Debug build
open build/Debug/Typo.app   # derived data path varies; prefer Xcode Run
```

Or open `Typo.xcodeproj` in Xcode and Run.

This Linux CI host cannot compile the Mac app; `desktop-swift-ci.yml` builds on
`macos-latest`.

## Shortcuts

Defaults match the existing Tauri Mac app (`CommandOrControl`):

- Selection / rewrite: **⌘⇧X**
- Quick Pick: **⌘⇧Space**

## Cloud API (v1)

Typo Cloud only (`https://app.typo.yuler.cc`): device auth, completions,
default/slash prompt sync. No Ollama/DeepSeek.

## Packaging (direct download / Developer ID)

Not App Store / not sandboxed.

```sh
./scripts/package-macos.sh
# produces build/typo-swift_<ver>_<arch>.zip containing Typo.app
# sign the zip with the same minisign key used by Tauri:
minisign -S -s /path/to/typo.key -m build/typo-swift_*.zip
```

Release signing uses GitHub secrets `TAURI_SIGNING_PRIVATE_KEY` (+ optional
password). Codesigning/notarization of the `.app` itself needs Apple Developer
ID secrets on the Mac runner (document / wire separately when available).

## In-app updater

Shared feed: `https://github.com/yuler/typo/releases/latest/download/latest.json`

Platform keys:

- `darwin-aarch64-swift`
- `darwin-x86_64-swift`

Same minisign public key as Tauri/Qt. See `docs/updater-feed.md`.

## i18n

`en` + `zh-Hans` Localizable.strings; follows system language.
