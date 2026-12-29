#!/usr/bin/env bash
# Renders the README's recordings: animated WebPs with round corners, on a
# clear ground, so they stand on a light page and on a dark one.
#
#   tool/showcase/render.sh [scene...]      every scene, if none is named
#
# A scene is test/showcase/<scene>_scene_test.dart. It plays in a widget test
# that writes one PNG per frame, and ffmpeg encodes them. Two play at a time.
# Needs ffmpeg and ImageMagick.
#
#   OUT=imgs/figures    where they go
#   FPS=20              frames per second
#   QUALITY=85          WebP quality
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root"
out=${OUT:-imgs/figures}
fps=${FPS:-20}
quality=${QUALITY:-85}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"

scenes=("$@")
if (( ${#scenes[@]} == 0 )); then
  for f in test/showcase/*_scene_test.dart; do
    scenes+=("$(basename "$f" _scene_test.dart)")
  done
fi

render() {
  local scene=$1 dir=$work/$1 w=1280 h=800 r=24
  [[ $scene == mobile_* ]] && w=412 h=915 r=32
  mkdir -p "$dir"
  SHOWCASE_OUT="$dir" SHOWCASE_FPS="$fps" SHOWCASE_UPDATE_HZ=10 \
    flutter test --no-pub --run-skipped --tags showcase \
    "test/showcase/${scene}_scene_test.dart" >"$dir/log" 2>&1 ||
    { cat "$dir/log" >&2; return 1; }
  magick -size "$((w * 4))x$((h * 4))" xc:black -fill white \
    -draw "roundrectangle 0,0 $((w * 4 - 1)),$((h * 4 - 1)) $((r * 4)),$((r * 4))" \
    -resize "${w}x${h}!" -colorspace gray "$dir/mask.png"
  local name=${scene//_/-}
  ffmpeg -v error -y -framerate "$fps" -i "$dir/frame_%05d.png" \
    -loop 1 -i "$dir/mask.png" -filter_complex \
    "[0:v]scale=$w:$h:flags=lanczos,format=rgba[a];[1:v]format=gray[b];[a][b]alphamerge=shortest=1,format=yuva420p" \
    -loop 0 -c:v libwebp_anim -quality "$quality" -compression_level 4 \
    "$out/$name.webp"
  echo "$out/$name.webp $(du -h "$out/$name.webp" | cut -f1)"
}

failed=0
pids=()
for scene in "${scenes[@]}"; do
  while (( $(jobs -rp | wc -l) >= 2 )); do sleep 0.2; done
  render "$scene" & pids+=($!)
done
# Each by its own number: one that failed long ago is still heard.
for pid in "${pids[@]}"; do wait "$pid" || failed=1; done
exit "$failed"
