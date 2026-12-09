#!/bin/sh
set -eu

# Typo Desktop + CLI installer (macOS & Linux)
# Usage:
#   curl -fsSL https://typo.yuler.cc/install-desktop.sh | sh
#
# Environment variables:
#   TYPO_VERSION      Version tag to install (default: latest)
#   TYPO_INSTALL_DIR  CLI destination directory (default: ~/.local/bin)
#   TYPO_APP_DIR      macOS Applications directory (default: /Applications)

REPO="yuler/typo"
VERSION="${TYPO_VERSION:-latest}"
APP_DIR="${TYPO_APP_DIR:-/Applications}"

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

release_base_url() {
  if [ "$VERSION" = "latest" ]; then
    printf 'https://github.com/%s/releases/latest/download' "$REPO"
  else
    case "$VERSION" in
      v*) tag="$VERSION" ;;
      *)  tag="v${VERSION}" ;;
    esac
    printf 'https://github.com/%s/releases/download/%s' "$REPO" "$tag"
  fi
}

verify_sha256() {
  file="$1"
  checksum_file="$2"

  expected="$(awk '{print $1}' "$checksum_file")"
  if [ -z "$expected" ]; then
    err "checksum file is empty for $file"
  fi

  if command -v sha256sum >/dev/null 2>&1; then
    actual="$(sha256sum "$file" | awk '{print $1}')"
  elif command -v shasum >/dev/null 2>&1; then
    actual="$(shasum -a 256 "$file" | awk '{print $1}')"
  else
    err "neither sha256sum nor shasum found; cannot verify checksum for $file"
  fi

  if [ "$expected" != "$actual" ]; then
    err "checksum mismatch for $file (expected $expected, got $actual)"
  fi
}

download_file() {
  url="$1"
  dest="$2"
  info "Downloading ${url}..."
  curl -fsSL "$url" -o "$dest"
  if ! curl -fsSL "${url}.sha256" -o "${dest}.sha256"; then
    err "failed to download checksum for ${url}"
  fi
  info "Verifying SHA256 checksum..."
  verify_sha256 "$dest" "${dest}.sha256"
}

install_cli_script() {
  info "Installing typo CLI..."
  curl -fsSL https://typo.yuler.cc/install.sh | TYPO_VERSION="$VERSION" sh
}

install_macos() {
  need_cmd hdiutil
  base="$(release_base_url)"

  if [ "$VERSION" = "latest" ]; then
    dmg_name="typo-macos.dmg"
  else
    ver="${VERSION#v}"
    dmg_name="typo_${ver}_macos.dmg"
  fi

  tmpdir="$(mktemp -d)"
  mnt="${tmpdir}/mnt"
  mkdir -p "$mnt"

  cleanup_macos() {
    if mount | grep -q " on ${mnt} "; then
      hdiutil detach "$mnt" -quiet || hdiutil detach "$mnt" -force -quiet || true
    fi
    rm -rf "$tmpdir"
  }
  trap cleanup_macos EXIT INT TERM

  download_file "${base}/${dmg_name}" "${tmpdir}/${dmg_name}"

  info "Mounting ${dmg_name}..."
  hdiutil attach "${tmpdir}/${dmg_name}" -nobrowse -readonly -mountpoint "$mnt" -quiet

  if [ ! -d "${mnt}/Typo.app" ]; then
    err "Typo.app not found inside ${dmg_name}"
  fi

  target_dir="$APP_DIR"
  if [ ! -w "$target_dir" ]; then
    target_dir="${HOME}/Applications"
    mkdir -p "$target_dir"
    warn "${APP_DIR} is not writable; installing Typo.app to ${target_dir}"
  fi

  info "Installing Typo.app to ${target_dir}/Typo.app..."
  rm -rf "${target_dir}/Typo.app"
  cp -R "${mnt}/Typo.app" "${target_dir}/Typo.app"

  hdiutil detach "$mnt" -quiet || true

  install_cli_script

  printf '\n'
  info "Done! Launch Typo from ${target_dir}/Typo.app."
}

install_linux() {
  arch="$(uname -m)"
  base="$(release_base_url)"
  tmpdir="$(mktemp -d)"
  trap 'rm -rf "$tmpdir"' EXIT INT TERM

  case "$arch" in
    x86_64|amd64)
      deb_arch="amd64"
      rpm_arch="x86_64"
      ;;
    aarch64|arm64)
      deb_arch="arm64"
      rpm_arch="aarch64"
      ;;
    *)
      err "unsupported Linux architecture: $arch"
      ;;
  esac

  if command -v apt-get >/dev/null 2>&1 && [ "$deb_arch" = "amd64" ]; then
    download_file "${base}/typo-cli-${deb_arch}.deb" "${tmpdir}/typo-cli.deb"
    download_file "${base}/typo-gui-amd64.deb" "${tmpdir}/typo-gui.deb"
    info "Installing packages with apt..."
    sudo apt-get install -y "${tmpdir}/typo-cli.deb" "${tmpdir}/typo-gui.deb"
    printf '\n'
    info "Done! Run 'typo-gui' or open Typo from your app launcher."
    return 0
  fi

  if command -v dnf >/dev/null 2>&1 && [ "$rpm_arch" = "x86_64" ]; then
    download_file "${base}/typo-cli-${rpm_arch}.rpm" "${tmpdir}/typo-cli.rpm"
    download_file "${base}/typo-gui-x86_64.rpm" "${tmpdir}/typo-gui.rpm"
    info "Installing packages with dnf..."
    sudo dnf install -y "${tmpdir}/typo-cli.rpm" "${tmpdir}/typo-gui.rpm"
    printf '\n'
    info "Done! Run 'typo-gui' or open Typo from your app launcher."
    return 0
  fi

  if command -v zypper >/dev/null 2>&1 && [ "$rpm_arch" = "x86_64" ]; then
    download_file "${base}/typo-cli-${rpm_arch}.rpm" "${tmpdir}/typo-cli.rpm"
    download_file "${base}/typo-gui-x86_64.rpm" "${tmpdir}/typo-gui.rpm"
    info "Installing packages with zypper..."
    sudo zypper --non-interactive install --allow-unsigned-rpm "${tmpdir}/typo-cli.rpm" "${tmpdir}/typo-gui.rpm"
    printf '\n'
    info "Done! Run 'typo-gui' or open Typo from your app launcher."
    return 0
  fi

  warn "No prebuilt desktop package for this distro/architecture (${arch}); installing the typo CLI instead."
  install_cli_script
  printf '\n'
  info "For Arch Linux or building typo-gui from source, see https://typo.yuler.cc/docs/install-and-setup"
}

main() {
  need_cmd curl

  case "$(uname -s)" in
    Darwin) install_macos ;;
    Linux)  install_linux ;;
    *)      err "unsupported operating system: $(uname -s). On Windows, run: irm https://typo.yuler.cc/install.ps1 | iex" ;;
  esac
}

main "$@"
