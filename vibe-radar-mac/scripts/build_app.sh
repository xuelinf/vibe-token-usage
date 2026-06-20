#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROTOTYPE_DIR="$ROOT_DIR/../vibe-radar-prototype"
APP_DIR="$ROOT_DIR/build/AI航行日记.app"
SWIFT_BUILD_DIR="$ROOT_DIR/build/spm"
EXECUTABLE="$SWIFT_BUILD_DIR/arm64-apple-macosx/release/VibeRadar"

swift build -c release --scratch-path "$SWIFT_BUILD_DIR" --product VibeRadar --package-path "$ROOT_DIR"

if [[ ! -x "$EXECUTABLE" ]]; then
  echo "Missing release executable: $EXECUTABLE" >&2
  exit 1
fi

rm -rf "$ROOT_DIR/build/Vibe Radar.app"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources/scripts"
mkdir -p "$APP_DIR/Contents/Resources/collector"

cp "$EXECUTABLE" "$APP_DIR/Contents/MacOS/VibeRadar"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
cp "$PROTOTYPE_DIR/scripts/vibe-radar-collector.mjs" "$APP_DIR/Contents/Resources/scripts/"
cp "$PROTOTYPE_DIR/collector/usage-collector.mjs" "$APP_DIR/Contents/Resources/collector/"
find "$(dirname "$EXECUTABLE")" -maxdepth 1 -type d -name "*.bundle" -exec cp -R {} "$APP_DIR/Contents/Resources/" \;
chmod +x "$APP_DIR/Contents/MacOS/VibeRadar"

echo "$APP_DIR"
