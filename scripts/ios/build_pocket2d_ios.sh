#!/usr/bin/env bash
# Build Pocket2D + SDL3/SDL_image/SDL_ttf/SDL_mixer + Box2D + Lua for iOS
# arm64 as static libraries, then fuse them into one archive the Xcode app
# links (Vendor/libpocket2d.a). Runs on macOS with Xcode only.
#
# Inputs (environment):
#   POCKET2D_DIR  patched pocket2d checkout (patch applied by the workflow)
# Outputs:
#   $POCKET2D_DIR/build-ios/**            CMake build tree
#   ios/Vendor/libpocket2d.a              single static archive for the app
set -euo pipefail

POCKET2D_DIR="${POCKET2D_DIR:?POCKET2D_DIR must point at the patched pocket2d checkout}"
REPO_ROOT="${REPO_ROOT:-$PWD}"
LOG_DIR="${LOG_DIR:-build-logs}"
mkdir -p "$LOG_DIR"
BUILD="$POCKET2D_DIR/build-ios"

SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
echo "[build_pocket2d_ios] SDK: $SDK"

# Configure: iOS runtime library only (no editor, no imgui, no tests).
cmake -S "$POCKET2D_DIR" -B "$BUILD" -G Ninja \
  --toolchain "$POCKET2D_DIR/cmake/toolchains/ios-arm64.cmake" \
  -DPOCKET_IOS_RUNTIME=ON \
  -DBUILD_TESTING=OFF \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_CONFIGURATION_TYPES=Release \
  2>&1 | tee "$LOG_DIR/cmake-configure-ios.log"

JOBS="$(sysctl -n hw.ncpu 2>/dev/null || echo 4)"
cmake --build "$BUILD" -j "$JOBS" 2>&1 | tee "$LOG_DIR/cmake-build-ios.log"

# Every static archive produced (engine, runtime, SDL3 + addons, Box2D, Lua,
# detmath, freetype...). One libtool pass fuses them; the Xcode project links
# the single result so static link order cannot bite.
mkdir -p "$REPO_ROOT/ios/Vendor"
ARCHIVES=()
while IFS= read -r archive; do ARCHIVES+=("$archive"); done < <(find "$BUILD" -name '*.a' -not -path '*/tests/*' | sort)
if [[ ${#ARCHIVES[@]} -eq 0 ]]; then
  echo "[build_pocket2d_ios] no static archives found in $BUILD" | tee -a "$LOG_DIR/cmake-build-ios.log"
  exit 1
fi
printf '%s\n' "${ARCHIVES[@]}" > "$LOG_DIR/ios-static-libraries.txt"
rm -f "$REPO_ROOT/ios/Vendor/libpocket2d.a"
xcrun libtool -static -o "$REPO_ROOT/ios/Vendor/libpocket2d.a" "${ARCHIVES[@]}" \
  2>&1 | tee "$LOG_DIR/libtool-ios.log"

# Verify the archive is iOS arm64 and contains the runtime entry points.
lipo -info "$REPO_ROOT/ios/Vendor/libpocket2d.a" | tee "$LOG_DIR/lipo-ios.log"
nm -gU "$REPO_ROOT/ios/Vendor/libpocket2d.a" 2>/dev/null | grep -q '_PocketRunGame' \
  || { echo "[build_pocket2d_ios] _PocketRunGame missing from libpocket2d.a"; exit 1; }
nm -gU "$REPO_ROOT/ios/Vendor/libpocket2d.a" 2>/dev/null | grep -q '_PocketInputPressKey' \
  || { echo "[build_pocket2d_ios] _PocketInputPressKey missing from libpocket2d.a"; exit 1; }

echo "[build_pocket2d_ios] OK: ios/Vendor/libpocket2d.a ($(du -h "$REPO_ROOT/ios/Vendor/libpocket2d.a" | cut -f1))"
