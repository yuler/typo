#!/usr/bin/env bash
set -euo pipefail

# Manual tag release helper (escape hatch for auto-tag-release).
# Git tags (vX.Y.Z) are the single source of truth; repo files stay at 0.0.0.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ -z "${1:-}" ]]; then
  if command -v gum >/dev/null 2>&1; then
    bump=$(gum choose --header "Select version bump:" "patch" "minor" "major")
  else
    echo "Usage: ./scripts/bump.sh <patch|minor|major>" >&2
    exit 1
  fi
else
  bump="$1"
fi

if [[ ! "$bump" =~ ^(patch|minor|major)$ ]]; then
  echo "Error: bump must be one of: patch, minor, major" >&2
  exit 1
fi

current="$("$ROOT/scripts/resolve-version.sh")"
IFS='.' read -r major minor patch <<< "$current"

case "$bump" in
  major) major=$((major + 1)); minor=0; patch=0 ;;
  minor) minor=$((minor + 1)); patch=0 ;;
  patch) patch=$((patch + 1)) ;;
esac

next="${major}.${minor}.${patch}"
tag="v${next}"

echo "Current version: v${current}"
echo "Next tag:        ${tag}"

git tag -a "$tag" -m "Release ${tag}"

if command -v gum >/dev/null 2>&1; then
  if gum confirm "Push tag ${tag} to origin?"; then
    git push origin "$tag"
  else
    echo "Tag ${tag} created locally. Push manually with: git push origin ${tag}"
  fi
else
  echo "Tag ${tag} created locally. Push with: git push origin ${tag}"
fi
