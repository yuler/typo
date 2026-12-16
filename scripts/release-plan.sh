#!/usr/bin/env bash
set -euo pipefail

EVENT_NAME="${EVENT_NAME:-push}"
REF_TYPE="${REF_TYPE:-branch}"
REF_NAME="${REF_NAME:-}"
HEAD_SHA="${HEAD_SHA:-$(git rev-parse HEAD)}"
INPUT_BUMP="${INPUT_BUMP:-patch}"
INPUT_VERSION="${INPUT_VERSION:-}"
INPUT_CLI="${INPUT_CLI:-true}"
INPUT_MACOS="${INPUT_MACOS:-true}"
INPUT_LINUX="${INPUT_LINUX:-true}"
INPUT_WINDOWS="${INPUT_WINDOWS:-true}"
OUTPUT_FILE="${GITHUB_OUTPUT:-}"

emit() {
  if [[ -n "$OUTPUT_FILE" ]]; then
    printf '%s=%s\n' "$1" "$2" >> "$OUTPUT_FILE"
  else
    printf '%s=%s\n' "$1" "$2"
  fi
}

to_bool() {
  case "${1:-}" in
    true|TRUE|1|yes) printf 'true' ;;
    *) printf 'false' ;;
  esac
}

is_skip_subject() {
  printf '%s\n' "$1" | grep -qiE '\[skip( release)?\]'
}

bump_semver() {
  local ver="$1"
  local level="$2"
  local major minor patch
  IFS='.' read -r major minor patch <<< "$ver"
  case "$level" in
    major) major=$((major + 1)); minor=0; patch=0 ;;
    minor) minor=$((minor + 1)); patch=0 ;;
    *)     patch=$((patch + 1)) ;;
  esac
  printf '%s.%s.%s' "$major" "$minor" "$patch"
}

format_scopes() {
  local list=()
  [[ "$1" == "true" ]] && list+=("cli")
  [[ "$2" == "true" ]] && list+=("desktop-macos")
  [[ "$3" == "true" ]] && list+=("desktop-linux")
  [[ "$4" == "true" ]] && list+=("desktop-windows")
  local out=""
  local item
  for item in "${list[@]}"; do
    if [[ -n "$out" ]]; then
      out+=", ${item}"
    else
      out="$item"
    fi
  done
  printf '%s' "$out"
}

skip_release() {
  echo "Skipping release: $1"
  emit skip true
  emit sha "$HEAD_SHA"
  emit version ""
  emit create_tag false
  emit run_cli false
  emit run_macos false
  emit run_linux false
  emit run_windows false
  emit scopes ""
  exit 0
}

emit_plan() {
  local version="$1"
  local create_tag="$2"
  local run_cli="$3"
  local run_macos="$4"
  local run_linux="$5"
  local run_windows="$6"
  local scopes
  scopes="$(format_scopes "$run_cli" "$run_macos" "$run_linux" "$run_windows")"

  emit skip false
  emit sha "$HEAD_SHA"
  emit version "$version"
  emit create_tag "$create_tag"
  emit run_cli "$run_cli"
  emit run_macos "$run_macos"
  emit run_linux "$run_linux"
  emit run_windows "$run_windows"
  emit scopes "$scopes"
}

# Manual tag push escape hatch: always build all scopes for the tagged version.
if [[ "$EVENT_NAME" == "push" && "$REF_TYPE" == "tag" ]]; then
  VERSION="${REF_NAME#v}"
  if [[ -z "$VERSION" ]]; then
    echo "Error: REF_NAME is required for tag push events" >&2
    exit 1
  fi
  echo "Releasing existing tag v${VERSION} at ${HEAD_SHA} (all scopes)"
  emit_plan "$VERSION" false true true true true
  exit 0
fi

HIGHEST_TAG="$(git tag --list 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -n 1 || true)"
CURRENT_VERSION="${HIGHEST_TAG#v}"
CURRENT_VERSION="${CURRENT_VERSION:-0.0.0}"

