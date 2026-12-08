// Schiefer status tiles: settings
// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    // Plasma sets cfg_<entry> and cfg_<entry>Default for every config entry; declared so
    // it does not warn about the ones this page does not edit
    property var cfg_hideTrayDefault
    property var cfg_columnsDefault
    property var cfg_rowsDefault
    property var cfg_tileSizeDefault
    property var cfg_iconScaleDefault
    property alias cfg_hideTray: hideTray.checked
    property alias cfg_iconScale: iconScale.value
    property alias cfg_columns: columns.value
    property alias cfg_rows: rows.value
    property alias cfg_tileSize: tileSize.value

    Kirigami.FormLayout {
        QQC2.CheckBox { id: hideTray; Kirigami.FormData.label: i18n("System tray:"); text: i18n("Hide the Plasma system tray in the same panel") }
        QQC2.SpinBox { id: columns; Kirigami.FormData.label: i18n("Tiles per row:"); from: 1; to: 30 }
        QQC2.SpinBox { id: rows; Kirigami.FormData.label: i18n("Rows:"); from: 1; to: 30 }
        QQC2.SpinBox {
            id: tileSize
            Kirigami.FormData.label: i18n("Tile size:")
            from: 0; to: 256
            // 0 = automatic, otherwise at least the smallest tile the applet draws
            readonly property int minTile: Kirigami.Units.iconSizes.small + 8
            onValueModified: if (value > 0 && value < minTile) value = (value === minTile - 1 ? 0 : minTile)
            textFromValue: v => v === 0 ? i18n("automatic") : i18n("%1 px", v)
            valueFromText: t => { const n = parseInt(t); return isNaN(n) ? 0 : n; }
        }
        QQC2.SpinBox { id: iconScale; Kirigami.FormData.label: i18n("Icon size (% of the tile):"); from: 30; to: 90; stepSize: 5 }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            wrapMode: Text.Wrap
            opacity: 0.75
            text: i18n("The tiles show the entries of a Plasma system tray, which must be in the same panel. Which entries appear as tiles and which in the list behind the arrow is set in its settings (right click on the arrow tile). The tiles fill the grid row by row. If there are more active entries than places, the arrow tile takes the last place and the rest move to the top of the list. With a panel to themselves the tiles set its thickness to fit the grid; in a shared panel they shrink to its thickness.")
        }
    }
}
