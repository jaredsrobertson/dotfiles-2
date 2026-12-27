"""Matrix: columns of large glowing characters, falling slowly.

sheet.png holds 64 characters, 16 in a row: red = the character, green = its
glow, blurred beforehand, so the glow costs no extra pass.

Same formulas as quickshell/components/wallpaper/MatrixView.qml (motion) and
matrix.frag (picture): change both.
"""

import random

import numpy as np

from .dots import SHEET, pick

BOX = (0.046, 0.052)     # one character with its glow, screen heights


def design(r: random.Random, w: int, h: int) -> dict:
    return {"box": [round(h * side) for side in BOX], "salt": [r.randrange(64) for _ in range(3)]}


def params(p: dict, w: int, h: int) -> dict:
    return {"effect": "matrix", "w": w, "h": h, **p}


def _glyphs(bw: int, bh: int) -> tuple[np.ndarray, np.ndarray]:
    """Character and glow of all 64, each (64, bh, bw), 0..1. Sampled between
    pixels like the GPU does."""
    sheet = SHEET[..., :2] / 255
    tile = sheet.shape[1] // 16
    tiles = sheet.reshape(4, tile, 16, tile, 2).swapaxes(1, 2).reshape(64, tile, tile, 2)

    def mix(a: np.ndarray, size: int, axis: int) -> np.ndarray:
        at = np.clip((np.arange(size) + 0.5) / size * tile - 0.5, 0, tile - 1)
        low = np.floor(at).astype(int)
        part = (at - low).astype(np.float32).reshape([-1 if i == axis else 1 for i in range(4)])
        return a.take(low, axis) * (1 - part) + a.take(np.minimum(low + 1, tile - 1), axis) * part

    tiles = mix(mix(tiles, bh, 1), bw, 2)
    return tiles[..., 0], tiles[..., 1]


def render(p: dict, w: int, h: int) -> np.ndarray:
    (bw, bh), salt = p["box"], p["salt"]
    rows = -(-h // bh)
    col, row = np.meshgrid(np.arange(-(-w // bw), dtype=np.float32), np.arange(rows, dtype=np.float32))
    # A column: used or not, start, length of its trail, gap to the next one
    start = pick(col + 47, np.full_like(col, salt[2]))
    v = np.mod(start * 37, 1)
    length = np.floor(9 + 9 * v)
    span = rows + length + np.floor(2 + 12 * np.mod(v * 5, 1))
    head = np.floor(start * span) - row
    used = (pick(col, np.full_like(col, salt[0])) < 0.60) & (head >= 0) & (head <= length)

    fade = (1 - head / length) ** 2
    lit = np.clip(head * 2, 0, 1) * used
    s = np.clip((head - 0.9) / 0.9, 0, 1)
    first = 1 - s * s * (3 - 2 * s)                          # the leading character
    tick = np.floor(pick(col * 5 + 5, row * 3 + 5))
    which = np.floor(64 * pick(col * 3 + tick * 17 + salt[0], row * 5 + tick * 5 + salt[1])).astype(int)

    glyph, glow = _glyphs(bw, bh)

    def fill(a: np.ndarray) -> np.ndarray:                   # one value per character box
        return a[:, :, None, None]

    ink = np.clip((glyph[which] - 0.36) / 0.28, 0, 1)
    ink = ink * ink * (3 - 2 * ink)
    halo = glow[which] * fill(0.5 * fade + 0.35 * first)
    tone = 0.10 + 0.82 * fade
    tone = tone + (1.75 - tone) * first
    out = (halo + (fill(tone) - halo) * ink) * fill(lit)
    return out.swapaxes(1, 2).reshape(rows * bh, -1)[:h, :w]
