#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Boot screen (Plymouth script theme) in the style of a workstation PROM console.

   python3 plymouth/make_plymouth.py      -> plymouth/schiefer/ (schiefer.script.in, schiefer.plymouth)
                                             plymouth/palettes/<palette>/ (images, palette.script)
   python3 plymouth/make_plymouth.py --check  exit 1 if these files are out of date

Plymouth 22 cannot draw text inside the initramfs (the label plugin and the fonts are not copied
there), so the text comes from glyph atlases rendered here: Noto Sans Mono for the log and Noto Sans
Bold for the host name, each in five sizes for UI scale 1, 1.5, 2, 2.5 and 3. The script crops single glyphs
from the atlas. The emblem and the dialog pictograms (lock, warning) come from the QML kit of the
login screens. The machine details are filled in later by schiefer-plymouth-info (see README).

Every palette in colors/ gets its own image set with the roles of the login screens
(schiefercolors.login_roles). schiefer-plymouth-info copies the set of the system palette
(/etc/schiefer/palette) into the image directory of the theme.
"""
import contextlib
import filecmp
import io
import os
import re
import shutil
import sys
import subprocess
from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
THEME = os.path.join(HERE, "schiefer")
PALETTES = os.path.join(HERE, "palettes")
COLORS = os.path.join(ROOT, "colors")
sys.path.insert(0, os.path.join(ROOT, "common"))
import schiefercolors as sc  # noqa: E402
import generated  # noqa: E402

FONT_DIRS = ["/usr/share/fonts/noto", "/usr/share/fonts/google-noto", "/usr/share/fonts/truetype/noto"]
SCALES = (1, 1.5, 2, 2.5, 3)   # file suffix "%g"; the script takes it from a string table
MONO_PX = 14          # log and header lines at scale 1
HOST_PX = 26          # host name at scale 1
EMBLEM_PX = 64        # emblem tile at scale 1

# glyphs: printable ASCII plus what host names, os-release, prompts and localized os-release names need
CHARS = [chr(c) for c in range(32, 127)] + list("ÄÖÜäöüßéèêàâçñóôíúÉ·…•°±×µ")


def font_path(name):
    for d in FONT_DIRS:
        p = os.path.join(d, name)
        if os.path.exists(p):
            return p
    sys.exit(f"font {name} not found in {FONT_DIRS}")


def solid(out, name, rgb):
    Image.new("RGBA", (1, 1), rgb + (255,)).save(os.path.join(out, name + ".png"))


def atlas(out, name, ttf, px, color, mono):
    """One row of glyph cells. Returns (cell x list, cell width list, advance list, height)."""
    font = ImageFont.truetype(ttf, px)
    asc, desc = font.getmetrics()
    h = asc + desc
    xs, ws, advs = [], [], []
    x = 0
    for ch in CHARS:
        adv = round(font.getlength(ch))
        box = font.getbbox(ch)
        w = max(adv, box[2]) + (0 if mono else 1)
        xs.append(x); ws.append(w); advs.append(adv)
        x += w
    img = Image.new("RGBA", (x, h), (0, 0, 0, 0))
    mask = Image.new("L", (x, h), 0)
    # each glyph is drawn in its own cell: a left overhang (the hook of j) must not reach the neighbour
    for ch, cx, w in zip(CHARS, xs, ws):
        cell = Image.new("L", (w, h), 0)
        ImageDraw.Draw(cell).text((0, 0), ch, font=font, fill=255)
        mask.paste(cell, (cx, 0))
    img.paste(Image.new("RGBA", (x, h), color + (255,)), (0, 0), mask)
    img.save(os.path.join(out, name + ".png"), optimize=True)
    return xs, ws, advs, h


def script_string(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def render_icon(png, size, kind, roles):
    try:
        r = subprocess.run(["qml6", "-platform", "offscreen", os.path.join(HERE, "render_icon.qml"),
                            "--", png, str(size), kind, sc.hexcolor(roles["bg"]), sc.hexcolor(roles["active"])],
                           capture_output=True, text=True, timeout=60)
    except subprocess.TimeoutExpired:
        sys.exit(f"{kind} rendering timed out")
    if r.returncode != 0 or not os.path.exists(png):
        sys.exit(f"{kind} rendering failed: {r.stderr}")


def render_icons(out, roles, line_h):
    """Emblem and dialog lock at tile size, warning sign at the height of a log line."""
    for k in SCALES:
        for kind in ("emblem", "lock"):
            render_icon(os.path.join(out, f"{kind}-{k:g}.png"), round(EMBLEM_PX * k), kind, roles)
        render_icon(os.path.join(out, f"warning-{k:g}.png"), line_h[k], "warning", roles)


def render_palette(short, roles, mono, bold):
    """Image set of one palette; returns the glyph tables (the same for every palette)."""
    out = os.path.join(PALETTES, short)
    os.makedirs(out, exist_ok=True)
    for f in os.listdir(out):
        os.remove(os.path.join(out, f))
    dialog, field, active, ink = roles["bg"], roles["field"], roles["active"], roles["fg"]
    boot = sc.boot_colors(roles)
    screen, trough, lit = boot["screen"], boot["trough"], boot["lit"]

    tables = []
    line_h = {}
    for k in SCALES:
        for name, ttf, px, color, is_mono in (
                (f"mono-lit-{k:g}", mono, round(MONO_PX * k), lit, True),
                (f"mono-dark-{k:g}", mono, round(MONO_PX * k), ink, True),
                (f"host-{k:g}", bold, round(HOST_PX * k), ink, False)):
            xs, ws, advs, h = atlas(out, name, ttf, px, color, is_mono)
            if name.startswith("mono-dark"):
                line_h[k] = h
            tables.append(f'MakeFont({script_string(name)}, {h}, '
                          f'[{", ".join(map(str, xs))}], [{", ".join(map(str, ws))}], '
                          f'[{", ".join(map(str, advs))}]);')
    render_icons(out, roles, line_h)

    panel = sc.motif_colors(dialog)
    bar = sc.motif_colors(active)
    edges = sc.motif_colors(screen)
    for name, rgb in (("panel", dialog), ("panel-top", panel["top"]), ("panel-bottom", panel["bottom"]),
                      ("field", field), ("trough", trough), ("trough-top", edges["top"]),
                      ("trough-bottom", edges["bottom"]), ("bar", active), ("bar-top", bar["top"]),
                      ("bar-bottom", bar["bottom"]), ("lit", lit), ("ink", ink)):
        solid(out, name, rgb)
    with open(os.path.join(out, "palette.script"), "w") as f:
        f.write("screen_r = %.4f; screen_g = %.4f; screen_b = %.4f;\n" % tuple(c / 255 for c in screen))
    print(f"{out}: {len(os.listdir(out))} files, screen {sc.hexcolor(screen)}, text {sc.hexcolor(lit)}")
    return tables


def main():
    os.makedirs(THEME, exist_ok=True)
    mono = font_path("NotoSansMono-Regular.ttf")
    bold = font_path("NotoSans-Bold.ttf")

    tables = None
    shorts = set()
    for fn in sorted(os.listdir(COLORS)):
        if not (fn.startswith("Schiefer") and fn.endswith(".colors")):
            continue
        short = (fn[len("Schiefer"):-len(".colors")] or "Schiefer").lower()
        shorts.add(short)
        tables = render_palette(short, sc.login_roles(os.path.join(COLORS, fn)), mono, bold)
    if tables is None:
        sys.exit(f"no Schiefer*.colors in {COLORS}")
    for stale in set(os.listdir(PALETTES)) - shorts:
        if os.path.isdir(os.path.join(PALETTES, stale)):
            shutil.rmtree(os.path.join(PALETTES, stale))

    chars = ", ".join(script_string(c) for c in CHARS)
    with open(os.path.join(HERE, "schiefer.script.tmpl")) as f:
        code = f.read()
    code = (code.replace("@CHARS@", chars)
                .replace("@FONTS@", "\n".join(tables))
                .replace("@SCALES@", ", ".join(f"{k:g}" for k in SCALES))
                .replace("@SCALE_NAMES@", ", ".join(script_string(f"{k:g}") for k in SCALES)))
    with open(os.path.join(THEME, "schiefer.script.in"), "w") as f:
        f.write(code)
    with open(os.path.join(THEME, "schiefer.plymouth"), "w") as f:
        f.write("[Plymouth Theme]\n"
                "Name=Schiefer\n"
                "Description=Workstation console: machine banner, systemd units as they start, progress\n"
                "ModuleName=script\n\n"
                "[script]\n"
                "# images of the system palette and the script with the machine details, both written by\n"
                "# schiefer-plymouth-info (dracut module 90schiefer-plymouth)\n"
                "ImageDir=/var/lib/schiefer/plymouth/images\n"
                "ScriptFile=/var/lib/schiefer/plymouth/schiefer.script\n")


GLYPHS = re.compile(r'^(MakeFont\("[^"]+", \d+), .*$', re.M)      # font name and height, then positions and widths


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def broken_glyphs(script):
    """Committed glyph images that are empty or do not have the size of their table in the script."""
    out = []
    for m in re.finditer(r'^MakeFont\("([^"]+)", (\d+), \[([\d, ]+)\], \[([\d, ]+)\]', script, re.M):
        size = int(m[3].split(",")[-1]) + int(m[4].split(",")[-1]), int(m[2])
        for short in sorted(os.listdir(PALETTES)):
            path = os.path.join(PALETTES, short, m[1] + ".png")
            if os.path.exists(path):
                with Image.open(path) as img:
                    if img.size != size or not img.convert("RGBA").getchannel("A").getbbox():
                        out.append(path)
    return out


def check(new_theme, new_palettes):
    """Compares with the committed files. Another version of Noto gives other glyph widths; the glyph
    images and tables cannot be compared then, only with each other. The renderer may round colors differently by one."""
    script = "schiefer.script.in"
    new, old = read(os.path.join(new_theme, script)), read(os.path.join(THEME, script))
    other_font = new != old and GLYPHS.sub(r"\1", new) == GLYPHS.sub(r"\1", old)
    if other_font:
        print("plymouth: glyphs not compared, the committed ones come from another version of the Noto fonts")

    def same(a, b):
        name = os.path.basename(a)
        if other_font and (name == script or name.startswith(("mono-", "host-"))):
            return True
        if filecmp.cmp(a, b, shallow=False):
            return True
        if not name.endswith(".png"):
            return False
        with Image.open(a) as x, Image.open(b) as y:
            return x.size == y.size and all(hi <= 1 for _, hi in ImageChops.difference(
                x.convert("RGBA"), y.convert("RGBA")).getextrema())

    broken = broken_glyphs(old) if other_font else []
    for path in broken:
        print("does not match its glyph table:", os.path.relpath(path, ROOT))
    return max(1 if broken else 0,
               generated.compare(new_theme, THEME, exact=True, same=same),
               generated.compare(new_palettes, PALETTES, exact=True, same=same))


if __name__ == "__main__":
    if generated.wants_check():
        with generated.tempdir() as tmp:
            committed = THEME, PALETTES
            THEME, PALETTES = os.path.join(tmp, "schiefer"), os.path.join(tmp, "palettes")
            os.makedirs(PALETTES)
            with contextlib.redirect_stdout(io.StringIO()):
                main()
            made = THEME, PALETTES
            THEME, PALETTES = committed
            sys.exit(check(*made))
    main()
