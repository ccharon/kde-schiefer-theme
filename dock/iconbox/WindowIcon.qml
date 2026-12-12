/*
 * An icon box entry in the icon view, drawn like a dtwm icon (WmIDecor.c): image tile and
 * label strip, the name cut to the strip. Minimized = raised in the inactive frame color, open
 * = flat on the well with the label pulled up ("shrink wrap"), attention = orange. The label of
 * the active window and the one under the mouse widen to the name on up to two lines in the
 * active frame color, as dtwm opens the active icon label.
 * Groups carry a count badge; a click brings the most recently used window forward, or opens
 * the windows to the side when the application is already active.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

Item {
    id: win

    required property var tasksModel
    required property var modelIndex
    required property var model
    required property var box
    required property int iconSize
    property bool groupOpen: false

    readonly property bool isGroup: model?.IsGroupParent === true
    readonly property bool active: model?.IsActive === true
    readonly property bool minimized: model?.IsMinimized === true
    readonly property bool starting: model?.IsStartup === true
    readonly property bool attention: model?.IsDemandingAttention === true
    readonly property bool sunken: groupOpen || (mouse.pressed && mouse.containsMouse)
    readonly property bool flat: !minimized && !sunken
    readonly property color base: {
        const c = minimized || sunken ? box.boxColor : box.wellColor;
        return attention ? Qt.tint(c, Qt.rgba(0.85, 0.6, 0.2, 0.45)) : c;
    }
    readonly property string title: isGroup ? (model?.AppName || model?.display || "") : (model?.display ?? "")
    // label strip open to the full name (dtwm active icon label)
    readonly property bool labelOpen: active || mouse.containsMouse
    z: labelOpen ? 1 : 0

    // ---------- Frame with image ----------
    Item {
        id: iconFrame
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Kirigami.Units.smallSpacing
        width: win.iconSize + 10
        height: width

        Bevel {
            anchors.fill: parent
            visible: !win.flat
            depth: 1
            sunken: win.sunken
            base: win.base
            fill: mouse.containsMouse ? Scheme.hoverColor(base) : base
        }
        Rectangle {
            anchors.fill: parent
            visible: win.flat && (win.attention || mouse.containsMouse)
            color: mouse.containsMouse ? Scheme.hoverColor(win.base) : win.base
        }
        Kirigami.Icon {
            id: icon
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: win.sunken ? 1 : 0
            anchors.verticalCenterOffset: anchors.horizontalCenterOffset
            width: win.iconSize
            height: width
            source: win.model?.decoration
            active: mouse.containsMouse
            RotationAnimator on rotation {
                running: win.starting
                from: 0; to: 360; duration: 1600; loops: Animation.Infinite
                onRunningChanged: if (!running) icon.rotation = 0
            }
        }
        // count badge for groups
        Rectangle {
            visible: win.isGroup
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: -2
            width: Math.max(height, countLabel.implicitWidth + 6)
            height: countLabel.implicitHeight + 2
            color: Kirigami.Theme.backgroundColor
            border.color: Scheme.motifColors(Kirigami.Theme.backgroundColor).bottom
            PlasmaComponents3.Label {
                id: countLabel
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: win.model?.ChildCount ?? ""
                font: Kirigami.Theme.smallFont
            }
        }
    }

    // ---------- Label strip ----------
    Item {
        id: strip
        readonly property color stripColor: win.labelOpen ? win.box.activeColor : win.box.boxColor
        readonly property color stripText: win.labelOpen ? win.box.activeTextColor : win.box.boxTextColor
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: iconFrame.bottom
        // shrink wrap: the label of an open window sits right below the image
        anchors.topMargin: win.flat && !win.labelOpen ? -2 : 1
        // tile width; open: as wide as the name needs, at most the whole cell
        width: win.labelOpen ? Math.min(win.width, Math.max(iconFrame.width, label.implicitWidth + 6)) : iconFrame.width
        height: label.height + 4
        Bevel {
            anchors.fill: parent
            visible: win.labelOpen || !win.flat
            depth: 1
            base: strip.stripColor
        }
        PlasmaComponents3.Label {
            id: label
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 3
            anchors.rightMargin: 3
            height: implicitHeight
            verticalAlignment: Text.AlignVCenter
            // dtwm cuts the name at the strip edge; open, it is centered and elided only if the
            // cell is too narrow
            horizontalAlignment: win.labelOpen ? Text.AlignHCenter : Text.AlignLeft
            clip: true
            text: win.title
            textFormat: Text.PlainText
            wrapMode: win.labelOpen ? Text.Wrap : Text.NoWrap
            maximumLineCount: win.labelOpen ? 2 : 1
            elide: win.labelOpen ? Text.ElideRight : Text.ElideNone
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            color: strip.stripText
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        // wheel on a group: through its windows; elsewhere the box scrolls
        onWheel: wheel => {
            if (!win.isGroup) { wheel.accepted = false; return; }
            const n = win.box.wheelSteps(wheel.angleDelta.y || wheel.angleDelta.x, win);
            if (n !== 0) win.box.cycleGroup(win.tasksModel, win.modelIndex, n < 0 ? 1 : -1);
        }
        onClicked: event => {
            if (event.button === Qt.RightButton) {
                win.box.showMenu(win.tasksModel, win.modelIndex, win);
            } else if (win.isGroup) {
                if (event.button === Qt.MiddleButton) win.tasksModel.requestNewInstance(win.modelIndex);
                else win.box.clickGroup(win.tasksModel, win.modelIndex, win);
            } else if (event.button === Qt.MiddleButton) {
                // middle click closes the window
                win.tasksModel.requestClose(win.modelIndex);
            } else if (win.active && !win.minimized) {
                win.tasksModel.requestToggleMinimized(win.modelIndex);
            } else {
                win.tasksModel.requestActivate(win.modelIndex);
            }
        }
    }
}
