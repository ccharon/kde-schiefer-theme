// Schiefer end piece: settings
// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    // Plasma sets cfg_<entry> and cfg_<entry>Default for every config entry; declared so
    // it does not warn about the ones this page does not edit
    property var cfg_sideDefault
    property string cfg_side
    property var cfg_buttonActionDefault
    property alias cfg_buttonAction: buttonAction.checked
    property var cfg_gripActionsDefault
    property alias cfg_gripActions: gripActions.checked

    Kirigami.FormLayout {
        QQC2.RadioButton {
            Kirigami.FormData.label: i18n("Side:")
            text: i18n("Left (button with bar)")
            checked: cfg_side !== "right"
            onToggled: if (checked) cfg_side = "left"
        }
        QQC2.RadioButton {
            text: i18n("Right (button with square)")
            checked: cfg_side === "right"
            onToggled: if (checked) cfg_side = "right"
        }
        QQC2.CheckBox {
            id: buttonAction
            Kirigami.FormData.label: i18n("Actions:")
            text: cfg_side === "right" ? i18n("Button shows the desktop") : i18n("Button opens the program menu")
        }
        QQC2.CheckBox {
            id: gripActions
            text: i18n("Click on the ribs shows all windows, the mouse wheel switches the virtual desktop")
        }
    }
}
