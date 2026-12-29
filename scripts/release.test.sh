#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

PASS_COUNT=0

assert_kv() {
  local plan="$1" key="$2" expected="$3" actual
  actual="$(printf '%s\n' "$plan" | awk -F= -v k="$key" '$1 == k { print substr($0, length(k) + 2); exit }')"
  if [[ "$actual" != "$expected" ]]; then
    echo "FAIL: expected ${key}='${expected}', got '${actual}'" >&2
    printf '%s\n' "$plan" >&2
    exit 1
  fi
}

run_plan() {
  local out="$TMP/plan.out"
  : > "$out"
  GITHUB_OUTPUT="$out" "$@" bash "$ROOT/scripts/release-plan.sh" >/dev/null
  cat "$out"
}

pass() {
  PASS_COUNT=$((PASS_COUNT + 1))
}

# --- 1. release-plan.sh tests ---
REPO="$TMP/repo"
mkdir -p "$REPO"
cd "$REPO"
git init -q -b main
git config user.name "Test"
git config user.email "test@example.com"

mkdir -p cli desktop/macos desktop/linux desktop/tauri packages/ui packages/releases website .github/workflows scripts
touch README.md
git add . && git commit -qm "chore: init"
git tag -a v1.0.0 -m "Release v1.0.0"

# 1a. Pure macOS change
echo "swift" > desktop/macos/App.swift
git add . && git commit -qm "feat(macos): update indicator"
plan="$(run_plan env EVENT_NAME=push)"
assert_kv "$plan" skip false
assert_kv "$plan" version 1.0.1
assert_kv "$plan" create_tag true
assert_kv "$plan" run_cli false
assert_kv "$plan" run_macos true
assert_kv "$plan" run_linux false
assert_kv "$plan" run_windows false
assert_kv "$plan" scopes "desktop-macos"
pass

# 1b. Multi-scope accumulation since last tag (e.g., previous release failed)
echo "rs" > cli/main.rs
git add . && git commit -qm "feat(cli): add flag [minor]"
plan="$(run_plan env EVENT_NAME=push)"
assert_kv "$plan" skip false
assert_kv "$plan" version 1.1.0
assert_kv "$plan" run_cli true
assert_kv "$plan" run_macos true
assert_kv "$plan" run_linux false
assert_kv "$plan" run_windows false
assert_kv "$plan" scopes "cli, desktop-macos"
pass

git tag -a v1.1.0 -m "Release v1.1.0"

# 1b2. Pure CLI change also triggers desktop-macos (since Typo.app bundles the CLI)
echo "rs2" > cli/update.rs
git add . && git commit -qm "fix(cli): refine prompt sync"
plan="$(run_plan env EVENT_NAME=push)"
assert_kv "$plan" skip false
assert_kv "$plan" run_cli true
assert_kv "$plan" run_macos true
assert_kv "$plan" run_linux false
assert_kv "$plan" run_windows false
assert_kv "$plan" scopes "cli, desktop-macos"
pass

git tag -a v1.1.1 -m "Release v1.1.1"

# 1c. Pure Linux change
echo "cpp" > desktop/linux/main.cpp
git add . && git commit -qm "fix(linux): tray icon"
plan="$(run_plan env EVENT_NAME=push)"
assert_kv "$plan" skip false
assert_kv "$plan" run_cli false
assert_kv "$plan" run_macos false
assert_kv "$plan" run_linux true
assert_kv "$plan" run_windows false
assert_kv "$plan" scopes "desktop-linux"
pass

git tag -a v1.1.2 -m "Release v1.1.2"

# 1d. Windows change via shared packages/ui
echo "ts" > packages/ui/button.ts
git add . && git commit -qm "fix(ui): focus ring"
plan="$(run_plan env EVENT_NAME=push)"
assert_kv "$plan" skip false
assert_kv "$plan" run_cli false
assert_kv "$plan" run_macos false
assert_kv "$plan" run_linux false
assert_kv "$plan" run_windows true
assert_kv "$plan" scopes "desktop-windows"
pass

git tag -a v1.1.3 -m "Release v1.1.3"

# 1e. Workflow / release script / website / packages/releases changes do not auto-release
echo "yml" > .github/workflows/release.yml
echo "sh" > scripts/release-plan.sh
echo "website" > website/index.html
echo "rel" > packages/releases/v1.json
git add . && git commit -qm "ci(release): tweak workflow"
plan="$(run_plan env EVENT_NAME=push)"
assert_kv "$plan" skip true
pass

