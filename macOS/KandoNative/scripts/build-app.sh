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
EXECUTABLE="$ROOT_DIR/.build/arm64-apple-macosx/release/KandoNative"
if [[ ! -x "$EXECUTABLE" ]]; then
  echo "Expected arm64 executable was not produced: $EXECUTABLE" >&2
  exit 1
fi

mkdir -p "$APP_DIR/Contents/MacOS"
cp "$EXECUTABLE" "$APP_DIR/Contents/MacOS/KandoNative"
/usr/bin/lipo -verify_arch arm64 "$APP_DIR/Contents/MacOS/KandoNative"
printf 'APPL????' > "$APP_DIR/Contents/PkgInfo"

cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>KandoNative</string>
    <key>CFBundleIdentifier</key>
    <string>menu.kando.KandoNative</string>
    <key>CFBundleName</key>
    <string>Kando Native</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP_DIR"
codesign --verify --deep --strict "$APP_DIR"
echo "Created arm64 app bundle: $APP_DIR"
