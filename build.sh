#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_NAME="FocusChime"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"

rm -rf "$APP_BUNDLE" "$ICONSET_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

echo "1) Generating app icon..."
swift "$ROOT_DIR/generate_icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"

echo "2) Compiling Swift sources..."
ARCH="$(uname -m)"
swiftc \
  -O \
  -parse-as-library \
  -target "${ARCH}-apple-macosx14.0" \
  -framework SwiftUI \
  -framework AppKit \
  -framework AVFoundation \
  -framework Combine \
  "$ROOT_DIR/Sources/Models.swift" \
  "$ROOT_DIR/Sources/SoundEngine.swift" \
  "$ROOT_DIR/Sources/StatsStore.swift" \
  "$ROOT_DIR/Sources/FocusTimerManager.swift" \
  "$ROOT_DIR/Sources/FloatingHUD.swift" \
  "$ROOT_DIR/Sources/StatsView.swift" \
  "$ROOT_DIR/Sources/ContentView.swift" \
  "$ROOT_DIR/Sources/AppMain.swift" \
  -o "$MACOS_DIR/$APP_NAME"

echo "3) Writing Info.plist..."
cat > "$CONTENTS_DIR/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>微歇</string>
    <key>CFBundleExecutable</key>
    <string>FocusChime</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.local.focuschime</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>微歇 FocusChime</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.1.0</string>
    <key>CFBundleVersion</key>
    <string>2</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

echo "4) Signing bundle (ad-hoc)..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "5) Installing to /Applications/$APP_NAME.app..."
rm -rf "/Applications/$APP_NAME.app"
cp -R "$APP_BUNDLE" "/Applications/$APP_NAME.app"

echo "Done! Installed at /Applications/$APP_NAME.app"
