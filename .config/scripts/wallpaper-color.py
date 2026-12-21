#!/usr/bin/env python3
"""wallpaper-color.py — color a generated wallpaper design.

    wallpaper-color.py DESIGN BG ACCENT OUT

DESIGN is an indexed PNG from wallpaper-gen.py (index = blend amount). OUT is
the same image with palette entry i = bg + (accent - bg) * i/255: only the
PLTE chunk is rewritten, so this takes ~1 ms and needs no numpy or Pillow.
"""

import struct
import sys
import zlib


def rgb(hex_color: str) -> list[int]:
    return [int(hex_color.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)]


def main() -> None:
    if len(sys.argv) != 5:
        sys.exit("usage: wallpaper-color.py DESIGN BG ACCENT OUT")
    design, bg, accent, out = sys.argv[1:]
    b, a = rgb(bg), rgb(accent)
    pal = bytes(round(b[c] + (a[c] - b[c]) * i / 255) for i in range(256) for c in range(3))

    data = open(design, "rb").read()
    chunks, pos = [data[:8]], 8                   # PNG signature
    while pos < len(data):
        (size,) = struct.unpack(">I", data[pos:pos + 4])
        kind = data[pos + 4:pos + 8]
        if kind == b"PLTE":
            chunks.append(struct.pack(">I", len(pal)) + kind + pal
                          + struct.pack(">I", zlib.crc32(kind + pal)))
        else:
            chunks.append(data[pos:pos + 12 + size])
        pos += 12 + size
    with open(out, "wb") as f:
        f.write(b"".join(chunks))


if __name__ == "__main__":
    main()
