#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PROJECT_DIR/Resources/Info.plist")"
DIST_DIR="$PROJECT_DIR/dist"

rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"

package_arch() {
  local ARCH="$1"
  local STAGE_DIR="$DIST_DIR/stage-$ARCH"
  local APP_PATH="$STAGE_DIR/Paperframe.app"
  local DMG_NAME="Paperframe-v${VERSION}-${ARCH}.dmg"
  local DMG_PATH="$DIST_DIR/$DMG_NAME"

  echo "=== Building $ARCH bundle ==="
  mkdir -p "$STAGE_DIR"
  "$PROJECT_DIR/build.sh" --arch "$ARCH" --output "$APP_PATH"

  echo "Verifying binary architecture for $ARCH..."
  lipo -info "$APP_PATH/Contents/MacOS/Paperframe"

  ln -s /Applications "$STAGE_DIR/Applications"

  echo "Creating $DMG_NAME..."
  hdiutil create \
    -volname "Paperframe v${VERSION}" \
    -srcfolder "$STAGE_DIR" \
    -ov \
    -format UDZO \
    "$DMG_PATH"

  echo "Verifying $DMG_NAME..."
  hdiutil verify "$DMG_PATH"
  rm -rf "$STAGE_DIR"
}

package_arch arm64
package_arch x86_64

echo ""
echo "Packaged DMGs in $DIST_DIR:"
ls -lh "$DIST_DIR"/*.dmg
echo ""
echo "SHA-256 checksums:"
shasum -a 256 "$DIST_DIR"/*.dmg
