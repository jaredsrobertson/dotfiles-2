"""Life: a calm pond. Round grazers eat drifting plankton and divide, tailed
hunters eat grazers. Depth is faked: far ones are smaller, dimmer, slower.

Grazers and hunters each have a look of their own: smooth, dots or pixels.
Plankton goes with the grazers. This module makes the first moment;
quickshell/components/wallpaper/life.js lives on from there.

Same formulas as life.js (place(), sizes) and life.frag (picture): change both.
Lengths are in screen heights, depth is 0 far .. 1 near.
"""

import math
import random

import numpy as np

from .dots import DOT, pick

LOOKS = ("smooth", "dots", "pixels")
PIXEL = 1 / 210          # large pixels, screen heights
CROWD = {"grazers": 12, "hunters": 2}
# What a kind is like in one design: size, pace, length, wobble
GRAZER = ((0.033, 0.044), (0.85, 1.20), (1.00, 1.30), (0.03, 0.10))
HUNTER = ((0.045, 0.057), (0.90, 1.15), (1.00, 1.35), (0.70, 1.30))


def design(r: random.Random, w: int, h: int) -> dict:
    turn = 2 * math.pi

    def animal(kind: list[float], life: tuple[int, int]) -> dict:
        end = r.uniform(*life)
        return {"x": r.uniform(0, w / h), "y": r.random(), "z": r.random(), "angle": r.uniform(0, turn),
                "energy": r.uniform(0.35, 0.65), "beat": r.uniform(0, turn), "age": end * r.uniform(0, 0.6), "end": end,
                "gene": [v * r.uniform(0.9, 1.1) for v in kind]}

    grazer, hunter = ([r.uniform(*i) for i in kind] for kind in (GRAZER, HUNTER))
    return {
        "seed": r.randrange(1 << 30), "room": r.randint(17, 23),     # grazers the pond can feed
        "looks": [r.choice(LOOKS), r.choice(LOOKS)], "kinds": [grazer, hunter],
        "cells": {"smooth": 1, "dots": max(1, round(h * DOT)), "pixels": max(1, round(h * PIXEL))},
        "plankton": [[r.uniform(0, w / h), r.random(), r.random(), r.uniform(0, turn)] for _ in range(r.randint(130, 160))],
        "grazers": [animal(grazer, (600, 1300)) for _ in range(CROWD["grazers"])],
        "hunters": [animal(hunter, (1200, 2400)) for _ in range(CROWD["hunters"])],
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


def _hunter(x: np.ndarray, y: np.ndarray, a: dict) -> tuple[np.ndarray, np.ndarray]:
    _, _, length, wobble = a["gene"]
    x = x / length
    back = np.clip((0.15 - x) / 2, 0, 1)
    y = y - 0.42 * back * np.sin(a["beat"] - 2.6 * x) * wobble
    head = 0.50 * np.sqrt(np.maximum(1 - (x - 0.15) ** 2 / 0.72, 0))
    tail = 0.49 * (0.5 + 0.5 * np.cos(math.pi * np.minimum(1.05 * back, 1))) ** 1.15
    body = 0.8 * (np.abs(y) - np.where(x > 0.15, head, tail) - 0.01)
    body = np.where(x > 1, np.hypot(x - 1, y), np.where(x < -1.85, np.hypot(x + 1.85, y), body))
    return body, np.hypot((x - 0.55) * length, y) - 0.13


def _draw(out: np.ndarray, p: dict, a: dict, hunter: bool) -> None:
    h, w = out.shape
    look = p["looks"][hunter]
    cell, near = p["cells"][look], _near(a["z"])
    radius = a["gene"][0] * near * (1 if hunter else 0.8 + 0.25 * min(a["energy"], 1))
    tone = 0.45 + 0.85 * a["z"] if hunter else 0.18 + 0.70 * a["z"]
    half = radius * 2.1 * (a["gene"][2] if hunter else 1) * h
    x0, x1 = max(0, int(a["x"] * h - half)), min(w, int(a["x"] * h + half) + 1)
    y0, y1 = max(0, int(a["y"] * h - half)), min(h, int(a["y"] * h + half) + 1)
    if x0 >= x1 or y0 >= y1:
        return

    col, row = np.meshgrid(np.arange(x0, x1, dtype=np.float32) // cell, np.arange(y0, y1, dtype=np.float32) // cell)
    x, y = (col + 0.5) * cell / h - a["x"], (row + 0.5) * cell / h - a["y"]
    c, s = math.cos(a["angle"]) / radius, math.sin(a["angle"]) / radius
    d, core = (_hunter if hunter else _grazer)(c * x + s * y, c * y - s * x, a)
    d, core = d * radius, core * radius
    px = cell / h

    if look == "smooth":
        cover = np.clip(0.5 - d / px, 0, 1)
        tone = np.full_like(d, tone)
        if not hunter:                                       # skin brighter than the body
            tone *= 0.55 + 0.45 * _smoothstep(-0.16 * radius - px, -0.16 * radius + px, d)
        tone *= 1 - 0.62 * np.clip(0.5 - core / px, 0, 1)
    elif look == "dots":
        if hunter:
            full = np.where(core < 0, 0, 1 - 0.5 * _smoothstep(-0.45 * radius, 0, d))
        else:
            full = np.where(core < 0, 0.85, 0.16 + 0.84 * _smoothstep(-0.75 * radius, 0, d))
        cover = (d <= 0) & (full * (0.45 + 0.55 * min(tone, 1)) >= pick(col, row))
        tone = 0.55 + 0.35 * min(tone, 1)
    else:
        cover = d <= 0
        inside = 0.3 * tone if hunter else tone
        body = tone if hunter else np.where(d > -1.3 * px, tone, 0.5 * tone)
        tone = np.floor(np.where(core < 0.25 * px, inside, body) * 8 + 0.5) / 8
    under = out[y0:y1, x0:x1]
    under += (tone - under) * cover


def _speck(out: np.ndarray, p: dict, x: float, y: float, z: float) -> None:
    """One plankton. Same sizes as speck() in life.js."""
    h, w = out.shape
    look, radius, tone = p["looks"][0], 0.0032 * _near(z) * h, 0.18 + 0.60 * z
    cell = p["cells"][look]
    if look == "smooth":
        x0, x1 = max(0, int(x * h - radius - 1)), min(w, int(x * h + radius + 2))
        y0, y1 = max(0, int(y * h - radius - 1)), min(h, int(y * h + radius + 2))
        col, row = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        cover = np.clip(radius + 0.5 - np.hypot(col - x * h, row - y * h), 0, 1)
    else:
        side = cell if look == "pixels" else max(1, int(1.4 * radius / cell + 0.5)) * cell
        x0, y0 = int(x * h / cell) * cell, int(y * h / cell) * cell
        x1, y1, cover = min(w, x0 + side), min(h, y0 + side), 1
    under = out[y0:y1, x0:x1]
    under += (tone - under) * cover


def render(p: dict, w: int, h: int) -> np.ndarray:
    out = np.zeros((h, w), np.float32)
    for x, y, z, _ in p["plankton"]:
        _speck(out, p, x, y, z)
    animals = [(a, False) for a in p["grazers"]] + [(a, True) for a in p["hunters"]]
    for a, hunter in sorted(animals, key=lambda i: i[0]["z"]):      # near ones in front
        _draw(out, p, a, hunter)
    return out
