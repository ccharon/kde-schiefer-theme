"""Schiefer color core after Motif (Python version of schiefercolors.h).

Motif derives foreground, top and bottom shadow and select color from a background color.
The formula is taken exactly from Motif 2.3.8
(lib/Xm/Color.c: Brightness, CalculateColorsFor{Light,Dark,Medium}Background,
CalculateColorsRGB; constants from lib/Xm/ColorP.h and lib/Xm/Xm.h.in),
Copyright (c) 1987-2012 The Open Group, LGPL-2.1-or-later.

Like Motif it computes with 16 bits per channel (8 bit -> c * 257, as XQueryColor on
TrueColor screens) and C integer division (truncation toward zero). The way back to 8 bit
rounds like Qt (QColor::fromRgba64(v).red() = round(v / 257)), so Python, C++
(schiefercolors.h) and JS (greeter/kit/Motif.js) give the same values. common/test_colors.py checks this.

    motif_colors((190, 194, 211))
    -> {'fg': (0,0,0), 'top': (227,229,236), 'bottom': (105,107,116), 'select': (162,165,179), 'model': 'medium'}

SPDX-License-Identifier: LGPL-2.1-or-later
"""
import re

# lib/Xm/ColorP.h
XmMAX_SHORT = 65535
XmCOLOR_PERCENTILE = XmMAX_SHORT // 100          # 655

XmRED_LUMINOSITY = 0.30
XmGREEN_LUMINOSITY = 0.59
XmBLUE_LUMINOSITY = 0.11

XmINTENSITY_FACTOR = 75
XmLIGHT_FACTOR = 0
XmLUMINOSITY_FACTOR = 25

XmCOLOR_LITE_SEL_FACTOR = 15                      # toward black
XmCOLOR_LITE_BS_FACTOR = 40
XmCOLOR_LITE_TS_FACTOR = 20

XmCOLOR_DARK_SEL_FACTOR = 15                      # toward white
XmCOLOR_DARK_BS_FACTOR = 30
XmCOLOR_DARK_TS_FACTOR = 50

XmCOLOR_HI_SEL_FACTOR = 15
XmCOLOR_HI_BS_FACTOR = 40
XmCOLOR_HI_TS_FACTOR = 60

XmCOLOR_LO_SEL_FACTOR = 15
XmCOLOR_LO_BS_FACTOR = 60
XmCOLOR_LO_TS_FACTOR = 50

# lib/Xm/Xm.h.in (defaults of the XmScreen resources, in percent)
XmDEFAULT_DARK_THRESHOLD = 20
XmDEFAULT_LIGHT_THRESHOLD = 93
XmDEFAULT_FOREGROUND_THRESHOLD = 70

# Color.c: GetDefaultThresholdsForScreen
XmCOLOR_LITE_THRESHOLD = XmDEFAULT_LIGHT_THRESHOLD * XmCOLOR_PERCENTILE        # 60915
XmCOLOR_DARK_THRESHOLD = XmDEFAULT_DARK_THRESHOLD * XmCOLOR_PERCENTILE          # 13100
XmFOREGROUND_THRESHOLD = XmDEFAULT_FOREGROUND_THRESHOLD * XmCOLOR_PERCENTILE    # 45850


def _cdiv(a, b):
    """Integer division as in C (truncates toward zero, not down)."""
    q = abs(a) // abs(b)
    return q if (a >= 0) == (b >= 0) else -q


def to16(c):
    return c * 257


def to8(v):
    """16 -> 8 bit like Qt (QColor::red() of a 16-bit color = round(v / 257))."""
    return (v * 255 + 32767) // 65535


def brightness16(rgb16):
    """Color.c: Brightness(), 0 ... 65535."""
    red, green, blue = rgb16
    intensity = (red + green + blue) // 3
    luminosity = int((XmRED_LUMINOSITY * float(red))
                     + (XmGREEN_LUMINOSITY * float(green))
                     + (XmBLUE_LUMINOSITY * float(blue)))
    maxprimary = max(red, green, blue)
    minprimary = min(red, green, blue)
    light = (minprimary + maxprimary) // 2
    return ((intensity * XmINTENSITY_FACTOR)
            + (light * XmLIGHT_FACTOR)
            + (luminosity * XmLUMINOSITY_FACTOR)) // 100


def brightness(rgb):
    """Motif brightness of an 8-bit color as a fraction 0 ... 1."""
    return brightness16(tuple(to16(c) for c in rgb[:3])) / XmMAX_SHORT


