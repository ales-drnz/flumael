#!/usr/bin/env bash
# Renders the stores' pictures into tool/store/images/<language>/<store>.
#
#   tool/store/render.sh [en|it]
#
# The screens come from test/showcase/store_test.dart, at the sizes of
# test/showcase/store_devices.dart. A Pixel is Google's own picture of it, with
# the app at its real pixels; a phone stands under a line of text on a light
# ground, and an iPhone and an iPad in Apple's frames. The others are left as
# they are. Needs ImageMagick, curl and rsvg-convert, and 7z the first time.
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root"
source tool/store/words.sh
out=tool/store/images
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

shoot() { # <language> <file of test/showcase> <names, a pattern> <log>
  mkdir -p "$work/$1"
  SHOWCASE_LOCALE=$1 SHOWCASE_OUT=$work/$1 \
    flutter test --no-pub --run-skipped --tags showcase --name "$3" \
    "test/showcase/$2" >"$work/$4.log" 2>&1 ||
    { cat "$work/$4.log" >&2; return 1; }
}

# Three parts a language, each a process of its own.
langs=("${@:-en}")
(( $# == 0 )) && langs=(en it)
pids=()
for lang in "${langs[@]}"; do
  shoot "$lang" store_test.dart '^google-play' "$lang-play" & pids+=($!)
  shoot "$lang" store_test.dart '^app-store' "$lang-apple" & pids+=($!)
  shoot "$lang" store_test.dart '^desktop' "$lang-desk" & pids+=($!)
done
shoot art store_art_test.dart '.' art & pids+=($!)
for pid in "${pids[@]}"; do wait "$pid"; done

# Google's own pictures of a device, from Android's sources: fetched once, and
# used only as they were when they were measured.
frames=${XDG_CACHE_HOME:-$HOME/.cache}/flumael-store-frames
google_frame() { # <device> <file> <sha256>
  local to=$frames/$1/$2
  mkdir -p "$frames/$1"
  [[ -s $to ]] || curl -fsSL "https://android.googlesource.com/platform/tools/adt/idea/+/refs/heads/mirror-goog-studio-main/artwork/resources/device-art-resources/$1/$2?format=TEXT" |
    base64 -d >"$to"
  echo "$3  $to" | sha256sum --check --quiet
}
google_frame pixel_10_pro_xl back.webp \
  fc48dbc8140a5fff31bd5b0106858286d239a9d7e0f429b316678e733a7d224c
google_frame pixel_10_pro_xl mask.webp \
  b13940dc9f6f1b4c4f7690f7aaf278cf289f034bf2be8f5c05f308c5c5a296e4
google_frame pixel_tablet back.webp \
  d692ee75a15ce7222738f4ce0729f5d4035a167ba574fac3c618e40981f6e057
google_frame pixel_tablet mask.webp \
  c27107c4d52f5eb0b55dd3bc0e376fa5d22d5ab698a796ee32e316180a6124dd

# The app in a device of Google's, at the device's own pixels: nothing is
# resized. The status bar is the system's, from tool/store/system; the handle
# of the gestures is drawn where Android has it.
# <picture> <device> <screen's width> <its height> <its left in the frame>
# <its top> <its corners, 0 for a hole> <handle's width> <its height>
# <its top> <to>
in_device() {
  local ink handle grey
  ink=$(cat "${1%.png}.ink")
  grey=$(magick "$1" -crop "$8x$9+$((($3 - $8) / 2))+${10}" +repage -alpha off \
    -colorspace gray -format '%[fx:mean]' info:)
  handle=$(awk "BEGIN { print ($grey > 0.5) ? \"#646366\" : \"#EEEEEF\" }")
  local mask=()
  [[ -f $frames/$2/mask.webp ]] && mask=("$frames/$2/mask.webp" -geometry "+$5+$6" -composite)
  # With a radius of none ImageMagick draws no rounded rectangle at all.
  local shape="rectangle 0,0 $(($3 - 1)),$(($4 - 1))"
  (( $7 == 0 )) || shape="round$shape $7,$7"
  local size
  size=$(magick identify -format '%wx%h' "$frames/$2/back.webp")
  magick "$1" -crop "$3x$4+0+0" +repage -alpha off \
    \( "tool/store/system/$2.png" -fill "$ink" -colorize 100 \) \
    -gravity northwest -geometry +0+0 -composite \
    -fill "$handle" -draw "roundrectangle $((($3 - $8) / 2)),${10} $((($3 + $8) / 2 - 1)),$((${10} + $9 - 1)) $(($9 / 2)),$(($9 / 2))" \
    \( -size "$3x$4" xc:black -fill white \
      -draw "$shape" \) \
    -alpha off -compose CopyOpacity -composite "$1.in.png"
  # A picture with a hole for the screen lies over it, one without under it.
  local back=("$frames/$2/back.webp" -geometry +0+0 -composite)
  local app=("$1.in.png" -geometry "+$5+$6" -composite)
  if (( $7 == 0 )); then
    magick -size "$size" xc:none -gravity northwest \
      "${app[@]}" "${mask[@]}" "${back[@]}" -strip "${11}"
  else
    magick -size "$size" xc:none -gravity northwest \
      "${back[@]}" "${app[@]}" "${mask[@]}" -strip "${11}"
  fi
}

# Apple's frames may be used only by who accepts its terms, never in a picture
# of another maker's device, and never in this repository. They are fetched
# once, with APPLE_TERMS=accepted; without them the App Store's pictures of the
# iPhone and of the iPad stay as they are.
apple=$frames/apple
apple_frame() { # <name> <the file at Apple's> <the picture in it>
  [[ -s $apple/$1.png ]] && return
  [[ ${APPLE_TERMS:-} == accepted ]] || return 0
  mkdir -p "$apple"
  curl -fsSL -o "$work/$1.dmg" \
    "https://devimages-cdn.apple.com/design/resources/download/$2"
  7z e -y -o"$work/$1" "$work/$1.dmg" "*/$3" >/dev/null
  mv "$work/$1/$3" "$apple/$1.png"
}
apple_frame iphone_18_pro Bezel-iPhone-18.dmg \
  'iPhone 18 Pro - Silver - Portrait.png'
apple_frame ipad_pro_13 'Bezel-iPad-Pro-(M5).dmg' \
  'iPad Pro (M5) 13" - Silver - Landscape.png'

# The app with the system's own marks over it: <device>_status.png and
# <device>_home.png beside the frame, exported from Apple's kit. They are white
# there, and take the ink the app asks for; the line at the foot goes by what is
# under it. An iPad's bar is narrower in the kit, so its two ends are laid apart,
# without the name of an app; its day is in English, so in Italian only the time
# is kept.
# <picture> <device> <language> <to>
with_system() {
  local bar=$apple/$2_status.png home=$apple/$2_home.png ends=() ink line=white
  [[ -s $bar && -s $home ]] || { cp "$1" "$4"; return; }
  ink=$(cat "${1%.png}.ink")
  local mark=(-background black -alpha remove -alpha copy -fill "$ink" -colorize 100)
  if [[ $2 == ipad* ]]; then
    local lead=300
    [[ $3 == it ]] && lead=91
    ends=(\( "$bar" -crop "${lead}x64+0+0" +repage "${mark[@]}" \)
      -gravity northwest -geometry +0+0 -composite
      \( "$bar" -gravity northeast -crop 300x64+0+0 +repage "${mark[@]}" \)
      -gravity northeast -geometry +0+0 -composite)
  else
    ends=(\( "$bar" "${mark[@]}" \) -gravity northwest -geometry +0+0 -composite)
  fi
  (( $(magick "$1" -gravity south -crop "$(magick identify -format '%wx%h' "$home")+0+0" \
    +repage -alpha off -colorspace gray -format '%[fx:mean>0.5?1:0]' info:) )) && line=black
  magick "$1" "${ends[@]}" \( "$home" -fill "$line" -colorize 100 \) \
    -gravity south -geometry +0+0 -composite -depth 8 "$4"
}

# The app under a frame of Apple's, which is not changed: it shows through the
# frame's own hole.
# <picture> <device> <screen's left in the frame> <its top> <to>
in_apple() {
  local size
  size=$(magick identify -format '%wx%h' "$apple/$2.png")
  with_system "$1" "$2" "$lang" "$1.system.png"
  # The hole, a little wider so that it ends under the frame's edge.
  magick "$apple/$2.png" -alpha extract -threshold 0 -fill gray50 \
    -draw "color %[fx:w/2],%[fx:h/2] floodfill" -fill black +opaque gray50 \
    -fill white -opaque gray50 -morphology Dilate Disk:2 "$1.hole.png"
  magick -size "$size" xc:none -gravity northwest \
    "$1.system.png" -geometry "+$3+$4" -composite \
    "$1.hole.png" -geometry +0+0 -alpha off -compose CopyOpacity -composite \
    "$apple/$2.png" -compose over -composite -strip "$5"
}

# <device's picture> <words, or nothing> <to> <width> <height> <its top>
# [<size of the words> <their top> <the device's height>]
on_ground() {
  local text=() size=${7:-168} y ink_box line
  # Each line stands on its own baseline, a fixed step below the one before:
  # left to itself, ImageMagick lays a line by its highest letter.
  y=$(( ${8:-136} + size * 72 / 100 ))
  while [[ -n $2 ]] && IFS= read -r line; do
    ink_box=$(magick -size "$4x$((size * 2))" xc:white -fill black -font "$font" \
      -pointsize "$size" -annotate "+$size+$size" "$line" -format '%@' info:)
    local wide=${ink_box%%x*} left=${ink_box#*+}
    left=${left%%+*}
    text+=(-annotate "+$(( ($4 - wide) / 2 - left + size ))+$y" "$line")
    y=$(( y + size * 9 / 8 ))
  done <<<"$2"
  magick -size "$4x$5" xc:"$ground" -fill "$ink" -font "$font" \
    -pointsize "$size" "${text[@]}" \
    \( "$1" -resize "${9:+x}${9:-100%}" \) \
    -gravity north -geometry "+0+$6" -composite \
    -alpha off -depth 8 -strip "$3"
}

finish() {
  local lang=$1 png name store n
  for png in "$work/$lang"/*_*.png; do
    name=$(basename "$png" .png) store=${png##*/} store=${store%%_*}
    n=${name##*_}
    mkdir -p "$out/$lang/$store"
    local to=$out/$lang/$store/${name#*_}.png
    case $name in
      google-play_phone_*)
        in_device "$png" pixel_10_pro_xl 1344 2992 60 55 108 324 12 2950 "$png.device.png"
        on_ground "$png.device.png" "$(two_lines "${lang}_$n")" "$to" 2160 3840 609 ;;
      google-play_tablet-10_*)
        in_device "$png" pixel_tablet 2560 1600 119 117 0 440 8 1564 "$png.device.png"
        on_ground "$png.device.png" '' "$to" 3840 2160 161 ;;
      app-store_iphone_*)
        [[ -s $apple/iphone_18_pro.png ]] || continue
        in_apple "$png" iphone_18_pro 72 69 "$png.device.png"
        on_ground "$png.device.png" "$(two_lines "${lang}_$n")" "$to" \
          1320 2868 478 108 112 2290 ;;
      app-store_ipad_*)
        [[ -s $apple/ipad_pro_13.png ]] || continue
        in_apple "$png" ipad_pro_13 124 118 "$png.device.png"
        on_ground "$png.device.png" '' "$to" 2752 2064 112 0 0 1840 ;;
      *) magick "$png" -alpha off -strip "$to" ;;
    esac
  done
}
pids=()
for lang in "${langs[@]}"; do finish "$lang" & pids+=($!); done
for pid in "${pids[@]}"; do wait "$pid"; done

mkdir -p "$out/all"
for png in "$work"/art/*.png; do
  magick "$png" -alpha off -strip "$out/all/$(basename "$png")"
done
for spec in google-play_icon:512 microsoft-store_tile:300; do
  size=${spec#*:}
  rsvg-convert -w "$size" -h "$size" tool/app_icon/flumael.svg |
    magick - -background white -alpha remove -alpha off -strip \
      "$out/all/${spec%:*}.png"
done
find "$out" -name '*.png' | wc -l
