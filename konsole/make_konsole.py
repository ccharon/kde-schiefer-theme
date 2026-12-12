#!/usr/bin/env python3
"""Konsole color schemes and profiles "Schiefer" and "Schiefer Broica", a matching Midnight Commander skin,
and kmscon palettes for the text console in the colors of the boot screen.

   python3 konsole/make_konsole.py          -> <id>.colorscheme, <id>.profile per scheme; checks mc-schiefer.ini;
                                               kmscon/<palette>.conf for every palette in colors/

Black text on the light text field color of the palette, like a dtterm. Both schemes share the skin, which
names only ANSI colors: light gray is the dialog and menu color of each palette. The script checks the WCAG
contrast of every color pair that matters, for each scheme, and fails if one is too low:
  - shell: the normal colors as text on the background; the intense colors too, because Konsole draws
    bold text (ls, grep, git) with them
  - Midnight Commander with its default skin (light gray, white, yellow and bright green on blue,
    black and white on cyan), for example when run as root without our skin
  - Midnight Commander with mc-schiefer.ini, which the profile selects through MC_SKIN, including the
    mcedit syntax colors on the dark editor background of that skin

kmscon is not a dtterm but the console after the boot screen, so it takes the colors of the Plymouth
theme of the same palette: the dark screen color as background and the light log text as foreground
(plymouth/make_plymouth.py). The ANSI colors keep the hues of the Schiefer scheme and are lightened until
they reach their contrast on that background. kmscon does not set MC_SKIN, so only the shell and mc's
default skin are checked there.
"""
import colorsys
import configparser
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(ROOT, "common"))
import schiefercolors as sc  # noqa: E402

class Scheme:
    def __init__(self, id, name, background, normal, intense, foreground=(0x00, 0x00, 0x00), dtterm=True):
        self.id, self.name, self.background, self.normal, self.intense = id, name, background, normal, intense
        self.foreground, self.dtterm = foreground, dtterm


SCHEMES = [
    # text field color of the Schiefer palette (greeter Pal.field)
    Scheme("Schiefer", "Schiefer", (0xe2, 0xe5, 0xed), [
        (0x00, 0x00, 0x00),   # 0 black
        (0xbd, 0x2f, 0x2f),   # 1 red
        (0x2e, 0x73, 0x2e),   # 2 green
        (0x81, 0x60, 0x00),   # 3 brown / yellow
        (0x22, 0x31, 0x66),   # 4 blue: dark, so mc's default skin stays readable on it
        (0x9b, 0x40, 0x9b),   # 5 magenta
        (0x1c, 0x6f, 0x7d),   # 6 cyan: between black and white text (mc default skin)
        (0xbe, 0xc2, 0xd3),   # 7 light gray = dialog color of the palette
    ], [
        (0x55, 0x5b, 0x6b),   # 8 gray
        (0xcc, 0x56, 0x56),   # 9 bright red
        (0x33, 0x86, 0x33),   # 10 bright green
        (0x96, 0x72, 0x00),   # 11 yellow
        (0x36, 0x69, 0xcb),   # 12 bright blue (bold directories in ls)
        (0xb4, 0x59, 0xb4),   # 13 bright magenta
        (0x1f, 0x82, 0x92),   # 14 bright cyan
        (0xff, 0xff, 0xff),   # 15 white
    ]),
    # Broica: text field color of palettes/Broica.toml (CDE set 4), hues warmer and taken from the CDE
    # palette where it has one: blue from the slate of set 3, cyan from the petrol of set 6, magenta
    # from the rose of set 7
    Scheme("SchieferBroica", "Schiefer Broica", (0xeb, 0xe6, 0xe2), [
        (0x00, 0x00, 0x00),   # 0 black
        (0xbc, 0x33, 0x2c),   # 1 red
        (0x3d, 0x74, 0x2c),   # 2 green
        (0x85, 0x5e, 0x10),   # 3 brown / yellow
        (0x2a, 0x3d, 0x5c),   # 4 blue: CDE slate, dark for the mc panel cursor and mc's default skin
        (0x9e, 0x47, 0x6a),   # 5 magenta: CDE rose
        (0x22, 0x6f, 0x82),   # 6 cyan: CDE petrol, between black and white text (mc default skin)
        (0x96, 0xc5, 0xd1),   # 7 light gray: menu and dialog color of the palette (CDE set 6), a touch lighter
    ], [
        (0x5f, 0x5a, 0x57),   # 8 gray
        (0xc9, 0x4a, 0x3c),   # 9 bright red
        (0x4a, 0x82, 0x36),   # 10 bright green
        (0x94, 0x6c, 0x00),   # 11 yellow
        (0x3c, 0x68, 0xb0),   # 12 bright blue (bold directories in ls)
        (0xa8, 0x50, 0x7a),   # 13 bright magenta
        (0x23, 0x7f, 0x95),   # 14 bright cyan
        (0xff, 0xff, 0xff),   # 15 white
    ]),
]
# ANSI colors 0-7, their intense variants 8-15, background and foreground of the scheme being checked
NORMAL = INTENSE = BACKGROUND = FOREGROUND = None

