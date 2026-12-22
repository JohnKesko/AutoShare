#!/bin/bash
# Sends the iPhone app to TestFlight, with the version in Version.xcconfig.
# Apple accepts each version only once, so change the number before the next time.
# Xcode must be signed in to the Apple account (Xcode > Settings > Apple Accounts).
set -e
cd "$(dirname "$0")"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

echo "Building..."
xcodebuild archive -quiet -project iPhone/AutoShare.xcodeproj -scheme AutoShare \
    -destination 'generic/platform=iOS' -archivePath "$work/AutoShare.xcarchive" \
    -derivedDataPath "$work/build" -allowProvisioningUpdates

echo "Sending to Apple..."
xcodebuild -exportArchive -archivePath "$work/AutoShare.xcarchive" -exportPath "$work/export" \
    -exportOptionsPlist iPhone/UploadOptions.plist -allowProvisioningUpdates

echo "Done. The version shows up in TestFlight when Apple has processed it."
