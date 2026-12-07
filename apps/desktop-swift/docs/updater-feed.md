# Desktop updater feed (Swift keys)

Shared with Tauri + Qt:

`https://github.com/yuler/typo/releases/latest/download/latest.json`

Swift Mac sideload keys:

| Key | Artifact |
|-----|----------|
| `darwin-aarch64-swift` | `typo-swift_<ver>_aarch64.zip` |
| `darwin-x86_64-swift` | `typo-swift_<ver>_x64.zip` |

Signatures are base64-encoded minisign `.sig` files using the existing Tauri
minisign key (`TAURI_SIGNING_PRIVATE_KEY`).
