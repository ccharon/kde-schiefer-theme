// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

Kirigami.FormLayout {
    OptionCheck {
        Kirigami.FormData.label: i18n("Colors:")
        key: "frontpanelColor"
        text: i18n("Front panel color of the palette")
        description: i18n("For the dock, its panels and drawers. Off: window color.")
    }

    OptionCheck {
        Kirigami.FormData.label: i18n("Shape:")
        key: "dockLedge"
        text: i18n("Raised ledge along the bottom")
        description: i18n("As on the CDE front panel, only under Schiefer widgets.")
    }

    OptionCheck {
        Kirigami.FormData.label: i18n("Labels:")
        key: "dockEmbossedLabels"
        text: i18n("Embossed labels in drawers and lists")
        description: i18n("White with a dark shadow, like the workspace buttons. Readable on dark front panel colors.")
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Tab height:")
        QQC2.SpinBox {
            id: spin
            from: kcm.ranges.tabRaise.min
            to: kcm.ranges.tabRaise.max
            value: kcm.values.tabRaise === undefined ? kcm.defaults.tabRaise : kcm.values.tabRaise
            onValueModified: kcm.values.tabRaise = value
            KCM.SettingHighlighter { highlight: spin.value !== kcm.defaults.tabRaise }
        }
        QQC2.Label { text: i18nc("unit after a number", "pixels") }
    }
    QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 26
        text: i18n("How far the drawer tabs and the end piece buttons grow upward. What does not fit above the widget makes the tab taller downward.")
        wrapMode: Text.Wrap
        font: Kirigami.Theme.smallFont
        opacity: 0.75
    }
}
