#!/usr/bin/env bash
# Install the latest signed + notarized Typo.app from GitHub Releases into /Applications/Typo.app.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib/ui.sh
source "${ROOT_DIR}/scripts/lib/ui.sh"

REPO="${TYPO_REPO:-yuler/typo}"
ASSET="typo-macos.dmg" # version-less alias published by release.yml
APP_NAME="Typo"
DEST="/Applications/${APP_NAME}.app"

[[ "$(uname -s)" == "Darwin" ]] || { ui_err "macos:install:prod only runs on macOS"; exit 1; }

work="$(mktemp -d -t typo-prod.XXXXXX)"
mnt="${work}/mnt"
cleanup() {
  if [[ -d "$mnt" ]]; then
    hdiutil detach "$mnt" -quiet || true
  fi
  rm -rf "$work"
}
trap cleanup EXIT

ui_header "Install ${APP_NAME} (latest release)"

if command -v gh >/dev/null 2>&1; then
  ui_spin "Downloading ${ASSET}" \
    gh release download --repo "$REPO" --pattern "$ASSET" --pattern "${ASSET}.sha256" --dir "$work"
else
  base="https://github.com/${REPO}/releases/latest/download"
  ui_spin "Downloading ${ASSET}" curl -fsSL -o "${work}/${ASSET}" "${base}/${ASSET}"
  ui_spin "Downloading ${ASSET}.sha256" curl -fsSL -o "${work}/${ASSET}.sha256" "${base}/${ASSET}.sha256"
fi

ui_step "Verifying SHA-256"
(cd "$work" && shasum -a 256 -c "${ASSET}.sha256" >/dev/null) || { ui_err "checksum mismatch for ${ASSET}"; exit 1; }

mkdir -p "$mnt"
hdiutil attach "${work}/${ASSET}" -nobrowse -readonly -quiet -mountpoint "$mnt"
src="${mnt}/${APP_NAME}.app"
[[ -d "$src" ]] || { ui_err "${APP_NAME}.app not found in ${ASSET}"; exit 1; }

if ! codesign --verify --deep --strict "$src" 2>/dev/null; then
  ui_err "code signature check failed for ${src}"
  exit 1
fi
spctl --assess --type execute "$src" 2>/dev/null || ui_warn "Gatekeeper assessment failed (not notarized?)"

if pgrep -x "$APP_NAME" >/dev/null; then
  ui_step "Quitting running ${APP_NAME}"
  osascript -e "quit app \"${APP_NAME}\"" >/dev/null 2>&1 || pkill -x "$APP_NAME" || true
  sleep 1
fi

ui_step "Copying to ${DEST}"
rm -rf "$DEST"
ditto "$src" "$DEST"

version="$(defaults read "${DEST}/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo unknown)"
open "$DEST"
ui_ok "Installed and launched ${APP_NAME} ${version}"
