/*
 * One system tray entry (plasmoid or StatusNotifierItem) as a clickable icon
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami

Item {
    id: item

    required property var model
    required property int index
    required property var tray
    property int iconMargin: 0
    property bool interactive: true
    // open system tray popups at this icon instead of the bridge's popupAnchor
    property bool anchorSelf: false
    // called before activating; closing the holding list here would close the new popup too
    signal aboutToActivate()
    // after activating; opensPopup: a tray popup opens from the holding list, which must stay open for it
    signal activated(bool opensPopup)

    readonly property bool isPlasmoid: model?.itemType === "Plasmoid"
    readonly property var appletItem: isPlasmoid ? (model?.applet ?? null) : null
    // plasmoids keep changing their icon (volume, battery ...) and the model does not report it
    readonly property var iconSource: isPlasmoid
        ? (appletItem?.plasmoid?.icon || model?.decoration)
        : (model?.status === PlasmaCore.Types.NeedsAttentionStatus ? (model.AttentionIcon || model.AttentionIconName || model.decoration) : model?.decoration)
    readonly property string title: isPlasmoid
        ? (appletItem?.toolTipMainText || appletItem?.plasmoid?.title || model?.displayText || "")
        : (model?.ToolTipTitle || model?.displayText || "")
    readonly property string subTitle: (isPlasmoid ? appletItem?.toolTipSubText : model?.ToolTipSubTitle) ?? ""
    readonly property bool expanded: appletItem?.expanded ?? false

    // only for tools/screenshot.sh: SCHIEFER_DOCK_TRAY=<itemId> activates this entry on start
    Timer {
        interval: 2500
        running: item.interactive && !!item.model && item.model.itemId === item.tray.testItem
        onTriggered: item.activate()
    }

    // entries of a popup give the tray the panel anchor: plasmashell positions SNI menus after a D-Bus reply
    function activate() {
        const t = tray, plasmoid = isPlasmoid, applet = appletItem;
        const sni = model?.itemType === "StatusNotifier" ? model.DataEngineSource : "";
        const opens = plasmoid ? !expanded : !sni;
        aboutToActivate();
        if (anchorSelf) t.popupAnchor = item;
        const source = anchorSelf || interactive ? item : t.popupAnchor;
        if (plasmoid) t.togglePlasmoid(applet);
        else if (sni) t.activateSni(sni, source);
        else t.toggleTrayPopup();
        activated(opens);
    }
    function contextMenu() {
        const t = tray;
        const sni = model?.itemType === "StatusNotifier" ? model.DataEngineSource : "";
        aboutToActivate();
        if (anchorSelf) t.popupAnchor = item;
        const source = anchorSelf || interactive ? item : t.popupAnchor;
        if (sni) t.sniContextMenu(sni, source);
        else t.toggleTrayPopup();
        activated(!sni);
    }

    Kirigami.Icon {
        anchors.fill: parent
        anchors.margins: item.iconMargin
        source: item.iconSource || "application-x-executable"
        active: mouse.containsMouse || item.expanded
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: item.interactive
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => event.button === Qt.RightButton ? item.contextMenu() : item.activate()
        onWheel: wheel => {
            if (item.model?.itemType === "StatusNotifier") {
                const horizontal = wheel.angleDelta.x !== 0 && wheel.angleDelta.y === 0;
                item.tray.sniScroll(item.model.DataEngineSource, horizontal ? wheel.angleDelta.x : wheel.angleDelta.y, horizontal);
            }
        }
    }
    KeyItem {
        enabled: item.interactive
        name: item.title
        description: item.subTitle
        hasMenu: true
        onActivated: item.activate()
        onMenuRequested: item.contextMenu()
    }
    PlasmaCore.ToolTipArea {
        anchors.fill: parent
        mainText: item.title
        // Always escaped for applets that ask for plain text (clipboard, media player): Plasma's tooltip
        // sets the text before the format, so untrusted markup would be read once as rich text.
        readonly property bool plain: item.appletItem?.toolTipTextFormat === Text.PlainText
        subText: plain ? item.subTitle.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/\n/g, "<br>") : item.subTitle
        textFormat: plain ? Text.StyledText : (item.appletItem?.toolTipTextFormat ?? Text.AutoText)
        location: Plasmoid.location
        active: item.interactive && !item.expanded
    }
}
