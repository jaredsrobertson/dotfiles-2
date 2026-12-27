"""Matrix: columns of large glowing characters, falling slowly, on an old monitor:
scan lines, grain, curved glass, darker corners, a tube that is never quite dark.
The refresh band that wanders down the screen is out of sight at t = 0.

sheet.png holds 64 characters, 16 in a row: red = the character, green = its
glow, blurred beforehand, so the glow costs no extra pass.

Same formulas as quickshell/components/wallpaper/MatrixView.qml (motion) and
matrix.frag (picture): change both.
"""

import random

import numpy as np

from .dots import SHEET, pick

BOX = (0.046, 0.052)     # one character with its glow, screen heights
BEND = 0.05              # curve of the glass


def design(r: random.Random, w: int, h: int) -> dict:
    return {"box": [round(h * side) for side in BOX], "salt": [r.randrange(64) for _ in range(3)]}


def params(p: dict, w: int, h: int) -> dict:
    return {"effect": "matrix", "w": w, "h": h, **p}


def _sheet(which: np.ndarray, x: np.ndarray, y: np.ndarray) -> np.ndarray:
    """Character and glow at x, y (0..1) of the given characters, 0..1 each.
    Sampled between pixels like the GPU does."""
    u = (np.mod(which, 16) + x) * 64 - 0.5
    v = (which // 16 + y) * 64 - 0.5
    left, top = np.floor(u).astype(int), np.floor(v).astype(int)
    u, v = (u - left)[:, None], (v - top)[:, None]

    def at(dx: int, dy: int) -> np.ndarray:
        return SHEET[np.clip(top + dy, 0, 255), np.clip(left + dx, 0, 1023), :2]

    return ((at(0, 0) * (1 - u) + at(1, 0) * u) * (1 - v) + (at(0, 1) * (1 - u) + at(1, 1) * u) * v) / 255


def _smoothstep(low: float, high: float, x: np.ndarray) -> np.ndarray:
    s = np.clip((x - low) / (high - low), 0, 1)
    return s * s * (3 - 2 * s)


def _text(p: dict, x: np.ndarray, y: np.ndarray, h: int) -> np.ndarray:
    """Characters and their glow at points of the tube, px."""
    (bw, bh), salt = p["box"], p["salt"]
    col, row = np.floor(x / bw), np.floor(y / bh)
    # A column: used or not, start, length of its trail, gap to the next one
    start = pick(col + 47, np.full_like(col, salt[2]))
    v = np.mod(start * 37, 1)
    length = np.floor(9 + 9 * v)
    span = -(-h // bh) + 2 + length + np.floor(2 + 12 * np.mod(v * 5, 1))
    head = np.floor(start * span) - row - 1
    used = (pick(col, np.full_like(col, salt[0])) < 0.60) & (head >= 0) & (head <= length)

    out = np.zeros_like(x)
    x, y, col, row, head, length = (a[used] for a in (x, y, col, row, head, length))
    tick = np.floor(pick(col * 5 + 5, row * 3 + 5))
    which = np.floor(64 * pick(col * 3 + tick * 17 + salt[0], row * 5 + tick * 5 + salt[1]))
    glyph, glow = _sheet(which, x / bw - col, y / bh - row).T

    fade = (1 - head / length) ** 2
    first = 1 - _smoothstep(0.9, 1.8, head)                  # the leading character
    halo = glow * (0.8 * fade + 0.5 * first)
    tone = 0.12 + 0.95 * fade
    tone = tone + (1.9 - tone) * first
    out[used] = (halo + (tone - halo) * _smoothstep(0.36, 0.64, glyph)) * np.minimum(head * 2, 1)
    return out


def render(p: dict, w: int, h: int) -> np.ndarray:
    col, row = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
    cx, cy = (col + 0.5) / h - w / h / 2, (row + 0.5) / h - 0.5
    far = cx * cx + cy * cy
    bend, scan = 1 + BEND * far, max(2, int(h / 400 + 0.5))      # rounds like MatrixView.qml

    # Noise per speck and per scan line. The strides break up the tile's evenness.
    noise = pick(col // 2 * 5, row // 2 * 9)
    line, part = row // scan, (np.mod(row, scan) + 0.5) / scan
    weak = np.mod(line * (7 * line + 3), 61) / 61
    # Bad sync: every line starts a little off
    text = _text(p, (cx * bend + w / h / 2 + 0.0022 * (weak - 0.5)) * h, (cy * bend + 0.5) * h, h)
    beam = (0.15 + 3.8 * part * (1 - part)) * (0.8 + 0.4 * weak) * (1 - 0.55 * far)
    return np.minimum((0.01 + 0.11 * noise * noise + text * (0.75 + 0.95 * noise)) * beam, 2)
