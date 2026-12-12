// busy lamp of the dock console (CDE Fplite/FpliteY): blinks while something runs.
// Each pixmap pixel is a whole number of device pixels, chosen so the lamp is near 1.4 line heights wide.
// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Window
import "CdeLamp.js" as CdeLamp

Item {
    id: lamp
    required property Pal pal
    property bool busy: false
    property bool lit: false
    // color of the surface the lamp sits on; its Motif shadows frame the lamp
    property color base: pal.bg

    readonly property real dpr: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property int pixel: Math.max(1, Math.round(1.4 * pal.u * dpr / CdeLamp.off.rows[0].length))
    readonly property var map: lit ? CdeLamp.lit : CdeLamp.off

    implicitWidth: map.rows[0].length * pixel / dpr
    implicitHeight: map.rows.length * pixel / dpr

    function hex(c) {
        return "#" + [c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("");
    }
    // XPM text with the Motif colors of base; a Canvas resamples at fractional scales
    function url(m, b) {
        const motif = pal.edges(b);
        const symbolic = { background: b, topShadowColor: motif.top, bottomShadowColor: motif.bottom, selectColor: motif.select };
        const keys = Object.keys(m.colors);
        const lines = [m.rows[0].length + " " + m.rows.length + " " + keys.length + " 1"];
        for (const k of keys) {
            const [sym, c] = m.colors[k];
            lines.push(k + " c " + hex(sym ? symbolic[sym] : Qt.color(c)));
        }
        const xpm = "/* XPM */\nstatic char *lamp[] = {\n\"" + lines.concat(m.rows).join("\",\n\"") + "\"\n};\n";
        return "data:image/x-xpixmap," + encodeURIComponent(xpm);
    }

    Image {
        width: lamp.implicitWidth
        height: lamp.implicitHeight
        source: lamp.url(lamp.map, lamp.base)
        smooth: false
        cache: true
    }

    Timer { interval: 300; repeat: true; running: lamp.busy; onTriggered: lamp.lit = !lamp.lit; onRunningChanged: lamp.lit = running }
}