# Manual workflow_dispatch: honor explicit scope toggles and ignore [skip] markers.
if [[ "$EVENT_NAME" == "workflow_dispatch" ]]; then
  RUN_CLI="$(to_bool "$INPUT_CLI")"
  RUN_MACOS="$(to_bool "$INPUT_MACOS")"
  RUN_LINUX="$(to_bool "$INPUT_LINUX")"
  RUN_WINDOWS="$(to_bool "$INPUT_WINDOWS")"

  if [[ "$RUN_CLI" == "false" && "$RUN_MACOS" == "false" && "$RUN_LINUX" == "false" && "$RUN_WINDOWS" == "false" ]]; then
    skip_release "No scopes selected for workflow_dispatch"
  fi

  if [[ -n "$INPUT_VERSION" ]]; then
    VERSION="${INPUT_VERSION#v}"
    if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+([.-][0-9A-Za-z]+)*$ ]]; then
      echo "Error: invalid version override '${INPUT_VERSION}'" >&2
      exit 1
    fi
  else
    VERSION="$(bump_semver "$CURRENT_VERSION" "$INPUT_BUMP")"
  fi

  SCOPES="$(format_scopes "$RUN_CLI" "$RUN_MACOS" "$RUN_LINUX" "$RUN_WINDOWS")"
  echo "Manual release v${VERSION} at ${HEAD_SHA} (scopes: ${SCOPES})"
  emit_plan "$VERSION" true "$RUN_CLI" "$RUN_MACOS" "$RUN_LINUX" "$RUN_WINDOWS"
  exit 0
fi

# Auto-tag release from push to main.
HEAD_SUBJECT="$(git log -1 --pretty=%s "$HEAD_SHA")"
if is_skip_subject "$HEAD_SUBJECT"; then
  skip_release "HEAD subject contains [skip] or [skip release]"
fi

if [[ -n "$HIGHEST_TAG" ]]; then
  if git merge-base --is-ancestor "$HEAD_SHA" "$HIGHEST_TAG"; then
    skip_release "${HEAD_SHA} is already an ancestor of ${HIGHEST_TAG}"
  fi
  RANGE="${HIGHEST_TAG}..${HEAD_SHA}"
else
  RANGE="${HEAD_SHA}"
fi

NON_SKIPPED_SHAS=()
while IFS=$'\t' read -r commit_sha commit_subject || [[ -n "$commit_sha" ]]; do
  [[ -z "$commit_sha" ]] && continue
  if is_skip_subject "$commit_subject"; then
    continue
  fi
  NON_SKIPPED_SHAS+=("$commit_sha")
done < <(git log --no-merges --pretty='tformat:%H%x09%s' "$RANGE")

if [[ ${#NON_SKIPPED_SHAS[@]} -eq 0 ]]; then
  skip_release "No non-skipped commits since ${HIGHEST_TAG:-start}"
fi

CHANGED_FILES="$(
  for commit_sha in "${NON_SKIPPED_SHAS[@]}"; do
    git diff-tree --root --no-commit-id --name-only -r "$commit_sha"
  done | sort -u
)"

if [[ -z "$CHANGED_FILES" ]]; then
  skip_release "No changed files in non-skipped commits since ${HIGHEST_TAG:-start}"
fi

RUN_CLI=false
RUN_MACOS=false
RUN_LINUX=false
RUN_WINDOWS=false

while IFS= read -r file; do
  [[ -z "$file" ]] && continue
  case "$file" in
    cli/*)
      RUN_CLI=true
      # macOS bundles the typo CLI inside Typo.app, so CLI changes also cut a macOS release.
      RUN_MACOS=true
      ;;
    desktop/macos/*|scripts/generate-macos-appcast.mjs)
      RUN_MACOS=true
      ;;
    desktop/linux/*)
      RUN_LINUX=true
      ;;
    desktop/tauri/*|packages/languages/*|packages/ui/*|scripts/generate-tauri-latest-json.mjs|bun.lock|bunfig.toml|package.json)
      RUN_WINDOWS=true
      ;;
  esac
done <<< "$CHANGED_FILES"

if [[ "$RUN_CLI" == "false" && "$RUN_MACOS" == "false" && "$RUN_LINUX" == "false" && "$RUN_WINDOWS" == "false" ]]; then
  skip_release "No release-triggering paths changed since ${HIGHEST_TAG:-start}"
fi

LOG_MESSAGES="$(
  for commit_sha in "${NON_SKIPPED_SHAS[@]}"; do
    git log -1 --pretty='%B' "$commit_sha"
  done
)"

BUMP="patch"
if printf '%s\n' "$LOG_MESSAGES" | grep -q '\[major\]'; then
  BUMP="major"
elif printf '%s\n' "$LOG_MESSAGES" | grep -q '\[minor\]'; then
  BUMP="minor"
fi

VERSION="$(bump_semver "$CURRENT_VERSION" "$BUMP")"
SCOPES="$(format_scopes "$RUN_CLI" "$RUN_MACOS" "$RUN_LINUX" "$RUN_WINDOWS")"
echo "Planned auto-release v${VERSION} (${BUMP} from v${CURRENT_VERSION}) at ${HEAD_SHA} (scopes: ${SCOPES})"
emit_plan "$VERSION" true "$RUN_CLI" "$RUN_MACOS" "$RUN_LINUX" "$RUN_WINDOWS"
