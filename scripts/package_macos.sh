#!/usr/bin/env bash
set -euo pipefail

APP_NAME="ThingsAlike"
BUNDLE_ID="com.pelosek2525.thingsalike"
VERSION="${APP_VERSION:-1.0.0}"
BUILD_NUMBER="${GITHUB_RUN_NUMBER:-1}"
DIST_DIR="dist"
APP_DIR="${DIST_DIR}/${APP_NAME}.app"
DMG_NAME="${APP_NAME}-macOS-Universal.dmg"
ZIP_NAME="${APP_NAME}-macOS-Universal.zip"

echo "==> Building ${APP_NAME} Universal release binary (arm64 + x86_64)..."
swift build -c release --arch arm64 --arch x86_64

BIN_PATH=""
for candidate in \
  ".build/apple/Products/Release/${APP_NAME}" \
  ".build/release/${APP_NAME}"; do
  if [[ -f "${candidate}" ]]; then
    BIN_PATH="${candidate}"
    break
  fi
done

if [[ -z "${BIN_PATH}" ]]; then
  echo "ERROR: Could not locate built binary for ${APP_NAME}"
  find .build -maxdepth 5 -type f -name "${APP_NAME}" || true
  exit 1
fi

echo "==> Located binary: ${BIN_PATH}"
lipo -info "${BIN_PATH}"

echo "==> Generating AppIcon.icns..."
rm -rf "${DIST_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS" "${APP_DIR}/Contents/Resources"
swift scripts/generate_icon.swift "${DIST_DIR}/AppIcon.iconset"
iconutil -c icns "${DIST_DIR}/AppIcon.iconset" -o "${APP_DIR}/Contents/Resources/AppIcon.icns"
rm -rf "${DIST_DIR}/AppIcon.iconset"

echo "==> Assembling ${APP_DIR}..."
cp "${BIN_PATH}" "${APP_DIR}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP_DIR}/Contents/MacOS/${APP_NAME}"

printf "APPL????" > "${APP_DIR}/Contents/PkgInfo"

cat > "${APP_DIR}/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>ThingsAlike</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.productivity</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
    <key>NSCalendarsFullAccessUsageDescription</key>
    <string>ThingsAlike displays your upcoming calendar events alongside your Today and Upcoming to-dos.</string>
    <key>NSCalendarsUsageDescription</key>
    <string>ThingsAlike displays your upcoming calendar events alongside your Today and Upcoming to-dos.</string>
</dict>
</plist>
EOF

echo "==> Ad-hoc code signing..."
codesign --force --deep --sign - "${APP_DIR}"
codesign --verify --verbose "${APP_DIR}"

echo "==> Creating ${ZIP_NAME}..."
ditto -c -k --sequesterRsrc --keepParent "${APP_DIR}" "${DIST_DIR}/${ZIP_NAME}"

echo "==> Creating ${DMG_NAME}..."
DMG_STAGING="${DIST_DIR}/dmg-staging"
mkdir -p "${DMG_STAGING}"
cp -R "${APP_DIR}" "${DMG_STAGING}/${APP_NAME}.app"
ln -s /Applications "${DMG_STAGING}/Applications"

CREATED=0
for attempt in 1 2 3; do
  if hdiutil create -volname "${APP_NAME}" -srcfolder "${DMG_STAGING}" -ov -format UDZO "${DIST_DIR}/${DMG_NAME}"; then
    CREATED=1
    break
  fi
  echo "hdiutil attempt ${attempt} failed, retrying in 3s..."
  sleep 3
done
rm -rf "${DMG_STAGING}"

if [[ "${CREATED}" -ne 1 ]]; then
  echo "ERROR: Failed to create DMG after 3 attempts."
  exit 1
fi

echo "==> Packaging complete:"
ls -lh "${DIST_DIR}"
