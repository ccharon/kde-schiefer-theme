/*
 * Even margins for an applet in its panel window. Plasma pads applets unevenly (8 px along
 * plus remainder, 4 px across) and knows nothing of the raised panel edge. On top of
 * PanelGeometry this measures the extra padding, so the applet can place its content with an
 * even margin between the visible edges and report a length reduced by the padding. The
 * content extends beyond the applet for this (nothing clips, clicks work).
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick

PanelGeometry {
    id: fit

    // margin between content and visible panel edge, equal on all sides
    property int gap: 3
    property int excess: 0
    // the applet is the only visible one in its panel
    property bool alone: true
    // measure() has seen the panel window at least once (borders and alone are known)
    property bool measured: false

    readonly property int edgesAlong: vertical ? edgeT + edgeB : edgeL + edgeR
    // thickness between the visible edges
    readonly property int thickness: vertical ? winSize.width - edgeL - edgeR : winSize.height - edgeT - edgeB
    // inner area (window without edges and margin) in applet coordinates
    readonly property int innerX: edgeL + gap - winPos.x
    readonly property int innerY: edgeT + gap - winPos.y
    readonly property int innerWidth: winSize.width - edgeL - edgeR - 2 * gap
    readonly property int innerHeight: winSize.height - edgeT - edgeB - 2 * gap

    // how much longer the panel window could still become (vertical panels only: there the
    // applet grows with its content); 0 at the custom maximum length or the screen edge
    readonly property int growRoom: {
        const w = fit.Window.window;
        if (!w || !vertical) return 0;
        // lengthMode 2 = PanelView::Custom
        const max = (w.lengthMode === 2 && w.maximumLength > 0) ? w.maximumLength : Screen.desktopAvailableHeight;
        return Math.max(0, max - fit.Window.height);
    }
    // length the applet must report so the window covers edges + margin + content
    function lengthFor(contentLength) {
        return Math.max(1, edgesAlong + 2 * gap + contentLength - excess);
    }

    onMeasuring: (w) => {
        let others = 0;
        const container = target.parent;
        if (container.parent) {
            for (const c of container.parent.children) {
                if (c !== container && c.visible && (vertical ? c.height : c.width) > 0) {
                    ++others;
                }
            }
        }
        alone = others === 0;
        measured = true;
        // Measure the padding only while the window follows the reported length freely. At
        // its minimum or maximum length (panel with a custom length) the difference also
        // contains empty space, and the reported length would run away
        const winLen = vertical ? w.height : w.width;
        // lengthMode 2 = PanelView::Custom
        const clamped = w.lengthMode === 2 && ((w.minimumLength !== undefined && w.minimumLength > 0 && winLen <= w.minimumLength)
                     || (w.maximumLength !== undefined && w.maximumLength > 0 && winLen >= w.maximumLength));
        if (!alone) {
            excess = 0;
        } else if (!clamped) {
            excess = Math.max(0, winLen - (vertical ? target.height : target.width));
        }
    }
}
