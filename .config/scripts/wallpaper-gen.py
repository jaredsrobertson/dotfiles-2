#!/usr/bin/env python3
"""wallpaper-gen.py — render a generated wallpaper design.

    wallpaper-gen.py SEED WIDTH HEIGHT OUT PARAMS

1-3 soft metaball blobs with contour rings outside them. Every pixel is a
blend bg -> accent, so the design is saved as an 8-bit indexed PNG:
index = blend amount, palette = grey. wallpaper-color.py swaps in the theme
palette (no re-render), so a theme switch only recolors. Every design choice
comes from SEED. Called by wallpaper.sh, which owns seed, cache and size.

The field is computed at half resolution in "distance" form d = 1/sqrt(f)
(about 1 on a blob's edge, growing outward), upscaled, then shaded at full
resolution: edge and rings are anti-aliased by |d - level| / |grad d|.

PARAMS gets the design's numbers as JSON. The animated wallpaper (QuickShell,
components/wallpaper/blobs.frag) draws from them with the same formulas, so
its first frame is this picture: change both together.
"""

import json
import math
import random
import sys

import numpy as np
from PIL import Image

FILL = 0.85          # blob fill strength (accent mixed over bg)
MAX_RINGS = 10


def design(r: random.Random, w: int, h: int) -> dict:
    """All random choices, in screen units (lengths scale with height)."""
    n = 1 + int(r.random() * 3)
    arr = r.choice(["offset", "offset", "edge"] if n == 1
                   else ["cluster", "cluster", "spread", "diagonal", "edge"])
    down = arr == "diagonal" and r.random() < 0.5     # one slope for the whole row
    ax, ay = (0.32 if r.random() < 0.5 else 0.68), 0.35 + r.random() * 0.3
    blobs = []
    for i in range(n):
        rad = h * (0.16 + r.random() * 0.14 if i == 0 else 0.07 + r.random() * 0.10)
        if arr == "cluster":
            cx, cy = w * ax + (r.random() - 0.5) * h * 0.55, h * ay + (r.random() - 0.5) * h * 0.4
        elif arr == "spread":
            cx, cy = w * (0.18 + r.random() * 0.64), h * (0.2 + r.random() * 0.6)
        elif arr == "diagonal":
            t = i / max(1, n - 1)
            cx, cy = w * (0.28 + t * 0.44), h * (0.32 + t * 0.36 if down else 0.68 - t * 0.36)
        elif arr == "edge":
            if i == 0:
                cx, rad = (w * 0.08 if r.random() < 0.5 else w * 0.92), rad * 1.35
            else:
                cx = w * (0.35 + r.random() * 0.3)
            cy = h * (0.25 + r.random() * 0.5)
        else:  # offset
            cx, cy = w * ax, h * ay
        ang, stretch = r.random() * np.pi, 0.85 + r.random() * 0.35
        blobs.append((cx, cy, rad, np.cos(ang), np.sin(ang), stretch))

    m = min(MAX_RINGS, 3 + int(r.random() ** 1.4 * 8))
    spacing = r.choice(["even", "expanding", "contracting", "jitter", "grouped"])
    fade = r.choice(["linear", "steep", "flat", "hold", "soft"])
    fade_k, fade_base = 0.5 + r.random() * 0.4, 0.4 + r.random() * 0.25

    g0, group = 0.1 + r.random() * 0.12, 2 + int(r.random() * 2)
    levels, alphas, d = [], [], 1.0
    for j in range(m):
        if spacing == "even":
            gap = g0
        elif spacing == "expanding":
            gap = g0 * 0.7 * 1.25 ** j
        elif spacing == "contracting":
            gap = g0 * 1.8 * 0.8 ** j
        elif spacing == "jitter":
            gap = g0 * (0.5 + r.random())
        else:  # grouped: tight sets with wider gaps between them
            gap = g0 * 1.9 if j % group == 0 and j > 0 else g0 * 0.4
        d += max(0.03, gap)
        t = j / (m - 1) if m > 1 else 0.0
        a = {"linear": 1 - t * fade_k, "steep": (1 - t) ** 2.2, "flat": 0.8,
             "hold": 1.0 if t < 0.55 else 1 - (t - 0.55) * 2,
             "soft": float(np.exp(-3.2 * t))}[fade]
        levels.append(d)
        alphas.append(max(0.06, fade_base * a))

    return {"blobs": blobs, "levels": np.array(levels, np.float32),
            "alphas": np.array(alphas, np.float32),
            "warp": h * (3 + r.random() * 7) / 360,
            "warp_scale": h * (160 + r.random() * 120) / 360}


