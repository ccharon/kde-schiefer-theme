// Schiefer drawer: appearance settings of the performance meter
// SPDX-License-Identifier: GPL-2.0-or-later
import org.kde.plasma.plasmoid

MeterConfigPage {
    id: root

    function saveConfig() {
        configUi.saveConfig();
        Plasmoid.faceController.reloadConfig();
    }

    // its own controller: reusing the shared one breaks this page (KDE bug 424458)
    configUi: Plasmoid.workaroundController(root).appearanceConfigUi
}
