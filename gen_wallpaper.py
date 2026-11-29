#!/usr/bin/env python3
"""
Generates wallpaper.png for Glass Music.
Pure stdlib PNG writer - no external dependencies.
Run with: python gen_wallpaper.py
Output: assets/wallpaper.png (1080x2400 for Redmi Note 11)
"""
import struct
import zlib
import os

WIDTH = 1080
HEIGHT = 2400
OUT_PATH = os.path.join(os.path.dirname(__file__), "assets", "wallpaper.png")

def write_png(path, width, height, pixels):
    """Write RGB PNG using only stdlib."""
    # PNG signature
    png = b"\x89PNG\r\n\x1a\n"

    # IHDR chunk
    ihdr_data = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    ihdr_crc = zlib.crc32(b"IHDR" + ihdr_data) & 0xffffffff
    png += struct.pack(">I", len(ihdr_data)) + b"IHDR" + ihdr_data + struct.pack(">I", ihdr_crc)

    # IDAT chunk - compress scanlines
    raw = bytearray()
    for y in range(height):
        raw.append(0)  # filter type 0 (none)
        row = pixels[y]
        raw.extend(row)

    compressed = zlib.compress(bytes(raw), level=9)
    idat_crc = zlib.crc32(b"IDAT" + compressed) & 0xffffffff
    png += struct.pack(">I", len(compressed)) + b"IDAT" + compressed + struct.pack(">I", idat_crc)

    # IEND chunk
    iend_crc = zlib.crc32(b"IEND") & 0xffffffff
    png += struct.pack(">I", 0) + b"IEND" + struct.pack(">I", iend_crc)

    with open(path, "wb") as f:
        f.write(png)

def generate_wallpaper():
    """Generate a dark gradient wallpaper."""
    print(f"Generating {WIDTH}x{HEIGHT} wallpaper...")

    pixels = []
    for y in range(HEIGHT):
        # Dark gradient: very dark blue/gray at top, slightly lighter at bottom
        # Redmi Note 11 is 1080x2400
        t = y / HEIGHT
        # Base dark color (near black with slight blue tint)
        r = int(10 + 15 * t)
        g = int(10 + 10 * t)
        b = int(20 + 25 * t)

        # Add subtle horizontal bands for visual interest
        band = int(5 * (1 + (y // 80) % 2))  # very subtle
        r = min(255, r + band)
        g = min(255, g + band)
        b = min(255, b + band)

        row = bytearray()
        for x in range(WIDTH):
            row.extend([r, g, b])
        pixels.append(row)

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    write_png(OUT_PATH, WIDTH, HEIGHT, pixels)
    print(f"Written to {OUT_PATH}")
    print(f"Size: {os.path.getsize(OUT_PATH)} bytes")

if __name__ == "__main__":
    generate_wallpaper()