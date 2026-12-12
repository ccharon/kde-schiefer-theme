// SPDX-License-Identifier: GPL-2.0-or-later
// A palette as a small Motif window: title in the selection color, the eight desktop colors, the name.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

QQC2.AbstractButton {
    id: tile

    required property var scheme

    implicitWidth: Kirigami.Units.gridUnit * 9
    implicitHeight: Kirigami.Units.gridUnit * 6
    hoverEnabled: true

    QQC2.ToolTip.visible: hovered
    QQC2.ToolTip.text: scheme.name
    Accessible.name: scheme.name
    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay

    background: Rectangle {
        color: tile.scheme.window
        border.width: tile.checked || tile.visualFocus ? 3 : 1
        border.color: tile.checked || tile.visualFocus ? Kirigami.Theme.highlightColor
            : tile.hovered ? Kirigami.Theme.hoverColor : Qt.darker(tile.scheme.window, 1.6)
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit
            color: tile.scheme.selection
        }

        Grid {
            Layout.alignment: Qt.AlignHCenter
            columns: 4
            spacing: 2

            Repeater {
                model: tile.scheme.desktopColors
                Rectangle {
                    required property color modelData
                    width: Kirigami.Units.gridUnit * 1.6
                    height: Kirigami.Units.gridUnit * 0.9
                    color: modelData
                    border.width: 1
                    border.color: Qt.darker(modelData, 1.5)
                }
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: tile.scheme.name
            color: tile.scheme.windowText
            elide: Text.ElideRight
        }
    }
}
