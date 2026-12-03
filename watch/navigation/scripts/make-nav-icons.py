#!/usr/bin/env python3
"""Draws the five maneuver arrows the watch shows: straight, left, right, u-turn, arrive.

    python3 watch/navigation/scripts/make-nav-icons.py

White shapes on transparent, 96x96, 4x supersampled, zlib only (no PIL) — the watch's fonts
cannot be relied on for arrow glyphs, so these are images.
"""
import os
import struct
import zlib

SIZE = 96
SAMPLES = 4
OUT = os.path.join(os.path.dirname(__file__), "..", "entry", "src", "main",
                   "js", "default", "common", "images")


def rect(x, y, x0, x1, y0, y1):
    return x0 <= x <= x1 and y0 <= y <= y1


def tri(x, y, apex, base, axis, half):
    """Triangle with its tip at `apex` along `axis` ('u','d','l','r') and a base `half` wide."""
    if axis in ("u", "d"):
        span = (y - apex) / (base - apex) if base != apex else 1
        if span < 0 or span > 1:
            return False
        return abs(x - 0.5) <= half * span
    span = (x - apex) / (base - apex) if base != apex else 1
    if span < 0 or span > 1:
        return False
    return abs(y - 0.5) <= half * span


def ring(x, y, cx, cy, inner, outer, keep):
    dx, dy = x - cx, y - cy
    d = (dx * dx + dy * dy) ** 0.5
    if not (inner <= d <= outer):
        return False
    return keep(dx, dy)


def shape(name, x, y):
    if name == "straight":
        return rect(x, y, 0.43, 0.57, 0.34, 0.88) or tri(x, y, 0.10, 0.40, "u", 0.24)

    if name in ("right", "left"):
        if name == "left":
            x = 1.0 - x
        # Shaft up from the bottom, a quarter-turn, then out to the right into the arrowhead.
        shaft = rect(x, y, 0.30, 0.44, 0.52, 0.90)
        bend = ring(x, y, 0.44, 0.52, 0.16, 0.30, lambda dx, dy: dx >= 0 and dy <= 0)
        arm = rect(x, y, 0.58, 0.74, 0.29, 0.43)
        head = tri(x, y, 0.94, 0.70, "r", 0.20) and 0.16 <= y <= 0.56
        return shaft or bend or arm or head

    if name == "uturn":
        # Up one side, over the top, and back down into a head pointing down.
        up = rect(x, y, 0.56, 0.70, 0.40, 0.90)
        over = ring(x, y, 0.45, 0.40, 0.17, 0.31, lambda dx, dy: dy <= 0)
        down = rect(x, y, 0.20, 0.34, 0.40, 0.62)
        head = tri(x, y, 0.90, 0.62, "d", 0.20) and 0.12 <= x <= 0.42
        return up or over or down or head

    if name == "arrive":
        # A destination dot: filled centre inside a ring.
        dx, dy = x - 0.5, y - 0.5
        d = (dx * dx + dy * dy) ** 0.5
        return d <= 0.20 or (0.33 <= d <= 0.45)

    return False


def write_png(path, name):
    rows = []
    for py in range(SIZE):
        row = bytearray([0])
        for px in range(SIZE):
            hits = 0
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    x = (px + (sx + 0.5) / SAMPLES) / SIZE
                    y = (py + (sy + 0.5) / SAMPLES) / SIZE
                    if shape(name, x, y):
                        hits += 1
            row += bytes([255, 255, 255, int(255 * hits / (SAMPLES * SAMPLES))])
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
for name in ("straight", "left", "right", "uturn", "arrive"):
    path = os.path.join(OUT, name + ".png")
    write_png(path, name)
    print("%-10s %d bytes" % (name, os.path.getsize(path)))
