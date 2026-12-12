#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Generates KDE color schemes (colors/*.colors) from CDE-like palettes (palettes/*.toml).

    python3 palettes/make_palette.py              all palettes -> colors/
    python3 palettes/make_palette.py --out DIR    other output directory
    python3 palettes/make_palette.py --report     print figures only (brightness, Motif branch, edges)
    python3 palettes/make_palette.py --check      exit 1 if colors/ is out of date

Like CDE a palette has eight color sets; every other color is derived with the Motif formula
(common/schiefercolors.py). Numbering as in CDE (Admin Guide, "Default Color Set Assignments",
high color). Roles and their KDE mapping:

  1  active frame/title      [WM] active*, [Colors:Selection], focus/hover decoration
  2  inactive frame/title    [WM] inactive*
  3  unused in CDE           [Schiefer] DesktopColors (buttons of the dock console)
  4  text entry areas        [Colors:View]
  5  main windows            [Colors:Window]
  6  menu bar, menus,        [Colors:Button] (KDE has no dialog color; buttons, combo boxes and
     dialogs                 tool buttons carry it), with `header = true` also [Colors:Header]
  7  unused in CDE           [Schiefer] DesktopColors
  8  front panel             [Colors:Complementary], [Schiefer] FrontPanel

Top level: id (file name without .toml; letters, digits, _), name, name_de, comment (text),
variant ("light" default, or "dark"), [cde] with the color sets 1 to 8 as "#rrggbb" or "r,g,b".

[schiefer] options:
  header = true   menu bar, top tool bars and menus in color set 6 as in CDE ([Colors:Header];
                  the Qt style colors the tools area and menus with it). Works without a menu bar:
                  then only the tool bar carries it, and with neither the window stays plain.
                  Off (default): no [Colors:Header], GTK header bars take the title color from [WM].
  button = "5"    color set (or color) of buttons; default 6
  tooltip = "4"   color set (or color) of tool tips; default 4
  desktops = ["3", "4"]  color sets (or colors) of the dock console buttons, at least one

