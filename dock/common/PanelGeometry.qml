/*
 * Where an applet sits in its panel window: position, window size and the visible edges of the
 * panel frame. Base of DockRow (front panel joins) and PanelFit (even margins). Measures 250 ms
 * after applet, neighbors or window last changed; the window follows the reported length with a
 * delay, and measuring right away oscillates. Users add their own measurement in onMeasuring.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import org.kde.ksvg as KSvg

Item {
    id: geo

    required property Item target
    required property bool vertical
    // width of the raised panel edge (plasma/make_plasma_theme.py: raised(2))
    property int bevel: 2

    // applet position in window coordinates
    property point winPos: Qt.point(0, 0)
    property size winSize: Qt.size(target.width, target.height)
    property int borders: KSvg.FrameSvg.AllBorders

    readonly property int edgeL: (borders & KSvg.FrameSvg.LeftBorder) ? bevel : 0
    readonly property int edgeR: (borders & KSvg.FrameSvg.RightBorder) ? bevel : 0
    readonly property int edgeT: (borders & KSvg.FrameSvg.TopBorder) ? bevel : 0
    readonly property int edgeB: (borders & KSvg.FrameSvg.BottomBorder) ? bevel : 0

    // after winPos and winSize, before borders
    signal measuring(var window)

    function measure() {
        const w = geo.Window.window;
        if (!w || !target.parent) {
            return;
        }
        const p = target.mapToItem(null, 0, 0);
        winPos = Qt.point(Math.round(p.x), Math.round(p.y));
        winSize = Qt.size(w.width, w.height);
        measuring(w);
        // visible panel frame: the visible FrameSvgItem of window size
        for (let it = target.parent; it; it = it.parent) {
            for (const c of it.children) {
                if (c.enabledBorders !== undefined && c.visible && c.width === w.width && c.height === w.height) {
                    borders = c.enabledBorders;
                    return;
                }
            }
        }
    }

    Timer {
        id: measureTimer
        interval: 250
        running: true
        onTriggered: geo.measure()
    }
    Connections {
        target: geo.target
        function onXChanged() { measureTimer.restart(); }
        function onYChanged() { measureTimer.restart(); }
        function onWidthChanged() { measureTimer.restart(); }
        function onHeightChanged() { measureTimer.restart(); }
        function onParentChanged() { measureTimer.restart(); }
    }
    Connections {
        target: geo.target.parent
        function onXChanged() { measureTimer.restart(); }
        function onYChanged() { measureTimer.restart(); }
        function onWidthChanged() { measureTimer.restart(); }
    }
    // applets added, removed or resized in the same panel
    Connections {
        target: geo.target.parent ? geo.target.parent.parent : null
        function onChildrenChanged() { measureTimer.restart(); }
        function onWidthChanged() { measureTimer.restart(); }
        function onImplicitWidthChanged() { measureTimer.restart(); }
    }
    Connections {
        target: geo.Window.window
        function onWidthChanged() { measureTimer.restart(); }
        function onHeightChanged() { measureTimer.restart(); }
    }
}
