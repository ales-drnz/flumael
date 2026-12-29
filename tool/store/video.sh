#!/usr/bin/env bash
# Records the stores' videos and the GIFs into tool/store/videos/<language>.
#
#   tool/store/video.sh [en|it]
#
#   MUSIC=song.flac     a sound under the videos, which are silent without it
#   KEEP=folder         keeps the frames there
#   DEVICES=android     only these, of phone android tablet mac windows
#
# The walk through the app is test/showcase/story_test.dart, played once on a
# iPhone, an Android phone, a tablet, a Mac and a PC. Apple takes the app alone,
# at the sizes it lists; Google Play and Microsoft get it under a line of text.
# The folder is not in git: the files are large, and this makes them again.
# Needs ffmpeg and ImageMagick.
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root"
source tool/store/words.sh
out=tool/store/videos
work=${KEEP:-$(mktemp -d)}
[[ -n ${KEEP:-} ]] || trap 'rm -rf "$work"' EXIT
fps=30

calc() { awk "BEGIN { printf \"%.4f\", $1 }"; }

record() { # <language> <device>
  local dir=$work/$1_$2
  mkdir -p "$dir"
  SHOWCASE_LOCALE=$1 SHOWCASE_OUT=$dir \
    flutter test --no-pub --run-skipped --tags showcase --name "^$2 " \
    test/showcase/story_test.dart >"$dir/log" 2>&1 ||
    { cat "$dir/log" >&2; return 1; }
}

# The sound: the music given, faded at both ends at the level Microsoft
# suggests, or silence.
sound() { # <seconds>
  if [[ -n ${MUSIC:-} ]]; then
    printf -- '-i\n%s\n' "$MUSIC"
  else
    printf -- '-f\nlavfi\n-i\nanullsrc=r=48000:cl=stereo\n'
  fi
}
level() { # <seconds>
  [[ -n ${MUSIC:-} ]] || { echo anull; return; }
  echo "loudnorm=I=-16:TP=-1.5,aresample=48000,afade=t=in:d=0.5,afade=t=out:st=$(calc "$1 - 1.5"):d=1.5"
}

yuv='scale=out_color_matrix=bt709:out_range=tv,format=yuv420p'
bt709=(-colorspace bt709 -color_primaries bt709 -color_trc bt709 -color_range tv)

# The app alone, as Apple asks: H.264 High 4.0, 11 Mbps, stereo AAC.
plain() { # <frames> <to>
  local n seconds
  n=$(find "$1" -name 'frame_*.png' | wc -l)
  seconds=$(calc "$n / $fps")
  mapfile -t audio < <(sound)
  ffmpeg -v error -y -framerate $fps -i "$1/frame_%05d.png" "${audio[@]}" \
    -map 0:v -map 1:a -vf "$yuv" -af "$(level "$seconds")" -t "$seconds" \
    -c:v libx264 -preset slow -profile:v high -level 4.0 \
    -b:v 11M -minrate 11M -maxrate 11M -bufsize 11M \
    -x264-params nal-hrd=cbr:filler=1 "${bt709[@]}" \
    -c:a aac -b:a 256k -ar 48000 -ac 2 -movflags +faststart "$2"
}

