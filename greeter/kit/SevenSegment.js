.pragma library
// SPDX-License-Identifier: GPL-2.0-or-later
// Draws a time in seven-segment digits; used by SevenSeg.qml and the dock (drawer/ClockFace.qml).
//  aaa
// f   b
//  ggg
// e   c
//  ddd
const SEGMENTS = ["abcdef", "bc", "abdeg", "abcdg", "bcfg", "acdfg", "acdefg", "abc", "abcdefg", "abcdfg"];

// time: "hhmm"; lit: color of the lit segments, the others stay faintly visible
function draw(ctx, width, height, time, lit) {
    ctx.reset();
    // room: 4 digits, 2 gaps, 1 colon (widths in digit widths)
    const units = 4 + 2 * 0.22 + 0.55;
    let dw = width / units;
    let dh = dw * 1.75;
    if (dh > height) { dh = height; dw = dh / 1.75; }
    const t = Math.max(2, dw * 0.22);      // segment thickness
    const gap = dw * 0.22, cw = dw * 0.55;
    let x = (width - dw * units) / 2;
    const y = (height - dh) / 2;
    const off = Qt.rgba(lit.r, lit.g, lit.b, 0.05);

    // segment as a hexagon with pointed ends
    const hSeg = (sx, sy, len) => {
        ctx.beginPath();
        ctx.moveTo(sx, sy);
        ctx.lineTo(sx + t / 2, sy - t / 2);
        ctx.lineTo(sx + len - t / 2, sy - t / 2);
        ctx.lineTo(sx + len, sy);
        ctx.lineTo(sx + len - t / 2, sy + t / 2);
        ctx.lineTo(sx + t / 2, sy + t / 2);
        ctx.closePath();
        ctx.fill();
    };
    const vSeg = (sx, sy, len) => {
        ctx.beginPath();
        ctx.moveTo(sx, sy);
        ctx.lineTo(sx + t / 2, sy + t / 2);
        ctx.lineTo(sx + t / 2, sy + len - t / 2);
        ctx.lineTo(sx, sy + len);
        ctx.lineTo(sx - t / 2, sy + len - t / 2);
        ctx.lineTo(sx - t / 2, sy + t / 2);
        ctx.closePath();
        ctx.fill();
    };
    const digit = (n, dx) => {
        const l = dx + t / 2, r = dx + dw - t / 2;
        const top = y + t / 2, mid = y + dh / 2, bot = y + dh - t / 2;
        const sp = Math.max(0.5, t * 0.12);   // gap between the segments
        const hl = r - l - 2 * sp, vl = mid - top - 2 * sp;
        const parts = {
            a: () => hSeg(l + sp, top, hl),
            g: () => hSeg(l + sp, mid, hl),
            d: () => hSeg(l + sp, bot, hl),
            f: () => vSeg(l, top + sp, vl),
            b: () => vSeg(r, top + sp, vl),
            e: () => vSeg(l, mid + sp, vl),
            c: () => vSeg(r, mid + sp, vl)
        };
        for (const s in parts) {
            ctx.fillStyle = SEGMENTS[n].includes(s) ? lit : off;
            parts[s]();
        }
    };

    for (let i = 0; i < 4; ++i) {
        if (i === 2) {
            // colon: two square dots
            ctx.fillStyle = lit;
            const cx = Math.round(x + (cw - t) / 2);
            for (const at of [0.3, 0.7])
                ctx.fillRect(cx, Math.round(y + dh * at - t / 2), Math.round(t), Math.round(t));
            x += cw;
        }
        digit(Number(time[i]), x);
        x += i % 2 ? dw : dw + gap;
    }
}
