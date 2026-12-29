#!/bin/bash
# The widget's Play on an iPhone simulator, with the app gone. On a Mac, from
# the project's root, with xcodegen; what it saw is left in build/home_widget.
set -euo pipefail
id=io.github.ales-drnz.flumael
here=tool/home_widget_test/ios
out=build/home_widget
rm -rf "$out" && mkdir -p "$out"

phone=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
all = json.load(sys.stdin)["devices"]
phones = [(r, d["udid"]) for r, ds in all.items() if "iOS" in r
          for d in ds if d["name"].startswith("iPhone")]
print(max(phones, key=lambda p: [int(n) for n in p[0].rsplit("iOS-", 1)[1].split("-")])[1])')
# It starts up while the app is built.
xcrun simctl boot "$phone" || true

# The scheme starts the app in Release, which has no simulator: here it is Debug.
scheme=ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme
cp "$scheme" "$out/scheme"
trap 'cp "$out/scheme" "$scheme"' EXIT
sed '/<LaunchAction/,/>/s/"Release"/"Debug"/' "$out/scheme" > "$scheme"
flutter build ios --simulator --debug -t integration_test/home_widget_app.dart

xcrun simctl bootstatus "$phone" -b > "$out/boot.txt"
xcrun simctl install "$phone" build/ios/iphonesimulator/Runner.app

# The first launch makes the library and leaves its song paused.
xcrun simctl launch --console-pty "$phone" "$id" > "$out/first.txt" 2>&1 &
steps=$(xcrun simctl get_app_container "$phone" "$id" data)/Documents/home_widget.txt
ready() { grep -qs HOME_WIDGET_READY "$steps"; }
for _ in $(seq 240); do ready && break; sleep 1; done
cp "$steps" "$out/steps.txt" || true
xcrun simctl io "$phone" screenshot "$out/first.png"
if ! ready; then
  cat "$out/first.txt" "$out/steps.txt" || true
  xcrun simctl spawn "$phone" log show --last 6m --style compact \
    --predicate 'process == "Runner"' > "$out/log.txt" || true
  grep -iE 'flutter|error|fault' "$out/log.txt" | tail -60
  exit 1
fi
xcrun simctl terminate "$phone" "$id"

xcrun simctl spawn "$phone" log stream --style compact \
  --predicate 'process == "Runner" OR process == "FlumaelWidget"' > "$out/log.txt" 2>&1 &
log=$!
trap 'kill $log 2>/dev/null || true; cp "$out/scheme" "$scheme"' EXIT
(cd "$here" && xcodegen generate --quiet)
passed=0
xcodebuild test -quiet -project "$here/HomeWidgetTest.xcodeproj" -scheme HomeWidgetTest \
  -destination "id=$phone" -resultBundlePath "$out/result.xcresult" || passed=$?
xcrun xcresulttool export attachments --path "$out/result.xcresult" \
  --output-path "$out/pictures" || true
exit "$passed"
