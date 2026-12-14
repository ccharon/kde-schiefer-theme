/*
 * Joins the Schiefer dock widgets of a horizontal panel into one front panel as in CDE:
 *  - tab row: tabs and end piece buttons reach halfway into the gap to a neighboring tab
 *    widget (to frameGap inside the panel edge when there is no neighbor), so neighbors touch
 *  - tabs grow upward by Scheme.tabRaise, at most to frameGap below the panel edge
 *  - ledge at the bottom of the panel (Scheme.ledge) under widgets with schieferLedge: true
 * Other widgets in the same panel stay untouched. A widget opts in with the properties
 * schieferTabRow / schieferLedge on its PlasmoidItem. Vertical panels get none of this.
 * Position and panel edges come from PanelGeometry.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami

PanelGeometry {
    id: row

    // panel surface between the raised panel edge and the front panel inside it (CDE: 2 px)
    readonly property int frameGap: 2

    // applet rectangle in window coordinates at the last measurement
    property rect me: Qt.rect(0, 0, target.width, target.height)
    // horizontal gap to the neighbor before/after; -1: no neighbor (panel edge)
    property int gapBefore: -1
    property int gapAfter: -1
    property bool tabsBefore: false
    property bool tabsAfter: false
    property bool ledgeBefore: false
    property bool ledgeAfter: false

    readonly property bool active: !vertical

    // height of the tab row without Scheme.tabRaise
    readonly property int tabSize: Math.max(10, Math.round(Kirigami.Units.gridUnit * 0.7))

    function reach(gap, joined, toEdge, first) {
        if (gap < 0) return Math.max(0, toEdge);
        return joined ? (first ? Math.ceil(gap / 2) : Math.floor(gap / 2)) : 0;
    }
    // how far the tab row reaches beyond the applet on the left and right
    readonly property int tabLeft: active ? reach(gapBefore, tabsBefore, me.x - edgeL - frameGap, true) : 0
    readonly property int tabRight: active ? reach(gapAfter, tabsAfter, winSize.width - edgeR - frameGap - me.x - me.width, false) : 0
    // share of the gaps that the applet's DropShield covers: half of each gap, whatever the
    // neighbor draws, and up to the panel frame at the ends
    readonly property int shieldLeft: active ? (gapBefore < 0 ? Math.max(0, me.x - edgeL) : Math.ceil(gapBefore / 2)) : 0
    readonly property int shieldRight: active ? (gapAfter < 0 ? Math.max(0, winSize.width - edgeR - me.x - me.width) : Math.floor(gapAfter / 2)) : 0
    // no neighbor on this side: the applet ends the front panel
    readonly property bool outerLeft: active && gapBefore < 0
    readonly property bool outerRight: active && gapAfter < 0
    // the part of Scheme.tabRaise that fits above the applet; the rest makes the tab taller downward
    readonly property int raise: Math.max(0, Scheme.tabRaise)
    readonly property int raiseAbove: active ? Math.min(raise, Math.max(0, me.y - edgeT - frameGap)) : 0
    readonly property int raiseBelow: raise - raiseAbove

    // one CDE pixel in whole device pixels
    readonly property real dpr: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property real u: Math.max(1, Math.round(dpr)) / dpr
    // ledge at the bottom of the panel window, 2 CDE pixels each: dark line, panel surface, shadow
    readonly property bool ledge: active && Scheme.ledge
    readonly property real ledgeHeight: 6 * u
    readonly property int ledgeLeft: ledge ? reach(gapBefore, ledgeBefore, me.x - edgeL, true) : 0
    readonly property int ledgeRight: ledge ? reach(gapAfter, ledgeAfter, winSize.width - edgeR - me.x - me.width, false) : 0
    // ledge top in applet coordinates, and how much of the applet it covers
    readonly property real ledgeY: winSize.height - me.y - ledgeHeight
    readonly property int ledgeOverlap: ledge ? Math.max(0, Math.ceil(target.height - ledgeY + 1)) : 0

    // the marked item (schieferLedge defined, true or false) inside an applet container, or null
    function dockItem(c, depth) {
        if (c.schieferLedge !== undefined) return c;
        if (depth <= 0) return null;
        for (const k of c.children) {
            const f = dockItem(k, depth - 1);
            if (f) return f;
        }
        return null;
    }

    onMeasuring: (w) => {
        const container = target.parent;
        me = Qt.rect(winPos.x, winPos.y, target.width, target.height);
        if (!container.parent) return;

        let before = null, after = null, bGap = -1, aGap = -1;
        for (const c of container.parent.children) {
            if (c === container || !c.visible || c.width <= 0 || c.height <= 0) continue;
            const d = dockItem(c, 3);
            const it = d || c;
            const q = it.mapToItem(null, 0, 0);
            const l = Math.round(q.x), r = Math.round(q.x) + it.width;
            if (r <= me.x && (bGap < 0 || me.x - r < bGap)) { bGap = me.x - r; before = d; }
            else if (l >= me.x + me.width && (aGap < 0 || l - me.x - me.width < aGap)) { aGap = l - me.x - me.width; after = d; }
        }
        gapBefore = bGap;
        gapAfter = aGap;
        tabsBefore = !!(before && before.schieferTabRow);
        tabsAfter = !!(after && after.schieferTabRow);
        ledgeBefore = !!(before && before.schieferLedge);
        ledgeAfter = !!(after && after.schieferLedge);
    }
}
