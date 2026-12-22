#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Generates the index tiles of the backdrop plugin from ../tiles/*.png.

The patterns from make_patterns.py only use levels of the RAMP palette (six tones of
slate blue, dark -> light). The plugin recolors them per desktop at runtime, so each
index tile stores the level as the gray value i*STEP (0, 51, ..., 255) instead of the color;
the shader reads it back as round(gray * 5).
There is also "flach" (solid, only level 2 = base color).

    python3 -I make_index_tiles.py           -> package/contents/patterns/*.png
    python3 -I make_index_tiles.py --check   exit 1 if these files are out of date
"""
import contextlib
import io
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True   # keep wallpaper/ clean
sys.path.insert(0, os.path.dirname(HERE))
from make_patterns import RAMP, BASE  # noqa: E402
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(HERE)), "common"))
import generated  # noqa: E402

SRC = os.path.join(os.path.dirname(HERE), "tiles")
OUT = os.path.join(HERE, "package", "contents", "patterns")
STEP = 255 // (len(RAMP) - 1)


def write(out):
    os.makedirs(out, exist_ok=True)
    lut = {tuple(int(v) for v in c): i for i, c in enumerate(RAMP)}
    for name in sorted(os.listdir(SRC)):
        if not name.endswith(".png"):
            continue
        rgb = np.asarray(Image.open(os.path.join(SRC, name)).convert("RGB"))
        idx = np.zeros(rgb.shape[:2], np.uint8)
        for y in range(rgb.shape[0]):
            for x in range(rgb.shape[1]):
                c = tuple(int(v) for v in rgb[y, x])
                if c not in lut:
                    sys.exit(f"{name}: color {c} at ({x},{y}) is not in the RAMP palette")
                idx[y, x] = lut[c]
        Image.fromarray(idx * STEP, "L").save(os.path.join(out, name), optimize=True)
        print(os.path.join(out, name))
    Image.fromarray(np.full((8, 8), BASE * STEP, np.uint8), "L").save(os.path.join(out, "flach.png"))
    print(os.path.join(out, "flach.png"))


if generated.wants_check():
    with generated.tempdir() as tmp:
        with contextlib.redirect_stdout(io.StringIO()):
            write(tmp)
        sys.exit(generated.compare(tmp, OUT, exact=True))
write(OUT)
