/*
 * Analog clock in Motif style: square sunken dial in dark slate, square hour marks
 * (bars at 12, 3, 6 and 9) and flat rectangular hands in light blue gray with a dark
 * outline, so they stay readable at dock size. The hands follow "now" exactly:
 * hour hand with the minutes, minute hand on the full minute.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: clock

    property date now: new Date()
    readonly property color base: Kirigami.Theme.backgroundColor
    readonly property color screenColor: Qt.tint(base, Qt.rgba(0.08, 0.10, 0.16, 0.72))
    readonly property color litColor: Qt.tint(Qt.tint(base, Qt.rgba(1, 1, 1, 0.9)), Qt.rgba(
        Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.15))
    readonly property color edgeColor: Qt.darker(screenColor, 1.6)

    Bevel {
        id: dial
        anchors.fill: parent
        sunken: true
        base: clock.base
        fill: clock.screenColor

        Canvas {
            id: face
            anchors.fill: parent
            anchors.margins: dial.depth
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Connections {
                target: clock
                function onNowChanged() { face.requestPaint(); }
                function onLitColorChanged() { face.requestPaint(); }
                function onScreenColorChanged() { face.requestPaint(); }
            }

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const s = Math.min(width, height);
                const cx = width / 2, cy = height / 2;
                const lit = clock.litColor;

                // hour marks on a square: where the ray from the center meets the inset square
                const edge = s / 2 - Math.max(2, s * 0.07);
                for (let i = 0; i < 12; ++i) {
                    const a = i * Math.PI / 6;
                    const dx = Math.sin(a), dy = -Math.cos(a);
                    const r = edge / Math.max(Math.abs(dx), Math.abs(dy));
                    const quarter = i % 3 === 0;
                    const len = quarter ? s * 0.14 : Math.max(2, s * 0.06);
                    const w = Math.max(2, s * 0.06);
                    ctx.save();
                    ctx.translate(cx + dx * r, cy + dy * r);
                    // marks stand upright on the square edge, not radially (square dial)
                    if (quarter) ctx.rotate(a);
                    ctx.fillStyle = quarter ? lit : Qt.rgba(lit.r, lit.g, lit.b, 0.6);
                    if (quarter) ctx.fillRect(-w / 2, 0, w, len);
                    else ctx.fillRect(-w / 2, -w / 2, w, w);
                    ctx.restore();
                }

                // flat rectangular hand with a dark outline, from the center outwards
                const hand = (angle, length, width) => {
                    ctx.save();
                    ctx.translate(cx, cy);
                    ctx.rotate(angle);
                    const foot = width / 2;
                    ctx.fillStyle = clock.edgeColor;
                    ctx.fillRect(-width / 2 - 1, -length - 1, width + 2, length + foot + 2);
                    ctx.fillStyle = lit;
                    ctx.fillRect(-width / 2, -length, width, length + foot);
                    ctx.restore();
                };
                const h = clock.now.getHours() % 12, m = clock.now.getMinutes();
                hand((h + m / 60) * Math.PI / 6, s * 0.25, Math.max(3, s * 0.1));
                hand(m * Math.PI / 30, s * 0.40, Math.max(2, s * 0.065));

                // square hub
                const c = Math.max(2, Math.round(s * 0.05));
                ctx.fillStyle = clock.edgeColor;
                ctx.fillRect(cx - c / 2, cy - c / 2, c, c);
            }
        }
    }
}
