"""Life: a calm pond, all in fine dots. Round grazers and small ovals, which
squish and stretch to spurt forward, eat drifting plankton; hunters, long thin
worms, eat both. Depth is faked: far ones are smaller, dimmer, slower.

This module makes the first moment; quickshell/components/wallpaper/life.js lives
on from there.

Same formulas as life.js (pose(), sizes) and life.frag (picture): change both.
Lengths are in screen heights, depth is 0 far .. 1 near.
"""

import math
import random

import numpy as np

from .dots import DOT, pick

GRAZER, SWIMMER, HUNTER = range(3)       # same numbers as in life.js and life.frag
CROWD = (9, 8, 2)
LIFE = ((600, 1300), (500, 1000), (1200, 2400))     # seconds
ROOM = ((11, 15), (9, 13))               # prey of each kind the pond can feed
REACH = (1.4, 1.7, 2.3)                  # half the square an animal is drawn in, lengths
# What a kind is like in one design: size, pace, length, wobble
GENES = (((0.033, 0.044), (0.85, 1.20), (1.00, 1.30), (0.03, 0.10)),
         ((0.015, 0.020), (0.85, 1.20), (1.40, 1.75), (0.80, 1.20)),
         ((0.045, 0.057), (0.90, 1.15), (1.00, 1.35), (0.80, 1.20)))


def design(r: random.Random, w: int, h: int) -> dict:
    turn = 2 * math.pi
    genes = [[r.uniform(*i) for i in kind] for kind in GENES]

    def animal(kind: int) -> dict:
        end = r.uniform(*LIFE[kind])
        return {"kind": kind, "x": r.uniform(0, w / h), "y": r.random(), "z": r.random(), "angle": r.uniform(0, turn),
                "energy": r.uniform(0.35, 0.65), "beat": r.uniform(0, turn), "age": end * r.uniform(0, 0.6), "end": end,
                "gene": [v * r.uniform(0.9, 1.1) for v in genes[kind]]}

    return {
        "seed": r.randrange(1 << 30), "cell": max(1, round(h * DOT)),
        "room": [r.randint(*i) for i in ROOM], "genes": genes,
        "plankton": [[r.uniform(0, w / h), r.random(), r.random(), r.uniform(0, turn)] for _ in range(r.randint(130, 160))],
        "animals": [animal(kind) for kind, count in enumerate(CROWD) for _ in range(count)],
    }


def params(p: dict, w: int, h: int) -> dict:
    return {"effect": "life", "w": w, "h": h, **p}


def _near(z: float) -> float:
    return 0.40 + 1.10 * z


def _smoothstep(low: float, high: float, x: np.ndarray) -> np.ndarray:
    s = np.clip((x - low) / (high - low), 0, 1)
    return s * s * (3 - 2 * s)


def _inside(d: np.ndarray, soft: float) -> np.ndarray:
    """1 inside (d below 0), over a width of `soft`."""
    return np.clip(0.5 - d / soft, 0, 1)


def _grazer(x: np.ndarray, y: np.ndarray, a: dict) -> tuple[np.ndarray, np.ndarray]:
    """Distance to the outline and to the nucleus, in radii. Never dividing here."""
    _, _, length, wobble = a["gene"]
    beat = a["beat"]
    crawl = 0.32 * beat
    x = x / (length * (1 + 0.05 * math.sin(crawl)))
    r = np.hypot(x, y)
    c, s = x / np.maximum(r, 1e-4), y / np.maximum(r, 1e-4)
    bulge = 0.5 + 0.5 * np.cos(2.1 * np.arccos(0.94 * c) - crawl + 1.5 * s + 0.8 * math.sin(0.11 * beat) * c)
    skin = 0.90 + (0.11 + 1.5 * wobble) * bulge * bulge * (0.65 + 0.35 * c) + 0.6 * wobble * s * c * math.sin(0.19 * beat)
    core_x, core_y = 0.02 - 0.13 * math.sin(crawl - 0.9), 0.13 * math.sin(0.5 * crawl + 0.6)
    return r - skin, np.hypot((x - core_x) * (1 + 0.12 * math.sin(crawl)), y - core_y) - 0.34


def _swimmer(x: np.ndarray, y: np.ndarray, a: dict) -> tuple[np.ndarray, np.ndarray]:
    """Distance to the outline and to the nucleus. Slowly squished, quickly stretched."""
    _, _, length, wobble = a["gene"]
    stretch = 1 + min(0.26 * wobble, 0.35) * math.sin(a["beat"] + 0.5 * math.sin(a["beat"]))
    x, y = x / stretch, y * stretch
    return np.hypot(x / length, y) - 1, np.hypot(x - 0.35 * length, y) - 0.30


