"""Galaxy: a tilted spiral in fine dots.

The center is a bright ball, from a small point to a wide bulge: round from every
side, and the arms start at its rim. Designs differ in that, the number of arms,
how tight they wind, clumps, size, place and tilt: most are seen from near the
edge. The disc turns, tilts and rolls; single dots blink. The larger sparkles exist only in the moving version, and none is lit at
t = 0.

Same formulas as quickshell/components/wallpaper/galaxy.js (motion) and
galaxy.frag (picture): change both. Lengths are in screen heights.
"""

import math
import random

import numpy as np

from .dots import DOT, enlarge, grid, pick, stars

LIT = 0.80           # tone of a dot


def design(r: random.Random, w: int, h: int) -> dict:
    arms = r.choice([2, 2, 2, 3, 3, 4])
    turn = 2 * math.pi
    return {
        "cell": max(1, round(h * DOT)),
        "x": w / h * r.uniform(0.40, 0.60), "y": r.uniform(0.45, 0.55),
        "arms": arms, "wind": r.uniform(2.1, 3.8) if arms == 2 else r.uniform(1.7, 2.9),
        "bulge": r.triangular(0.022, 0.085, 0.040),           # radius of the ball in the center
        "sharp": r.random(), "clumps": r.uniform(0.12, 0.34), "disc": r.uniform(1.05, 1.35),
        "way": r.choice([-1, 1]), "roll": r.uniform(-0.7, 0.7),
        "tilt": r.triangular(1.00, 1.36, 1.34),               # 0 = from above, pi/2 = the edge
        "phase": [r.uniform(0, turn) for _ in range(3)],      # tilt, roll, clumps
        "salt": r.randrange(64),
    }


def params(p: dict, w: int, h: int) -> dict:
    return {"effect": "galaxy", "w": w, "h": h, **p}


def render(p: dict, w: int, h: int) -> np.ndarray:
    cell, disc, phase = p["cell"], p["disc"], p["phase"]
    col, row = grid(w, h, cell)
    dx, dy = (col + 0.5) * cell / h - p["x"], (row + 0.5) * cell / h - p["y"]
    roll, tilt = p["roll"] + 0.40 * math.sin(phase[1]), p["tilt"] + 0.12 * math.sin(phase[0])
    qx = math.cos(roll) * dx + math.sin(roll) * dy
    qy = math.cos(roll) * dy - math.sin(roll) * dx
    core = 1 / (1 + 0.6 * (qx * qx + qy * qy) / p["bulge"] ** 2) ** 2
    qy = qy / math.cos(tilt)
    r = np.hypot(qx, qy) + 1e-4
    angle = np.arctan2(qy, qx) * p["way"]

    arm = (0.5 + 0.5 * np.cos(p["arms"] * (angle + p["wind"] * np.log(r)))) ** 2
    arm = arm + (arm * arm - arm) * p["sharp"]
    s = np.clip((r / p["bulge"] - 0.8) / 1.4, 0, 1)
    arm *= s * s * (3 - 2 * s)                               # none inside the ball
    clump = 1 - p["clumps"] + p["clumps"] * np.sin(5 * angle + 31 * r + phase[2]) * np.sin(3 * angle - 23 * r)
    fall = np.maximum(1 - r / disc, 0) ** 3
    density = fall * (0.06 + 1.3 * arm * clump) + 1.2 * core - 0.022
    lit = (r < 0.74 * disc) & (density > pick(col, row))

    chance = pick(col * 5 + p["salt"], row * 9 + 17)         # one dot in 25 blinks
    blink = np.where(chance < 0.04, (0.5 + 0.5 * np.sin(col * 0.7 + row * 1.3)) ** 8, 0)
    return enlarge(np.where(lit, np.minimum(LIT + 0.7 * core + 1.1 * blink, 1.9), stars(col, row, p["salt"])), w, h, cell)
