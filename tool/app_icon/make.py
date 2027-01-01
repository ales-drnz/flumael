#!/usr/bin/env python3
"""Writes Flumael's icon for every platform from the one drawing below.

A note over a ring that stops short of it. Light, the one shown where nothing
says otherwise: a dark note on white. Dark: a white note on slate. On iOS and
macOS both grounds are the system's own. The icon is a circle, but on iOS and
macOS, which cut a square themselves, and on Android, where the launcher picks
the shape and the icon is the light one: a launcher keeps the look the phone
had on the day of the install. Its themed icons do follow the phone's colours,
light and dark, from a layer of their own.
Nothing else in the repo holds a copy to edit: change the paths or the
colours here and run

    python3 tool/app_icon/make.py        (needs rsvg-convert and ImageMagick)

  ios, macos  AppIcon.icon (Icon Composer: both looks in one bundle), and the
              widget's own in FlumaelWidget/Samples.xcassets
  android     vector launcher icon, splash, the widget's icon and the
              notifications' glyphs; splash and widget take their colours from the system's theme
  windows     app_icon.ico, app_icon_dark.ico (the runner picks one), the
              notifications' icon, and in store_dark/ what the Store's package
              shows on a dark taskbar (.github/workflows/build.yml)
  linux       the menu's icon, whole and in one colour, and the header bar's two
  app         lib/shared/widgets/icons/flumael_logo_paths.dart
  here        flumael.svg, flumael-dark.svg, flumael.png

What goes to Discord's portal is drawn by discord.py.
"""

import json
import math
import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent

# Three shapes on a 1024 grid that run under each other, all drawn the same way
# round, so that together they fill as one.
HEAD = "M226 806C217 786 212 764 212 741C212 660 278 594 359 594C375 594 391 596 405 601L440 640L430 800L300 830Z"
STEM = "M226 806C340 803 402 730 404 631C408 500 406 378 450 304C479 255 527 232 572 212C668 168 803 98 849 152L800 180C690 200 560 300 525 420C521 460 519 500 519 540C519 640 521 710 503 775C484 842 426 889 359 889C300 889 249 855 226 806Z"
FLAG = "M519 540C510 401 541 276 638 201C704 149 814 114 849 152C886 197 836 329 760 357C722 371 702 361 642 379C609 389 588 401 573 415C537 447 519 492 519 540Z"
NOTE = HEAD + STEM + FLAG
# The middle of the drawing, and the ring's.
CX, CY = 541, 514.5
# The drawing's size on the icon.
SCALE = 0.9
# On the icon the ring is 307 to its middle and 52 wide. The note keeps 30
# clear around it.
RING_IN, RING_OUT, GAP = 281 / SCALE, 333 / SCALE, 30 / SCALE


def outlines(d):
    """The path's closed shapes as points."""
    shapes = []
    for op, args in re.findall(r"([MCLZ])([^MCLZ]*)", d):
        n = [float(v) for v in args.split()]
        if op == "M":
            shapes.append([(n[0], n[1])])
        elif op == "L":
            shapes[-1].append((n[0], n[1]))
        for i in range(0, len(n) if op == "C" else 0, 6):
            p = [shapes[-1][-1], *zip(n[i : i + 6 : 2], n[i + 1 : i + 6 : 2])]
            for k in range(1, 25):
                t = k / 24
                w = ((1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t**3)
                shapes[-1].append(
                    tuple(sum(a * q[c] for a, q in zip(w, p)) for c in (0, 1))
                )
    return shapes


def silhouette():
    """The note as one outline: what is cut out of a shape cannot be three that
    overlap, or it comes back where they do."""
    shapes = outlines(NOTE)

    def within(shape, x, y):
        inside = False
        for (x1, y1), (x2, y2) in zip(shape, shape[1:] + shape[:1]):
            if (y1 > y) != (y2 > y) and x < x1 + (y - y1) * (x2 - x1) / (y2 - y1):
                inside = not inside
        return inside

    pieces = []
    for shape in shapes:
        others = [o for o in shapes if o is not shape]
        for (x1, y1), (x2, y2) in zip(shape, shape[1:] + shape[:1]):
            dx, dy = x2 - x1, y2 - y1
            cuts = {0.0, 1.0}
            for other in others:
                for (x3, y3), (x4, y4) in zip(other, other[1:] + other[:1]):
                    ex, ey = x4 - x3, y4 - y3
                    d = dx * ey - dy * ex
                    if d:
                        t = ((x3 - x1) * ey - (y3 - y1) * ex) / d
                        u = ((x3 - x1) * dy - (y3 - y1) * dx) / d
                        if 0 < t < 1 and 0 <= u <= 1:
                            cuts.add(t)
            cuts = sorted(cuts)
            for a, b in zip(cuts, cuts[1:]):
                m = (a + b) / 2
                if not any(within(o, x1 + m * dx, y1 + m * dy) for o in others):
                    pieces.append(((x1 + a * dx, y1 + a * dy), (x1 + b * dx, y1 + b * dy)))
    loops = []
    while pieces:
        loop = list(pieces.pop(0))
        while pieces:
            near = min(pieces, key=lambda p: math.dist(p[0], loop[-1]))
            if math.dist(near[0], loop[-1]) > min(1, math.dist(loop[0], loop[-1])):
                break
            pieces.remove(near)
            loop.append(near[1])
        loops.append(loop)

    def area(loop):
        return abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(loop, loop[1:] + loop[:1]))) / 2

    whole = max(loops, key=area)
    assert sum(area(o) for o in loops) < area(whole) * 1.01, "the note is not in one piece"
    return "M" + "L".join(f"{x:.1f} {y:.1f}" for x, y in whole) + "Z"


