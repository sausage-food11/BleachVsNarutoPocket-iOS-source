#!/usr/bin/env bash
# Package the built .app into BleachVsNarutoPocket.ipa.
#
# Two modes:
#  * Unsigned (default): works with no secrets; the IPA must be re-signed
#    before sideloading (see docs/ios-sideload.md: Sideloadly / AltStore /
#    a free Apple ID via Xcode).
#  * Signed: when the repository secrets IOS_SIGNING_CERTIFICATE_P12_BASE64,
#    IOS_SIGNING_CERTIFICATE_PASSWORD, IOS_PROVISIONING_PROFILE_BASE64 and
#    IOS_SIGNING_IDENTITY are present, the script builds a temporary keychain,
#    imports the certificate + profile and exports a signed IPA. No key or
#    password is ever hardcoded; everything comes from GitHub Secrets.
set -euo pipefail

REPO_ROOT="${REPO_ROOT:?REPO_ROOT must be given}"
APP_BUILD_DIR="${APP_BUILD_DIR:-$REPO_ROOT/build/app}"
OUT_DIR="${OUT_DIR:-$REPO_ROOT/build/ipa}"
LOG_DIR="${LOG_DIR:-build-logs}"
mkdir -p "$OUT_DIR" "$LOG_DIR"

APP="$APP_BUILD_DIR/Build/Products/Release-iphoneos/BleachVsNarutoPocket.app"
[[ -d "$APP" ]] || { echo "[package_ipa] missing $APP"; exit 1; }

make_ipa() {
  local payload="$1/out"
  rm -rf "$payload"
  mkdir -p "$payload/Payload"
  cp -R "$APP" "$payload/Payload/"
  (cd "$payload" && xcrun zip -qry "$OUT_DIR/BleachVsNarutoPocket.ipa" Payload)
}

if [[ -n "${IOS_SIGNING_CERTIFICATE_P12_BASE64:-}" && -n "${IOS_PROVISIONING_PROFILE_BASE64:-}" && -n "${IOS_SIGNING_IDENTITY:-}" ]]; then
  echo "[package_ipa] signing with repository secrets"
  KEYCHAIN="$RUNNER_TEMP/signing.keychain-db"
  KEYCHAIN_PASS="$(openssl rand -base64 32)"
  security create-keychain -p "$KEYCHAIN_PASS" "$KEYCHAIN"
  security default-keychain -s "$KEYCHAIN"
  security unlock-keychain -p "$KEYCHAIN_PASS" "$KEYCHAIN"
  security set-keychain-settings -lut 3600 "$KEYCHAIN"

  CERT="$RUNNER_TEMP/cert.p12"
  PROFILE="$RUNNER_TEMP/profile.mobileprovision"
  echo "$IOS_SIGNING_CERTIFICATE_P12_BASE64" | base64 --decode > "$CERT"
  echo "$IOS_PROVISIONING_PROFILE_BASE64" | base64 --decode > "$PROFILE"
  security import "$CERT" -k "$KEYCHAIN" -P "${IOS_SIGNING_CERTIFICATE_PASSWORD:-}" \
    -T /usr/bin/codesign -T /usr/bin/security
  mkdir -p "$HOME/Library/MobileDevice/Provisioning Profiles"
  cp "$PROFILE" "$HOME/Library/MobileDevice/Provisioning Profiles/"
  security set-key-partition-list -S apple-tool:,apple: -k "$KEYCHAIN_PASS" "$KEYCHAIN" >/dev/null

  cd "$REPO_ROOT/ios"
  xcodebuild -project BleachVsNarutoPocket.xcodeproj \
    -scheme BleachVsNarutoPocket \
    -configuration Release \
    -sdk iphoneos \
    -derivedDataPath "$APP_BUILD_DIR" \
    -allowProvisioningUpdates \
    CODE_SIGN_STYLE=Manual \
    CODE_SIGN_IDENTITY="$IOS_SIGNING_IDENTITY" \
    PROVISIONING_PROFILE_SPECIFIER="${IOS_PROVISIONING_PROFILE_SPECIFIER:-}" \
    DEVELOPMENT_TEAM="${IOS_DEVELOPMENT_TEAM:-}" \
    ONLY_ACTIVE_ARCH=NO ARCHS=arm64 \
    build 2>&1 | tee "$LOG_DIR/xcodebuild-signed.log"

  # Re-embed the offline bundle after the signed rebuild.
  APP="$APP_BUILD_DIR/Build/Products/Release-iphoneos/BleachVsNarutoPocket.app"
  codesign --force --deep -s "$IOS_SIGNING_IDENTITY" "$APP" 2>&1 | tee "$LOG_DIR/codesign.log" || true
  make_ipa "$RUNNER_TEMP"
  security delete-keychain "$KEYCHAIN"
  echo "[package_ipa] signed IPA written"
else
  echo "[package_ipa] no signing secrets: producing UNSIGNED IPA (re-sign before sideloading)"
  make_ipa "$RUNNER_TEMP"
fi

ls -la "$OUT_DIR" | tee "$LOG_DIR/package_ipa.log"
