#!/usr/bin/env bash
# Generate the Xcode project (XcodeGen), build the iOS app (arm64, Release),
# embed the offline game bundle and the original game icon, and produce the
# unsigned .app. Signing happens later in package_ipa.sh when secrets exist.
#
# Inputs (environment):
#   REPO_ROOT      bleach-vs-naruto-pocket checkout (with ios/, scripts/)
#   POCKET2D_DIR   pocket2d checkout (for .engine/system; already patched)
#   STAGE_DIR      output of stage_project.sh
#   APP_BUILD_DIR  xcodebuild derived data directory (default build/app)
set -euo pipefail

REPO_ROOT="${REPO_ROOT:?REPO_ROOT must be given}"
POCKET2D_DIR="${POCKET2D_DIR:?POCKET2D_DIR must be given}"
STAGE_DIR="${STAGE_DIR:?STAGE_DIR must be given}"
APP_BUILD_DIR="${APP_BUILD_DIR:-$REPO_ROOT/build/app}"
LOG_DIR="${LOG_DIR:-build-logs}"
mkdir -p "$LOG_DIR"

# Keep the app's copy of the input-adapter ABI in sync with the engine.
cp "$POCKET2D_DIR/src/app/ios/PocketVirtualInput.h" "$REPO_ROOT/ios/Sources/Touch/PocketVirtualInput.h"

# App icon from the ORIGINAL game asset (no self-drawn art):
# external/BleachVsNaruto/SHELL_Pc/lib/icon/512x512.png (package_icon in game.config).
ICON_SRC="$REPO_ROOT/external/BleachVsNaruto/SHELL_Pc/lib/icon/512x512.png"
APPICON="$REPO_ROOT/ios/Resources/Assets.xcassets/AppIcon.appiconset"
mkdir -p "$APPICON"
if [[ -f "$ICON_SRC" ]]; then
  sips -z 40 40   "$ICON_SRC" --out "$APPICON/icon-40.png"   >/dev/null
  sips -z 80 80   "$ICON_SRC" --out "$APPICON/icon-80.png"   >/dev/null
  sips -z 120 120 "$ICON_SRC" --out "$APPICON/icon-120.png"  >/dev/null
  sips -z 180 180 "$ICON_SRC" --out "$APPICON/icon-180.png"  >/dev/null
  cat > "$APPICON/Contents.json" <<'JSON'
{
  "images" : [
    { "idiom" : "iphone", "size" : "20x20",  "scale" : "2x", "filename" : "icon-40.png" },
    { "idiom" : "iphone", "size" : "20x20",  "scale" : "3x", "filename" : "icon-80.png" },
    { "idiom" : "iphone", "size" : "29x29",  "scale" : "2x", "filename" : "icon-80.png" },
    { "idiom" : "iphone", "size" : "29x29",  "scale" : "3x", "filename" : "icon-120.png" },
    { "idiom" : "iphone", "size" : "40x40",  "scale" : "2x", "filename" : "icon-80.png" },
    { "idiom" : "iphone", "size" : "40x40",  "scale" : "3x", "filename" : "icon-120.png" },
    { "idiom" : "iphone", "size" : "60x60",  "scale" : "2x", "filename" : "icon-120.png" },
    { "idiom" : "iphone", "size" : "60x60",  "scale" : "3x", "filename" : "icon-180.png" }
  ],
  "info" : { "author" : "xcodegen", "version" : 1 }
}
JSON
  echo "[build_app] app icon generated from the original 512x512 game icon"
else
  echo "[build_app] WARNING: original icon not found; writing empty AppIcon set"
  cat > "$APPICON/Contents.json" <<'JSON'
{
  "images" : [],
  "info" : { "author" : "xcodegen", "version" : 1 }
}
JSON
fi

# Generate + build.
cd "$REPO_ROOT/ios"
xcodegen generate 2>&1 | tee "$LOG_DIR/xcodegen.log"

xcodebuild -project BleachVsNarutoPocket.xcodeproj \
  -scheme BleachVsNarutoPocket \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath "$APP_BUILD_DIR" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  ONLY_ACTIVE_ARCH=NO \
  ARCHS=arm64 \
  build 2>&1 | tee "$LOG_DIR/xcodebuild-unsigned.log"

APP="$APP_BUILD_DIR/Build/Products/Release-iphoneos/BleachVsNarutoPocket.app"
[[ -d "$APP" ]] || { echo "[build_app] app bundle not found at $APP"; exit 1; }

# Embed the offline bundle: game project + engine system resources.
rm -rf "$APP/project" "$APP/.engine"
cp -R "$STAGE_DIR/project" "$APP/project"
cp -R "$STAGE_DIR/.engine" "$APP/.engine"

echo "[build_app] OK: $APP"
