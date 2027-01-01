#!/usr/bin/env bash
# Renders the stores' pictures into tool/store/images/<language>/<store>.
#
#   tool/store/render.sh [en|it]
#   STORES=google-play   only these, of google-play app-store desktop
#
# The screens come from test/showcase/store_test.dart, at the sizes of
# test/showcase/store_devices.dart. No picture shows a device, as Google
# advises: a phone's is the app under a line of text on a light ground, the
# others are left as they are. Needs ImageMagick and rsvg-convert.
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
  for store in ${STORES:-google-play app-store desktop}; do
    shoot "$lang" store_test.dart "^$store" "$lang-$store" & pids+=($!)
  done
done
shoot art store_art_test.dart '.' art & pids+=($!)
for pid in "${pids[@]}"; do wait "$pid"; done

# The app alone, from the words down to the lower edge of the picture: only its
# upper corners are round.
sheet() { # <picture> <its width> <its height> <its corners> <to>
  magick "$1" -alpha off \
    \( -size "$2x$3" xc:black -fill white \
      -draw "roundrectangle 0,0 $(($2 - 1)),$(($3 + $4)) $4,$4" \) \
    -alpha off -compose CopyOpacity -composite "$5"
}

# <the app> <words> <to> <width> <height> <the app's top>
# [<size of the words> <their top>]
on_ground() {
  local text=() size=${7:-168} y ink_box line
  # Each line stands on its own baseline, a fixed step below the one before:
  # left to itself, ImageMagick lays a line by its highest letter.
  y=$(( ${8:-136} + size * 72 / 100 ))
  while IFS= read -r line; do
    ink_box=$(magick -size "$4x$((size * 2))" xc:white -fill black -font "$font" \
      -pointsize "$size" -annotate "+$size+$size" "$line" -format '%@' info:)
    local wide=${ink_box%%x*} left=${ink_box#*+}
    left=${left%%+*}
    text+=(-annotate "+$(( ($4 - wide) / 2 - left + size ))+$y" "$line")
    y=$(( y + size * 9 / 8 ))
  done <<<"$2"
  magick -size "$4x$5" xc:"$ground" -fill "$ink" -font "$font" \
    -pointsize "$size" "${text[@]}" \
    "$1" \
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
        sheet "$png" 1792 3264 144 "$png.sheet.png"
        on_ground "$png.sheet.png" "$(two_lines "${lang}_$n")" "$to" 2160 3840 576 ;;
      app-store_iphone_[0-9])
        sheet "$png" 1100 2470 88 "$png.sheet.png"
        on_ground "$png.sheet.png" "$(two_lines "${lang}_$n")" "$to" \
          1320 2868 398 112 108
        # The size App Store Connect has a place of its own for.
        mkdir -p "$out/$lang/$store/iphone-medio"
        magick "$to" -resize '1206x2622!' -strip \
          "$out/$lang/$store/iphone-medio/${name#*_}.png" ;;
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
# Play asks for its icon in 32 bits, with an alpha channel that is opaque.
for spec in google-play_icon:512:PNG32 microsoft-store_tile:300:PNG24; do
  IFS=: read -r name size format <<<"$spec"
  rsvg-convert -w "$size" -h "$size" tool/app_icon/flumael.svg |
    magick - -background white -alpha remove -strip "$format:$out/all/$name.png"
done
# Microsoft's poster and box art: the icon is one of the covers of the wall, the
# one in the middle.
ground='#E9E9EB'
poster() { # name, width, height, then the covers
  local name=$1 w=$2 h=$3 gap=48 col row n=0 picture side corner args=()
  shift 3
  side=$(((w - gap * 2) / 2))
  corner=$((side / 8))
  tile() { # picture, x, y
    args+=('(' "$1" -resize "${side}x$side" '(' -size "${side}x$side" xc:black
      -fill white -draw "roundrectangle 0,0,$((side - 1)),$((side - 1)),$corner,$corner" ')'
      -alpha off -compose CopyOpacity -composite ')' -compose over
      -geometry "$(printf '%+d%+d' "$2" "$3")" -composite)
  }
  for col in -1 0 1; do
    for row in -2 -1 0 1 2; do
      if ((col == 0 && row == 0)); then
        picture=$work/icon.png
      else
        picture=test/showcase/covers/album_${@:n++ % $# + 1:1}.webp
      fi
      tile "$picture" $(((w - side) / 2 + col * (side + gap))) \
        $(((h - side) / 2 + row * (side + gap) + (col ? (side + gap) / 2 : 0)))
    done
  done
  magick -size "${w}x$h" "xc:$ground" "${args[@]}" -alpha off -depth 8 -strip "$out/all/$name.png"
}
rsvg-convert -w 1032 -h 1032 tool/app_icon/flumael.svg |
  magick - -background white -alpha remove -alpha off "$work/icon.png"
poster microsoft-store_poster 1440 2160 00 03 04 08 01 05 09 02 06 10 07 11
poster microsoft-store_box 2160 2160 03 01 10 08 00 05 02 07 04 09 06 11
find "$out" -name '*.png' | wc -l
