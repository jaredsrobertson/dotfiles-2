"""Contours: lines of equal height over slow hills, like a map.

The height is a sum of four waves, so its slope is exact and lines keep an even
width: distance = |height - level| / slope.

Same formulas as quickshell/components/wallpaper/ContourView.qml (motion) and
contours.frag (picture): change both. Lengths are in screen heights.
"""

import math
import random

import numpy as np

LINE = 3.2 / 1080    # line width, x screen height
LEVELS = 2.2         # lines per unit of height


def design(r: random.Random, w: int, h: int) -> dict:
    return {"line": h * LINE, "phase": [r.uniform(0, 2 * math.pi) for _ in range(4)]}


def params(p: dict, w: int, h: int) -> dict:
    return {"effect": "contours", "w": w, "h": h, **p}


def render(p: dict, w: int, h: int) -> np.ndarray:
    y = ((np.arange(h, dtype=np.float32) + 0.5) / h)[:, None]
    x = ((np.arange(w, dtype=np.float32) + 0.5) / h)[None, :]
    a, b, c, d = p["phase"]
    height = np.zeros((h, w), np.float32)
    dx, dy = np.zeros_like(height), np.zeros_like(height)
    for size, kx, ky, phase in ((1, 2.3, 0, a), (1, 0, 2.9, b), (0.8, 2.1, 2.1, c), (0.6, 3.4, -3.4, d)):
        angle = x * kx + y * ky + phase
        height += size * np.sin(angle)
        slope = size * np.cos(angle)
        dx += kx * slope
        dy += ky * slope
    level = height * LEVELS
    dist = np.abs(level - np.floor(level + 0.5)) * h / (LEVELS * np.sqrt(dx * dx + dy * dy) + 1e-4)
    s = np.clip((height + 2) / 4.4, 0, 1)                            # higher = brighter
    return np.clip(p["line"] / 2 + 0.5 - dist, 0, 1) * (0.25 + 0.6 * s * s * (3 - 2 * s))
