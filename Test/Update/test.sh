#!/bin/bash
# Tests that updates are installed, and that wrong ones are refused.
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
certificate="Developer ID Application"
id="app.autoshare.updatetest"
newid="app.autoshare.updatetest2"
ours="(identifier \"$id\" or identifier \"$newid\") and anchor apple generic and certificate leaf[subject.OU] = \"G7HV694Z5R\""

swiftc -swift-version 5 Test/Update/main.swift Mac/Updater.swift Mac/AppLocation.swift Shared/AppVersion.swift -o "$work/program" || exit 1

# make_app <folder> <version> <certificate>
make_app() {
    mkdir -p "$1/AutoShare.app/Contents/MacOS"
    cp "$work/program" "$1/AutoShare.app/Contents/MacOS/AutoShare"
    plutil -create xml1 "$1/AutoShare.app/Contents/Info.plist"
    for pair in CFBundleExecutable=AutoShare CFBundleIdentifier=$id CFBundlePackageType=APPL LSUIElement=1 CFBundleShortVersionString=$2; do
        plutil -insert "${pair%%=*}" -string "${pair#*=}" "$1/AutoShare.app/Contents/Info.plist"
    done
    codesign --force --options runtime --sign "$3" "$1/AutoShare.app" 2> /dev/null
}

# run_test <name> <expected answer> <expected version afterwards> <version on GitHub> <required signature>
# The new app must already be in $work/<name>/new.
run_test() {
    local here="$work/$1"
    make_app "$here" 1.9 -
    ditto -c -k --keepParent "$here/new/AutoShare.app" "$here/AutoShare.zip"
    echo -n "$5" > "$here/signature.txt"
    echo "{\"tag_name\":\"v$4\",\"assets\":[{\"name\":\"AutoShare.zip\",\"browser_download_url\":\"file://$here/AutoShare.zip\"}]}" > "$here/latest.json"
    local answer=$("$here/AutoShare.app/Contents/MacOS/AutoShare" 2> /dev/null)
    [ "$answer" = "installed" ] && sleep 3
    local version=$(plutil -extract CFBundleShortVersionString raw "$here/AutoShare.app/Contents/Info.plist")
    local running=$(cat "$here/running.txt")
    if [[ "$answer" == $2* && "$version" == "$3" && "$running" == "$3" ]]; then echo "ok      $1"; else echo "FAILED  $1: $answer, version $version, running $running"; fi
}

make_app "$work/correct/new" 1.10 "$certificate"
run_test correct "installed" 1.10 1.10 "$ours"

id=$newid make_app "$work/new-id/new" 1.10 "$certificate"
run_test new-id "installed" 1.10 1.10 "$ours"

id="app.somebody.else" make_app "$work/other-app/new" 1.10 "$certificate"
run_test other-app "refused: The download isn't signed" 1.9 1.10 "$ours"

make_app "$work/unsigned/new" 1.10 -
run_test unsigned "refused: The download isn't signed" 1.9 1.10 "$ours"

make_app "$work/changed/new" 1.10 "$certificate"
echo "extra" >> "$work/changed/new/AutoShare.app/Contents/MacOS/AutoShare"
run_test changed "refused: The download isn't signed" 1.9 1.10 "$ours"

make_app "$work/not-approved-by-apple/new" 1.10 "$certificate"
run_test not-approved-by-apple "refused: The download isn't signed" 1.9 1.10 "$ours and notarized"

make_app "$work/old-sold-as-new/new" 1.8 "$certificate"
run_test old-sold-as-new "refused: The download isn't newer" 1.9 1.10 "$ours"

make_app "$work/same-version/new" 1.9 "$certificate"
run_test same-version "no update offered" 1.9 1.9 "$ours"
