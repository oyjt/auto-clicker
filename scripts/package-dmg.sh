#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:?Usage: $0 X.Y.Z}"
# Validate before using the version in output paths.
RELEASE_NOTES="$(python3 scripts/release-notes.py "$VERSION")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
OUTPUT=build
if [[ -n "${DEVELOPER_ID:-}${NOTARY_PROFILE:-}" ]]; then
    : "${DEVELOPER_ID:?Set the Developer ID Application identity}"
    : "${NOTARY_PROFILE:?Set the notarytool keychain profile}"
    OUTPUT=build/notarized
fi
mkdir -p "$OUTPUT"
NOTES="$OUTPUT/AutoClicker-$VERSION-release-notes.md"
printf '%s\n' "$RELEASE_NOTES" > "$NOTES"
APP_VERSION="$VERSION" ./scripts/build.sh --arch arm64 --arch x86_64
APP="build/自动点击器.app"
lipo "$APP/Contents/MacOS/AutoClicker" -verify_arch arm64 x86_64

STAGING="$(mktemp -d "$PWD/build/dmg.XXXXXX")"
trap 'rm -rf "$STAGING"' EXIT
mkdir "$STAGING/image"
ditto "$APP" "$STAGING/image/自动点击器.app"
ln -s /Applications "$STAGING/image/Applications"
NAME="AutoClicker-$VERSION-universal.dmg"
DMG="$STAGING/$NAME"
hdiutil create -volname "Auto Clicker $VERSION" -srcfolder "$STAGING/image" \
    -format UDZO -ov "$DMG"
if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    codesign --force --timestamp --sign "$DEVELOPER_ID" "$DMG"
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
    xcrun stapler validate "$DMG"
    codesign --verify --strict "$DMG"
    spctl --assess --type open --context context:primary-signature --verbose "$DMG"
fi
hdiutil verify "$DMG"
mv "$DMG" "$OUTPUT/$NAME"
(
    cd "$OUTPUT"
    shasum -a 256 "$NAME" > "$NAME.sha256"
)
echo "$PWD/$OUTPUT/$NAME"
