/*
 * Schiefer: one entry of a drawer or list, flat as in a CDE subpanel: indicator lamp, icon,
 * label with an optional small second line. The view reads labelWidth to size itself.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Item {
    id: row

    property alias iconSource: rowIcon.source
    property alias text: rowLabel.text
    property alias elide: rowLabel.elide
    property string info
    // drawn as pressed (open popup, drag over the entry)
    property bool sunken: false
    // CDE indicator lamp of a monitored control: lit while the entry wants attention
    property bool attention: false
    property int lampX: 1
    property alias acceptedButtons: mouse.acceptedButtons
    readonly property real labelWidth: rowLabel.implicitWidth
    // holds the icon; entries that draw their own put it here
    readonly property alias iconSlot: slot
    // shown at the right end
    property alias trailing: layout.data
    // mouse event, or an object with its button and modifiers
    signal clicked(var mouse)
    signal keyFocused()

    readonly property int pad: Kirigami.Units.smallSpacing + 2
    Layout.fillWidth: true
    implicitHeight: Kirigami.Units.iconSizes.medium + 2 * pad

    EntryFrame {
        anchors.fill: parent
        hovered: mouse.containsMouse || key.activeFocus
        pressed: row.sunken || (mouse.pressed && mouse.containsMouse)
    }
    Lamp {
        x: row.lampX
        anchors.verticalCenter: parent.verticalCenter
        height: Math.round(parent.height * 0.5)
        on: row.attention
    }
    RowLayout {
        id: layout
        anchors.fill: parent
        anchors.margins: row.pad
        spacing: Kirigami.Units.largeSpacing
        Item {
            id: slot
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
            Kirigami.Icon { id: rowIcon; anchors.fill: parent; visible: source !== "" }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            EntryLabel {
                id: rowLabel
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            EntryLabel {
                Layout.fillWidth: true
                visible: text.length > 0
                text: row.info.split("\n")[0]
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                elide: Text.ElideRight
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: event => row.clicked(event)
    }
    KeyItem {
        id: key
        name: row.text
        description: row.info
        role: Accessible.ListItem
        frame: false
        hasMenu: (row.acceptedButtons & Qt.RightButton) !== 0
        onActivated: modifiers => row.clicked({ button: Qt.LeftButton, modifiers: modifiers })
        onMenuRequested: row.clicked({ button: Qt.RightButton, modifiers: Qt.NoModifier })
        onActiveFocusChanged: if (activeFocus) row.keyFocused()
    }
}
