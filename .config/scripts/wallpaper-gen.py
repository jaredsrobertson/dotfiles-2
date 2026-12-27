#!/usr/bin/env python3
"""wallpaper-gen.py — render a generated wallpaper design.

    wallpaper-gen.py SEED WIDTH HEIGHT OUT PARAMS

SEED picks the style and every choice inside it. Styles take turns: the next
seed is always the next style, with a new random design.
Every pixel is a tone: 0 = background, 1 = accent, 2 = foreground (highlights,
few designs), blends between. So the design is saved as an 8-bit indexed PNG
whose palette holds the tones, and wallpaper-color.py swaps in the theme's colors
(no re-render): a theme switch only recolors. Called by wallpaper.sh, which owns
seed, cache and size.

    palette entry (v, v, v)            v/255 of the way from background to accent
    palette entry (255, 255, 255 - v)  v/255 of the way from accent to foreground

PARAMS gets the design's numbers as JSON. QuickShell (components/wallpaper)
draws the moving version from them with the same formulas, so its first frame
is this picture.

An effect (a module in wallpaper/) has one or more styles, and:
    design(rng, w, h) -> dict      all random choices; the style, if it has several
    render(design, w, h) -> array  tones, 0..2
    params(design, w, h) -> dict   JSON for QuickShell, with its "effect" name
"""

import json
import os
import random
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from wallpaper import blobs, contours, dither, galaxy, matrix, planet, solids     # noqa: E402

# In the order SUPER+W shows them; neighbors differ most
STYLES = [
    (blobs, {}),
    (dither, {"look": "tide"}),
    (solids, {"style": "wire"}),
    (dither, {"look": "moon"}),
    (matrix, {}),
    (contours, {}),
    (galaxy, {}),
    (solids, {"style": "poly"}),
    (dither, {"look": "ribbon"}),
    (planet, {}),
]


def indexed(tones: np.ndarray) -> Image.Image:
    # Most designs have no highlights: all 256 entries go to the first blend
    top = 255 if tones.max() <= 1 else 207
    index = np.where(tones <= 1, tones * top, top + (tones - 1) * (255 - top))
    img = Image.fromarray(np.rint(index).astype(np.uint8), "L").convert("P")
    palette = [(round(i * 255 / top),) * 3 for i in range(top + 1)]
    palette += [(255, 255, 255 - round((i - top) * 255 / (255 - top))) for i in range(top + 1, 256)]
    img.putpalette([v for entry in palette for v in entry])
    return img


def main() -> None:
    if len(sys.argv) != 6:
        sys.exit("usage: wallpaper-gen.py SEED WIDTH HEIGHT OUT PARAMS")
    seed, w, h = map(int, sys.argv[1:4])
    out, params_out = sys.argv[4:]

    effect, style = STYLES[seed % len(STYLES)]
    design = effect.design(random.Random(seed), w, h, **style)

    indexed(effect.render(design, w, h)).save(out, "PNG", compress_level=1)
    with open(params_out, "w") as f:
        json.dump(effect.params(design, w, h), f)


if __name__ == "__main__":
    main()
