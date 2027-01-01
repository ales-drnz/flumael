#!/bin/bash
# CarPlay's lists on a simulator: opens Flumael on the car's screen, walks its
# tabs down to a song, plays it, and starts again with the app gone. What it
# saw is left in build/car_test.
#
# It needs Xcode 26: the simulator of Xcode 27 has no CarPlay. On GitHub's Mac,
# with .github/workflows/car.yml, from the project's root.
set -uo pipefail
id=io.github.ales-drnz.flumael
app=build/ios/iphonesimulator/Runner.app
out=build/car_test
music=/tmp/flumael_car_music
rm -rf "$out" "$music" && mkdir -p "$out" "$music"
swiftc -O tool/car_test/car.swift -o "$out/car" || exit 1

# Two albums of two songs, each album with a cover.
song() { # album, colour, number, title, tone
  mkdir -p "$music/$1"
  [ -f "$music/$1/cover.png" ] || ffmpeg -v error -f lavfi \
    -i "color=$2:s=900x900:d=1,drawbox=x=225:y=225:w=450:h=450:color=white:t=fill" \
    -frames:v 1 "$music/$1/cover.png"
  ffmpeg -v error -f lavfi -i "sine=frequency=$5:duration=300" -c:a libmp3lame -b:a 96k \
    -metadata title="$4" -metadata artist="Test Artist" -metadata album="$1" \
    -metadata album_artist="Test Artist" -metadata track="$3" "$music/$1/$3.mp3"
}
song "Blue Hour" blue 1 "Morning Train" 440
song "Blue Hour" blue 2 "Evening Ferry" 494
song "Red Road" red 1 "Long Bridge" 550
song "Red Road" red 2 "Short Tunnel" 587

