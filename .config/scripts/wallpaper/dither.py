"""Dither: one soft shape drawn in dots of a single tone.

    tide     a band that rises, falls and rolls sideways
    moon     a sphere on a wide orbit, near and far, its light slowly swinging
    ribbon   a sharp fold with a tail that dissolves

A look is a density per dot (0..1), compared with a tile of blue noise: evenly
spread, no visible grid. The tile is quickshell/components/wallpaper/noise.png,
used here and by the shader.

Same formulas as quickshell/components/wallpaper/dither.js (motion) and
dither.frag (picture): change both. Lengths are in screen heights.
"""

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image

DOTS = {"tide": 3 / 1600, "moon": 2 / 1600, "ribbon": 2 / 1600}     # dot size
STRENGTH = 0.72      # tone of a dot, accent over background
NOISE = Path(__file__).parents[2] / "quickshell/components/wallpaper/noise.png"


def design(r: random.Random, w: int, h: int, look: str) -> dict:
    def phases() -> list[float]:
        return [r.uniform(0, 2 * math.pi) for _ in range(3)]

    return {"look": look, "cell": max(1, round(h * DOTS[look])),
            "swell": phases(), "width": phases(), "phase": phases()}


def params(p: dict, w: int, h: int) -> dict:
    return {"effect": "dither", "w": w, "h": h, **p}


def _swell(x: np.ndarray, phase: list) -> np.ndarray:
    """Three slow waves that never line up, -1..1."""
    a, b, c = phase
    return 0.5 * np.sin(x * 2.1 + a) + 0.3 * np.sin(x * 3.7 + b) + 0.2 * np.sin(x * 6.1 + c)


def _moon(p: dict, aspect: float) -> tuple[float, float, float]:
    """Center and radius. The orbit is a circle seen at a low angle: an ellipse,
    lower or higher at its near end, and a little askew."""
    angle, side = p["phase"][0], math.sin(p["phase"][1])
    near = 1 / (1 - 0.25 * math.sin(angle))
    along = (aspect / 2 - 0.25) * math.cos(angle) * near
    across = math.copysign(0.12 + 0.12 * abs(side), side) * math.sin(angle) * near
    roll = 0.3 * math.sin(p["swell"][0])
    return (aspect / 2 + along * math.cos(roll) - across * math.sin(roll),
            0.5 + along * math.sin(roll) + across * math.cos(roll), 0.25 * near)


def _density(p: dict, x: np.ndarray, y: np.ndarray, aspect: float) -> np.ndarray:
    phase = p["phase"]
    if p["look"] == "tide":
        level = 0.56 + 0.11 * math.sin(phase[0]) + 0.12 * _swell(x, p["swell"])
        return 0.85 * np.clip((y - level) / 0.52, 0, 1) ** 1.25
    if p["look"] == "moon":
        cx, cy, radius = _moon(p, aspect)
        qx, qy = (x - cx) / radius, (y - cy) / radius
        angle = 1.9 * math.sin(phase[2])
        light = np.array([math.sin(angle), -0.35, math.cos(angle)]) / math.hypot(1, 0.35)
        rr = qx * qx + qy * qy
        lit = qx * light[0] + qy * light[1] + np.sqrt(np.maximum(1 - rr, 0)) * light[2]
        return np.where(rr < 1, 0.95 * np.maximum(lit, 0) ** 1.3, 0)
    edge = 0.42 + 0.20 * _swell(x * 0.9, p["swell"])
    q = (y - edge) / (0.26 + 0.12 * _swell(x * 0.7, p["width"]))
    return np.where(q < 0, 0, 0.8 * np.exp(-2.6 * q * q))


def render(p: dict, w: int, h: int) -> np.ndarray:
    cell = p["cell"]
    rows, cols = -(-h // cell), -(-w // cell)
    y = ((np.arange(rows, dtype=np.float32) + 0.5) * cell / h)[:, None]
    x = ((np.arange(cols, dtype=np.float32) + 0.5) * cell / h)[None, :]
    noise = (np.asarray(Image.open(NOISE), np.float32) + 0.5) / 256
    size = noise.shape[0]
    noise = np.tile(noise, (rows // size + 1, cols // size + 1))[:rows, :cols]
    dots = np.where(_density(p, x, y, w / h) > noise, STRENGTH, 0)
    return dots.repeat(cell, 0).repeat(cell, 1)[:h, :w]
