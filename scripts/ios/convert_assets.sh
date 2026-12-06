#!/usr/bin/env bash
# Convert the full asset roster from the 5DPLAY submodules with the game's own
# converters (tools/convert_*.py), in the order the README defines:
#   convert_bvn.py -> convert_maps.py -> convert_effects.py -> convert_ui.py
#   -> convert_musou_ui.py  (musou_ui runs after convert_maps: it cuts the
#   faces convert_maps produced).
# Fails the build on any converter error; every run is logged.
set -euo pipefail

BVN="${BVN_DIR:?BVN_DIR must point at the bleach-vs-naruto-pocket checkout}"
VENV="${BVN_VENV:-$HOME/.local/share/bvn-venv}"
LOG_DIR="${LOG_DIR:-build-logs}"
JOBS="${CONVERT_JOBS:-$(sysctl -n hw.ncpu 2>/dev/null || echo 4)}"
mkdir -p "$LOG_DIR"
PY="$VENV/bin/python"

cd "$BVN"

# Submodules must actually be checked out (the workflow does this recursively;
# fail loudly here otherwise instead of converting nothing).
for sub in external/TagAssets external/BleachVsNaruto external/FlashSrc; do
  if [[ ! -d "$sub/.git" && ! -f "$sub/.git" ]]; then
    echo "submodule $sub is not checked out" | tee "$LOG_DIR/convert_assets.log"
    exit 1
  fi
done
test -f external/TagAssets/shared/assets/assets/fighter/ichigo.swf \
  || { echo "TagAssets fighter SWFs missing"; exit 1; }

run() {
  local name="$1"; shift
  echo "[convert_assets] running: $* (log: $LOG_DIR/${name}.log)"
  "$PY" "$@" 2>&1 | tee "$LOG_DIR/${name}.log"
  local status="${PIPESTATUS[0]}"
  if [[ "$status" -ne 0 ]]; then
    echo "[convert_assets] FAILED: $name (see $LOG_DIR/${name}.log)" | tee -a "$LOG_DIR/convert_assets.log"
    exit "$status"
  fi
}

# Full roster, not just a few characters. --missing makes re-runs cheap and
# keeps the build working when a cache supplied already-converted output.
run convert_bvn     tools/convert_bvn.py     --missing --jobs "$JOBS"
run convert_maps    tools/convert_maps.py
run convert_effects tools/convert_effects.py
run convert_ui      tools/convert_ui.py
run convert_musou_ui tools/convert_musou_ui.py

echo "[convert_assets] all converters finished"
