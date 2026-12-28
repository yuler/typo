#!/usr/bin/env bash
# Build the "Typo Dev" variant (Release) and install it to /Applications/Typo Dev.app, next to prod Typo.app.
# The GUI shares the `typo` CLI on PATH (`mise run cli:install` for a local build); it bundles no CLI of its own.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib/ui.sh
source "${ROOT_DIR}/scripts/lib/ui.sh"

APP_NAME="Typo Dev"
MACOS_DIR="${ROOT_DIR}/macos"
DERIVED="${MACOS_DIR}/build"
BUILT_APP="${DERIVED}/Build/Products/Release/${APP_NAME}.app"
DEST="/Applications/${APP_NAME}.app"

[[ "$(uname -s)" == "Darwin" ]] || { ui_err "macos:install only runs on macOS"; exit 1; }
for dep in xcodegen xcodebuild; do
  command -v "$dep" >/dev/null 2>&1 || { ui_err "missing dependency: $dep"; exit 1; }
done

ui_header "Install ${APP_NAME}"

ui_spin "Generating Xcode project" bash -c "cd '${MACOS_DIR}' && xcodegen generate --quiet"
ui_spin "Building ${APP_NAME} (Release)" \
  xcodebuild -project "${MACOS_DIR}/Typo.xcodeproj" -scheme Typo -configuration Release \
  -xcconfig "${MACOS_DIR}/Dev.xcconfig" -derivedDataPath "$DERIVED" \
  -skipPackagePluginValidation -skipMacroValidation -quiet build

[[ -d "$BUILT_APP" ]] || { ui_err "build did not produce ${BUILT_APP}"; exit 1; }

if pgrep -x "$APP_NAME" >/dev/null; then
  ui_step "Quitting running ${APP_NAME}"
  pkill -x "$APP_NAME" || true
  sleep 1
fi

ui_step "Copying to ${DEST}"
rm -rf "$DEST"
ditto "$BUILT_APP" "$DEST"

if ! command -v typo >/dev/null 2>&1 && [[ ! -x "${HOME}/.local/bin/typo" ]]; then
  ui_warn "typo CLI not found; run 'mise run cli:install' (local) or 'mise run cli:install:prod'"
fi

open "$DEST"
ui_ok "Installed and launched ${DEST}"
ui_step "Grant Accessibility to '${APP_NAME}' if prompted; default shortcuts are ⌥⇧⌘X and ⌥⇧⌘/"
