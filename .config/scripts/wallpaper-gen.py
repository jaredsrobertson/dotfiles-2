#!/usr/bin/env python3
"""wallpaper-gen.py — render a generated wallpaper design.

    wallpaper-gen.py SEED WIDTH HEIGHT OUT PARAMS

SEED picks the style and every choice inside it. Styles take turns: the next
seed is always the next style, with a new random design.
Every pixel is a blend bg -> accent, so the design is saved as an 8-bit
indexed PNG: index = blend amount, palette = grey. wallpaper-color.py swaps in
the theme palette (no re-render), so a theme switch only recolors. Called by
wallpaper.sh, which owns seed, cache and size.

PARAMS gets the design's numbers as JSON. QuickShell (components/wallpaper)
draws the moving version from them with the same formulas, so its first frame
is this picture.

An effect (a module in wallpaper/) has one or more styles, and:
    design(rng, w, h) -> dict      all random choices; the style, if it has several
    render(design, w, h) -> array  blend amounts, 0..1
    params(design, w, h) -> dict   JSON for QuickShell, with its "effect" name
"""

import json
import os
import random
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from wallpaper import blobs, contours, dither, solids     # noqa: E402

# In the order SUPER+W shows them; neighbors differ most
STYLES = [
    (blobs, {}),
    (dither, {"look": "tide"}),
    (solids, {"style": "wire"}),
    (dither, {"look": "moon"}),
    (contours, {}),
    (solids, {"style": "poly"}),
    (dither, {"look": "ribbon"}),
]


def main() -> None:
    if len(sys.argv) != 6:
        sys.exit("usage: wallpaper-gen.py SEED WIDTH HEIGHT OUT PARAMS")
    seed, w, h = map(int, sys.argv[1:4])
    out, params_out = sys.argv[4:]

    effect, style = STYLES[seed % len(STYLES)]
    design = effect.design(random.Random(seed), w, h, **style)

    index = np.rint(effect.render(design, w, h) * 255).astype(np.uint8)
    img = Image.fromarray(index, "L").convert("P")
    img.putpalette([v for i in range(256) for v in (i, i, i)])
    img.save(out, "PNG", compress_level=1)
    with open(params_out, "w") as f:
        json.dump(effect.params(design, w, h), f)


if __name__ == "__main__":
    main()
