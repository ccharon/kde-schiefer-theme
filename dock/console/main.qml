/*
 * Schiefer console: center part of the front panel, the workspace switch of CDE.
 *   [lock]  [desktops 2xn]  |  ([window buttons 2xm])  [lamp / EXIT]
 * Proportions from Solaris 10 (CDE 1.6, 74 px box); lock, lamp and EXIT are the CDE icons.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import plasma.applet.org.kde.schiefer.console

PlasmoidItem {
    id: root

    readonly property var cfg: Plasmoid.configuration
    readonly property int rows: Math.max(1, cfg.rows)

    // one CDE pixel: whole device pixels
    readonly property real dpr: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property real u: Math.max(1, Math.round(dpr)) / dpr
    // the raised box: from the top of the tab row across the panel spacing up to the neighbors;
    // its dark lower edge is the upper half of the ledge's dark line
    readonly property real boxTop: row.active ? -row.raiseAbove : 0
    readonly property real boxBottom: row.active ? (row.ledge ? row.ledgeY + u : row.winSize.height - row.me.y) : height
    readonly property real gapLeft: row.active ? Math.max(0, row.gapBefore) : 0
    readonly property real gapRight: row.active ? Math.max(0, row.gapAfter) : 0
    // CDE: next to a widget with a tab row, the tab row goes on as an empty piece up to the switch (7 and 8 CDE pixels)
    readonly property real adaptLeft: row.active && row.tabsBefore ? Math.round(7 * k) : 0
    readonly property real adaptRight: row.active && row.tabsAfter ? Math.round(8 * k) : 0
    // inside the box: below the front panel's and the box's light line, above the box's dark line
    readonly property real innerTop: boxTop + 2 * u
    readonly property real innerHeight: boxBottom - u - innerTop
    // CDE pixel -> logical pixel, from the box height
    readonly property real k: innerHeight / 74
    readonly property int sp: Math.max(2, Math.round(7 * k))      // gap between buttons
    readonly property int padTop: Math.round(6 * k)
    readonly property int rowHeight: Math.floor((innerHeight - padTop - Math.round(7 * k) - (rows - 1) * sp) / rows)
    readonly property real padLeft: adaptLeft + u + Math.round(8 * k)
    readonly property real padRight: Math.round(5 * k) + u + adaptRight
    // lamp and EXIT stack in the first two rows; with one row they share it
    readonly property int cellHeight: rows > 1 ? rowHeight : Math.floor((rowHeight - sp) / 2)
    // lock, lamp and EXIT share one pixel size: the largest that fits EXIT in a cell plus gap and the lock in the full height
    readonly property int iconScale: cfg.iconScale > 0 ? cfg.iconScale : Math.max(1, Math.min(
        Math.floor((cellHeight + sp - 2 * u) * dpr / 17),
        Math.floor((rows * rowHeight + (rows - 1) * sp - 2 * u) * dpr / 18)))

    readonly property int desktopCount: desktopInfo.numberOfDesktops
    readonly property int desktopColumns: Math.max(1, Math.ceil(desktopCount / rows))
    readonly property int desktopWidth: Math.round(cfg.desktopButtonWidth * Kirigami.Units.gridUnit)

    readonly property int taskCount: tasksModel.count
    // The window area grows by one column per window while the panel has room;
    // then the buttons get narrower, and below the minimum width "+N more" appears.
    readonly property int taskWidth: Math.round(cfg.taskButtonWidth * Kirigami.Units.gridUnit)
    readonly property int minTaskWidth: Math.min(taskWidth, Math.round(cfg.minTaskButtonWidth * Kirigami.Units.gridUnit))
    readonly property int minColumns: Math.max(1, cfg.minTaskColumns)
    readonly property int wantedColumns: {
        const c = Math.max(minColumns, Math.ceil(taskCount / rows));
        return cfg.maxTaskColumns > 0 ? Math.min(c, cfg.maxTaskColumns) : c;
    }
    readonly property int fitColumns: Math.max(1, Math.floor((taskArea.width + sp) / (minTaskWidth + sp)))
    readonly property int taskColumns: Math.max(1, Math.min(wantedColumns, fitColumns))
    readonly property int columnWidth: Math.min(taskWidth, Math.floor((taskArea.width - (taskColumns - 1) * sp) / taskColumns))
    readonly property int maxSlots: rows * taskColumns
    readonly property bool overflow: taskCount > maxSlots
    readonly property int shownTasks: overflow ? maxSlots - 1 : taskCount
    readonly property int taskPreferred: wantedColumns * taskWidth + (wantedColumns - 1) * sp
    readonly property int taskMinimum: minColumns * minTaskWidth + (minColumns - 1) * sp

    property int startupCount: 0

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    // option frontpanel-color: surfaces in the CDE front panel color instead of the window color;
    // children inherit it through Kirigami.Theme, FrameTint also tints the panel background
    Kirigami.Theme.inherit: !Scheme.usePanelColor
    Kirigami.Theme.backgroundColor: Scheme.usePanelColor ? Scheme.panelColor : undefined
    FrameTint {}
    // DockRow: the ledge of the front panel runs underneath; no tab row
    readonly property bool schieferLedge: true
    DockRow {
        id: row
        target: root
        vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    }
    Ledge { row: row }

    // below everything else, so the workspace buttons still take dragged windows
    DropShield { row: row }

    // empty tab piece between a tab row and the switch: light top and bottom like the tabs, the
    // edge toward the neighbor as on a tab, no edge toward the switch (the box edge follows)
    component TabAdapter: Item {
        id: adapter
        required property bool atLeft
        readonly property var motif: Scheme.motifColors(Kirigami.Theme.backgroundColor)
        readonly property real u: root.u
        visible: width > 0
        y: root.boxTop
        height: row.tabSize + Scheme.tabRaise
        Rectangle { width: parent.width; height: adapter.u; color: adapter.motif.top }
        Rectangle { y: parent.height - adapter.u; width: parent.width; height: adapter.u; color: adapter.motif.top }
        Rectangle {
            x: adapter.atLeft ? 0 : parent.width - adapter.u
            y: adapter.atLeft ? 0 : adapter.u
            width: adapter.u
            height: parent.height - (adapter.atLeft ? 0 : 2 * adapter.u)
            color: adapter.atLeft ? adapter.motif.top : adapter.motif.bottom
        }
    }
    TabAdapter {
        atLeft: true
        x: -root.gapLeft
        width: root.adaptLeft
    }
    TabAdapter {
        atLeft: false
        x: root.width + root.gapRight - root.adaptRight
        width: root.adaptRight
    }

    // raised box of the CDE workspace switch, one CDE pixel per edge, across the panel spacing
    // up to the adapters or the neighbors; vertical panels keep the etched lines in the layout
    Item {
        id: boxEdges
        visible: row.active
        readonly property var motif: Scheme.motifColors(Kirigami.Theme.backgroundColor)
        readonly property real u: root.u
        x: root.adaptLeft - root.gapLeft
        y: root.boxTop
        width: root.width + root.gapLeft + root.gapRight - root.adaptLeft - root.adaptRight
        height: root.boxBottom - root.boxTop
        Rectangle { width: parent.width; height: 2 * boxEdges.u; color: boxEdges.motif.top }
        Rectangle { width: boxEdges.u; height: parent.height; color: boxEdges.motif.top }
        Rectangle { x: parent.width - boxEdges.u; y: boxEdges.u; width: boxEdges.u; height: parent.height - boxEdges.u; color: boxEdges.motif.bottom }
        Rectangle { x: boxEdges.u; y: parent.height - boxEdges.u; width: parent.width - boxEdges.u; height: boxEdges.u; color: boxEdges.motif.bottom }
    }

    Layout.preferredWidth: layout.implicitWidth + padLeft + padRight - gapLeft - gapRight
    Layout.minimumWidth: Layout.preferredWidth - (cfg.showTasks ? taskPreferred - taskMinimum : 0)
    Layout.maximumWidth: Layout.preferredWidth
    Layout.fillWidth: true
    Layout.fillHeight: true

    Helper { id: helper }

    KeyGroup {
        id: keys
        content: root
        leave: row.vertical ? KeyGroup.Vertical : KeyGroup.Horizontal
    }
    Keys.onPressed: event => keys.handle(event)

    TaskManager.VirtualDesktopInfo { id: desktopInfo }
    TaskManager.ActivityInfo { id: activityInfo }
    TaskManager.TasksModel {
        id: tasksModel
        groupMode: TaskManager.TasksModel.GroupDisabled
        sortMode: TaskManager.TasksModel.SortVirtualDesktop
        separateLaunchers: false
        launcherList: []
        filterByVirtualDesktop: root.cfg.onlyCurrentDesktop
        virtualDesktop: desktopInfo.currentDesktop
        filterByActivity: true
        activity: activityInfo.currentActivity
        filterByScreen: false
    }

    function recountStartups() {
        let n = 0;
        for (let i = 0; i < taskRepeater.count; ++i) {
            const it = taskRepeater.itemAt(i);
            if (it && it.starting) ++n;
        }
        startupCount = n;
    }
    function desktopColor(i) {
        const fromScheme = cfg.desktopColorsFromScheme ? Scheme.desktopColors : [];
        const list = fromScheme.length ? fromScheme : cfg.desktopColors;
        return list.length ? list[i % list.length] : Kirigami.Theme.backgroundColor;
    }

    // etched vertical line (Motif separator)
    component Etch: Item {
        implicitWidth: 2
        Layout.fillHeight: true
        Rectangle { x: 0; width: 1; height: parent.height; color: Scheme.motifColors(Kirigami.Theme.backgroundColor).bottom }
        Rectangle { x: 1; width: 1; height: parent.height; color: Scheme.motifColors(Kirigami.Theme.backgroundColor).top }
    }

    component PanelButton: Item {
        id: pb
        property alias pressed: pbMouse.pressed
        property bool flat: false
        property string tip
        property string subTip
        signal clicked()
        Bevel {
            anchors.fill: parent
            visible: !pb.flat || (pbMouse.pressed && pbMouse.containsMouse)
            sunken: pbMouse.pressed && pbMouse.containsMouse
            depth: 1
            crisp: true
        }
        MouseArea { id: pbMouse; anchors.fill: parent; onClicked: pb.clicked() }
        KeyItem { name: pb.tip; description: pb.subTip; frameMargin: pb.flat ? -3 : 1; onActivated: pb.clicked() }
        PlasmaCore.ToolTipArea { anchors.fill: parent; mainText: pb.tip; subText: pb.subTip; location: Plasmoid.location }
    }

    RowLayout {
        id: layout
        x: root.padLeft - root.gapLeft
        y: root.innerTop + root.padTop
        // inverse of Layout.preferredWidth, so the window buttons shrink when the panel is full
        width: root.width + root.gapLeft + root.gapRight - root.padLeft - root.padRight
        height: root.rows * root.rowHeight + (root.rows - 1) * root.sp
        spacing: 0

        Etch { visible: !row.active }

        // ---------- left: lock, top aligned with the first row ----------
        Item {
            visible: root.cfg.showLockButton
            Layout.fillHeight: true
            Layout.preferredWidth: lockButton.width
            PanelButton {
                id: lockButton
                width: lockIcon.width + 2 * root.u
                height: lockIcon.height + 2 * root.u
                flat: true
                tip: i18n("Lock Screen")
                onClicked: helper.lockScreen()
                CdePixmap {
                    id: lockIcon
                    x: root.u
                    y: root.u
                    width: implicitWidth
                    height: implicitHeight
                    wantedScale: root.iconScale
                    source: ":/schiefer/cde/Fplock.s.pm"
                    base: Kirigami.Theme.backgroundColor
                }
            }
        }

        // ---------- Desktops ----------
        Item {
            Layout.fillHeight: true
            Layout.leftMargin: root.cfg.showLockButton ? Math.round(14 * root.k) : 0
            Layout.preferredWidth: root.desktopColumns * root.desktopWidth + (root.desktopColumns - 1) * root.sp
            Repeater {
                model: root.desktopCount
                delegate: Item {
                    id: desk
                    required property int index
                    readonly property string desktopId: desktopInfo.desktopIds[index] ?? ""
                    readonly property bool current: desktopId === desktopInfo.currentDesktop
                    readonly property color color: root.desktopColor(index)
                    // row by row like KWin: 1 2 / 3 4
                    x: (index % root.desktopColumns) * (root.desktopWidth + root.sp)
                    y: Math.floor(index / root.desktopColumns) * (root.rowHeight + root.sp)
                    width: root.desktopWidth
                    height: root.rowHeight

                    readonly property bool down: current || (deskMouse.pressed && deskMouse.containsMouse)
                    readonly property var motif: Scheme.motifColors(color)
                    // CDE toggle with 3 px edge: set fully sunken, otherwise raised by 2 px in a
                    // sunken 1 px ring; the face keeps the workspace color either way
                    Bevel {
                        anchors.fill: parent
                        base: desk.color
                        sunken: true
                        depth: desk.down ? 3 : 1
                        crisp: true
                        outline: dropArea.containsDrag
                    }
                    Bevel {
                        visible: !desk.down
                        x: root.u
                        y: root.u
                        width: parent.width - 2 * root.u
                        height: parent.height - 2 * root.u
                        base: desk.color
                        depth: 2
                        crisp: true
                    }
                    // embossed label as in CDE (DtControl): white with a shadow in the dark edge color
                    // one pixel down and right; where Motif writes black, black with the light edge
                    Repeater {
                        model: 2
                        delegate: PlasmaComponents3.Label {
                            required property int index
                            x: 4 * root.u + Math.round(4 * root.k) + (index === 0 ? root.u : 0)
                            y: (index === 0 ? root.u : 0) + (desk.down ? root.u : 0)
                            width: desk.width - 2 * (4 * root.u + Math.round(4 * root.k))
                            height: desk.height
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: desktopInfo.desktopNames[desk.index] ?? ""
                            color: index === 1 ? desk.motif.foreground : Qt.colorEqual(desk.motif.foreground, "#ffffff") ? desk.motif.bottom : desk.motif.top
                            Accessible.ignored: index === 0
                        }
                    }
                    MouseArea {
                        id: deskMouse
                        anchors.fill: parent
                        onClicked: helper.setCurrentDesktop(desk.desktopId)
                    }
                    KeyItem {
                        name: desktopInfo.desktopNames[desk.index] ?? ""
                        role: Accessible.RadioButton
                        checkable: true
                        checked: desk.current
                        surface: desk.color
                        onActivated: helper.setCurrentDesktop(desk.desktopId)
                    }
                    DropArea {
                        id: dropArea
                        anchors.fill: parent
                        keys: ["application/x-schiefer-task"]
                        onDropped: drop => {
                            // looked up by window id: rows can move while the drag runs
                            const id = drop.getDataAsString("application/x-schiefer-task");
                            for (let r = 0; id && r < tasksModel.count; ++r) {
                                const idx = tasksModel.makeModelIndex(r);
                                const ids = tasksModel.data(idx, TaskManager.AbstractTasksModel.WinIdList) ?? [];
                                if (Array.from(ids).some(w => String(w) === id)) {
                                    tasksModel.requestVirtualDesktops(idx, [desk.desktopId]);
                                    break;
                                }
                            }
                            drop.accept(Qt.MoveAction);
                        }
                    }
                }
            }
            // the mouse wheel switches desktops, one per notch
            WheelNotch { id: notch }
            WheelHandler {
                // by default only events reported as a mouse; on Wayland a wheel can count as a touchpad
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    const steps = notch.steps(event.angleDelta, null);
                    if (steps === 0) return;
                    const ids = desktopInfo.desktopIds;
                    if (ids.length === 0) return;
                    const cur = ids.indexOf(desktopInfo.currentDesktop);
                    const next = ((cur - steps) % ids.length + ids.length) % ids.length;
                    helper.setCurrentDesktop(ids[next]);
                }
            }
        }

        Etch { visible: root.cfg.showTasks; Layout.leftMargin: root.sp }

        // ---------- Window buttons (optional; the icon box takes over otherwise) ----------
        // Hidden buttons still exist so the launch lamp keeps counting.
        Item {
            id: taskArea
            visible: root.cfg.showTasks
            Layout.leftMargin: root.sp
            Layout.fillHeight: true
            Layout.fillWidth: true
            Layout.preferredWidth: root.taskPreferred
            Layout.minimumWidth: root.taskMinimum
            Layout.maximumWidth: root.taskPreferred

            // empty, flat sunken wells for free slots
            Repeater {
                model: root.taskColumns * root.rows
                delegate: Bevel {
                    required property int index
                    x: Math.floor(index / root.rows) * (root.columnWidth + root.sp)
                    y: (index % root.rows) * (root.rowHeight + root.sp)
                    width: root.columnWidth
                    height: root.rowHeight
                    depth: 1
                    sunken: true
                    filled: false
                    visible: index >= root.shownTasks && !(root.overflow && index === root.maxSlots - 1)
                }
            }

            Repeater {
                id: taskRepeater
                model: tasksModel
                delegate: TaskButton {
                    tasksModel: tasksModel
                    visible: index < root.shownTasks
                    x: Math.floor(index / root.rows) * (root.columnWidth + root.sp)
                    y: (index % root.rows) * (root.rowHeight + root.sp)
                    width: root.columnWidth
                    height: root.rowHeight
                    onStartingChanged: Qt.callLater(root.recountStartups)
                    Component.onCompleted: Qt.callLater(root.recountStartups)
                    Component.onDestruction: Qt.callLater(root.recountStartups)
                }
            }

            // "+N": more windows in a list
            Item {
                id: moreButton
                visible: root.overflow
                x: (root.maxSlots - 1 - (root.maxSlots - 1) % root.rows) / root.rows * (root.columnWidth + root.sp)
                y: ((root.maxSlots - 1) % root.rows) * (root.rowHeight + root.sp)
                width: root.columnWidth
                height: root.rowHeight
                Bevel { anchors.fill: parent; sunken: overflowPopup.visible || moreMouse.pressed }
                Row {
                    anchors.centerIn: parent
                    spacing: Kirigami.Units.smallSpacing
                    MotifArrow {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 11; height: 6
                        up: !overflowPopup.visible
                    }
                    PlasmaComponents3.Label {
                        textFormat: Text.PlainText
                        text: root.columnWidth < Kirigami.Units.gridUnit * 8 ? "+" + (root.taskCount - root.shownTasks)
                            : i18np("%1 more window", "%1 more windows", root.taskCount - root.shownTasks)
                    }
                }
                MouseArea { id: moreMouse; anchors.fill: parent; onClicked: overflowPopup.toggle(false) }
                KeyItem {
                    name: i18np("%1 more window", "%1 more windows", root.taskCount - root.shownTasks)
                    role: Accessible.ButtonMenu
                    onActivated: overflowPopup.toggle(true)
                }
            }
        }

        // ---------- right: lamp and EXIT ----------
        ColumnLayout {
            visible: root.cfg.showExitButton
            Layout.fillHeight: true
            Layout.leftMargin: Math.round(9 * root.k)
            Layout.preferredWidth: Math.max(lamp.width, exitIcon.width + 2 * root.u)
            spacing: root.sp

            // busy lamp: blinks while an application is starting
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: root.cellHeight
                CdePixmap {
                    id: lamp
                    readonly property bool lit: root.startupCount > 0 && blink.on
                    x: Math.round((parent.width - width) / 2 / root.u) * root.u
                    y: Math.round((parent.height - height) / 2 / root.u) * root.u
                    width: implicitWidth
                    height: implicitHeight
                    wantedScale: root.iconScale
                    source: lit ? ":/schiefer/cde/FpliteY.s.pm" : ":/schiefer/cde/Fplite.s.pm"
                    base: Kirigami.Theme.backgroundColor
                }
                Timer {
                    id: blink
                    property bool on: true
                    interval: 300; repeat: true
                    running: root.startupCount > 0
                    onRunningChanged: on = true
                    onTriggered: on = !on
                }
            }
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: root.cellHeight
                PanelButton {
                    x: Math.round((parent.width - width) / 2 / root.u) * root.u
                    y: Math.round((parent.height - height) / 2 / root.u) * root.u
                    width: exitIcon.width + 2 * root.u
                    height: exitIcon.height + 2 * root.u
                    flat: true
                    // as in CDE: end the session; today that usually means power off or sleep,
                    // so this opens the KDE dialog with all choices
                    tip: i18n("Leave…")
                    subTip: i18n("Sleep, hibernate, restart, shut down or log out")
                    onClicked: helper.powerPrompt()
                    CdePixmap {
                        id: exitIcon
                        x: root.u
                        y: root.u
                        width: implicitWidth
                        height: implicitHeight
                        wantedScale: root.iconScale
                        source: ":/schiefer/cde/Fpexit.s.pm"
                        base: Kirigami.Theme.backgroundColor
                    }
                }
            }
        }

        Etch { visible: !row.active }
    }

    PlasmaCore.Dialog {
        id: overflowPopup
        type: PlasmaCore.Dialog.PopupMenu
        flags: Qt.WindowStaysOnTopHint
        hideOnWindowDeactivate: true
        location: Plasmoid.location
        visualParent: moreButton
        backgroundHints: PlasmaCore.Dialog.SolidBackground
        // the list is filled before the popup opens: the dialog takes its size from it
        property bool filled: false
        function toggle(byKey) {
            if (visible) {
                visible = false;
                return;
            }
            filled = true;
            overflowList.forceLayout();
            visible = true;
            overflowList.forceActiveFocus();
            if (byKey) overflowKeys.enterEnd(false);
        }
        onVisibleChanged: if (!visible) filled = false
        mainItem: Column {
            id: overflowList
            spacing: root.sp
            focus: true
            KeyGroup { id: overflowKeys; content: overflowList }
            Keys.onPressed: event => overflowKeys.handle(event)
            Keys.onEscapePressed: overflowPopup.visible = false
            width: root.taskWidth + Kirigami.Units.gridUnit * 4
            // popup in the front panel color like CDE drawers (option frontpanel-color)
            Kirigami.Theme.inherit: !Scheme.usePanelColor
            Kirigami.Theme.backgroundColor: Scheme.usePanelColor ? Scheme.panelColor : undefined
            FrameTint {}
            Repeater {
                model: overflowPopup.filled ? tasksModel : null
                delegate: TaskButton {
                    tasksModel: tasksModel
                    width: parent.width
                    height: Math.max(root.rowHeight, Kirigami.Units.iconSizes.small + 12)
                    showTooltip: false
                    onActivated: overflowPopup.visible = false
                }
            }
        }
    }
}
