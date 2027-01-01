#!/bin/bash
# ios.sh build: the app as an unsigned IPA. screens and looks and system: screenshots. sound: whether songs really play. launch: starting with as little memory as a phone gives. hands: the unit tests and real swipes.
set -euo pipefail
cd "$(dirname "$0")/.."
xcodegen generate
args=(-project Insomniac.xcodeproj -scheme Insomniac -derivedDataPath "$PWD/build/DerivedData")
if [[ "$1" == build ]]; then
    xcodebuild build "${args[@]}" -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO -quiet
    app=build/DerivedData/Build/Products/Release-iphoneos/Insomniac.app
    for file in players.html toys.js terminal.js phone.html xterm.js xterm.css iosevka-extra.woff2 cacert.pem commandDictionary.plist Frameworks/ios_system.framework/ios_system; do test -s "$app/$file" || { echo "missing $file"; exit 1; }; done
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
# Starting it is tried with the same kind of build that goes on a phone.
[[ "$1" == launch ]] && kind=Release || kind=Debug
app=build/DerivedData/Build/Products/$kind-iphonesimulator/Insomniac.app
simulator=("${args[@]}" -destination "platform=iOS Simulator,id=$device" ONLY_ACTIVE_ARCH=YES -configuration $kind -quiet)
# A Mac that has just started may not know its own simulators yet.
xcodebuild build "${simulator[@]}" || { xcrun simctl bootstatus "$device" -b; sleep 20; xcodebuild build "${simulator[@]}"; }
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
    local running
    running=$(xcrun simctl spawn "$device" launchctl list)
    if [[ "$running" != *app.insomniac.player* ]]; then echo "::error::the app crashed in $name"; crashed=1; fi
}
report() {
    echo "REPORT $1"
    cat "$(xcrun simctl get_app_container "$device" app.insomniac.player data)/Library/Application Support/insomniac/report.txt" || echo "no report"
}
crashed=0
if [[ "$1" == launch ]]; then
    # The main thread of an iPhone has 1 MB to work in and a simulator 8 MB, so the app gets as little as on a phone, and then half of it.
    for room in 1024 512; do
        xcrun simctl terminate "$device" app.insomniac.player 2>/dev/null || true
        xcrun simctl uninstall "$device" app.insomniac.player
        python3 scripts/room.py "$app/Insomniac" $room
        codesign -f -s - "$app"
        xcrun simctl install "$device" "$app"
        shot "launch-$room-first" 15
        shot "launch-$room-player" 15 -demo dusk -page 1
        # Now with a setup of one's own, which has to be read first.
        shot "launch-$room-again" 12
        shot "launch-$room-editor" 14 -demo tide -page 1 -arrange YES -tab app
        shot "launch-$room-all" 14 -demo tide -page 1 -arrange YES -tab all
        shot "launch-$room-terminal" 14 -demo dusk -page 0 -widgets terminal -config 'pages.1.widgets.1.options.terminal.alone=on' -type 'fetch'
        shot "launch-$room-moves" 14 -demo dusk -page 1 -config 'links.1.setting=theme.radius;links.1.follows=sway'
        shot "launch-$room-locked" 14 -demo dusk -page 1 -config 'boot.show=log;lock.opens=on'
        shot "launch-$room-last" 12
    done
    for report in ~/Library/Logs/DiagnosticReports/Insomniac*.ips; do
        [[ -f "$report" ]] || continue
        cp "$report" build/Screenshots/
        python3 scripts/room.py "$report"
    done
    exit $crashed
fi
shot welcome 25
case "$1" in
screens)
    for desktop in endless tiles strip one bar taskbar; do
        shot "desk-$desktop-find" 14 -demo dusk -page 0 -desktop $desktop
        shot "desk-$desktop-playing" 9 -demo tide -page 1 -desktop $desktop
    done
    shot desk-strip-between 9 -demo tide -more YES -page 1 -desktop strip
    shot desk-strip-last 9 -demo dusk -more YES -page 3 -desktop strip
    shot desk-endless-overview 9 -demo cherry -desktop endless -do overview
    shot desk-tiles-drawer 9 -demo dusk -desktop tiles -do drawer
    shot desk-bar-overview 9 -demo moss -desktop bar -do overview
    shot desk-tiles-arrange 9 -demo dusk -desktop tiles -arrange YES -pick songs
    for tab in add desk theme back moves pages touch rules app all setups; do shot "tab-$tab" 9 -demo dusk -arrange YES -tab $tab; done
    for kind in songs player; do shot "edit-$kind" 9 -demo tide -arrange YES -pick $kind; done
    shot edit-panel 9 -demo tide -desktop bar -arrange YES -pick panel ;;
