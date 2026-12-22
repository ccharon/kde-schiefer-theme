#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Twill tile in a desktop color, colored exactly like the backdrop plugin does it
(index tile + ramp from common/schiefercolors.py).
   python3 greeter/make_backdrop.py '#8fa3bf' out.png [pattern]
   python3 greeter/make_backdrop.py --index      -> greeter/sddm/schiefer/backdrops/koeper.pgm
   python3 greeter/make_backdrop.py --index --check   exit 1 if koeper.pgm is out of date
The splash screen tile (splash/images/backdrop.png) is the one in #8fa3bf. koeper.pgm holds the ramp
level (0-5) per pixel; the settings module colors it for the login backdrop. After a new koeper.pgm run
common/make_tables.py; it writes the levels for the SDDM theme (backdrops/twill.js)."""
import os, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "common"))
import schiefercolors as sc  # noqa: E402
import generated  # noqa: E402

def levels(pattern="koeper"):
    idx = Image.open(os.path.join(HERE, "..", "wallpaper", "plugin", "package", "contents", "patterns", pattern + ".png")).convert("L")
    return idx.size, [min(5, int(v / 255 * 5 + 0.5)) for v in idx.get_flattened_data()]

def tile(color, out, pattern="koeper"):
    size, lv = levels(pattern)
    r = sc.ramp(sc.parse(color))
    img = Image.new("RGB", size)
    img.putdata([r[v] for v in lv])
    img.save(out, optimize=True)

def index_pgm(out, pattern="koeper"):
    (w, h), lv = levels(pattern)
    with open(out, "w", encoding="ascii") as f:
        f.write(f"P2\n{w} {h}\n5\n")
        for y in range(h):
            f.write(" ".join(str(v) for v in lv[y * w:(y + 1) * w]) + "\n")


def index():
    out = os.path.join(HERE, "sddm", "schiefer", "backdrops", "koeper.pgm")
    if generated.wants_check():
        with generated.tempdir() as tmp:
            index_pgm(os.path.join(tmp, "koeper.pgm"))
            sys.exit(generated.compare(tmp, os.path.dirname(out)))
    index_pgm(out)
    print(out)

def main():
    if sys.argv[1:] in (["--index"], ["--index", "--check"], ["--check", "--index"]):
        index()
    elif len(sys.argv) in (3, 4):
        tile(*sys.argv[1:4])
    else:
        sys.exit(__doc__)

if __name__ == "__main__":
    main()
