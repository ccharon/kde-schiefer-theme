// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

Kirigami.FormLayout {
    Flow {
        Kirigami.FormData.label: i18n("Palette:")
        Layout.fillWidth: true
        Layout.maximumWidth: Kirigami.Units.gridUnit * 29
        spacing: Kirigami.Units.largeSpacing

        QQC2.ButtonGroup { id: paletteGroup }

        Repeater {
            model: kcm.palettes
            PaletteTile {
                required property var modelData
                scheme: modelData
                checkable: true
                checked: kcm.values.palette === modelData.id
                QQC2.ButtonGroup.group: paletteGroup
                onClicked: kcm.values.palette = modelData.id
            }
        }
    }

    QQC2.Label {
        Layout.fillWidth: true
        Layout.maximumWidth: Kirigami.Units.gridUnit * 26
        visible: kcm.palettes.length === 0
        text: i18n("No Schiefer color schemes are installed.")
    }

    QQC2.Label {
        Layout.fillWidth: true
        Layout.maximumWidth: Kirigami.Units.gridUnit * 26
        text: i18n("Sets the color scheme and the desktop colors of the pattern backdrop. The login and boot screens have their own palette on the Login page.")
        wrapMode: Text.Wrap
        font: Kirigami.Theme.smallFont
        opacity: 0.75
    }

    Item { Kirigami.FormData.isSection: true }

    OptionCheck {
        Kirigami.FormData.label: i18n("GTK:")
        key: "gtkMotifColors"
        text: i18n("Exact Motif edge and select colors")
        description: i18n("Off: GTK applications use a fixed approximation from the theme.")
    }

    Item { Kirigami.FormData.isSection: true }

    OptionCheck {
        Kirigami.FormData.label: i18n("Firefox:")
        key: "firefox"
        text: i18n("Motif look in all Firefox profiles")
        description: i18n("Copies the Schiefer style sheets into the profiles and keeps their colors in step with the palette. Firefox shows changes after a restart.")
        unavailableText: i18n("No Firefox profile found. Start Firefox once.")
    }
    OptionCheck {
        Kirigami.FormData.label: i18n("Thunderbird:")
        key: "thunderbird"
        text: i18n("Motif look in all Thunderbird profiles")
        description: i18n("Copies the Schiefer style sheets into the profiles and keeps their colors in step with the palette. Thunderbird shows changes after a restart.")
        unavailableText: i18n("No Thunderbird profile found. Start Thunderbird once.")
    }
    OptionCheck {
        Kirigami.FormData.label: i18n("Web pages:")
        key: "mozillaWebForms"
        text: i18n("Motif form controls")
        description: i18n("Buttons, fields, check boxes and lists of web pages and mails in Motif style, in the profiles above. Pages that style their controls themselves keep their look.")
    }
}
