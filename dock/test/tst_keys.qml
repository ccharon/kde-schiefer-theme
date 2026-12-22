// SPDX-License-Identifier: GPL-2.0-or-later
// Keyboard focus of the dock widgets (KeyGroup, KeyItem) and of the lists in a drawer (EntryRow, Subpanel).
import QtQuick
import QtQuick.Layouts
import QtTest

Item {
    id: bench
    width: 600
    height: 400
    property var log: []

    component Cell: Rectangle {
        id: cell
        property string name
        property alias key: key
        width: 40; height: 20
        KeyItem {
            id: key
            name: cell.name
            hasMenu: true
            onActivated: modifiers => bench.log.push([cell.name, modifiers])
            onMenuRequested: bench.log.push([cell.name, "menu"])
        }
    }
    // two widgets of a horizontal panel, a grid of four and a pair on top of each other
    Item {
        id: one
        width: 100; height: 50
        KeyGroup { id: oneKeys; content: one; leave: KeyGroup.Horizontal }
        Keys.onPressed: event => oneKeys.handle(event)
        Cell { id: a1; name: "a1" }
        Cell { id: a2; name: "a2"; x: 50 }
        Cell { id: a3; name: "a3"; y: 25 }
        Cell { id: a4; name: "a4"; x: 50; y: 25 }
    }
    Item {
        id: two
        x: 110
        width: 100; height: 50
        KeyGroup { id: twoKeys; content: two; leave: KeyGroup.Horizontal }
        Keys.onPressed: event => twoKeys.handle(event)
        // slightly off center, as the tab of a drawer over its icon
        Cell { id: b1; name: "b1"; x: 3 }
        Cell { id: b2; name: "b2"; y: 25 }
    }
    // widgets in a row, the middle one without entries
    Item {
        id: left
        x: 300; width: 50; height: 20
        KeyGroup { id: leftKeys; content: left; leave: KeyGroup.Horizontal }
        Keys.onPressed: event => leftKeys.handle(event)
        Cell { id: c1; name: "c1" }
    }
    Item {
        id: empty
        x: 350; width: 50; height: 20
        KeyGroup { id: emptyKeys; content: empty; leave: KeyGroup.Horizontal }
        Keys.onPressed: event => emptyKeys.handle(event)
    }
    // icon box with its menu button: a small button at the left above wide rows
    Item {
        id: box
        x: 400; width: 200; height: 160
        KeyGroup { id: boxKeys; content: box; leave: KeyGroup.Horizontal }
        Keys.onPressed: event => boxKeys.handle(event)
        Cell { id: d0; name: "d0"; width: 20 }
        Cell { id: d1; name: "d1"; y: 24; width: 200; height: 40 }
        Cell { id: d2; name: "d2"; y: 66; width: 200; height: 40 }
        Cell { id: d3; name: "d3"; y: 108; width: 200; height: 40 }
    }
    // scrolled well with a heading between two sections, below a button
    Item {
        id: well
        x: 400; y: 200; width: 200; height: 120
        KeyGroup { id: wellKeys; content: well }
        Keys.onPressed: event => wellKeys.handle(event)
        Cell { id: e0; name: "e0"; width: 20 }
        Flickable {
            id: wellView
            y: 24; width: 200; height: 80
            contentHeight: 300; contentY: 100
            clip: true
            Cell { id: e1; name: "e1"; width: 200; height: 40; y: 0 }
            Cell { id: e2; name: "e2"; width: 200; height: 40; y: 42 }
            Cell { id: e3; name: "e3"; width: 200; height: 40; y: 130 }
        }
    }
    // a list whose entries come and go
    Subpanel {
        id: panel
        y: 100
        title: "List"
        contentWidth: 200
        contentHeight: column.implicitHeight
        ColumnLayout {
            id: column
            anchors.fill: parent
            Repeater {
                id: rows
                model: ListModel { id: entries }
                delegate: EntryRow {
                    required property string label
                    text: label
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: event => bench.log.push([label, event.button, event.modifiers])
                }
            }
        }
    }

    // opened with the keyboard: the first row gets the focus once the list has rows
    Window {
        id: popup
        width: 250; height: 200
        Subpanel {
            id: listPanel
            title: "Folder"
            contentWidth: 200
            contentHeight: 100
            onEndWanted: atEnd => {
                if (atEnd) list.positionViewAtEnd(); else list.positionViewAtBeginning();
                list.forceLayout();
            }
            ListView {
                id: list
                anchors.fill: parent
                keyNavigationEnabled: false
                currentIndex: -1
                model: ListModel { id: files }
                delegate: EntryRow {
                    required property string label
                    width: 200; height: 30
                    text: label
                    required property int index
                    onClicked: bench.log.push([label])
                    onKeyFocused: list.positionViewAtIndex(index, ListView.Contain)
                }
            }
        }
    }

    TestCase {
        name: "keys"
        when: windowShown

        function focused() {
            for (const c of [a1, a2, a3, a4, b1, b2, c1, d0, d1, d2, d3, e0, e1, e2, e3]) if (c.key.activeFocus) return c.name;
            for (let i = 0; i < rows.count; ++i) {
                const key = Array.from(rows.itemAt(i).children).find(c => c.isKeyItem === true);
                if (key.activeFocus) return rows.itemAt(i).label;
            }
            return "";
        }
        function press(key, modifiers) {
            keyClick(key, modifiers ?? Qt.NoModifier);
            return focused();
        }
        function init() {
            bench.log = [];
            entries.clear();
            ["first", "second", "third"].forEach(l => entries.append({ label: l }));
            waitForRendering(panel);
        }

        function test_arrows_and_panel() {
            a1.key.forceActiveFocus();
            compare(press(Qt.Key_Right), "a2");
            compare(press(Qt.Key_Down), "a4");
            compare(press(Qt.Key_Left), "a3");
            compare(press(Qt.Key_Down), "a3", "nothing below");
            compare(press(Qt.Key_Up), "a1");
            press(Qt.Key_Right);
            compare(press(Qt.Key_Right), "b1", "on to the next widget");
            compare(press(Qt.Key_Down), "b2");
            compare(press(Qt.Key_Left), "a2", "back to where the focus was");
        }
        function test_tab_takes_widgets() {
            a4.key.forceActiveFocus();
            verify(["b1", "b2"].includes(press(Qt.Key_Tab)));
            compare(press(Qt.Key_Backtab), "a4");
        }
        function test_activate_and_menu() {
            a2.key.forceActiveFocus();
            press(Qt.Key_Return);
            press(Qt.Key_Space, Qt.ShiftModifier);
            press(Qt.Key_Menu);
            press(Qt.Key_F10, Qt.ShiftModifier);
            compare(bench.log, [["a2", Qt.NoModifier], ["a2", Qt.ShiftModifier], ["a2", "menu"], ["a2", "menu"]]);
        }
        function test_hidden_and_disabled_are_skipped() {
            a1.key.forceActiveFocus();
            a2.visible = false;
            a3.enabled = false;
            compare(press(Qt.Key_Down), "a1");
            a2.visible = true;
            a3.enabled = true;
        }
        function test_list() {
            panel.forceActiveFocus();
            compare(press(Qt.Key_Down), "first");
            compare(press(Qt.Key_Down), "second");
            press(Qt.Key_Return);
            press(Qt.Key_Menu);
            compare(bench.log, [["second", Qt.LeftButton, Qt.NoModifier], ["second", Qt.RightButton, Qt.NoModifier]]);
        }
        function test_button_above_wide_rows() {
            d0.key.forceActiveFocus();
            compare(press(Qt.Key_Down), "d1");
            compare(press(Qt.Key_Down), "d2");
            compare(press(Qt.Key_Up), "d1");
            compare(press(Qt.Key_Up), "d0");
        }
        function test_scrolled_well() {
            e3.key.forceActiveFocus();
            compare(press(Qt.Key_Up), "e2");
            compare(press(Qt.Key_Up), "e1");
            wellView.contentY = 0;      // the icon box scrolls to the entry with the focus
            compare(press(Qt.Key_Up), "e0");
        }
        function test_empty_widget_is_passed() {
            c1.key.forceActiveFocus();
            verify(press(Qt.Key_Right).startsWith("d"));
            compare(press(Qt.Key_Left), "c1");
            emptyKeys.forceActiveFocus();
            verify(press(Qt.Key_Right).startsWith("d"));
        }
        function test_long_list() {
            const row = () => {
                for (let i = 0; i < files.count; ++i)
                    if (Array.from(list.itemAtIndex(i)?.children ?? []).some(c => c.isKeyItem === true && c.activeFocus)) return i;
                return -1;
            };
            files.clear();
            for (let i = 0; i < 60; ++i) files.append({ label: "file " + i });
            for (let round = 0; round < 2; ++round) {
                listPanel.openedByKey = true;
                popup.show();
                popup.requestActivate();
                tryVerify(() => !listPanel.openedByKey, 2000);
                tryVerify(() => row() === 0, 1000);
                for (let i = 1; i <= 20; ++i) keyClick(Qt.Key_Down);
                compare(row(), 20);
                popup.close();
            }
            popup.show();
            popup.requestActivate();
            waitForRendering(listPanel);
            listPanel.forceActiveFocus();
            keyClick(Qt.Key_Down);
            keyClick(Qt.Key_Backtab);
            compare(row(), 59);
            keyClick(Qt.Key_Tab);
            compare(row(), 0);
            popup.close();
            files.clear();
        }
        function test_opened_by_key() {
            files.clear();
            listPanel.openedByKey = true;
            popup.show();
            popup.requestActivate();
            waitForRendering(listPanel);
            ["one", "two", "three"].forEach(l => files.append({ label: l }));
            tryVerify(() => !listPanel.openedByKey, 2000);
            const row = () => [0, 1, 2].find(i => Array.from(list.itemAtIndex(i).children).some(c => c.isKeyItem === true && c.activeFocus));
            compare(row(), 0);
            keyClick(Qt.Key_Down);
            keyClick(Qt.Key_Down);
            compare(row(), 2);
            keyClick(Qt.Key_Return);
            compare(bench.log, [["three"]]);
            popup.close();
        }
        function test_removed_entry() {
            panel.forceActiveFocus();
            press(Qt.Key_Down);
            press(Qt.Key_Down);
            entries.remove(1);
            tryVerify(() => ["first", "third"].includes(focused()), 1000);
        }
    }
}