# It starts up before the app is built.
runtime=$(xcrun simctl list runtimes -j | python3 -c '
import json, sys
all = [r for r in json.load(sys.stdin)["runtimes"] if r["isAvailable"] and r["platform"] == "iOS"]
print(max(all, key=lambda r: [int(n) for n in r["version"].split(".")])["identifier"])')
phone=$(xcrun simctl create car "iPhone 17" "$runtime")
echo "phone $phone, $runtime"
xcrun simctl bootstatus "$phone" -b > /dev/null
# The scheme starts the app in Release, which has no simulator: here it is Debug.
scheme=ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme
cp "$scheme" "$out/scheme"
sed '/<LaunchAction/,/>/s/"Release"/"Debug"/' "$out/scheme" > "$scheme"
if ! flutter build ios -v --simulator --debug -t integration_test/car_app.dart \
  --dart-define=CAR_MUSIC="$music" > "$out/build.txt" 2>&1; then
  grep -nE "error:|rror |xcodebuild" "$out/build.txt" | cut -c1-400 | tail -40
  tail -60 "$out/build.txt" | cut -c1-400
  cp "$out/scheme" "$scheme"
  exit 1
fi
cp "$out/scheme" "$scheme"
codesign -d --entitlements - "$app" > "$out/entitlements.txt" 2>&1
# The simulator reads them from the executable.
otool -s __TEXT __entitlements "$app/Runner" | wc -l >> "$out/entitlements.txt"

limit() { perl -e 'alarm shift; exec @ARGV' "$@"; } # macOS has no timeout(1)
xcrun simctl install "$phone" "$app"
xcrun simctl spawn "$phone" log stream --style compact \
  --predicate 'process == "Runner"' > "$out/log.txt" 2>&1 &
log=$!
trap 'kill $log 2>/dev/null' EXIT

# The first launch adds the music.
xcrun simctl launch "$phone" "$id"
added=$(xcrun simctl get_app_container "$phone" "$id" data)/Documents/car_app.txt
for _ in $(seq 120); do [ -f "$added" ] && break; sleep 1; done
xcrun simctl io "$phone" screenshot "$out/00-phone.png"
[ -f "$added" ] || { echo "The music was not added"; exit 1; }
sleep 10

open_car() {
  open -a "$(xcode-select -p)/Applications/Simulator.app" --args -CurrentDeviceUDID "$phone"
  sleep 15
  osascript -e 'tell application "Simulator" to activate' \
    -e 'tell application "System Events" to tell process "Simulator" to click menu item "CarPlay" of menu 1 of menu item "External Displays" of menu 1 of menu bar item "I/O" of menu bar 1' || return 1
  sleep 15
}

n=0 failed=0
now="$out/now.png"
look() {
  for _ in 1 2 3; do
    limit 20 xcrun simctl io "$phone" screenshot --display=external "$now" > /dev/null 2>&1 ||
      limit 20 xcrun simctl io "$phone" screenshot --display=CarPlay "$now" > /dev/null 2>&1 && return 0
    sleep 2
  done
  return 1
}
keep() { # name
  n=$((n + 1))
  cp "$now" "$out/$(printf %02d $n)-$1.png"
  echo "== $n $1"
  "$out/car" read "$now"
  limit 20 screencapture -x "$out/mac.png" || true
}
# A point of the car's screen, 0 to 1: 400 by 240 at 27, 60 of its window.
touch_car() {
  local x y
  read -r x y < <(osascript -e 'tell application "Simulator" to activate' \
    -e 'tell application "System Events" to tell process "Simulator"
      set w to first window whose name contains "CarPlay"
      perform action "AXRaise" of w
      set {x, y} to position of w
      return (x as text) & " " & y
    end tell')
  "$out/car" click "$(perl -e "print $x + 27 + $1 * 400")" "$(perl -e "print $y + 60 + $2 * 240")"
}
sees() { # words, seconds
  for ((s = 0; s < $2; s += 2)); do
    look && "$out/car" find "$now" "$1" > /dev/null && return 0
    sleep 1
  done
  return 1
}
# Touches the words, until others are seen: a slow Mac loses touches.
go() { # name, words to touch, words to wait for, and the way down from them
  local at x y
  for _ in 1 2 3 4 5; do
    look
    if at=$("$out/car" find "$now" "$2"); then
      read -r x y <<< "$at"
      touch_car "$x" "$(perl -e "print $y + ${4:-0}")"
      if sees "$3" 14; then sleep 3; look; keep "$1"; return 0; fi
    fi
    sleep 2
  done
  look; keep "$1-FAILED"
  echo "FAILED: $1, '$2' did not lead to '$3'"
  failed=$((failed + 1))
  return 1
}
app() { go "$1" "Flumael" "Library" -0.16; } # the icon, over its name
walk() { # prefix
  go "$1-playlists" "Playlists" "Favourite" || true
  go "$1-library" "Library" "Albums" || return
  go "$1-albums" "Albums" "Blue Hour" || return
  go "$1-album" "Blue Hour" "Morning Train" || return
  go "$1-song" "Evening Ferry" "Test Artist" || return
  # Play and pause is in the middle, under the words.
  sleep 5; look; keep "$1-plays"
}
# The car's screen can take no touch at all: then the phone starts again.
opened=''
for round in 1 2 3; do
  open_car && look && keep "home-$round" && app warm-app && opened=1 && break
  echo "round $round: no touch went through"
  osascript -e 'tell application "Simulator" to quit'
  xcrun simctl shutdown "$phone"
  sleep 5
  xcrun simctl bootstatus "$phone" -b > /dev/null
  xcrun simctl launch "$phone" "$id"
  sleep 10
done
[ -n "$opened" ] || { echo "The car's screen never opened the app"; exit 1; }
failed=0
walk warm

# The app gone, its phone dark: the car starts it, with no window.
xcrun simctl terminate "$phone" "$id"
sleep 5; look; keep gone
app cold-app && walk cold

crashes=$(find ~/Library/Logs/DiagnosticReports -name 'Runner*' -newer "$out/car" 2>/dev/null)
[ -z "$crashes" ] || { echo "CRASHED"; cp $crashes "$out/"; failed=$((failed + 1)); }
echo "failed: $failed"
exit "$failed"