def ring():
    """The ring as real shapes, cut where the note passes: no platform has to
    paint the ground over it, which a one-colour icon could not."""
    shapes = outlines(NOTE)

    def clear(r, a):
        x, y = CX + r * math.cos(a), CY + r * math.sin(a)
        for shape in shapes:
            inside = False
            for (x1, y1), (x2, y2) in zip(shape, shape[1:] + shape[:1]):
                dx, dy = x2 - x1, y2 - y1
                if dx or dy:
                    t = ((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy)
                    t = min(1, max(0, t))
                    if math.hypot(x - x1 - t * dx, y - y1 - t * dy) < GAP:
                        return False
                if (y1 > y) != (y2 > y) and x < x1 + (y - y1) * dx / dy:
                    inside = not inside
            if inside:
                return False
        return True

    def spans(r):
        """The clear angles at [r], as (from, to)."""
        steps = 360
        at = [i * math.tau / steps for i in range(steps + 1)]
        free = [clear(r, a) for a in at]
        starts, ends = [], []
        for i in range(steps):
            if free[i] == free[i + 1]:
                continue
            lo, hi = at[i], at[i + 1]
            for _ in range(20):
                mid = (lo + hi) / 2
                lo, hi = (mid, hi) if clear(r, mid) == free[i] else (lo, mid)
            (ends if free[i] else starts).append(lo)
        if ends[0] < starts[0]:
            ends = ends[1:] + [ends[0] + math.tau]
        return list(zip(starts, ends))

    def point(r, a):
        return f"{CX + r * math.cos(a):.1f} {CY + r * math.sin(a):.1f}"

    def arc(r, a, b):
        n = math.ceil(abs(b - a) / (math.pi / 4))
        step = (b - a) / n
        k = 4 / 3 * math.tan(step / 4)
        out = ""
        for i in range(n):
            p, q = a + i * step, a + (i + 1) * step
            c1 = (CX + r * (math.cos(p) - k * math.sin(p)), CY + r * (math.sin(p) + k * math.cos(p)))
            c2 = (CX + r * (math.cos(q) + k * math.sin(q)), CY + r * (math.sin(q) - k * math.cos(q)))
            out += f"C{c1[0]:.1f} {c1[1]:.1f} {c2[0]:.1f} {c2[1]:.1f} {point(r, q)}"
        return out

    radii = [RING_IN + (RING_OUT - RING_IN) * i / 8 for i in range(9)]
    cuts = [spans(r) for r in radii]
    assert {len(c) for c in cuts} == {2}, "the note does not cut the ring in two"
    path = ""
    for piece in range(2):
        a = [c[piece][0] for c in cuts]
        b = [c[piece][1] for c in cuts]
        path += f"M{point(RING_OUT, a[-1])}{arc(RING_OUT, a[-1], b[-1])}"
        path += "".join(f"L{point(r, t)}" for r, t in zip(radii[-2::-1], b[-2::-1]))
        path += arc(RING_IN, b[0], a[0])
        path += "".join(f"L{point(r, t)}" for r, t in zip(radii[1:-1], a[1:-1])) + "Z"
    return path


RING = ring()

LIGHT = {"ground": "#FFFFFF", "note": "#24282D", "ring": "#BFBFBF"}
DARK = {"ground": "#24282D", "note": "#FFFFFF", "ring": "#BFBFBF"}

NOTICE = "Written by tool/app_icon/make.py: change it there."


def write(path, text):
    path = ROOT / path
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def drawing(look, scale):
    """The ring and the note in the middle of a 1024 square."""
    move = f"translate({512 - CX * scale:.3f} {512 - CY * scale:.3f}) scale({scale:.5f})"
    return (
        f'<g transform="{move}">'
        f'<path fill="{look["ring"]}" d="{RING}"/>'
        f'<path fill="{look["note"]}" d="{NOTE}"/></g>'
    )


def disc(look, margin=0, edge=""):
    """The icon wherever the system does not cut it to a shape of its own: a
    plain circle. [edge] is drawn over the ground, under the note."""
    r = 512 - margin
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">'
        f'<circle cx="512" cy="512" r="{r}" fill="{look["ground"]}"/>{edge}'
        f"{drawing(look, SCALE * r / 512)}</svg>\n"
    )


