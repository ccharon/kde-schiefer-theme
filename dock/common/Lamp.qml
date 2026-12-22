/*
 * Schiefer: indicator lamp of a monitored CDE subpanel control (dtwm UI.c, the "indicator"
 * left of the control; image FpindcY: a 3 px wide yellow bar), with a
 * dark line around it, so it shows on light colors too. Lit when on, nothing when off.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import org.kde.kirigami as Kirigami

Rectangle {
    property bool on: false
    // what the lamp lies on
    property color surface: Kirigami.Theme.backgroundColor
    width: 5
    color: Scheme.lampColor
    border.width: 1
    border.color: Scheme.motifColors(surface).bottom
    visible: on
}
