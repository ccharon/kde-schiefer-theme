/*
 * Schiefer: makes a control usable with the keyboard and known to screen readers. Lies over the control
 * without taking its mouse events; Return, Enter and Space activate it, the menu key asks for its menu.
 * KeyGroup moves the focus between the items of a widget or list.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: item

    // how KeyGroup finds it
    readonly property bool isKeyItem: true
    required property string name
    property string description
    property int role: Accessible.Button
    property bool checkable: false
    property bool checked: false
    property bool hasMenu: false
    // what the focus frame lies on; controls with a frame of their own turn this one off
    property color surface: Kirigami.Theme.backgroundColor
    property bool frame: true
    // negative: around the control instead of on it
    property int frameMargin: 1
    signal activated(int modifiers)
    signal menuRequested()

    anchors.fill: parent
    z: 1

    Accessible.role: role
    Accessible.name: name
    Accessible.description: description
    Accessible.focusable: true
    Accessible.focused: activeFocus
    Accessible.checkable: checkable
    Accessible.checked: checked
    Accessible.onPressAction: activated(Qt.NoModifier)

    Keys.onPressed: event => {
        if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space, Qt.Key_Select].includes(event.key)) {
            event.accepted = true;
            if (!event.isAutoRepeat) activated(event.modifiers);
        } else if (hasMenu && (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier)))) {
            event.accepted = true;
            menuRequested();
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: item.frameMargin
        visible: item.frame && item.activeFocus
        color: "transparent"
        border.width: 2
        border.color: Scheme.visibleOn(Scheme.activeTitle.valid ? Scheme.activeTitle : Kirigami.Theme.highlightColor, item.surface)
    }
}
