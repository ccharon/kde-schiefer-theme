// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

Kirigami.FormLayout {
    // Qt and GTK together; undefined means the two disagree.
    QQC2.ButtonGroup { id: radioGroup }
    QQC2.RadioButton {
        Kirigami.FormData.label: i18n("Radio buttons:")
        QQC2.ButtonGroup.group: radioGroup
        text: i18n("Round as in CDE")
        checked: kcm.values.diamond === false
        onToggled: if (checked) kcm.values.diamond = false
        KCM.SettingHighlighter { highlight: kcm.values.diamond === true }
    }
    QQC2.RadioButton {
        QQC2.ButtonGroup.group: radioGroup
        text: i18n("Sunken diamond as in Motif 1.2")
        checked: kcm.values.diamond === true
        onToggled: if (checked) kcm.values.diamond = true
    }

    Item { Kirigami.FormData.isSection: true }

    QQC2.ButtonGroup { id: bevelGroup }
    QQC2.RadioButton {
        Kirigami.FormData.label: i18n("Edges:")
        QQC2.ButtonGroup.group: bevelGroup
        text: i18n("1 pixel as in CDE")
        checked: kcm.values.thinBevels === true
        onToggled: if (checked) kcm.values.thinBevels = true
        KCM.SettingHighlighter { highlight: kcm.values.thinBevels === false }
    }
    QQC2.RadioButton {
        QQC2.ButtonGroup.group: bevelGroup
        text: i18n("2 pixels as in Motif 1.2")
        checked: kcm.values.thinBevels === false
        onToggled: if (checked) kcm.values.thinBevels = false
    }
    QQC2.Label {
        Layout.maximumWidth: Kirigami.Units.gridUnit * 26
        text: kcm.values.diamond === undefined || kcm.values.thinBevels === undefined
            ? i18n("Qt and GTK differ. Choosing a value sets both.")
            : i18n("Buttons, fields, lists and scroll bars in Qt and GTK applications.")
        wrapMode: Text.Wrap
        font: Kirigami.Theme.smallFont
        opacity: 0.75
    }

    Item { Kirigami.FormData.isSection: true }

    OptionCheck {
        Kirigami.FormData.label: i18n("Qt style:")
        key: "animations"
        text: i18n("Animated transitions")
        description: i18n("Breeze animations in the widget style. Motif reacts instantly.")
    }

    OptionCheck {
        Kirigami.FormData.label: i18n("GTK:")
        key: "headerbar"
        text: i18n("Motif header bar")
        description: i18n("For GTK applications that draw their own title bar.")
    }
}
