// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    OptionCheck {
        Kirigami.FormData.label: i18n("Window frame:")
        key: "doubleClickClose"
        text: i18n("Double-click on the window menu button closes the window")
        description: i18n("A single click then opens the menu after the double-click interval.")
    }
    OptionCheck {
        key: "cornerGrips"
        text: i18n("Corners resize diagonally")
        description: i18n("The frame corners up to the notches act as Motif corner grips.")
    }

    Item { Kirigami.FormData.isSection: true }

    OptionCheck {
        Kirigami.FormData.label: i18n("Window switcher:")
        key: "windowSwitcher"
        text: i18n("Alt+Tab in Motif style")
        description: i18n("Narrow list with a raised frame.")
    }

    Item { Kirigami.FormData.isSection: true }

    OptionCheck {
        Kirigami.FormData.label: i18n("Effects:")
        key: "plasmaAnimations"
        text: i18n("KWin and Plasma animations")
        description: i18n("Off sets the animation speed to instant.")
    }

    Item { Kirigami.FormData.isSection: true }

    OptionCheck {
        Kirigami.FormData.label: i18n("Mouse cursor:")
        key: "cursor"
        text: i18n("Schiefer cursors")
        description: i18n("Off: Breeze cursors.")
    }
}
