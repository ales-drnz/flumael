#!/bin/bash
# The widget's Play on an iPhone simulator, with the app gone. On a Mac, from
# the project's root, with xcodegen; what it saw is left in build/home_widget.
set -euo pipefail
id=io.github.ales-drnz.flumael
here=tool/home_widget_test/ios
out=build/home_widget
rm -rf "$out" && mkdir -p "$out"

flutter build ios --simulator --debug -t integration_test/home_widget_app.dart

phone=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
all = json.load(sys.stdin)["devices"]
phones = [(r, d["udid"]) for r, ds in all.items() if "iOS" in r
          for d in ds if d["name"].startswith("iPhone")]
print(max(phones, key=lambda p: [int(n) for n in p[0].rsplit("iOS-", 1)[1].split("-")])[1])')
xcrun simctl boot "$phone" || true
xcrun simctl bootstatus "$phone" -b
xcrun simctl install "$phone" build/ios/iphonesimulator/Runner.app

# The first launch makes the library and leaves its song paused.
xcrun simctl launch --console-pty "$phone" "$id" > "$out/first.txt" 2>&1 &
for _ in $(seq 120); do grep -q HOME_WIDGET_READY "$out/first.txt" && break; sleep 1; done
grep HOME_WIDGET_READY "$out/first.txt" || { tail -50 "$out/first.txt"; exit 1; }
xcrun simctl io "$phone" screenshot "$out/first.png"
xcrun simctl terminate "$phone" "$id"

xcrun simctl spawn "$phone" log stream --style compact \
  --predicate 'process == "Runner" OR process == "FlumaelWidget"' > "$out/log.txt" 2>&1 &
log=$!
trap 'kill $log 2>/dev/null || true' EXIT
(cd "$here" && xcodegen generate --quiet)
xcodebuild test -quiet -project "$here/HomeWidgetTest.xcodeproj" -scheme HomeWidgetTest \
  -destination "id=$phone" -resultBundlePath "$out/result.xcresult"
