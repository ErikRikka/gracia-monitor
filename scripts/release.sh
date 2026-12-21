#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT_DIR}"

if [ $# -ge 1 ]; then
  echo "$1" > "${ROOT_DIR}/VERSION"
fi

VERSION="$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")"
TAG="v${VERSION}"
DIST_DIR="${ROOT_DIR}/dist"

echo "Preparing release ${TAG}..."

swift test
./scripts/build-app.sh

if [ -n "$(git status --porcelain)" ]; then
  echo "Git working tree is dirty. Commit changes before running release.sh." >&2
  git status -s
  exit 1
fi

if ! git rev-parse "${TAG}" >/dev/null 2>&1; then
  git tag -a "${TAG}" -m "Gracia Monitor ${TAG}"
fi

git push origin main
git push origin "${TAG}"

gh release create "${TAG}" \
  "${DIST_DIR}/Gracia-Monitor-${VERSION}.dmg" \
  "${DIST_DIR}/Gracia-Monitor-macos-universal.zip" \
  "${DIST_DIR}/checksums.txt" \
  --title "Gracia Monitor ${TAG}" \
  --generate-notes

echo "Released ${TAG}"