looks)
    # Things no ready-made look uses, set the way the user would write them down.
    look() { shot "look-$1" 10 -demo dusk -page "$2" -scheme "$3" -config "$4"; }
    look blocks 1 panelki 'back.kind=scene;back.scene=blocks;effects.snow=0.6;theme.material=solid;theme.radius=4;theme.border=#e09a4a'
    look carpet 1 kovyor 'back.kind=scene;back.scene=carpet;theme.titleFont=serif;all.look.trim.line=double;all.look.trim.outer=#f2c46d;theme.border=#f2c46d'
    look stairwell 0 podyezd 'back.kind=scene;back.scene=stairwell;effects.vignette=0.7;effects.flicker=0.5;all.look.head.kind=bar;all.look.head.buttons=dots;all.look.head.fill=#38564c'
    look space 1 kosmos 'back.kind=scene;back.scene=space;effects.falls=dust;all.look.trim.corner=bevel;theme.border=#8fb4f0;all.look.trim.line=neon'
    look poster 0 plakat 'back.kind=scene;back.scene=poster;all.look.trim.shape=slant;theme.material=solid;all.look.trim.shadowSharp=on;theme.shadow=#000000;all.look.trim.shadowX=6;all.look.trim.shadowY=6'
    look kitchen 1 elektronika 'back.kind=scene;back.scene=kitchen;back.lights=0.4'
    look courtyard 1 panelki 'back.kind=scene;back.scene=courtyard'
    look busstop 1 kosmos 'back.kind=scene;back.scene=busStop'
    look screen 1 elektronika 'effects.scanlines=0.7;effects.grain=0.4;effects.vignette=0.6;all.text.glow=#8ccfc4;all.bar.style=blocks;theme.titleFont=monospaced;all.button.trim.shape=hexagon'
    for tiling in centre rows whirl deck tabs zoom; do shot "tiling-$tiling" 8 -demo tide -widgets clock,calendar,gauge,fetch -config "pages.1.tile.kind=$tiling"; done
    shot widgets-new 12 -demo dusk -scheme nord -widgets bars,fetch,terminal,calendar,gauge -config 'pages.1.tile.kind=grid;pages.1.widgets.3.options.terminal.starts=pipes'
    shot widgets-clocks 9 -demo dusk -scheme gruvbox-dark-hard -widgets clock,clock,clock,clock,clock,shape -config 'pages.1.tile.kind=grid;pages.1.widgets.1.options.clockStyle=hands;pages.1.widgets.2.options.clockStyle=rings;pages.1.widgets.3.options.clockStyle=binary;pages.1.widgets.4.options.clockStyle=words;pages.1.widgets.5.options.clockStyle=stacked;pages.1.widgets.6.look.trim.pattern=tiles'
    shot edit-gauge 8 -demo dusk -widgets gauge -arrange YES -pick gauge -config 'pages.1.tile.kind=grid' ;;
terminal)
    term() { shot "term-$1" "$2" -demo dusk -page 0 -scheme "$3" -widgets terminal -config "pages.1.widgets.1.options.terminal.alone=on;$4" -type "$5"; report "$1"; }
    term tools 48 nord 'chrome.quiet=on' 'pwd;;echo one > a.txt;;echo two >> a.txt;;cat a.txt | sort -r;;ls -la;;uname -a;;fetch | grep ios;;mkdir folder && cd folder;;pwd;;curl -sSI https://example.com | head -1'
    if ! grep -q '^HTTP/' "$(xcrun simctl get_app_container "$device" app.insomniac.player data)/Library/Application Support/insomniac/report.txt"; then echo '::error::curl opened no secure page'; crashed=1; fi
    term search 55 kovyor 'chrome.quiet=on' 'search кино группа крови;;more;;play 2;;now;;liked'
    term player 45 gruvbox-dark-hard 'chrome.quiet=on' 'search daft punk one more time;;play 1;;player'
    term settings 40 dracula 'chrome.quiet=on' 'conf theme.radius 3;;conf theme.radius;;scheme;;commands;;cal'
    term bonsai 20 podyezd 'chrome.quiet=on' 'bonsai'
    shot term-widget 12 -demo tide -page 1 -widgets title,terminal,play -config 'pages.1.tile.kind=stack'
    shot term-edit 10 -demo dusk -widgets terminal -arrange YES -pick terminal ;;
