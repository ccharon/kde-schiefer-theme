/*
 * Schiefer: Motif bevel; light top left, shadow bottom right, mitered corners.
 * Colors as in the Qt style: light and shadow from the Motif formula (Scheme.motifColors).
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami

Item {
    id: bevel

    property bool sunken: false
    property int depth: 2
    property color base: Kirigami.Theme.backgroundColor
    property color fill: base
    property bool filled: true
    property bool outline: false            // dark 1 px outline as on default buttons
    // edges of whole device pixels (round(dpr) each); without it a 1 px edge becomes 1 or 2
    // device pixels at fractional scaling, depending on position
    property bool crisp: false
    readonly property real dpr: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property real px: crisp ? Math.max(1, Math.round(dpr)) / dpr : 1

    // edge colors from the Motif formula (common/schiefercolors.h), depending on the base color
    readonly property var motif: Scheme.motifColors(base)
    readonly property color lightColor: motif.top
    readonly property color darkColor: motif.bottom
    readonly property color topLeft: sunken ? darkColor : lightColor
    readonly property color bottomRight: sunken ? lightColor : darkColor
    readonly property int off: outline ? 1 : 0

    Rectangle {
        anchors.fill: parent
        visible: bevel.outline
        color: "transparent"
        border.width: bevel.px
        border.color: Qt.tint(bevel.base, Qt.rgba(0, 0, 0, 0.62))
    }

    Rectangle {
        visible: bevel.filled
        x: (bevel.off + bevel.depth) * bevel.px
        y: (bevel.off + bevel.depth) * bevel.px
        width: bevel.width - 2 * (bevel.off + bevel.depth) * bevel.px
        height: bevel.height - 2 * (bevel.off + bevel.depth) * bevel.px
        color: bevel.fill
    }

    Repeater {
        model: bevel.depth
        delegate: Item {
            required property int index
            readonly property real p: bevel.px
            readonly property real o: (bevel.off + index) * p
            readonly property real w: bevel.width - 2 * o
            readonly property real h: bevel.height - 2 * o
            // top, left (light edge; the diagonal pixels belong to it)
            Rectangle { x: o; y: o; width: w; height: p; color: bevel.topLeft }
            Rectangle { x: o; y: o; width: p; height: h; color: bevel.topLeft }
            // bottom, right (shadow edge)
            Rectangle { x: o + p; y: bevel.height - p - o; width: w - p; height: p; color: bevel.bottomRight }
            Rectangle { x: bevel.width - p - o; y: o + p; width: p; height: h - p; color: bevel.bottomRight }
        }
    }
}
