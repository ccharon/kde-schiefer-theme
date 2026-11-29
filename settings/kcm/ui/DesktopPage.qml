// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    OptionCheck {
        id: pattern
        Kirigami.FormData.label: i18n("Backdrop:")
        key: "patternBackdrop"
        text: i18n("Schiefer pattern backdrop")
        description: i18n("Tiled pattern in the colors of the palette. Off: image wallpaper.")
    }
    OptionCheck {
        key: "perDesktop"
        Layout.leftMargin: Kirigami.Units.gridUnit
        enabled: kcm.values.patternBackdrop !== false
        text: i18n("Own pattern and color for each virtual desktop")
        description: i18n("As in CDE.")
    }
    OptionCheck {
        key: "crossfade"
        Layout.leftMargin: Kirigami.Units.gridUnit
        enabled: kcm.values.patternBackdrop !== false
        text: i18n("Crossfade when switching desktops")
        description: i18n("Off: the backdrop changes instantly.")
    }

    Item { Kirigami.FormData.isSection: true }

    OptionCheck {
        Kirigami.FormData.label: i18n("Mouse on the desktop:")
        key: "desktopMenu"
        text: i18n("Right click opens the application menu")
        description: i18n("Off: context menu.")
    }
    OptionCheck {
        key: "windowList"
        text: i18n("Middle click shows the window list")
        description: i18n("Off: paste.")
    }

    Item { Kirigami.FormData.isSection: true }

    OptionCheck {
        Kirigami.FormData.label: i18n("Application menu:")
        key: "kicker"
        text: i18n("Menu with submenus (Kicker)")
        description: i18n("Off: Kickoff.")
        unavailableText: kcm.plasmaRunning ? i18n("There is no application launcher in the panels.") : i18n("Needs a running Plasma session.")
    }
}
