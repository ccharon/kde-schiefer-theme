// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.plasma.configuration
import org.kde.plasma.plasmoid

ConfigModel {
    ConfigCategory {
        name: i18nc("@title", "General")
        icon: "configure"
        source: "ConfigGeneral.qml"
    }
    // performance meter: the pages of Plasma's System Monitor widget
    ConfigCategory {
        name: i18nc("@title", "Meter Appearance")
        icon: "preferences-desktop-color"
        visible: Plasmoid.configuration.face === "meter"
        source: "ConfigMeterAppearance.qml"
    }
    ConfigCategory {
        name: i18nc("@title", "Chart Details")
        icon: "office-chart-line"
        visible: Plasmoid.configuration.face === "meter" && Plasmoid.faceController?.faceConfigUi !== null
        source: "ConfigMeterFace.qml"
    }
    ConfigCategory {
        name: i18nc("@title", "Sensors")
        icon: "ksysguardd"
        visible: Plasmoid.configuration.face === "meter"
        source: "ConfigMeterSensors.qml"
    }
}
