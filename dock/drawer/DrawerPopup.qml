/*
 * Content of the open drawer, laid out like a CDE subpanel (dtwm UI.c, CreateSubpanel):
 * thin raised window frame, dtwm title bar with window menu button in the active title
 * color, drop field ("Install Icon") with an etched separator below it, then flat entries.
 * Entries have no bevel of their own: hover shows the 1 px focus frame in the active title
 * color, pressing sinks the entry. Spacing 5 px as in the subpanel form. Drawers whose entries
 * can light an indicator lamp indent them by 15 px for the lamp, as dtwm does for monitors.
 * The dialog has no Plasma background; frame, title bar and form come from common/Subpanel.qml,
 * the entry frame from common/EntryFrame.qml.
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
    property int maxLabel: 0

    // frame, dtwm title bar and form: common/Subpanel.qml
    title: drawer.drawerTitle
    contentWidth: listWidth
    contentHeight: column.implicitHeight
    onCloseRequested: drawer.closeDrawer()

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
        Item {
            Layout.fillWidth: true
            Layout.leftMargin: content.lampIndent
            visible: content.drawer.isTrash
            enabled: content.drawer.trashState.count > 0
            opacity: enabled ? 1 : 0.5
            implicitHeight: content.rowHeight
            EntryFrame {
                anchors.fill: parent
                hovered: emptyMouse.containsMouse
                pressed: emptyMouse.pressed && emptyMouse.containsMouse
            }
            RowLayout {
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing + 2
                spacing: Kirigami.Units.largeSpacing
                Kirigami.Icon {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                    source: "trash-empty"
                }
                EntryLabel {
                    Layout.fillWidth: true
                    text: i18n("Empty Trash")
                    elide: Text.ElideRight
                    Component.onCompleted: content.maxLabel = Math.max(content.maxLabel, implicitWidth)
                }
            }
            MouseArea {
                id: emptyMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    content.drawer.closeDrawer();
                    content.drawer.trashState.emptyTrash();
                }
            }
        }

        // system drawer: system tray entries
        Repeater {
            model: content.drawer.isSystem ? content.drawer.trayAllModel : null
            delegate: Item {
                id: trayRow
                required property var model
                required property int index
                Layout.fillWidth: true
                Layout.leftMargin: content.lampIndent
                implicitHeight: content.rowHeight

                EntryFrame {
                    anchors.fill: parent
                    hovered: trayMouse.containsMouse
                    pressed: (trayMouse.pressed && trayMouse.containsMouse) || trayIcon.expanded
                }
                // CDE indicator lamp of a monitored control: lit while the entry wants attention
                Lamp {
                    x: -content.lampIndent - 3
                    anchors.verticalCenter: parent.verticalCenter
                    height: Math.round(parent.height * 0.5)
                    on: trayRow.model.status === PlasmaCore.Types.NeedsAttentionStatus
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing + 2
                    spacing: Kirigami.Units.largeSpacing
                    TrayItemIcon {
                        id: trayIcon
                        Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                        model: trayRow.model
                        index: trayRow.index
                        tray: content.drawer.tray
                        interactive: false
                        onActivated: opensPopup => { if (!opensPopup) Qt.callLater(content.drawer.closeDrawer); }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        EntryLabel {
                            Layout.fillWidth: true
                            text: trayRow.model.displayText ?? ""
                            elide: Text.ElideRight
                            Component.onCompleted: content.maxLabel = Math.max(content.maxLabel, implicitWidth)
                        }
                        EntryLabel {
                            Layout.fillWidth: true
                            // short info (for example volume, battery level) if it differs from the name
                            readonly property string info: trayIcon.title !== trayRow.model.displayText ? trayIcon.title : trayIcon.subTitle
                            visible: text.length > 0
                            text: info.split("\n")[0]
                            font: Kirigami.Theme.smallFont
                            opacity: 0.7
                            elide: Text.ElideRight
                        }
                    }
                }
                MouseArea {
                    id: trayMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: event => event.button === Qt.RightButton ? trayIcon.contextMenu() : trayIcon.activate()
                }
            }
        }

        // system drawer: configure the system tray
        Item {
            Layout.fillWidth: true
            Layout.leftMargin: content.lampIndent
            visible: content.drawer.isSystem
            implicitHeight: content.rowHeight
            EntryFrame {
                anchors.fill: parent
                hovered: cfgMouse.containsMouse
                pressed: cfgMouse.pressed && cfgMouse.containsMouse
            }
            RowLayout {
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing + 2
                spacing: Kirigami.Units.largeSpacing
                Kirigami.Icon {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                    source: "configure"
                }
                EntryLabel {
                    Layout.fillWidth: true
                    text: i18n("Configure System Tray…")
                    elide: Text.ElideRight
                    Component.onCompleted: content.maxLabel = Math.max(content.maxLabel, implicitWidth)
                }
            }
            MouseArea {
                id: cfgMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    content.drawer.closeDrawer();
                    content.drawer.tray.configureTray();
                }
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
            model: content.drawer.isFolder ? content.drawer.folder : null
            QQC2.ScrollBar.vertical: QQC2.ScrollBar { policy: folderList.count > folderList.maxRows ? QQC2.ScrollBar.AlwaysOn : QQC2.ScrollBar.AlwaysOff }
            delegate: Item {
                id: fileEntry
                required property string name
                required property string iconName
                required property string url
                required property bool isDir
                required property string detail
                width: folderList.width - (folderList.count > folderList.maxRows ? Kirigami.Units.gridUnit : 0)
                height: content.rowHeight

                EntryFrame {
                    anchors.fill: parent
                    hovered: fileMouse.containsMouse
                    pressed: fileMouse.pressed && fileMouse.containsMouse
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing + 2
                    spacing: Kirigami.Units.largeSpacing
                    Kirigami.Icon {
                        Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                        source: fileEntry.iconName
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        EntryLabel {
                            Layout.fillWidth: true
                            text: fileEntry.name
                            elide: Text.ElideMiddle
                            Component.onCompleted: content.maxLabel = Math.max(content.maxLabel, Math.min(implicitWidth, Kirigami.Units.gridUnit * 20))
                        }
                        EntryLabel {
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: fileEntry.detail
                            font: Kirigami.Theme.smallFont
                            opacity: 0.7
                            elide: Text.ElideRight
                        }
                    }
                }
                MouseArea {
                    id: fileMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: content.drawer.openEntry(fileEntry.url)
                }
            }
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
        Item {
            visible: !content.drawer.isSystem && !content.drawer.isFolder
            Layout.fillWidth: true
            implicitHeight: content.rowHeight
            EntryFrame {
                anchors.fill: parent
                hovered: dropMouse.containsMouse
                pressed: (dropMouse.pressed && dropMouse.containsMouse) || dropZone.urlDragInside
            }
            RowLayout {
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing + 2
                spacing: Kirigami.Units.largeSpacing
                Item {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                    // whole icon pixels that fit the icon field, placed on device pixels
                    CdePixmap {
                        readonly property real dpr: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
                        wantedScale: Math.max(1, Math.floor(parent.width * dpr / 32))
                        x: Math.round((parent.width - width) / 2 * dpr) / dpr
                        y: Math.round((parent.height - height) / 2 * dpr) / dpr
                        width: implicitWidth
                        height: implicitHeight
                        source: ":/schiefer/cde/Fpdropz.m.pm"
                        base: Kirigami.Theme.backgroundColor
                    }
                }
                EntryLabel {
                    Layout.fillWidth: true
                    text: i18n("Install Icon")
                    elide: Text.ElideRight
                }
            }
            MouseArea {
                id: dropMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: content.helper.chooseLauncher("drawer")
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
            delegate: Item {
                id: entry
                required property string modelData
                required property int index
                readonly property var info: content.helper.launcherData(modelData)
                readonly property var windows: content.drawer.windowsOf(modelData)
                readonly property int running: windows.windows.length
                // open windows for the context menu, read when it opens
                property var menuWindows: []

                Layout.fillWidth: true
                Layout.leftMargin: content.lampIndent
                implicitHeight: content.rowHeight

                EntryFrame {
                    anchors.fill: parent
                    hovered: mouse.containsMouse
                    pressed: (mouse.pressed && mouse.containsMouse) || entryDrop.dragInside
                }
                Lamp {
                    x: -content.lampIndent - 3
                    anchors.verticalCenter: parent.verticalCenter
                    height: Math.round(parent.height * 0.5)
                    on: entry.windows.attention
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing + 2
                    spacing: Kirigami.Units.largeSpacing
                    Kirigami.Icon {
                        Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                        source: entry.info.icon
                    }
                    EntryLabel {
                        Layout.fillWidth: true
                        text: entry.info.name
                        elide: Text.ElideRight
                        Component.onCompleted: content.maxLabel = Math.max(content.maxLabel, implicitWidth)
                    }
                    RunningMark {
                        Layout.alignment: Qt.AlignVCenter
                        visible: entry.running > 0
                    }
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    onClicked: mouseEvent => {
                        if (mouseEvent.button === Qt.RightButton) {
                            entry.menuWindows = content.drawer.windowsNow(entry.modelData).windows;
                            menu.visualParent = entry;
                            menu.openRelative();
                        } else {
                            content.drawer.launch(entry.modelData, mouseEvent.button === Qt.MiddleButton
                                                                   || (mouseEvent.modifiers & Qt.ShiftModifier));
                        }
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
