#!/usr/bin/env python3
"""Draw the "Clean" bar texture (this fork's own art, no third-party artwork).

  python3 tools/brand/gen_bar_clean.py

Writes EldoUI/Media/Textures/EldoClean.tga: 256x32, 32-bit uncompressed TGA
with an 8-bit alpha channel, like the other bar textures. White, fully
opaque, a soft vertical gradient from 100% at the top to 88% at the bottom,
with no grain, band or line: the bar color tints it. The light edges of the
crisp unit-frame look are not in the file: the unit frames draw them as
lines one screen pixel high, so they stay sharp on every bar height
(Modules/UnitFrames/Edges.lua).

Needs Pillow.
"""
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "EldoUI", "Media", "Textures", "EldoClean.tga")
WIDTH, HEIGHT = 256, 32
TOP, BOTTOM = 1.0, 0.88  # brightness at the first and the last row


def main():
    image = Image.new("RGBA", (WIDTH, HEIGHT))
    pixels = image.load()
    for y in range(HEIGHT):
        share = y / (HEIGHT - 1)
        value = round(255 * (TOP + (BOTTOM - TOP) * share))
        for x in range(WIDTH):
            pixels[x, y] = (value, value, value, 255)
    image.save(OUT)  # Pillow writes uncompressed TGA unless told otherwise
    print("wrote", os.path.relpath(OUT, ROOT))


if __name__ == "__main__":
    main()
