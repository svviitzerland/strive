#!/usr/bin/env python3
"""App icon: a blue disc with a white navigation arrow, in the two sizes the installer needs.

    python3 watch/navigation/scripts/make-app-icon.py

Both sizes are required — without icon_small the install fails with 103.
"""
import os
import struct
import zlib

BLUE = (10, 110, 230)
SIZE_LARGE, SIZE_SMALL = 114, 41
SAMPLES = 4
OUT = os.path.join(os.path.dirname(__file__), "..", "entry", "src", "main",
                   "resources", "base", "media")


def arrow(x, y):
    """A pointer: a triangle with a notch cut out of its base, tip up."""
    nx, ny = x - 0.5, y - 0.5
    if ny < -0.30 or ny > 0.30:
        return False
    # Triangle widening downward from the tip.
    span = (ny + 0.30) / 0.60
    if abs(nx) > 0.30 * span:
        return False
    # Notch: a smaller inverted triangle removed from the bottom edge.
    notch = (ny + 0.30) / 0.60
    return not (ny > 0.06 and abs(nx) < 0.22 * (0.30 - ny) / 0.24 * notch)


def pixel(x, y):
    nx, ny = x - 0.5, y - 0.5
    if (nx * nx + ny * ny) ** 0.5 > 0.47:
        return None
    return arrow(x, y)


def write(path, size):
    rows = []
    for py in range(size):
        row = bytearray([0])
        for px in range(size):
            blue = white = clear = 0
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    state = pixel((px + (sx + 0.5) / SAMPLES) / size,
                                  (py + (sy + 0.5) / SAMPLES) / size)
                    if state is None: clear += 1
                    elif state: white += 1
                    else: blue += 1
            total = SAMPLES * SAMPLES
            covered = total - clear
            if covered == 0:
                row += bytes([0, 0, 0, 0]); continue
            ratio = white / covered
            row += bytes([int(BLUE[0] + (255 - BLUE[0]) * ratio),
                          int(BLUE[1] + (255 - BLUE[1]) * ratio),
                          int(BLUE[2] + (255 - BLUE[2]) * ratio),
                          int(255 * covered / total)])
        rows.append(bytes(row))

    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data
                + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(b"".join(rows), 9))
    png += chunk(b"IEND", b"")
    open(path, "wb").write(png)


os.makedirs(OUT, exist_ok=True)
for name, size in (("icon.png", SIZE_LARGE), ("icon_small.png", SIZE_SMALL)):
    path = os.path.join(OUT, name)
    write(path, size)
    print("%s  %dx%d  %d bytes" % (name, size, size, os.path.getsize(path)))
