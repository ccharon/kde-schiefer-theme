/*
 * Picture panel on the right of the login dialog, like the vendor logo of dtlogin: sunken,
 * the workstation of the emblem filling it, without the emblem's own tile.
 * theme.conf "logo" puts an image there instead.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import "kit"

Bevel {
    id: logo
    required property Pal pal
    property string image
    base: pal.bg
    sunken: true
    implicitWidth: 13 * pal.u

    readonly property int gap: depth + Math.round(pal.u * 0.4)

    Image {
        visible: logo.image !== ""
        source: logo.image !== "" ? Qt.resolvedUrl(logo.image) : ""
        anchors.fill: parent
        anchors.margins: logo.gap
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
    Emblem {
        visible: logo.image === ""
        pal: logo.pal
        tile: false
        span: 1
        // the drawing uses 88 % of its height, so the height of the panel decides the size
        anchors.centerIn: parent
        width: Math.min(logo.width - 2 * logo.gap, (logo.height - 2 * logo.gap) / 0.88)
        height: width
    }
}
