/*
 * Digital clock in Motif style: sunken display in dark slate,
 * seven-segment digits in light blue gray, unlit segments faintly visible.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import org.kde.kirigami as Kirigami
import "SevenSegment.js" as Digits

Item {
    id: clock

    property date now: new Date()
    readonly property string time: Qt.formatTime(now, "hhmm")
    readonly property color base: Kirigami.Theme.backgroundColor
    readonly property color screenColor: Qt.tint(base, Qt.rgba(0.08, 0.10, 0.16, 0.72))
    readonly property color litColor: Qt.tint(Qt.tint(base, Qt.rgba(1, 1, 1, 0.8)), Qt.rgba(
        Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.2))

    Bevel {
        id: screen
        anchors.centerIn: parent
        width: parent.width
        height: Math.round(parent.height * 0.58)
        sunken: true
        base: clock.base
        fill: clock.screenColor

        Canvas {
            id: digits
            anchors.fill: parent
            anchors.margins: screen.depth + 2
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
}
