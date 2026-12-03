#!/usr/bin/env bash
# Dictaste 0.1.6 release: Release builds (arm64, x86_64, universal) with Sparkle,
# inside-out Developer ID signing (hardened runtime + release entitlements),
# notarize app zip -> staple app -> DMG -> sign -> notarize DMG -> staple DMG.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; cd "$ROOT"
VERSION="${MARKETING_VERSION:-0.1.6}"
ID="${CODESIGN_IDENTITY:-Developer ID Application: John Mathews (L85AF3V872)}"
PROFILE="${NOTARY_PROFILE:-DictasteNotary}"
ENT="$ROOT/scripts/Dictaste.entitlements"
OUT="$ROOT/dist/$VERSION"
LOG="$OUT/notary-log.txt"
mkdir -p "$OUT"; : > "$LOG"
command -v xcodegen >/dev/null && xcodegen generate

sign() { codesign --force --timestamp --options runtime --sign "$ID" "$@"; }

sign_app() {
  local app="$1" F="$1/Contents/Frameworks/Sparkle.framework"
  if [[ -d "$F" ]]; then
    sign "$F/Versions/B/XPCServices/Installer.xpc"
    sign --preserve-metadata=entitlements "$F/Versions/B/XPCServices/Downloader.xpc"
    sign "$F/Versions/B/Autoupdate"
    sign "$F/Versions/B/Updater.app"
    sign "$F"
  fi
  sign --entitlements "$ENT" "$app"
  codesign --verify --deep --strict --verbose=2 "$app"
}

notarize() {
  local f="$1" out
  out=$(xcrun notarytool submit "$f" --keychain-profile "$PROFILE" --wait 2>&1) || true
  echo "$out"
  { echo "== $(basename "$f")"; echo "$out" | grep -E "id:|status:" ; } >> "$LOG"
  echo "$out" | grep -q "status: Accepted" || { echo "Notarization failed for $f"; exit 1; }
}

one() {
  local archs="$1" label="$2"
  local dd="$ROOT/build/dd-release-$label"
  echo "═══ $label ($archs) ═══"
  rm -rf "$dd"
  xcodebuild -project FlowDictate.xcodeproj -scheme FlowDictate -configuration Release \
    -derivedDataPath "$dd" ARCHS="$archs" ONLY_ACTIVE_ARCH=NO \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build | grep -E "error:|BUILD" || true
  local built="$dd/Build/Products/Release/Dictaste.app"
  [[ -d "$built" ]] || { echo "build failed: $label"; exit 1; }
  local stage="$OUT/stage-$label"; rm -rf "$stage"; mkdir -p "$stage"
  ditto "$built" "$stage/Dictaste.app"
  xattr -cr "$stage/Dictaste.app"
  sign_app "$stage/Dictaste.app"
  lipo -archs "$stage/Dictaste.app/Contents/MacOS/Dictaste"
  local zip="$OUT/Dictaste-$VERSION-$label-app.zip"
  ditto -c -k --keepParent "$stage/Dictaste.app" "$zip"
  notarize "$zip"; rm -f "$zip"
  xcrun stapler staple "$stage/Dictaste.app"
  ln -s /Applications "$stage/Applications"
  local dmg="$OUT/Dictaste-$VERSION-$label.dmg"; rm -f "$dmg"
  hdiutil create -volname "Dictaste" -srcfolder "$stage" -ov -format UDZO "$dmg" >/dev/null
  sign "$dmg"
  notarize "$dmg"
  xcrun stapler staple "$dmg"
  xcrun stapler validate "$dmg"
  spctl -a -vv -t install "$dmg"
  spctl -a -vv "$stage/Dictaste.app"
}

one "arm64" arm64
one "x86_64" intel
one "arm64 x86_64" universal
( cd "$OUT" && shasum -a 256 Dictaste-$VERSION-*.dmg > SHA256SUMS )
cat "$OUT/SHA256SUMS"; cat "$LOG"
