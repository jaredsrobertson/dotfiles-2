#!/usr/bin/env python3
"""wallpaper-color.py — color a generated wallpaper design.

    wallpaper-color.py DESIGN BG ACCENT FG OUT
    wallpaper-color.py --solid COLOR OUT      a small image of one color

DESIGN is an indexed PNG from wallpaper-gen.py, which says what its palette
means. OUT is the same image in the given colors: only the PLTE chunk is
rewritten, so this takes ~1 ms and needs no numpy or Pillow.
"""

import struct
import sys
import zlib


SIGNATURE = b"\x89PNG\r\n\x1a\n"


def rgb(hex_color: str) -> list[int]:
    return [int(hex_color.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)]


def chunk(kind: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


def solid(rgb_color: list[int], side: int = 16) -> bytes:
    header = struct.pack(">IIBBBBB", side, side, 8, 2, 0, 0, 0)          # 8-bit RGB
    row = b"\0" + bytes(rgb_color) * side
    return SIGNATURE + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(row * side)) + chunk(b"IEND", b"")


def color(tones: bytes, bg: list[int], accent: list[int], fg: list[int]) -> bytes:
    out = []
    for i in range(0, len(tones), 3):
        light = tones[i] - tones[i + 2]              # above 0: a highlight
        low, high, part = (accent, fg, light) if light > 0 else (bg, accent, tones[i])
        out += [round(a + (b - a) * part / 255) for a, b in zip(low, high)]
    return bytes(out)


def main() -> None:
    if len(sys.argv) == 4 and sys.argv[1] == "--solid":
        with open(sys.argv[3], "wb") as f:
            f.write(solid(rgb(sys.argv[2])))
        return
    if len(sys.argv) != 6:
        sys.exit("usage: wallpaper-color.py DESIGN BG ACCENT FG OUT | --solid COLOR OUT")
    design, bg, accent, fg, out = sys.argv[1:]

    data = open(design, "rb").read()
    chunks, pos = [data[:8]], len(SIGNATURE)
    while pos < len(data):
        (size,) = struct.unpack(">I", data[pos:pos + 4])
        kind = data[pos + 4:pos + 8]
        if kind == b"PLTE":
            pal = color(data[pos + 8:pos + 8 + size], rgb(bg), rgb(accent), rgb(fg))
            chunks.append(chunk(kind, pal))
        else:
            chunks.append(data[pos:pos + 12 + size])
        pos += 12 + size
    with open(out, "wb") as f:
        f.write(b"".join(chunks))


if __name__ == "__main__":
    main()
