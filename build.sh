#!/bin/bash
# Builds the Mac app. The result ends up in the folder Klart.
set -e
cd "$(dirname "$0")"

app="Klart/AutoShare.app/Contents"
share="$app/PlugIns/AutoShareExtension.appex/Contents"
mkdir -p "$app/MacOS" "$share/MacOS"

# The version number is written in one place only: Version.xcconfig
version=$(awk '/^MARKETING_VERSION/ { print $3 }' Version.xcconfig)

# The app
sed "s/\$(MARKETING_VERSION)/$version/" Mac/Info.plist > "$app/Info.plist"
swiftc -O -swift-version 5 -target arm64-apple-macosx14.0 Mac/*.swift Shared/*.swift -o "$app/MacOS/AutoShare"

# The item in the Share menu
sed "s/\$(MARKETING_VERSION)/$version/" ShareExtension/Info.plist > "$share/Info.plist"
swiftc -O -swift-version 5 -target arm64-apple-macosx14.0 -parse-as-library -application-extension \
    -module-name AutoShareExtension -Xlinker -e -Xlinker _NSExtensionMain \
    ShareExtension/ShareViewController.swift -o "$share/MacOS/AutoShareExtension"

# Sign the inner part first, then the whole app.
# "-" means without a certificate, which is enough on this computer. release.sh uses the real one.
certificate="${1:--}"
codesign --force --options runtime --timestamp --sign "$certificate" --entitlements ShareExtension/Permissions.plist Klart/AutoShare.app/Contents/PlugIns/AutoShareExtension.appex
codesign --force --options runtime --timestamp --sign "$certificate" Klart/AutoShare.app
