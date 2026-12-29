#!/usr/bin/env bash
# Makes the AppImage of a Linux build: one file that opens as it is.
#
#   tool/appimage.sh <bundle> <x64|arm64> <version> <folder to write in>
#
# It runs on systems no older than the one the bundle was built on: a release
# is built on Ubuntu 22.04, for a glibc of 2.35. GTK is the system's. Beside the
# file goes its .zsync, with which AppImageUpdate and Gear Lever fetch only what
# changed in a later release. Needs curl, patchelf, file and zsync.
set -euo pipefail

bundle=$(cd "$1" && pwd) arch=$2 version=$3
mkdir -p "$4"
out=$(cd "$4" && pwd)
root=$(cd "$(dirname "$0")/.." && pwd)
id=io.github.ales_drnz.flumael

case $arch in
  x64)
    machine=x86_64
    tool_sha=ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0
    runtime_sha=2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d ;;
  arm64)
    machine=aarch64
    tool_sha=f0837e7448a0c1e4e650a93bb3e85802546e60654ef287576f46c71c126a9158
    runtime_sha=00cbdfcf917cc6c0ff6d3347d59e0ca1f7f45a6df1a428a0d6d8a78664d87444 ;;
  *) echo "Unknown architecture: $arch" >&2; exit 1 ;;
esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fetch() { # <address> <sha256> <to>
  curl -fsSL --retry 3 -o "$3" "https://github.com/AppImage/$1"
  echo "$2  $3" | sha256sum --check --quiet
}
fetch "appimagetool/releases/download/1.9.1/appimagetool-$machine.AppImage" \
  "$tool_sha" "$work/appimagetool"
fetch "type2-runtime/releases/download/20251108/runtime-$machine" \
  "$runtime_sha" "$work/runtime"
chmod +x "$work/appimagetool"

# The program looks for data and lib beside itself.
app=$work/Flumael.AppDir
mkdir -p "$app/usr/bin"
cp -a "$bundle/flumael" "$bundle/data" "$bundle/lib" "$app/usr/bin/"
cp -a "$bundle/share" "$app/usr/share"
ln -s usr/bin/flumael "$app/AppRun"
cp "$app/usr/share/applications/$id.desktop" "$app/"
cp "$app/usr/share/icons/hicolor/512x512/apps/$id.png" "$app/"
ln -s "$id.png" "$app/.DirIcon"

# What a desktop may be without: the keyring's library and what it needs.
lib=$app/usr/bin/lib
# Read whole first: awk stops at the first match, and a listing cut short would
# end the script.
known=$(ldconfig -p)
for name in libsecret-1.so.0 libgcrypt.so.20 libgpg-error.so.0 libatomic.so.1; do
  from=$(awk -v n="$name" '$1 == n && /'"${machine/_/-}"'|AArch64/ { print $NF; exit }' <<<"$known")
  [[ -n $from ]] || { echo "Missing on this system: $name" >&2; exit 1; }
  cp -L "$from" "$lib/$name"
  chmod u+w "$lib/$name"
done
find "$lib" -name '*.so*' -type f -print0 | while IFS= read -r -d '' file; do
  patchelf --set-rpath "\$ORIGIN" "$file"
done

name=Flumael-$version-linux-$arch.AppImage
cd "$out"
ARCH=$machine VERSION=$version APPIMAGE_EXTRACT_AND_RUN=1 "$work/appimagetool" \
  --no-appstream --runtime-file "$work/runtime" \
  --updateinformation "gh-releases-zsync|ales-drnz|flumael|latest|Flumael-*-linux-$arch.AppImage.zsync" \
  "$app" "$name"
test -s "$name" -a -s "$name.zsync"
