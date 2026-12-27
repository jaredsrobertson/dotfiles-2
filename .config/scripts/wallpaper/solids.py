"""Solids: 1-3 plain geometric bodies, each a wireframe or low poly. A design can
have one finish or both, one shape or several.

A body is convex, so it is only a list of face planes. Seen straight on (no
perspective) a plane's depth is linear on screen: the visible face at a pixel
is the deepest of the planes that face the viewer, and an edge is where two
depths tie, at an exact distance in pixels. That gives lines of even width
with square corners, without any mesh.

The picture is the layout at t = 0, where no body covers another. From there
they drift freely; solids.js moves them, and later ones pass in front.

Same formulas as quickshell/components/wallpaper/solids.js (projection) and
solids.frag (picture): change both. Shapes are defined only here; QuickShell
gets their faces and edges in the design.
"""

import math
import random
from itertools import combinations

import numpy as np

LINE = 5 / 1080      # line width, x screen height
BACK = 0.28          # strength of edges on the far side
SEAM = 0.6           # low poly: gap between faces, x line width
TONES = 5            # low poly: tones between background and accent
FALLOFF = 0.16       # low poly: tone change across a body
DITHER = 800         # low poly: dither cells per screen height, whole pixels
MARGIN = 0.05        # free space around a body's place, x screen height
LIGHT = (-0.6, -0.7, -0.4)
MIN_SLOPE = 1e-3     # faces seen exactly edge-on
SAME_SHAPE = 0.4     # share of designs with one shape only

PHI = (1 + math.sqrt(5)) / 2


# ---- Shapes: corners on the unit sphere ----

def _signs(*v: float) -> list[tuple]:
    out = [()]
    for c in v:
        out = [(*p, s) for p in out for s in ((c, -c) if c else (0.0,))]
    return out


SHAPES = {        # at most 12 faces: solids.frag has room for no more
    "tetrahedron": [(1, 1, 1), (1, -1, -1), (-1, 1, -1), (-1, -1, 1)],
    "cube": _signs(1, 1, 1),
    "octahedron": _signs(1, 0, 0) + _signs(0, 1, 0) + _signs(0, 0, 1),
    "dodecahedron": _signs(1, 1, 1) + _signs(0, 1 / PHI, PHI) + _signs(1 / PHI, PHI, 0) + _signs(PHI, 0, 1 / PHI),
}


def hull(corners: list[tuple]) -> tuple[list, list]:
    """Faces [nx, ny, nz, distance] and edges [face, face] of a convex body."""
    v = np.array(corners, float)
    v /= np.linalg.norm(v, axis=1)[:, None]
    faces: dict[frozenset, list] = {}
    for a, b, c in combinations(v, 3):
        n = np.cross(b - a, c - a)
        size = np.linalg.norm(n)
        if size < 1e-6:
            continue
        n /= size
        side = v @ n - a @ n
        if side.max() > 1e-6:
            n, side = -n, -side
        if side.max() < 1e-6:
            faces[frozenset(np.flatnonzero(side > -1e-6).tolist())] = [*n.tolist(), float(a @ n)]
    edges = [[i, j] for (i, p), (j, q) in combinations(enumerate(faces), 2) if len(p & q) == 2]
    return list(faces.values()), edges


# ---- Design ----

def _turn(axis: list, angle: float) -> np.ndarray:
    x, y, z = axis
    c, s, k = math.cos(angle), math.sin(angle), 1 - math.cos(angle)
    return np.array([[c + x * x * k, x * y * k - z * s, x * z * k + y * s],
                     [y * x * k + z * s, c + y * y * k, y * z * k - x * s],
                     [z * x * k - y * s, z * y * k + x * s, c + z * z * k]])


def _axis(r: random.Random, flat: float) -> list[float]:
    """Random direction; flat < 1 leans it into the screen plane."""
    v = [r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1) * flat]
    size = math.hypot(*v) or 1
    return [c / size for c in v]


def _finishes(r: random.Random, n: int) -> list[bool]:
    """Wireframe or not, per body: all, none or a real mix, equally often."""
    kind = r.choice(["wire", "poly", "mix"] if n > 1 else ["wire", "poly"])
    if kind != "mix":
        return [kind == "wire"] * n
    wires = r.randrange(1, n)
    return r.sample([True] * wires + [False] * (n - wires), n)


def design(r: random.Random, w: int, h: int) -> dict:
    n = r.choice([1, 2, 2, 3, 3])
    sizes = [[(0.27, 0.34)], [(0.20, 0.27), (0.11, 0.17)],
             [(0.17, 0.22), (0.10, 0.14), (0.09, 0.13)]][n - 1]
    radii = [h * r.uniform(*s) for s in sizes]
    r.shuffle(radii)

    # Every body starts in a column of its own: apart
    margin = h * MARGIN
    room = sum(2 * (rad + margin) for rad in radii)
    scale = min(1, 0.85 * w / room)
    radii, margin, room = [rad * scale for rad in radii], margin * scale, room * scale

    names = list(SHAPES)
    shapes = [r.choice(names)] * n if r.random() < SAME_SHAPE else r.sample(names, n)
    solids, left = [], 0.0
    for shape, wire, rad in zip(shapes, _finishes(r, n), radii):
        column = w * 2 * (rad + margin) / room
        free = [column / 2 - rad - margin, h / 2 - rad - margin]
        center, left = left + column / 2, left + column
        faces, edges = hull(SHAPES[shape])
        solids.append({
            "x": center + free[0] * r.uniform(-0.8, 0.8),
            "y": h / 2 + free[1] * r.uniform(-0.6, 0.6),
            "r": rad, "wire": wire,
            "faces": faces, "edges": edges,
            "rot": _turn(_axis(r, 1), r.uniform(0, 2 * math.pi)).tolist(),
            # Two turns at once, periods in seconds: tumbling
            "spin": [{"axis": _axis(r, 0.3), "period": r.choice([-1, 1]) * r.uniform(60, 90)},
                     {"axis": _axis(r, 1), "period": r.choice([-1, 1]) * r.uniform(90, 140)}],
        })
    # Largest in front. Golden angle: paths of the bodies spread out
    solids.sort(key=lambda s: s["r"])
    start = r.uniform(0, 2 * math.pi)
    for i, s in enumerate(solids):
        s["phase"] = (start + i * 2.4) % (2 * math.pi)
    return {"line": h * LINE, "cell": max(1, round(h / DITHER)), "solids": solids}


