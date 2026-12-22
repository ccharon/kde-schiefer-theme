/*
 * Content of the open drawer, laid out like a CDE subpanel (dtwm UI.c, CreateSubpanel):
 * thin raised window frame, dtwm title bar with window menu button in the active title
 * color, drop field ("Install Icon") with an etched separator below it, then flat entries.
 * Entries have no bevel of their own: hover shows the 1 px focus frame in the active title
 * color, pressing sinks the entry. Spacing 5 px as in the subpanel form. Drawers whose entries
 * can light an indicator lamp indent them by 15 px for the lamp, as dtwm does for monitors.
 * The dialog has no Plasma background; frame, title bar and form come from common/Subpanel.qml,
 * the entries from common/EntryRow.qml.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
pragma ComponentBehavior: Bound

import QtQml
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.draganddrop as DragAndDrop
import QtQuick.Controls as QQC2
import QtQuick.Window
import org.kde.plasma.plasmoid

Subpanel {
    id: content

    required property var drawer
    required property var helper

    readonly property int rowHeight: Kirigami.Units.iconSizes.medium + 2 * Kirigami.Units.smallSpacing + 4
    // launcher and system entries can light a lamp, folder entries cannot
    readonly property int lampIndent: drawer.isFolder ? 0 : 15
    readonly property int listWidth: lampIndent + Math.max(chartHolder.wantedWidth, Kirigami.Units.gridUnit * (drawer.isMeter ? 18 : drawer.isSystem ? 15 : 11), maxLabel + Kirigami.Units.iconSizes.medium + 4 * Kirigami.Units.largeSpacing)
    // every entry counts, visible or not; a list view only knows the rows built so far
    readonly property real maxLabel: Math.max(folderLabel, ...Array.from(column.children, c => c.labelWidth ?? 0))
    property real folderLabel: 0

    // frame, dtwm title bar and form: common/Subpanel.qml
    title: drawer.drawerTitle
    contentWidth: listWidth
    contentHeight: column.implicitHeight
    onCloseRequested: drawer.closeDrawer()
    onEndWanted: atEnd => {
        if (atEnd) folderList.positionViewAtEnd(); else folderList.positionViewAtBeginning();
        folderList.forceLayout();
    }

    Keys.onEscapePressed: content.Window.window.visible = false
    // popup in the front panel color like CDE drawers (option frontpanel-color)
    Kirigami.Theme.inherit: !Scheme.usePanelColor
    Kirigami.Theme.backgroundColor: Scheme.usePanelColor ? Scheme.panelColor : undefined
    FrameTint {}

    ColumnLayout {
        id: column
        anchors.fill: parent
        spacing: 5

        // performance meter: the chart of the face controller (libksysguard sensor face)
        Item {
            id: chartHolder
            visible: content.drawer.isMeter
            // set outside a binding: reading fullRepresentation builds the face, which
            // notifies the property again
            property Item chart: null
            function attach() {
                chart = content.drawer.isMeter ? Plasmoid.faceController.fullRepresentation : null;
            }
            Component.onCompleted: attach()
            Connections {
                target: content.drawer
                function onIsMeterChanged() { chartHolder.attach(); }
            }
            Connections {
                target: content.drawer.isMeter ? Plasmoid.faceController : null
                function onFaceIdChanged() { Qt.callLater(chartHolder.attach); }
            }
            Layout.fillWidth: true
            // the size the face asks for, as Plasma's System Monitor widget reads it
            readonly property real wantedWidth: chart ? Math.max(chart.Layout.minimumWidth,
                chart.Layout.preferredWidth > 0 ? chart.Layout.preferredWidth : chart.implicitWidth) : 0
            implicitHeight: chart ? Math.max(chart.Layout.minimumHeight, Kirigami.Units.gridUnit * 6,
                chart.Layout.preferredHeight > 0 ? chart.Layout.preferredHeight : chart.implicitHeight) : 0
            children: chart ? [chart] : []
            Binding { target: chartHolder.chart; property: "width"; value: chartHolder.width; when: chartHolder.chart !== null }
            Binding { target: chartHolder.chart; property: "height"; value: chartHolder.height; when: chartHolder.chart !== null }
        }

        // trash drawer: empty the trash (asks first, as Dolphin does)
        EntryRow {
            Layout.leftMargin: content.lampIndent
            visible: content.drawer.isTrash
            enabled: content.drawer.trashState.count > 0
            opacity: enabled ? 1 : 0.5
            iconSource: "trash-empty"
            text: i18n("Empty Trash")
            onClicked: {
                content.drawer.closeDrawer();
                content.drawer.trashState.emptyTrash();
            }
        }

        // system drawer: system tray entries
        Repeater {
            model: content.drawer.isSystem ? content.drawer.trayAllModel : null
            delegate: EntryRow {
                id: trayRow
                required property var model
                required property int index
                Layout.leftMargin: content.lampIndent
                lampX: -content.lampIndent - 3
                text: model.displayText ?? ""
                // short info (for example volume, battery level) if it differs from the name
                info: trayIcon.title !== model.displayText ? trayIcon.title : trayIcon.subTitle
                sunken: trayIcon.expanded
                attention: model.status === PlasmaCore.Types.NeedsAttentionStatus
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: event => event.button === Qt.RightButton ? trayIcon.contextMenu() : trayIcon.activate()

                TrayItemIcon {
                    id: trayIcon
                    parent: trayRow.iconSlot
                    anchors.fill: parent
                    model: trayRow.model
                    index: trayRow.index
                    tray: content.drawer.tray
                    interactive: false
                    onActivated: opensPopup => { if (!opensPopup) Qt.callLater(content.drawer.closeDrawer); }
                }
            }
        }

        // system drawer: configure the system tray
        EntryRow {
            Layout.leftMargin: content.lampIndent
            visible: content.drawer.isSystem
            iconSource: "configure"
            text: i18n("Configure System Tray…")
            onClicked: {
                content.drawer.closeDrawer();
                content.drawer.tray.configureTray();
            }
        }

        // folder drawer: folder contents, scrollable with many entries
        ListView {
            id: folderList
            visible: content.drawer.isFolder
            Layout.fillWidth: true
            readonly property int maxRows: Math.max(4, Math.floor((Screen.height * 0.6) / (content.rowHeight + spacing)))
            Layout.preferredHeight: visible ? Math.min(count, maxRows) * (content.rowHeight + spacing) - (count ? spacing : 0) : 0
            spacing: 5
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            // rows next to the visible ones exist, so the arrow keys can reach them
            cacheBuffer: 4 * content.rowHeight
            // KeyGroup moves the focus; the list view would give it to its current row
            keyNavigationEnabled: false
            currentIndex: -1
            model: content.drawer.isFolder ? content.drawer.folder : null
            QQC2.ScrollBar.vertical: QQC2.ScrollBar { policy: folderList.count > folderList.maxRows ? QQC2.ScrollBar.AlwaysOn : QQC2.ScrollBar.AlwaysOff }
            delegate: EntryRow {
                required property int index
                required property string name
                required property string iconName
                required property string url
                required property string detail
                width: folderList.width - (folderList.count > folderList.maxRows ? Kirigami.Units.gridUnit : 0)
                height: content.rowHeight
                iconSource: iconName
                text: name
                elide: Text.ElideMiddle
                info: detail
                onClicked: content.drawer.openEntry(url)
                onKeyFocused: folderList.positionViewAtIndex(index, ListView.Contain)
                Component.onCompleted: content.folderLabel = Math.max(content.folderLabel, Math.min(labelWidth, Kirigami.Units.gridUnit * 20))
            }
        }
        Connections {
            target: content.drawer.folder
            function onUrlChanged() { content.folderLabel = 0; }
        }
        PlasmaComponents3.Label {
            textFormat: Text.PlainText
            visible: content.drawer.isFolder && content.drawer.folder.count === 0
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            horizontalAlignment: Text.AlignHCenter
            text: content.drawer.folderUrl ? i18n("The folder is empty") : i18n("No folder chosen")
            opacity: 0.7
        }

        // drop field ("Install Icon"); sinks while something is dragged over it (XmDRAG_UNDER_SHADOW_IN)
        EntryRow {
            id: dropField
            visible: !content.drawer.isSystem && !content.drawer.isFolder
            text: i18n("Install Icon")
            sunken: dropZone.urlDragInside
            onClicked: content.helper.chooseLauncher("drawer")
            // whole icon pixels that fit the icon field, placed on device pixels
            CdePixmap {
                parent: dropField.iconSlot
                readonly property real dpr: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
                wantedScale: Math.max(1, Math.floor(parent.width * dpr / 32))
                x: Math.round((parent.width - width) / 2 * dpr) / dpr
                y: Math.round((parent.height - height) / 2 * dpr) / dpr
                width: implicitWidth
                height: implicitHeight
                source: ":/schiefer/cde/Fpdropz.m.pm"
                base: Kirigami.Theme.backgroundColor
            }
            DragAndDrop.DropArea {
                id: dropZone
                property bool urlDragInside: false
                anchors.fill: parent
                onDragEnter: event => { if (event.mimeData.hasUrls) urlDragInside = true; else event.ignore(); }
                onDragLeave: urlDragInside = false
                onDrop: event => {
                    urlDragInside = false;
                    event.mimeData.urls.forEach(u => content.drawer.addToDrawer(u.toString(), -1));
                }
            }
        }
        // etched separator between drop field and entries, reaching to 1 px from the form edge
        Item {
            visible: !content.drawer.isSystem && !content.drawer.isFolder
            Layout.fillWidth: true
            Layout.leftMargin: 1 - content.bodyPad
            Layout.rightMargin: 1 - content.bodyPad
            implicitHeight: 2
            readonly property var motif: Scheme.motifColors(Kirigami.Theme.backgroundColor)
            Rectangle { width: parent.width; height: 1; color: parent.motif.bottom }
            Rectangle { y: 1; width: parent.width; height: 1; color: parent.motif.top }
        }

        Repeater {
            model: content.drawer.drawerUrls
            delegate: EntryRow {
                id: entry
                required property string modelData
                required property int index
                readonly property var launcher: content.helper.launcherData(modelData)
                readonly property var windows: content.drawer.windowsOf(modelData)
                readonly property int running: windows.windows.length
                // open windows for the context menu, read when it opens
                property var menuWindows: []

                Layout.leftMargin: content.lampIndent
                lampX: -content.lampIndent - 3
                iconSource: launcher.icon
                text: launcher.name
                sunken: entryDrop.dragInside
                attention: windows.attention
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                trailing: RunningMark {
                    Layout.alignment: Qt.AlignVCenter
                    visible: entry.running > 0
                }
                onClicked: event => {
                    if (event.button === Qt.RightButton) {
                        entry.menuWindows = content.drawer.windowsNow(entry.modelData).windows;
                        menu.visualParent = entry;
                        menu.openRelative();
                    } else {
                        content.drawer.launch(entry.modelData, event.button === Qt.MiddleButton || (event.modifiers & Qt.ShiftModifier));
                    }
                }
                // launchers are inserted here, other files go to the entry (open with it, copy into it)
                DragAndDrop.DropArea {
                    id: entryDrop
                    property bool dragInside: false
                    anchors.fill: parent
                    onDragEnter: event => {
                        if (!event.mimeData.hasUrls) { event.ignore(); return; }
                        const split = content.drawer.splitUrls(event.mimeData.urls);
                        if (split.launchers.length > 0 || (split.files.length > 0 && content.helper.takesDrops(entry.modelData))) dragInside = true;
                        else event.ignore();
                    }
                    onDragLeave: dragInside = false
                    onDrop: event => {
                        dragInside = false;
                        const split = content.drawer.splitUrls(event.mimeData.urls);
                        split.launchers.forEach(u => content.drawer.addToDrawer(u, entry.index));
                        content.drawer.dropOnEntry(entry.modelData, split.files, event.modifiers);
                    }
                }
                // open windows of the program at the top of the menu, before "New Window".
                // PlasmaExtras.Menu only takes MenuItems as children, so this sits beside it.
                Instantiator {
                    model: entry.menuWindows
                    delegate: PlasmaExtras.MenuItem {
                        required property var modelData
                        text: modelData.title
                        icon: modelData.icon
                        checkable: true
                        checked: modelData.active
                        onClicked: content.drawer.activateWindow(modelData.index)
                    }
                    onObjectAdded: (i, item) => menu.addMenuItem(item, newWindowItem)
                    onObjectRemoved: (i, item) => menu.removeMenuItem(item)
                }
                PlasmaExtras.Menu {
                    id: menu
                    placement: PlasmaExtras.Menu.RightPosedTopAlignedPopup
                    PlasmaExtras.MenuItem {
                        id: newWindowItem
                        visible: entry.running > 0
                        text: i18n("New Window")
                        icon: "window-new"
                        onClicked: content.drawer.launch(entry.modelData, true)
                    }
                    PlasmaExtras.MenuItem { separator: true; visible: entry.running > 0 }
                    PlasmaExtras.MenuItem {
                        text: i18n("Use as Main Icon in the Panel")
                        icon: "go-down"
                        onClicked: content.drawer.promote(entry.index)
                    }
                    PlasmaExtras.MenuItem {
                        text: i18n("Move Up")
                        icon: "arrow-up"
                        enabled: entry.index > 0
                        onClicked: content.drawer.moveInDrawer(entry.index, entry.index - 1)
                    }
                    PlasmaExtras.MenuItem {
                        text: i18n("Move Down")
                        icon: "arrow-down"
                        enabled: entry.index < content.drawer.drawerUrls.length - 1
                        onClicked: content.drawer.moveInDrawer(entry.index, entry.index + 1)
                    }
                    PlasmaExtras.MenuItem { separator: true }
                    PlasmaExtras.MenuItem {
                        text: i18n("Remove from Drawer")
                        icon: "list-remove"
                        onClicked: content.drawer.removeFromDrawer(entry.index)
                    }
                }
            }
        }
    }
}
