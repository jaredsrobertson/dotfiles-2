"""Shared by the dotted effects: the blue noise tile, fixed background stars.

The tile is the blue channel of quickshell/components/wallpaper/sheet.png. It is also the only source
of chance inside a picture: Python and the shaders read the same numbers from it,
where a hash function would round differently.

Same formulas as in galaxy.frag and planet.frag: change all.
"""

from pathlib import Path

import numpy as np
from PIL import Image

DOT = 2 / 1600       # size of a fine dot, screen heights
FIELD = 26           # one star at most in a square of this many dots
SHEET = np.asarray(Image.open(Path(__file__).parents[2] / "quickshell/components/wallpaper/sheet.png"), np.float32)
NOISE = (SHEET[:64, :64, 2] + 0.5) / 256


def pick(x: np.ndarray, y: np.ndarray) -> np.ndarray:
    """The tile's value at whole numbers x, y: 0..1, each value equally often."""
    size = NOISE.shape[0]
    return NOISE[np.mod(y, size).astype(int), np.mod(x, size).astype(int)]


def grid(w: int, h: int, cell: int) -> tuple[np.ndarray, np.ndarray]:
    """Column and row number of every dot."""
    cols, rows = -(-w // cell), -(-h // cell)
    x, y = np.meshgrid(np.arange(cols, dtype=np.float32), np.arange(rows, dtype=np.float32))
    return x, y


def enlarge(dots: np.ndarray, w: int, h: int, cell: int) -> np.ndarray:
    return dots.repeat(cell, 0).repeat(cell, 1)[:h, :w]


def stars(x: np.ndarray, y: np.ndarray, salt: int) -> np.ndarray:
    """Tone of the star field at dot x, y. One star in three twinkles."""
    gx, gy = np.floor(x / FIELD), np.floor(y / FIELD)
    chance = pick(gx * 5 + salt, gy * 9 + salt)
    left = x - gx * FIELD - np.floor(pick(gx * 3 + 11, gy * 7 + salt) * (FIELD - 3))
    top = y - gy * FIELD - np.floor(pick(gx * 7 + salt, gy * 3 + 23) * (FIELD - 3))
    star = (chance < 0.10) & (left >= 0) & (left < 2) & (top >= 0) & (top < 2)
    twinkle = 0.15 + 0.75 * (0.5 + 0.5 * np.sin(gx * 1.7 + gy * 2.3)) ** 4
    return np.where(star, np.where(chance < 0.03, twinkle, 0.5), 0)
