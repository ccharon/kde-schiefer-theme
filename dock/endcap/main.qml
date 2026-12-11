/*
 * Schiefer end piece: purely decorative end of the dock like the handles on the left and
 * right edge of the CDE front panel (Solaris 10, CDE 1.6): a button as high as the tab row,
 * 20 px wide on an 86 px panel (left with a raised bar, right with a raised square), below it
 * ribs alternating 1 px light and dark down to the ledge. On its outer side it draws the front
 * panel's own 1 px edge, towards the icons a 1 px line. Edges are whole device pixels.
 * Vertical panels keep the simple form.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool rightSide: Plasmoid.configuration.side === "right"
    // same as org.kde.schiefer.drawer
    readonly property int tabSize: Math.max(10, Math.round(Kirigami.Units.gridUnit * 0.7))
    readonly property int pad: Kirigami.Units.smallSpacing
    readonly property int thickness: Math.max(12, Kirigami.Units.gridUnit)

    readonly property color base: Kirigami.Theme.backgroundColor
    readonly property var motif: Scheme.motifColors(base)
    readonly property color lightColor: motif.top
    readonly property color darkColor: motif.bottom

    // one CDE pixel: whole device pixels
    readonly property real dpr: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property real u: Math.max(1, Math.round(dpr)) / dpr
    // button width as on Solaris: 20 of 86 px panel height
    readonly property real buttonWidth: Math.round(row.winSize.height * 20 / 86 / u) * u

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    // option frontpanel-color: surfaces in the CDE front panel color instead of the window color;
    // children inherit it through Kirigami.Theme, FrameTint also tints the panel background
    Kirigami.Theme.inherit: !Scheme.usePanelColor
    Kirigami.Theme.backgroundColor: Scheme.usePanelColor ? Scheme.panelColor : undefined
    FrameTint {}
    // DockRow: the button joins the tab row of the drawers, the ledge runs underneath
    readonly property bool schieferTabRow: true
    readonly property bool schieferLedge: true
    DockRow {
        id: row
        target: root
        vertical: root.vertical
    }
    Ledge { row: row }
    Plasmoid.icon: "align-horizontal-left"
    toolTipMainText: ""

    // the visible piece also covers the gaps beside the applet (row.tabLeft/tabRight)
    readonly property int horizontalWidth: Math.max(2, Math.ceil(buttonWidth + u) - row.tabLeft - row.tabRight)
    Layout.minimumWidth: vertical ? -1 : horizontalWidth
    Layout.maximumWidth: vertical ? -1 : horizontalWidth
    Layout.minimumHeight: vertical ? thickness : -1
    Layout.maximumHeight: vertical ? thickness : -1

    // button in the tab row (top, or left on a vertical panel)
    Item {
        id: knob
        visible: root.vertical
        width: root.tabSize + Scheme.tabRaise
        height: parent.height
        Bevel {
            anchors.fill: parent
            anchors.topMargin: 1
            anchors.bottomMargin: 1
            // only slightly raised, like the tabs next to it
            depth: 1
        }
        // left: raised bar, right: small raised square
        Bevel {
            anchors.centerIn: parent
            readonly property int thick: Math.max(4, Math.round(Math.min(knob.width, knob.height) * 0.3))
            readonly property int len: Math.max(6, Math.round(root.height * 0.6))
            width: thick
            height: root.rightSide ? thick : len
            depth: 1
        }
    }

    // ribbed grip right of the button, columns alternating light and dark
    Canvas {
        id: ribs
        visible: root.vertical
        x: knob.width
        y: 1
        width: root.width - knob.width
        height: root.height - 2
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: root
            function onLightColorChanged() { ribs.requestPaint(); }
            function onDarkColorChanged() { ribs.requestPaint(); }
        }
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = Math.floor(width), h = Math.floor(height);
            for (let p = 0; p < w; ++p) {
                ctx.fillStyle = p % 2 === 0 ? root.lightColor : root.darkColor;
                ctx.fillRect(p, 0, 1, h);
            }
        }
    }

    // ---------- horizontal panel ----------
    Item {
        id: piece
        visible: !root.vertical
        readonly property real u: root.u
        // the outer side comes from the position in the panel (RTL, or a piece placed at the other end)
        readonly property bool atLeft: row.outerLeft !== row.outerRight ? row.outerLeft
                                                                       : row.me.x + root.width / 2 < row.winSize.width / 2
        // from the front panel's outer edge to the neighbor's tab
        x: -row.tabLeft
        y: -row.raiseAbove
        width: root.width + row.tabLeft + row.tabRight
        // tab row height; its last line belongs to the ribs (light line under the tabs)
        readonly property real tabRow: root.tabSize + Scheme.tabRaise
        readonly property real ribsTop: tabRow - u
        // down to the ledge's dark line (or the panel's lower edge)
        height: (row.ledge ? row.ledgeY : row.winSize.height - row.me.y) - y
        readonly property real buttonX: atLeft ? u : 0
        readonly property real buttonW: width - u

        // front panel edge on the outside: column over the full height and the top line
        Rectangle {
            x: piece.atLeft ? 0 : piece.width - piece.u
            width: piece.u
            height: piece.height + (row.ledge ? 1 : 0)
            color: piece.atLeft ? root.lightColor : root.darkColor
        }
        Rectangle {
            width: piece.width
            height: piece.u
            color: root.lightColor
        }

        Bevel {
            id: button
            x: piece.buttonX
            y: piece.u
            width: piece.buttonW
            height: piece.ribsTop - piece.u
            depth: 1
            crisp: true
        }
        // left: raised bar (CDE: 12x4 in a 20x14 button), right: raised square (4x4)
        Bevel {
            readonly property real thick: Math.max(3, Math.round(button.height * 4 / 14 / piece.u)) * piece.u
            readonly property real len: Math.max(3, Math.round(button.width * 12 / 20 / piece.u)) * piece.u
            width: root.rightSide ? thick : len
            height: thick
            x: button.x + Math.round((button.width - width) / 2 / piece.u) * piece.u
            y: button.y + Math.round((button.height - height) / 2 / piece.u) * piece.u
            depth: 1
            crisp: true
        }

        // ribs: dark ground, light ribs every second CDE pixel, the first right under the
        // button, the last one followed by a dark one
        Item {
            id: grip
            y: piece.ribsTop
            x: piece.atLeft ? piece.u : -piece.u
            width: piece.buttonW + piece.u
            height: piece.height - y
            readonly property int count: Math.floor(height / piece.u)
            Rectangle {
                anchors.fill: parent
                color: root.darkColor
            }
            Repeater {
                model: Math.max(0, Math.floor(grip.count / 2))
                delegate: Rectangle {
                    required property int index
                    y: 2 * index * piece.u
                    width: grip.width
                    height: piece.u
                    color: root.lightColor
                }
            }
            // line towards the icons: left edge of the icon row (light) or its right edge (dark)
            Rectangle {
                x: piece.atLeft ? grip.width - piece.u : 0
                width: piece.u
                height: grip.height
                color: piece.atLeft ? root.lightColor : root.darkColor
            }
        }
    }
}
