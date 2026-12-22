#!/bin/bash
# Builds the Mac app. The result ends up in the folder Klart.
set -e
cd "$(dirname "$0")"

app="Klart/AutoShare.app/Contents"
share="$app/PlugIns/AutoShareExtension.appex/Contents"
mkdir -p "$app/MacOS" "$share/MacOS"

# The app
cp Mac/Info.plist "$app/Info.plist"
swiftc -O -swift-version 5 -target arm64-apple-macosx14.0 Mac/*.swift Shared/*.swift -o "$app/MacOS/AutoShare"

# The item in the Share menu
cp ShareExtension/Info.plist "$share/Info.plist"
swiftc -O -swift-version 5 -target arm64-apple-macosx14.0 -parse-as-library -application-extension \
    -module-name AutoShareExtension -Xlinker -e -Xlinker _NSExtensionMain \
    ShareExtension/ShareViewController.swift -o "$share/MacOS/AutoShareExtension"

# Sign the inner part first, then the whole app.
codesign --force --sign - --entitlements ShareExtension/Permissions.plist Klart/AutoShare.app/Contents/PlugIns/AutoShareExtension.appex
codesign --force --sign - Klart/AutoShare.app
