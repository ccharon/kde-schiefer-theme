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

    // runs of equal pixels as rectangles: kscreenlocker blocks data: image URLs
    function runs(m, b) {
        const motif = pal.edges(b);
        const symbolic = { background: b, topShadowColor: motif.top, bottomShadowColor: motif.bottom, selectColor: motif.select };
        const out = [];
        m.rows.forEach((row, y) => {
            for (let x = 0; x < row.length;) {
                let end = x + 1;
                while (end < row.length && row[end] === row[x]) end++;
                const [sym, c] = m.colors[row[x]];
                out.push({ x: x, y: y, w: end - x, color: sym ? symbolic[sym] : c });
                x = end;
            }
        });
        return out;
    }

    Repeater {
        model: lamp.runs(lamp.map, lamp.base)
        Rectangle {
            required property var modelData
            x: modelData.x * lamp.pixel / lamp.dpr
            y: modelData.y * lamp.pixel / lamp.dpr
            width: modelData.w * lamp.pixel / lamp.dpr
            height: lamp.pixel / lamp.dpr
            color: modelData.color
        }
    }

    Timer { interval: 300; repeat: true; running: lamp.busy; onTriggered: lamp.lit = !lamp.lit; onRunningChanged: lamp.lit = running }
}
