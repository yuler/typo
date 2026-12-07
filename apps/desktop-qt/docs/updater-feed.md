# Desktop updater feed

All Typo desktop clients share:

`https://github.com/yuler/typo/releases/latest/download/latest.json`

This is the Tauri updater schema (`version`, `notes`, `pub_date`, `platforms`).

## Platform keys

Existing Tauri keys (do not rename):

- `darwin-x86_64`, `darwin-aarch64` (+ `-app` aliases)
- `linux-x86_64` (+ `-appimage` / `-deb`)
- `windows-x86_64` (+ `-nsis`)

Additional keys for native clients:

| Key                    | Client            | Artifact                             |
| ---------------------- | ----------------- | ------------------------------------ |
| `linux-x86_64-qt`      | Qt Linux sideload | `typo-qt_<ver>_linux_x86_64.tar.gz`  |
| `linux-aarch64-qt`     | Qt Linux sideload | `typo-qt_<ver>_linux_aarch64.tar.gz` |
| `darwin-aarch64-swift` | Swift Mac         | `typo-swift_<ver>_aarch64.zip`       |
| `darwin-x86_64-swift`  | Swift Mac         | `typo-swift_<ver>_x64.zip`           |

Each platform value is `{ "url": "...", "signature": "<base64 of minisign .sig file>" }`.

Signing uses the **same minisign key** as Tauri (`TAURI_SIGNING_PRIVATE_KEY` /
`TAURI_SIGNING_PRIVATE_KEY_PASSWORD` release secrets). Public key matches
`apps/desktop/src-tauri/tauri.conf.json`.

Omarchy/pacman installs are **not** updated by this feed — users stay on
omarchy-pkgs. The Qt client detects `/usr` installs and skips in-app updates.
