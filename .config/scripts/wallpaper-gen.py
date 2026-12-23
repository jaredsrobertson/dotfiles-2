#!/usr/bin/env python3
"""wallpaper-gen.py — render a generated wallpaper design.

    wallpaper-gen.py SEED WIDTH HEIGHT OUT PARAMS

SEED picks the effect (a module in wallpaper/) and every choice inside it.
Every pixel is a blend bg -> accent, so the design is saved as an 8-bit
indexed PNG: index = blend amount, palette = grey. wallpaper-color.py swaps in
the theme palette (no re-render), so a theme switch only recolors. Called by
wallpaper.sh, which owns seed, cache and size.

PARAMS gets the design's numbers as JSON. QuickShell (components/wallpaper)
draws the moving version from them with the same formulas, so its first frame
is this picture.

An effect module has:
    design(rng, w, h) -> dict      all random choices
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

# Share of each effect in new designs
EFFECTS = {blobs: 0.25, solids: 0.35, dither: 0.3, contours: 0.1}


def main() -> None:
    if len(sys.argv) != 6:
        sys.exit("usage: wallpaper-gen.py SEED WIDTH HEIGHT OUT PARAMS")
    seed, w, h = map(int, sys.argv[1:4])
    out, params_out = sys.argv[4:]

    rng = random.Random(seed)
    effect = rng.choices(list(EFFECTS), list(EFFECTS.values()))[0]
    design = effect.design(rng, w, h)

    index = np.rint(effect.render(design, w, h) * 255).astype(np.uint8)
    img = Image.fromarray(index, "L").convert("P")
    img.putpalette([v for i in range(256) for v in (i, i, i)])
    img.save(out, "PNG", compress_level=1)
    with open(params_out, "w") as f:
        json.dump(effect.params(design, w, h), f)


if __name__ == "__main__":
    main()
