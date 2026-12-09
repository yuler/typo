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

have_libxkbcommon() {
  if command -v ldconfig >/dev/null 2>&1; then
    if ldconfig -p 2>/dev/null | grep -q 'libxkbcommon\.so'; then
      return 0
    fi
  fi

  for path in \
    /usr/lib/libxkbcommon.so.0 \
    /usr/lib64/libxkbcommon.so.0 \
    /usr/lib/x86_64-linux-gnu/libxkbcommon.so.0 \
    /usr/lib/aarch64-linux-gnu/libxkbcommon.so.0 \
    /lib/x86_64-linux-gnu/libxkbcommon.so.0 \
    /lib/aarch64-linux-gnu/libxkbcommon.so.0
  do
    if [ -e "$path" ]; then
      return 0
    fi
  done
  return 1
}

print_libxkbcommon_fix() {
  if command -v pacman >/dev/null 2>&1; then
    printf '  sudo pacman -S --needed libxkbcommon\n'
  elif command -v apt-get >/dev/null 2>&1; then
    printf '  sudo apt install libxkbcommon0\n'
  elif command -v dnf >/dev/null 2>&1; then
    printf '  sudo dnf install libxkbcommon\n'
  elif command -v zypper >/dev/null 2>&1; then
    printf '  sudo zypper install libxkbcommon0\n'
  else
    printf '  Install libxkbcommon with your package manager\n'
  fi
}

print_missing_lib_fix() {
  lib="$1"
  case "$lib" in
    libxdo.so.*)
      if command -v pacman >/dev/null 2>&1; then
        printf '  sudo pacman -S --needed xdotool\n'
      elif command -v apt-get >/dev/null 2>&1; then
        printf '  sudo apt install libxdo3\n'
      elif command -v dnf >/dev/null 2>&1; then
        printf '  sudo dnf install libxdo\n'
      elif command -v zypper >/dev/null 2>&1; then
        printf '  sudo zypper install xdotool\n'
      else
        printf '  Install xdotool / libxdo with your package manager\n'
      fi
      ;;
    libxkbcommon.so.*)
      print_libxkbcommon_fix
      ;;
    *)
      printf '  Install the package that provides %s\n' "$lib"
      ;;
  esac
}

check_linux_runtime() {
  [ "$(uname -s)" = "Linux" ] || return 0

  bin="${INSTALL_DIR}/${BIN_NAME}"
  if [ -x "$bin" ] && "$bin" --help >/dev/null 2>&1; then
    :
  elif [ -x "$bin" ] && command -v ldd >/dev/null 2>&1; then
    missing="$(ldd "$bin" 2>/dev/null | awk '/not found/{print $1}' | sort -u | tr '\n' ' ')"
    if [ -n "$missing" ]; then
      printf '\n'
      warn "${BIN_NAME} is missing shared libraries: ${missing}"
      for lib in $missing; do
        print_missing_lib_fix "$lib"
      done
    else
      printf '\n'
      warn "${BIN_NAME} could not start. Run \`ldd ${bin}\` for details."
    fi
  elif ! have_libxkbcommon; then
    printf '\n'
    warn "libxkbcommon is required to run ${BIN_NAME} but was not found. Install it:"
    print_libxkbcommon_fix
  elif [ -x "$bin" ]; then
    printf '\n'
    warn "${BIN_NAME} could not start. Run \`ldd ${bin}\` to see missing libraries."
  fi

  case "${XDG_SESSION_TYPE:-}${WAYLAND_DISPLAY:+wayland}" in
    *wayland*)
      if ! command -v wl-copy >/dev/null 2>&1 || ! command -v wl-paste >/dev/null 2>&1; then
        printf '\n'
        warn "On Wayland, install wl-clipboard so ${BIN_NAME} can read/write the selection."
      fi
      if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && ! command -v ydotool >/dev/null 2>&1; then
        warn "On Wayland (non-Hyprland), install ydotool for Ctrl+C / Ctrl+V injection."
      fi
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

  check_linux_runtime

  printf '\n'
  info "Done! Run '${BIN_NAME} --help' to get started."
}

main "$@"
