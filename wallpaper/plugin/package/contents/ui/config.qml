/*
    Settings of the Schiefer backdrop.
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols as KQuickControls
import org.kde.taskmanager as TaskManager
import "Palette.js" as Palette

Kirigami.FormLayout {
    id: page
    twinFormLayouts: parentLayout

    // Plasma sets these when loading the page (ConfigurationContainmentAppearance.qml); without
    // them loading aborts and changes are not detected as unsaved
    property var configDialog
    property var wallpaperConfiguration

    property bool cfg_PerDesktop
    property string cfg_Pattern
    property string cfg_Color
    property string cfg_DesktopPatterns
    property string cfg_DesktopColors
    property string cfg_DesktopColorsDefault
    property bool cfg_Crossfade
    property int cfg_CrossfadeDuration
    property int cfg_PixelScale

    readonly property var desktopInfo: TaskManager.VirtualDesktopInfo {}
    readonly property var patternList: Palette.parseList(cfg_DesktopPatterns)
    readonly property var colorList: Palette.parseList(cfg_DesktopColors)

    component PatternBox: QQC2.ComboBox {
        property string key
        signal picked(string key)
        model: Palette.PATTERNS.map(p => ({ key: p.key, name: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", p.name) }))
        textRole: "name"
        valueRole: "key"
        currentIndex: Math.max(0, Palette.indexOf(key))
        onActivated: picked(currentValue)
    }

    QQC2.CheckBox {
        Kirigami.FormData.label: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Desktops:")
        text: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Separate backdrop for each desktop")
        checked: cfg_PerDesktop
        onToggled: cfg_PerDesktop = checked
    }

    // same on all desktops
    PatternBox {
        visible: !cfg_PerDesktop
        Kirigami.FormData.label: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Pattern:")
        key: cfg_Pattern
        onPicked: k => cfg_Pattern = k
    }
    RowLayout {
        visible: !cfg_PerDesktop
        Kirigami.FormData.label: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Color:")
        KQuickControls.ColorButton {
            showAlphaChannel: false
            dialogTitle: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Base color of the pattern")
            color: Palette.colorOf(cfg_Color, Palette.BACKDROP_BASE)
            onAccepted: c => cfg_Color = c.toString()
        }
        QQC2.Button {
            text: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Slate blue")
            onClicked: cfg_Color = Palette.BACKDROP_BASE
        }
    }

    // per desktop
    ColumnLayout {
        visible: cfg_PerDesktop
        Kirigami.FormData.label: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Pattern and color:")
        Repeater {
            model: Math.max(1, page.desktopInfo.numberOfDesktops)
            delegate: RowLayout {
                required property int index
                QQC2.Label {
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 7
                    elide: Text.ElideRight
                    text: page.desktopInfo.desktopNames[index] ?? i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Desktop %1", index + 1)
                }
                PatternBox {
                    key: Palette.pick(page.patternList, index, cfg_Pattern)
                    onPicked: k => cfg_DesktopPatterns = Palette.setAt(cfg_DesktopPatterns, index, k, cfg_Pattern)
                }
                KQuickControls.ColorButton {
                    showAlphaChannel: false
                    dialogTitle: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Base color for %1", page.desktopInfo.desktopNames[index] ?? index + 1)
                    color: Palette.colorOf(Palette.pick(page.colorList, index, cfg_Color), cfg_Color)
                    onAccepted: c => cfg_DesktopColors = Palette.setAt(cfg_DesktopColors, index, c.toString(), cfg_Color)
                }
            }
        }
    }
    QQC2.TextField {
        visible: cfg_PerDesktop
        Kirigami.FormData.label: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Color list:")
        Layout.fillWidth: true
        // comma separated, for example from a palette or the desktopColors of the Schiefer console
        placeholderText: Palette.parseList(cfg_DesktopColorsDefault).slice(0, 2).concat("…").join(",")
        text: cfg_DesktopColors
        onEditingFinished: cfg_DesktopColors = Palette.parseList(text).join(",")
    }
    QQC2.Button {
        visible: cfg_PerDesktop
        text: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Default colors")
        enabled: cfg_DesktopColorsDefault.length > 0 && cfg_DesktopColors !== cfg_DesktopColorsDefault
        onClicked: cfg_DesktopColors = cfg_DesktopColorsDefault
    }

    Item { Kirigami.FormData.isSection: true }

    QQC2.CheckBox {
        Kirigami.FormData.label: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Switching:")
        text: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Crossfade briefly instead of switching instantly")
        checked: cfg_Crossfade
        onToggled: cfg_Crossfade = checked
    }
    QQC2.ComboBox {
        Kirigami.FormData.label: i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Pattern pixels:")
        model: [i18nd("plasma_wallpaper_org.kde.schiefer.backdrop", "Automatic (integer multiple of the scale)"), "1 × 1", "2 × 2", "3 × 3", "4 × 4"]
        currentIndex: Math.min(cfg_PixelScale, 4)
        onActivated: cfg_PixelScale = currentIndex
    }
}
