#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Checks that schiefercolors.py, schiefercolors.h (C++) and the JS copies produce the same colors:
the Motif colors (greeter/kit/Motif.js) and the backdrop ramp (Palette.js of the backdrop plugin and
backdrops/twill.js of the SDDM theme). Also fails if common/make_tables.py has not been run.

    python3 common/test_colors.py [count]      (default: 300 colors including edge cases)

Builds a small Qt program in a throwaway directory (needs g++ and pkg-config Qt6Gui) and runs the
JS files in node.
"""
import json
import os
import random
import re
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
        std::printf("%s %s %s %s %s", qPrintable(m.foreground.name()), qPrintable(m.topShadow.name()),
                    qPrintable(m.bottomShadow.name()), qPrintable(m.select.name()), model);
        for (const QColor &c : SchieferColors::ramp(QColor(r, g, b))) {
            std::printf(" %s", qPrintable(c.name()));
        }
        std::printf("\n");
    }
}
"""


ROOT = os.path.dirname(HERE)
JS_FILES = {
    "motif": "greeter/kit/Motif.js",
    "tabbox": "kwin/tabbox/schiefer/contents/ui/motif.js",
    "palette": "wallpaper/plugin/package/contents/ui/Palette.js",
    "twill": "greeter/sddm/schiefer/backdrops/twill.js",
}

# QML JS libraries as plain scripts: without the .pragma line, the const/function names land in the context.
NODE = r"""
const fs = require("fs"), vm = require("vm");
const [files, cols] = JSON.parse(fs.readFileSync(0, "utf8"));
const lib = p => {
    const ctx = vm.createContext({ Qt: {} });
    vm.runInContext(fs.readFileSync(p, "utf8").replace(/^\.pragma.*$/m, ""), ctx);
    return ctx;
};
const motif = lib(files.motif), tabbox = lib(files.tabbox), palette = lib(files.palette), twill = lib(files.twill);
const res = cols.map(([r, g, b]) => {
    const m = vm.runInContext(`colors8(${r}, ${g}, ${b})`, motif);
    const t = vm.runInContext(`colors8(${r}, ${g}, ${b})`, tabbox);
    return { motif: [m.fg, m.top, m.bottom, m.select], tabbox: [t.fg, t.top, t.bottom, t.select],
             palette: vm.runInContext(`ramp8(${r}, ${g}, ${b})`, palette),
             twill: vm.runInContext(`ramp8(${r}, ${g}, ${b})`, twill) };
});
process.stdout.write(JSON.stringify(res));
"""


def tool(cmd, what, input=None):
    """stdout of cmd; exits with its stderr if it fails or is missing."""
    try:
        run = subprocess.run(cmd, input=input, capture_output=True, text=True)
    except FileNotFoundError:
        sys.exit(f"needs {what}")
    if run.returncode != 0:
        sys.exit(f"{cmd[0]} failed:\n{run.stderr}")
    return run.stdout


def check_js(cols):
    """Number of colors where a JS file differs from Python."""
    files = {k: os.path.join(ROOT, v) for k, v in JS_FILES.items()}
    run = tool(["node", "-e", NODE], "node for the JS files", input=json.dumps([files, cols]))
    res_all = json.loads(run)
    if len(res_all) != len(cols):
        sys.exit(f"node returned {len(res_all)} results for {len(cols)} colors")
    bad = 0
    for c, res in zip(cols, res_all):
        m = sc.motif_colors(c)
        motif = [list(m[k]) for k in ("fg", "top", "bottom", "select")]
        want = {"motif": motif, "tabbox": motif,
                "palette": [list(v) for v in sc.ramp(c)], "twill": [list(v) for v in sc.ramp(c)]}
        for key, value in want.items():
            if res[key] != value:
                bad += 1
                print("JS MISMATCH", JS_FILES[key], c, "py:", value, "js:", res[key])
    return bad