def png(svg, out, size):
    subprocess.run(
        ["rsvg-convert", "-w", str(size), "-h", str(size), "-o", str(out)],
        input=svg.encode(),
        check=True,
    )


def ico(svg, out):
    with tempfile.TemporaryDirectory() as d:
        files = []
        for size in (16, 20, 24, 32, 40, 48, 64, 128, 256):
            files.append(f"{d}/{size}.png")
            png(svg, files[-1], size)
        subprocess.run(["magick", *files, str(ROOT / out)], check=True)


def apple():
    def fill(light, dark):
        def solid(hexa):
            if not hexa.startswith("#"):
                return hexa
            r, g, b = (int(hexa[i : i + 2], 16) / 255 for i in (1, 3, 5))
            return {"solid": f"srgb:{r:.5f},{g:.5f},{b:.5f},1.00000"}

        return [
            {"value": solid(light)},
            {"appearance": "dark", "value": solid(dark)},
        ]

    # Top layer first.
    layers = [("note", NOTE), ("ring", RING)]
    icon = {
        # Icon Composer's names for Apple's grounds: colours of ours stood out
        # among the other icons.
        "fill-specializations": fill("system-light", "system-dark"),
        "groups": [
            {
                "layers": [
                    {
                        "fill-specializations": fill(LIGHT[name], DARK[name]),
                        "glass": True,
                        "image-name": f"{name}.svg",
                        "name": name,
                    }
                    for name, _ in layers
                ],
                "name": "Icon",
                # Light on the edges and a soft shadow, but nothing shows
                # through: the note stays sharp.
                "shadow": {"kind": "neutral", "opacity": 0.5},
                "specular": True,
                "translucency": {"enabled": False, "value": 0.5},
            }
        ],
        "supported-platforms": {"squares": "shared"},
    }
    # The system rounds the corners itself.
    s = SCALE
    move = f"translate({512 - CX * s:.3f} {512 - CY * s:.3f}) scale({s})"
    for platform in ("ios", "macos"):
        base = f"{platform}/Runner/AppIcon.icon"
        write(f"{base}/icon.json", json.dumps(icon, indent=2) + "\n")
        for name, path in layers:
            write(
                f"{base}/Assets/{name}.svg",
                '<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">'
                f'<path transform="{move}" d="{path}"/></svg>\n',
            )


def apple_widget():
    """The icon in the widget's own words, where the system draws none."""
    folder = "ios/FlumaelWidget/Samples.xcassets/app_icon.imageset"
    line = '<circle cx="512" cy="512" r="504" fill="none" stroke="#E3E3E3" stroke-width="16"/>'
    write(f"{folder}/light.svg", disc(LIGHT, edge=line))
    write(f"{folder}/dark.svg", disc(DARK))
    dark = {"appearances": [{"appearance": "luminosity", "value": "dark"}]}
    contents = {
        "images": [
            {"filename": "light.svg", "idiom": "universal"},
            {**dark, "filename": "dark.svg", "idiom": "universal"},
        ],
        "info": {"author": "xcode", "version": 1},
        "properties": {"preserves-vector-representation": True},
    }
    write(f"{folder}/Contents.json", json.dumps(contents, indent=2) + "\n")


