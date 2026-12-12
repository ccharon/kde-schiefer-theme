/*
 * Label of drawer and list entries. With schieferrc [Dock] EmbossedLabels it is white with a
 * shadow one CDE pixel down and right in the dark edge color, as in CDE subpanels (DtControl).
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import QtQuick.Window
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

PlasmaComponents3.Label {
    id: label

    readonly property real dpr: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property real u: Math.max(1, Math.round(dpr)) / dpr

    textFormat: Text.PlainText
    color: Scheme.embossedLabels ? "#ffffff" : Kirigami.Theme.textColor

    // negative z draws the shadow below the label's own text
    PlasmaComponents3.Label {
        visible: Scheme.embossedLabels
        Accessible.ignored: true
        z: -1
        x: label.u
        y: label.u
        width: label.width
        height: label.height
        text: label.text
        textFormat: label.textFormat
        font: label.font
        elide: label.elide
        horizontalAlignment: label.horizontalAlignment
        verticalAlignment: label.verticalAlignment
        color: Scheme.motifColors(Kirigami.Theme.backgroundColor).bottom
    }
}
