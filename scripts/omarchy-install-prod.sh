#!/usr/bin/env bash
# Install the Omarchy plugin from the latest GitHub release tag (no release asset:
# extracts plugins/omarchy from the tag's source tarball), then link it in place of
# the dev checkout and reload the Omarchy shell via omarchy-plugin.sh.
#
# Env: TYPO_REPO (default yuler/typo), TYPO_OMARCHY_TAG (pin a tag instead of latest),
#      XDG_DATA_HOME / XDG_CONFIG_HOME (install + host dirs), OMARCHY_SKIP_RELOAD=1.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib/ui.sh
source "${ROOT_DIR}/scripts/lib/ui.sh"

REPO="${TYPO_REPO:-yuler/typo}"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/typo/prod/omarchy"

work="$(mktemp -d -t typo-omarchy.XXXXXX)"
trap 'rm -rf "$work"' EXIT

ui_header "Install Typo Omarchy plugin (latest release)"

# Prefer an authenticated gh (no API rate limit); the repo is public, so curl works too.
use_gh=false
command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1 && use_gh=true

tag="${TYPO_OMARCHY_TAG:-}"
if [[ -z "$tag" ]]; then
  if $use_gh; then
    tag="$(gh release view --repo "$REPO" --json tagName -q .tagName)"
  else
    tag="$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest" | python3 -c 'import json,sys; print(json.load(sys.stdin)["tag_name"])')"
  fi
fi
[[ -n "$tag" ]] || { ui_err "could not resolve the latest release tag of ${REPO}"; exit 1; }

tarball="${work}/source.tar.gz"
if $use_gh; then
  ui_spin "Downloading ${REPO}@${tag} source" sh -c 'gh api "repos/$1/tarball/$2" > "$3"' _ "$REPO" "$tag" "$tarball"
else
  ui_spin "Downloading ${REPO}@${tag} source" \
    curl -fsSL -o "$tarball" "https://github.com/${REPO}/archive/refs/tags/${tag}.tar.gz"
fi

# The tarball has a single top-level dir (owner-repo-sha/); keep only plugins/omarchy.
mkdir -p "${work}/src"
tar -xzf "$tarball" -C "${work}/src" --strip-components=1 --wildcards '*/plugins/omarchy/*'
staged="${work}/src/plugins/omarchy"
[[ -f "${staged}/manifest.json" ]] || { ui_err "plugins/omarchy not found in ${tag}"; exit 1; }
echo "$tag" > "${staged}/VERSION"

ui_step "Installing to ${DEST}"
mkdir -p "$(dirname "$DEST")"
rm -rf "${DEST}.new"
cp -R "$staged" "${DEST}.new"
rm -rf "$DEST"
mv "${DEST}.new" "$DEST"

"${ROOT_DIR}/scripts/omarchy-plugin.sh" "$DEST"
ui_ok "Installed Typo Omarchy plugin ${tag} (run 'mise run omarchy:install' to switch back to the checkout)"