def android():
    res = "android/app/src/main/res"
    head = f'<?xml version="1.0" encoding="utf-8"?>\n<!-- {NOTICE} -->\n'

    def vector(dp, scale, *shapes):
        """The shapes on a [dp] square, [scale] of the 1024 grid."""
        s = dp / 1024 * scale
        paths = "".join(
            f'        <path android:fillColor="{c}" android:pathData="{p}" />\n'
            for p, c in shapes
        )
        return (
            head
            + '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
            f'    android:width="{dp}dp"\n    android:height="{dp}dp"\n'
            f'    android:viewportWidth="{dp}"\n    android:viewportHeight="{dp}">\n'
            f'    <group\n        android:scaleX="{s:.6f}"\n        android:scaleY="{s:.6f}"\n'
            f'        android:translateX="{dp / 2 - CX * s:.4f}"\n'
            f'        android:translateY="{dp / 2 - CY * s:.4f}">\n'
            f"{paths}    </group>\n</vector>\n"
        )

    both = ((RING, "@color/icon_ring"), (NOTE, "@color/icon_note"))
    light = ((RING, LIGHT["ring"]), (NOTE, LIGHT["note"]))
    # 108 dp, of which a launcher's mask shows the middle 72.
    write(f"{res}/drawable/ic_launcher_foreground.xml", vector(108, SCALE * 72 / 108, *light))
    # Android 13's themed icons take only the opacity, and the colours from the
    # wallpaper and the theme, dark too: a ring as solid as the note would weigh
    # as much as it does.
    write(
        f"{res}/drawable/ic_launcher_monochrome.xml",
        vector(108, SCALE * 72 / 108, (RING, "#73000000"), (NOTE, "#FF000000")),
    )
    # The splash masks its 288 dp icon to a 192 dp circle.
    write(f"{res}/drawable/splash_note.xml", vector(288, SCALE * 192 / 288, *both))
    # From Android 12 the system draws a still icon small and enlarges it, soft at
    # the edges. One that says it moves is drawn at its size: this one has nothing
    # to move.
    write(
        f"{res}/drawable/splash_icon.xml",
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<!-- Written by tool/app_icon/make.py: change it there. -->\n"
        '<animated-vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    android:drawable="@drawable/splash_note" />\n',
    )
    # Drawn by the system as a silhouette, in its own colour: at that size the
    # note alone.
    write(f"{res}/drawable/ic_stat_flumael.xml", vector(24, 1.24, (NOTE, "#FFFFFFFF")))
    # The system's player shows this one larger, in one colour of its own: the
    # icon whole, the note cut out of the circle and the ring lighter than it.
    r = 512 / SCALE
    circle = (
        f"M{CX - r:.1f} {CY}A{r:.1f} {r:.1f} 0 1 1 {CX + r:.1f} {CY}"
        f"A{r:.1f} {r:.1f} 0 1 1 {CX - r:.1f} {CY}Z"
    )
    cut = (circle + silhouette() + RING, "#FFFFFFFF")
    whole = vector(24, SCALE * 22 / 24, cut, (RING, "#99FFFFFF"))
    write(
        f"{res}/drawable/ic_stat_playback.xml",
        whole.replace('android:pathData="' + circle, 'android:fillType="evenOdd" android:pathData="' + circle),
    )
    # The widget's: in its own colours, the theme's, with an edge for a ground as
    # white as it.
    edge = 512 / SCALE - 9
    line = (
        f"M{CX - edge:.1f} {CY}A{edge:.1f} {edge:.1f} 0 1 0 {CX + edge:.1f} {CY}"
        f"A{edge:.1f} {edge:.1f} 0 1 0 {CX - edge:.1f} {CY}Z"
    )
    write(
        f"{res}/drawable/home_widget_icon.xml",
        vector(24, SCALE, (circle, "@color/icon_edge"), (line, "@color/icon_ground"), *both),
    )
    # The playback's notification is Media3's: it takes its icon by this name,
    # and would show a play button of its own.
    write(
        f"{res}/values/notification_icon.xml",
        head
        + "<resources>\n"
        '    <drawable name="media3_notification_small_icon">@drawable/ic_stat_playback</drawable>\n'
        "</resources>\n",
    )
    write(
        f"{res}/mipmap-anydpi-v26/ic_launcher.xml",
        head
        + '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/launcher_ground" />\n'
        '    <foreground android:drawable="@drawable/ic_launcher_foreground" />\n'
        "    <!-- Android 13's themed icons. -->\n"
        '    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />\n'
        "</adaptive-icon>\n",
    )
    for folder, look in (("values", LIGHT), ("values-night", DARK)):
        rows = "".join(
            f'    <color name="icon_{k}">{v}</color>\n' for k, v in look.items()
        )
        edge = "#E3E3E3" if look is LIGHT else look["ground"]
        rows += f'    <color name="icon_edge">{edge}</color>\n'
        if folder == "values":
            rows += f'    <color name="launcher_ground">{LIGHT["ground"]}</color>\n'
        write(f"{res}/{folder}/colors.xml", f"{head}<resources>\n{rows}</resources>\n")


