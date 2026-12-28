#!/bin/bash
# ios.sh build: the app as an unsigned IPA. test: unit tests. looks, editor, sound: screenshots, and whether songs really play.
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
xcrun simctl boot "$device" || true
app=build/DerivedData/Build/Products/Debug-iphonesimulator/Insomniac.app
simulator=("${args[@]}" -destination "platform=iOS Simulator,id=$device" ONLY_ACTIVE_ARCH=YES -quiet)
if [[ "$1" == test ]]; then exec xcodebuild test "${simulator[@]}"; fi
xcodebuild build "${simulator[@]}"
xcrun simctl bootstatus "$device" -b
mkdir -p build/Screenshots
xcrun simctl install "$device" "$app"
# shot <name> <seconds to wait> <launch arguments>
shot() {
    local name=$1 wait=$2
    shift 2
    xcrun simctl terminate "$device" app.insomniac.player 2>/dev/null || true
    xcrun simctl launch "$device" app.insomniac.player "$@"
    sleep "$wait"
    xcrun simctl io "$device" screenshot "build/Screenshots/$name.png"
}
report() {
    echo "REPORT $1"
    cat "$(xcrun simctl get_app_container "$device" app.insomniac.player data)/Library/Application Support/insomniac/report.txt" || echo "no report"
}
shot welcome 15
case "$1" in
looks)
    for look in dusk tide cherry moss paper; do shot "$look-find" 10 -demo $look -page 0; done
    shot dusk-playing 10 -demo dusk -page 1 ;;
editor)
    for tab in add theme back pages app touch setups; do shot "tab-$tab" 12 -demo dusk -arrange YES -tab $tab; done
    for kind in songs player; do shot "edit-$kind" 12 -demo tide -arrange YES -pick $kind; done
    shot edit-controls 12 -demo cherry -page 1 -arrange YES -pick controls ;;
sound)
    for from in sc yt; do
        shot "$from-playing" 60 -demo dusk -page 1 -find "daft punk one more time" -from $from
        report $from
    done
    shot yt-indie 60 -demo cherry -page 1 -find "kevin macleod monkeys spinning monkeys" -from yt
    report yt-indie
    shot yt-float 45 -demo tide -page 0 -find "kevin macleod carefree" -from yt
    shot list 25 -demo tide -page 0 -find "daft punk" -from sc ;;
esac
