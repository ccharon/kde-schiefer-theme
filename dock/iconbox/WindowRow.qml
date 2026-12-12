/*
 * An icon box entry in the list view (icon manager as in twm/FvwmIconMan), drawn as in the
 * dtwm icon box: minimized = raised, open = flat on the well, active = active frame color,
 * demands attention = tinted orange. Hovered or active: title on two lines.
 * Groups (several windows of one application) show the application, count and an arrow;
 * a click brings the most recently used window forward, or opens a drawer with the single
 * windows to the side when the application is already active. Middle click on a window closes it.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami

Item {
    id: row

    required property var tasksModel
    required property var modelIndex     // QModelIndex of this entry
    required property var model          // roles of the TasksModel
    required property var box            // PlasmoidItem (openGroup, closeGroup, desktopInfo)
    property bool inGroupPopup: false
    property bool groupOpen: false

    readonly property bool isGroup: model?.IsGroupParent === true
    readonly property bool active: model?.IsActive === true
    readonly property bool minimized: model?.IsMinimized === true
    readonly property bool starting: model?.IsStartup === true
    readonly property bool attention: model?.IsDemandingAttention === true
    readonly property int childCount: model?.ChildCount ?? 0
    readonly property string appName: model?.AppName || ""
    readonly property string title: isGroup ? (appName || (model?.display ?? "")) : (model?.display ?? "")
    // second line only for groups: the count
    readonly property string subtitle: isGroup ? i18np("%1 window", "%1 windows", childCount) : ""
    readonly property bool pressed: mouse.pressed && mouse.containsMouse
    readonly property bool sunken: pressed || groupOpen
    // dtwm draws a minimized window as a raised icon, an open one flat on the well
    readonly property bool raised: minimized && !sunken
    readonly property bool flat: !minimized && !sunken
    // full title on two lines (dtwm active icon label)
    readonly property bool labelOpen: subtitle.length === 0 && (active || mouse.containsMouse)
    readonly property color base: {
        // in the group drawer open windows lie on the subpanel form instead of the well
        const c = active ? box.activeColor : minimized || sunken ? box.boxColor
                : inGroupPopup ? Kirigami.Theme.backgroundColor : box.wellColor;
        return attention ? Qt.tint(c, Qt.rgba(0.85, 0.6, 0.2, 0.45)) : c;
    }
    readonly property color textColor: active ? box.activeTextColor
                                     : inGroupPopup && flat ? Kirigami.Theme.textColor : box.boxTextColor

    implicitHeight: box.rowHeight

    // open windows: no edges, filled only when active, under the mouse or demanding attention
    Rectangle {
        anchors.fill: parent
        visible: row.flat && (row.active || row.attention || mouse.containsMouse)
        color: mouse.containsMouse && !row.active ? Scheme.hoverColor(row.base) : row.base
    }
    Bevel {
        anchors.fill: parent
        visible: !row.flat
        depth: row.raised ? 2 : 1
        sunken: row.sunken
        base: row.base
        fill: mouse.containsMouse && !row.active ? Scheme.hoverColor(row.base) : row.base
    }

    RowLayout {
        anchors.fill: parent
        anchors.rightMargin: Kirigami.Units.smallSpacing + 2
        // pressed in: content 1 px down and right, as in the Qt style
        anchors.topMargin: row.sunken ? 1 : 0
        anchors.leftMargin: row.sunken ? Kirigami.Units.smallSpacing + 3 : Kirigami.Units.smallSpacing + 2
        spacing: Kirigami.Units.smallSpacing + 2

        Kirigami.Icon {
            id: icon
            Layout.preferredWidth: row.inGroupPopup ? Kirigami.Units.iconSizes.smallMedium : Kirigami.Units.iconSizes.medium
            Layout.preferredHeight: Layout.preferredWidth
            source: row.model?.decoration
            active: mouse.containsMouse
            RotationAnimator on rotation {
                running: row.starting
                from: 0; to: 360; duration: 1600; loops: Animation.Infinite
                onRunningChanged: if (!running) icon.rotation = 0
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                Layout.maximumHeight: row.height
                text: row.title
                textFormat: Text.PlainText
                wrapMode: row.labelOpen ? Text.Wrap : Text.NoWrap
                maximumLineCount: row.labelOpen ? 2 : 1
                elide: Text.ElideRight
                color: row.textColor
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                visible: text.length > 0
                text: row.subtitle
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font: Kirigami.Theme.smallFont
                color: row.textColor
            }
        }
        // groups: arrow pointing away from the edge (the drawer opens to the side)
        MotifArrow {
            visible: row.isGroup
            Layout.preferredWidth: 11
            Layout.preferredHeight: 6
            Layout.alignment: Qt.AlignVCenter
            up: Plasmoid.location !== PlasmaCore.Types.TopEdge
            rotation: Plasmoid.location === PlasmaCore.Types.LeftEdge ? 90
                    : Plasmoid.location === PlasmaCore.Types.RightEdge ? -90 : 0
            sunken: row.groupOpen
            base: row.base
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        // wheel on a group: through its windows; elsewhere the box scrolls
        onWheel: wheel => {
            if (!row.isGroup) { wheel.accepted = false; return; }
            const n = row.box.wheelSteps(wheel.angleDelta.y || wheel.angleDelta.x, row);
            if (n !== 0) row.box.cycleGroup(row.tasksModel, row.modelIndex, n < 0 ? 1 : -1);
        }
        onClicked: event => {
            if (event.button === Qt.RightButton) {
                row.box.showMenu(row.tasksModel, row.modelIndex, row);
            } else if (row.isGroup) {
                if (event.button === Qt.MiddleButton) row.tasksModel.requestNewInstance(row.modelIndex);
                else row.box.clickGroup(row.tasksModel, row.modelIndex, row);
            } else if (event.button === Qt.MiddleButton) {
                // middle click closes the window
                row.tasksModel.requestClose(row.modelIndex);
            } else if (row.active && !row.minimized) {
                row.tasksModel.requestToggleMinimized(row.modelIndex);
            } else {
                row.tasksModel.requestActivate(row.modelIndex);
                if (row.inGroupPopup) row.box.closeGroup();
            }
        }
    }

    Timer {
        interval: 2500
        running: row.isGroup && !row.inGroupPopup && row.box.testGroup.length > 0 && row.box.testGroup === row.appName
        onTriggered: row.box.toggleGroup(row.tasksModel, row.modelIndex, row)
    }
}
