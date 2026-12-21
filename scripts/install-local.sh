#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Gracia Monitor.app"
SOURCE_APP="${ROOT_DIR}/dist/${APP_NAME}"
DEST_APP="/Applications/${APP_NAME}"

if [ ! -d "${SOURCE_APP}" ]; then
  echo "App bundle not found at ${SOURCE_APP}. Run ./scripts/build-app.sh first." >&2
  exit 1
fi

rm -rf "${DEST_APP}"
ditto "${SOURCE_APP}" "${DEST_APP}"
xattr -dr com.apple.quarantine "${DEST_APP}" 2>/dev/null || true
codesign --verify --deep --strict "${DEST_APP}"

echo "Installed: ${DEST_APP}"
defaults read "${DEST_APP}/Contents/Info.plist" CFBundleShortVersionString
