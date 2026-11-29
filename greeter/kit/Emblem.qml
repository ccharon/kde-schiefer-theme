/*
 * Emblem instead of a vendor logo: a workstation with a wire globe on the screen, on a raised tile
 * (tile: false leaves out the tile and draws only the workstation).
 * Colors from the palette, edges from the Motif formula.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import "Motif.js" as Motif

Bevel {
    id: em
    required property Pal pal
    property bool tile: true
    // share of the canvas the drawing takes; the drawing itself leaves 6 % above and below
    property real span: tile ? 0.86 : 0.82
    base: pal.bg
    depth: tile ? 2 : 0
    filled: tile
    implicitWidth: 4 * pal.u
    implicitHeight: implicitWidth

    Canvas {
        id: cv
        anchors.fill: parent
        anchors.margins: em.depth
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: em.pal
            function onActiveChanged() { cv.requestPaint(); }
            function onBgChanged() { cv.requestPaint(); }
            function onLampChanged() { cv.requestPaint(); }
        }
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const s = Math.round(Math.min(width, height) * em.span);
            const ox = Math.round((width - s) / 2), oy = Math.round((height - s) / 2);
            const bg = em.pal.bg, a = em.pal.active;
            const mb = Motif.colors(bg), ma = Motif.colors(a);
            const d = Math.max(1, Math.round(s * 0.012));
            // raised (or sunken, with lite and dark swapped) box in fractions of s
            const box = (x, y, w, h, face, lite, dark) => {
                x = Math.round(ox + x * s); y = Math.round(oy + y * s); w = Math.round(w * s); h = Math.round(h * s);
                ctx.fillStyle = dark; ctx.fillRect(x, y, w, h);
                ctx.fillStyle = lite; ctx.fillRect(x, y, w - d, h - d);
                ctx.fillStyle = face; ctx.fillRect(x + d, y + d, w - 2 * d, h - 2 * d);
                return [x, y, w, h];
            };
            box(0.40, 0.66, 0.20, 0.06, bg, mb.top, mb.bottom);
            box(0.30, 0.71, 0.40, 0.04, bg, mb.top, mb.bottom);
            box(0.10, 0.06, 0.80, 0.60, bg, mb.top, mb.bottom);
            const sc = box(0.17, 0.12, 0.66, 0.46, Qt.darker(ma.bottom, 1.3), mb.bottom, mb.top);
            ctx.fillStyle = em.pal.lamp;
            ctx.fillRect(Math.round(ox + 0.78 * s), Math.round(oy + 0.605 * s), Math.max(2, Math.round(0.04 * s)), Math.max(1, Math.round(0.02 * s)));

            // keyboard; below ~100 px the key rows merge, so it stays a plain bar with two grooves
            const kb = box(0.04, 0.80, 0.92, 0.14, bg, mb.top, mb.bottom);
            ctx.fillStyle = mb.bottom;
            const iw = kb[2] - 4 * d, ih = kb[3] - 4 * d;
            if (s >= 100) {
                const kw = iw / 14, kh = ih / 3;
                for (let row = 0; row < 3; ++row)
                    for (let k = 0; k < 14; ++k)
                        if (row < 2 || k < 2 || (k > 3 && k < 10) || k > 11)
                            ctx.fillRect(Math.round(kb[0] + 2 * d + k * kw + 1), Math.round(kb[1] + 2 * d + row * kh), Math.round(kw - 2), Math.round(kh - 2));
            } else {
                for (let row = 1; row < 3; ++row)
                    ctx.fillRect(kb[0] + 2 * d, Math.round(kb[1] + 2 * d + row * ih / 3) - 1, iw, 1);
            }

            // wire globe, night side stippled; fewer grid lines when small
            const r = Math.round(Math.min(sc[2], sc[3]) * 0.36), cx = Math.round(sc[0] + sc[2] / 2), cy = Math.round(sc[1] + sc[3] / 2);
            const globe = () => { ctx.beginPath(); ctx.arc(cx, cy, r, 0, 2 * Math.PI); };
            ctx.fillStyle = a; globe(); ctx.fill();
            ctx.fillStyle = ctx.createPattern(Qt.darker(ma.bottom, 1.15), Qt.Dense4Pattern); globe(); ctx.fill();
            ctx.save(); ctx.beginPath(); ctx.arc(cx - r * 0.32, cy - r * 0.32, r * 1.08, 0, 2 * Math.PI); ctx.clip();
            ctx.fillStyle = a; globe(); ctx.fill(); ctx.restore();
            ctx.save(); globe(); ctx.clip();
            ctx.strokeStyle = ma.top; ctx.lineWidth = 1;
            const n = r >= 20 ? 6 : 4;
            for (let i = 1; i < n; ++i) {
                const y = cy + r * Math.sin((i - n / 2) * Math.PI / (n + 0.5));
                const hw = Math.sqrt(r * r - (y - cy) * (y - cy));
                ctx.beginPath(); ctx.ellipse(cx - hw, y - hw * 0.12, 2 * hw, hw * 0.24); ctx.stroke();
            }
            for (let i = 0; i < n; ++i) {
                const rx = r * Math.abs(Math.cos(i * Math.PI / n + 0.2));
                ctx.beginPath(); ctx.ellipse(cx - rx, cy - r, 2 * rx, 2 * r); ctx.stroke();
            }
            ctx.restore();
        }
    }
}
