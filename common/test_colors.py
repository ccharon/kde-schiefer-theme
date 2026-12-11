#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Checks that schiefercolors.h (C++) and schiefercolors.py produce the same Motif colors.

    python3 common/test_colors.py [count]      (default: 300 colors including edge cases)

Builds a small Qt program in a throwaway directory (needs g++ and pkg-config Qt6Gui).
"""
import os
import random
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import schiefercolors as sc  # noqa: E402

CPP = r"""
#include "schiefercolors.h"
#include <cstdio>
int main()
{
    int r, g, b;
    // radioFill cases come first: highlight and background, one line each
    int n = 0;
    if (std::scanf("%d", &n) != 1) {
        return 1;
    }
    for (int i = 0; i < n; ++i) {
        int hr, hg, hb, br, bg, bb;
        if (std::scanf("%d %d %d %d %d %d", &hr, &hg, &hb, &br, &bg, &bb) != 6) {
            return 1;
        }
        const QColor back(br, bg, bb);
        const QColor fill = SchieferColors::radioFill(QColor(hr, hg, hb), back);
        std::printf("%s %.2f\n", qPrintable(fill.name()), SchieferColors::contrast(fill, back));
    }
    while (std::scanf("%d %d %d", &r, &g, &b) == 3) {
        const auto m = SchieferColors::motifColors(QColor(r, g, b));
        const char *model = m.model == SchieferColors::Model::Dark ? "dark" : m.model == SchieferColors::Model::Light ? "light" : "medium";
        std::printf("%s %s %s %s %s\n", qPrintable(m.foreground.name()), qPrintable(m.topShadow.name()),
                    qPrintable(m.bottomShadow.name()), qPrintable(m.select.name()), model);
    }
}
"""


def samples(n):
    rnd = random.Random(1987)
    cols = [(0, 0, 0), (255, 255, 255), (190, 194, 211), (112, 130, 170), (214, 218, 230), (128, 128, 128),
            # luminosity differs by one when the compiler contracts to FMA
            (39, 28, 98), (54, 121, 131), (153, 245, 205), (255, 163, 203)]
    # gray levels across all branches and around the thresholds (20 %, 70 %, 93 %)
    cols += [(v, v, v) for v in range(0, 256, 5)]
    cols += [(v, v, v) for v in (50, 51, 52, 178, 179, 180, 237, 238, 239)]
    while len(cols) < n:
        cols.append(tuple(rnd.randrange(256) for _ in range(3)))
    return cols


# radioFill: (highlight, background, expected fill or None for "at least 1.5:1")
RADIO = [
    ((240, 176, 122), (212, 196, 187), "#cc9668"),   # Broica: darkened
    ((96, 114, 158), (190, 194, 211), "#60729e"),    # Schiefer: already distinct, unchanged
    ((20, 20, 20), (32, 32, 32), None),              # dark scheme, black cannot reach 1.5:1
]


def main():
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 300
    cols = samples(n)
    with tempfile.TemporaryDirectory() as tmp:
        src = os.path.join(tmp, "t.cpp")
        exe = os.path.join(tmp, "t")
        with open(src, "w") as f:
            f.write(CPP)
        flags = subprocess.run(["pkg-config", "--cflags", "--libs", "Qt6Gui"], check=True,
                               capture_output=True, text=True).stdout.split()
        subprocess.run(["g++", "-std=c++20", "-fPIC", "-O2", "-ffp-contract=off", "-fno-associative-math", f"-I{HERE}", src, "-o", exe] + flags, check=True)
        inp = "%d\n" % len(RADIO) + "".join("%d %d %d %d %d %d\n" % (h + b) for h, b, _ in RADIO)
        inp += "".join("%d %d %d\n" % c for c in cols)
        out = subprocess.run([exe], input=inp, capture_output=True, text=True, check=True).stdout.split("\n")
    bad = 0
    for (h, b, want), line in zip(RADIO, out):
        fill, ratio = line.split()
        if (want and fill != want) or float(ratio) < 1.5:
            bad += 1
            print("RADIO", h, "on", b, "->", line, "want", want or ">= 1.5")
    out = out[len(RADIO):]
    models = {}
    for c, line in zip(cols, out):
        m = sc.motif_colors(c)
        py = " ".join([sc.hexcolor(m[k]) for k in ("fg", "top", "bottom", "select")] + [m["model"]])
        models[m["model"]] = models.get(m["model"], 0) + 1
        if py != line.strip():
            bad += 1
            print("MISMATCH", c, "py:", py, "c++:", line)
    print(f"{len(cols)} colors checked ({', '.join(f'{k}: {v}' for k, v in sorted(models.items()))}), "
          f"{bad} mismatches")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
