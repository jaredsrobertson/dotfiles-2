#!/usr/bin/env python3
"""wallpaper-color.py — color a generated wallpaper design.

    wallpaper-color.py DESIGN BG ACCENT FG OUT

DESIGN is an indexed PNG from wallpaper-gen.py, which says what its palette
means. OUT is the same image in the given colors: only the PLTE chunk is
rewritten, so this takes ~1 ms and needs no numpy or Pillow.
"""

import struct
import sys
import zlib


def rgb(hex_color: str) -> list[int]:
    return [int(hex_color.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)]


def color(tones: bytes, bg: list[int], accent: list[int], fg: list[int]) -> bytes:
    out = []
    for i in range(0, len(tones), 3):
        light = tones[i] - tones[i + 2]              # above 0: a highlight, below: shade
        if light > 0:
            low, high, part = accent, fg, light
        elif light < 0:
            low, high, part = bg, [0, 0, 0], -light
        else:
            low, high, part = bg, accent, tones[i]
        out += [round(a + (b - a) * part / 255) for a, b in zip(low, high)]
    return bytes(out)


def main() -> None:
    if len(sys.argv) != 6:
        sys.exit("usage: wallpaper-color.py DESIGN BG ACCENT FG OUT")
    design, bg, accent, fg, out = sys.argv[1:]

    data = open(design, "rb").read()
    chunks, pos = [data[:8]], 8                   # PNG signature
    while pos < len(data):
        (size,) = struct.unpack(">I", data[pos:pos + 4])
        kind = data[pos + 4:pos + 8]
        if kind == b"PLTE":
            pal = color(data[pos + 8:pos + 8 + size], rgb(bg), rgb(accent), rgb(fg))
            chunks.append(struct.pack(">I", len(pal)) + kind + pal
                          + struct.pack(">I", zlib.crc32(kind + pal)))
        else:
            chunks.append(data[pos:pos + 12 + size])
        pos += 12 + size
    with open(out, "wb") as f:
        f.write(b"".join(chunks))


if __name__ == "__main__":
    main()