def distance_field(p: dict, w: int, h: int) -> np.ndarray:
    """d = 1/sqrt(sum of blob fields) at half resolution, upscaled to w x h."""
    hw, hh = (w + 1) // 2, (h + 1) // 2
    y, x = np.mgrid[0:hh, 0:hw].astype(np.float32) * 2 + 1       # pixel centers
    # Slight bend, so blobs are not perfect ellipses
    amount, k = p["warp"] * 0.5, 3 / p["warp_scale"]
    sx, sy = y * k, x * k
    wx = x + amount * (np.sin(sx) + 0.5 * np.sin(sy * 1.7 + 1.7))
    wy = y + amount * (np.sin(sy + 1.7) + 0.5 * np.sin(sx * 1.7))
    f = np.zeros_like(x)
    for cx, cy, rad, c, sn, st in p["blobs"]:
        dx, dy = wx - cx, wy - cy
        u, v = (dx * c + dy * sn) / st, (-dx * sn + dy * c) * st
        f += rad * rad / (u * u + v * v + 1)
    d = 1 / np.sqrt(f)
    return np.asarray(Image.fromarray(d, "F").resize((w, h), Image.BILINEAR))


def params(p: dict, w: int, h: int) -> dict:
    return {"w": w, "h": h,
            "blobs": [{"x": float(x), "y": float(y), "r": float(r),
                       "angle": math.atan2(s, c), "stretch": float(st)}
                      for x, y, r, c, s, st in p["blobs"]],
            "levels": p["levels"].tolist(), "alphas": p["alphas"].tolist(),
            "warp": p["warp"], "warpScale": p["warp_scale"]}


def render(p: dict, w: int, h: int, out: str) -> None:
    d = distance_field(p, w, h)

    gy, gx = np.gradient(d)
    grad = np.hypot(gx, gy) + 1e-6

    # Blob fill, anti-aliased edge at d = 1
    alpha = np.clip(0.5 + (1 - d) / grad, 0, 1) * FILL

    # Rings outside the blob: nearest level, pixel distance to it
    lv, al = p["levels"], p["alphas"]
    idx = np.searchsorted(lv, d)
    lo, hi = np.clip(idx - 1, 0, len(lv) - 1), np.clip(idx, 0, len(lv) - 1)
    dlo, dhi = np.abs(d - lv[lo]), np.abs(d - lv[hi])
    near = np.where(dlo < dhi, lo, hi)
    half_width = 1.1 * h / 1080       # line half-width in px, scales with screen
    ring = al[near] * np.clip(1 - np.minimum(dlo, dhi) / grad / half_width, 0, 1)
    alpha = np.maximum(alpha, np.where(d > 1, ring, 0))

    img = Image.fromarray(np.rint(alpha * 255).astype(np.uint8), "L").convert("P")
    img.putpalette([v for i in range(256) for v in (i, i, i)])
    img.save(out, "PNG", compress_level=1)


def main() -> None:
    if len(sys.argv) != 6:
        sys.exit("usage: wallpaper-gen.py SEED WIDTH HEIGHT OUT PARAMS")
    seed, w, h = map(int, sys.argv[1:4])
    out, params_out = sys.argv[4:]
    p = design(random.Random(seed), w, h)
    render(p, w, h, out)
    with open(params_out, "w") as f:
        json.dump(params(p, w, h), f)


if __name__ == "__main__":
    main()
