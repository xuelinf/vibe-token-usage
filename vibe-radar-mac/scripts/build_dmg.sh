#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="AI航行日记"
VERSION="0.1.0"
APP_DIR="$ROOT_DIR/build/$APP_NAME.app"
DIST_DIR="$ROOT_DIR/dist"
STAGING_DIR="$ROOT_DIR/build/dmg-staging"
DMG_PATH="$DIST_DIR/$APP_NAME-$VERSION.dmg"
RW_DMG_PATH="$ROOT_DIR/build/$APP_NAME-$VERSION-rw.dmg"

"$ROOT_DIR/scripts/build_app.sh" >/dev/null

if [[ ! -d "$APP_DIR" ]]; then
  echo "Missing app bundle: $APP_DIR" >&2
  exit 1
fi

BG_WIDTH="$(sips -g pixelWidth "$ROOT_DIR/Resources/dmg-background.png" | awk '/pixelWidth/ {print $2}')"
BG_HEIGHT="$(sips -g pixelHeight "$ROOT_DIR/Resources/dmg-background.png" | awk '/pixelHeight/ {print $2}')"
if [[ "$BG_WIDTH" != "640" || "$BG_HEIGHT" != "400" ]]; then
  echo "DMG background must be 640x400 pixels for the Finder install window; got ${BG_WIDTH}x${BG_HEIGHT}" >&2
  exit 1
fi

codesign --force --deep --sign - --timestamp=none "$APP_DIR"

rm -rf "$STAGING_DIR"
mkdir -p "$STAGING_DIR"
mkdir -p "$DIST_DIR"

cp -R "$APP_DIR" "$STAGING_DIR/"
ln -s /Applications "$STAGING_DIR/Applications"
mkdir -p "$STAGING_DIR/.background"
cp "$ROOT_DIR/Resources/dmg-background.png" "$STAGING_DIR/.background/background.png"
cp "$ROOT_DIR/Resources/AppIcon.icns" "$STAGING_DIR/.VolumeIcon.icns"

rm -f "$DMG_PATH"
rm -f "$RW_DMG_PATH"
hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$STAGING_DIR" \
  -ov \
  -format UDRW \
  "$RW_DMG_PATH" >/dev/null

if [[ -d "/Volumes/$APP_NAME" ]]; then
  hdiutil detach "/Volumes/$APP_NAME" >/dev/null || true
fi

MOUNT_OUTPUT="$(hdiutil attach "$RW_DMG_PATH" -readwrite -noverify -noautoopen)"
MOUNT_POINT="$(printf '%s\n' "$MOUNT_OUTPUT" | awk -F '\t' 'index($NF, "/Volumes/") == 1 {print $NF; exit}')"

if [[ -z "$MOUNT_POINT" || ! -d "$MOUNT_POINT" ]]; then
  echo "Failed to mount writable DMG" >&2
  exit 1
fi

/usr/bin/SetFile -a C "$MOUNT_POINT" || true
/usr/bin/SetFile -a V "$MOUNT_POINT/.VolumeIcon.icns" || true

osascript <<OSA
tell application "Finder"
  tell disk "$APP_NAME"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set bounds of container window to {120, 120, 760, 520}
    set viewOptions to icon view options of container window
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 104
    set background picture of viewOptions to file ".background:background.png"
    set position of item "$APP_NAME.app" to {170, 246}
    set position of item "Applications" to {470, 246}
    update without registering applications
    delay 1
    close
  end tell
end tell
OSA

sync
hdiutil detach "$MOUNT_POINT" >/dev/null

hdiutil convert "$RW_DMG_PATH" \
  -format UDZO \
  -imagekey zlib-level=9 \
  -o "$DMG_PATH" >/dev/null

rm -f "$RW_DMG_PATH"

rm -rf "$STAGING_DIR"

DMG_ICON="$ROOT_DIR/build/dmg-icon.icns"
DMG_ICON_RSRC="$ROOT_DIR/build/dmg-icon.rsrc"
cp "$ROOT_DIR/Resources/AppIcon.icns" "$DMG_ICON"
sips -i "$DMG_ICON" >/dev/null
DeRez -only icns "$DMG_ICON" > "$DMG_ICON_RSRC"
Rez -append "$DMG_ICON_RSRC" -o "$DMG_PATH"
/usr/bin/SetFile -a C "$DMG_PATH"
rm -f "$DMG_ICON" "$DMG_ICON_RSRC"

shasum -a 256 "$DMG_PATH" > "$DMG_PATH.sha256"

echo "$DMG_PATH"
