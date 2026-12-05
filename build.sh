#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_BUNDLE="/Applications/Paperframe.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
BUILD_DIR="$PROJECT_DIR/build"

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR" "$MACOS_DIR" "$RESOURCES_DIR"

echo "Generating AppIcon.icns..."
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
swift "$PROJECT_DIR/Scripts/pack_icon.swift" "$PROJECT_DIR/Resources/AppIconSource.png" "$ICONSET_DIR" "$BUILD_DIR/icon_preview.png"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"

echo "Compiling Paperframe binary..."
swiftc \
  -O \
  -target arm64-apple-macos14.0 \
  -swift-version 5 \
  -framework Cocoa \
  -framework WebKit \
  -framework UniformTypeIdentifiers \
  "$PROJECT_DIR/Sources/main.swift" \
  -o "$MACOS_DIR/Paperframe"

echo "Copying bundle resources..."
cp "$PROJECT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
cp "$PROJECT_DIR/Resources/index.html" "$RESOURCES_DIR/index.html"
chmod +x "$MACOS_DIR/Paperframe"

echo "Ad-hoc signing Paperframe.app..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Registering with LaunchServices..."
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP_BUNDLE"

echo "Built $APP_BUNDLE successfully."