# 1f. [skip] and [SKIP RELEASE] block push release, and skipped commits are excluded from scope routing
echo "linux2" > desktop/linux/win.cpp
git add . && git commit -qm "chore(linux): wip [SKIP RELEASE]"
plan="$(run_plan env EVENT_NAME=push)"
assert_kv "$plan" skip true
pass

echo "cli2" > cli/lib.rs
git add . && git commit -qm "chore(cli): wip [skip]"
plan="$(run_plan env EVENT_NAME=push)"
assert_kv "$plan" skip true
pass

# Subsequent normal macOS commit should ONLY trigger macOS, not skipped linux/cli commits
echo "swift2" > desktop/macos/Menu.swift
git add . && git commit -qm "fix(macos): menu alignment"
plan="$(run_plan env EVENT_NAME=push)"
assert_kv "$plan" skip false
assert_kv "$plan" run_cli false
assert_kv "$plan" run_macos true
assert_kv "$plan" run_linux false
assert_kv "$plan" run_windows false
assert_kv "$plan" scopes "desktop-macos"
pass

# 1g. workflow_dispatch ignores [skip] in HEAD, honors explicit scope toggles & version override
echo "skip_head" > cli/skip.rs
git add . && git commit -qm "chore: pause [skip]"
plan="$(run_plan env EVENT_NAME=workflow_dispatch INPUT_CLI=true INPUT_MACOS=false INPUT_LINUX=false INPUT_WINDOWS=false INPUT_VERSION=2.0.0)"
assert_kv "$plan" skip false
assert_kv "$plan" version 2.0.0
assert_kv "$plan" create_tag true
assert_kv "$plan" run_cli true
assert_kv "$plan" run_macos false
assert_kv "$plan" run_linux false
assert_kv "$plan" run_windows false
assert_kv "$plan" scopes "cli"
pass

# 1h. workflow_dispatch with all scopes false skips
plan="$(run_plan env EVENT_NAME=workflow_dispatch INPUT_CLI=false INPUT_MACOS=false INPUT_LINUX=false INPUT_WINDOWS=false)"
assert_kv "$plan" skip true
pass

# 1i. Manual tag push builds all 4 scopes without creating a new tag
plan="$(run_plan env EVENT_NAME=push REF_TYPE=tag REF_NAME=v3.0.0)"
assert_kv "$plan" skip false
assert_kv "$plan" version 3.0.0
assert_kv "$plan" create_tag false
assert_kv "$plan" run_cli true
assert_kv "$plan" run_macos true
assert_kv "$plan" run_linux true
assert_kv "$plan" run_windows true
assert_kv "$plan" scopes "cli, desktop-macos, desktop-linux, desktop-windows"
pass

# --- 2. release-carry-forward.sh tests ---
MOCK_GH="$TMP/mock-gh"
cat > "$MOCK_GH" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

cmd="$1"
sub="$2"
shift 2

if [[ "$cmd" != "release" ]]; then
  echo "Unexpected gh command: $cmd" >&2
  exit 1
fi

case "$sub" in
  list)
    if [[ "${MOCK_LIST_FAIL:-false}" == "true" ]]; then
      echo "API error" >&2
      exit 1
    fi
    printf '%s' "${MOCK_EXISTING_RELEASE:-}"
    ;;
  view)
    if [[ "${MOCK_VIEW_FAIL:-false}" == "true" ]]; then
      echo "Not found" >&2
      exit 1
    fi
    printf '%s' "${MOCK_LATEST_TAG:-}"
    ;;
  download)
    tag="$1"
    shift
    dir="."
    patterns=()
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --repo) shift 2 ;;
        --dir) dir="$2"; shift 2 ;;
        --clobber) shift ;;
        -p) patterns+=("$2"); shift 2 ;;
        *) shift ;;
      esac
    done
    mkdir -p "$dir"
    for p in "${patterns[@]}"; do
      if [[ "${MOCK_MISSING_FILE:-}" == "$p" ]]; then
        continue
      fi
      printf 'carried:%s:%s\n' "$tag" "$p" > "${dir}/${p}"
    done
    ;;
  *)
    echo "Unexpected gh release subcommand: $sub" >&2
    exit 1
    ;;
esac
EOF
chmod +x "$MOCK_GH"

