/*
 * Schiefer drawer: large icon in the front panel with a tab above it that slides up a list
 * of more launchers (CDE subpanel).
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.draganddrop as DragAndDrop
import org.kde.kitemmodels as KItemModels
import org.kde.taskmanager as TaskManager
import org.kde.plasma.clock as PlasmaClock
import QtQuick.Dialogs as Dialogs
import QtCore
import plasma.applet.org.kde.schiefer.drawer

PlasmoidItem {
    id: root

    readonly property string face: Plasmoid.configuration.face
    readonly property string mainUrl: Plasmoid.configuration.mainUrl
    readonly property var drawerUrls: Plasmoid.configuration.drawerUrls
    readonly property var mainData: mainUrl ? helper.launcherData(mainUrl) : ({})
    // clock and calendar page are named after themselves, not after a main application
    // that may still be set from an earlier face
    readonly property string drawerTitle: Plasmoid.configuration.title
        || (showsTime ? "" : (mainData.name ?? ""))
        || (isFolder ? folder.folderName : "")
        || (face === "clock" || face === "digital" ? i18n("Clock") : face === "date" ? i18n("Calendar") : face === "system" ? i18n("System") : isMeter ? i18n("Performance Meter") : isTrash ? i18n("Trash") : i18n("Drawer"))
    readonly property bool isSystem: face === "system"
    readonly property bool isFolder: face === "folder"
    readonly property bool isMeter: face === "meter"
    readonly property bool isTrash: face === "trash"
    readonly property string trashIcon: trashState.count > 0 ? "user-trash-full" : "user-trash"
    readonly property string folderUrl: Plasmoid.configuration.folderUrl

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property int tabSize: row.tabSize
    readonly property int pad: Kirigami.Units.smallSpacing
    // side length of the icon field, derived from the panel thickness
    readonly property int faceSize: vertical ? width - 2 * pad : height - tabSize - row.raiseBelow - row.ledgeOverlap - 2 * pad
    readonly property bool drawerOpen: popup.visible

    // shared time for the clocks, calendar page and tooltip. Plasma's clock ticks on the minute
    // and also after suspend, a clock change or a time zone change
    readonly property bool showsTime: face === "clock" || face === "digital" || face === "date"
    readonly property date now: clockLoader.item?.dateTime ?? new Date()
    Loader {
        id: clockLoader
        active: root.showsTime
        sourceComponent: PlasmaClock.Clock { trackSeconds: false }
    }
    // ISO 8601 week number
    function isoWeek(d) {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        const day = t.getUTCDay() || 7;
        t.setUTCDate(t.getUTCDate() + 4 - day);
        return Math.ceil(((t - Date.UTC(t.getUTCFullYear(), 0, 1)) / 86400000 + 1) / 7);
    }

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    // option frontpanel-color: surfaces in the CDE front panel color instead of the window color;
    // children inherit it through Kirigami.Theme, FrameTint also tints the panel background
    Kirigami.Theme.inherit: !Scheme.usePanelColor
    Kirigami.Theme.backgroundColor: Scheme.usePanelColor ? Scheme.panelColor : undefined
    FrameTint {}
    // DockRow: neighbors with a tab row and a ledge
    readonly property bool schieferTabRow: true
    readonly property bool schieferLedge: true
    DockRow {
        id: row
        target: root
        vertical: root.vertical
    }
    Ledge { row: row }
    // below the tab and the icon field, which take the drops
    DropShield { row: row }
    Plasmoid.icon: isSystem ? "preferences-system" : isMeter ? "utilities-system-monitor" : isTrash ? trashIcon : isFolder ? folder.folderIcon : (mainData.icon ?? "go-up")
    toolTipMainText: ""

    Layout.minimumWidth: vertical ? -1 : Math.max(faceSize, Kirigami.Units.iconSizes.medium) + 4 * pad
    Layout.maximumWidth: Layout.minimumWidth
    Layout.minimumHeight: vertical ? width - 2 * pad + tabSize + Scheme.tabRaise + 2 * pad : -1
    Layout.maximumHeight: Layout.minimumHeight

    Helper {
        id: helper
        onLauncherChosen: (url, tag) => {
            if (tag === "main") {
                Plasmoid.configuration.mainUrl = url;
            } else {
                root.addToDrawer(url, -1);
            }
        }
    }

    function addToDrawer(url, at) {
        const list = drawerUrls.slice();
        const old = list.indexOf(url);
        if (old >= 0) list.splice(old, 1);
        if (at < 0 || at > list.length) list.push(url); else list.splice(at, 0, url);
        Plasmoid.configuration.drawerUrls = list;
    }
    // Indices come from delegates that may already be stale while the model is rebuilt;
    // splice(-1, 1) would otherwise silently delete the last entry
    function validIndex(index) {
        return Number.isInteger(index) && index >= 0 && index < drawerUrls.length;
    }
    function removeFromDrawer(index) {
        if (!validIndex(index)) return;
        const list = drawerUrls.slice();
        list.splice(index, 1);
        Plasmoid.configuration.drawerUrls = list;
    }
    function moveInDrawer(from, to) {
        if (!validIndex(from) || !validIndex(to) || from === to) return;
        const list = drawerUrls.slice();
        const [u] = list.splice(from, 1);
        list.splice(to, 0, u);
        Plasmoid.configuration.drawerUrls = list;
    }
    // a drawer entry becomes the main icon, and the old main icon takes its place
    function promote(index) {
        if (!validIndex(index)) return;
        const list = drawerUrls.slice();
        const u = list[index];
        if (mainUrl) list[index] = mainUrl; else list.splice(index, 1);
        Plasmoid.configuration.drawerUrls = list;
        Plasmoid.configuration.mainUrl = u;
    }
    // the main application goes back into the drawer (first place) and the face has none
    function demoteMain() {
        if (!mainUrl) return;
        const u = mainUrl;
        Plasmoid.configuration.mainUrl = "";
        addToDrawer(u, 0);
    }
    function closeDrawer() { popup.visible = false; }

    // ---------- Drop action (CDE DROP_ACTION) ----------
    // Launchers are installed. Other files dropped onto the icon field go to the drop command,
    // else to the main target; on a drawer entry they go to that entry. A target takes them as in
    // Dolphin: an application opens them, a folder copies or moves them, the trash takes them.
    readonly property string dropCommand: isSystem ? "" : Plasmoid.configuration.dropCommand.trim()
    // where files dropped onto the icon field go; empty: files are not accepted there
    readonly property string dropTarget: isFolder ? (folderUrl ? folder.url.toString() : "") : isTrash ? "trash:/" : isSystem ? "" : mainUrl
    // an empty launcher field takes the first URL of any kind as main icon (for example trash:/
    // from Dolphin's places); the other faces take only applications as main icon
    readonly property bool takesAnyMain: face === "launcher" && !mainUrl
    readonly property bool fieldTakesFiles: dropCommand.length > 0 || (dropTarget.length > 0 && helper.takesDrops(dropTarget))
    function dropOnField(files, modifiers) {
        if (files.length === 0) return;
        if (dropCommand) helper.runDropCommand(dropCommand, files);
        else if (dropTarget) helper.dropOnto(dropTarget, files, modifiers, root);
        launchFeedback.restart();
    }
    function dropOnEntry(url, files, modifiers) {
        if (files.length === 0) return;
        popup.visible = false;
        helper.dropOnto(url, files, modifiers, root);
    }
    // Folder and trash drawers have no launchers: there .desktop files are files like any other
    function splitUrls(urls) {
        const all = urls.map(u => u.toString());
        if (isFolder || isTrash) return { launchers: [], files: all };
        return { launchers: all.filter(u => helper.isLauncher(u)), files: all.filter(u => !helper.isLauncher(u)) };
    }

    // ---------- Running applications ----------
    // A click on a launcher brings the program forward if it already runs; middle click
    // (or Shift+click) always starts a new instance.
    TaskManager.ActivityInfo { id: activityInfo }
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortDisabled   // source order = order of opening
        separateLaunchers: false
        launcherList: []
        filterByActivity: true
        activity: activityInfo.currentActivity
        filterByVirtualDesktop: false
        filterByScreen: false
    }
    // bindings that ask about windows read this so they follow the task list
    property int taskRevision: 0
    // roles the bindings depend on; click handlers read windowsNow()
    readonly property var taskRoles: [TaskManager.AbstractTasksModel.IsWindow, TaskManager.AbstractTasksModel.IsStartup,
        TaskManager.AbstractTasksModel.IsDemandingAttention, TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon,
        TaskManager.AbstractTasksModel.AppId]
    Connections {
        target: tasks
        function onRowsInserted() { root.taskRevision++; }
        function onRowsRemoved() { root.taskRevision++; }
        function onModelReset() { root.taskRevision++; }
        // geometry and title changes arrive constantly and do not matter here
        function onDataChanged(topLeft, bottomRight, roles) {
            if (!roles || roles.length === 0 || roles.some(r => root.taskRoles.includes(r)))
                root.taskRevision++;
        }
    }
    // launcher URL of a task -> desktop entry id; KService lookups only once per URL
    property var appIdCache: ({})
    function taskAppId(idx) {
        const u = tasks.data(idx, TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon);
        const key = u ? u.toString() : "";
        let id = key ? root.appIdCache[key] : undefined;
        if (id === undefined) {
            id = key ? helper.appId(u) : "";
            if (key) root.appIdCache[key] = id;
        }
        // AppId carries ".desktop" on Wayland ("org.kde.kwrite.desktop")
        return (id || tasks.data(idx, TaskManager.AbstractTasksModel.AppId) || "").replace(/\.desktop$/, "").toLowerCase();
    }
    // windows of a launcher in the order they were opened: [{ index, title, icon, active, time }],
    // plus whether the program is just starting. One pass over the tasks for all launchers.
    function scanTasks() {
        const byId = {};
        for (let i = 0; i < tasks.count; ++i) {
            const idx = tasks.makeModelIndex(i);
            const id = root.taskAppId(idx);
            if (!id) continue;
            const e = byId[id] ?? (byId[id] = { windows: [], starting: false, attention: false });
            if (tasks.data(idx, TaskManager.AbstractTasksModel.IsStartup) === true) {
                e.starting = true;
            } else if (tasks.data(idx, TaskManager.AbstractTasksModel.IsWindow) === true) {
                if (tasks.data(idx, TaskManager.AbstractTasksModel.IsDemandingAttention) === true)
                    e.attention = true;
                const t = tasks.data(idx, TaskManager.AbstractTasksModel.LastActivated);
                e.windows.push({
                    index: idx,
                    title: tasks.data(idx, Qt.DisplayRole) || "",
                    icon: tasks.data(idx, Qt.DecorationRole),
                    active: tasks.data(idx, TaskManager.AbstractTasksModel.IsActive) === true,
                    time: t ? (new Date(t).getTime() || 0) : 0
                });
            }
        }
        return byId;
    }
    // for bindings: rebuilt once per taskRevision (active and time may be stale);
    // urlIds caches launcher URL -> desktop entry id for the same lifetime
    readonly property var taskIndex: {
        root.taskRevision;
        return { byId: root.scanTasks(), urlIds: {} };
    }
    function windowsOf(url) {
        if (!url) return { windows: [], starting: false, attention: false };
        const index = root.taskIndex;
        let id = index.urlIds[url];
        if (id === undefined) {
            id = helper.appId(url).toLowerCase();
            index.urlIds[url] = id;
        }
        return (id && index.byId[id]) || { windows: [], starting: false, attention: false };
    }
    // for click handlers: current active window and activation times
    function windowsNow(url) {
        const id = url ? helper.appId(url).toLowerCase() : "";
        return (id && root.scanTasks()[id]) || { windows: [], starting: false, attention: false };
    }
    function runningCount(url) { return url ? root.windowsOf(url).windows.length : 0; }
    function demandsAttention(url) { return url ? root.windowsOf(url).attention : false; }
    // CDE monitor arrow (FpupY/FpdownY): an entry in the drawer wants attention
    readonly property bool drawerAttention: isSystem ? trayAttention.count > 0
        : (!isFolder && drawerUrls.some(u => root.demandsAttention(u)))
    // none of its windows active: the most recently used one; otherwise the next one in opening order
    function activateNext(windows) {
        const a = windows.findIndex(w => w.active);
        let pick = 0;
        if (a >= 0) {
            pick = (a + 1) % windows.length;
        } else {
            for (let i = 1; i < windows.length; ++i) if (windows[i].time > windows[pick].time) pick = i;
        }
        if (pick !== a) tasks.requestActivate(windows[pick].index);
    }
    function activateWindow(index) {
        popup.visible = false;
        tasks.requestActivate(index);
    }
    // a second click within the double-click time does nothing (CDE habit: double click)
    Timer { id: clickGuard; interval: Qt.styleHints.mouseDoubleClickInterval }

    function launch(url, newInstance) {
        if (clickGuard.running) return;
        clickGuard.restart();
        popup.visible = false;
        if (!newInstance || helper.singleMainWindow(url)) {
            const running = root.windowsNow(url);
            if (running.windows.length > 0) {
                root.activateNext(running.windows);
                return;
            }
            // already on its way (startup notification): a second instance is not wanted
            if (running.starting && !newInstance) return;
        }
        helper.openUrl(url);
        launchFeedback.restart();
    }
    // folder drawer entry: open it, but never run programs or scripts
    function openEntry(url) {
        popup.visible = false;
        helper.openFile(url);
        launchFeedback.restart();
    }

    // ---------- Folder (face "folder" only) ----------
    FolderModel {
        id: folder
        location: root.isFolder ? root.folderUrl : ""
    }
    readonly property alias folder: folder
    Dialogs.FolderDialog {
        id: folderDialog
        title: i18n("Choose a folder for the drawer")
        currentFolder: root.folderUrl ? folder.url : StandardPaths.writableLocation(StandardPaths.HomeLocation)
        onAccepted: Plasmoid.configuration.folderUrl = selectedFolder.toString()
    }

    // ---------- Trash (face "trash" only) ----------
    TrashState {
        id: trashState
        active: root.isTrash
    }
    readonly property alias trashState: trashState

    // ---------- System tray (face "system" only) ----------
    TrayBridge {
        id: tray
        applet: root.isSystem ? Plasmoid : null
        popupAnchor: root
        hideTray: root.isSystem && Plasmoid.configuration.hideTray
    }
    readonly property alias tray: tray
    // in the face: what the system tray would show in the panel
    KItemModels.KSortFilterProxyModel {
        id: trayActive
        sourceModel: tray.model
        filterRoleName: "effectiveStatus"
        filterRowCallback: (sourceRow, sourceParent) =>
            sourceModel.data(sourceModel.index(sourceRow, 0, sourceParent), filterRole) === PlasmaCore.Types.ActiveStatus
    }
    // in the drawer: all visible entries
    KItemModels.KSortFilterProxyModel {
        id: trayAll
        sourceModel: tray.model
        filterRoleName: "effectiveStatus"
        filterRowCallback: (sourceRow, sourceParent) => {
            const st = sourceModel.data(sourceModel.index(sourceRow, 0, sourceParent), filterRole);
            return st === PlasmaCore.Types.ActiveStatus || st === PlasmaCore.Types.PassiveStatus;
        }
    }
    readonly property alias trayAllModel: trayAll
    // visible entries that want attention: effectiveStatus folds NeedsAttention into Active,
    // only the raw status keeps it
    KItemModels.KSortFilterProxyModel {
        id: trayAttention
        sourceModel: trayAll
        filterRoleName: "status"
        filterRowCallback: (sourceRow, sourceParent) =>
            sourceModel.data(sourceModel.index(sourceRow, 0, sourceParent), filterRole) === PlasmaCore.Types.NeedsAttentionStatus
    }

    // only for tools/screenshot.sh: SCHIEFER_DOCK_OPEN=<title> opens this drawer on start
    Timer {
        interval: 1500; running: helper.testOpen(root.drawerTitle)
        onTriggered: popup.visible = true
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Choose Folder…")
            icon.name: "folder-open"
            visible: root.isFolder
            onTriggered: folderDialog.open()
        },
        PlasmaCore.Action {
            text: i18n("Choose Main Application…")
            visible: !root.isFolder
            icon.name: "document-edit"
            onTriggered: helper.chooseLauncher("main")
        },
        PlasmaCore.Action {
            text: i18n("Remove Main Application")
            visible: !root.isFolder && root.face !== "launcher" && root.mainUrl.length > 0
            icon.name: "edit-clear"
            onTriggered: root.demoteMain()
        },
        PlasmaCore.Action {
            text: i18n("New Window")
            icon.name: "window-new"
            visible: !root.isFolder && root.mainUrl.length > 0 && root.runningCount(root.mainUrl) > 0
            onTriggered: root.launch(root.mainUrl, true)
        },
        PlasmaCore.Action {
            text: i18n("Add Application to Drawer…")
            visible: !root.isFolder
            icon.name: "list-add"
            onTriggered: helper.chooseLauncher("drawer")
        }
    ]

    // ---------- Keyboard ----------
    KeyGroup {
        id: keys
        content: root
        leave: root.vertical ? KeyGroup.Vertical : KeyGroup.Horizontal
    }
    Keys.onPressed: event => keys.handle(event)
    function toggleDrawer(byKey) {
        drawerPopup.openedByKey = byKey && !popup.visible;
        popup.visible = !popup.visible;
    }

    // ---------- Tab ----------
    // Horizontal panel: reaches into the gaps so neighboring tabs touch, and grows upward
    Item {
        id: tab
        x: root.vertical ? 0 : -row.tabLeft
        y: -row.raiseAbove
        width: root.width + (root.vertical ? 0 : row.tabLeft + row.tabRight)
        height: root.tabSize + Scheme.tabRaise

        Bevel {
            id: tabBevel
            anchors.fill: parent
            anchors.leftMargin: root.vertical ? 1 : 0
            anchors.rightMargin: root.vertical ? 1 : 0
            // raised as in CDE 1.6 (Solaris), sunken while pressed. 1 px edges: between two
            // tabs one dark and one light line
            sunken: tabMouse.pressed || tabDrop.dragInside
            depth: 1
            crisp: true
            fill: sunken ? Qt.tint(base, Qt.rgba(0, 0, 0, 0.12)) : base
        }
        // light instead of a shadow at the bottom: the upper edge of the icon row below
        Rectangle {
            visible: !root.vertical && !tabBevel.sunken
            y: parent.height - tabBevel.px
            width: parent.width
            height: tabBevel.px
            color: tabBevel.lightColor
        }
        MotifArrow {
            anchors.centerIn: parent
            // small and fine (1 px edges), half as high as wide, with room inside the bar
            width: (root.tabSize - 2) | 1
            height: (width + 1) / 2
            visible: root.drawerUrls.length > 0 || root.drawerOpen || root.isSystem || root.isFolder || root.isMeter || root.isTrash
            up: !root.drawerOpen
            sunken: true
            // edges stay in the panel color
            fill: root.drawerAttention ? Scheme.lampColor : base
        }
        MouseArea {
            id: tabMouse
            anchors.fill: parent
            onClicked: root.toggleDrawer(false)
        }
        KeyItem {
            name: i18n("Drawer %1", root.drawerTitle)
            description: root.drawerAttention ? i18n("Demands attention") : ""
            role: Accessible.ButtonMenu
            onActivated: root.toggleDrawer(true)
        }
        // Opening the drawer here would take the drag away from the tab (the popup window gets it)
        DragAndDrop.DropArea {
            id: tabDrop
            property bool dragInside: false
            anchors.fill: parent
            // an accepted drag stays here; the panel would otherwise open a gap for a new widget
            preventStealing: true
            onDragEnter: event => {
                if (!event.mimeData.hasUrls) event.ignore();
                else if (root.isFolder) event.accept(Qt.IgnoreAction);
                else dragInside = true;
            }
            onDragLeave: dragInside = false
            onDrop: event => {
                dragInside = false;
                if (root.isTrash) root.dropOnField(event.mimeData.urls.map(u => u.toString()), event.modifiers);
                else if (!root.isFolder) event.mimeData.urls.forEach(u => root.addToDrawer(u.toString(), -1));
            }
        }
    }

    // ---------- Icon field ----------
    Item {
        id: faceArea
        anchors { left: parent.left; right: parent.right; top: tab.bottom; bottom: parent.bottom }
        anchors.bottomMargin: row.ledgeOverlap

        // sunk while pressed and while a drop is offered (XmDRAG_UNDER_SHADOW_IN)
        Bevel {
            anchors.fill: parent
            anchors.margins: 1
            visible: (faceMouse.pressed && faceMouse.containsMouse) || faceDrop.dragInside
            sunken: true
            filled: false
        }

        Loader {
            id: faceLoader
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height) - 2 * root.pad
            height: width
            sourceComponent: root.face === "clock" ? analogFace : root.face === "digital" ? clockFace : root.face === "date" ? dateFace : root.isSystem ? systemFace : root.isMeter ? meterFace : iconFace
        }
        Component {
            id: iconFace
            Kirigami.Icon {
                source: root.isFolder ? folder.folderIcon : root.isTrash ? root.trashIcon : (root.mainData.icon ?? "list-add")
                active: faceMouse.containsMouse
                opacity: (root.isFolder ? root.folderUrl : root.isTrash || root.mainUrl) ? 1 : 0.4
                // small hop on launch, like the blinking lamp in the original
                transform: Translate { id: hop; y: 0 }
                SequentialAnimation {
                    id: hopAnim
                    NumberAnimation { target: hop; property: "y"; to: -3; duration: 90 }
                    NumberAnimation { target: hop; property: "y"; to: 0; duration: 150; easing.type: Easing.OutBounce }
                }
                Connections {
                    target: root
                    function onLaunchFeedbackRequested() { hopAnim.restart(); }
                }
            }
        }
        RunningMark {
            anchors { left: parent.left; bottom: parent.bottom; margins: 3 }
            visible: !root.isFolder && root.runningCount(root.mainUrl) > 0
        }
        Component { id: analogFace; AnalogClockFace { now: root.now } }
        Component { id: clockFace; ClockFace { now: root.now } }
        Component { id: dateFace; DateFace { today: root.now } }
        Component {
            id: meterFace
            MeterFace { controller: Plasmoid.faceController }
        }
        Component {
            id: systemFace
            SystemFace {
                tray: tray
                model: trayActive
                onOpenDrawer: root.toggleDrawer(false)
            }
        }

        MouseArea {
            id: faceMouse
            anchors.fill: parent
            // the system icons take their own clicks
            enabled: !root.isSystem
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            onClicked: event => faceArea.press(event.button === Qt.MiddleButton || (event.modifiers & Qt.ShiftModifier), false)
        }
        function press(newInstance, byKey) {
            if (root.isFolder) {
                // folder.url: already resolved ("~/...", relative paths)
                if (root.folderUrl) root.launch(folder.url, true); else folderDialog.open();
            } else if (root.mainUrl) root.launch(root.mainUrl, newInstance);
            else if (root.isTrash) root.openEntry("trash:/");
            else if (root.face === "launcher") helper.chooseLauncher("main");
            else root.toggleDrawer(byKey);
        }
        KeyItem {
            enabled: !root.isSystem
            name: faceTip.mainText
            description: faceTip.subText
            onActivated: modifiers => faceArea.press((modifiers & Qt.ShiftModifier) !== 0, true)
        }
        PlasmaCore.ToolTipArea {
            id: faceTip
            anchors.fill: parent
            active: !root.isSystem
            mainText: root.isFolder ? (root.folderUrl ? folder.folderName : i18n("No folder chosen"))
                    : (root.face === "clock" || root.face === "digital") ? Qt.formatTime(root.now, Qt.locale().timeFormat(Locale.ShortFormat))
                    : root.face === "date" ? Qt.formatDate(root.now, Qt.locale().dateFormat(Locale.LongFormat))
                    : root.isMeter || root.isTrash ? root.drawerTitle
                    : (root.mainData.name ?? i18n("No application"))
            subText: root.showsTime
                   ? [root.face === "date" ? "" : Qt.formatDate(root.now, Qt.locale().dateFormat(Locale.LongFormat)), i18n("Week %1", root.isoWeek(root.now)),
                      root.mainUrl && root.mainData.name ? i18n("Click opens %1", root.mainData.name) : ""].filter(t => t).join("\n")
                   : root.isTrash ? (trashState.count > 0 ? i18np("%1 item", "%1 items", trashState.count) : i18n("Empty"))
                   : root.isMeter ? (faceLoader.item?.lines ?? []).concat(root.mainUrl && root.mainData.name ? [i18n("Click opens %1", root.mainData.name)] : []).join("\n")
                   : root.isFolder ? (root.folderUrl ? i18np("%1 entry. Click to open the folder.", "%1 entries. Click to open the folder.", folder.count) : i18n("Click to choose a folder"))
                   : root.mainUrl ? [root.mainData.genericName ?? "",
                                     root.runningCount(root.mainUrl) > 0 ? i18n("Running. Click brings it forward, middle click opens a new window.") : ""].filter(t => t).join("\n")
                   : i18n("Click or drag an application here")
            textFormat: Text.PlainText
            location: Plasmoid.location
        }
        DragAndDrop.DropArea {
            id: faceDrop
            property bool dragInside: false
            anchors.fill: parent
            preventStealing: true
            onDragEnter: event => {
                const split = event.mimeData.hasUrls ? root.splitUrls(event.mimeData.urls) : { launchers: [], files: [] };
                const setsMain = root.takesAnyMain && event.mimeData.hasUrls;
                if (setsMain || split.launchers.length > 0 || (split.files.length > 0 && root.fieldTakesFiles)) dragInside = true;
                else event.ignore();
            }
            onDragLeave: dragInside = false
            onDrop: event => {
                dragInside = false;
                const split = root.splitUrls(event.mimeData.urls);
                if (root.takesAnyMain) {
                    const main = event.mimeData.urls[0].toString();
                    Plasmoid.configuration.mainUrl = main;
                    split.launchers.filter(u => u !== main).forEach(u => root.addToDrawer(u, -1));
                    return;
                }
                const launchers = split.launchers;
                // clock, calendar page, meter: a dropped application becomes the program behind the click
                if (!root.mainUrl && launchers.length > 0 && !root.isSystem) Plasmoid.configuration.mainUrl = launchers.shift();
                launchers.forEach(u => root.addToDrawer(u, -1));
                root.dropOnField(split.files, event.modifiers);
            }
        }
    }

    signal launchFeedbackRequested()
    Timer { id: launchFeedback; interval: 1; onTriggered: root.launchFeedbackRequested() }

    // Where the drawer opens on a horizontal panel, as in CDE: left edge flush with the tab,
    // directly on the panel's outer edge. Plasma centers a popup over its visual parent and
    // puts it against the parent's edge, so this anchor is as wide as the popup and lies on
    // the panel window's edge (top edge for a bottom panel, bottom edge for a top panel).
    Item {
        id: popupAnchor
        readonly property bool below: Plasmoid.location === PlasmaCore.Types.TopEdge
        x: tab.x
        y: below ? row.winSize.height - row.me.y - 1 : -row.me.y
        width: popup.width
        height: 1
    }

    PlasmaCore.Dialog {
        id: popup
        type: PlasmaCore.Dialog.PopupMenu
        flags: Qt.WindowStaysOnTopHint
        hideOnWindowDeactivate: true
        location: Plasmoid.location
        visualParent: root.vertical ? root : popupAnchor
        // DrawerPopup draws the thin dtwm frame itself; a Plasma background would add its
        // margins and leave out the border facing the panel
        backgroundHints: PlasmaCore.Dialog.NoBackground
        mainItem: DrawerPopup {
            id: drawerPopup
            drawer: root
            helper: helper
        }
    }
}