# faint colors: this much toward the background
FAINT_MIX = 0.45
MC_DEFAULT_SKIN = "/usr/share/mc/skins/default.ini"

# Konsole's default scheme Breeze, as reference for the mc default skin: that skin has weak pairs with
# every common palette (black on blue, yellow on cyan ...), so Schiefer only must not be worse there
BREEZE = [
    (35, 38, 39), (237, 21, 21), (17, 209, 22), (246, 116, 0), (29, 153, 243), (155, 89, 182),
    (26, 188, 156), (252, 252, 252), (127, 140, 141), (192, 57, 43), (28, 220, 154), (253, 188, 75),
    (61, 174, 233), (142, 68, 173), (22, 160, 133), (255, 255, 255),
]
BREEZE_BG, BREEZE_FG = (35, 38, 39), (252, 252, 252)

MC_NAMES = {
    "black": 0, "red": 1, "green": 2, "brown": 3, "blue": 4, "magenta": 5, "cyan": 6, "lightgray": 7,
    "gray": 8, "brightred": 9, "brightgreen": 10, "yellow": 11, "brightblue": 12, "brightmagenta": 13,
    "brightcyan": 14, "white": 15,
}


def color(i):
    return NORMAL[i] if i < 8 else INTENSE[i - 8]


def lum(rgb):
    def ch(c):
        c /= 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (ch(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    la, lb = sorted((lum(a), lum(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def mix(a, b, t):
    return tuple(round(a[i] * (1 - t) + b[i] * t) for i in range(3))


problems = []

# mc default skin pairs that stay weak: yellow highlights on cyan and red, and "special" files in black
# on blue. Yellow must stay dark, because Konsole draws bold text with the intense colors and bold
# yellow on the light background (Portage ewarn, emerge) has to remain readable; black on the dark blue
# follows from blue being dark enough for light gray text. mc-schiefer.ini avoids all of them.
KNOWN_WEAK = {
    "[core] markselect", "[error] errdhotnormal", "[error] errdtitle", "[filehighlight] special",
    "[menu] menuhot", "[popupmenu] menutitle", "[viewer] viewselected",
}
# kmscon: red must reach 4.5 as text on the dark background, which leaves white on red (error dialog)
# and red on light gray (help) weak; yellow and light gray are both light
KMSCON_KNOWN_WEAK = KNOWN_WEAK | {"[error] _default_", "[error] errdhotfocus", "[help] helpitalic"}
known_weak = KNOWN_WEAK
# kmscon: blue is pinned between the background and light gray, so mc's pairs on blue may fall this
# little below Breeze
breeze_margin = 0.0


def check(label, fg, bg, need, ref=None):
    c = contrast(fg, bg)
    if ref is not None:
        need = min(need, ref - breeze_margin)
    known = " ".join(label.split(" ")[:2]) in known_weak and ref is not None
    flag = "" if c >= need - 0.005 else ("   (known, see KNOWN_WEAK)" if known else "   <-- below %.2f" % need)
    print("  %-50s %5.2f%s%s" % (label, c, "" if ref is None else "  (Breeze %.2f)" % ref, flag))
    if c < need - 0.005 and not known:
        problems.append(label)


def mc_color(name, default, palette=None, bold=False):
    name = name.strip()
    if name in ("", "default"):
        return default
    i = MC_NAMES[name]
    # Konsole draws bold text in colors 0-7 with the intense color i + 8
    if bold and i < 8:
        i += 8
    return palette[i] if palette else color(i)


def check_skin(path, need, editor_need, skip_sections=(), against_breeze=False):
    """Every fg;bg pair of an mc skin; empty or "default" background = terminal background."""
    ini = configparser.ConfigParser(interpolation=None, strict=False)
    ini.optionxform = str
    with open(path) as f:
        ini.read_string(f.read())
    for sec in ini.sections():
        if sec in ("skin", "Lines", "widget-panel", "widget-editor") or sec in skip_sections:
            continue
        base = ini[sec].get("_default_", "").split(";")
        base_bg = base[1] if len(base) > 1 else ""
        for key, val in ini[sec].items():
            parts = val.split(";")
            if not parts[0].strip():
                continue
            bg = parts[1] if len(parts) > 1 and parts[1].strip() else base_bg
            if sec == "filehighlight":
                bg = core_bg
            if key in ("disabled", "inputunchanged", "menuinactive", "shadow", "editwhitespace",
                       "editrightmargin", "temp", "editnonprintable"):
                continue        # deliberately faint
            bold = len(parts) > 2 and "bold" in parts[2]
            fg_rgb = mc_color(parts[0], FOREGROUND, bold=bold)
            bg_rgb = mc_color(bg, BACKGROUND)
            ref = None
            if against_breeze:
                ref = contrast(mc_color(parts[0], BREEZE_FG, BREEZE, bold), mc_color(bg, BREEZE_BG, BREEZE))
            target = editor_need if sec == "editor" else need
            # bold text in the intense color only needs what the shell check asks of bold text
            if bold:
                target = min(target, 3.0)
            check(f"[{sec}] {key} = {val.strip()}", fg_rgb, bg_rgb, target, ref)


def check_scheme(scheme):
    global NORMAL, INTENSE, BACKGROUND, FOREGROUND, core_bg, known_weak, breeze_margin
    NORMAL, INTENSE, BACKGROUND, FOREGROUND = scheme.normal, scheme.intense, scheme.background, scheme.foreground
    known_weak = KNOWN_WEAK if scheme.dtterm else KMSCON_KNOWN_WEAK
    breeze_margin = 0.0 if scheme.dtterm else 0.1
    print(f"===== {scheme.name}")
    print("Shell: normal colors on the background (need 4.5)")
    for i in range(1, 7):
        # kmscon: blue sits halfway between the dark background and light gray, the text of mc's panels
        check(f"color {i}", NORMAL[i], BACKGROUND, 4.5 if scheme.dtterm or i != 4 else 2.9)
    check("color 8 (gray, comments)", INTENSE[0], BACKGROUND, 4.5 if scheme.dtterm else 4.0)
    check("foreground", FOREGROUND, BACKGROUND, 7)
    print("Shell: intense colors as bold text on the background (need 3.0)")
    for i in range(9, 15):
        check(f"color {i}", INTENSE[i - 8], BACKGROUND, 3.0)

    print("Midnight Commander, default skin (need 3.0, or at least what Breeze gives)")
    core_bg = "blue"
    if os.path.exists(MC_DEFAULT_SKIN):
        check_skin(MC_DEFAULT_SKIN, 3.0, 3.0, skip_sections=("editor", "diffviewer"), against_breeze=True)
    else:
        print(f"  skipped, {MC_DEFAULT_SKIN} not found (app-misc/mc)")
    if not scheme.dtterm:
        return

    print("Midnight Commander, mc-schiefer.ini (need 4.5, editor syntax on black 3.5)")
    # mcedit syntax colors: normal colors stay dark for the light shell background, so they reach
    # about 3.6 on black; the intense ones and white/yellow, which the syntax files use most, more
    core_bg = "default"
    check_skin(os.path.join(HERE, "mc-schiefer.ini"), 4.5, 3.5)
    for name in ("yellow", "white", "cyan", "brightgreen", "brightcyan", "brightmagenta", "brightred",
                 "magenta", "red", "brown", "green", "lightgray", "brightblue"):
        check(f"mcedit syntax {name} on black", color(MC_NAMES[name]), (0, 0, 0), 3.5)


def main():
    kmscon = [kmscon_scheme(fn) for fn in sorted(os.listdir(os.path.join(ROOT, "colors")))
              if fn.startswith("Schiefer") and fn.endswith(".colors")]
    for scheme in SCHEMES + kmscon:
        check_scheme(scheme)
    # a palette below the targets leaves the committed files as they are
    if problems:
        print(f"\n{len(problems)} pair(s) below the target, nothing written", file=sys.stderr)
        sys.exit(1)
    for scheme in SCHEMES:
        write_scheme(scheme)
    os.makedirs(os.path.join(HERE, "kmscon"), exist_ok=True)
    for scheme in kmscon:
        write_kmscon(scheme)


def write_scheme(scheme):
    def block(name, rgb):
        return f"[{name}]\nColor={rgb[0]},{rgb[1]},{rgb[2]}\n\n"
    bg = scheme.background
    out = ""
    out += block("Background", bg)
    out += block("BackgroundFaint", bg)
    out += block("BackgroundIntense", bg)
    for i in range(8):
        out += block(f"Color{i}", scheme.normal[i])
        out += block(f"Color{i}Faint", mix(scheme.normal[i], bg, FAINT_MIX))
        out += block(f"Color{i}Intense", scheme.intense[i])
    fg = scheme.foreground
    out += block("Foreground", fg)
    out += block("ForegroundFaint", mix(fg, bg, FAINT_MIX))
    out += block("ForegroundIntense", fg)
    out += ("[General]\nAnchor=0.5,0.5\nBlur=false\nColorRandomization=false\n"
            f"Description={scheme.name}\nFillStyle=Tile\nOpacity=1\nWallpaper=\nWallpaperFlipType=NoFlip\n"
            "WallpaperOpacity=1\n")
    with open(os.path.join(HERE, f"{scheme.id}.colorscheme"), "w") as f:
        f.write("# Generated by make_konsole.py\n" + out)
    # profile: dtterm-like scroll bar on the left; MC_SKIN makes Midnight Commander use mc-schiefer.ini
    with open(os.path.join(HERE, f"{scheme.id}.profile"), "w") as f:
        f.write("# Generated by make_konsole.py\n"
                f"[Appearance]\nColorScheme={scheme.id}\n"
                "Font=Noto Sans Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n\n"
                "[General]\nEnvironment=TERM=xterm-256color,COLORTERM=truecolor,MC_SKIN=schiefer\n"
                f"Name={scheme.name}\nParent=FALLBACK/\n\n"
                "[Scrolling]\nScrollBarPosition=0\n")


# ---------------------------------------------------------------- kmscon

# kmscon (libtsm) draws bold text in colors 0-7 with 8-15, like Konsole, so the checks above hold there too
KMSCON_NAMES = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "light-grey",
                "dark-grey", "light-red", "light-green", "light-yellow", "light-blue", "light-magenta",
                "light-cyan", "white"]
SLATE = (20, 26, 41)            # as in make_plymouth.py
GRAY = (0x55, 0x5b, 0x6b)      # hue of color 8 in the Schiefer scheme


def plymouth_colors(roles):
    """(screen, lit) of the boot screen: background and log text, the formulas of make_plymouth.py."""
    screen = mix(roles["bg"], SLATE, 0.86)
    lit = mix(mix(roles["bg"], (255, 255, 255), 0.8), roles["active"], 0.2)
    return screen, lit


def lighten(rgb, bg, need):
    """The hue and saturation of rgb at the lowest HLS lightness that reaches the contrast need on bg."""
    h, _, s = colorsys.rgb_to_hls(*(c / 255 for c in rgb))
    lo, hi = 0.0, 1.0
    for _ in range(30):
        m = (lo + hi) / 2
        c = tuple(round(v * 255) for v in colorsys.hls_to_rgb(h, m, s))
        if contrast(c, bg) >= need + 0.01:
            hi = m
        else:
            lo = m
    return tuple(round(v * 255) for v in colorsys.hls_to_rgb(h, hi, s))


def kmscon_scheme(fn):
    """Dark scheme of one palette: Plymouth background and text, hues of the Schiefer scheme."""
    short = (fn[len("Schiefer"):-len(".colors")] or "Schiefer").lower()
    screen, lit = plymouth_colors(sc.login_roles(os.path.join(ROOT, "colors", fn)))
    hues = SCHEMES[0].normal
    blue = contrast(lit, screen) ** 0.5            # the same contrast to the background and to light gray
    normal = ([(0, 0, 0)] + [lighten(hues[i], screen, blue if i == 4 else 4.5) for i in range(1, 7)]
              + [lit])
    intense = [lighten(GRAY, screen, 4.0)] + [lighten(hues[i], screen, 7.0) for i in range(1, 7)] + [(255, 255, 255)]
    return Scheme(short, f"kmscon {short}", screen, normal, intense, foreground=lit, dtterm=False)


def write_kmscon(scheme):
    """Lines for /etc/kmscon/kmscon.conf; kmscon has no include, so they are appended to that file."""
    def line(name, rgb):
        return f"palette-{name}={rgb[0]},{rgb[1]},{rgb[2]}\n"
    out = (f"# Schiefer colors for kmscon, palette {scheme.id}, like the boot screen. Generated by make_konsole.py.\n"
           "# Append to /etc/kmscon/kmscon.conf, then restart kmsconvt@ttyN.\n"
           "palette=custom\n")
    for i, name in enumerate(KMSCON_NAMES):
        out += line(name, color_of(scheme, i))
    out += line("foreground", scheme.foreground)
    out += line("background", scheme.background)
    out += "font-name=Noto Sans Mono\n"
    with open(os.path.join(HERE, "kmscon", f"{scheme.id}.conf"), "w") as f:
        f.write(out)


def color_of(scheme, i):
    return scheme.normal[i] if i < 8 else scheme.intense[i - 8]


if __name__ == "__main__":
    main()