Rules: light palettes need qGray(window) >= 192, dark ones < 192, otherwise GTK and Firefox pick
the wrong variant.
All surfaces should lie in the medium Motif branch (brightness 20 ... 93 %), because the GTK and
Plasma styles can only approximate the formula there. --report warns otherwise.
"""
import argparse
import os
import re
import sys
import tomllib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(ROOT, "common"))
import schiefercolors as sc  # noqa: E402
import generated  # noqa: E402

ROLES = {
    1: "active frame", 2: "inactive frame", 3: "desktop 1", 4: "text area",
    5: "main window", 6: "menus/dialogs", 7: "desktop 2", 8: "front panel",
}

# Accent colors for text (links, states), chosen by the brightness of the surface
ACCENTS_LIGHT = {
    "ForegroundLink": (30, 60, 150), "ForegroundVisited": (110, 50, 120),
    "ForegroundNegative": (160, 40, 40), "ForegroundNeutral": (150, 100, 0),
    "ForegroundPositive": (30, 110, 40),
}
ACCENTS_DARK = {
    "ForegroundLink": (140, 180, 255), "ForegroundVisited": (205, 160, 235),
    "ForegroundNegative": (240, 120, 120), "ForegroundNeutral": (235, 185, 80),
    "ForegroundPositive": (130, 210, 140),
}


TOP_KEYS = {"id", "name", "name_de", "comment", "variant", "cde", "schiefer"}
OPTION_KEYS = {"header", "button", "tooltip", "desktops"}


def load(path):
    try:
        with open(path, "rb") as f:
            d = tomllib.load(f)
        if not isinstance(d.get("schiefer", {}), dict):
            raise ValueError("schiefer must be a table")
        for k in ("name", "name_de", "comment"):
            if k in d and not isinstance(d[k], str):
                raise ValueError(f"{k} must be a string")
        unknown = sorted(set(d) - TOP_KEYS) + sorted(f"schiefer.{k}" for k in set(d.get("schiefer", {})) - OPTION_KEYS)
        if unknown:
            raise ValueError(f"unknown keys: {', '.join(unknown)}")
        if not isinstance(d.get("cde"), dict):
            raise ValueError("needs a [cde] table")
        cde = {}
        for k, v in d["cde"].items():
            if not k.isdigit() or not 1 <= int(k) <= 8:
                raise ValueError(f"[cde] key {k!r} is not a color set 1-8")
            cde[int(k)] = sc.parse(v)
        missing = sorted(set(range(1, 9)) - set(cde))
        if missing:
            raise ValueError(f"missing color sets: {missing}")
        d["cde"] = cde
        d.setdefault("id", os.path.splitext(os.path.basename(path))[0])
        if not isinstance(d["id"], str) or not re.fullmatch(r"[A-Za-z0-9_]+", d["id"]):
            raise ValueError(f"id {d['id']!r} may only hold letters, digits and _")
        if d.get("variant", "light") not in ("light", "dark"):
            raise ValueError(f"variant {d['variant']!r} is neither \"light\" nor \"dark\"")
        opts = d.get("schiefer", {})
        if not isinstance(opts.get("header", False), bool):
            raise ValueError("schiefer.header must be true or false")
        desktops = opts.get("desktops", ["3", "4"])
        if not isinstance(desktops, list) or not desktops:
            raise ValueError("schiefer.desktops needs at least one entry")
        # resolve every reference now, so a bad one names the file
        for spec in [opts.get("button", "6"), opts.get("tooltip", "4")] + desktops:
            ref(d, spec)
    except (OSError, tomllib.TOMLDecodeError, ValueError, KeyError) as e:
        raise SystemExit(f"{path}: {e}")
    return d


def ref(p, spec):
    """'3' -> color set 3, otherwise a color."""
    s = str(spec).strip()
    if s.isdigit():
        if int(s) not in p["cde"]:
            raise ValueError(f"no color set {s}")
        return p["cde"][int(s)]
    return sc.parse(s)


def legible(fg, bg, toward, target=4.5):
    """bg moved toward `toward` in 1 % steps until fg on it reaches the target contrast."""
    out = bg
    for i in range(1, 101):
        if sc.contrast(fg, out) >= target:
            break
        out = sc.mix(bg, toward, i / 100)
    if sc.contrast(fg, out) < target:
        print(f"  WARNING: {sc.hexcolor(fg)} on {sc.hexcolor(bg)} stays below {target}:1")
    return out


def colorset(bg, focus, hover):
    """One KDE color group from a surface (Motif: foreground, select color)."""
    m = sc.motif_colors(bg)
    fg = m["fg"]
    dark = fg == (255, 255, 255)
    acc = ACCENTS_DARK if dark else ACCENTS_LIGHT
    g = {
        "BackgroundNormal": bg,
        "BackgroundAlternate": sc.mix(bg, m["select"], 0.5),
        "ForegroundNormal": fg,
        "ForegroundInactive": sc.mix(fg, bg, 0.42),
        "ForegroundActive": focus if not dark else sc.motif_colors(focus)["top"],
        "DecorationFocus": focus,
        "DecorationHover": hover,
    }
    g.update(acc)
    return g


def build(p):
    c = p["cde"]
    opts = p.get("schiefer", {})
    active, inactive, view, window, panel = c[1], c[2], c[4], c[5], c[8]
    button = ref(p, opts.get("button", "6"))
    ma = sc.motif_colors(active)
    # Focus frame: Motif select color of the active color (a little stronger than the title bar)
    focus = ma["select"] if ma["fg"] == (255, 255, 255) else ma["bottom"]
    hover = active
    groups = {}
    groups["Colors:Window"] = colorset(window, focus, hover)
    groups["Colors:View"] = colorset(view, focus, hover)
    groups["Colors:Button"] = colorset(button, focus, hover)
    if opts.get("header", False):
        groups["Colors:Header"] = colorset(c[6], focus, hover)
    tooltip = ref(p, opts.get("tooltip", "4"))
    groups["Colors:Tooltip"] = colorset(tooltip, focus, hover)
    groups["Colors:Complementary"] = colorset(panel, ma["top"], ma["top"])
    # Selection = active color (like the title bar); foreground after Motif
    sel = colorset(active, focus, hover)
    sel["ForegroundActive"] = ma["fg"]
    # selected text stays readable at 4.5:1; the alternate row and the dimmed text give way first
    sel["BackgroundAlternate"] = legible(ma["fg"], sc.mix(active, ma["top"], 0.4), active)
    sel["ForegroundInactive"] = legible(active, sc.mix(ma["fg"], active, 0.25), ma["fg"])
    groups["Colors:Selection"] = sel

    mi = sc.motif_colors(inactive)
    wm = {
        "activeBackground": active, "activeBlend": active, "activeForeground": ma["fg"],
        "inactiveBackground": inactive, "inactiveBlend": inactive,
        "inactiveForeground": sc.mix(mi["fg"], inactive, 0.25),
    }
    mw = sc.motif_colors(window)
    disabled = mw["bottom"]
    desktops = [ref(p, s) for s in p.get("schiefer", {}).get("desktops", ["3", "4"])]
    return groups, wm, disabled, desktops


def write(p, out_dir, src_name):
    groups, wm, disabled, desktops = build(p)
    c = p["cde"]
    pid = p["id"]
    lines = [
        f"# {p.get('name', pid)}: {p.get('comment', '')}".rstrip(" :"),
        f"# Generated by palettes/make_palette.py from palettes/{src_name}. Do not edit.",
        "# Derived with the Motif formula (common/schiefercolors.py, Motif 2.3.8 lib/Xm/Color.c, LGPL-2.1+).",
        "",
    ]

    def section(name, items):
        lines.append(f"[{name}]")
        for k in sorted(items):
            v = items[k]
            lines.append(f"{k}={sc.kde(v) if isinstance(v, tuple) else v}")
        lines.append("")

    section("ColorEffects:Disabled", {
        "Color": disabled, "ColorAmount": "0", "ColorEffect": "0", "ContrastAmount": "0.55",
        "ContrastEffect": "1", "IntensityAmount": "0.05", "IntensityEffect": "2"})
    section("ColorEffects:Inactive", {
        "ChangeSelectionColor": "true", "Color": disabled, "ColorAmount": "0.025", "ColorEffect": "2",
        "ContrastAmount": "0.1", "ContrastEffect": "2", "Enable": "false", "IntensityAmount": "0",
        "IntensityEffect": "0"})
    for g in ("Colors:Button", "Colors:Complementary", "Colors:Header", "Colors:Selection", "Colors:Tooltip",
              "Colors:View", "Colors:Window"):
        if g in groups:
            section(g, groups[g])
    gen = {"ColorScheme": pid, "Name": p.get("name", pid)}
    if "name_de" in p:
        gen["Name[de]"] = p["name_de"]
    gen["shadeSortColumn"] = "true"
    section("General", gen)
    section("KDE", {"contrast": "6"})
    # Own group: KDE does not copy it to kdeglobals when applying the scheme, so the dock reads it
    # from the .colors file of the active scheme ([General] ColorScheme in kdeglobals).
    sch = {"Palette": pid, "DesktopColors": ",".join(sc.hexcolor(d) for d in desktops),
           "FrontPanel": sc.hexcolor(c[8])}
    for i in range(1, 9):
        sch[f"Color{i}"] = sc.hexcolor(c[i])
    section("Schiefer", sch)
    section("WM", wm)
    path = os.path.join(out_dir, f"{pid}.colors")
    with open(path + ".tmp", "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    os.replace(path + ".tmp", path)
    return path


def check(p):
    c = p["cde"]
    ok = True
    gray = sc.qgray(c[5])
    variant = p.get("variant", "light")
    print(f"{p['id']} ({p.get('name', '')}), {variant}, qGray(window)={gray}")
    if variant == "light" and gray < 192 or variant == "dark" and gray >= 192:
        print(f"  ERROR: qGray(window)={gray} does not match variant={variant} (threshold 192)")
        ok = False
    for i in range(1, 9):
        m = sc.motif_colors(c[i])
        b = sc.brightness(c[i])
        warn = "" if m["model"] == "medium" else "   WARNING: not in the medium Motif branch"
        print(f"  {i} {ROLES[i]:<16} {sc.hexcolor(c[i])}  brightness {b:5.1%}  fg {sc.hexcolor(m['fg'])}  "
              f"top {sc.hexcolor(m['top'])}  bottom {sc.hexcolor(m['bottom'])}  select {sc.hexcolor(m['select'])}{warn}")
    return ok


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--out", default=os.path.join(ROOT, "colors"))
    ap.add_argument("--report", action="store_true", help="print the figures, write nothing")
    ap.add_argument("--check", action="store_true", help="exit 1 if the files in --out are out of date")
    ap.add_argument("palettes", nargs="*", help="palette files (default: palettes/*.toml)")
    a = ap.parse_args()
    files = a.palettes or sorted(os.path.join(HERE, f) for f in os.listdir(HERE) if f.endswith(".toml"))
    if a.check:
        with generated.tempdir() as tmp:
            for f in files:
                write(load(f), tmp, os.path.basename(f))
            return generated.compare(tmp, a.out)
    ok = True
    for f in files:
        p = load(f)
        ok &= check(p)
        if not a.report:
            os.makedirs(a.out, exist_ok=True)
            print("  ->", write(p, a.out, os.path.basename(f)))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
