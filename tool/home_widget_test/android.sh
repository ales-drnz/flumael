#!/bin/bash
# The widget's Play on an Android emulator that is already on, with the app
# gone: it must play, and no window of the app may open.
#
#   flutter build apk --debug --target-platform android-x64 \
#     -t integration_test/home_widget_app.dart
#   tool/home_widget_test/android.sh emulator-5584 app-debug.apk folder
#
# It empties the app's data there: never on a phone of one's own. Where adb has no
# root, as with the Play Store's images, PRESS="x y" is where Play stands on the
# home screen, with the widget already there.
set -uo pipefail
serial=$1 apk=$2 out=$3
[[ $serial == emulator-* ]] || { echo "only on an emulator"; exit 2; }
adb() { "${ADB:-adb}" -s "$serial" "$@"; }
id=io.github.ales_drnz.flumael
fail() { echo "NO: $*"; adb logcat -d | tail -400 > "$out/log.txt"; exit 1; }
shot() { adb exec-out screencap -p > "$out/$1.png"; }
until_true() { local n=$1; shift; for ((i = 0; i < n; i++)); do "$@" && return 0; sleep 1; done; return 1; }
said() { adb logcat -d -s flutter:V | grep -q "$1"; }
plays() { adb shell dumpsys media_session | grep -A12 "$id" | grep -qE "state=(PLAYING\(3\)|3,|PlaybackState \{state=3)|state=3"; }
in_front() { adb shell dumpsys activity activities | grep -E "mResumedActivity|topResumedActivity" | grep -q "$id"; }

# What the widget draws: its cover, and whether its ground has a colour.
kept="/data/data/$id/no_backup/home_widget"
cover() { adb shell md5sum "$kept/cover.jpg" 2> /dev/null | cut -d' ' -f1; }
ground() { adb shell cat "$kept/song.json" | grep -oE '"colours":\[-?[0-9]+' | grep -oE -- '-?[0-9]+$'; }
coloured() { local g; g=$(ground); [[ -n $g ]] || return 1
  ((r = (g >> 16) & 255, n = (g >> 8) & 255, b = g & 255))
  ((r - n > 12 || n - r > 12 || n - b > 12 || b - n > 12)); }
another_cover() { local c; c=$(cover); [[ -n $c && $c != "$1" ]]; }

mkdir -p "$out"
# The widget's receiver is the app's alone: only root may press it from here.
[[ -n ${PRESS:-} ]] || { adb root > /dev/null; sleep 2; adb wait-for-device; }
adb install -r "$apk" > /dev/null || fail "install"
adb shell pm clear "$id" > /dev/null
for p in READ_EXTERNAL_STORAGE READ_MEDIA_AUDIO POST_NOTIFICATIONS; do
  adb shell pm grant "$id" "android.permission.$p" 2> /dev/null
done
adb logcat -c
adb shell am start -W "$id/.MainActivity" > /dev/null
until_true 90 said HOME_WIDGET_READY || { shot first; fail "the first launch did not get to its song"; }
shot 1_first
adb shell input keyevent HOME; sleep 2
if [[ -n ${PRESS:-} ]]; then
  # As the system ends it. Since Android 15 a forced stop takes the widget's own
  # presses away, until the app is opened again.
  adb shell run-as "$id" kill -9 "$(adb shell pidof "$id")"; sleep 1
else
  adb shell am kill "$id"; adb shell am force-stop "$id" 2> /dev/null
fi
[[ -z $(adb shell pidof "$id") ]] || fail "the app is still there"
if [[ -z ${PRESS:-} ]]; then
  # No cover kept: each has to be read again, with nobody looking.
  adb shell "rm -rf /data/data/$id/cache/* $kept/cover.jpg"
fi
echo "gone"

adb logcat -c
if [[ -n ${PRESS:-} ]]; then
  # shellcheck disable=SC2086
  adb shell input tap $PRESS
else
  adb shell am broadcast -f 0x10000020 -a "$id.widget.play" \
    -n "$id/.widget.HomeWidgetProvider" > /dev/null
fi
start=$(date +%s%N)
until_true 40 plays || { shot 2_pressed; fail "it does not play"; }
echo "plays after $((($(date +%s%N) - start) / 1000000)) ms"
in_front && fail "the app opened"
sleep 12; plays || fail "it stopped by itself"
shot 2_pressed
if [[ -z ${PRESS:-} ]]; then
  until_true 5 another_cover "" || fail "the widget has no cover"
  until_true 5 coloured || fail "the widget has not the cover's colour"
  first=$(cover)
  adb shell am broadcast -a "$id.widget.next" -n "$id/.widget.HomeWidgetProvider" > /dev/null
  until_true 10 another_cover "$first" || { shot 2_next; fail "the next song has not its cover"; }
  until_true 5 coloured || fail "the next song has not its colour"
  shot 2_next
  echo "covers"
fi
adb shell dumpsys media_session | grep -E "position=" | head -2
adb shell dumpsys activity services "$id" | grep -E "ServiceRecord|isForeground" 
pid=$(adb shell pidof "$id")
adb shell am start -W "$id/.MainActivity" > /dev/null; sleep 8
[[ $(adb shell pidof "$id") == "$pid" ]] || fail "opening it started another"
plays || fail "opening it stopped the song"
shot 3_opened
if [[ -n ${PRESS:-} ]]; then
  adb shell input keyevent HOME; sleep 2
  # shellcheck disable=SC2086
  adb shell input tap $PRESS
else
  adb shell am broadcast -a "$id.widget.pause" -n "$id/.widget.HomeWidgetProvider" > /dev/null
fi
sleep 3; plays && fail "Pause does nothing"
adb logcat -d | grep -E "$pid" | grep -E "flutter|PlayerStart|AndroidRuntime" > "$out/log.txt"
echo "YES"