def samples(n):
    rnd = random.Random(1987)
    cols = [(0, 0, 0), (255, 255, 255), (190, 194, 211), (112, 130, 170), (214, 218, 230), (128, 128, 128),
            # luminosity differs by one when the compiler contracts to FMA
            (39, 28, 98), (54, 121, 131), (153, 245, 205), (255, 163, 203)]
    # gray levels across all branches and around the thresholds (20 %, 70 %, 93 %)
    cols += [(v, v, v) for v in range(0, 256, 5)]
    cols += [(v, v, v) for v in (50, 51, 52, 178, 179, 180, 237, 238, 239)]
    # backdrop ramp edges: the top level hits 255, the bottom level hits 0 per channel
    cols += [(219, 220, 222), (220, 221, 223), (218, 219, 221), (20, 23, 27), (19, 22, 26), (21, 24, 28)]
    while len(cols) < n:
        cols.append(tuple(rnd.randrange(256) for _ in range(3)))
    return cols


# radioFill: (highlight, background, expected fill or None for "at least 1.5:1")
RADIO = [
    ((240, 176, 122), (212, 196, 187), "#cc9668"),   # Broica: darkened
    ((96, 114, 158), (190, 194, 211), "#60729e"),    # Schiefer: already distinct, unchanged
    ((20, 20, 20), (32, 32, 32), None),              # dark scheme, black cannot reach 1.5:1
]


def fp_flags():
    """The floating point flags of the C++ parts, from common/schiefer.cmake."""
    with open(os.path.join(HERE, "schiefer.cmake"), encoding="utf-8") as f:
        m = re.search(r"^set\(SCHIEFER_FP_FLAGS ([^)]*)\)", f.read(), re.M)
    if not m:
        sys.exit("SCHIEFER_FP_FLAGS not found in schiefer.cmake")
    return m.group(1).split()


def main():
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 300
    cols = samples(n)
    bad = subprocess.run([sys.executable, os.path.join(HERE, "make_tables.py"), "--check"]).returncode
    with tempfile.TemporaryDirectory() as tmp:
        src = os.path.join(tmp, "t.cpp")
        exe = os.path.join(tmp, "t")
        with open(src, "w") as f:
            f.write(CPP)
        flags = tool(["pkg-config", "--cflags", "--libs", "Qt6Gui"], "pkg-config and Qt6Gui").split()
        tool(["g++", "-std=c++20", "-fPIC", "-O2"] + fp_flags() + [f"-I{HERE}", src, "-o", exe] + flags, "g++")
        inp = "%d\n" % len(RADIO) + "".join("%d %d %d %d %d %d\n" % (h + b) for h, b, _ in RADIO)
        inp += "".join("%d %d %d\n" % c for c in cols)
        out = tool([exe], "the test program", input=inp).splitlines()
    if len(out) != len(RADIO) + len(cols):
        sys.exit(f"C++ returned {len(out)} lines for {len(RADIO) + len(cols)} inputs")
    for (h, b, want), line in zip(RADIO, out):
        fill, ratio = line.split()
        if (want and fill != want) or float(ratio) < 1.5:
            bad += 1
            print("RADIO", h, "on", b, "->", line, "want", want or ">= 1.5")
    out = out[len(RADIO):]
    models = {}
    for c, line in zip(cols, out):
        m = sc.motif_colors(c)
        py = " ".join([sc.hexcolor(m[k]) for k in ("fg", "top", "bottom", "select")] + [m["model"]]
                      + [sc.hexcolor(v) for v in sc.ramp(c)])
        models[m["model"]] = models.get(m["model"], 0) + 1
        if py != line.strip():
            bad += 1
            print("MISMATCH", c, "py:", py, "c++:", line)
    bad += check_js(cols)
    print(f"{len(cols)} colors checked ({', '.join(f'{k}: {v}' for k, v in sorted(models.items()))}), "
          f"C++ and JS, {bad} mismatches")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
