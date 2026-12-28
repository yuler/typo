#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN_DIR="${TYPO_INSTALL_DIR:-${XDG_BIN_HOME:-$HOME/.local/bin}}"
LINK_PATH="${BIN_DIR}/typo"
PROD_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/typo/prod"
PROD_BIN="${PROD_DIR}/typo"
DEBUG_BIN="${ROOT_DIR}/cli/target/debug/typo"
RELEASE_BIN="${ROOT_DIR}/cli/target/release/typo"
INSTALL_SCRIPT="${ROOT_DIR}/website/public/install.sh"

info() {
  printf '==> %s\n' "$*"
}

err() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

usage() {
  cat <<'EOF'
Usage: scripts/cli-install.sh <command> [options]

Commands:
  local [--release] [--no-build]   Build local CLI (default: debug) and symlink ~/.local/bin/typo to it
  prod  [--update] [--version VER] Symlink ~/.local/bin/typo to cached production release (downloads if missing)
  status                           Show which typo CLI binary is currently active
EOF
}

print_status() {
  if [[ ! -e "$LINK_PATH" && ! -L "$LINK_PATH" ]]; then
    printf 'status:  not installed (%s does not exist)\n' "$LINK_PATH"
    return 0
  fi

  local mode="standalone"
  local target="$LINK_PATH"

  if [[ -L "$LINK_PATH" ]]; then
    target="$(readlink -f "$LINK_PATH" 2>/dev/null || readlink "$LINK_PATH")"
    if [[ "$target" == "$DEBUG_BIN" ]]; then
      mode="local (debug)"
    elif [[ "$target" == "$RELEASE_BIN" ]]; then
      mode="local (release)"
    elif [[ "$target" == "$PROD_BIN" ]]; then
      mode="prod (cached)"
    else
      mode="custom symlink"
    fi
  fi

  local version="unavailable"
  if [[ -x "$LINK_PATH" ]]; then
    version="$("$LINK_PATH" --version 2>/dev/null || printf 'unknown')"
  else
    version="broken target"
  fi

  printf 'mode:    %s\n' "$mode"
  printf 'entry:   %s\n' "$LINK_PATH"
  if [[ "$target" != "$LINK_PATH" ]]; then
    printf 'target:  %s\n' "$target"
  fi
  printf 'version: %s\n' "$version"
}

cmd_local() {
  local profile="debug"
  local should_build=1

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --release)
        profile="release"
        shift
        ;;
      --no-build)
        should_build=0
        shift
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        err "unknown option for 'local': $1"
        ;;
    esac
  done

  local target_bin="$DEBUG_BIN"
  if [[ "$profile" == "release" ]]; then
    target_bin="$RELEASE_BIN"
  fi

  if [[ "$should_build" -eq 1 ]]; then
    info "Building local typo CLI (${profile})..."
    if [[ "$profile" == "release" ]]; then
      cargo build --release --manifest-path "${ROOT_DIR}/cli/Cargo.toml"
    else
      cargo build --manifest-path "${ROOT_DIR}/cli/Cargo.toml"
    fi
  fi

  if [[ ! -x "$target_bin" ]]; then
    err "local binary not found or not executable: ${target_bin}"
  fi

  mkdir -p "$BIN_DIR"
  ln -sfn "$target_bin" "$LINK_PATH"
  info "Switched typo CLI to local (${profile})"
  print_status
}

cmd_prod() {
  local force_update=0
  local version=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --update)
        force_update=1
        shift
        ;;
      --version)
        [[ $# -ge 2 ]] || err "--version requires a value"
        version="$2"
        force_update=1
        shift 2
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        err "unknown option for 'prod': $1"
        ;;
    esac
  done

  if [[ "$force_update" -eq 1 || ! -x "$PROD_BIN" ]]; then
    info "Installing production typo CLI into ${PROD_DIR}..."
    mkdir -p "$PROD_DIR"
    if [[ -n "$version" ]]; then
      TYPO_INSTALL_DIR="$PROD_DIR" TYPO_VERSION="$version" sh "$INSTALL_SCRIPT"
    else
      TYPO_INSTALL_DIR="$PROD_DIR" sh "$INSTALL_SCRIPT"
    fi
  fi

  if [[ ! -x "$PROD_BIN" ]]; then
    err "production binary not found at ${PROD_BIN} (prebuilt release may not be published yet)"
  fi

  mkdir -p "$BIN_DIR"
  ln -sfn "$PROD_BIN" "$LINK_PATH"
  info "Switched typo CLI to prod"
  print_status
}

main() {
  local cmd="${1:-status}"
  shift || true

  case "$cmd" in
    local)  cmd_local "$@" ;;
    prod)   cmd_prod "$@" ;;
    status) print_status ;;
    -h|--help) usage ;;
    *) err "unknown command: ${cmd} (expected: local, prod, status)" ;;
  esac
}

main "$@"
