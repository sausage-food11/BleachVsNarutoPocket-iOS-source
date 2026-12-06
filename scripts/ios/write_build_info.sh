#!/usr/bin/env bash
# Record the exact source versions this IPA was built from (commit hashes and
# submodule SHAs) next to the reports.
set -euo pipefail

BVN="${BVN_DIR:?}"
POCKET2D_DIR="${POCKET2D_DIR:?}"
REPORT_DIR="${REPORT_DIR:-build-reports}"
mkdir -p "$REPORT_DIR"

cd "$BVN"
bvn_sha=$(git rev-parse HEAD)
tag_sha=$(git -C external/TagAssets rev-parse HEAD)
bvn_src_sha=$(git -C external/BleachVsNaruto rev-parse HEAD)
flash_sha=$(git -C external/FlashSrc rev-parse HEAD)
cd "$POCKET2D_DIR"
p2d_sha=$(git rev-parse HEAD 2>/dev/null || echo patched-worktree)

cat > "$REPORT_DIR/build_info.json" <<EOF
{
  "bvn_commit": "$bvn_sha",
  "pocket2d_commit": "$p2d_sha",
  "submodules": {
    "external/TagAssets": "$tag_sha",
    "external/BleachVsNaruto": "$bvn_src_sha",
    "external/FlashSrc": "$flash_sha"
  },
  "built_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "runner": "$(uname -a)"
}
EOF
cat "$REPORT_DIR/build_info.json"
