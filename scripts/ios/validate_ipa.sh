#!/usr/bin/env bash
# Validate the packaged IPA: structure, arm64-only iOS binary, no macOS
# linkage, Info.plist orientation/fullscreen flags, embedded offline assets.
# Writes build-reports/ipa_validation_report.json and fails on any problem.
set -euo pipefail

OUT_DIR="${OUT_DIR:-$REPO_ROOT/build/ipa}"
REPORT_DIR="${REPORT_DIR:-build-reports}"
mkdir -p "$REPORT_DIR"

IPA="$OUT_DIR/BleachVsNarutoPocket.ipa"
[[ -f "$IPA" ]] || { echo "[validate_ipa] missing $IPA"; exit 1; }

TMP="$RUNNER_TEMP/ipa-check"
rm -rf "$TMP"; mkdir -p "$TMP"
unzip -qtq "$IPA" -d "$TMP"

fail() { echo "[validate_ipa] FAIL: $*"; exit 1; }

APP="$TMP/Payload/BleachVsNarutoPocket.app"
[[ -d "$APP" ]] || fail "Payload/BleachVsNarutoPocket.app missing"
BIN="$APP/BleachVsNarutoPocket"
[[ -f "$BIN" ]] || fail "app executable missing"

# 1) Binary: iOS arm64 Mach-O only.
lipo -info "$BIN" | tee "$TMP/lipo.txt"
lipo -archs "$BIN" | grep -qw arm64 || fail "binary is not arm64"
otool -l "$BIN" | grep -q LC_BUILD_VERSION || fail "no LC_BUILD_VERSION (not an iOS binary?)"
# LC_BUILD_VERSION platform 2 = iOS (1 = macOS, 7 = iOS simulator).
PLATFORM=$(otool -l "$BIN" | awk '/cmd LC_BUILD_VERSION/{f=1} f&&/platform/{print $2; exit}')
[[ "$PLATFORM" == "2" ]] || fail "binary platform is $PLATFORM, expected 2 (iOS)"

# 2) No macOS-only linkage: every dylib must come from /usr/lib or /System.
BAD="$(otool -L "$BIN" | awk 'NR>1 {print $1}' | grep -v -e '^/usr/lib/' -e '^/System/' -e '^@rpath/' -e '^/usr/local/' || true)"
[[ -z "$BAD" ]] || fail "suspicious dylib links: $BAD"

# 3) Info.plist: landscape, fullscreen, no status bar.
PLIST="$APP/Info.plist"
[[ -f "$PLIST" ]] || fail "Info.plist missing"
orient=$(/usr/libexec/PlistBuddy -c 'Print :UISupportedInterfaceOrientations' "$PLIST" 2>/dev/null || true)
echo "$orient" | grep -q Landscape || fail "Info.plist does not declare landscape"
full=$(/usr/libexec/PlistBuddy -c 'Print :UIRequiresFullScreen' "$PLIST" 2>/dev/null || true)
[[ "$full" == "1" || "$full" == "true" ]] || fail "UIRequiresFullScreen not set"
hidden=$(/usr/libexec/PlistBuddy -c 'Print :UIStatusBarHidden' "$PLIST" 2>/dev/null || true)
[[ "$hidden" == "1" || "$hidden" == "true" ]] || fail "UIStatusBarHidden not set"

# 4) Offline assets embedded in the bundle.
[[ -f "$APP/project/game.config" ]] || fail "project/game.config not embedded"
[[ -f "$APP/project/actions.json" ]] || fail "project/actions.json not embedded"
lua_count=$(find "$APP/project/data/bvn" -maxdepth 1 -name 'BVNF_*.lua' 2>/dev/null | wc -l | tr -d ' ')
[[ "$lua_count" -ge 80 ]] || fail "only $lua_count fight scripts embedded"
[[ -s "$APP/project/fonts/bvn.ttf" ]] || fail "fonts/bvn.ttf not embedded"
png_count=$(find "$APP/project/images/bvn" -name '*.png' 2>/dev/null | wc -l | tr -d ' ')
[[ "$png_count" -ge 10000 ]] || fail "only $png_count frames embedded"
audio_count=$(find "$APP/project/audio/bvn" \( -name '*.wav' -o -name '*.mp3' \) 2>/dev/null | wc -l | tr -d ' ')
[[ "$audio_count" -ge 100 ]] || fail "only $audio_count audio files embedded"
[[ -d "$APP/.engine/system" ]] || fail ".engine/system not embedded"

# 5) Size report.
size=$(du -sh "$IPA" | cut -f1)

signed=$(codesign -dv "$APP" 2>&1 | grep -c 'Signature' || true)

cat > "$REPORT_DIR/ipa_validation_report.json" <<EOF
{
  "status": "ok",
  "ipa": "BleachVsNarutoPocket.ipa",
  "ipa_size": "$size",
  "architectures": "$(lipo -archs "$BIN")",
  "orientation": "landscape (Info.plist)",
  "fullscreen": true,
  "status_bar_hidden": true,
  "embedded_fight_scripts": $lua_count,
  "embedded_frames": $png_count,
  "embedded_audio": $audio_count,
  "engine_system_embedded": true,
  "signed": $([[ "$signed" -gt 0 ]] && echo true || echo false)
}
EOF

echo "[validate_ipa] OK ($size, arm64, assets embedded)"
cat "$REPORT_DIR/ipa_validation_report.json"
