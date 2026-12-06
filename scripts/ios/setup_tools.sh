#!/usr/bin/env bash
# Install (or verify) every build tool the iOS pipeline needs, on the macOS
# GitHub Actions runner. Idempotent: safe to re-run, works with an empty cache.
#
# Pinned versions (override via environment):
#   FFDEC_VERSION   JPEXS FFDec release used by the asset converters (default 26.2.1)
#   JAVA_VERSION    Temurin JDK major version (default 17)
set -euo pipefail

FFDEC_VERSION="${FFDEC_VERSION:-26.2.1}"
JAVA_VERSION="${JAVA_VERSION:-17}"
FFDEC_DIR="$HOME/.local/share/ffdec"
VENV="${BVN_VENV:-$HOME/.local/share/bvn-venv}"
LOG_DIR="${LOG_DIR:-build-logs}"
mkdir -p "$LOG_DIR"

log() { echo "[setup_tools] $*"; }

# --- CMake / Ninja / XcodeGen -------------------------------------------------
for tool in cmake ninja; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    log "installing $tool via Homebrew"
    brew install "$tool"
  fi
done
cmake --version
if ! command -v xcodegen >/dev/null 2>&1; then
  log "installing xcodegen via Homebrew"
  brew install xcodegen
fi
xcodegen --version || true

# --- Xcode -------------------------------------------------------------------
xcode-select -p
xcodebuild -version
SDK_PATH="$(xcrun --sdk iphoneos --show-sdk-path)"
test -d "$SDK_PATH" || { echo "iphoneos SDK missing"; exit 1; }
log "iphoneos SDK: $SDK_PATH"

# --- Java (FFDec needs a JVM) --------------------------------------------------
if /usr/libexec/java_home -v "$JAVA_VERSION" >/dev/null 2>&1; then
  export JAVA_HOME="$(/usr/libexec/java_home -v "$JAVA_VERSION")"
else
  log "installing Temurin JDK $JAVA_VERSION"
  brew install --cask "temurin@$JAVA_VERSION" || brew install --cask temurin
  export JAVA_HOME="$(/usr/libexec/java_home -v "$JAVA_VERSION")"
fi
log "JAVA_HOME=$JAVA_HOME"
java -version 2>&1 | tee "$LOG_DIR/java-version.log"

# --- FFDec (JPEXS) -------------------------------------------------------------
# The converters call ~/.local/share/ffdec/ffdec-run (convert_bvn.py default).
if [[ ! -x "$FFDEC_DIR/ffdec-run" ]]; then
  ZIP="$RUNNER_TEMP/ffdec_${FFDEC_VERSION}.zip"
  URL="https://github.com/jindrapetrik/jpexs-decompiler/releases/download/version${FFDEC_VERSION}/ffdec_${FFDEC_VERSION}.zip"
  log "downloading FFDec $FFDEC_VERSION"
  curl -fsSL --retry 3 -o "$ZIP" "$URL"
  mkdir -p "$FFDEC_DIR"
  unzip -q -o "$ZIP" -d "$FFDEC_DIR"
  JAR="$(find "$FFDEC_DIR" -name 'ffdec.jar' -print -quit)"
  [[ -n "$JAR" ]] || { echo "ffdec.jar not found in $FFDEC_DIR"; exit 1; }
  cat > "$FFDEC_DIR/ffdec-run" <<EOF
#!/bin/sh
# Headless FFDec runner (jar discovered once, at install time).
exec "$JAVA_HOME/bin/java" -jar "$JAR" "\$@"
EOF
  chmod +x "$FFDEC_DIR/ffdec-run"
fi
"$FFDEC_DIR/ffdec-run" -help >/dev/null 2>&1 || true
log "ffdec-run ready at $FFDEC_DIR/ffdec-run"

# --- Python environment (Pillow + NumPy for the converters) --------------------
if [[ ! -x "$VENV/bin/python" ]]; then
  log "creating Python venv at $VENV"
  python3 -m venv "$VENV"
fi
"$VENV/bin/pip" install --quiet --upgrade pip
"$VENV/bin/pip" install --quiet Pillow NumPy
"$VENV/bin/python" - <<'EOF'
import PIL, numpy
print("Pillow", PIL.__version__, "NumPy", numpy.__version__)
EOF

log "setup complete"