def params(p: dict, w: int, h: int) -> dict:
    return {"effect": "solids", "w": w, "h": h, **p}


# ---- Picture ----

def project(s: dict) -> tuple[np.ndarray, np.ndarray]:
    """Planes [slope x, slope y, depth, +1 near / -1 far] and the outline's
    lines [nx, ny, offset], in pixels from the body's center."""
    f = np.array(s["faces"])
    n = f[:, :3] @ np.array(s["rot"]).T
    near = n[:, 2] <= 0                                          # z points away from the viewer
    nz = np.where(near, np.minimum(n[:, 2], -MIN_SLOPE), np.maximum(n[:, 2], MIN_SLOPE))
    planes = np.stack([-n[:, 0] / nz, -n[:, 1] / nz, f[:, 3] / nz * s["r"], np.where(near, 1, -1)], 1)
    outline = []
    for i, j in s["edges"]:
        if near[i] != near[j]:
            d = (planes[i] - planes[j])[:3] * planes[i, 3]
            outline.append(d / math.hypot(d[0], d[1]))
    return planes.astype(np.float32), np.array(outline, np.float32)


def _shade(face: np.ndarray, x: np.ndarray, y: np.ndarray, r: float) -> np.ndarray:
    """One tone per face, falling off across the body, away from the light."""
    lx, ly, lz = np.array(LIGHT) / math.hypot(*LIGHT)
    size = np.sqrt(face[0] ** 2 + face[1] ** 2 + 1)
    light = 0.5 + 0.5 * (face[0] * lx + face[1] * ly - lz) / size
    return 0.24 + 0.62 * light * light + FALLOFF * (x * lx + y * ly) / r


def _bayer(x: np.ndarray, y: np.ndarray) -> np.ndarray:
    """4x4 ordered dither threshold (0..1) of a cell."""
    def two(x: np.ndarray, y: np.ndarray) -> np.ndarray:
        return np.mod(x * 0.5 + y * y * 0.75, 1)
    x, y = np.mod(x, 4), np.mod(y, 4)
    return two(np.floor(x / 2), np.floor(y / 2)) / 4 + two(x, y) + 1 / 32


def _dither(a: np.ndarray, x: np.ndarray, y: np.ndarray, cell: int) -> np.ndarray:
    """Few tones, mixed in a pattern fixed to the screen. Never down to the
    background, or the darkest faces would dissolve in it."""
    t = _bayer(np.floor(x / cell), np.floor(y / cell))
    return np.clip(np.floor(a * TONES + t), 1, TONES) / TONES


def _draw(s: dict, half: float, cell: int, x: np.ndarray, y: np.ndarray) -> np.ndarray:
    planes, outline = project(s)
    out = np.max([a * x + b * y + c for a, b, c in outline], 0)  # px outside the outline
    depth = [a * x + b * y + c for a, b, c, _ in planes]

    def pick(side: int) -> np.ndarray:
        """Visible face of one side: slope x, slope y, depth."""
        best = np.full_like(x, -np.inf)
        face = np.zeros((3, *x.shape), np.float32)
        for (a, b, _, sd), t in zip(planes, depth):
            if sd == side:
                hit = t * side > best
                best[hit] = (t * side)[hit]
                face[0][hit], face[1][hit], face[2][hit] = a, b, t[hit]
        return face

    def edge(face: np.ndarray) -> np.ndarray:
        """Distance to the face's nearest edge."""
        best = np.full_like(x, 1e6)
        for (a, b, _, sd), t in zip(planes, depth):
            slope = np.hypot(face[0] - a, face[1] - b)
            dt = face[2] - t
            d = np.where(slope + np.abs(dt) < 1e-4, 1e6, sd * dt / np.maximum(slope, 1e-6))
            best = np.minimum(best, d)
        return best

    def line(d: np.ndarray, width: float = half) -> np.ndarray:
        return np.clip(width + 0.5 - d, 0, 1)

    front = pick(1)
    if s["wire"]:
        inside = np.maximum(line(edge(front)), BACK * line(edge(pick(-1))))
        return np.where(out > 0, line(out), inside)
    # Faces stand apart by a gap in the background color
    a = _dither(_shade(front, x, y, s["r"]), x + s["x"], y + s["y"], cell)
    return np.clip(0.5 - out, 0, 1) * (1 - line(edge(front), half * SEAM)) * a


def render(p: dict, w: int, h: int) -> np.ndarray:
    alpha = np.zeros((h, w), np.float32)
    half = p["line"] / 2
    for s in p["solids"]:
        reach = s["r"] + p["line"] * 2
        x0, x1 = max(0, int(s["x"] - reach)), min(w, int(s["x"] + reach) + 1)
        y0, y1 = max(0, int(s["y"] - reach)), min(h, int(s["y"] + reach) + 1)
        y, x = np.mgrid[y0:y1, x0:x1].astype(np.float32) + 0.5   # pixel centers
        alpha[y0:y1, x0:x1] = _draw(s, half, p["cell"], x - s["x"], y - s["y"])
    return alpha
