#!/usr/bin/env python3
"""Generate assets/wallpaper.png — a dark vertical gradient, pure stdlib.

Writes a 1080x1920 RGB PNG (no PIL needed): zlib-compressed scanlines with
the PNG filter byte 0 per row. Dark blue/purple gradient suits the liquid-glass
UI on the Redmi Note 11 (AMOLED-ish dark background keeps glass panels legible).
"""
import os
import struct
import zlib

W, H = 1080, 1920
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "wallpaper.png")


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


TOP = (18, 10, 38)      # deep indigo
MID = (44, 22, 66)      # purple
BOT = (8, 8, 16)        # near black


def pixel(x, y):
    t = y / (H - 1)
    if t < 0.55:
        return lerp(TOP, MID, t / 0.55)
    return lerp(MID, BOT, (t - 0.55) / 0.45)


def chunk(tag, data):
    return (
        struct.pack(">I", len(data))
        + tag
        + data
        + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    )


def main():
    raw = bytearray()
    for y in range(H):
        raw.append(0)  # filter: none
        row = bytearray()
        for x in range(W):
            r, g, b = pixel(x, y)
            row += bytes((r, g, b))
        raw += row

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "wb") as f:
        f.write(png)
    print("wrote", os.path.abspath(OUT), len(png), "bytes")


if __name__ == "__main__":
    main()
