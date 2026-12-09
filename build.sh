#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET_ARCH="$(uname -m)"
APP_BUNDLE="/Applications/Paperframe.app"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --arch)
      TARGET_ARCH="$2"
      shift 2
      ;;
    --output)
      APP_BUNDLE="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1" >&2
      echo "Usage: $0 [--arch arm64|x86_64] [--output /path/to/Paperframe.app]" >&2
      exit 1
      ;;
  esac
done

if [[ "$TARGET_ARCH" != "arm64" && "$TARGET_ARCH" != "x86_64" ]]; then
  echo "Unsupported architecture: $TARGET_ARCH (expected arm64 or x86_64)" >&2
  exit 1
fi

CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
BUILD_DIR="$PROJECT_DIR/build/$TARGET_ARCH"

rm -rf "$BUILD_DIR" "$APP_BUNDLE"
mkdir -p "$BUILD_DIR" "$MACOS_DIR" "$RESOURCES_DIR"

echo "Generating AppIcon.icns..."
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
swift "$PROJECT_DIR/Scripts/pack_icon.swift" "$PROJECT_DIR/Resources/AppIconSource.png" "$ICONSET_DIR" "$BUILD_DIR/icon_preview.png" "$PROJECT_DIR/Resources/AppIconUI.png"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"

echo "Compiling Paperframe binary ($TARGET_ARCH)..."
swiftc \
  -O \
  -target "${TARGET_ARCH}-apple-macos14.0" \
  -swift-version 5 \
  -framework Cocoa \
  -framework WebKit \
  -framework UniformTypeIdentifiers \
  -framework CoreImage \
  "$PROJECT_DIR/Sources"/*.swift \
  -o "$MACOS_DIR/Paperframe"

echo "Copying bundle resources..."
cp "$PROJECT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
cp "$PROJECT_DIR/Resources/index.html" "$RESOURCES_DIR/index.html"
cp "$PROJECT_DIR/Resources/i18n.js" "$RESOURCES_DIR/i18n.js"
cp "$PROJECT_DIR/Resources/AppIconUI.png" "$RESOURCES_DIR/AppIconUI.png"
chmod +x "$MACOS_DIR/Paperframe"

echo "Ad-hoc signing Paperframe.app..."
codesign --force --deep --sign - "$APP_BUNDLE"

if [[ "$APP_BUNDLE" == "/Applications/Paperframe.app" ]]; then
  echo "Registering with LaunchServices..."
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP_BUNDLE"
fi

echo "Built $APP_BUNDLE ($TARGET_ARCH) successfully."
