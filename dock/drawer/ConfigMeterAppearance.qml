// Schiefer drawer: appearance settings of the performance meter, the page libksysguard provides
// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: root

    signal configurationChanged

    function saveConfig() {
        configUi.saveConfig();
        Plasmoid.faceController.reloadConfig();
    }

    // its own controller: reusing the shared one breaks this page (KDE bug 424458)
    readonly property Item configUi: Plasmoid.workaroundController(root).appearanceConfigUi

    // SimpleKCM is a ScrollablePage, its contentItem cannot be replaced: the page goes into a holder
    Item {
        id: contents
        implicitWidth: root.configUi ? root.configUi.implicitWidth : 0
        implicitHeight: root.configUi ? root.configUi.implicitHeight : 0
        children: root.configUi ? [root.configUi] : []
        Binding {
            target: root.configUi
            property: "width"
            value: contents.width
        }
    }

    Connections {
        target: root.configUi
        function onConfigurationChanged() { root.configurationChanged(); }
    }
}
