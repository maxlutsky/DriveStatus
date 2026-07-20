#!/usr/bin/env bash
#
# Builds DriveStatus in Release and packages it as a distributable disk image.
#
#   ./Scripts/make-dmg.sh [version]
#
# The version defaults to MARKETING_VERSION from the project, so it stays in
# step with the app rather than needing to be passed by hand.
#
# The image this produces is NOT notarised. Gatekeeper will refuse to open it on
# any Mac other than the one that built it — see the notes at the bottom.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

SCHEME="DriveStatus"
APP_NAME="DriveStatus"
PROJECT="DriveStatus.xcodeproj"

VERSION="${1:-}"
if [[ -z "$VERSION" ]]; then
    VERSION="$(xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
        -showBuildSettings 2>/dev/null \
        | awk -F' = ' '/ MARKETING_VERSION/ { gsub(/^ +/, "", $2); print $2; exit }')"
fi
: "${VERSION:?could not determine a version}"

DERIVED_DATA="$(mktemp -d)"
STAGING="$(mktemp -d)"
trap 'rm -rf "$DERIVED_DATA" "$STAGING"' EXIT

OUTPUT_DIR="$REPO_ROOT/dist"
DMG_PATH="$OUTPUT_DIR/${APP_NAME}-${VERSION}.dmg"

echo "==> Building ${APP_NAME} ${VERSION} (Release)"
xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration Release \
    -destination 'platform=macOS' \
    -derivedDataPath "$DERIVED_DATA" \
    build \
    | tail -5

APP_PATH="$DERIVED_DATA/Build/Products/Release/${APP_NAME}.app"
if [[ ! -d "$APP_PATH" ]]; then
    echo "error: no app at $APP_PATH" >&2
    exit 1
fi

echo "==> Staging"
cp -R "$APP_PATH" "$STAGING/"
# The symlink is what lets someone drag the app into Applications from the
# mounted image, which is the convention users expect.
ln -s /Applications "$STAGING/Applications"

echo "==> Creating image"
mkdir -p "$OUTPUT_DIR"
rm -f "$DMG_PATH"
hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$STAGING" \
    -fs HFS+ \
    -format UDZO \
    -ov \
    "$DMG_PATH" \
    | tail -2

echo
echo "==> $DMG_PATH"
ls -lh "$DMG_PATH" | awk '{ print "    " $5 }'
echo
echo "Signing status:"
codesign -dv "$APP_PATH" 2>&1 | grep -E "Authority|Signature" | sed 's/^/    /' || echo "    unsigned"
echo
cat <<'NOTE'
This image is not notarised. On another Mac, Gatekeeper will refuse to open the
app, and the message it shows ("damaged and can't be opened") does not mention
signing at all, which sends most people looking for the wrong problem.

To distribute it properly you need:

  1. A "Developer ID Application" certificate, not the Apple Development one
     that automatic signing picks by default.
  2. A hardened-runtime Release build signed with that identity.
  3. Notarisation, then stapling:

       xcrun notarytool submit dist/DriveStatus-<version>.dmg \
           --keychain-profile "AC_PASSWORD" --wait
       xcrun stapler staple dist/DriveStatus-<version>.dmg

     where AC_PASSWORD is stored once with:

       xcrun notarytool store-credentials "AC_PASSWORD" \
           --apple-id "<your-apple-id>" --team-id "<team-id>" \
           --password "<app-specific-password>"

Until then, this image is fine for local testing and for anyone willing to
right-click the app and choose Open, which bypasses Gatekeeper for that app.
NOTE
