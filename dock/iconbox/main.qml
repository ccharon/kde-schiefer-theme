/*
 * Schiefer icon box: all windows in a panel at the screen edge, alone or below the status
 * tiles ("Dodge Windows" mode). Two views:
 *   list:  icon manager as in twm/FvwmIconMan, icon on the left, title to its right
 *   icons: icon box as in mwm, image in a frame, label below
 * Windows of one application stay together in the order they were opened. Only when
 * they no longer fit are they grouped; a click on a group brings its last used window forward,
 * a click on the group of the active application opens a drawer with the single windows.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQml.Models
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import plasma.applet.org.kde.schiefer.iconbox

PlasmoidItem {
    id: root

    readonly property var cfg: Plasmoid.configuration
    readonly property bool vertical: Plasmoid.formFactor !== PlasmaCore.Types.Horizontal
    readonly property bool listMode: cfg.display !== "icons"
    readonly property int lanes: Math.max(1, cfg.columns)
    readonly property int pad: Kirigami.Units.smallSpacing

    readonly property string currentDesktop: desktopInfo.currentDesktop ?? ""
    readonly property string currentActivity: activityInfo.currentActivity

    readonly property bool showTitle: cfg.showTitle
    readonly property int titleHeight: showTitle ? titleLabel.implicitHeight + pad + 4 : 0
    // dtwm icon box: title bar and well in the inactive frame color (CDE color set 2)
    readonly property color boxColor: Scheme.inactiveTitle.valid ? Scheme.inactiveTitle : Kirigami.Theme.backgroundColor
    readonly property color boxTextColor: Scheme.inactiveTitleText.valid ? Scheme.inactiveTitleText : Kirigami.Theme.textColor
    // dtwm fills the well with the select color of the box (the scroll bar trough color)
    readonly property color wellColor: Scheme.motifColors(boxColor).select
    // the active window in the active frame color (CDE color set 1), as dtwm draws the focused icon
    readonly property color activeColor: Scheme.activeTitle.valid ? Scheme.activeTitle : Kirigami.Theme.highlightColor
    readonly property color activeTextColor: Scheme.activeTitleText.valid ? Scheme.activeTitleText : Kirigami.Theme.highlightedTextColor
    // dtwm: XmFrame (thin raised edge) around the scrolled window, 3 px margin and spacing inside
    readonly property int frameMargin: 1 + 3

    // icon view: image size from the column width, cell = image + one-line label strip
    // the scroll bar width stays reserved, else showing it shrinks the icons until it hides again
    readonly property int laneWidth: Math.floor((frame.width - 2 * frameMargin - 4 - scrollBar.implicitWidth - 3) / lanes)
    readonly property int iconSize: Math.max(Kirigami.Units.iconSizes.small, Math.min(Kirigami.Units.iconSizes.large, Math.floor(laneWidth * 0.5)))
    // tile + 1 px gap + one-line label strip (dtwm icon) + spacing
    readonly property int cellLength: iconSize + 10 + 2 * pad + Math.ceil(fontMetrics.height) + 4 + 1
    // height of an entry in the list view (WindowRow)
    readonly property int rowHeight: Kirigami.Units.iconSizes.medium + 2 * Kirigami.Units.smallSpacing + 4

    // ---------- Grouping only when space runs out ----------
    // Length all windows would need without groups, against the room the well has
    // (plus what a vertical panel could still grow). Both stay the same when grouping
    // changes, so the decision does not swing back and forth.
    readonly property int ungroupedLength: {
        let n = 0, visible = 0;
        for (let i = 0; i < sectionRepeater.count; ++i) {
            const l = sectionRepeater.itemAt(i)?.ungroupedLength ?? 0;
            if (l > 0) { n += l; ++visible; }
        }
        return n + Math.max(0, visible - 1) * sections.spacing + openLabelLine;
    }
    readonly property int availableLength: flick.height + fit.growRoom
    readonly property bool wantTight: cfg.groupWindows && flick.height > 0 && ungroupedLength > availableLength
    property bool tight: false
    onWantTightChanged: tightTimer.restart()
    // panel resizes come in several steps; decide once they settle
    Timer { id: tightTimer; interval: 300; onTriggered: root.tight = root.wantTight }

    // icon view: room for the second line of an opened label in the last row
    readonly property int openLabelLine: listMode ? 0 : Math.ceil(fontMetrics.height)
    readonly property int contentLength: sections.implicitHeight + openLabelLine
    // length of title, frame and well including edges, without the outer margin
    readonly property int naturalLength: (showTitle ? titleHeight + 2 : 0) + 2 * frameMargin + 4 + Math.max(contentLength, emptyLabel.implicitHeight + 2 * pad)
    readonly property int minimumLength: (showTitle ? titleHeight + 2 : 0) + 2 * frameMargin + 4 + Kirigami.Units.gridUnit * 2

    // position in the panel window (PanelFit): like the status tiles, title and well keep
    // a 3 px gap to the visible panel edges on all sides
    PanelFit {
        id: fit
        target: root
        vertical: root.vertical
    }
    readonly property int totalCount: {
        let n = 0;
        for (let i = 0; i < sectionRepeater.count; ++i) n += sectionRepeater.itemAt(i)?.count ?? 0;
        return n;
    }

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    // option frontpanel-color: surfaces in the CDE front panel color instead of the window color;
    // children inherit it through Kirigami.Theme, FrameTint also tints the panel background
    Kirigami.Theme.inherit: !Scheme.usePanelColor
    Kirigami.Theme.backgroundColor: Scheme.usePanelColor ? Scheme.panelColor : undefined
    FrameTint {}
    Plasmoid.icon: "view-list-icons"

    Layout.fillWidth: vertical
    Layout.fillHeight: !vertical
    Layout.preferredHeight: vertical ? (fit.alone ? fit.lengthFor(naturalLength) : naturalLength + 2 * pad) : -1
    Layout.minimumHeight: vertical ? (fit.alone ? fit.lengthFor(minimumLength) : minimumLength + 2 * pad) : -1
    Layout.preferredWidth: vertical ? -1 : Kirigami.Units.gridUnit * 14
    Layout.minimumWidth: vertical ? -1 : Kirigami.Units.gridUnit * 8

    FontMetrics { id: fontMetrics; font: Kirigami.Theme.smallFont }
    // mouse over the box (Section freezes the "most recently used" order meanwhile)
    readonly property bool hovered: boxHover.hovered
    HoverHandler { id: boxHover }

    // ---------- Keyboard ----------
    KeyGroup {
        id: keys
        content: root
        leave: root.vertical ? KeyGroup.Vertical : KeyGroup.Horizontal
    }
    Keys.onPressed: event => keys.handle(event)
    readonly property bool keyboardInside: keys.active
    // scrolls the well so that the entry is in view
    function reveal(entry) {
        const top = entry.mapToItem(sections, 0, 0).y;
        flick.contentY = Math.max(0, Math.max(top + entry.height - flick.height, Math.min(flick.contentY, top)));
    }
    TaskManager.VirtualDesktopInfo { id: desktopInfo }
    TaskManager.ActivityInfo { id: activityInfo }

    function desktopColor(i) {
        const fromScheme = cfg.desktopColorsFromScheme ? Scheme.desktopColors : [];
        const list = fromScheme.length ? fromScheme : cfg.desktopColors;
        return list.length ? list[i % list.length] : Kirigami.Theme.backgroundColor;
    }

    // ---------- Group drawer ----------
    property var groupModel: null          // TasksModel of the open group
    property var groupPersistent: null     // QPersistentModelIndex of the group (rows move as windows come and go)
    property int groupRow: -1              // current row of the group
    readonly property var groupIndex: groupModel && groupRow >= 0 ? groupModel.makeModelIndex(groupRow) : null
    property Item groupAnchor: null
    property string groupTitle: ""
    readonly property bool groupVisible: groupPopup.visible

    function toggleGroup(model, index, anchor, byKey) {
        if (groupPopup.visible && groupAnchor === anchor) {
            closeGroup();
            return;
        }
        groupModel = model;
        groupPersistent = model.makePersistentModelIndex(index.row);
        groupRow = index.row;
        groupAnchor = anchor;
        groupTitle = model.data(index, TaskManager.AbstractTasksModel.AppName) || "";
        // order by use, frozen while the list is open
        groupSnapshot = groupOrder.usageKeys(model, model.makeModelIndex(index.row));
        groupRanks = groupOrder.ranks(model, model.makeModelIndex(index.row), "", groupSnapshot);
        groupList.openedByKey = byKey === true;
        groupPopup.visible = true;
    }
    function closeGroup() {
        groupPopup.visible = false;
    }
    // follow the group's row; close when it is gone or no longer a group (one window left)
    function checkGroup() {
        if (!groupPopup.visible || !groupModel) return;
        if (!groupPersistent || !groupPersistent.valid) { closeGroup(); return; }
        groupRow = groupPersistent.row;
        if (groupModel.data(groupModel.makeModelIndex(groupRow), TaskManager.AbstractTasksModel.IsGroupParent) !== true) {
            closeGroup();
            return;
        }
        groupTitle = groupModel.data(groupModel.makeModelIndex(groupRow), TaskManager.AbstractTasksModel.AppName) || "";
        groupRanks = groupOrder.ranks(groupModel, groupModel.makeModelIndex(groupRow), "", groupSnapshot);
    }
    // order of the windows in the open group (TaskOrder ranks by child row)
    TaskOrder { id: groupOrder }
    property var groupRanks: []
    property var groupSnapshot: []
    Connections {
        target: root.groupModel
        function onRowsInserted() { root.checkGroup(); }
        function onRowsRemoved() { root.checkGroup(); }
        function onRowsMoved() { root.checkGroup(); }
        function onLayoutChanged() { root.checkGroup(); }
        function onDataChanged(topLeft, bottomRight, roles) {
            if (root.relevantRoles(roles, root.groupModel, topLeft)) root.checkGroup();
        }
        function onModelReset() { root.closeGroup(); }
    }

    // children of a group in opening order: [{ index, active, time }]
    function groupChildren(model, index) {
        const list = [];
        const n = model.rowCount(index);
        for (let c = 0; c < n; ++c) {
            const ci = model.makeModelIndex(index.row, c);
            const t = model.data(ci, TaskManager.AbstractTasksModel.LastActivated);
            list.push({ index: ci, active: model.data(ci, TaskManager.AbstractTasksModel.IsActive) === true,
                        time: t ? (new Date(t).getTime() || 0) : 0 });
        }
        return list;
    }
    // Click on a group: if none of its windows is active, bring the most recently used one
    // forward; if one is active (or the list is open), open or close the list. With the keyboard always
    // the list: no window is active while the panel has the focus.
    function clickGroup(model, index, anchor, byKey) {
        const list = groupChildren(model, index);
        if (byKey || list.some(w => w.active) || (groupPopup.visible && groupAnchor === anchor) || list.length === 0) {
            toggleGroup(model, index, anchor, byKey);
            return;
        }
        let pick = 0;
        for (let i = 1; i < list.length; ++i) if (list[i].time > list[pick].time) pick = i;
        model.requestActivate(list[pick].index);
    }
    // mouse wheel on a group: next or previous window in opening order
    function cycleGroup(model, index, step) {
        const list = groupChildren(model, index);
        if (list.length === 0) return;
        const a = list.findIndex(w => w.active);
        let pick;
        if (a < 0) {
            pick = 0;
            for (let i = 1; i < list.length; ++i) if (list[i].time > list[pick].time) pick = i;
        } else {
            pick = (a + step + list.length) % list.length;
        }
        model.requestActivate(list[pick].index);
    }

    // roles that change order or grouping; geometry and title updates stream in constantly.
    // IsActive stands for LastActivated, which the task models update without a dataChanged of its own.
    readonly property var orderRoles: [TaskManager.AbstractTasksModel.AppId, TaskManager.AbstractTasksModel.AppName,
        TaskManager.AbstractTasksModel.LastActivated, TaskManager.AbstractTasksModel.IsActive, TaskManager.AbstractTasksModel.IsGroupParent,
        TaskManager.AbstractTasksModel.ChildCount, TaskManager.AbstractTasksModel.WinIdList]
    // the title only counts for windows without AppName: TaskOrder clusters those by title
    function relevantRoles(roles, model, index) {
        if (!roles || roles.length === 0 || roles.some(r => orderRoles.includes(r)))
            return true;
        return roles.includes(Qt.DisplayRole) && !!model && !!index
            && !model.data(index, TaskManager.AbstractTasksModel.AppName);
    }

    // wheel on a group: one window per notch
    WheelNotch { id: notch }
    readonly property alias wheelNotch: notch

    // ---------- Shared window menu ----------
    // persistent, so an action hits the same window after rows moved; null once it is gone
    property var menuModel: null
    property var menuPersistent: null
    function menuIndex() {
        if (!menuModel || !menuPersistent || !menuPersistent.valid) return null;
        const p = menuPersistent.parent;
        return p.valid ? menuModel.makeModelIndex(p.row, menuPersistent.row) : menuModel.makeModelIndex(menuPersistent.row);
    }
    function role(r) {
        const i = menuIndex();
        return i ? menuModel.data(i, r) : undefined;
    }
    function menuRequest(fn) {
        const i = menuIndex();
        if (i) fn(i);
    }
    function showMenu(model, index, anchor) {
        menuModel = model;
        menuPersistent = index.parent.valid ? model.makePersistentModelIndex(index.parent.row, index.row)
                                            : model.makePersistentModelIndex(index.row);
        windowMenu.visualParent = anchor;
        windowMenu.openRelative();
    }

    // area for title and well: alone in the panel, the inner area of the window
    // (beyond the applet); otherwise the applet minus the margin
    Item {
        id: area
        x: fit.alone ? fit.innerX : root.pad
        y: fit.alone ? fit.innerY : root.pad
        width: fit.alone ? fit.innerWidth : root.width - 2 * root.pad
        height: fit.alone ? fit.innerHeight : root.height - 2 * root.pad
    }

    // ---------- Title bar like the dtwm icon box window: window menu button and title field,
    // in the inactive frame color (the icon box is never the active window in dtwm) ----------
    Item {
        id: title
        visible: root.showTitle
        anchors { left: area.left; right: area.right; top: area.top }
        height: root.titleHeight
        Item {
            id: boxMenuButton
            width: parent.height
            height: parent.height
            Bevel {
                anchors.fill: parent
                depth: 1
                sunken: boxMenuMouse.pressed || boxMenu.status === PlasmaExtras.Menu.Open
                base: root.boxColor
            }
            // the bar of the Motif window menu button
            Bevel {
                anchors.centerIn: parent
                width: Math.round(parent.width * 0.55)
                height: 3
                depth: 1
                base: root.boxColor
            }
            MouseArea {
                id: boxMenuMouse
                anchors.fill: parent
                onPressed: boxMenu.openRelative()
            }
            KeyItem {
                name: i18n("Icon Box Menu")
                surface: root.boxColor
                onActivated: boxMenu.openRelative()
            }
            PlasmaExtras.Menu {
                id: boxMenu
                visualParent: boxMenuButton
                placement: root.vertical && Plasmoid.location === PlasmaCore.Types.RightEdge ? PlasmaExtras.Menu.LeftPosedTopAlignedPopup
                         : root.vertical ? PlasmaExtras.Menu.RightPosedTopAlignedPopup : PlasmaExtras.Menu.TopPosedLeftAlignedPopup
                PlasmaExtras.MenuItem {
                    text: root.cfg.display === "icons" ? i18n("Show as List") : i18n("Show as Icons")
                    icon: root.cfg.display === "icons" ? "view-list-details" : "view-list-icons"
                    onClicked: Plasmoid.configuration.display = root.cfg.display === "icons" ? "list" : "icons"
                }
                PlasmaExtras.MenuItem {
                    text: i18n("Only the Current Desktop")
                    checkable: true
                    checked: root.cfg.onlyCurrentDesktop
                    onClicked: Plasmoid.configuration.onlyCurrentDesktop = !root.cfg.onlyCurrentDesktop
                }
                PlasmaExtras.MenuItem { separator: true }
                PlasmaExtras.MenuItem {
                    text: i18n("Configure Icon Box…")
                    icon: "configure"
                    onClicked: Plasmoid.internalAction("configure").trigger()
                }
            }
        }
        Item {
            anchors { left: boxMenuButton.right; right: parent.right; top: parent.top; bottom: parent.bottom }
            Bevel { anchors.fill: parent; depth: 1; base: root.boxColor }
            PlasmaComponents3.Label {
                id: titleLabel
                textFormat: Text.PlainText
                anchors.centerIn: parent
                width: parent.width - 2 * root.pad
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                // dtwm default icon box title, also in its German catalog
                text: i18n("Icons")
                font: Kirigami.Theme.smallFont
                color: root.boxTextColor
            }
        }
    }

    // ---------- Frame with a sunken well and a scroll bar, like the dtwm icon box ----------
    Bevel {
        id: frame
        anchors {
            left: area.left; right: area.right; bottom: area.bottom
            top: root.showTitle ? title.bottom : area.top
            topMargin: root.showTitle ? 2 : 0
        }
        depth: 1
        base: root.boxColor
    }
    Bevel {
        id: well
        anchors {
            left: frame.left; top: frame.top; bottom: frame.bottom
            right: scrollBar.visible ? scrollBar.left : frame.right
            margins: root.frameMargin
            rightMargin: scrollBar.visible ? 3 : root.frameMargin
        }
        sunken: true
        depth: 1
        base: root.boxColor
        fill: root.wellColor
    }
    // drawn by the Qt style; shown only on overflow, so a short box does not lose width to it
    QQC2.ScrollBar {
        id: scrollBar
        anchors {
            right: frame.right; top: frame.top; bottom: frame.bottom
            margins: root.frameMargin
        }
        visible: flick.interactive
        policy: QQC2.ScrollBar.AlwaysOn
        orientation: Qt.Vertical
    }

    Flickable {
        id: flick
        anchors.fill: well
        anchors.margins: 2
        clip: true
        contentWidth: width
        contentHeight: root.contentLength
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        QQC2.ScrollBar.vertical: scrollBar

        Column {
            id: sections
            width: flick.width
            spacing: root.pad
            Repeater {
                id: sectionRepeater
                // current desktop only: one section without a heading
                model: root.cfg.onlyCurrentDesktop ? [root.currentDesktop] : desktopInfo.desktopIds
                delegate: Section {
                    required property string modelData
                    required property int index
                    width: sections.width
                    // an opened label in the last row reaches over the next section's header
                    z: sectionRepeater.count - index
                    box: root
                    desktopId: modelData
                    showHeader: !root.cfg.onlyCurrentDesktop
                    headerText: desktopInfo.desktopNames[index] ?? ""
                    headerColor: root.desktopColor(index)
                }
            }
        }
        WheelHandler {
            enabled: flick.interactive
            onWheel: event => flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, flick.contentY - event.angleDelta.y))
        }
    }

    PlasmaComponents3.Label {
        id: emptyLabel
        textFormat: Text.PlainText
        anchors.centerIn: well
        width: well.width - 2 * root.pad
        visible: root.totalCount === 0
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: i18n("No windows")
        font: Kirigami.Theme.smallFont
        opacity: 0.6
    }

    PlasmaCore.Dialog {
        id: groupPopup
        type: PlasmaCore.Dialog.PopupMenu
        flags: Qt.WindowStaysOnTopHint
        hideOnWindowDeactivate: true
        location: Plasmoid.location
        visualParent: root.groupAnchor
        // CDE subpanel (common/Subpanel.qml) draws its own frame
        backgroundHints: PlasmaCore.Dialog.NoBackground
        onVisibleChanged: if (!visible) root.groupAnchor = null
        mainItem: Subpanel {
            id: groupList
            title: root.groupTitle
            contentWidth: Kirigami.Units.gridUnit * 16
            contentHeight: groupRows.implicitHeight
            onCloseRequested: root.closeGroup()
            Keys.onEscapePressed: root.closeGroup()
            // popup in the front panel color like CDE drawers (option frontpanel-color)
            Kirigami.Theme.inherit: !Scheme.usePanelColor
            Kirigami.Theme.backgroundColor: Scheme.usePanelColor ? Scheme.panelColor : undefined
            FrameTint {}

            // windows of the group, most recently used first; placed by rank, the Repeater
            // runs over the unsorted children so index is the child row
            Item {
                id: groupRows
                anchors.fill: parent
                implicitHeight: childRepeater.count > 0 ? childRepeater.count * (root.rowHeight + 2) - 2 : 0
                Repeater {
                    id: childRepeater
                    model: DelegateModel {
                        model: groupPopup.visible ? root.groupModel : null
                        rootIndex: root.groupIndex ?? root.groupModel?.makeModelIndex(-1)
                        delegate: WindowRow {
                            id: child
                            required property int index
                            readonly property int rank: root.groupRanks[index] ?? index
                            y: rank * (root.rowHeight + 2)
                            width: groupRows.width
                            height: root.rowHeight
                            tasksModel: root.groupModel
                            modelIndex: root.groupModel.makeModelIndex(root.groupRow, index)
                            box: root
                            inGroupPopup: true
                        }
                    }
                }
            }
        }
    }

    PlasmaExtras.Menu {
        id: windowMenu
        placement: Plasmoid.location === PlasmaCore.Types.RightEdge ? PlasmaExtras.Menu.LeftPosedTopAlignedPopup
                 : Plasmoid.location === PlasmaCore.Types.LeftEdge ? PlasmaExtras.Menu.RightPosedTopAlignedPopup
                 : PlasmaExtras.Menu.TopPosedLeftAlignedPopup
        readonly property bool isGroup: root.role(TaskManager.AbstractTasksModel.IsGroupParent) === true
        readonly property bool minimized: root.role(TaskManager.AbstractTasksModel.IsMinimized) === true
        readonly property bool maximized: root.role(TaskManager.AbstractTasksModel.IsMaximized) === true
        readonly property bool allDesktops: root.role(TaskManager.AbstractTasksModel.IsOnAllVirtualDesktops) === true
        PlasmaExtras.MenuItem {
            text: windowMenu.isGroup ? (windowMenu.minimized ? i18n("Restore All") : i18n("Minimize All"))
                                     : (windowMenu.minimized ? i18n("Restore") : i18n("Minimize"))
            icon: windowMenu.minimized ? "window-restore" : "window-minimize"
            onClicked: root.menuRequest(i => root.menuModel.requestToggleMinimized(i))
        }
        PlasmaExtras.MenuItem {
            visible: !windowMenu.isGroup
            text: windowMenu.maximized ? i18n("Unmaximize") : i18n("Maximize")
            icon: windowMenu.maximized ? "window-restore" : "window-maximize"
            enabled: root.role(TaskManager.AbstractTasksModel.IsMaximizable) === true
            onClicked: root.menuRequest(i => root.menuModel.requestToggleMaximized(i))
        }
        PlasmaExtras.MenuItem {
            visible: !windowMenu.isGroup
            text: windowMenu.allDesktops ? i18n("Only on This Desktop") : i18n("On All Desktops")
            icon: "virtual-desktops"
            onClicked: root.menuRequest(i => root.menuModel.requestVirtualDesktops(i, windowMenu.allDesktops ? [root.currentDesktop] : []))
        }
        PlasmaExtras.MenuItem {
            text: i18n("New Window")
            icon: "window-new"
            onClicked: root.menuRequest(i => root.menuModel.requestNewInstance(i))
        }
        PlasmaExtras.MenuItem { separator: true }
        PlasmaExtras.MenuItem {
            text: windowMenu.isGroup ? i18n("Close All") : i18n("Close")
            icon: "window-close"
            onClicked: root.menuRequest(i => root.menuModel.requestClose(i))
        }
    }

    // only for tools/screenshot.sh: SCHIEFER_DOCK_OPEN=<application name> opens this group
    Helper { id: helper }
    readonly property string testGroup: helper.testValue()
}