def _medium_factors(b):
    """Percentages (top, bottom, select) of CalculateColorsForMediumBackground at brightness b."""
    ts = XmCOLOR_LO_TS_FACTOR + _cdiv(b * (XmCOLOR_HI_TS_FACTOR - XmCOLOR_LO_TS_FACTOR), XmMAX_SHORT)
    bs = XmCOLOR_LO_BS_FACTOR + _cdiv(b * (XmCOLOR_HI_BS_FACTOR - XmCOLOR_LO_BS_FACTOR), XmMAX_SHORT)
    sel = XmCOLOR_LO_SEL_FACTOR + _cdiv(b * (XmCOLOR_HI_SEL_FACTOR - XmCOLOR_LO_SEL_FACTOR), XmMAX_SHORT)
    return ts, bs, sel


def motif_colors16(bg16):
    """Color.c: CalculateColorsRGB() on 16-bit values -> dict with fg/top/bottom/select (16 bit)."""
    b = brightness16(bg16)
    fg = (0, 0, 0) if b > XmFOREGROUND_THRESHOLD else (XmMAX_SHORT,) * 3

    def toward_black(f):
        return tuple(c - _cdiv(c * f, 100) for c in bg16)

    def toward_white(f):
        return tuple(c + _cdiv(f * (XmMAX_SHORT - c), 100) for c in bg16)

    if b < XmCOLOR_DARK_THRESHOLD:
        m = "dark"
        sel = toward_white(XmCOLOR_DARK_SEL_FACTOR)
        bs = toward_white(XmCOLOR_DARK_BS_FACTOR)
        ts = toward_white(XmCOLOR_DARK_TS_FACTOR)
    elif b > XmCOLOR_LITE_THRESHOLD:
        m = "light"
        sel = toward_black(XmCOLOR_LITE_SEL_FACTOR)
        bs = toward_black(XmCOLOR_LITE_BS_FACTOR)
        ts = toward_black(XmCOLOR_LITE_TS_FACTOR)
    else:
        m = "medium"
        fts, fbs, fsel = _medium_factors(b)
        sel = toward_black(fsel)
        bs = toward_black(fbs)
        ts = toward_white(fts)
    return {"fg": fg, "top": ts, "bottom": bs, "select": sel, "model": m}


def motif_colors(rgb):
    """8-bit color (r, g, b) -> dict fg/top/bottom/select as 8-bit tuples, plus 'model'."""
    c16 = motif_colors16(tuple(to16(c) for c in rgb[:3]))
    out = {k: tuple(to8(v) for v in c16[k]) for k in ("fg", "top", "bottom", "select")}
    out["model"] = c16["model"]
    return out


# ---------------------------------------------------------------- backdrop ramp
# Source of the ramp tables in schiefercolors.h, the backdrop plugin (Palette.js) and the SDDM theme
# (backdrops/twill.js); common/make_tables.py writes them.

# Offsets of the six pattern levels from the base color (level 2); with BACKDROP_BASE this gives the
# original slate blue palette.
RAMP_DELTA = ((-20, -23, -27), (-10, -11, -13), (0, 0, 0), (10, 11, 11), (22, 22, 21), (36, 35, 33))
BACKDROP_BASE = (104, 121, 155)      # #68799b; twill in this color is the image of wallpaper/apply.sh

# Backdrop patterns in menu order: key (file name, stored in user configs), English and German name.
# SOLID is the plugin's plain fill, which has no tile of its own.
PATTERNS = (("koeper", "Twill", "Köper"), ("leinen", "Linen", "Leinen"), ("rauten", "Diamonds", "Rauten"),
            ("granit", "Granite", "Granit"), ("wellen", "Waves", "Wellen"), ("pflaster", "Paving", "Pflaster"))
SOLID = ("flach", "Solid", "Einfarbig")


def ramp(rgb):
    """8-bit base color -> six levels. A channel that would leave 0..255 is shifted as a whole,
    so the relief stays and very light or dark colors change slightly."""
    base = rgb[:3]
    shift = []
    for k in range(3):
        lo, hi = base[k] + RAMP_DELTA[0][k], base[k] + RAMP_DELTA[5][k]
        shift.append(255 - hi if hi > 255 else -lo if lo < 0 else 0)
    return [tuple(base[k] + d[k] + shift[k] for k in range(3)) for d in RAMP_DELTA]


# ---------------------------------------------------------------- small helpers

def luminance(rgb):
    """WCAG relative luminance of an 8-bit color."""
    def ch(v):
        v /= 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * ch(rgb[0]) + 0.7152 * ch(rgb[1]) + 0.0722 * ch(rgb[2])


