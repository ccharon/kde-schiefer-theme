// SPDX-License-Identifier: GPL-2.0-or-later
// Stands in for the C++ singleton (dock/common/schieferscheme.h).
pragma Singleton
import QtQuick

QtObject {
    readonly property color activeTitle: "#60729e"
    readonly property color activeTitleText: "#ffffff"
    readonly property color lampColor: "#ffd700"
    readonly property bool embossedLabels: false
    function motifColors(base) { return { top: Qt.lighter(base, 1.4), bottom: Qt.darker(base, 1.8), select: Qt.darker(base, 1.15), foreground: "#000000" }; }
    function hoverColor(base) { return Qt.lighter(base, 1.1); }
    function visibleOn(color, surface) { return color; }
}
