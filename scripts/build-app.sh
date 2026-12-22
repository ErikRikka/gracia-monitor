#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Gracia Monitor"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
ICONSET_DIR="${ROOT_DIR}/.build/AppIcon.iconset"
DMG_STAGE="${ROOT_DIR}/.build/dmg-stage"

cd "${ROOT_DIR}"

VERSION="$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")"
if [ -z "${VERSION}" ]; then
  echo "VERSION file is empty" >&2
  exit 1
fi

BUILD_NUMBER="$(python3 -c '
import re, sys
parts = re.findall(r"\d+", sys.argv[1])
major = int(parts[0]) if parts else 1
minor = int(parts[1].ljust(2, "0")) if len(parts) > 1 else 0
patch = int(parts[2]) if len(parts) > 2 else 0
print((major * 100 + minor) * 100 + patch)
' "${VERSION}")"

echo "Building ${APP_NAME} v${VERSION} (build ${BUILD_NUMBER})..."

rm -rf "${DIST_DIR}" "${ICONSET_DIR}" "${DMG_STAGE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

echo "Compiling arm64..."
swift build -c release --arch arm64
ARM64_SRC="$(swift build -c release --arch arm64 --show-bin-path)/GraciaMonitor"
ARM64_BIN="${ROOT_DIR}/.build/GraciaMonitor-arm64"
cp "${ARM64_SRC}" "${ARM64_BIN}"

if [ "${SKIP_UNIVERSAL:-0}" != "1" ] && swift build -c release --arch x86_64; then
  X86_SRC="$(swift build -c release --arch x86_64 --show-bin-path)/GraciaMonitor"
  X86_BIN="${ROOT_DIR}/.build/GraciaMonitor-x86_64"
  cp "${X86_SRC}" "${X86_BIN}"
  echo "Creating universal binary (arm64 + x86_64)..."
  lipo -create -output "${MACOS_DIR}/GraciaMonitor" "${ARM64_BIN}" "${X86_BIN}"
else
  echo "Warning: building arm64-only binary."
  cp "${ARM64_BIN}" "${MACOS_DIR}/GraciaMonitor"
fi

chmod +x "${MACOS_DIR}/GraciaMonitor"
lipo -info "${MACOS_DIR}/GraciaMonitor"

swift "${ROOT_DIR}/scripts/make-icon.swift" "${ICONSET_DIR}"
iconutil -c icns "${ICONSET_DIR}" -o "${RESOURCES_DIR}/AppIcon.icns"
rm -rf "${ICONSET_DIR}"

if [ -d "${ROOT_DIR}/Resources/Fonts" ]; then
  mkdir -p "${RESOURCES_DIR}/Fonts"
  cp "${ROOT_DIR}/Resources/Fonts/"* "${RESOURCES_DIR}/Fonts/"
fi

cat > "${CONTENTS_DIR}/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>en</string>
        <string>ru</string>
    </array>
    <key>CFBundleDisplayName</key>
    <string>Gracia Monitor</string>
    <key>CFBundleExecutable</key>
    <string>GraciaMonitor</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.erikrikka.gracia-monitor</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Gracia Monitor</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

codesign --force --deep --sign - "${APP_BUNDLE}"
codesign --verify --deep --strict "${APP_BUNDLE}"

OTA_ZIP="${DIST_DIR}/Gracia-Monitor-macos-universal.zip"
DMG_PATH="${DIST_DIR}/Gracia-Monitor-${VERSION}.dmg"

echo "Packaging OTA archive..."
ditto -c -k --sequesterRsrc --keepParent "${APP_BUNDLE}" "${OTA_ZIP}"

echo "Packaging DMG..."
mkdir -p "${DMG_STAGE}"
cp -R "${APP_BUNDLE}" "${DMG_STAGE}/${APP_NAME}.app"
ln -s /Applications "${DMG_STAGE}/Applications"
hdiutil create -volname "${APP_NAME}" -srcfolder "${DMG_STAGE}" -ov -format UDZO "${DMG_PATH}"
rm -rf "${DMG_STAGE}"

(
  cd "${DIST_DIR}"
  shasum -a 256 "Gracia-Monitor-macos-universal.zip" "Gracia-Monitor-${VERSION}.dmg" > checksums.txt
)

echo "Built artifacts:"
ls -lh "${DIST_DIR}"
cat "${DIST_DIR}/checksums.txt"
