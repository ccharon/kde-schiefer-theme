/*
 * Dialog pictograms in the style of the emblem: "lock" (padlock) or "warning" (triangle with "!").
 * Face in the active color, light edge top left, shadow bottom right (Motif formula), cut-outs in
 * the deep shadow. tile: true puts it on a raised tile like the emblem.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import "Motif.js" as Motif

Bevel {
    id: pg
    required property Pal pal
    property string shape: "lock"
    property bool tile: true
    base: pal.bg
    depth: tile ? 2 : 0
    filled: tile
    implicitWidth: 4 * pal.u
    implicitHeight: implicitWidth

    Canvas {
        id: cv
        anchors.fill: parent
        anchors.margins: pg.depth
        onWidthChanged: requestPaint()
        Connections { target: pg.pal; function onActiveChanged() { cv.requestPaint(); } }
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const s = width;
            const m = Motif.colors(pg.pal.active);
            const face = pg.pal.active, lite = m.top, dark = m.bottom;
            const deep = Qt.darker(dark, 1.25);
            const poly = (color, pts) => {
                ctx.fillStyle = color;
                ctx.beginPath();
                ctx.moveTo(pts[0][0], pts[0][1]);
                for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i][0], pts[i][1]);
                ctx.closePath(); ctx.fill();
            };

            if (pg.shape === "warning") {
                const e = Math.max(1, Math.round(s / 14));
                const t = [s / 2, s * 0.04], l = [s * 0.02, s * 0.94], r = [s * 0.98, s * 0.94];
                // inner corners for an edge of width e (base angles about 60 degrees)
                const it = [t[0], t[1] + 2 * e], il = [l[0] + 1.73 * e, l[1] - e], ir = [r[0] - 1.73 * e, r[1] - e];
                poly(lite, [t, r, l]);
                poly(dark, [t, r, l, il, ir, it]);
                poly(face, [it, ir, il]);
                const bw = Math.max(2, Math.round(s * 0.13));
                const bx = Math.round(s / 2 - bw / 2);
                poly(deep, [[bx, s * 0.36], [bx + bw, s * 0.36], [bx + bw * 0.8, s * 0.66], [bx + bw * 0.2, s * 0.66]]);
                ctx.fillRect(bx, Math.round(s * 0.72), bw, bw);
                return;
            }

            // padlock: shackle behind, body with bevel, keyhole
            const cx = s / 2;
            const bw = Math.round(s * 0.64), bh = Math.round(s * 0.42);
            const bx = Math.round(cx - bw / 2), by = Math.round(s * 0.45);
            const t = Math.max(2, Math.round(s * 0.11));          // shackle thickness
            const R = Math.round(bw * 0.36);                       // outer radius of the shackle
            const acy = Math.round(s * 0.08) + R;
            ctx.lineCap = "butt";
            ctx.strokeStyle = dark;
            ctx.lineWidth = t;
            ctx.beginPath();
            ctx.moveTo(cx - R + t / 2, by + 1);
            ctx.lineTo(cx - R + t / 2, acy);
            ctx.arc(cx, acy, R - t / 2, Math.PI, 0, false);
            ctx.lineTo(cx + R - t / 2, by + 1);
            ctx.stroke();
            const hl = Math.max(1, Math.round(s / 40));
            ctx.strokeStyle = lite;
            ctx.lineWidth = hl;
            ctx.beginPath();
            ctx.moveTo(cx - R + hl / 2, by);
            ctx.lineTo(cx - R + hl / 2, acy);
            ctx.arc(cx, acy, R - hl / 2, Math.PI, Math.PI * 1.6, false);
            ctx.stroke();

            const e = Math.max(1, Math.round(s / 32));
            const x1 = bx + bw, y1 = by + bh;
            poly(lite, [[bx, by], [x1, by], [x1 - e, by + e], [bx + e, by + e], [bx + e, y1 - e], [bx, y1]]);
            poly(dark, [[x1, by], [x1, y1], [bx, y1], [bx + e, y1 - e], [x1 - e, y1 - e], [x1 - e, by + e]]);
            ctx.fillStyle = face;
            ctx.fillRect(bx + e, by + e, bw - 2 * e, bh - 2 * e);

            const kr = Math.max(2, Math.round(bh * 0.15));
            const ky = by + Math.round(bh * 0.40);
            ctx.fillStyle = deep;
            ctx.beginPath();
            ctx.arc(cx, ky, kr, 0, 2 * Math.PI, false);
            ctx.fill();
            poly(deep, [[cx - kr * 0.5, ky], [cx + kr * 0.5, ky], [cx + kr * 0.8, by + bh * 0.76], [cx - kr * 0.8, by + bh * 0.76]]);
        }
    }
}
