/*
 * Schiefer login (SDDM) after the CDE login (dtlogin): pattern backdrop, dialog with the
 * greeting, one field that first asks for the user name and then for the password, a picture
 * panel with the emblem on the left that shows the user picture once the name is known.
 * The name field starts with the last logged-in user (SDDM RememberLastUser) or the only
 * user; "Start Over" empties it.
 * Options: session, keyboard layout, sleep, restart, shut down.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import "kit"
import "kit/T.js" as T
import "backdrops/twill.js" as Twill

Item {
    id: root
    width: 1600
    height: 900

    Pal {
        id: pal
        bg: root.color(config.dialogColor, "#bec2d3")
        field: root.color(config.fieldColor, "#e2e5ed")
        active: root.color(config.activeColor, "#60729e")
        activeText: root.color(config.activeTextColor, "#ffffff")
        fg: root.color(config.textColor, "#000000")
        fieldText: root.color(config.fieldTextColor, fg)
        alert: root.color(config.alertColor, "#a02828")
        fontPoints: Number(config.fontSize) || 0
    }

    property string stage: "user"             // "user" | "pass" | "busy"
    property string userName: ""
    property string message: ""
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    readonly property string host: (config.hostName && config.hostName !== "") ? config.hostName : (sddm.hostName || sysHost)
    property string sysHost: ""

    // host name from KCoreAddons if present (SDDM must not fail without KDE modules)
    Component.onCompleted: {
        try {
            const u = Qt.createQmlObject('import org.kde.coreaddons as K; K.KUser {}', root);
            sysHost = u.host || "";
        } catch (e) {}
        Qt.callLater(() => askName(userModel.lastUser || (users.length === 1 ? users[0] : "")));
    }


    // collect user names, full names and pictures; added in one batch, since directories with
    // enumeration can list thousands of users
    property var users: []
    property var userInfo: Object.create(null)
    property var pendingUsers: []
    Instantiator {
        model: userModel
        delegate: QtObject {
            required property int index
            required property string name
            required property string realName
            required property string homeDir
            required property string icon
            Component.onCompleted: {
                root.pendingUsers.push({ index: index, name: name, realName: realName,
                                         icon: root.ownPicture(icon, homeDir) ? icon : "" });
                Qt.callLater(root.addPendingUsers);
            }
        }
    }
    function addPendingUsers() {
        const u = users.slice();
        const info = Object.assign(Object.create(null), userInfo);
        for (const p of pendingUsers) {
            u[p.index] = p.name;
            info[p.name] = { realName: p.realName, icon: p.icon };
        }
        pendingUsers = [];
        users = u.filter(x => x !== undefined);
        userInfo = info;
    }
    // Full name and picture only where Breeze would list the users anyway, so the panel tells
    // no more about an account than the default theme does.
    readonly property bool showUserInfo: userModel.hasOwnProperty("disableAvatarsThreshold")
        && userModel.count > 0 && userModel.count <= userModel.disableAvatarsThreshold
        && (!userModel.hasOwnProperty("containsAllUsers") || userModel.containsAllUsers)
    readonly property var currentInfo: (showUserInfo ? userInfo[userName] : undefined) ?? ({ realName: "", icon: "" })
    // SDDM falls back to the generic face <dir>/.face.icon; only ~/.face.icon may carry that file name
    function ownPicture(icon, homeDir) {
        if (!icon) return false;
        const path = icon.replace(/^file:\/\//, "");
        return !path.endsWith("/.face.icon") || path === homeDir + "/.face.icon" || path === homeDir.replace(/\/+$/, "") + "/.face.icon";
    }
    property var sessions: []
    Instantiator {
        model: sessionModel
        delegate: QtObject {
            required property int index
            required property string name
            Component.onCompleted: { const s = root.sessions.slice(); s[index] = name; root.sessions = s; }
        }
    }

    // stage "user": the field asks for the name, prefilled and selected so that typing replaces it
    function askName(n) {
        stage = "user";
        userName = "";
        field.text = n;
        field.input.selectAll();
        field.grab();
    }
    function proceed() {
        if (stage === "user") {
            const n = field.text.trim();
            if (n === "") return;
            userName = n;
            message = "";
            stage = "pass";
            field.clear();
            field.grab();
        } else if (stage === "pass") {
            stage = "busy";
            message = "";
            sddm.login(userName, field.text, sessionIndex);
        }
    }
    function startOver() {
        message = "";
        askName("");
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.message = T.t("Anmeldung fehlgeschlagen. Bitte erneut versuchen.", "Login incorrect. Please try again.");
            root.askName(root.userName);
        }
        function onLoginSucceeded() { root.message = ""; }
        function onInformationMessage(msg) { root.message = msg; }
    }

    // An empty or missing background file gives twill in backgroundColor. The SDDM settings page deletes the
    // previous image when it sets or clears one, even the tile of the Schiefer settings outside the theme.
    // Built as XPM text: a Canvas resamples at fractional scales.
    // Qt.color throws on a hand-edited value it cannot parse; the fallback keeps the dialog readable
    function color(value, fallback) {
        try { return value ? Qt.color(value) : fallback; } catch (e) { return fallback; }
    }
    readonly property color backdropColor: color(config.backgroundColor, "#8fa3bf")
    function twillUrl() {
        const c = root.backdropColor;
        const levels = Twill.ramp8(Math.round(c.r * 255), Math.round(c.g * 255), Math.round(c.b * 255));
        const lines = [Twill.width + " " + Twill.height + " 6 1"];
        for (let lv = 0; lv < 6; ++lv) {
            lines.push(lv + " c #" + levels[lv].map(v => v.toString(16).padStart(2, "0")).join(""));
        }
        for (let y = 0; y < Twill.height; ++y) {
            lines.push(Twill.levels.substr(y * Twill.width, Twill.width));
        }
        const xpm = "/* XPM */\nstatic char *twill[] = {\n\"" + lines.join("\",\n\"") + "\"\n};\n";
        return "data:image/x-xpixmap," + encodeURIComponent(xpm);
    }

    // pattern backdrop like the desktop (twill): one tile texel is round(dpr) device pixels,
    // as in the backdrop plugin; a plain Image.Tile would stretch it to the fractional dpr.
    Rectangle { anchors.fill: parent; color: root.backdropColor }
    Image {
        id: backdrop
        readonly property real dpr: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
        readonly property real k: dpr / Math.max(1, Math.round(dpr))
        readonly property url wanted: config.background ? Qt.resolvedUrl(config.background) : ""
        property bool missing: false
        width: parent.width * k
        height: parent.height * k
        scale: 1 / k
        transformOrigin: Item.TopLeft
        source: missing || wanted.toString() === "" ? root.twillUrl() : wanted
        onStatusChanged: if (status === Image.Error && !missing) {
            console.warn("Schiefer: backdrop missing, drawing twill instead:", wanted);
            missing = true;
        }
        fillMode: Image.Tile
        smooth: false
        visible: status === Image.Ready
    }

    Panel {
        id: dialog
        pal: pal
        anchors.centerIn: parent
        padding: Math.round(pal.u * 0.5)

        RowLayout {
            spacing: Math.round(pal.u * 0.5)

            Logo {
                pal: pal
                image: config.logo || ""
                face: root.stage !== "user" ? root.currentInfo.icon : ""
                caption: root.stage === "user" ? ""
                         : (root.currentInfo.realName && root.currentInfo.realName !== root.userName
                            ? root.currentInfo.realName + " (" + root.userName + ")" : root.userName)
                Layout.fillHeight: true
                Layout.preferredWidth: 14 * pal.u
                // dropped on screens too narrow for the whole dialog
                visible: root.width >= 48 * pal.u
            }

            ColumnLayout {
                id: body
                spacing: Math.round(pal.u * 0.5)
                Layout.preferredWidth: 28 * pal.u
                Layout.fillHeight: true
                Layout.margins: Math.round(pal.u * 0.5)

                Text {
                    textFormat: Text.PlainText
                    renderType: pal.renderType
                    Layout.fillWidth: true
                    Layout.topMargin: Math.round(pal.u * 0.5)
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: T.t("Willkommen auf Rechner ", "Welcome to ") + root.host
                    color: pal.fg
                    font.family: pal.font.family
                    font.pixelSize: Math.round(pal.u * 1.3)
                }
                Text {
                    textFormat: Text.PlainText
                    renderType: pal.renderType
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    visible: text !== ""
                    text: config.subtitle || ""
                    font: pal.font
                    color: pal.fg
                    opacity: 0.8
                }
                Item { Layout.fillHeight: true; Layout.minimumHeight: Math.round(pal.u * 0.5) }

                // prompt and field, as in dtlogin one after the other
                ColumnLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Math.round(pal.u * 0.25)
                    Text {
                        textFormat: Text.PlainText
                        renderType: pal.renderType
                        font: pal.font
                        color: pal.fg
                        text: root.stage === "user" ? T.t("Bitte Benutzernamen eingeben", "Please enter your user name")
                                                    : T.t("Bitte Passwort eingeben", "Please enter your password")
                    }
                    MField {
                        id: field
                        pal: pal
                        password: root.stage !== "user"
                        enabled: root.stage !== "busy"
                        Layout.preferredWidth: 18 * pal.u
                        onAccepted: root.proceed()
                        input.Keys.onEscapePressed: root.startOver()
                        onAltPressed: e => root.mnemonic(e)
                        KeyNavigation.tab: okButton
                    }
                }
                // message line: errors, Caps Lock, login in progress
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.minimumHeight: pal.u
                    Layout.maximumWidth: 28 * pal.u
                    spacing: Math.round(pal.u / 2)
                    Lamp { pal: pal; busy: root.stage === "busy"; visible: busy; Layout.alignment: Qt.AlignVCenter }
                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        Layout.maximumWidth: 28 * pal.u
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                        renderType: pal.renderType
                        font: pal.font
                        color: root.message !== "" ? pal.alert : pal.fg
                        text: {
                            const parts = [];
                            if (root.stage === "busy") parts.push(T.t("Anmeldung läuft …", "Logging in …"));
                            if (root.message !== "") parts.push(root.message);
                            if (keyboard.capsLock) parts.push(T.t("Feststelltaste ist aktiv", "Caps Lock is on"));
                            return parts.join("  ·  ");
                        }
                    }
                }

                // buttons spread over the width like in dtlogin
                RowLayout {
                    id: buttons
                    Layout.fillWidth: true
                    spacing: 0
                    Item { Layout.fillWidth: true }
                    MButton { id: okButton; pal: pal; text: T.t("&OK", "&OK"); isDefault: true; enabled: root.stage !== "busy"; onClicked: root.proceed(); Layout.preferredWidth: 7 * pal.u; KeyNavigation.tab: againButton }
                    Item { Layout.fillWidth: true }
                    MButton { id: againButton; pal: pal; text: T.t("&Neu beginnen", "&Start Over"); enabled: root.stage !== "busy"; onClicked: root.startOver(); Layout.preferredWidth: 7 * pal.u; KeyNavigation.tab: optButton }
                    Item { Layout.fillWidth: true }
                    MButton { id: optButton; pal: pal; text: T.t("O&ptionen …", "O&ptions …"); enabled: root.stage !== "busy"; onClicked: root.openOptions(); Layout.preferredWidth: 7 * pal.u; KeyNavigation.tab: field.input }
                    Item { Layout.fillWidth: true }
                }
            }

        }
    }

    function openOptions() {
        const e = [{ type: "title", text: T.t("Sitzung", "Session") }];
        for (let i = 0; i < sessions.length; ++i) {
            const idx = i;
            e.push({ type: "radio", text: sessions[i], checked: i === sessionIndex, action: () => { root.sessionIndex = idx; } });
        }
        if (keyboard.layouts.length > 1) {
            e.push({ type: "sep" }, { type: "title", text: T.t("Tastatur", "Keyboard") });
            for (let i = 0; i < keyboard.layouts.length; ++i) {
                const idx = i;
                e.push({ type: "radio", text: keyboard.layouts[i].longName, checked: i === keyboard.currentLayout, action: () => { keyboard.currentLayout = idx; } });
            }
        }
        e.push({ type: "sep" });
        if (sddm.canSuspend) e.push({ type: "item", text: T.t("Bereitschaft", "Suspend"), action: () => sddm.suspend() });
        if (sddm.canHibernate) e.push({ type: "item", text: T.t("Ruhezustand", "Hibernate"), action: () => sddm.hibernate() });
        e.push({ type: "item", text: T.t("Neu starten", "Restart"), enabled: sddm.canReboot, action: () => sddm.reboot() });
        e.push({ type: "item", text: T.t("Herunterfahren", "Shut Down"), enabled: sddm.canPowerOff, action: () => sddm.powerOff() });
        menu.entries = e;
        menu.open(optButton);
    }

    MMenu {
        id: menu
        pal: pal
        anchors.fill: parent
        onClosed: field.grab()
    }

    // Alt+letter triggers the button with this mnemonic (Motif always shows them)
    Keys.onPressed: e => mnemonic(e)
    function mnemonic(e) {
        if (!(e.modifiers & Qt.AltModifier) || menu.visible) return;
        const c = e.text.toLowerCase() || String.fromCharCode(e.key).toLowerCase();
        for (const b of [okButton, againButton, optButton]) {
            if (b.enabled && b.mnemonic === c) { b.clicked(); e.accepted = true; return; }
        }
    }
}
