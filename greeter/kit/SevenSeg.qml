/*
 * Seven-segment clock as in the dock (drawer/ClockFace.qml): sunken dark slate field,
 * unlit segments faintly visible.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import "SevenSegment.js" as Digits

Bevel {
    id: clock
    required property Pal pal
    property date now: new Date()
    readonly property string time: Qt.formatTime(now, "hhmm")
    base: pal.bg
    sunken: true
    fill: Qt.tint(base, Qt.rgba(0.08, 0.10, 0.16, 0.72))
    readonly property color litColor: Qt.tint(Qt.tint(base, Qt.rgba(1, 1, 1, 0.8)), Qt.rgba(pal.active.r, pal.active.g, pal.active.b, 0.2))
    implicitHeight: 2 * pal.u
    implicitWidth: implicitHeight * 3.0

    Canvas {
        id: digits
        anchors.fill: parent
        anchors.margins: clock.depth + Math.max(3, Math.round(clock.height * 0.12))
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: clock
            function onTimeChanged() { digits.requestPaint(); }
            function onLitColorChanged() { digits.requestPaint(); }
        }
        onPaint: Digits.draw(getContext("2d"), width, height, clock.time, clock.litColor)
    }
}
