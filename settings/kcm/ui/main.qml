// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: root

    implicitWidth: Kirigami.Units.gridUnit * 40
    implicitHeight: Kirigami.Units.gridUnit * 36

    readonly property var pages: ["colors", "controls", "windows", "desktop", "dock", "login"]

    function showPage() {
        const i = pages.indexOf(kcm.page);
        if (i >= 0) {
            tabs.currentIndex = i;
        }
    }

    Component.onCompleted: showPage()

    Connections {
        target: kcm
        function onPageChanged() { root.showPage() }
    }

    header: ColumnLayout {
        spacing: 0

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            position: Kirigami.InlineMessage.Position.Header
            type: Kirigami.MessageType.Warning
            visible: !kcm.plasmaRunning
            text: i18n("Plasma is not running. Settings for the desktop, the panels and the backdrop cannot be read or changed.")
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            position: Kirigami.InlineMessage.Position.Header
            type: Kirigami.MessageType.Error
            visible: kcm.errors.length > 0
            text: kcm.errors.join("\n")
            actions: Kirigami.Action {
                text: i18n("Dismiss")
                icon.name: "dialog-close"
                onTriggered: kcm.dismissMessages()
            }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            position: Kirigami.InlineMessage.Position.Header
            type: Kirigami.MessageType.Information
            visible: kcm.notes.length > 0 && kcm.errors.length === 0
            text: kcm.notes.join("\n")
            actions: Kirigami.Action {
                text: i18n("Dismiss")
                icon.name: "dialog-close"
                onTriggered: kcm.dismissMessages()
            }
        }

        QQC2.TabBar {
            id: tabs
            Layout.fillWidth: true
            enabled: !kcm.busy

            QQC2.TabButton { text: i18n("Colors") }
            QQC2.TabButton { text: i18n("Controls") }
            QQC2.TabButton { text: i18n("Windows") }
            QQC2.TabButton { text: i18n("Desktop") }
            QQC2.TabButton { text: i18n("Dock") }
            QQC2.TabButton { text: i18n("Login") }
        }
    }

    StackLayout {
        currentIndex: tabs.currentIndex
        enabled: !kcm.busy
        opacity: kcm.busy ? 0.5 : 1

        ColorsPage {}
        ControlsPage {}
        WindowsPage {}
        DesktopPage {}
        DockPage {}
        LoginPage {}
    }

    QQC2.BusyIndicator {
        anchors.centerIn: parent
        running: kcm.busy
        visible: running
    }
}
