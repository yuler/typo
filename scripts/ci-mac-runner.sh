#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${ROOT_DIR}/.env"
REPO="${GITHUB_REPO:-yuler/typo}"
VAR_NAME="CI_USE_SELF_HOSTED_MAC"

info() {
  printf '==> %s\n' "$*"
}

err() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

usage() {
  cat <<'EOF'
Usage: scripts/ci-mac-runner.sh <command>

Commands:
  local    Set CI_USE_SELF_HOSTED_MAC=true (GitHub repo variable + local .env)
  hosted   Set CI_USE_SELF_HOSTED_MAC=false (GitHub repo variable + local .env)
  status   Show remote repo variable, local .env value, and self-hosted runner status
EOF
}

update_env_file() {
  local value="$1"
  if [[ ! -f "$ENV_FILE" ]]; then
    printf '%s=%s\n' "$VAR_NAME" "$value" >"$ENV_FILE"
    return
  fi

  if grep -q "^${VAR_NAME}=" "$ENV_FILE"; then
    local tmp
    tmp="$(mktemp)"
    awk -v k="$VAR_NAME" -v v="$value" '
      index($0, k "=") == 1 { print k "=" v; next }
      { print }
    ' "$ENV_FILE" >"$tmp"
    mv "$tmp" "$ENV_FILE"
  else
    printf '\n%s=%s\n' "$VAR_NAME" "$value" >>"$ENV_FILE"
  fi
}

set_mode() {
  local value="$1"
  command -v gh >/dev/null 2>&1 || err "gh CLI is required"

  info "Setting GitHub variable ${VAR_NAME}=${value} on ${REPO}"
  gh variable set "$VAR_NAME" --repo "$REPO" --body "$value"

  info "Updating ${ENV_FILE} (${VAR_NAME}=${value})"
  update_env_file "$value"
}

show_status() {
  local remote_val="unset"
  if command -v gh >/dev/null 2>&1; then
    remote_val="$(gh variable get "$VAR_NAME" --repo "$REPO" 2>/dev/null || printf 'unset')"
  else
    remote_val="gh not installed"
  fi

  local local_val="unset"
  if [[ -f "$ENV_FILE" ]]; then
    local_val="$(grep -E "^${VAR_NAME}=" "$ENV_FILE" | tail -n 1 | cut -d= -f2- || true)"
    local_val="${local_val:-unset}"
  fi

  printf 'remote (%s): %s=%s\n' "$REPO" "$VAR_NAME" "$remote_val"
  printf 'local  (.env):      %s=%s\n' "$VAR_NAME" "$local_val"

  if command -v gh >/dev/null 2>&1; then
    printf 'runners:\n'
    local runners
    runners="$(gh api "repos/${REPO}/actions/runners" --jq '.runners[] | "  - \(.name): \(.status) (busy=\(.busy), labels=\(.labels | map(.name) | join(",")))"' 2>/dev/null || true)"
    if [[ -n "$runners" ]]; then
      printf '%s\n' "$runners"
    else
      printf '  (none)\n'
    fi
  fi
}

cmd="${1:-status}"
case "$cmd" in
  local|on|true)
    set_mode "true"
    ;;
  hosted|off|false)
    set_mode "false"
    ;;
  status)
    show_status
    ;;
  -h|--help|help)
    usage
    ;;
  *)
    usage >&2
    exit 1
    ;;
esac
