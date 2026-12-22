#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Generates a Plasma wallpaper package "Schiefer" (default: twill pattern) with images in common resolutions.

    python3 make_wallpaper_package.py TARGET [pattern]

Plasma 6 cannot tile and always loads images scaled to the screen size. A package with
contents/images/WxH.png lets Plasma pick the matching resolution, pixel-exact at the exact size.
For unusual resolutions use schiefer-wallpaper (apply.sh).
"""
import json
import os
import sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "common"))
import schiefercolors as sc  # noqa: E402

SIZES = ["1280x800", "1366x768", "1440x900", "1600x900", "1680x1050", "1920x1080", "1920x1200",
         "2560x1080", "2560x1440", "2560x1600", "2880x1800", "3440x1440", "3840x1600", "3840x2160",
         "5120x1440", "5120x2160", "5120x2880",
         # Apple devices (Asahi): MacBook Air M1/M2/M3 13"/15", MacBook Pro 14"/16"
         "2560x1600", "2560x1664", "2880x1864", "3024x1964", "3456x2234"]
SIZES = sorted(set(SIZES), key=lambda s: tuple(map(int, s.split("x"))))
# pattern: English name, German name
PATTERNS = {key: (en, de) for key, en, de in sc.PATTERNS}


def main():
    if len(sys.argv) < 2 or (len(sys.argv) > 2 and sys.argv[2] not in PATTERNS):
        sys.exit("usage: make_wallpaper_package.py TARGET [" + "|".join(PATTERNS) + "]")
    dest = os.path.abspath(sys.argv[1])
    pattern = sys.argv[2] if len(sys.argv) > 2 else sc.PATTERNS[0][0]
    en, de = PATTERNS[pattern]
    tile = Image.open(os.path.join(HERE, "tiles", pattern + ".png")).convert("RGB")
    img_dir = os.path.join(dest, "contents", "images")
    os.makedirs(img_dir, exist_ok=True)
    for size in SIZES:
        w, h = map(int, size.split("x"))
        im = Image.new("RGB", (w, h))
        for y in range(0, h, tile.height):
            for x in range(0, w, tile.width):
                im.paste(tile, (x, y))
        im.save(os.path.join(img_dir, size + ".png"), optimize=True)
        if size == "1920x1080":
            im.crop((0, 0, 400, 250)).save(os.path.join(dest, "contents", "screenshot.png"))
    meta = {"KPlugin": {"Authors": [{"Name": "Schiefer"}], "License": "GPL-2.0-or-later",
                        "Id": "Schiefer" if pattern == sc.PATTERNS[0][0] else "Schiefer-" + pattern,
                        "Name": f"Schiefer ({en})", "Name[de]": f"Schiefer ({de})",
                        "Description": f"{en} pattern in slate blue", "Description[de]": f"Muster {de} in Schieferblau"}}
    with open(os.path.join(dest, "metadata.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=4, ensure_ascii=False)
    print(dest)


if __name__ == "__main__":
    main()
