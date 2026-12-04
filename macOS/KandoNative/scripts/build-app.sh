#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "This packaging script must run on macOS." >&2
  exit 1
fi

swift build -c release --triple arm64-apple-macosx13.0

APP_DIR="$ROOT_DIR/build/Kando Native.app"
BIN_PATH="$(swift build -c release --triple arm64-apple-macosx13.0 --show-bin-path)"
EXECUTABLE="$BIN_PATH/KandoNative"
DIST_DIR="$ROOT_DIR/dist"
DMG="$DIST_DIR/Kando-Native-arm64.dmg"

if [[ ! -x "$EXECUTABLE" ]]; then
  echo "Expected arm64 executable was not produced: $EXECUTABLE" >&2
  exit 1
fi

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$DIST_DIR"
cp "$EXECUTABLE" "$APP_DIR/Contents/MacOS/KandoNative"
/usr/bin/lipo -verify_arch arm64 "$APP_DIR/Contents/MacOS/KandoNative"
printf 'APPL????' > "$APP_DIR/Contents/PkgInfo"

cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>KandoNative</string>
    <key>CFBundleIdentifier</key><string>menu.kando.KandoNative</string>
    <key>CFBundleName</key><string>Kando Native</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>LSMultipleInstancesProhibited</key><true/>
    <key>NSHighResolutionCapable</key><true/>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key><string>Kando Native URL Commands</string>
            <key>CFBundleURLSchemes</key>
            <array><string>kando-native</string></array>
        </dict>
    </array>
    <key>NSAppleEventsUsageDescription</key>
    <string>Kando Native uses macOS automation APIs for configured application and window actions.</string>
</dict>
</plist>
PLIST

if [[ -n "${CODESIGN_IDENTITY:-}" ]]; then
  codesign --force --deep --options runtime --timestamp --sign "$CODESIGN_IDENTITY" "$APP_DIR"
else
  echo "CODESIGN_IDENTITY is unset; creating an ad-hoc signed developer build."
  codesign --force --deep --sign - "$APP_DIR"
fi
codesign --verify --deep --strict "$APP_DIR"

/usr/bin/hdiutil create -volname "Kando Native" -srcfolder "$APP_DIR" -ov -format UDZO "$DMG"

if [[ -n "${APPLE_ID:-}" && -n "${APPLE_TEAM_ID:-}" && -n "${APPLE_APP_PASSWORD:-}" ]]; then
  if [[ -z "${CODESIGN_IDENTITY:-}" ]]; then
    echo "Notarization requires a Developer ID CODESIGN_IDENTITY." >&2
    exit 1
  fi
  xcrun notarytool submit "$DMG" \
    --apple-id "$APPLE_ID" \
    --team-id "$APPLE_TEAM_ID" \
    --password "$APPLE_APP_PASSWORD" \
    --wait
  xcrun stapler staple "$APP_DIR"
  xcrun stapler staple "$DMG"
  xcrun stapler validate "$DMG"
else
  echo "Notarization skipped. Set APPLE_ID, APPLE_TEAM_ID and APPLE_APP_PASSWORD to notarize a Developer ID build."
fi

echo "Created arm64 app bundle: $APP_DIR"
echo "Created disk image: $DMG"
