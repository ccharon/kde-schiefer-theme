// SPDX-License-Identifier: GPL-2.0-or-later
// Keyboard handling of the lock screen with a mock authenticator; run with greeter/test-keys.sh.
import QtQuick
import QtTest

Item {
    id: root
    width: 1280; height: 800
    property bool debug: false
    property string notification
    signal clearPassword()
    signal notificationRepeated()
    property bool viewVisible: false
    property var responded: []

    QtObject {
        id: authenticator
        property bool graceLocked: false
        property bool hadPrompt: true
        property string infoMessage
        property string errorMessage
        property string promptText
        signal failed(int kind)
        signal succeeded()
        signal promptForSecretChanged(string msg)
        signal promptChanged(string msg)
        function startAuthenticating() {}
        function respond(p) { root.responded.push(p); }
    }
    QtObject { id: config; property bool showMediaControls: false }

    SchieferLock { id: lock; anchors.fill: parent }

    TestCase {
        name: "Lock"; when: windowShown

        function findField() {
            function walk(it) {
                if (it.echoMode !== undefined && it.passwordCharacter !== undefined) return it;
                for (let i = 0; i < it.children.length; ++i) {
                    const r = walk(it.children[i]);
                    if (r) return r;
                }
                return null;
            }
            return walk(lock);
        }

        function test_1_first_key_wakes() {
            const f = findField();
            verify(f);
            keyClick(Qt.Key_A);
            wait(50);
            compare(f.text, "a");
            verify(f.visible);
        }
        function test_2_escape_then_type() {
            const f = findField();
            keyClick(Qt.Key_Escape);
            wait(50);
            compare(f.text, "", "Escape discards the input");
            keyClick(Qt.Key_X);
            wait(50);
            verify(f.visible, "typing after Escape wakes the dialog");
            compare(f.text, "x");
        }
        function test_3_enter_unlocks() {
            keyClick(Qt.Key_Return);
            wait(50);
            compare(root.responded, ["x"]);
        }
        function test_4_failed_then_retry() {
            const f = findField();
            authenticator.failed(0);
            wait(50);
            verify(root.notification !== "");
            wait(3200);
            compare(f.text, "", "the field is cleared after the grace time");
            verify(f.enabled);
            verify(f.activeFocus);
        }
        function test_5_tab_leaves_and_returns() {
            const f = findField();
            keyClick(Qt.Key_A);
            keyClick(Qt.Key_Tab);
            verify(!f.activeFocus);
            keyClick(Qt.Key_Backtab);
            verify(f.activeFocus, "Shift+Tab returns to the input");
            keyClick(Qt.Key_B);
            compare(f.text, "ab");
            // how many buttons are visible depends on the machine
            let steps = 0;
            do { keyClick(Qt.Key_Tab); ++steps; } while (!f.activeFocus && steps < 10);
            verify(f.activeFocus, "Tab cycles back to the input");
            verify(steps > 1);
        }
    }
}
