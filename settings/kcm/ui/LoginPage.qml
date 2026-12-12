// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

Kirigami.FormLayout {
    id: page

    readonly property var systemPalette: {
        for (const p of kcm.systemPalettes) {
            if (p.id === kcm.values.systemPalette) {
                return p;
            }
        }
        return null;
    }
    readonly property bool customBackdrop: String(kcm.values.systemBackdrop).startsWith("#")

    OptionCheck {
        Kirigami.FormData.label: i18n("Lock screen:")
        key: "lockscreen"
        text: i18n("Schiefer lock screen")
        description: i18n("Uses your own palette. Off: Plasma lock screen.")
    }

    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("For all users")
    }

    QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 26
        text: i18n("Login screen (SDDM) and boot screen (Plymouth). Applying these settings asks for the administrator password.")
        wrapMode: Text.Wrap
        font: Kirigami.Theme.smallFont
        opacity: 0.75
    }

    QQC2.ComboBox {
        id: paletteBox
        Kirigami.FormData.label: i18n("Palette:")
        model: kcm.systemPalettes
        textRole: "name"
        valueRole: "id"
        currentIndex: indexOfValue(kcm.values.systemPalette)
        onActivated: kcm.values.systemPalette = currentValue
        KCM.SettingHighlighter { highlight: kcm.values.systemPalette !== "schiefer" }
    }

    QQC2.ButtonGroup { id: backdropGroup }

    QQC2.RadioButton {
        id: paletteRadio
        Kirigami.FormData.label: i18n("Backdrop:")
        QQC2.ButtonGroup.group: backdropGroup
        text: i18n("Desktop color of the palette")
        checked: !page.customBackdrop
        onToggled: if (checked) kcm.values.systemBackdrop = "1"
        KCM.SettingHighlighter { highlight: kcm.values.systemBackdrop !== "1" }
    }

    Row {
        Layout.leftMargin: Kirigami.Units.gridUnit
        spacing: Kirigami.Units.smallSpacing
        enabled: !page.customBackdrop

        Repeater {
            model: page.systemPalette ? page.systemPalette.desktopColors : []
            QQC2.AbstractButton {
                id: swatch
                required property color modelData
                required property int index
                readonly property bool selected: kcm.values.systemBackdrop === String(index + 1)
                width: Kirigami.Units.gridUnit * 1.6
                height: width
                hoverEnabled: true
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.text: i18n("Desktop color %1", index + 1)
                Accessible.name: QQC2.ToolTip.text
                onClicked: kcm.values.systemBackdrop = String(index + 1)
                background: Rectangle {
                    color: swatch.modelData
                    border.width: swatch.selected || swatch.visualFocus ? 3 : 1
                    border.color: swatch.selected || swatch.visualFocus ? Kirigami.Theme.highlightColor : Qt.darker(swatch.modelData, 1.5)
                    opacity: swatch.enabled ? 1 : 0.4
                }
            }
        }
    }

    RowLayout {
        QQC2.RadioButton {
            id: customRadio
            QQC2.ButtonGroup.group: backdropGroup
            text: i18n("Own color:")
            checked: page.customBackdrop
            onToggled: if (checked) colorDialog.open()
        }
        QQC2.Button {
            enabled: customRadio.checked
            implicitWidth: Kirigami.Units.gridUnit * 3
            Accessible.name: i18n("Choose the backdrop color")
            onClicked: colorDialog.open()
            contentItem: Rectangle {
                color: page.customBackdrop ? kcm.values.systemBackdrop : "transparent"
                border.width: 1
                border.color: Kirigami.Theme.textColor
                opacity: parent.enabled ? 1 : 0.4
            }
        }
    }

    ColorDialog {
        id: colorDialog
        title: i18n("Login screen backdrop")
        selectedColor: page.customBackdrop ? kcm.values.systemBackdrop
            : (page.systemPalette && page.systemPalette.desktopColors.length > 0 ? page.systemPalette.desktopColors[0] : "#808080")
        onAccepted: kcm.values.systemBackdrop = selectedColor.toString().toLowerCase()
        // the button group already moved the check; restore both bindings
        onRejected: {
            paletteRadio.checked = Qt.binding(() => !page.customBackdrop);
            customRadio.checked = Qt.binding(() => page.customBackdrop);
        }
    }

    QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 26
        text: i18n("The boot screen takes the palette at the next initramfs build (dracut). A background image chosen on the SDDM settings page stays until the backdrop is changed here.")
        wrapMode: Text.Wrap
        font: Kirigami.Theme.smallFont
        opacity: 0.75
    }
}