# 2a. All scopes built -> no-op
ASSETS="$TMP/assets-all"
mkdir -p "$ASSETS"
GH_BIN="$MOCK_GH" ASSETS_DIR="$ASSETS" RUN_CLI=true RUN_MACOS=true RUN_LINUX=true RUN_WINDOWS=true \
  MOCK_LIST_FAIL=true bash "$ROOT/scripts/release-carry-forward.sh" >/dev/null
pass

# 2b. macOS-only build carries forward CLI + Linux + Windows without touching fresh macOS assets
ASSETS="$TMP/assets-macos"
mkdir -p "$ASSETS"
printf 'fresh-dmg\n' > "$ASSETS/typo-macos.dmg"
printf 'fresh-appcast\n' > "$ASSETS/appcast.xml"
GH_BIN="$MOCK_GH" ASSETS_DIR="$ASSETS" REPO="yuler/typo" \
  RUN_CLI=false RUN_MACOS=true RUN_LINUX=false RUN_WINDOWS=false \
  MOCK_EXISTING_RELEASE="v2.0.6" MOCK_LATEST_TAG="v2.0.6" \
  bash "$ROOT/scripts/release-carry-forward.sh" >/dev/null

[[ "$(cat "$ASSETS/typo-macos.dmg")" == "fresh-dmg" ]]
[[ "$(cat "$ASSETS/appcast.xml")" == "fresh-appcast" ]]
[[ -s "$ASSETS/typo-windows-x64-setup.exe" ]]
[[ -s "$ASSETS/latest.json" ]]
[[ -s "$ASSETS/typo-gui-amd64.deb" ]]
[[ -s "$ASSETS/typo-cli-aarch64-apple-darwin.tar.gz" ]]
[[ -s "$ASSETS/typo-cli-x86_64-pc-windows-msvc.zip" ]]
pass

# 2c. Fresh repo with no releases skips carry-forward cleanly
ASSETS="$TMP/assets-fresh"
mkdir -p "$ASSETS"
GH_BIN="$MOCK_GH" ASSETS_DIR="$ASSETS" \
  RUN_CLI=false RUN_MACOS=true RUN_LINUX=false RUN_WINDOWS=false \
  MOCK_EXISTING_RELEASE="" \
  bash "$ROOT/scripts/release-carry-forward.sh" >/dev/null
pass

# 2d. Fail-closed on gh API error
if GH_BIN="$MOCK_GH" ASSETS_DIR="$ASSETS" \
  RUN_CLI=false RUN_MACOS=true RUN_LINUX=true RUN_WINDOWS=true \
  MOCK_LIST_FAIL=true \
  bash "$ROOT/scripts/release-carry-forward.sh" >/dev/null 2>&1; then
  echo "FAIL: expected non-zero exit on API failure" >&2
  exit 1
fi
pass

# 2e. Fail-closed on missing carried-forward asset
ASSETS="$TMP/assets-missing"
mkdir -p "$ASSETS"
if GH_BIN="$MOCK_GH" ASSETS_DIR="$ASSETS" \
  RUN_CLI=true RUN_MACOS=true RUN_LINUX=true RUN_WINDOWS=false \
  MOCK_EXISTING_RELEASE="v2.0.6" MOCK_LATEST_TAG="v2.0.6" MOCK_MISSING_FILE="latest.json" \
  bash "$ROOT/scripts/release-carry-forward.sh" >/dev/null 2>&1; then
  echo "FAIL: expected non-zero exit when carried-forward asset is missing" >&2
  exit 1
fi
pass

# --- 3. Workflow structural & YAML validation ---
WF="$ROOT/.github/workflows/release.yml"
ruby -ryaml -e "YAML.load_file('$WF')"
for marker in \
  'bash scripts/release-plan.sh' \
  'bash scripts/release-carry-forward.sh' \
  "needs.plan.outputs.run_cli == 'true'" \
  "needs.plan.outputs.run_macos == 'true'" \
  "needs.plan.outputs.run_linux == 'true'" \
  "needs.plan.outputs.run_windows == 'true'" \
  "!contains(needs.*.result, 'failure')" \
  'Updated Scopes:' \
  '--latest'; do
  grep -qF -- "$marker" "$WF" || { echo "FAIL: missing '$marker' in release.yml" >&2; exit 1; }
done
pass

printf 'All %d release regression checks passed.\n' "$PASS_COUNT"
