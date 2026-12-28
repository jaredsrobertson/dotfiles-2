"""Life: a calm pond, all in fine dots. Round grazers and small ovals with a
flagellum eat drifting plankton; hunters, long thin worms, eat both. Depth is
faked: far ones are smaller, dimmer, slower.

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
REACH = (2.1, 4.8, 2.3)                  # half the square an animal is drawn in, radii; hunters: times length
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


def _grazer(x: np.ndarray, y: np.ndarray, a: dict) -> tuple[np.ndarray, np.ndarray]:
    """Distance to the outline and to the nucleus, in radii. Never dividing here."""
    _, _, length, wobble = a["gene"]
    angle = np.arctan2(y, x)
    skin = 1 + wobble * (np.sin(3 * angle + 0.35 * a["beat"]) + 0.5 * np.sin(2 * angle - 0.23 * a["beat"]))
    return np.hypot(x / length, y) - skin, np.hypot(x / length - 0.12, y) - 0.34


def _swimmer(x: np.ndarray, y: np.ndarray, a: dict) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Distance to the outline, the nucleus and the middle of the flagellum."""
    _, _, length, wobble = a["gene"]
    back = np.maximum(-length - x, 0)
    swing = 0.42 * wobble * np.minimum(back, 1)
    wave = 2.6 * back - 2.5 * a["beat"]
    lash = np.abs(y - swing * np.sin(wave)) / np.sqrt(1 + (2.6 * swing * np.cos(wave)) ** 2)
    lash = np.where((x < -length + 0.2) & (back < 2.8), lash, 9)
    return np.hypot(x / length, y) - 1, np.hypot(x - 0.35 * length, y) - 0.30, lash


def _hunter(x: np.ndarray, y: np.ndarray, a: dict) -> tuple[np.ndarray, np.ndarray]:
    """Distance to the outline and to the gut. Never bent by a turn here."""
    _, _, length, wobble = a["gene"]
    x = x / length
    s = np.clip((1.9 - x) / 3.8, 0, 1)                       # 0 head .. 1 tail
    swing = 0.36 * wobble * (0.35 + 0.65 * s)
    y = y - swing * np.sin(a["beat"] + 2.1 * x)
    slope = 2.1 * swing * np.cos(a["beat"] + 2.1 * x) / length
    head, tail = np.minimum(s / 0.07, 1), np.maximum(s - 0.35, 0) / 0.65
    wide = 0.21 * np.sqrt(head * (2 - head)) * (0.70 + 0.30 * _smoothstep(0, 0.35, s)) * (1 - tail ** 1.8)
    past = np.maximum(np.abs(x) - 1.9, 0) * length
    across = np.abs(y) / np.sqrt(1 + slope * slope)
    gut = np.where((s > 0.10) & (s < 0.80), across - 0.28 * wide, 9)
    return np.where(past > 0, np.hypot(past, y), across - wide), gut


def _draw(out: np.ndarray, p: dict, a: dict) -> None:
    h, w = out.shape
    kind, cell = a["kind"], p["cell"]
    size, _, length, _ = a["gene"]
    radius = size * _near(a["z"]) * (1 if kind == HUNTER else 0.8 + 0.25 * min(a["energy"], 1))
    tone = min(0.45 + 0.85 * a["z"] if kind == HUNTER else 0.18 + 0.70 * a["z"], 1)
    half = radius * REACH[kind] * (length if kind == HUNTER else 1) * h
    x0, x1 = max(0, int(a["x"] * h - half)), min(w, int(a["x"] * h + half) + 1)
    y0, y1 = max(0, int(a["y"] * h - half)), min(h, int(a["y"] * h + half) + 1)
    if x0 >= x1 or y0 >= y1:
        return

    col, row = np.meshgrid(np.arange(x0, x1, dtype=np.float32) // cell, np.arange(y0, y1, dtype=np.float32) // cell)
    x, y = (col + 0.5) * cell / h - a["x"], (row + 0.5) * cell / h - a["y"]
    c, s = math.cos(a["angle"]) / radius, math.sin(a["angle"]) / radius
    x, y = c * x + s * y, c * y - s * x

    # How many of the dots are lit: more toward the skin
    if kind == GRAZER:
        d, core = _grazer(x, y, a)
        full = np.where(core < 0, 0.85, 0.16 + 0.84 * _smoothstep(-0.75, 0, d))
    elif kind == SWIMMER:
        d, core, lash = _swimmer(x, y, a)
        full = np.where(core < 0, 0, 0.45 + 0.55 * _smoothstep(-0.7, 0, d))
        thin = lash * radius * h / cell < 0.75               # a line of dots, no gaps
        full, d = np.where(thin & (d > 0), 2, full), np.where(thin, np.minimum(d, 0), d)
    else:
        d, core = _hunter(x, y, a)
        full = np.where(core < 0, 0.30, 1)
    lit = (d <= 0) & (full * (0.45 + 0.55 * tone) >= pick(col, row))
    out[y0:y1, x0:x1][lit] = 0.55 + 0.35 * tone


def _speck(out: np.ndarray, p: dict, x: float, y: float, z: float) -> None:
    """One plankton. Same size as speck() in life.js."""
    h, w = out.shape
    cell = p["cell"]
    side = max(1, int(1.4 * 0.0032 * _near(z) * h / cell + 0.5)) * cell
    x0, y0 = int(x * h / cell) * cell, int(y * h / cell) * cell
    out[y0:min(h, y0 + side), x0:min(w, x0 + side)] = 0.18 + 0.60 * z


def render(p: dict, w: int, h: int) -> np.ndarray:
    out = np.zeros((h, w), np.float32)
    for x, y, z, _ in p["plankton"]:
        _speck(out, p, x, y, z)
    for a in sorted(p["animals"], key=lambda i: i["z"]):     # near ones in front
        _draw(out, p, a)
    return out
