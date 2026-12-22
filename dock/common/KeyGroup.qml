/*
 * Schiefer: keyboard focus for the KeyItems inside content. The group is one stop of the Tab key; the arrow
 * keys go to the nearest item in their direction. content sends its key presses here:
 *   Keys.onPressed: event => group.handle(event)
 * In a panel, an arrow key along the panel goes on to the next widget after the last item.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import QtQuick.Window

Item {
    id: group

    required property Item content
    // direction in which the arrow keys leave the group
    enum Leave { Never, Horizontal, Vertical }
    property int leave: KeyGroup.Never
    // the focus is in this group and its window has the keyboard
    readonly property bool active: holdsFocus && Window.active

    property bool holdsFocus: false
    // where the focus was last, to return there
    property Item last: null
    property point lastCenter: Qt.point(0, 0)

    // a list view scrolls to this end, so that its first or last row exists
    signal endWanted(bool atEnd)

    readonly property bool isKeyGroup: true
    activeFocusOnTab: true
    onActiveFocusChanged: if (activeFocus) enter()

    function items() {
        const out = [];
        const collect = parent => {
            for (const c of parent.children) {
                if (!c.visible || !c.enabled) continue;
                if (c.isKeyItem === true) out.push(c);
                else collect(c);
            }
        };
        collect(content);
        return out;
    }
    function center(item) {
        return item.mapToItem(content, item.width / 2, item.height / 2);
    }
    // the scrolled area an item lies in
    function view(item) {
        for (let p = item.parent; p && p !== content; p = p.parent) if (p.contentY !== undefined) return p;
        return null;
    }
    // nearest item that starts beyond the middle of the current one; the gap to the side,
    // 0 if the two overlap, may not be wider than the gap in the direction of the key.
    // Items of the same scrolled area come first: rows out of view lie behind the items around it.
    function nearest(current, dx, dy) {
        const place = i => {
            const c = center(i);
            const [along, across] = dx ? [c.x * dx, c.y] : [c.y * dy, c.x];
            const [length, breadth] = dx ? [i.width, i.height] : [i.height, i.width];
            return { along: along, across: across, length: length, breadth: breadth };
        };
        const from = place(current);
        let best = null, bestScore = Infinity;
        for (const i of items()) {
            if (i === current) continue;
            const to = place(i);
            const along = to.along - from.along;
            if (along - to.length / 2 < 0) continue;
            const offset = Math.abs(to.across - from.across);
            const gap = Math.max(0, offset - (from.breadth + to.breadth) / 2);
            // the last term decides between items at the same distance
            const score = along - to.length / 2 + 3 * gap + offset / 1000 + (view(i) === view(current) ? 0 : 100000);
            if (gap <= Math.max(0, along - (from.length + to.length) / 2) && score < bestScore) {
                best = i;
                bestScore = score;
            }
        }
        return best;
    }
    function focusItem(item) {
        item.forceActiveFocus(Qt.TabFocusReason);
    }
    // the item that had the focus last, or the one nearest to its place
    function enter() {
        const all = items();
        if (all.length === 0) return;
        if (all.includes(last)) {
            focusItem(last);
            return;
        }
        const distance = i => { const c = center(i); return Math.hypot(c.x - lastCenter.x, c.y - lastCenter.y); };
        focusItem(all.reduce((a, b) => distance(b) < distance(a) ? b : a));
    }
    // first or last item from the top left
    function enterEnd(atEnd) {
        endWanted(atEnd);
        const place = i => { const c = center(i); return c.y * 10000 + c.x; };
        const all = items().sort((a, b) => place(a) - place(b));
        if (all.length > 0) focusItem(atEnd ? all[all.length - 1] : all[0]);
        return all.length > 0;
    }
    // Tab: to the next stop of the window; in a list on its own, to the next item
    function tab(current, forward) {
        let stop = group.nextItemInFocusChain(forward);
        // widgets without entries have nothing to show the focus on
        const first = stop;
        while (stop && stop !== group && stop.isKeyGroup === true && stop.items().length === 0) {
            stop = stop.nextItemInFocusChain(forward);
            if (stop === first) return false;
        }
        if (stop && stop !== group && stop.isKeyItem !== true) {
            stop.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason);
            return true;
        }
        const next = current ? nearest(current, 0, forward ? 1 : -1) : null;
        if (next) focusItem(next);
        else return enterEnd(!forward);
        return true;
    }

    function handle(event) {
        const step = {
            [Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0], [Qt.Key_Up]: [0, -1], [Qt.Key_Down]: [0, 1]
        }[event.key];
        const isTab = event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab;
        if (!step && !isTab) return;
        const forward = step ? step[0] + step[1] > 0 : event.key === Qt.Key_Tab;
        const current = items().find(i => i.activeFocus) ?? null;
        const leaves = step !== undefined && leave === (step[0] ? KeyGroup.Horizontal : KeyGroup.Vertical);
        if (isTab) {
            event.accepted = tab(current, forward);
        } else if (!current) {
            event.accepted = enterEnd(!forward) || (leaves && tab(null, forward));
        } else {
            const next = nearest(current, step[0], step[1]);
            if (next) focusItem(next);
            else if (leaves) tab(null, forward);
            // in a panel also without an item in that direction: Plasma would move on to another widget
            event.accepted = next !== null || leave !== KeyGroup.Never;
        }
    }

    function inside(item) {
        for (let p = item; p; p = p.parent) if (p === content) return true;
        return false;
    }
    // an entry with the focus went away (closed window, removed program): go on at its place
    function restore() {
        if (!inside(last)) enter();
    }
    Connections {
        target: group.Window.window
        function onActiveFocusItemChanged() {
            const now = group.items().find(i => i.activeFocus);
            if (now) {
                group.last = now;
                group.lastCenter = group.center(now);
            } else if (group.holdsFocus) {
                Qt.callLater(group.restore);
            }
            group.holdsFocus = now !== undefined;
        }
    }
}