def _hunter(x: np.ndarray, y: np.ndarray, a: dict) -> np.ndarray:
    """Distance to the outline. Never bent by a turn here."""
    _, _, length, wobble = a["gene"]
    x = x / length
    s = np.clip((1.9 - x) / 3.8, 0, 1)                       # 0 head .. 1 tail
    swing = 0.36 * wobble * (0.35 + 0.65 * s)
    y = y - swing * np.sin(a["beat"] + 2.1 * x)
    slope = 2.1 * swing * np.cos(a["beat"] + 2.1 * x) / length
    head, tail = np.minimum(s / 0.07, 1), np.maximum(s - 0.35, 0) / 0.65
    wide = 0.21 * np.sqrt(head * (2 - head)) * (0.70 + 0.30 * _smoothstep(0, 0.35, s)) * (1 - tail ** 1.8)
    past = np.maximum(np.abs(x) - 1.9, 0) * length
    return np.where(past > 0, np.hypot(past, y), np.abs(y) / np.sqrt(1 + slope * slope) - wide)


def _draw(out: np.ndarray, p: dict, a: dict) -> None:
    h, w = out.shape
    kind, cell = a["kind"], p["cell"]
    size, _, length, _ = a["gene"]
    radius = size * _near(a["z"]) * (1 if kind == HUNTER else 0.8 + 0.25 * min(a["energy"], 1))
    tone = min(0.45 + 0.85 * a["z"] if kind == HUNTER else 0.18 + 0.70 * a["z"], 1)
    half = radius * REACH[kind] * max(1, length) * h
    x0, x1 = max(0, int(a["x"] * h - half)), min(w, int(a["x"] * h + half) + 1)
    y0, y1 = max(0, int(a["y"] * h - half)), min(h, int(a["y"] * h + half) + 1)
    if x0 >= x1 or y0 >= y1:
        return

    px, py = np.meshgrid(np.arange(x0, x1, dtype=np.float32) + 0.5, np.arange(y0, y1, dtype=np.float32) + 0.5)
    px, py = px - a["x"] * h, py - a["y"] * h
    c, s = math.cos(a["angle"]) / (radius * h), math.sin(a["angle"]) / (radius * h)
    x, y = c * px + s * py, c * py - s * px

    # How many of the dots are lit: prey more toward the skin, hunters less
    if kind == GRAZER:
        d, core = _grazer(x, y, a)
        skin, core = 0.16 + 0.84 * _smoothstep(-0.75, 0, d), _inside(core, 0.08)
        full = skin + (0.85 - skin) * core
    elif kind == SWIMMER:
        d, core = _swimmer(x, y, a)
        full = (0.45 + 0.55 * _smoothstep(-0.7, 0, d)) * (1 - _inside(core, 0.11))
    else:
        d = _hunter(x, y, a)
        full = 0.85 - 0.45 * _smoothstep(-0.20, 0, d)
    haze = (0.22 if kind == HUNTER else 0.55) * (1 - a["z"]) ** 2          # far ones have no sharp edge
    full = full * _smoothstep(0, 1, _inside(d, haze + 1 / (radius * h))) * (0.45 + 0.55 * tone)

    # The dots are counted from the animal, not from the screen: a pixel takes its
    # share of the up to four under it
    wide = max(1 / cell, 0.5)
    low_x, low_y = px / cell - 0.5 * wide, py / cell - 0.5 * wide
    col, row = np.floor(low_x), np.floor(low_y)
    kx, ky = (np.clip((low + wide - first - 1) / wide, 0, 1) for low, first in ((low_x, col), (low_y, row)))
    cover = np.zeros_like(full)
    for i, j, share in ((0, 0, (1 - kx) * (1 - ky)), (1, 0, kx * (1 - ky)), (0, 1, (1 - kx) * ky), (1, 1, kx * ky)):
        cover += share * _smoothstep(-0.06, 0.06, full - pick(col + i, row + j))
    cover[full <= 0] = 0
    part = out[y0:y1, x0:x1]
    part += (0.55 + 0.35 * tone - part) * cover


def _speck(out: np.ndarray, p: dict, x: float, y: float, z: float) -> None:
    """One plankton. Same size as speck() in life.js."""
    h, w = out.shape
    cell = p["cell"]
    side = max(1, int(1.4 * 0.0032 * _near(z) * h / cell + 0.5)) * cell
    left, top, x0, y0 = x * h, y * h, int(x * h), int(y * h)
    # Share of each pixel it covers, across and down
    across, down = (np.clip(np.minimum(np.arange(first, min(end, first + side + 1)) + 1, low + side)
                            - np.maximum(np.arange(first, min(end, first + side + 1)), low), 0, 1)
                    for first, low, end in ((x0, left, w), (y0, top, h)))
    part = out[y0:y0 + len(down), x0:x0 + len(across)]
    part += (0.18 + 0.60 * z) * np.outer(down, across)


def render(p: dict, w: int, h: int) -> np.ndarray:
    out = np.zeros((h, w), np.float32)
    for x, y, z, _ in p["plankton"]:
        _speck(out, p, x, y, z)
    for a in sorted(p["animals"], key=lambda i: i["z"]):     # near ones in front
        _draw(out, p, a)
    return out
