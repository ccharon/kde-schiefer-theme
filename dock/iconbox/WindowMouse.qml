/*
 * Mouse handling of an icon box entry, the same in list and icon view.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick

MouseArea {
    required property Item entry       // WindowRow or WindowIcon
    property bool inGroupPopup: false

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    // wheel on a group: through its windows; elsewhere the box scrolls
    onWheel: wheel => {
        if (!entry.isGroup) { wheel.accepted = false; return; }
        const n = entry.box.wheelNotch.steps(wheel.angleDelta, entry);
        if (n !== 0) entry.box.cycleGroup(entry.tasksModel, entry.modelIndex, n < 0 ? 1 : -1);
    }
    onClicked: event => {
        const tasks = entry.tasksModel, index = entry.modelIndex;
        if (event.button === Qt.RightButton) {
            entry.box.showMenu(tasks, index, entry);
        } else if (entry.isGroup) {
            if (event.button === Qt.MiddleButton) tasks.requestNewInstance(index);
            else entry.box.clickGroup(tasks, index, entry);
        } else if (event.button === Qt.MiddleButton) {
            // middle click closes the window
            tasks.requestClose(index);
        } else if (entry.active && !entry.minimized) {
            tasks.requestToggleMinimized(index);
        } else {
            tasks.requestActivate(index);
            if (inGroupPopup) entry.box.closeGroup();
        }
    }
}
