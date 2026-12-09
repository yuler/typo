#!/bin/sh
set -eu

# Typo CLI installer
# Usage:
#   curl -fsSL https://typo.yuler.cc/install.sh | sh
#
# Environment variables:
#   TYPO_VERSION      Version tag to install (default: latest)
#   TYPO_INSTALL_DIR  Destination directory (default: ~/.local/bin)

REPO="yuler/typo"
BIN_NAME="typo"
INSTALL_DIR="${TYPO_INSTALL_DIR:-${XDG_BIN_HOME:-$HOME/.local/bin}}"
VERSION="${TYPO_VERSION:-latest}"

info() {
  printf '==> %s\n' "$*"
}

warn() {
  printf 'warning: %s\n' "$*" >&2
}

err() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

need_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    err "required command not found: $1"
  fi
}

detect_target() {
  os="$(uname -s)"
  arch="$(uname -m)"

  case "$os" in
    Linux)  os_part="unknown-linux-gnu" ;;
    Darwin) os_part="apple-darwin" ;;
    *)      err "unsupported operating system: $os" ;;
  esac

  case "$arch" in
    x86_64|amd64)   arch_part="x86_64" ;;
    aarch64|arm64)  arch_part="aarch64" ;;
    *)              err "unsupported architecture: $arch" ;;
  esac

  printf '%s-%s' "$arch_part" "$os_part"
}

verify_sha256() {
  file="$1"
  checksum_file="$2"

  expected="$(awk '{print $1}' "$checksum_file")"
  if command -v sha256sum >/dev/null 2>&1; then
    actual="$(sha256sum "$file" | awk '{print $1}')"
  elif command -v shasum >/dev/null 2>&1; then
    actual="$(shasum -a 256 "$file" | awk '{print $1}')"
  else
    warn "neither sha256sum nor shasum found; skipping checksum verification"
    return 0
  fi

  if [ "$expected" != "$actual" ]; then
    err "checksum mismatch for $file (expected $expected, got $actual)"
  fi
}

install_from_release() {
  target="$1"
  archive="typo-cli-${target}.tar.gz"

  if [ "$VERSION" = "latest" ]; then
    base_url="https://github.com/${REPO}/releases/latest/download"
  else
    case "$VERSION" in
      v*) tag="$VERSION" ;;
      *)  tag="v${VERSION}" ;;
    esac
    base_url="https://github.com/${REPO}/releases/download/${tag}"
  fi

  archive_url="${base_url}/${archive}"
  checksum_url="${archive_url}.sha256"

  tmpdir="$(mktemp -d)"
  trap 'rm -rf "$tmpdir"' EXIT INT TERM

  info "Downloading ${BIN_NAME} (${target}) from ${archive_url}..."
  if ! curl -fsSL "$archive_url" -o "${tmpdir}/${archive}" 2>/dev/null; then
    return 1
  fi

  if curl -fsSL "$checksum_url" -o "${tmpdir}/${archive}.sha256" 2>/dev/null; then
    info "Verifying SHA256 checksum..."
    verify_sha256 "${tmpdir}/${archive}" "${tmpdir}/${archive}.sha256"
  fi

  tar -xzf "${tmpdir}/${archive}" -C "$tmpdir"

  bin_path="$(find "$tmpdir" -type f -name "$BIN_NAME" | head -n 1)"
  if [ -z "$bin_path" ]; then
    err "archive did not contain '${BIN_NAME}' binary"
  fi

  mkdir -p "$INSTALL_DIR"
  if [ -L "${INSTALL_DIR}/${BIN_NAME}" ]; then
    rm -f "${INSTALL_DIR}/${BIN_NAME}"
  fi
  install -m 755 "$bin_path" "${INSTALL_DIR}/${BIN_NAME}"
  info "Installed ${BIN_NAME} to ${INSTALL_DIR}/${BIN_NAME}"
  return 0
}

install_from_source() {
  if ! command -v cargo >/dev/null 2>&1; then
    err "no prebuilt binary available yet and 'cargo' is not installed. Install Rust (https://rustup.rs) and run: cargo install --git https://github.com/${REPO}.git typo-cli"
  fi

  warn "prebuilt binary not available for this version/target; building from source with cargo..."
  cargo install --git "https://github.com/${REPO}.git" typo-cli --locked
  info "Installed ${BIN_NAME} via cargo"
}

check_path() {
  case ":${PATH}:" in
    *":${INSTALL_DIR}:"*) ;;
    *)
      printf '\n'
      warn "${INSTALL_DIR} is not in your PATH. Add it to your shell profile:"
      printf '  export PATH="%s:$PATH"\n' "$INSTALL_DIR"
      ;;
  esac
}

main() {
  need_cmd curl
  need_cmd tar

  target="$(detect_target)"

  if install_from_release "$target"; then
    check_path
  else
    install_from_source
  fi

  printf '\n'
  info "Done! Run '${BIN_NAME} --help' to get started."
}

main "$@"
