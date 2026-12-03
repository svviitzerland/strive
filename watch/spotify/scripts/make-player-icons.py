#!/usr/bin/env python3
"""Draws the player icons for the watch app: prev, play, pause, next.

    python3 watch/spotify/scripts/make-player-icons.py

White shapes on a transparent background (RGBA), 4x supersampled, written with zlib only so no
PIL is needed -- the same approach as the other icon scripts. The watch's own fonts
cannot be relied on for glyphs like the pause bars, so the controls use images instead.
"""
import os
import struct
import zlib

SIZE = 48
SAMPLES = 4
OUT = os.path.join(os.path.dirname(__file__), "..", "entry", "src", "main",
                   "js", "default", "common", "images")


def triangle(x, y, x0, x1, flip):
    """Point-in-triangle for a play-style arrow spanning x0..x1, pointing right (or left)."""
    # Mirror the sample only: the range stays in the right-pointing triangle's own space, so a
    # flipped triangle defined at x0..x1 lands on screen at 1-x1..1-x0 pointing left.
    if flip:
        x = 1.0 - x
    if x < x0 or x > x1:
        return False
    # Height shrinks linearly to a point at x1.
    span = (x1 - x) / (x1 - x0)
    return abs(y - 0.5) <= 0.42 * span


def bar(x, y, x0, x1):
    return x0 <= x <= x1 and abs(y - 0.5) <= 0.42


def heart(x, y, scale):
    """Classic implicit heart curve, centred and scaled; True inside."""
    nx = (x - 0.5) * 2.5 / scale
    ny = -(y - 0.56) * 2.5 / scale
    v = (nx * nx + ny * ny - 1) ** 3 - nx * nx * ny * ny * ny
    return v <= 0


def ring(x, y, inner, outer):
    nx, ny = (x - 0.5) * 2, (y - 0.5) * 2
    d = (nx * nx + ny * ny) ** 0.5
    return inner <= d <= outer


def shape(name, x, y):
    if name == "play":
        return triangle(x, y, 0.24, 0.80, False)
    if name == "pause":
        return bar(x, y, 0.26, 0.42) or bar(x, y, 0.58, 0.74)
    if name == "next":
        return triangle(x, y, 0.14, 0.56, False) or bar(x, y, 0.66, 0.80)
    if name == "prev":
        return triangle(x, y, 0.14, 0.56, True) or bar(x, y, 0.20, 0.34)
    if name in ("heart", "heart-on"):
        # "on" is solid; "off" is the same silhouette hollowed out into an outline.
        if name == "heart-on":
            return heart(x, y, 1.0)
        return heart(x, y, 1.0) and not heart(x, y, 0.72)
    if name in ("repeat", "repeat-one"):
        nx, ny = (x - 0.5) * 2, (y - 0.5) * 2
        # A loop with a gap on the right, closed by an arrowhead pointing down.
        loop = ring(x, y, 0.52, 0.78) and not (nx > 0.30 and ny < -0.05)
        head = (0.28 <= nx <= 0.86) and (-0.46 <= ny <= 0.04) and (abs(ny + 0.21) <= 0.30 * (0.86 - nx) / 0.58)
        # The active state is shown by the button's background colour, not a second icon.
        if name == "repeat-one":
            # A single bar in the middle marks "repeat this track".
            return loop or head or (abs(nx) <= 0.09 and abs(ny) <= 0.26)
        return loop or head
    return False


def write_png(path, name):
    rows = []
    for py in range(SIZE):
        row = bytearray([0])                      # filter type 0
        for px in range(SIZE):
            hits = 0
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    x = (px + (sx + 0.5) / SAMPLES) / SIZE
                    y = (py + (sy + 0.5) / SAMPLES) / SIZE
                    if shape(name, x, y):
                        hits += 1
            alpha = int(255 * hits / (SAMPLES * SAMPLES))
            row += bytes([255, 255, 255, alpha])  # white, antialiased edge
        rows.append(bytes(row))

    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data
                + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(b"".join(rows), 9))
    png += chunk(b"IEND", b"")
    with open(path, "wb") as handle:
        handle.write(png)


os.makedirs(OUT, exist_ok=True)
for name in ("prev", "play", "pause", "next", "heart", "heart-on",
            "repeat", "repeat-one"):
    path = os.path.join(OUT, name + ".png")
    write_png(path, name)
    print("%s  %d bytes" % (os.path.relpath(path), os.path.getsize(path)))
