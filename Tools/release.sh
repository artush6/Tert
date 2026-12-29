#!/bin/bash
# Builds Tert for Apple silicon and Intel and puts it in a disk image: Build/Tert.dmg.
#
#   Tools/release.sh            build the disk image
#   Tools/release.sh --publish  also upload it as the latest GitHub release, v<version>
#
# For a download that opens without a warning (needs a paid Apple Developer account), set both:
#   TERT_SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)"
#   TERT_NOTARY_PROFILE=<profile saved with `xcrun notarytool store-credentials`>
# Docs/RELEASING.md explains the steps.
set -euo pipefail
cd "$(dirname "$0")/.."

PUBLISH=false
case "${1:-}" in
  "") ;;
  --publish) PUBLISH=true ;;
  *) echo "Unknown option $1. Use --publish or nothing." >&2; exit 1 ;;
esac
IDENTITY="${TERT_SIGN_IDENTITY:-}"
PROFILE="${TERT_NOTARY_PROFILE:-}"
if { [ -n "$IDENTITY" ] && [ -z "$PROFILE" ]; } || { [ -z "$IDENTITY" ] && [ -n "$PROFILE" ]; }; then
  echo "Set both TERT_SIGN_IDENTITY and TERT_NOTARY_PROFILE, or neither. One alone still gives a warning on other Macs." >&2; exit 1
fi

PLIST=Tert/Resources/Info.plist
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST")
DMG=Build/Tert.dmg
WORK=$(mktemp -d "${TMPDIR:-/tmp}/tert-release.XXXXXX")
APP="$WORK/stage/Tert.app"
MOUNT=""
cleanup() {
  [ -n "$MOUNT" ] && hdiutil detach "$MOUNT" -quiet -force 2>/dev/null || true
  rm -rf "$WORK"
}
trap cleanup EXIT

if $PUBLISH; then
  command -v gh >/dev/null || { echo "Publishing needs the GitHub CLI (gh)." >&2; exit 1; }
  if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
    echo "Commit your changes first: the release is built from what is on main." >&2; exit 1
  fi
  git fetch --quiet origin main
  if [ "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ]; then
    echo "Push main first. Installed copies read main to learn about version $VERSION." >&2; exit 1
  fi
  if gh release view "v$VERSION" >/dev/null 2>&1; then
    echo "v$VERSION is already released. Raise the version in project.yml and run xcodegen generate." >&2; exit 1
  fi
  if ! grep -q "^## $VERSION ([0-9]" CHANGELOG.md; then
    echo "CHANGELOG.md has no dated section for $VERSION. It becomes the release notes." >&2; exit 1
  fi
fi

echo "› Building Tert $VERSION (Apple silicon and Intel)"
# Without the debugging permission Xcode adds to local builds, which Apple's notary service refuses.
if ! xcodebuild -project Tert.xcodeproj -scheme Tert -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$WORK/build" ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
  build >"$WORK/build.log" 2>&1; then
  grep -E "error:" "$WORK/build.log" >&2 || tail -20 "$WORK/build.log" >&2
  exit 1
fi
mkdir -p "$WORK/stage/.background" "$WORK/art" Build
ditto "$WORK/build/Build/Products/Release/Tert.app" "$APP"

if [ -n "$IDENTITY" ]; then
  echo "› Signing with $IDENTITY"
  codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP"
fi
codesign --verify --strict "$APP"
BUILT=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
[ "$BUILT" = "$VERSION" ] || { echo "The app says version $BUILT, but $PLIST says $VERSION." >&2; exit 1; }
[ "$(lipo -archs "$APP/Contents/MacOS/Tert" | tr ' ' '\n' | sort | xargs)" = "arm64 x86_64" ] \
  || { echo "The app isn't built for both processors." >&2; exit 1; }

echo "› Laying out the disk image"
cat Tert/Brand/Emblem.swift Tools/InstallerBackground.swift > "$WORK/background.swift"
swift "$WORK/background.swift" "$WORK/art"
tiffutil -cathidpicheck "$WORK/art/background.png" "$WORK/art/background@2x.png" \
  -out "$WORK/stage/.background/background.tiff" 2>/dev/null
ln -s /Applications "$WORK/stage/Applications"
hdiutil create -quiet -srcfolder "$WORK/stage" -volname "Tert" -fs HFS+ -format UDRW -size 64m "$WORK/rw.dmg"
MOUNT=$(hdiutil attach -readwrite -noverify -noautoopen "$WORK/rw.dmg" | awk -F'\t' '/\/Volumes\// { print $NF; exit }')
SetFile -a V "$MOUNT/.background"

# Finder keeps this layout in the disk's .DS_Store. The first run asks for permission to control Finder.
if ! osascript <<APPLESCRIPT
tell application "Finder"
  tell disk "$(basename "$MOUNT")"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set pathbar visible of container window to false
    -- 640 × 420 of content under a 32-point title bar.
    set the bounds of container window to {200, 120, 840, 572}
    set options to the icon view options of container window
    set arrangement of options to not arranged
    set icon size of options to 112
    set text size of options to 13
    set background picture of options to file ".background:background.tiff"
    -- Finder nudges icons placed before the new icon size settles, so place them twice and check.
    repeat 2 times
      set position of item "Tert.app" of container window to {176, 214}
      set position of item "Applications" of container window to {464, 214}
      repeat with leftover in {".background", ".fseventsd", ".Trashes"}
        if exists item leftover of container window then set position of item leftover of container window to {1200, 900}
      end repeat
      update without registering applications
      delay 1
    end repeat
    if (position of item "Tert.app" of container window as list) is not {176, 214} then error "Tert.app is in the wrong place."
    close
  end tell
end tell
APPLESCRIPT
then
  echo "Finder didn't arrange the window. If it was refused, allow this terminal to control Finder in" >&2
  echo "System Settings → Privacy & Security → Automation, then run the script again." >&2
  exit 1
fi
sync
rm -rf "$MOUNT/.fseventsd" "$MOUNT/.Trashes"
hdiutil detach "$MOUNT" -quiet
MOUNT=""
rm -f "$DMG"
hdiutil convert -quiet "$WORK/rw.dmg" -format ULFO -o "$DMG"

if [ -n "$IDENTITY" ]; then
  codesign --force --timestamp --sign "$IDENTITY" "$DMG"
  echo "› Notarizing (this takes a few minutes)"
  xcrun notarytool submit "$DMG" --keychain-profile "$PROFILE" --wait
  # Fails when Apple refused the app. `xcrun notarytool log <id>` says why.
  xcrun stapler staple "$DMG"
  spctl --assess --type open --context context:primary-signature "$DMG"
else
  echo "Not notarized: people have to allow Tert in Privacy & Security the first time they open it."
fi
hdiutil verify -quiet "$DMG"
echo "Built $DMG ($(du -h "$DMG" | cut -f1 | xargs), version $VERSION)"

if $PUBLISH; then
  echo "› Publishing v$VERSION"
  # Everything between this version's heading and the next one.
  awk -v heading="## $VERSION (" 'index($0, heading) == 1 { on = 1; next } /^## / { on = 0 } on' CHANGELOG.md > "$WORK/notes.md"
  gh release create "v$VERSION" "$DMG" --target "$(git rev-parse HEAD)" --title "Tert $VERSION" \
    --notes-file "$WORK/notes.md" --latest
fi
