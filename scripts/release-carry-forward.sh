#!/usr/bin/env bash
set -euo pipefail

RUN_CLI="${RUN_CLI:-true}"
RUN_MACOS="${RUN_MACOS:-true}"
RUN_LINUX="${RUN_LINUX:-true}"
RUN_WINDOWS="${RUN_WINDOWS:-true}"
ASSETS_DIR="${ASSETS_DIR:-release-assets}"
REPO="${REPO:-}"
GH_BIN="${GH_BIN:-gh}"

CARRY_FILES=()

if [[ "$RUN_CLI" != "true" ]]; then
  CARRY_FILES+=(
    "typo-cli-aarch64-apple-darwin.tar.gz"
    "typo-cli-aarch64-apple-darwin.tar.gz.sha256"
    "typo-cli-x86_64-apple-darwin.tar.gz"
    "typo-cli-x86_64-apple-darwin.tar.gz.sha256"
    "typo-cli-x86_64-unknown-linux-gnu.tar.gz"
    "typo-cli-x86_64-unknown-linux-gnu.tar.gz.sha256"
    "typo-cli-aarch64-unknown-linux-gnu.tar.gz"
    "typo-cli-aarch64-unknown-linux-gnu.tar.gz.sha256"
    "typo-cli-x86_64-pc-windows-msvc.zip"
    "typo-cli-x86_64-pc-windows-msvc.zip.sha256"
    "typo-cli-amd64.deb"
    "typo-cli-amd64.deb.sha256"
    "typo-cli-arm64.deb"
    "typo-cli-arm64.deb.sha256"
    "typo-cli-x86_64.rpm"
    "typo-cli-x86_64.rpm.sha256"
    "typo-cli-aarch64.rpm"
    "typo-cli-aarch64.rpm.sha256"
  )
fi

if [[ "$RUN_MACOS" != "true" ]]; then
  CARRY_FILES+=(
    "typo-macos.dmg"
    "typo-macos.dmg.sha256"
    "appcast.xml"
  )
fi

if [[ "$RUN_LINUX" != "true" ]]; then
  CARRY_FILES+=(
    "typo-gui-amd64.deb"
    "typo-gui-amd64.deb.sha256"
    "typo-gui-x86_64.rpm"
    "typo-gui-x86_64.rpm.sha256"
  )
fi

if [[ "$RUN_WINDOWS" != "true" ]]; then
  CARRY_FILES+=(
    "typo-windows-x64-setup.exe"
    "typo-windows-x64-setup.exe.sha256"
    "latest.json"
  )
fi

if [[ ${#CARRY_FILES[@]} -eq 0 ]]; then
  echo "All scopes were built; no assets to carry forward."
  exit 0
fi

REPO_ARGS=()
if [[ -n "$REPO" ]]; then
  REPO_ARGS=(--repo "$REPO")
fi

# Distinguish a fresh repository (no releases yet) from API/auth/network errors (fail-closed).
EXISTING_RELEASE="$("$GH_BIN" release list "${REPO_ARGS[@]}" --limit 1 --json tagName -q '.[0].tagName')"
if [[ -z "$EXISTING_RELEASE" ]]; then
  echo "No previous GitHub release found; skipping carry-forward."
  exit 0
fi

PREV_TAG="$("$GH_BIN" release view "${REPO_ARGS[@]}" --json tagName -q .tagName)"
if [[ -z "$PREV_TAG" ]]; then
  echo "Error: failed to resolve latest release tag for carry-forward" >&2
  exit 1
fi

mkdir -p "$ASSETS_DIR"
echo "Carrying forward ${#CARRY_FILES[@]} unchanged assets from ${PREV_TAG} into ${ASSETS_DIR}..."

DOWNLOAD_ARGS=(release download "$PREV_TAG" "${REPO_ARGS[@]}" --dir "$ASSETS_DIR" --clobber)
for file in "${CARRY_FILES[@]}"; do
  DOWNLOAD_ARGS+=(-p "$file")
done

"$GH_BIN" "${DOWNLOAD_ARGS[@]}"

MISSING=()
for file in "${CARRY_FILES[@]}"; do
  if [[ ! -s "${ASSETS_DIR}/${file}" ]]; then
    MISSING+=("$file")
  fi
done

if [[ ${#MISSING[@]} -gt 0 ]]; then
  echo "Error: fail-closed carry-forward aborted — missing assets from ${PREV_TAG}:" >&2
  printf '  - %s\n' "${MISSING[@]}" >&2
  exit 1
fi

echo "Verified all ${#CARRY_FILES[@]} carried-forward assets from ${PREV_TAG}."