# The app under the words of each part, which change at the scene's marks.
# <frames> <language> <to> <width> <height> <screen's width> <its height>
# <its top> <its corners> <size of the words> <their middle> <lines> <bitrate>
framed() {
  local dir=$1 lang=$2 to=$3 W=$4 H=$5 w=$6 h=$7 top=$8 r=$9
  local size=${10} middle=${11} lines=${12} rate=${13}
  local n seconds i
  n=$(find "$dir" -name 'frame_*.png' | wc -l)
  seconds=$(calc "$n / $fps")
  magick -size "${w}x$h" xc:black -fill white \
    -draw "roundrectangle 0,0 $((w - 1)),$((h - 1)) $r,$r" \
    -colorspace gray "$dir/mask.png"
  mapfile -t cues <"$dir/cues.txt"
  local inputs=() graph last=base
  graph="[0:v]scale=$w:$h:flags=lanczos,format=rgba[a];"
  graph+="[1:v]format=gray[m];[a][m]alphamerge[app];"
  graph+="[2:v][app]overlay=(W-w)/2:$top:format=gbrp:shortest=1[base];"
  for i in "${!cues[@]}"; do
    local at=${cues[$i]% *} name=${cues[$i]#* } next=$n
    ((i + 1 < ${#cues[@]})) && next=${cues[$((i + 1))]% *}
    magick -background none -fill "$ink" -font "$font" -pointsize "$size" \
      -interline-spacing -6 -gravity center \
      label:"$("$lines" "${lang}_$name")" "$dir/words_$name.png"
    inputs+=(-loop 1 -framerate $fps -i "$dir/words_$name.png")
    local from until
    from=$(calc "$at / $fps") until=$(calc "$next / $fps")
    # The first words are there from the start: it is the frame a shop shows.
    local in="fade=t=in:st=$from:d=0.25:alpha=1,"
    ((i == 0)) && in=
    local away=",fade=t=out:st=$(calc "$until - 0.2"):d=0.2:alpha=1"
    ((i + 1 == ${#cues[@]})) && away=
    graph+="[$((i + 3)):v]format=rgba,${in}null${away}[t$i];"
    graph+="[$last][t$i]overlay=(W-w)/2:$middle-h/2:format=gbrp:"
    graph+="enable='between(t,$from,$until)':shortest=1[v$i];"
    last=v$i
  done
  graph+="[$last]$yuv[v]"
  mapfile -t audio < <(sound)
  ffmpeg -v error -y -framerate $fps -i "$dir/frame_%05d.png" \
    -loop 1 -framerate $fps -i "$dir/mask.png" \
    -f lavfi -i "color=0x${ground#\#}:s=${W}x$H:r=$fps,format=gbrp" \
    "${inputs[@]}" "${audio[@]}" \
    -filter_complex "$graph" -map '[v]' -map "$((${#cues[@]} + 3)):a" \
    -af "$(level "$seconds")" -t "$seconds" \
    -c:v libx264 -preset slow -profile:v high -level 4.2 \
    -b:v "$rate" -minrate "$rate" -maxrate "$rate" -bufsize "$rate" \
    -x264-params nal-hrd=cbr:filler=1 \
    -bf 2 -g $((fps / 2)) -flags +cgop -sc_threshold 0 "${bt709[@]}" \
    -c:a aac -b:a 384k -ar 48000 -ac 2 \
    -use_editlist 0 -movflags +faststart "$to"
}

# A GIF for a page or a post, which has its own palette.
gif() { # <video> <width> <to>
  ffmpeg -v error -y -i "$1" -filter_complex \
    "fps=12.5,scale=$2:-2:flags=lanczos,split[a][b];[a]palettegen=max_colors=256:stats_mode=full[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" \
    -loop 0 "$3"
}

make() { # <language> <device>
  local dir=$work/$1_$2 to=$out/$1
  record "$1" "$2"
  mkdir -p "$to"/{app-store,google-play,microsoft-store,gif}
  case $2 in
    phone)
      plain "$dir" "$to/app-store/iphone.mp4" ;;
    android)
      framed "$dir" "$1" "$to/google-play/phone.mp4" \
        1080 1920 724 1568 290 50 84 154 two_lines 16M
      gif "$to/google-play/phone.mp4" 432 "$to/gif/phone.gif" ;;
    tablet)
      plain "$dir" "$to/app-store/ipad.mp4"
      gif "$to/app-store/ipad.mp4" 800 "$to/gif/tablet.gif" ;;
    mac) plain "$dir" "$to/app-store/mac.mp4" ;;
    windows)
      framed "$dir" "$1" "$to/microsoft-store/window.mp4" \
        1920 1080 1600 900 140 24 64 74 one_line 50M
      # The picture that stands for the video: the colour has taken the app.
      local at
      at=$(sed -n 's/^\([0-9]*\) 3$/\1/p' "$dir/cues.txt")
      ffmpeg -v error -y -i "$to/microsoft-store/window.mp4" -vf \
        "select=eq(n\,$((at - 20)))" -frames:v 1 \
        "$to/microsoft-store/window_thumbnail.png"
      gif "$to/microsoft-store/window.mp4" 960 "$to/gif/desktop.gif" ;;
  esac
  [[ -n ${KEEP:-} ]] || rm -rf "$dir"
}

langs=("${@:-en}")
(( $# == 0 )) && langs=(en it)
failed=0
# Four at a time: each writes a gigabyte of frames at most.
for lang in "${langs[@]}"; do
  for device in ${DEVICES:-phone android tablet mac windows}; do
    while (( $(jobs -rp | wc -l) >= 4 )); do wait -n || failed=1; done
    make "$lang" "$device" &
  done
done
while (( $(jobs -rp | wc -l) > 0 )); do wait -n || failed=1; done
(( failed == 0 )) && find "$out" -type f -printf '%s %P\n' | sort -k2
exit "$failed"
