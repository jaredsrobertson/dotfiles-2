"""Planet: a planet over two thirds of the screen, and its moon.

The moon passes in front and drops its shadow on the planet, then goes behind and
into the planet's shadow. Designs differ in surface and finish:

    surface  plain or striped; stripes and the gaps between them vary in width
    finish   dots or smooth

Same formulas as quickshell/components/wallpaper/planet.js (motion) and
planet.frag (picture): change both. Lengths are in screen heights; the moon's
place is in planet radii, z toward the viewer.
"""

import math
import random

import numpy as np

from .dots import DOT, enlarge, grid, pick, stars

COVER = 0.66         # share of the screen the planet fills


def _stripes(r: random.Random) -> list[float]:
    """Density, how much it varies, over what distance, two phases. Empty = plain."""
    if r.random() < 0.5:
        return []
    density, change = r.uniform(15, 24), r.uniform(5, 8)
    return [density, r.uniform(0.70, 0.88) * density / change, change, r.uniform(0, 2 * math.pi), r.uniform(0, 2 * math.pi)]


def _radius(aspect: float, x: float, y: float) -> float:
    """Of a disc at x, y that covers COVER of the screen."""
    px, py = np.meshgrid((np.arange(160) + 0.5) / 160 * aspect, (np.arange(100) + 0.5) / 100)
    return float(np.quantile(np.hypot(px - x, py - y), COVER))


def design(r: random.Random, w: int, h: int) -> dict:
    aspect, side, up = w / h, r.choice([-1, 1]), r.choice([-1, 1])
    x, y = aspect * (0.5 + side * r.uniform(0.20, 0.30)), 0.5 + up * r.uniform(0.18, 0.32)
    return {
        "cell": max(1, round(h * DOT)), "finish": r.choice(["dots", "smooth"]), "stripes": _stripes(r),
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
    """Light, moon (x, y, z, radius), and the planet's directions across and along its axis."""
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
        [e * c + f * s for e, f in zip(east, south)], up]


def _dot(v: list, n: np.ndarray) -> np.ndarray:
    return v[0] * n[0] + v[1] * n[1] + v[2] * n[2]


def _shadow(at: tuple, ball: tuple, radius: float, light: list) -> np.ndarray:
    """0 where the ball keeps the light off the surface point."""
    d = [ball[i] - at[i] for i in range(3)]
    b = _dot(light, d)
    dist = np.sqrt(np.maximum(d[0] ** 2 + d[1] ** 2 + d[2] ** 2 - b * b, 0))
    s = np.clip((dist / radius - 0.82) / 0.30, 0, 1)
    return np.where(b < 0, 1, s * s * (3 - 2 * s))


def _striped(p: list, x: np.ndarray, y: np.ndarray) -> np.ndarray:
    density, amount, change, first, second = p
    wave = np.sin(density * y + amount * np.sin(change * y + first) + 0.45 * np.sin(5 * x + 11 * y))
    return np.clip(1.5 * (wave + 0.55 * np.sin(4.3 * y + second)), -1, 1)       # the last part: stripe or gap wider


def render(p: dict, w: int, h: int) -> np.ndarray:
    dots = p["finish"] == "dots"
    cell = p["cell"] if dots else 1
    col, row = grid(w, h, cell)
    radius = p["r"]
    light, (mx, my, mz, mr), axes = _scene(p, w / h)
    x, y = ((col + 0.5) * cell / h - p["x"]) / radius, ((row + 0.5) * cell / h - p["y"]) / radius
    front = mz > 0

    def cover(distance: np.ndarray, size: float) -> np.ndarray:
        return np.clip((size - distance) * h + 0.5, 0, 1)

    far = x * x + y * y
    planet = cover(np.sqrt(far) * radius, radius)
    n = (x, y, np.sqrt(np.maximum(1 - far, 0)))
    a = 0.82 * np.maximum(_dot(light, n), 0)
    lit = (a > 0) & (planet > 0)
    spot = tuple(i[lit] for i in n)
    if front:
        a[lit] *= _shadow(spot, (mx, my, mz), mr, light)
    if p["stripes"]:
        a[lit] *= 0.74 + 0.26 * _striped(p["stripes"], *(_dot(axis, spot) for axis in axes))
    a *= planet

    # The moon, in the square around it
    reach = mr + 0.02 / radius
    left, right = (int(np.clip(((mx + i) * radius + p["x"]) * h / cell, 0, x.shape[1])) for i in (-reach, reach))
    top, bottom = (int(np.clip(((my + i) * radius + p["y"]) * h / cell, 0, x.shape[0])) for i in (-reach, reach))
    box = slice(top, bottom + 1), slice(left, right + 1)
    u, v = (x[box] - mx) / mr, (y[box] - my) / mr
    far = u * u + v * v
    m = (u, v, np.sqrt(np.maximum(1 - far, 0)))
    b = np.maximum(_dot(light, m), 0) ** 0.7
    far = np.sqrt(far) * mr * radius
    moon = cover(far, mr * radius)
    if front:                                                # dark gap around the moon
        a[box] *= 1 - cover(far, mr * radius + 0.007)
        a[box] += (b - a[box]) * moon
    else:
        b *= moon * _shadow((mx + mr * m[0], my + mr * m[1], mz + mr * m[2]), (0, 0, 0), 1, light)
        a[box] += b * (1 - planet[box])

    if dots:
        a = np.where(a > pick(col, row), 0.80, 0)
    else:
        a = np.clip(a + (pick(col, row) - 0.5) * 0.012, 0, 1)        # hides color steps
    sky = planet == 0
    sky[box] &= moon == 0
    # Stars keep to their dots, whatever the finish
    field = enlarge(stars(*grid(w, h, p["cell"]), p["salt"]), w, h, p["cell"] // cell)[:a.shape[0], :a.shape[1]]
    return enlarge(np.where(sky, field, a), w, h, cell)
