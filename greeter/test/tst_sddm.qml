// SPDX-License-Identifier: GPL-2.0-or-later
// Keyboard handling of the SDDM theme with mock SDDM objects; run with greeter/test-keys.sh.
import QtQuick
import QtTest

Item {
    id: top
    width: 1280; height: 800
    property var logins: []

    QtObject {
        id: sddm
        property string hostName: "host"
        property bool canSuspend: true
        property bool canHibernate: true
        property bool canReboot: true
        property bool canPowerOff: true
        signal loginFailed()
        signal loginSucceeded()
        signal informationMessage(string message)
        function login(user, password, session) { top.logins.push([user, password, session]); }
        function suspend() {}
        function hibernate() {}
        function reboot() {}
        function powerOff() {}
    }
    QtObject {
        id: keyboard
        property bool capsLock: false
        property var layouts: []
        property int currentLayout: 0
    }
    QtObject { id: config; property string background: ""; property string hostName: "" }
    ListModel { id: userModel; property string lastUser: "user" }
    ListModel { id: sessionModel; property int lastIndex: 1 }

    Component.onCompleted: {
        for (let i = 0; i < 40; ++i) sessionModel.append({ name: "Session " + i });
        loader.source = "sddm/Main.qml";
    }
    Loader { id: loader; anchors.fill: parent; focus: true }

    TestCase {
        name: "Sddm"; when: windowShown && loader.status === Loader.Ready

        function find(item, matches) {
            if (matches(item)) return item;
            for (let i = 0; i < item.children.length; ++i) {
                const r = find(item.children[i], matches);
                if (r) return r;
            }
            return null;
        }
        function field() { return find(loader.item, i => i.passwordCharacter !== undefined && i.echoMode !== undefined); }
        function menu() { return find(loader.item, i => i.anchorItem !== undefined && i.entries !== undefined); }

        function test_1_tab_cycle() {
            const f = field();
            tryVerify(() => f.activeFocus);
            for (let i = 0; i < 3; ++i) {
                keyClick(Qt.Key_Tab);
                verify(!f.activeFocus);
            }
            keyClick(Qt.Key_Tab);
            verify(f.activeFocus, "three buttons, then the input again");
            keyClick(Qt.Key_Tab);
            keyClick(Qt.Key_Backtab);
            verify(f.activeFocus, "Shift+Tab returns to the input");
            f.clear();
            keyClick(Qt.Key_X);
            compare(f.text, "x");
        }
        function test_2_menu_starts_at_the_session() {
            loader.item.openOptions();
            const m = menu();
            verify(m.visible);
            compare(m.entries[m.current].text, "Session 1");
            keyClick(Qt.Key_Return);
            compare(loader.item.sessionIndex, 1);
        }
        function test_3_long_menu_stays_on_screen() {
            loader.item.openOptions();
            const m = menu();
            const view = find(m, i => i.contentY !== undefined);
            keyClick(Qt.Key_Tab);
            verify(m.activeFocus, "Tab stays in the menu");
            keyClick(Qt.Key_Up);
            keyClick(Qt.Key_Up);
            compare(m.current, m.entries.length - 1);
            const panel = view.parent;
            verify(panel.y >= 0 && panel.y + panel.height <= m.height);
            fuzzyCompare(view.contentY + view.height, view.contentHeight, 1);
            keyClick(Qt.Key_Escape);
            verify(!m.visible);
        }
        function test_4_long_menu_opens_at_the_checked_entry() {
            const m = menu(), view = find(m, i => i.contentY !== undefined), before = m.entries;
            m.entries = Array.from({ length: 80 }, (_, i) => ({ type: "radio", text: "Entry " + i, checked: i === 60 }));
            m.open(field(), true);
            compare(m.current, 60);
            const row = view.contentHeight / 80;
            verify(view.contentY > 0 && view.contentY <= 60 * row && 61 * row <= view.contentY + view.height);
            m.close();
            m.entries = before;
        }
        function test_5_login() {
            const f = field();
            f.clear();
            keyClick(Qt.Key_U);
            keyClick(Qt.Key_Return);
            keyClick(Qt.Key_P);
            keyClick(Qt.Key_Return);
            compare(top.logins, [["u", "p", 1]]);
        }
    }
}
