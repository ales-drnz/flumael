#!/usr/bin/env bash
#
# Puts Flumael in the current user's menu and gives its window an icon.
#
# Shipped at the root of the Linux bundle (the folder holding `flumael`):
# run it from there, once, and again after moving the folder. On Wayland a
# window carries no icon of its own: the compositor finds it through the
# desktop entry named after the window's app_id, which is what this installs
# into $XDG_DATA_HOME, with the bundle's own icon and its binary's path.
#
# Usage:  ./install.sh [--uninstall]
set -euo pipefail

APP_ID="io.github.ales_drnz.flumael"
BUNDLE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
APPS_DIR="$DATA_HOME/applications"
ICONS_ROOT="$DATA_HOME/icons/hicolor"
ICONS=("512x512/apps/$APP_ID.png" "scalable/apps/$APP_ID.svg" "symbolic/apps/$APP_ID-symbolic.svg")

# Every size of the icon, also those of an earlier version: a menu would take
# an old small one before the new large one.
remove_icons() {
  rm -f "$ICONS_ROOT"/*/apps/"$APP_ID".{png,svg} "$ICONS_ROOT"/*/apps/"$APP_ID"-symbolic.svg
}

# Best effort: a desktop without these tools finds the files all the same.
refresh() {
  if command -v gtk-update-icon-cache >/dev/null; then
    gtk-update-icon-cache -f -t "$ICONS_ROOT" >/dev/null 2>&1 || true
  fi
  if command -v update-desktop-database >/dev/null; then
    update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
  fi
}

if [[ "${1:-}" == "--uninstall" ]]; then
  rm -f "$APPS_DIR/$APP_ID.desktop"
  remove_icons
  refresh
  echo "Flumael removed from the menu."
  exit 0
fi

BIN="$BUNDLE/flumael"
BUNDLE_ICONS="$BUNDLE/share/icons/hicolor"
ENTRY="$BUNDLE/share/applications/$APP_ID.desktop"
for f in "$BIN" "$ENTRY" "${ICONS[@]/#/$BUNDLE_ICONS/}"; do
  [[ -e "$f" ]] || { echo "Missing $f: run this from the Flumael folder." >&2; exit 1; }
done

mkdir -p "$APPS_DIR"
remove_icons
for icon in "${ICONS[@]}"; do
  mkdir -p "$ICONS_ROOT/$(dirname "$icon")"
  cp "$BUNDLE_ICONS/$icon" "$ICONS_ROOT/$icon"
done
# Exec takes a quoted path. Inside quotes the desktop entry spec escapes
# " ` $ and \ with a backslash, and every backslash is then doubled, because
# the value's own string escapes are read first; sed's replacement needs \ &
# and the delimiter escaped once more.
exec_path=$(printf '%s' "$BIN" | sed -e 's/[\\"`$]/\\&/g' -e 's/\\/\\\\/g')
exec_path=$(printf '%s' "$exec_path" | sed -e 's/[\\&|]/\\&/g')
sed "s|^Exec=.*|Exec=\"$exec_path\" %u|" "$ENTRY" > "$APPS_DIR/$APP_ID.desktop"
chmod 644 "$APPS_DIR/$APP_ID.desktop"
refresh
echo "Flumael is in the menu. Close it and open it again to see its icon."
