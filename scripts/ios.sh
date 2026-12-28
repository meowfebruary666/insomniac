#!/bin/bash
# ios.sh build: the app as an unsigned IPA. ios.sh test: unit tests and screenshots on a simulator.
set -euo pipefail
cd "$(dirname "$0")/.."
xcodegen generate
args=(-project Insomniac.xcodeproj -scheme Insomniac -derivedDataPath "$PWD/build/DerivedData")
if [[ "$1" == build ]]; then
    xcodebuild build "${args[@]}" -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO -quiet
    app=build/DerivedData/Build/Products/Release-iphoneos/Insomniac.app
    test -s "$app/players.html"
    mkdir -p build/ipa/Payload
    ditto "$app" build/ipa/Payload/Insomniac.app
    ditto -c -k --keepParent build/ipa/Payload build/insomniac-unsigned.ipa
    unzip -tq build/insomniac-unsigned.ipa
    exit
fi
device=$(xcrun simctl list devices available --json | python3 -c '
import json, re, sys
found = []
for key, group in json.load(sys.stdin)["devices"].items():
    version = re.search(r"\.iOS-(\d+)-(\d+)", key)
    if version and int(version[1]) >= 26:
        found += [(tuple(map(int, version.groups())), d["udid"]) for d in group if d["name"].startswith("iPhone")]
print(max(found)[1])')
xcrun simctl bootstatus "$device" -b
status=0
xcodebuild test "${args[@]}" -destination "platform=iOS Simulator,id=$device" ONLY_ACTIVE_ARCH=YES -quiet || status=$?
app=build/DerivedData/Build/Products/Debug-iphonesimulator/Insomniac.app
mkdir -p build/Screenshots
xcrun simctl install "$device" "$app"
shot() {
    local name=$1
    shift
    xcrun simctl terminate "$device" app.insomniac.player 2>/dev/null || true
    xcrun simctl launch "$device" app.insomniac.player "$@"
    sleep 8
    xcrun simctl io "$device" screenshot "build/Screenshots/$name.png"
}
shot welcome
for look in dusk tide cherry moss paper; do shot "$look-find" -demo $look -page 0; done
shot dusk-playing -demo dusk -page 1
shot cherry-playing -demo cherry -page 1
shot dusk-arrange -demo dusk -page 0 -arrange YES
exit "$status"
