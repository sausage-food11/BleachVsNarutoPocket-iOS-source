#!/usr/bin/env bash
# Assemble the offline game bundle that ships inside the IPA:
#   stage/project/    the converted game project (repo content minus sources
#                     that the runtime does not read), read from the app bundle
#   stage/.engine/    the engine's system resources (fonts, splash, icon)
# build_app.sh copies both into the .app's Resources folder; the app runs the
# game with cwd = Resources and --project Resources/project, so every asset
# resolves inside the IPA and nothing is ever downloaded.
set -euo pipefail

BVN="${BVN_DIR:?BVN_DIR must point at the bleach-vs-naruto-pocket checkout}"
POCKET2D_DIR="${POCKET2D_DIR:?POCKET2D_DIR must point at the pocket2d checkout}"
STAGE_DIR="${STAGE_DIR:?STAGE_DIR must be given}"
mkdir -p "$STAGE_DIR"
rm -rf "$STAGE_DIR/project"

# Runtime-relevant project content only (game.config's package_exclude lists
# external/; tools/, docs/, tests and the port scaffolding are dev-only).
rsync -a \
  --exclude '.git' --exclude 'external' --exclude 'tools' --exclude 'docs' \
  --exclude 'tests' --exclude '.cache' --exclude 'ios-port' --exclude 'ios' \
  --exclude 'scripts' --exclude '.github' --exclude 'build' --exclude '.expo' \
  --exclude 'node_modules' --exclude '.expo_*' \
  "$BVN/" "$STAGE_DIR/project/"

# Sanity: the packaged project must be startable on its own.
test -f "$STAGE_DIR/project/game.config" || { echo "stage_project: game.config missing"; exit 1; }
test -f "$STAGE_DIR/project/actions.json" || { echo "stage_project: actions.json missing"; exit 1; }
test -d "$STAGE_DIR/project/component_types/generated" || { echo "stage_project: generated components missing"; exit 1; }
[[ -d "$STAGE_DIR/project/images/bvn" ]] || { echo "stage_project: converted images missing"; exit 1; }
[[ -d "$STAGE_DIR/project/audio/bvn" ]] || { echo "stage_project: converted audio missing"; exit 1; }

# Engine system resources (Pocket2D resolves ".engine" relative to cwd).
rm -rf "$STAGE_DIR/.engine"
mkdir -p "$STAGE_DIR/.engine"
cp -R "$POCKET2D_DIR/.engine/system" "$STAGE_DIR/.engine/system"

project_size=$(du -sh "$STAGE_DIR/project" | cut -f1)
echo "[stage_project] OK: project $project_size + .engine/system staged at $STAGE_DIR"