system)
    # What lies on top of the pages.
    top() { shot "top-$1" 9 -demo dusk -page 1 -scheme "$2" -config "$3" -then "$4"; }
    items='menus.1.items.1.name=lock;menus.1.items.1.steps.1.action=lock;menus.1.items.2.name=next;menus.1.items.2.steps.1.action=next;menus.1.items.3.name=snow;menus.1.items.3.symbol=snowflake;menus.1.items.4.name=cat;menus.1.items.4.symbol=🐈;menus.1.items.5.name=play;menus.1.items.5.steps.1.action=play'
    top launcher nord 'launcher.dim=0.4' launcher
    top ring kovyor "menus.1.name=power;menus.1.shape=ring;menus.1.middle=power;$items" 'menu power'
    top list podyezd "menus.1.name=power;menus.1.title=power;$items" 'menu power'
    top grid dracula "menus.1.name=power;menus.1.shape=grid;$items" 'menu power'
    top lock panelki 'lock.dim=0.35' lock
    top lock-word panelki 'lock.show=bounce;lock.big="DVD";lock.with=word;lock.word="cat";lock.back.kind=scene;lock.back.scene=blocks' lock
    top lock-page nord 'lock.show=page;lock.page="playing"' lock
    for show in line ring letters column; do top "popup-$show" nord "popups.look=on;popups.volume=on;popups.seconds=15;popups.show=$show" 'scheme dracula'; done
    top duo nord 'effects.duo=1' 'message hello'
    top symbols nord 'symbols.thick=0.6;symbols.swaps.1.name="play";symbols.swaps.1.to="🐈"' 'message hello'
    # Again, now that the setup has a start-up screen of its own.
    top boot-set gruvbox-dark-medium 'boot.show=log;boot.seconds=12' 'message hello'
    shot boot 4
    shot booted 16 ;;
sound)
    for from in sc yt; do
        shot "$from-playing" 45 -demo dusk -page 1 -find "daft punk one more time" -from $from
        report $from
    done
    shot yt-indie 45 -demo cherry -page 1 -find "kevin macleod monkeys spinning monkeys" -from yt
    report yt-indie
    # The lyrics, twice, to see that they moved.
    shot lyrics-early 45 -demo tide -widgets title,seek,lyrics -config 'pages.1.tile.kind=stack' -find "rick astley never gonna give you up" -from sc
    sleep 25
    xcrun simctl io "$device" screenshot build/Screenshots/lyrics-later.png
    report lyrics
    shot bar-list 45 -demo tide -page 0 -desktop taskbar -find "daft punk" -from sc
    report bar-list ;;
hands)
    TEST_RUNNER_SHOTS="$PWD/build/Screenshots" xcodebuild test "${simulator[@]}" -resultBundlePath build/Tests.xcresult || crashed=1
    # What went wrong, in the tests' own words. The quiet log leaves that out.
    xcrun xcresulttool get test-results summary --path build/Tests.xcresult | python3 -c '
import json, sys
all = json.load(sys.stdin)
print("tests:", all.get("passedTests"), "passed,", all.get("failedTests"), "failed")
for one in all.get("testFailures", []): print("FAILED", one.get("testName"), "|", one.get("failureText"))'
    cp "$(xcrun simctl get_app_container "$device" app.insomniac.player data)/Library/Application Support/insomniac/watch.txt" build/Screenshots/slider-app.txt || echo "no record of the sliders" ;;
esac
exit $crashed
