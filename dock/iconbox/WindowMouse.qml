/*
 * Mouse and keyboard handling of an icon box entry, the same in list and icon view.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick

MouseArea {
    id: area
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
    onClicked: event => press(event.button, false)
    function press(button, byKey) {
        const tasks = entry.tasksModel, index = entry.modelIndex;
        if (button === Qt.RightButton) {
            entry.box.showMenu(tasks, index, entry);
        } else if (entry.isGroup) {
            if (button === Qt.MiddleButton) tasks.requestNewInstance(index);
            else entry.box.clickGroup(tasks, index, entry, byKey);
        } else if (button === Qt.MiddleButton) {
            // middle click closes the window
            tasks.requestClose(index);
        } else if (entry.active && !entry.minimized) {
            tasks.requestToggleMinimized(index);
        } else {
            tasks.requestActivate(index);
            if (inGroupPopup) entry.box.closeGroup();
        }
    }
    KeyItem {
        name: area.entry.title
        description: area.entry.isGroup ? i18np("%1 window", "%1 windows", area.entry.model?.ChildCount ?? 0)
                   : area.entry.attention ? i18n("Demands attention") : area.entry.minimized ? i18n("Minimized") : ""
        role: Accessible.ListItem
        surface: area.entry.keySurface
        hasMenu: true
        onActivated: area.press(Qt.LeftButton, true)
        onMenuRequested: area.press(Qt.RightButton, true)
        onActiveFocusChanged: if (activeFocus && !area.inGroupPopup) area.entry.box.reveal(area.entry)
    }
}
