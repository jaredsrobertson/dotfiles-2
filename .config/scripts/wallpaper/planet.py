"""Planet: a planet over two thirds of the screen, and its moon.

The moon passes in front and drops its shadow on the planet, then goes behind and
into the planet's shadow. Designs differ in surface and finish:

    surface  plain, banded, patchy
    finish   dots, smooth, flat (five tones)

Same formulas as quickshell/components/wallpaper/planet.js (motion) and
planet.frag (picture): change both. Lengths are in screen heights; the moon's
place is in planet radii, z toward the viewer.
"""

import math
import random

import numpy as np

from .dots import DOT, enlarge, grid, pick, stars

COVER = 0.66         # share of the screen the planet fills
# Flat tones only on a plain surface: any pattern breaks them into scraps
LOOKS = [("plain", "dots"), ("plain", "smooth"), ("plain", "flat"),
         ("banded", "dots"), ("banded", "smooth"), ("patchy", "dots"), ("patchy", "smooth")]


def _radius(aspect: float, x: float, y: float) -> float:
    """Of a disc at x, y that covers COVER of the screen."""
    px, py = np.meshgrid((np.arange(160) + 0.5) / 160 * aspect, (np.arange(100) + 0.5) / 100)
    return float(np.quantile(np.hypot(px - x, py - y), COVER))


def design(r: random.Random, w: int, h: int) -> dict:
    surface, finish = r.choice(LOOKS)
    aspect, side, up = w / h, r.choice([-1, 1]), r.choice([-1, 1])
    x, y = aspect * (0.5 + side * r.uniform(0.20, 0.30)), 0.5 + up * r.uniform(0.18, 0.32)
    return {
        "cell": max(1, round(h * DOT)), "surface": surface, "finish": finish,
        "x": x, "y": y, "r": _radius(aspect, x, y), "side": side,
        "light": r.choice([-0.75, 0.75]),                    # away from the free part of the screen
        "swing": r.uniform(0, 2 * math.pi), "turn": r.uniform(0, 2 * math.pi),
        "orbit": r.uniform(-0.4, 1.8), "skew": r.uniform(-0.25, 0.25),      # starts in view
        "salt": r.randrange(64),
    }


def params(p: dict, w: int, h: int) -> dict:
    return {"effect": "planet", "w": w, "h": h, **p}


def _unit(v: list) -> list:
    size = math.hypot(*v)
    return [i / size for i in v]


def _cross(a: list, b: list) -> list:
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def _scene(p: dict, aspect: float) -> tuple:
    """Light, moon (x, y, z, radius) and the planet's own axes."""
    free = math.atan2(0.5 - p["y"], aspect / 2 - p["x"])
    angle = free + p["light"] + 0.25 * math.sin(p["swing"])
    light = _unit([math.cos(angle), math.sin(angle), 0.62])

    o = p["orbit"] - 0.65 * math.sin(p["orbit"] - 0.6)
    a, b, z = 1.26 * math.cos(o), 1.26 * 0.34 * math.sin(o), 1.26 * 0.94 * math.sin(o)
    near, k = 1 / (1 - 0.16 * z), free + p["skew"]
    moon = ((a * math.cos(k) - b * math.sin(k)) * near, (a * math.sin(k) + b * math.cos(k)) * near, z, 0.115 * near)

    up = _unit([0.35 * p["side"], 1, 0.25])
    east = _unit(_cross(up, [0, 0, 1]))
    south, c, s = _cross(east, up), math.cos(p["turn"]), math.sin(p["turn"])
    return light, moon, [
        [e * c + f * s for e, f in zip(east, south)], up, [f * c - e * s for e, f in zip(east, south)]]


def _dot(v: list, n: np.ndarray) -> np.ndarray:
    return v[0] * n[0] + v[1] * n[1] + v[2] * n[2]


def _shadow(at: tuple, ball: tuple, radius: float, light: list) -> np.ndarray:
    """0 where the ball keeps the light off the surface point."""
    d = [ball[i] - at[i] for i in range(3)]
    b = _dot(light, d)
    dist = np.sqrt(np.maximum(d[0] ** 2 + d[1] ** 2 + d[2] ** 2 - b * b, 0))
    s = np.clip((dist / radius - 0.82) / 0.30, 0, 1)
    return np.where(b < 0, 1, s * s * (3 - 2 * s))


def _surface(kind: str, x: np.ndarray, y: np.ndarray, z: np.ndarray) -> np.ndarray:
    if kind == "banded":
        return np.sin(17 * y + 3 * np.sin(5 * y) + 0.45 * np.sin(5 * x + 11 * y))
    return np.clip(3 * (np.sin(6.3 * x + 1.7 * np.sin(4.9 * z)) + np.sin(7.1 * y + 1.3 * np.sin(5.7 * x))
                        + 0.5 * np.sin(15 * z + 11 * y)), -1, 1)


def render(p: dict, w: int, h: int) -> np.ndarray:
    dots = p["finish"] == "dots"
    cell = p["cell"] if dots else 1
    col, row = grid(w, h, cell)
    radius = p["r"]
    light, (mx, my, mz, mr), axes = _scene(p, w / h)
    x, y = ((col + 0.5) * cell / h - p["x"]) / radius, ((row + 0.5) * cell / h - p["y"]) / radius
    u, v = (x - mx) / mr, (y - my) / mr
    front = mz > 0

    def cover(distance: np.ndarray, size: float) -> np.ndarray:
        return np.clip((size - distance) * h + 0.5, 0, 1)

    n = (x, y, np.sqrt(np.maximum(1 - x * x - y * y, 0)))
    a = 0.82 * np.maximum(_dot(light, n), 0)
    if front:
        a = a * _shadow(n, (mx, my, mz), mr, light)
    if p["surface"] != "plain":
        a = a * (0.76 + 0.24 * _surface(p["surface"], *(_dot(axis, n) for axis in axes)))

    m = (u, v, np.sqrt(np.maximum(1 - u * u - v * v, 0)))
    b = np.maximum(_dot(light, m), 0) ** 0.7
    if not front:
        b = b * _shadow((mx + mr * m[0], my + mr * m[1], mz + mr * m[2]), (0, 0, 0), 1, light)

    planet, far = cover(np.hypot(x, y) * radius, radius), np.hypot(u, v) * mr * radius
    moon = cover(far, mr * radius)
    if front:                                                # dark gap around the moon
        a = a * planet * (1 - cover(far, mr * radius + 0.007))
        a = a + (b - a) * moon
    else:
        b = b * moon
        a = b + (a - b) * planet

    if dots:
        a = np.where(a > pick(col, row), 0.80, 0)
    elif p["finish"] == "flat":
        f = 5 * a
        dy, dx = np.gradient(f)
        width = np.clip(np.abs(dx) + np.abs(dy), 1e-4, 0.5)
        a = (np.floor(f) + np.clip((np.mod(f, 1) - 1 + width) / width, 0, 1)) / 5
    else:
        a = a + (pick(col, row) - 0.5) * 0.012               # hides color steps
    sky = (planet == 0) & (moon == 0)
    # Stars keep to their dots, whatever the finish
    size = p["cell"] // cell
    return enlarge(np.where(sky, stars(np.floor(col / size), np.floor(row / size), p["salt"]), np.clip(a, 0, 1)), w, h, cell)
