#!/bin/bash
# Publishes the version in Version.xcconfig on GitHub. All Macs with AutoShare are then offered it.
#
# Needed once per computer, so that Apple can approve the app:
#   xcrun notarytool store-credentials AutoShare --team-id G7HV694Z5R
set -e
cd "$(dirname "$0")"

version=$(awk '/^MARKETING_VERSION/ { print $3 }' Version.xcconfig)
tag="v$version"
app="Klart/AutoShare.app"
zip="Klart/AutoShare.zip"

# Stop before doing anything if something is missing.
if [ -n "$(git status --porcelain)" ]; then echo "Commit your changes first."; exit 1; fi
git fetch -q origin
if [ "$(git rev-parse HEAD)" != "$(git rev-parse origin/master)" ]; then echo "Push your changes first."; exit 1; fi
if gh release view "$tag" > /dev/null 2>&1; then echo "$tag already exists. Change Version.xcconfig."; exit 1; fi

./build.sh "Developer ID Application"

echo "Waiting for Apple to approve the app..."
rm -f "$zip"
ditto -c -k --keepParent "$app" "$zip"
xcrun notarytool submit "$zip" --keychain-profile AutoShare --wait
xcrun stapler staple "$app"

# The same check that the app does before it installs an update.
codesign --verify --deep --strict -R="notarized" "$app"

# Pack again, now with Apple's approval inside.
rm -f "$zip"
ditto -c -k --keepParent "$app" "$zip"
gh release create "$tag" "$zip" --target master --title "AutoShare $version" --generate-notes
rm -f "$zip"
