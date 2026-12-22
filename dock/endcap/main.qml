/*
 * Schiefer end piece: end of the dock like the handles on the left and
 * right edge of the CDE front panel (Solaris 10, CDE 1.6): a button as high as the tab row,
 * 20 px wide (left with a raised bar, right with a raised square: Fpmenu.l.pm, Fpmin.l.pm), below it
 * ribs alternating 1 px light and dark down to the panel edge, without ledge. On its outer side it draws
 * the front panel's own 1 px edge, towards the icons a 1 px line. Edges are whole device pixels.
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
    readonly property int tabSize: row.tabSize
    readonly property int pad: Kirigami.Units.smallSpacing
    readonly property int thickness: Math.max(12, Kirigami.Units.gridUnit)

    readonly property color base: Kirigami.Theme.backgroundColor
    readonly property var motif: Scheme.motifColors(base)
    readonly property color lightColor: motif.top
    readonly property color darkColor: motif.bottom

    // one CDE pixel: whole device pixels
    readonly property real dpr: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property real u: Math.max(1, Math.round(dpr)) / dpr
    // dtwm: menu and minimize button 20 CDE pixels wide
    readonly property real buttonWidth: 20 * u

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    // option frontpanel-color: surfaces in the CDE front panel color instead of the window color;
    // children inherit it through Kirigami.Theme, FrameTint also tints the panel background
    Kirigami.Theme.inherit: !Scheme.usePanelColor
    Kirigami.Theme.backgroundColor: Scheme.usePanelColor ? Scheme.panelColor : undefined
    FrameTint {}
    // DockRow: the button joins the tab row of the drawers; no ledge underneath (as in CDE)
    readonly property bool schieferTabRow: true
    readonly property bool schieferLedge: false
    DockRow {
        id: row
        target: root
        vertical: root.vertical
    }
    EndcapActions { id: actions }
    readonly property bool buttonActive: Plasmoid.configuration.buttonAction
    readonly property bool gripActive: Plasmoid.configuration.gripActions
    // left button: the desktop's program menu; right button: show the desktop (as dtwm's minimize)
    function pressButton(anchor) {
        if (rightSide) actions.kwinShortcut("Show Desktop");
        else actions.programMenu(Plasmoid, anchor);
    }
    WheelNotch { id: notch }
    // ribs: click shows all windows, the wheel switches the virtual desktop
    function gripWheel(wheel) {
        const steps = notch.steps(wheel.angleDelta, null);
        for (let i = 0; i < Math.abs(steps); ++i)
            actions.kwinShortcut(steps > 0 ? "Switch to Previous Desktop" : "Switch to Next Desktop");
    }
    // only the left button: the right one keeps Plasma's context menu of the widget
    component ButtonArea: MouseArea {
        id: buttonMouse
        property Item anchorItem: parent
        anchors.fill: parent
        enabled: root.buttonActive
        acceptedButtons: Qt.LeftButton
        onClicked: root.pressButton(anchorItem)
        KeyItem {
            name: root.rightSide ? i18n("Show Desktop") : i18n("Program Menu")
            onActivated: root.pressButton(buttonMouse.anchorItem)
        }
    }
    component GripArea: MouseArea {
        anchors.fill: parent
        enabled: root.gripActive
        acceptedButtons: Qt.LeftButton
        onClicked: actions.kwinShortcut("Overview")
        onWheel: wheel => root.gripWheel(wheel)
        KeyItem {
            name: i18n("Overview of All Windows")
            onActivated: actions.kwinShortcut("Overview")
        }
    }
    Plasmoid.icon: "align-horizontal-left"
    toolTipMainText: ""

    // the visible piece also covers the gaps beside the applet (row.tabLeft/tabRight)
    readonly property int horizontalWidth: Math.max(2, Math.ceil(buttonWidth + u) - row.tabLeft - row.tabRight)
    Layout.minimumWidth: vertical ? -1 : horizontalWidth
    Layout.maximumWidth: vertical ? -1 : horizontalWidth
    Layout.minimumHeight: vertical ? thickness : -1
    Layout.maximumHeight: vertical ? thickness : -1

    DropShield { row: row }

    KeyGroup {
        id: keys
        content: root
        enabled: root.buttonActive || root.gripActive
        leave: root.vertical ? KeyGroup.Vertical : KeyGroup.Horizontal
    }
    Keys.onPressed: event => keys.handle(event)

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
            sunken: knobArea.pressed || (!root.rightSide && actions.menuOpen)
            fill: sunken ? motif.select : base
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
        ButtonArea { id: knobArea }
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
        GripArea {}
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
        // down to the panel's lower edge
        height: row.winSize.height - row.me.y - y
        readonly property real buttonX: atLeft ? u : 0
        readonly property real buttonW: width - u

        // front panel edge on the outside: column over the full height and the top line
        Rectangle {
            x: piece.atLeft ? 0 : piece.width - piece.u
            width: piece.u
            height: piece.height
            color: piece.atLeft ? root.lightColor : root.darkColor
        }
        Rectangle {
            width: piece.width
            height: piece.u
            color: root.lightColor
        }

        // pressed as in FpmenuY/FpminY: sunken in the select color, the symbol stays raised
        Bevel {
            id: button
            x: piece.buttonX
            y: piece.u
            width: piece.buttonW
            height: piece.ribsTop - piece.u
            depth: 1
            crisp: true
            sunken: buttonArea.pressed || (!root.rightSide && actions.menuOpen)
            fill: sunken ? motif.select : base
            ButtonArea { id: buttonArea }
        }
        // left: raised bar 12x4, right: raised square 4x4 (CDE pixels, as in the pixmaps)
        Bevel {
            width: (root.rightSide ? 4 : 12) * piece.u
            height: 4 * piece.u
            x: button.x + Math.round((button.width - width) / 2 / piece.u) * piece.u
            y: button.y + Math.round((button.height - height) / 2 / piece.u) * piece.u
            depth: 1
            crisp: true
        }

        // ribs: dark ground, light ribs every second CDE pixel from the first right under the button
        Item {
            id: grip
            y: piece.ribsTop
            x: piece.atLeft ? piece.u : -piece.u
            width: piece.buttonW + piece.u
            height: piece.height - y
            readonly property int count: Math.max(0, Math.ceil(Math.floor(height / piece.u) / 2))
            Rectangle {
                anchors.fill: parent
                color: root.darkColor
            }
            Repeater {
                model: grip.count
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
            GripArea {}
        }
    }
}