def app():
    def color(hexa):
        return f"Color(0xFF{hexa[1:]})"

    looks = "".join(
        f"const {name} = (\n"
        + "".join(f"  {k}: {color(v)},\n" for k, v in look.items())
        + ");\n"
        for name, look in (("flumaelIconLight", LIGHT), ("flumaelIconDark", DARK))
    )
    paths = "".join(
        f"const {name} =\n    '{p}';\n"
        for name, p in (("logoRing", RING), ("logoNote", NOTE))
    )
    write(
        "lib/shared/widgets/icons/flumael_logo_paths.dart",
        f"// {NOTICE}\nimport 'dart:ui';\n\n"
        "/// The ring and the note on a 1024 grid, in the order they are painted.\n"
        f"{paths}\n/// The middle of the drawing.\nconst logoCentre = Offset({CX}, {CY});\n\n"
        f"/// The drawing's size on the icon.\nconst logoScale = {SCALE};\n\n"
        f"/// The icon's two looks.\n{looks}",
    )


def main():
    apple()
    apple_widget()
    android()
    app()
    write("tool/app_icon/flumael.svg", disc(LIGHT))
    write("tool/app_icon/flumael-dark.svg", disc(DARK))
    png(disc(LIGHT), HERE / "flumael.png", 1024)
    ico(disc(LIGHT, 16), "windows/runner/resources/app_icon.ico")
    ico(disc(DARK, 16), "windows/runner/resources/app_icon_dark.ico")
    png(disc(LIGHT, 16), ROOT / "windows/runner/resources/notification.png", 256)
    dark = HERE / "store_dark"
    dark.mkdir(exist_ok=True)
    # The sizes the msix package gives Square44x44Logo.
    for size in (16, 20, 24, 30, 32, 36, 40, 48, 60, 64, 72, 80, 96, 256):
        png(disc(DARK, 16), dark / f"{size}.png", size)
    linux = ROOT / "linux/packaging"
    # Any wallpaper and any menu may be behind it: a thin edge keeps the white
    # circle whole on a white one.
    margin = 48
    edge = (
        f'<circle cx="512" cy="512" r="{512 - margin - 6}" fill="none" '
        'stroke="#24282D" stroke-opacity="0.18" stroke-width="12"/>'
    )
    menu = disc(LIGHT, margin, edge)
    write("linux/packaging/io.github.ales_drnz.flumael.svg", menu)
    png(menu, linux / "io.github.ales_drnz.flumael.png", 512)
    # One colour, which the desktop changes to its own: the note alone, as in
    # Android's notifications.
    s = 16 / 1024 * 1.24
    write(
        "linux/packaging/io.github.ales_drnz.flumael-symbolic.svg",
        '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16">'
        f'<path fill="#2e3436" transform="translate({8 - CX * s:.4f} {8 - CY * s:.4f}) scale({s:.6f})" d="{NOTE}"/></svg>\n',
    )
    png(disc(LIGHT, 16), linux / "header-light.png", 128)
    png(disc(DARK, 16), linux / "header-dark.png", 128)


if __name__ == "__main__":
    main()
