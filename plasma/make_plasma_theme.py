#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Generates the "Schiefer" Plasma theme (Motif/CDE edges) as SVG frame pieces.

    python3 make_plasma_theme.py [DIR/schiefer]     (default: plasma/schiefer next to this script)

Each frame (FrameSvg prefix) is described as a small pixel image (border c pixels, center
4 pixels) and cut into the nine pieces topleft ... bottomright. Colors use the Plasma color
classes (ColorScheme-*), so the theme follows the active color scheme. Surfaces use
ColorScheme-Background, which KSvg takes from the Kirigami.Theme of the item: a control has the
color of the color set around it, as in Motif (front panel color in the panel). Margins
(hint-*-margin) follow Breeze with room for the wider Motif edges.
"""
import json
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
try:
    with open(os.path.join(HERE, "..", "VERSION"), encoding="utf-8") as _f:
        VERSION = _f.read().strip()
except OSError:
    VERSION = "0"
DEST = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "schiefer"))
if os.path.basename(DEST) != "schiefer":
    sys.exit("target directory must be named schiefer: " + DEST)

sys.path.insert(0, os.path.join(os.path.dirname(HERE), "common"))
import schiefercolors  # noqa: E402  (Motif color formula, shared with Qt style, decoration and palettes)
import configparser  # noqa: E402

# Colors baked into the SVGs for programs that ignore the ColorScheme classes: the "Schiefer" palette.
_scheme = configparser.ConfigParser(interpolation=None, strict=False)
_scheme.optionxform = str
with open(os.path.join(HERE, "..", "colors", "Schiefer.colors"), encoding="utf-8") as _f:
    _scheme.read_file(_f)


def scheme_color(group, key):
    return schiefercolors.hexcolor(schiefercolors.parse(_scheme.get("Colors:" + group, key)))


# Edge colors after Motif: top = mix(surface, white, f_top), bottom = mix(surface, black, f_bottom),
# select (grooves, pressed) = mix(surface, black, 0.15). SVG cannot compute, so the color comes from
# the ColorScheme classes at runtime and the opacity of the white or black layer is fixed.
# In Motif the fractions depend on the surface brightness. Here they are exact for the main window
# of the "Schiefer" palette (190,194,211: 57 % / 45 %). The other light palettes (brightness
# 72-79 %) differ by at most 1 percentage point; for Basalt (31 %) the exact values would be
# 53 % / 54 %, so its edges are a little lighter than in the Qt style.
REF_BG = schiefercolors.parse(_scheme.get("Colors:Window", "BackgroundNormal"))
_TS, _BS, _SEL = schiefercolors.factors(REF_BG)
LIGHT = ("#ffffff", _TS)
DARK = ("#000000", _BS)
SELECT = ("#000000", _SEL)   # Motif select color: grooves, pressed buttons (exact in the medium branch)
OUTLINE = ("#000000", 0.62)

# Controls have 1 px edges and a 1 px highlight ring outside them, as CDE sets it
# (dtsession sys.resources: enableThinThickness, highlightThickness 1) and the Qt style draws it.
# Panel and popups keep 2 px.
THIN = 1

BG = "ColorScheme-Background"
VIEW = "ColorScheme-ViewBackground"
HL = "ColorScheme-Highlight"
NEUTRAL = "ColorScheme-NeutralText"
TEXT = "ColorScheme-Text"

STYLE = f"""<style type="text/css" id="current-color-scheme">
.ColorScheme-Background {{ color:{scheme_color("Window", "BackgroundNormal")}; }}
.ColorScheme-ViewBackground {{ color:{scheme_color("View", "BackgroundNormal")}; }}
.ColorScheme-Highlight {{ color:{scheme_color("Selection", "BackgroundNormal")}; }}
.ColorScheme-NeutralText {{ color:{scheme_color("Window", "ForegroundNeutral")}; }}
.ColorScheme-Text {{ color:{scheme_color("Window", "ForegroundNormal")}; }}
</style>"""

MID = 4  # width of the center pieces


# ---------------------------------------------------------------- pixel model
# A pixel is a list of layers: ("class", class name, opacity) or ("rgb", color, opacity)

def cls(name, op=1.0):
    return ("class", name, op)


def rgb(spec):
    return ("rgb", spec[0], spec[1])


def bevel_side(x, y, W, H, d):
    """Motif bevel like Helper::renderBevel: True = light edge, False = shadow edge."""
    if y == d and x <= W - 1 - d:
        return True
    if x == d and y <= H - 1 - d:
        return True
    return False


def make_image(W, H, pixel):
    """pixel(x, y, W, H, depth) -> layer list, depth = distance to the nearest border."""
    return [[pixel(x, y, W, H, min(x, y, W - 1 - x, H - 1 - y)) for x in range(W)] for y in range(H)]


def make_frame(c, pixel):
    """Raster image of size (2c+MID)^2."""
    return make_image(2 * c + MID, 2 * c + MID, pixel)


def bevel_pixel(width, edge=BG, fill=BG, sunken=False, fill_layers=(), outline=False, open_side=None, inset=0):
    """Returns a pixel function for a bevel frame.
       outline: 1 px dark outline outside the bevel; open_side: 'bottom'/'top'/... for tabs;
       inset: transparent pixels outside the bevel (room for the Motif highlight ring)."""
    off = (1 if outline else 0) + inset

    def px(x, y, W, H, d):
        # open side: act as if the rectangle continued there
        xx, yy, WW, HH = x, y, W, H
        if open_side == "bottom":
            HH = H + 16
        elif open_side == "top":
            yy, HH = y + 16, H + 16
        elif open_side == "right":
            WW = W + 16
        elif open_side == "left":
            xx, WW = x + 16, W + 16
        dd = min(xx, yy, WW - 1 - xx, HH - 1 - yy)
        if dd < inset:
            return []
        if outline and dd == inset:
            return [cls(edge), rgb(OUTLINE)]
        if dd - off < width:
            light = bevel_side(xx - off, yy - off, WW - 2 * off, HH - 2 * off, dd - off)
            if sunken:
                light = not light
            return [cls(edge), rgb(LIGHT if light else DARK)]
        return [cls(fill)] + list(fill_layers)
    return px


def empty_pixel(x, y, W, H, d):
    return []


def ring_pixel(depth, layer):
    def px(x, y, W, H, d):
        return [layer] if d == depth else []
    return px


def fill_pixel(layers):
    def px(x, y, W, H, d):
        return list(layers)
    return px


def etched_line_pixel(where, inset):
    """Etched double line along one edge (headers and footers), ending `inset` pixels before the borders."""
    def px(x, y, W, H, d):
        if where == "bottom":
            if x < inset or x > W - 1 - inset:
                return []
            if y == H - 2:
                return [rgb(DARK)]
            if y == H - 1:
                return [rgb(LIGHT)]
        if where == "top":
            if x < inset or x > W - 1 - inset:
                return []
            if y == 0:
                return [rgb(DARK)]
            if y == 1:
                return [rgb(LIGHT)]
        return []
    return px


# ---------------------------------------------------------------- SVG output

def transparent(x, y, w, h, eid=None):
    """Invisible rectangle: sets the size of a piece or carries a hint."""
    i = f'id="{eid}" ' if eid else ""
    return f'<rect {i}x="{x}" y="{y}" width="{w}" height="{h}" fill="#000000" fill-opacity="0"/>'


class Sheet:
    def __init__(self):
        self.parts = []
        self.y = 0
        self.width = 10

    def _layers_svg(self, x, y, w, h, layers):
        out = []
        for kind, val, op in layers:
            o = "" if op >= 1 else f' fill-opacity="{op:g}"'
            if kind == "class":
                out.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" class="{val}" style="fill:currentColor"{o}/>')
            else:
                out.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{val}"{o}/>')
        return out

    def _body(self, img, x0, y0, x1, y1, ox, oy):
        """SVG elements of the image region [x0,x1)x[y0,y1) at position (ox, oy)."""
        body = [transparent(ox, oy, x1 - x0, y1 - y0)]
        # Horizontal runs per row, then merge equal runs vertically. Single 1 px rectangles
        # leave semi-transparent seams when stretched.
        runs = []
        for y in range(y0, y1):
            x = x0
            while x < x1:
                spec = img[y][x]
                run = 1
                while x + run < x1 and img[y][x + run] == spec:
                    run += 1
                runs.append([x, y, run, 1, spec])
                x += run
        merged = []
        for r in runs:
            for m in merged:
                if m[0] == r[0] and m[2] == r[2] and m[4] == r[4] and m[1] + m[3] == r[1]:
                    m[3] += 1
                    break
            else:
                merged.append(r)
        for x, y, w, h, spec in merged:
            if spec:
                body += self._layers_svg(ox + x - x0, oy + y - y0, w, h, spec)
        return body

    def _piece(self, eid, img, x0, y0, x1, y1, ox, oy):
        self.parts.append(f'<g id="{eid}">' + "".join(self._body(img, x0, y0, x1, y1, ox, oy)) + "</g>")

    def margins(self, prefix, margins, x, y):
        """hint-*-margin rectangles; margins = (left, top, right, bottom)."""
        ml, mt, mr, mb = margins
        hints = [("hint-left-margin", ml, 1), ("hint-top-margin", 1, mt),
                 ("hint-right-margin", mr, 1), ("hint-bottom-margin", 1, mb)]
        for i, (name, w, h) in enumerate(hints):
            self.parts.append(transparent(x + i * 20, y, w, h, prefix + name))

    def frame(self, prefix, c, pixel, margins=None):
        """Nine pieces of a frame; margins = (left, top, right, bottom) or None."""
        img = make_frame(c, pixel)
        p = (prefix + "-") if prefix else ""
        n = 2 * c + MID
        ox, oy = 0, self.y
        cuts = {"topleft": (0, 0, c, c), "top": (c, 0, c + MID, c), "topright": (c + MID, 0, n, c),
                "left": (0, c, c, c + MID), "center": (c, c, c + MID, c + MID), "right": (c + MID, c, n, c + MID),
                "bottomleft": (0, c + MID, c, n), "bottom": (c, c + MID, c + MID, n),
                "bottomright": (c + MID, c + MID, n, n)}
        gap = 2
        positions = {"topleft": (0, 0), "top": (1, 0), "topright": (2, 0), "left": (0, 1), "center": (1, 1),
                     "right": (2, 1), "bottomleft": (0, 2), "bottom": (1, 2), "bottomright": (2, 2)}
        cell = max(c, MID) + gap
        for name, (x0, y0, x1, y1) in cuts.items():
            gx, gy = positions[name]
            self._piece(p + name, img, x0, y0, x1, y1, ox + gx * cell, oy + gy * cell)
        hx = ox + 3 * cell + 4
        if margins is not None:
            self.margins(p, margins, hx, oy)
        self.parts.append(transparent(hx + 90, oy, 1, 1, p + "hint-stretch-borders"))
        self.width = max(self.width, hx + 120)
        self.y += 3 * cell + 8

    def element(self, eid, w, h, pixel):
        """Single element (no frame), pixel(x, y, W, H, depth) -> layers as for frame()."""
        img = make_image(w, h, pixel)
        self._piece(eid, img, 0, 0, w, h, 0, self.y)
        self.width = max(self.width, w + 4)
        self.y += h + 6

    def raw(self, eid, w, h, inner):
        """Free SVG element (coordinates 0..w/0..h), for example circles."""
        self.parts.append(f'<g id="{eid}" transform="translate(0,{self.y})">{transparent(0, 0, w, h)}{inner}</g>')
        self.width = max(self.width, w + 4)
        self.y += h + 6

    def marker(self, eid, w=1, h=1):
        self.parts.append(transparent(self.width + 10, self.y, w, h, eid))
        self.y += h + 4

    def save(self, path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as f:
            f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.width + 40}" height="{self.y + 10}">\n')
            f.write("<!-- Schiefer: generated by make_plasma_theme.py, do not edit -->\n")
            f.write(STYLE + "\n")
            f.write("\n".join(self.parts))
            f.write("\n</svg>\n")


# ---------------------------------------------------------------- Theme files

def raised(width, **kw):
    return bevel_pixel(width, **kw)


def sunken(width, **kw):
    return bevel_pixel(width, sunken=True, **kw)


# a third of the way to the light edge, as the dock draws hover (SchieferScheme::hoverColor)
HOVER_TINT = rgb(("#ffffff", round(_TS / 3, 3)))
SELECT_FILL = rgb(SELECT)


def etched_in(extra=(), **kw):
    """Sunken 1 px edge around the select color, like Motif menu entries (CDE enableEtchedInMenu)."""
    return sunken(THIN, fill_layers=[SELECT_FILL, *extra], **kw)


def inner_tint(x, y, W, H, d):
    return [HOVER_TINT] if d >= THIN else []


def popup_background(margins):
    s = Sheet()
    s.frame("", 3, raised(2, outline=True), margins)
    return s


def build(dest):
    files = {}

    # Panel: raised surface (CDE front panel)
    s = Sheet()
    s.frame("", 2, raised(2), (4, 4, 4, 4))
    files["widgets/panel-background"] = s

    # Popups, menus, plasmoid backgrounds
    files["dialogs/background"] = popup_background((6, 6, 6, 6))
    files["widgets/background"] = popup_background((14, 14, 14, 14))
    files["widgets/translucentbackground"] = popup_background((14, 14, 14, 14))

    # Tooltip: plain with a dark outline (color = tooltip color group)
    s = Sheet()
    s.frame("", 1, bevel_pixel(0, outline=True), (4, 4, 4, 4))
    files["widgets/tooltip"] = s

    # task bar like the dtwm icon box: open windows flat, minimized ones raised
    s = Sheet()
    m = (5, 4, 5, 4)
    s.frame("normal", 2, empty_pixel, m)
    s.frame("normal-hover", 2, fill_pixel([HOVER_TINT]), m)
    s.frame("hover", 2, fill_pixel([HOVER_TINT]), m)
    s.frame("launcher-hover", 2, raised(THIN, fill_layers=[HOVER_TINT]), m)
    s.frame("focus", 2, etched_in(), m)
    s.frame("focus-hover", 2, etched_in([HOVER_TINT]), m)
    s.frame("minimized", 2, raised(THIN), m)
    s.frame("minimized-hover", 2, raised(THIN, fill_layers=[HOVER_TINT]), m)
    s.frame("attention", 2, raised(THIN, fill_layers=[cls(NEUTRAL, 0.35)]), m)
    s.frame("attention-hover", 2, raised(THIN, fill_layers=[cls(NEUTRAL, 0.45)]), m)
    s.frame("progress", 2, lambda x, y, W, H, d: [] if d < THIN else [cls(HL, 0.45)], m)
    files["widgets/tasks"] = s

    # Buttons: 1 px edge inside a free pixel, where the focus ring goes (Motif highlight ring)
    s = Sheet()
    s.frame("normal", 2, raised(THIN, inset=1), (6, 6, 6, 6))
    s.frame("pressed", 2, sunken(THIN, fill_layers=[SELECT_FILL], inset=1), (6, 6, 6, 6))
    s.frame("hover", 2, lambda x, y, W, H, d: [] if d < 1 + THIN else [HOVER_TINT], (0.001, 0.001, 0.001, 0.001))
    s.frame("focus", 2, ring_pixel(0, cls(HL)), (0.001, 0.001, 0.001, 0.001))
    s.frame("toolbutton-hover", 2, raised(THIN, fill_layers=[HOVER_TINT], inset=1), (4, 4, 4, 4))
    s.frame("toolbutton-pressed", 2, sunken(THIN, fill_layers=[SELECT_FILL], inset=1), (4, 4, 4, 4))
    s.frame("toolbutton-focus", 2, ring_pixel(0, cls(HL)), (0.001, 0.001, 0.001, 0.001))
    files["widgets/button"] = s

    # Input fields: 1 px sunken edge, focus as the highlight ring outside it
    s = Sheet()
    s.frame("base", 2, sunken(THIN, fill=VIEW, inset=1), (6, 6, 6, 6))
    s.frame("hover", 3, empty_pixel, (0.001, 0.001, 0.001, 0.001))
    s.frame("focus", 3, ring_pixel(0, cls(HL)), (0.001, 0.001, 0.001, 0.001))
    s.marker("hint-focus-over-base")
    files["widgets/lineedit"] = s

    # Frames
    s = Sheet()
    s.frame("plain", 2, lambda x, y, W, H, d: [cls(BG)], (6, 6, 6, 6))
    s.frame("raised", 2, raised(THIN), (6, 6, 6, 8))
    s.frame("sunken", 2, sunken(THIN), (6, 6, 6, 6))
    files["widgets/frame"] = s

    # List items in popups (Kickoff, system tray ...): etched in with the select color like Qt menus
    # (CDE enableEtchedInMenu)
    s = Sheet()
    s.frame("normal", 2, empty_pixel, (6, 6, 6, 6))
    s.frame("hover", 2, etched_in(), (6, 6, 6, 6))
    s.frame("pressed", 2, sunken(THIN, fill=HL), (6, 6, 6, 6))
    s.frame("section", 2, etched_line_pixel("bottom", 0), (6, 6, 6, 6))
    s.element("separator", 8, 2, lambda x, y, w, h, d: [rgb(DARK)] if y == 0 else [rgb(LIGHT)])
    files["widgets/listitem"] = s

    s = Sheet()
    s.frame("normal", 2, empty_pixel, (5, 5, 5, 5))
    s.frame("hover", 2, raised(THIN), (5, 5, 5, 5))
    s.frame("selected", 2, raised(THIN, fill=HL), (5, 5, 5, 5))
    s.frame("selected+hover", 2, raised(THIN, fill=HL, fill_layers=[HOVER_TINT]), (5, 5, 5, 5))
    files["widgets/viewitem"] = s

    s = Sheet()
    s.frame("normal", 2, empty_pixel, (8, 8, 8, 8))
    s.frame("hover", 2, etched_in(), (8, 8, 8, 8))
    s.frame("pressed", 2, etched_in(), (8, 8, 8, 8))
    files["widgets/menubaritem"] = s

    # Popup headers and footers: only an etched line, ending before the popup bevel
    s = Sheet()
    s.frame("header", 6, etched_line_pixel("bottom", 3), None)
    s.frame("footer", 6, etched_line_pixel("top", 3), None)
    s.margins("", (6, 4, 6, 4), 200, 0)
    files["widgets/plasmoidheading"] = s

    # Tabs: three raised edges
    s = Sheet()
    s.frame("north-active-tab", 2, raised(THIN, open_side="bottom"), (6, 10, 6, 10))
    s.frame("south-active-tab", 2, raised(THIN, open_side="top"), (6, 10, 6, 10))
    s.frame("west-active-tab", 2, raised(THIN, open_side="right"), (4, 6, 8, 6))
    s.frame("east-active-tab", 2, raised(THIN, open_side="left"), (8, 6, 4, 6))
    files["widgets/tabbar"] = s

    # Scroll bar as Motif's: sunken groove in the select color, raised slider, no hover,
    # 11 px slider inside the 1 px edge
    s = Sheet()
    trough = etched_in()
    s.frame("background-vertical", 2, trough, None)
    s.frame("background-horizontal", 2, trough, None)
    s.frame("slider", 2, raised(THIN), None)
    s.frame("mouseover-slider", 2, raised(THIN), None)
    # the slider touches the trough edge, as in Motif
    for pre in ("slider", "mouseover-slider"):
        for side in ("left", "top", "right", "bottom"):
            s.parts.append(transparent(300, 0, THIN, THIN, f"{pre}-hint-{side}-inset"))
    s.parts.append(transparent(320, 0, 11 + 2 * THIN, 11 + 2 * THIN, "hint-scrollbar-size"))
    files["widgets/scrollbar"] = s

    # Slider: sunken groove, fill, raised handle with a center groove
    s = Sheet()
    s.frame("groove", 4, etched_in(), None)
    s.frame("groove-highlight", 4, sunken(THIN, fill=HL), None)

    def thumb(horizontal):
        def px(x, y, w, h, d):
            if d < THIN:
                return [cls(BG), rgb(LIGHT if bevel_side(x, y, w, h, d) else DARK)]
            mid = (w // 2) if horizontal else (h // 2)
            pos = x if horizontal else y
            if pos == mid - 1:
                return [cls(BG), rgb(DARK)]
            if pos == mid:
                return [cls(BG), rgb(LIGHT)]
            return [cls(BG)]
        return px

    s.element("horizontal-slider-handle", 20, 20, thumb(True))
    s.element("vertical-slider-handle", 20, 20, thumb(False))
    s.element("horizontal-slider-hover", 20, 20, inner_tint)
    s.element("vertical-slider-hover", 20, 20, inner_tint)
    s.element("horizontal-slider-focus", 20, 20, ring_pixel(THIN, cls(HL)))
    s.element("vertical-slider-focus", 20, 20, ring_pixel(THIN, cls(HL)))
    s.element("horizontal-slider-shadow", 20, 20, empty_pixel)
    s.element("vertical-slider-shadow", 20, 20, empty_pixel)
    s.marker("hint-handle-size", 20, 20)
    files["widgets/slider"] = s

    # Radio button: sunken circle in the background color, filled with the highlight color when checked
    # (CDE enableToggleVisual/enableToggleColor, as in the Qt style)
    import math

    def arc(cx, cy, r, a0, a1, color, op, width=2):
        p0 = (cx + r * math.cos(math.radians(a0)), cy - r * math.sin(math.radians(a0)))
        p1 = (cx + r * math.cos(math.radians(a1)), cy - r * math.sin(math.radians(a1)))
        return (f'<path d="M {p0[0]:.3f} {p0[1]:.3f} A {r} {r} 0 0 0 {p1[0]:.3f} {p1[1]:.3f}" fill="none" '
                f'stroke="{color}" stroke-opacity="{op}" stroke-width="{width}"/>')

    s = Sheet()
    edge = 7 - THIN / 2
    disc = (f'<circle cx="8" cy="8" r="7" class="{BG}" style="fill:currentColor"/>'
            + arc(8, 8, edge, 45, 225, DARK[0], DARK[1], THIN) + arc(8, 8, edge, 225, 405, LIGHT[0], LIGHT[1], THIN))
    s.raw("normal", 16, 16, disc)
    inner = 7 - THIN
    s.raw("hover", 16, 16, f'<circle cx="8" cy="8" r="{inner}" fill="{HOVER_TINT[1]}" fill-opacity="{HOVER_TINT[2]}"/>')
    s.raw("checked", 16, 16, "")
    s.raw("symbol", 2 * inner, 2 * inner, f'<circle cx="{inner}" cy="{inner}" r="{inner}" class="{HL}" style="fill:currentColor"/>')
    # highlight ring directly around the 16 px disc
    s.raw("focus", 18, 18, f'<circle cx="9" cy="9" r="7.5" fill="none" class="{HL}" style="stroke:currentColor" stroke-width="1"/>')
    s.raw("shadow", 22, 22, "")
    s.marker("hint-size", 16, 16)
    files["widgets/radiobutton"] = s

    # Switch: sunken groove (off: gray, on: highlight), raised square handle
    s = Sheet()
    def bar(prefix, fill_layers):
        img = make_frame(6, sunken(THIN, fill_layers=fill_layers))   # 16 px high like the handle
        n = len(img)
        s._piece(prefix + "-left", img, 0, 0, 6, n, 0, s.y)
        s._piece(prefix + "-center", img, 6, 0, 6 + MID, n, 10, s.y)
        s._piece(prefix + "-right", img, 6 + MID, 0, n, n, 20, s.y)
        s.y += n + 6
    bar("inactive", [SELECT_FILL])
    bar("active", [cls(HL, 0.85)])

    # PlasmaComponents shows handle-hover and handle-pressed instead of handle, so each is a whole knob
    s.element("handle", 16, 16, raised(THIN))
    s.element("handle-hover", 16, 16, raised(THIN, fill_layers=[HOVER_TINT]))
    s.element("handle-pressed", 16, 16, sunken(THIN, fill_layers=[SELECT_FILL]))
    s.element("handle-focus", 18, 18, ring_pixel(0, cls(HL)))
    s.element("handle-shadow", 16, 16, empty_pixel)
    s.marker("hint-bar-size", 34, 16)
    s.marker("hint-stretch-borders")
    files["widgets/switch"] = s

    # Check box: PlasmaComponents draws the raised button frame and lays this element over it while checked.
    # It covers the button with the Motif toggle: sunken 1 px edge, select color, check mark in text color.
    s = Sheet()
    # without the size rectangle, raw() sets its own
    box = s._body(make_image(16, 16, etched_in(inset=1)), 0, 0, 16, 16, 0, 0)[1:]
    s.raw("checkbox", 16, 16, "".join(box) + f'<path d="M 4 8 L 7 11 L 12.5 4.5" fill="none" class="{TEXT}" '
                                       'style="stroke:currentColor" stroke-width="2" stroke-linejoin="miter"/>')
    files["widgets/checkmarks"] = s

    # separator lines
    s = Sheet()
    s.element("horizontal-line", 16, 2, lambda x, y, w, h, d: [rgb(DARK)] if y == 0 else [rgb(LIGHT)])
    s.element("vertical-line", 2, 16, lambda x, y, w, h, d: [rgb(DARK)] if x == 0 else [rgb(LIGHT)])
    files["widgets/line"] = s

    # ---- write
    # only ever delete a directory named schiefer that an earlier run created
    if os.path.isdir(dest) and os.path.exists(os.path.join(dest, ".schiefer-generated")):
        shutil.rmtree(dest)
    os.makedirs(dest, exist_ok=True)
    open(os.path.join(dest, ".schiefer-generated"), "w").close()
    for rel, sheet in files.items():
        sheet.save(os.path.join(dest, rel + ".svg"))
    # Translucent variants: the same opaque files, so nothing falls back to Breeze
    for variant in ("solid", "translucent", "opaque"):
        for rel in ("dialogs/background", "widgets/panel-background", "widgets/tooltip",
                    "widgets/background"):
            files[rel].save(os.path.join(dest, variant, rel + ".svg"))

    meta = {
        "KPlugin": {
            "Authors": [{"Name": "Schiefer"}],
            "Category": "",
            "Description": "Motif/CDE-like edges based on the Breeze spacing",
            "Description[de]": "Motif/CDE-artige Kanten auf Basis der Breeze-Abstände",
            "EnabledByDefault": True,
            "Id": "schiefer",
            "License": "GPL-2.0-or-later",
            "Name": "Schiefer",
            "Version": VERSION,
        },
        "X-Plasma-API": "5.0",
    }
    with open(os.path.join(dest, "metadata.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=4, ensure_ascii=False)
    with open(os.path.join(dest, "plasmarc"), "w", encoding="utf-8") as f:
        f.write("[ContrastEffect]\nenabled=false\n\n[BlurBehindEffect]\nenabled=false\n\n"
                "[AdaptiveTransparency]\nenabled=false\n")
    print(dest)


if __name__ == "__main__":
    build(DEST)
