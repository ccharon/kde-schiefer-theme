// SPDX-License-Identifier: GPL-2.0-or-later
// Renders the emblem (greeter/kit/Emblem.qml) or a dialog pictogram (greeter/kit/Pictogram.qml) as PNG
// for the boot screen. The lock gets a tile like the emblem, the warning sign stands free.
// qml6 -platform offscreen plymouth/render_icon.qml -- <out.png> <size> <emblem|lock|warning> [<dialog color> <active color>]
import QtQuick
import "../greeter/kit"

Item {
    id: root
    readonly property var args: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    readonly property string kind: args[2]
    width: Number(args[1]); height: width
    Pal {
        id: pal
        Component.onCompleted: {
            if (root.args.length > 4) { bg = root.args[3]; active = root.args[4]; }
        }
    }
    Emblem { visible: root.kind === "emblem"; pal: pal; anchors.fill: parent }
    Pictogram {
        visible: root.kind !== "emblem"
        pal: pal
        shape: root.kind
        tile: root.kind === "lock"
        anchors.fill: parent
    }
    Timer {
        interval: 300; running: true
        onTriggered: root.grabToImage(r => { r.saveToFile(root.args[0]); Qt.quit(); })
    }
}
