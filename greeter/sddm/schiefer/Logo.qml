/*
 * Picture panel on the left of the login dialog, like the vendor logo of dtlogin: sunken,
 * the workstation of the emblem filling it, without the emblem's own tile.
 * theme.conf "logo" puts an image there instead. Once the user name is known, the user
 * picture replaces it, drawn straight on the panel so that transparent parts show the panel.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import QtQuick.Window
import "kit"

Bevel {
    id: logo
    required property Pal pal
    property string image
    property url face
    property string caption
    base: pal.bg
    sunken: true
    implicitWidth: 13 * pal.u

    readonly property int gap: depth + Math.round(pal.u * 0.4)
    readonly property bool showFace: faceImage.status === Image.Ready
    readonly property int captionH: caption !== "" ? captionText.implicitHeight + Math.round(pal.u * 0.4) : 0

    Item {
        id: area
        x: logo.gap; y: logo.gap
        width: logo.width - 2 * logo.gap
        height: logo.height - 2 * logo.gap - logo.captionH

        Image {
            id: faceImage
            visible: logo.showFace
            source: logo.face
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height, 10 * logo.pal.u)
            height: width
            // Qt scales sourceSize by the pixel ratio only for *.svg names, never for SDDM's face files
            sourceSize.width: width * Screen.devicePixelRatio
            sourceSize.height: height * Screen.devicePixelRatio
            // a FIFO or a hanging network home must not block the greeter
            asynchronous: true
            fillMode: Image.PreserveAspectFit
            smooth: true
        }
        Image {
            visible: !logo.showFace && logo.image !== ""
            source: logo.image !== "" ? Qt.resolvedUrl(logo.image) : ""
            anchors.fill: parent
            fillMode: Image.PreserveAspectFit
            smooth: true
        }
        Emblem {
            visible: !logo.showFace && logo.image === ""
            pal: logo.pal
            tile: false
            span: 1
            // the drawing uses 88 % of its height, so the height of the area decides the size
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height / 0.88)
            height: width
        }
    }
    Text {
        id: captionText
        visible: logo.caption !== ""
        renderType: logo.pal.renderType
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: logo.gap
        width: logo.width - 2 * logo.gap
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideMiddle
        textFormat: Text.PlainText
        text: logo.caption
        color: logo.pal.fg
        font.family: logo.pal.font.family
        font.pointSize: logo.pal.font.pointSize
        font.bold: true
    }
}
