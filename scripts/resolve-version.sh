#!/usr/bin/env bash
set -euo pipefail

# Unified version resolver for local builds and CI.
# Priority:
#   1. TYPO_VERSION env var (strips optional leading "v")
#   2. Highest SemVer vX.Y.Z Git tag in the repository
#   3. Safe fallback: 0.0.0

if [[ -n "${TYPO_VERSION:-}" ]]; then
  echo "${TYPO_VERSION#v}"
  exit 0
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TAG="$(
  git -C "$ROOT" tag --list 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname 2>/dev/null \
    | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
    | head -n 1 || true
)"

if [[ -n "$TAG" ]]; then
  echo "${TAG#v}"
else
  echo "0.0.0"
fi
