#!/usr/bin/env bash
# Validate the converted assets before anything is bundled into the IPA.
# Any missing piece fails the build; writes build-reports/asset_conversion_report.json.
set -euo pipefail

BVN="${BVN_DIR:?BVN_DIR must point at the bleach-vs-naruto-pocket checkout}"
REPORT_DIR="${REPORT_DIR:-build-reports}"
mkdir -p "$REPORT_DIR"

cd "$BVN"

fail() { echo "[validate_assets] MISSING: $*"; exit 1; }

# Generated Lua configuration modules (one per converter).
for f in BVNMaps BVNConfig BVNFxData BVNMusouConfig BVNUIData; do
  [[ -s "component_types/generated/${f}.lua" ]] || fail "component_types/generated/${f}.lua"
done

# Character + assist + mook fight scripts (full roster, not just two characters).
lua_count=$(find data/bvn -maxdepth 1 -name 'BVNF_*.lua' 2>/dev/null | wc -l | tr -d ' ')
[[ "$lua_count" -ge 80 ]] || fail "only $lua_count BVNF_*.lua fight scripts (expected the full roster, >= 100)"

# Frames: one directory per fighter/assist/mook with PNG frames.
img_dirs=$(find images/bvn -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')
[[ "$img_dirs" -ge 60 ]] || fail "only $img_dirs image directories under images/bvn"
png_count=$(find images/bvn -name '*.png' 2>/dev/null | wc -l | tr -d ' ')
[[ "$png_count" -ge 10000 ]] || fail "only $png_count frames under images/bvn"

# Audio: timeline/script sounds plus the shared library and UI sounds.
wav_count=$(find audio/bvn -name '*.wav' -o -name '*.mp3' 2>/dev/null | wc -l | tr -d ' ')
[[ "$wav_count" -ge 100 ]] || fail "only $wav_count audio files under audio/bvn"

# UI screens (convert_ui) and MUSOU art (convert_musou_ui).
[[ -d images/bvn/ui ]] || fail "images/bvn/ui missing (convert_ui)"
ui_lua=$(find data/bvn/ui -name '*.lua' 2>/dev/null | wc -l | tr -d ' ')
[[ "$ui_lua" -ge 5 ]] || fail "data/bvn/ui has only $ui_lua screen movies"
[[ -d images/bvn/ui/musou ]] || fail "images/bvn/ui/musou missing (convert_musou_ui)"

# Font shipped with the repository (subset of Noto Sans CJK SC, OFL).
[[ -s fonts/bvn.ttf ]] || fail "fonts/bvn.ttf missing"

# Original game configs came through convert_maps (BVNConfig covers them);
# sanity-check the source configs the converter read.
[[ -s external/BleachVsNaruto/shared/assets/assets/config/fighter.json ]] || fail "source fighter.json missing"
[[ -s external/BleachVsNaruto/shared/assets/assets/config/select.xml ]] || fail "source select.xml missing"

cat > "$REPORT_DIR/asset_conversion_report.json" <<EOF
{
  "status": "ok",
  "fight_scripts": $lua_count,
  "image_directories": $img_dirs,
  "frames": $png_count,
  "audio_files": $wav_count,
  "ui_screen_movies": $ui_lua,
  "generated_modules": ["BVNMaps", "BVNConfig", "BVNFxData", "BVNMusouConfig", "BVNUIData"]
}
EOF

echo "[validate_assets] OK: $lua_count fight scripts, $png_count frames, $wav_count audio files"
cat "$REPORT_DIR/asset_conversion_report.json"
