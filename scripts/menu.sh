#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib/ui.sh
source "$ROOT_DIR/scripts/lib/ui.sh"

if ! command -v gum >/dev/null 2>&1; then
  ui_err "gum is not installed. Run: mise install"
  exit 1
fi

if [[ ! -t 0 || ! -t 1 ]]; then
  ui_err "Interactive menu requires a TTY. Run 'mise tasks' to list tasks."
  exit 1
fi

ui_header "$(basename "$ROOT_DIR") Tasks"

selection="$(
  mise tasks --no-header \
    | awk '{ name=$1; $1=""; sub(/^[[:space:]]+/, ""); printf "%-22s %s\n", name, $0 }' \
    | gum filter --placeholder "Type to filter mise tasks..." --height 18
)"

[[ -z "$selection" ]] && exit 0

task="${selection%% *}"
ui_step "Running: mise run $task"
exec mise run "$task"
