/*
 * Motif popup menu: raised panel, items with a raised highlight (like XmMenuShell),
 * radio items as diamonds. Covers the whole screen as a layer; a click outside closes it.
 *   entries: [{type: "title"|"radio"|"item"|"sep", text, checked, enabled, action}]
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick

Item {
    id: menu
    required property Pal pal
    property var entries: []
    property int current: -1
    visible: false
    z: 100

    property Item anchorItem: null
    property bool below: false          // option menus open downward, button menus upward
    function open(anchor, openBelow) {
        anchorItem = anchor;
        below = openBelow === true;
        current = entries.findIndex(e => e.type === "radio" && e.checked);
        if (!selectable(current)) current = next(-1, 1);
        visible = true;
        forceActiveFocus();
        // rows get their places only when the menu is laid out
        col.forceLayout();
        view.reveal(rows.itemAt(current));
    }
    function close() { visible = false; closed(); }
    signal closed()
    function selectable(i) { const e = entries[i]; return e && (e.type === "radio" || e.type === "item") && e.enabled !== false; }
    function next(i, d) {
        for (let k = 0; k < entries.length; ++k) {
            i = (i + d + entries.length) % entries.length;
            if (selectable(i)) return i;
        }
        return -1;
    }
    function trigger(i) { if (!selectable(i)) return; const a = entries[i].action; close(); if (a) a(); }

    Keys.onPressed: e => {
        if (e.key === Qt.Key_Escape) { close(); e.accepted = true; }
        else if (e.key === Qt.Key_Down) { current = next(current, 1); e.accepted = true; }
        else if (e.key === Qt.Key_Up) { current = next(current, -1); e.accepted = true; }
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { trigger(current); e.accepted = true; }
        // the focus stays in the open menu
        else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) e.accepted = true;
    }

    MouseArea { anchors.fill: parent; onPressed: menu.close() }

    Bevel {
        id: panel
        base: menu.pal.bg
        // above the button by default (buttons sit at the bottom), otherwise below; follows the panel size
        readonly property point at: menu.visible && menu.anchorItem ? menu.anchorItem.mapToItem(menu, 0, 0) : Qt.point(0, 0)
        x: Math.max(0, Math.min(menu.width - width, at.x))
        readonly property real up: at.y - height - 2
        readonly property real down: at.y + (menu.anchorItem ? menu.anchorItem.height : 0) + 2
        y: Math.max(0, Math.min(menu.height - height, menu.below ? (down + height <= menu.height ? down : up) : (up >= 0 ? up : down)))
        width: col.width + 4
        height: Math.min(col.height + 4, menu.height)
        MouseArea { anchors.fill: parent }       // clicks on the panel do not close it
        Flickable {
            id: view
            anchors.fill: parent
            anchors.margins: 2
            clip: contentHeight > height
            interactive: clip
            boundsBehavior: Flickable.StopAtBounds
            contentHeight: col.height
            function reveal(item) {
                if (!item) return;
                contentY = Math.max(0, Math.max(item.y + item.height - height, Math.min(contentY, item.y)));
            }
            Column {
                id: col
                width: Math.max(10 * menu.pal.u, implicitW, menu.below && menu.anchorItem ? menu.anchorItem.width - 4 : 0)
                readonly property real implicitW: Math.max(0, ...Array.from(children, c => c.implicitWidth))
                Repeater {
                    id: rows
                    model: menu.entries
                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool sel: menu.current === index
                        width: col.width
                        height: modelData.type === "sep" ? 6 : Math.round(menu.pal.u * 1.5)
                        implicitWidth: txt.implicitWidth + 3 * menu.pal.u
                        onSelChanged: if (sel) view.reveal(row)
                        Etch { visible: row.modelData.type === "sep"; base: menu.pal.bg; width: parent.width - 4; x: 2; anchors.verticalCenter: parent.verticalCenter }
                        Bevel {
                            anchors.fill: parent
                            visible: row.sel
                            base: menu.pal.bg
                        }
                        // diamond (XmONE_OF_MANY_DIAMOND)
                        Item {
                            visible: row.modelData.type === "radio"
                            width: Math.round(menu.pal.u * 0.7); height: width
                            x: Math.round(menu.pal.u * 0.5); anchors.verticalCenter: parent.verticalCenter
                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.round(parent.width / Math.SQRT2); height: width; rotation: 45
                                color: row.modelData.checked ? menu.pal.edges(menu.pal.bg).select : menu.pal.bg
                                border.width: 2
                                border.color: row.modelData.checked ? menu.pal.edges(menu.pal.bg).bottom : menu.pal.edges(menu.pal.bg).top
                            }
                        }
                        Text {
                            textFormat: Text.PlainText
                            renderType: menu.pal.renderType
                            id: txt
                            x: row.modelData.type === "title" ? Math.round(menu.pal.u * 0.5) : 2 * menu.pal.u
                            anchors.verticalCenter: parent.verticalCenter
                            visible: row.modelData.type !== "sep"
                            text: row.modelData.text || ""
                            font.family: menu.pal.font.family
                            font.pointSize: menu.pal.font.pointSize
                            font.bold: row.modelData.type === "title"
                            color: menu.pal.fg
                            opacity: row.modelData.enabled === false ? 0.5 : 1
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: if (menu.selectable(row.index)) menu.current = row.index
                            onClicked: menu.trigger(row.index)
                        }
                    }
                }
            }
        }
    }
}
