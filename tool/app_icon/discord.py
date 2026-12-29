#!/usr/bin/env python3
"""Draws what is uploaded to Discord's developer portal, in black and white:

  flumael.png   the application's icon, on the whole square: Discord rounds it
  <key>.png     the badge of each source and of a room (Rich Presence, Art
                Assets), with a glyph inside the circle Discord crops it to
  *_dark.png    the same, shown while the app is in its dark theme

Needs fontTools, rsvg-convert, and Flutter's MaterialIcons font as argument:
  tool/app_icon/discord.py <flutter>/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf
"""

import re
import sys
from pathlib import Path

from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.svgLib.path import parse_path
from fontTools.pens.recordingPen import RecordingPen
from fontTools.ttLib import TTFont

import make

OUT = make.ROOT / "tool/discord-assets"
LOOKS = {"": make.LIGHT, "_dark": make.DARK}
# The glyph's longer side on a 1024 square: well inside the circle.
GLYPH = 520

# Material's folder_rounded and people_rounded, and the services' own signs.
MATERIAL = {"local": 0xF77E, "room": 0xF005E}
SIGNS = ("plex", "jellyfin", "samba")


def badge(recording, flip, look):
    bounds = BoundsPen(None)
    recording.replay(bounds)
    x0, y0, x1, y1 = bounds.bounds
    s = GLYPH / max(x1 - x0, y1 - y0)
    sy = -s if flip else s
    path = SVGPathPen(None)
    recording.replay(
        TransformPen(path, (s, 0, 0, sy, 512 - s * (x0 + x1) / 2, 512 - sy * (y0 + y1) / 2))
    )
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">'
        f'<rect width="1024" height="1024" fill="{look["ground"]}"/>'
        f'<path fill="{look["note"]}" d="{path.getCommands()}"/></svg>'
    )


def main():
    font = TTFont(sys.argv[1])
    glyphs, names = font.getGlyphSet(), font.getBestCmap()
    for key, code in MATERIAL.items():
        pen = RecordingPen()
        glyphs[names[code]].draw(pen)
        for end, look in LOOKS.items():
            make.png(badge(pen, True, look), OUT / f"{key}{end}.png", 1024)
    for key in SIGNS:
        svg = (make.ROOT / f"assets/icons/svg/{key}.svg").read_text()
        pen = RecordingPen()
        for d in re.findall(r'<path d="([^"]+)"', svg):
            parse_path(d, pen)
        for end, look in LOOKS.items():
            make.png(badge(pen, False, look), OUT / f"{key}{end}.png", 1024)
    for end, look in LOOKS.items():
        make.png(
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">'
            f'<rect width="1024" height="1024" fill="{look["ground"]}"/>'
            f"{make.drawing(look, make.SCALE)}</svg>",
            OUT / f"flumael{end}.png",
            1024,
        )


main()
