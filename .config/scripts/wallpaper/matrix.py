"""Matrix: trails of large glowing characters, falling slowly on an old monitor:
curved glass, round corners, scan lines, grain.

sheet.png holds 64 characters, 16 in a row: red = the character, green = its
glow, blurred beforehand, so the glow costs no extra pass.

Same formulas as quickshell/components/wallpaper/MatrixView.qml (motion),
matrix.vert (curve), matrix.frag (characters) and tube.frag (glass): change both.
"""

import math
import random

import numpy as np

from .dots import SHEET, pick

BOX = (0.046, 0.052)     # one character with its glow, screen heights
USED = 0.60              # share of columns with a trail
WIDEST = 3.6             # screen shape the trails are enough for
BEND = (0.045, 0.070)    # how far the corners move in, share of half the screen
CORNER = 0.075           # radius, screen heights


def design(r: random.Random, w: int, h: int) -> dict:
    bw, bh = (round(h * side) for side in BOX)
    trails = []
    for column in range(math.ceil(WIDEST * h / bw)):
        if r.random() < USED:
            length = r.randint(9, 18)
            span = math.ceil(h / bh) + length + r.randint(2, 14)     # rows until it comes again
            trails.append([column, r.uniform(0, span), length, span, r.uniform(1.3, 3.2)])
    return {"box": [bw, bh], "salt": [r.randrange(64) for _ in range(2)], "trails": trails}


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


def _unbend(x: np.ndarray, y: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Where a point of the screen (-1..1) was before
    bend(x, y) = x * (1 - BEND[0] * y * y), y * (1 - BEND[1] * x * x)."""
    a, b = x, y
    for _ in range(4):
        a, b = x / (1 - BEND[0] * b * b), y / (1 - BEND[1] * a * a)
    return a, b


def _edge(x: np.ndarray, y: np.ndarray, aspect: float) -> np.ndarray:
    """Distance to the edge of the glass, screen heights; below 0 inside."""
    qx = (np.abs(x / (1 - BEND[0] * y * y)) - 1) * aspect / 2 + CORNER
    qy = (np.abs(y / (1 - BEND[1] * x * x)) - 1) / 2 + CORNER
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - CORNER


def _trail(p: dict, trail: list, x: np.ndarray, y: np.ndarray, shift: np.ndarray) -> np.ndarray:
    """One trail at points of the flat picture, px."""
    (bw, bh), salt = p["box"], p["salt"]
    column, head, length = trail[:3]
    row = np.floor(y / bh)
    back = head - row
    used = (np.floor(x / bw) == column) & (row >= 0) & (back >= 0) & (back <= length)

    out = np.zeros_like(x)
    x, y, row, back, shift = (a[used] for a in (x, y, row, back, shift))
    which = np.floor(64 * pick(np.full_like(row, column * 3 + salt[0]), row * 5 + salt[1])).astype(int)
    glyph, glow = _sheet(which, np.clip((x + shift) / bw - column, 0, 1), y / bh - row).T

    fade = (1 - back / length) ** 2
    lead = 1 - _smoothstep(0.9, 1.8, back)
    halo = glow * (0.8 * fade + 0.5 * lead)
    tone = 0.12 + 0.95 * fade
    tone = tone + (1.9 - tone) * lead
    out[used] = (halo + (tone - halo) * _smoothstep(0.36, 0.64, glyph)) * np.minimum(2 * back, 1)
    return out


def _glass(w: int, h: int) -> np.ndarray:
    """The empty glass: lit in the middle, a glint at the rim."""
    x = (2 * np.arange(w, dtype=np.float32) + 1) / w - 1
    y = ((2 * np.arange(h, dtype=np.float32) + 1) / h - 1)[:, None]
    lit = np.maximum(1 - x * x - y * y, 0)
    grain = np.arange(w, dtype=np.float32) * 0.06711056 + np.arange(h, dtype=np.float32)[:, None] * 0.00583715
    grain = 52.9829189 * (grain - np.floor(grain))
    out = lit * lit * (0.05 + 0.02 * (grain - np.floor(grain)))
    side = math.ceil(h * (CORNER + 0.05))                    # the rim is never farther in
    for rows, cols in ((slice(0, side), slice(None)), (slice(h - side, h), slice(None)),
                       (slice(side, h - side), slice(0, side)), (slice(side, h - side), slice(w - side, w))):
        out[rows, cols] += 0.07 * np.maximum(1 - np.abs(_edge(x[cols], y[rows], w / h) + 0.004) / 0.003, 0)
    return out


def render(p: dict, w: int, h: int) -> np.ndarray:
    out = _glass(w, h)
    bw, bh = p["box"]
    scan = max(2, int(h / 400 + 0.5))                        # rounds like MatrixView.qml
    for trail in p["trails"]:
        column, head, length = trail[:3]
        # The part of the screen this trail can be in: its box, bent toward the middle
        edges = [2 * i * bw / w - 1 for i in (column, column + 1)]
        tops = [2 * i * bh / h - 1 for i in (max(0, math.ceil(head - length)), math.floor(head) + 1)]
        if edges[0] >= 1 or tops[1] <= -1:
            continue
        near = [e * k for e in edges for k in (1, 1 - BEND[0])]
        high = [e * k for e in tops for k in (1, 1 - BEND[1])]
        x0, x1 = max(0, int((min(near) + 1) * w / 2)), min(w, int((max(near) + 1) * w / 2) + 1)
        y0, y1 = max(0, int((min(high) + 1) * h / 2)), min(h, int((max(high) + 1) * h / 2) + 1)
        if x0 >= x1 or y0 >= y1:
            continue

        col, row = np.meshgrid(np.arange(x0, x1, dtype=np.float32), np.arange(y0, y1, dtype=np.float32))
        x, y = 2 * (col + 0.5) / w - 1, 2 * (row + 0.5) / h - 1
        line, part = row // scan, (np.mod(row, scan) + 0.5) / scan
        weak = np.mod(line * (7 * line + 3), 61) / 61        # chance per scan line
        a, b = _unbend(x, y)
        # Every scan line starts a little off
        tone = _trail(p, trail, (a + 1) * w / 2, (b + 1) * h / 2, 0.0022 * h * (weak - 0.5))
        tone *= 0.75 + 0.95 * pick(col // 2 * 5, row // 2 * 9)
        tone *= (0.15 + 3.8 * part * (1 - part)) * (0.8 + 0.4 * weak) * (1 - 0.25 * (x * x + y * y))
        tone = np.minimum(tone, 2) * np.clip(0.5 - _edge(x, y, w / h) * h, 0, 1)
        under = out[y0:y1, x0:x1]
        out[y0:y1, x0:x1] = np.where(tone < 1, under + (1 - under) * tone, tone)
    return out