def contrast(a, b):
    """WCAG contrast ratio of two 8-bit colors."""
    la, lb = sorted((luminance(a), luminance(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def parse(spec):
    """'#rrggbb', 'rrggbb', 'r,g,b', KDE's 'r,g,b,a' or a tuple of ints -> (r, g, b); ValueError otherwise."""
    if isinstance(spec, (tuple, list)):
        if not all(type(v) is int for v in spec[:3]):
            raise ValueError(f"color channels must be integers: {spec!r}")
        rgb = tuple(spec[:3])
    elif not isinstance(spec, str):
        raise ValueError(f"not a color (#rrggbb or r,g,b): {spec!r}")
    else:
        s = spec.strip()
        if re.fullmatch(r"#?[0-9a-fA-F]{6}", s):
            rgb = tuple(int(s.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4))
        elif re.fullmatch(r"\s*-?[0-9]+\s*(,\s*-?[0-9]+\s*){2,3}", s):
            rgb = tuple(int(v) for v in s.split(",")[:3])
        else:
            raise ValueError(f"not a color (#rrggbb or r,g,b): {spec!r}")
    if len(rgb) != 3 or not all(0 <= v <= 255 for v in rgb):
        raise ValueError(f"color channels must be three values 0-255: {spec!r}")
    return rgb


def hexcolor(rgb):
    return "#%02x%02x%02x" % tuple(rgb[:3])


def kde(rgb):
    """KDE notation 'r,g,b'."""
    return "%d,%d,%d" % tuple(rgb[:3])


def mix(a, b, t):
    """Linear mix in sRGB like KColorUtils::mix; rounds halves to even, so it can be 1/255 off KDE's result."""
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a[:3], b[:3]))


def qgray(rgb):
    """Qt: qGray() = (11 r + 16 g + 5 b) / 32."""
    r, g, b = rgb[:3]
    return (r * 11 + g * 16 + b * 5) // 32


def factors(rgb):
    """Mix fractions of the Motif formula for an 8-bit color: (top, bottom, select) as 0 ... 1.

    In the medium branch  top = mix(bg, white, top),  bottom = mix(bg, black, bottom),
    select = mix(bg, black, select). Styles that cannot compute (Plasma SVG, GTK CSS) use
    these as a fixed approximation around a reference color. In the dark and light branches a
    negative value means the opposite direction (dark: bottom/select toward white; light: top toward black)."""
    b = brightness16(tuple(to16(c) for c in rgb[:3]))
    if b < XmCOLOR_DARK_THRESHOLD:
        return (XmCOLOR_DARK_TS_FACTOR / 100, -XmCOLOR_DARK_BS_FACTOR / 100, -XmCOLOR_DARK_SEL_FACTOR / 100)
    if b > XmCOLOR_LITE_THRESHOLD:
        return (-XmCOLOR_LITE_TS_FACTOR / 100, XmCOLOR_LITE_BS_FACTOR / 100, XmCOLOR_LITE_SEL_FACTOR / 100)
    return tuple(f / 100 for f in _medium_factors(b))


# ---------------------------------------------------------------- login and boot screens

def login_roles(scheme_path):
    """Colors of the login and boot screens from a KDE color scheme (colors/*.colors). The roles are the
    ones the lock screen takes through Kirigami (greeter/kit/Pal.qml); the settings module maps them
    the same way for SDDM (settings/lib/schiefersettings.cpp)."""
    import configparser
    cp = configparser.ConfigParser(interpolation=None, strict=False)
    cp.optionxform = str
    with open(scheme_path, encoding="utf-8") as f:
        cp.read_file(f)

    def get(group, key):
        return parse(cp.get(group, key))
    return {
        "bg": get("Colors:Window", "BackgroundNormal"),
        "fg": get("Colors:Window", "ForegroundNormal"),
        "field": get("Colors:View", "BackgroundNormal"),
        "fieldText": get("Colors:View", "ForegroundNormal"),
        "active": get("Colors:Selection", "BackgroundNormal"),
        "activeText": get("Colors:Selection", "ForegroundNormal"),
        "panel": get("Colors:Complementary", "BackgroundNormal"),
        "alert": get("Colors:Window", "ForegroundNegative"),
        "desktop": parse(cp.get("Schiefer", "DesktopColors").split(",")[0]),
    }


SLATE = (20, 26, 41)    # rgb of Qt.rgba(0.08, 0.10, 0.16), the tint of the clock field (greeter/kit/SevenSeg.qml)


def boot_colors(roles):
    """Boot screen (Plymouth) and kmscon: screen, sunken progress trough and lit log text.
    The clock field tints the dialog color with SLATE at 0.72; the screen goes darker (0.86) so it reads
    as a console, the trough darker still (0.93) so it sinks into it. lit is SevenSeg's litColor."""
    bg = roles["bg"]
    return {"screen": mix(bg, SLATE, 0.86), "trough": mix(bg, SLATE, 0.93),
            "lit": mix(mix(bg, (255, 255, 255), 0.8), roles["active"], 0.2)}
