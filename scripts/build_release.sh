#!/bin/bash
# Build WiFi Scout for distribution.
#
# Default: universal Release build, ad-hoc signed, DEVELOPMENT_TEAM empty.
# Optional Developer ID signing: set SIGNING_IDENTITY.
# Optional Apple notarization: also set NOTARY_KEY_PATH, NOTARY_KEY_ID, and
# NOTARY_ISSUER_ID. Never commit certificates, keys, passwords, or built
# .dmg/.zip artifacts.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

APP_NAME="WiFi Scout"
SCHEME="WiFiScout"
PROJECT="WiFiScout.xcodeproj"
CONFIGURATION="Release"
MARKETING_VERSION="${MARKETING_VERSION:-1.0.0}"
CURRENT_PROJECT_VERSION="${CURRENT_PROJECT_VERSION:-1}"
DIST_DIR="${DIST_DIR:-$ROOT/dist}"
DERIVED_DATA="${DERIVED_DATA:-$ROOT/build/DerivedData}"
ENTITLEMENTS="$ROOT/WiFiScout/WiFiScout.entitlements"
APP_PATH="$DIST_DIR/${APP_NAME}.app"
ZIP_PATH="$DIST_DIR/WiFi-Scout.zip"
DMG_PATH="$DIST_DIR/WiFi-Scout.dmg"
SIGNING_IDENTITY="${SIGNING_IDENTITY:-}"
NOTARY_KEY_PATH="${NOTARY_KEY_PATH:-}"
NOTARY_KEY_ID="${NOTARY_KEY_ID:-}"
NOTARY_ISSUER_ID="${NOTARY_ISSUER_ID:-}"

log() {
  printf '%s\n' "$*"
}

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "missing required command: $1"
}

notarization_requested() {
  [[ -n "$NOTARY_KEY_PATH" || -n "$NOTARY_KEY_ID" || -n "$NOTARY_ISSUER_ID" ]]
}

require_cmd xcodebuild
require_cmd codesign
require_cmd ditto
require_cmd hdiutil
require_cmd lipo

if notarization_requested; then
  [[ -n "$SIGNING_IDENTITY" ]] || die "notarization requires SIGNING_IDENTITY"
  [[ -n "$NOTARY_KEY_PATH" && -n "$NOTARY_KEY_ID" && -n "$NOTARY_ISSUER_ID" ]] \
    || die "notarization requires NOTARY_KEY_PATH, NOTARY_KEY_ID, and NOTARY_ISSUER_ID"
  [[ -f "$NOTARY_KEY_PATH" ]] || die "NOTARY_KEY_PATH does not point to a readable key file"
  require_cmd xcrun
fi

rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR" "$DERIVED_DATA"

HARDENED_RUNTIME=NO
CODE_SIGN_IDENTITY="-"
if [[ -n "$SIGNING_IDENTITY" ]]; then
  HARDENED_RUNTIME=YES
  CODE_SIGN_IDENTITY="$SIGNING_IDENTITY"
fi

log "Building universal ${APP_NAME} ${MARKETING_VERSION} (${CURRENT_PROJECT_VERSION})..."
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -derivedDataPath "$DERIVED_DATA" \
  -destination "generic/platform=macOS" \
  ARCHS="arm64 x86_64" \
  ONLY_ACTIVE_ARCH=NO \
  MARKETING_VERSION="$MARKETING_VERSION" \
  CURRENT_PROJECT_VERSION="$CURRENT_PROJECT_VERSION" \
  DEVELOPMENT_TEAM="" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="$CODE_SIGN_IDENTITY" \
  ENABLE_HARDENED_RUNTIME="$HARDENED_RUNTIME" \
  build

BUILT_APP="$DERIVED_DATA/Build/Products/${CONFIGURATION}/${APP_NAME}.app"
[[ -d "$BUILT_APP" ]] || die "built app not found at $BUILT_APP"

ditto "$BUILT_APP" "$APP_PATH"

BINARY="$APP_PATH/Contents/MacOS/${APP_NAME}"
[[ -f "$BINARY" ]] || die "app binary not found"
ARCHS_BUILT="$(lipo -archs "$BINARY")"
[[ "$ARCHS_BUILT" == *"arm64"* && "$ARCHS_BUILT" == *"x86_64"* ]] \
  || die "expected universal binary, got: $ARCHS_BUILT"
log "Built architectures: $ARCHS_BUILT"

if [[ -n "$SIGNING_IDENTITY" ]]; then
  log "Signing with Developer ID and Hardened Runtime..."
  codesign --force --deep --options runtime --timestamp \
    --entitlements "$ENTITLEMENTS" \
    --sign "$SIGNING_IDENTITY" \
    "$APP_PATH"
else
  log "Ad-hoc signing for local use..."
  codesign --force --deep --sign - "$APP_PATH"
fi

codesign --verify --deep --strict --verbose=2 "$APP_PATH"

make_zip() {
  rm -f "$ZIP_PATH"
  ditto -c -k --keepParent "$APP_PATH" "$ZIP_PATH"
}

make_dmg() {
  local stage
  stage="$(mktemp -d "${TMPDIR:-/tmp}/wifi-scout-dmg.XXXXXX")"
  ditto "$APP_PATH" "$stage/${APP_NAME}.app"
  ln -s /Applications "$stage/Applications"
  rm -f "$DMG_PATH"
  hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$stage" \
    -ov \
    -format UDZO \
    "$DMG_PATH" >/dev/null
  rm -rf "$stage"
}

submit_notary() {
  local artifact="$1"
  log "Submitting $(basename "$artifact") for Apple notarization..."
  xcrun notarytool submit "$artifact" \
    --key "$NOTARY_KEY_PATH" \
    --key-id "$NOTARY_KEY_ID" \
    --issuer "$NOTARY_ISSUER_ID" \
    --wait
}

make_zip

if notarization_requested; then
  submit_notary "$ZIP_PATH"
  xcrun stapler staple "$APP_PATH"
  xcrun stapler validate "$APP_PATH"
  make_zip
fi

make_dmg

if [[ -n "$SIGNING_IDENTITY" ]]; then
  log "Signing DMG..."
  codesign --force --timestamp --sign "$SIGNING_IDENTITY" "$DMG_PATH"
fi

if notarization_requested; then
  submit_notary "$DMG_PATH"
  xcrun stapler staple "$DMG_PATH"
  xcrun stapler validate "$DMG_PATH"
  spctl --assess --type exec -vv "$APP_PATH"
  spctl --assess --type open --context context:primary-signature -vv "$DMG_PATH"
fi

(
  cd "$DIST_DIR"
  shasum -a 256 "WiFi-Scout.dmg" "WiFi-Scout.zip" > SHA256SUMS.txt
)

log "Release artifacts:"
log "  $APP_PATH"
log "  $ZIP_PATH"
log "  $DMG_PATH"
log "  $DIST_DIR/SHA256SUMS.txt"
