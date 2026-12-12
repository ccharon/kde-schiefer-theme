/*
 * Schiefer status tiles: the Plasma system tray entries as square
 * Motif tiles like the Window Maker dockapps, in a grid of columns x rows
 * (screen terms, filled row by row). Active entries get a tile, the others
 * and those that do not fit sit in a list behind the arrow tile.
 * With the panel to themselves the tiles keep their size and set the panel
 * thickness to fit the grid; in a shared panel they fit into its thickness.
 * The Plasma system tray must be in the same panel; the bridge hides it.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import plasma.applet.org.kde.schiefer.tiles

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor !== PlasmaCore.Types.Horizontal
    readonly property int sp: 2
    // margin between the tile group and the visible panel edge, equal on all sides
    readonly property int gap: fit.gap

    // position in the panel window (PanelFit): the tiles sit centered between the visible
    // edges, and the reported length is reduced by the extra Plasma padding
    PanelFit {
        id: fit
        target: root
        vertical: root.vertical
    }
    readonly property bool alone: fit.alone
    readonly property int thickness: fit.thickness

    // ---------- grid ----------
    // tiles in a row and rows, in screen terms: across a vertical panel lie the columns,
    // across a horizontal one the rows; the other count runs along the panel
    readonly property int acrossWanted: vertical ? Plasmoid.configuration.columns : Plasmoid.configuration.rows
    readonly property int minTile: Kirigami.Units.iconSizes.small + 8
    // default tile while alone in a panel: fits a thickness of 3.4 grid units
    readonly property int tileWanted: Plasmoid.configuration.tileSize > 0 ? Plasmoid.configuration.tileSize
                                    : Math.round(Kirigami.Units.gridUnit * 3.4) - fit.bevel - 2 * gap
    // in a shared panel only as many tiles go across as fit its thickness at the minimum size
    readonly property int acrossRoom: thickness - 2 * gap
    readonly property int across: alone ? acrossWanted
                                        : Math.max(1, Math.min(acrossWanted, Math.floor((acrossRoom + sp) / (minTile + sp))))
    readonly property int tile: alone ? Math.max(minTile, tileWanted)
                                      : Math.max(minTile, Math.floor((acrossRoom - (across - 1) * sp) / across))
    // places as configured; when fewer fit across a shared panel, the grid grows along it
    readonly property int capacity: Plasmoid.configuration.columns * Plasmoid.configuration.rows
    readonly property int alongMax: Math.ceil(capacity / across)
    readonly property int columns: vertical ? across : alongMax
    readonly property int acrossLength: across * (tile + sp) - sp
    // offset of the tile group from the top left corner of the applet
    // along: from the panel start, or centered in its own space when other applets share the panel
    readonly property int offsetAlong: alone ? (vertical ? fit.innerY : fit.innerX)
                                             : Math.floor(((vertical ? height : width) - contentLength) / 2)
    readonly property int offsetX: vertical ? fit.edgeL + Math.floor((thickness - acrossLength) / 2) - fit.winPos.x : offsetAlong
    readonly property int offsetY: vertical ? offsetAlong : fit.edgeT + Math.floor((thickness - acrossLength) / 2) - fit.winPos.y

    readonly property int iconMargin: Math.round(tile * (1 - Plasmoid.configuration.iconScale / 100) / 2)
    // arrow tile: passive entries, no tray, or more active entries than grid places;
    // it takes the last place, so a full grid shows one tile less
    readonly property bool needMore: !tray.available || trayPassive.count > 0 || trayActive.count > capacity
    readonly property int shownTiles: needMore ? Math.min(trayActive.count, capacity - 1) : trayActive.count
    readonly property int overflowCount: trayActive.count - shownTiles + trayPassive.count
    readonly property int tileCount: shownTiles + (needMore ? 1 : 0)
    // lines along the panel in use: rows of a vertical panel, columns of a horizontal one
    readonly property int alongCount: vertical ? Math.max(1, Math.ceil(tileCount / columns))
                                               : Math.max(1, Math.min(columns, tileCount))
    readonly property int contentLength: alongCount * (tile + sp) - sp
    // wanted window length: edge, margin, tiles, margin, edge, minus the Plasma padding
    readonly property int length: alone ? fit.lengthFor(contentLength)
                                        : contentLength

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    // option frontpanel-color: surfaces in the CDE front panel color instead of the window color;
    // children inherit it through Kirigami.Theme, FrameTint also tints the panel background
    Kirigami.Theme.inherit: !Scheme.usePanelColor
    Kirigami.Theme.backgroundColor: Scheme.usePanelColor ? Scheme.panelColor : undefined
    FrameTint {}
    Plasmoid.icon: "preferences-system"

    Layout.fillWidth: vertical
    Layout.fillHeight: !vertical
    Layout.preferredHeight: vertical ? length : -1
    Layout.minimumHeight: vertical ? length : -1
    Layout.maximumHeight: vertical ? length : -1
    Layout.preferredWidth: vertical ? -1 : length
    Layout.minimumWidth: vertical ? -1 : length
    Layout.maximumWidth: vertical ? -1 : length

    // ---------- panel size ----------
    // Alone in a panel, the applet sets the thickness to the grid. A panel that fits its content
    // never gets shorter than its thickness (panelview.cpp), so it switches to a custom length,
    // as layout.js sets up its panels. Waits for a second pass, since siblings appear late at
    // startup; never while the user edits the panel.
    readonly property int wantedThickness: acrossLength + 2 * gap + (vertical ? fit.edgeL + fit.edgeR : fit.edgeT + fit.edgeB)
    property bool aloneConfirmed: false
    function fitPanel() {
        const w = root.Window.window;
        if (!w || !fit.measured || !alone || w.thickness === undefined || w.userConfiguring) {
            aloneConfirmed = false;
            return;
        }
        if (!aloneConfirmed) {
            aloneConfirmed = true;
            panelTimer.interval = 1000;
            panelTimer.restart();
            return;
        }
        panelTimer.interval = 300;
        // PanelView::LengthMode: 1 = FitContent, 2 = Custom
        if (w.lengthMode === 1) {
            w.maximumLength = vertical ? root.Screen.height : root.Screen.width;
            w.minimumLength = 1;
            w.lengthMode = 2;
        }
        if (w.thickness !== wantedThickness) {
            w.thickness = wantedThickness;
        }
    }
    Timer {
        id: panelTimer
        interval: 300
        onTriggered: root.fitPanel()
    }
    onWantedThicknessChanged: panelTimer.restart()
    onAloneChanged: { aloneConfirmed = false; panelTimer.restart(); }
    Connections {
        target: fit
        function onMeasuredChanged() { panelTimer.restart(); }
    }
    Connections {
        target: root.Window.window
        ignoreUnknownSignals: true
        function onUserConfiguringChanged() { panelTimer.restart(); }
        function onThicknessChanged() { panelTimer.restart(); }
        function onLengthModeChanged() { panelTimer.restart(); }
    }

    TrayBridge {
        id: tray
        applet: Plasmoid
        popupAnchor: root
        hideTray: Plasmoid.configuration.hideTray
    }
    KItemModels.KSortFilterProxyModel {
        id: trayActive
        sourceModel: tray.model
        filterRoleName: "effectiveStatus"
        filterRowCallback: (sourceRow, sourceParent) =>
            sourceModel.data(sourceModel.index(sourceRow, 0, sourceParent), filterRole) === PlasmaCore.Types.ActiveStatus
    }
    KItemModels.KSortFilterProxyModel {
        id: trayPassive
        sourceModel: tray.model
        filterRoleName: "effectiveStatus"
        filterRowCallback: (sourceRow, sourceParent) =>
            sourceModel.data(sourceModel.index(sourceRow, 0, sourceParent), filterRole) === PlasmaCore.Types.PassiveStatus
    }

    // only for tools/screenshot.sh: SCHIEFER_DOCK_TRAY=more opens the list
    Timer {
        interval: 2500
        running: tray.testItem === "more"
        onTriggered: listPopup.visible = true
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Configure System Tray…")
            icon.name: "configure"
            onTriggered: tray.configureTray()
        }
    ]

    Flow {
        id: flow
        x: root.offsetX
        y: root.offsetY
        // row by row in screen terms; the width holds exactly one row of the grid
        width: root.columns * (root.tile + root.sp) - root.sp
        height: root.vertical ? root.contentLength : root.acrossLength
        flow: Flow.LeftToRight
        spacing: root.sp

        Repeater {
            model: trayActive
            delegate: Item {
                id: tileItem
                required property var model
                required property int index
                visible: index < root.shownTiles
                width: root.tile
                height: root.tile
                Bevel {
                    anchors.fill: parent
                    sunken: icon.expanded
                    fill: icon.expanded ? Scheme.hoverColor(Kirigami.Theme.backgroundColor) : Kirigami.Theme.backgroundColor
                }
                TrayItemIcon {
                    id: icon
                    anchors.fill: parent
                    model: tileItem.model
                    index: tileItem.index
                    tray: tray
                    anchorSelf: true
                    iconMargin: root.iconMargin
                }
            }
        }

        // arrow tile: more entries
        Item {
            id: moreTile
            visible: root.needMore
            width: root.tile
            height: root.tile
            Bevel {
                anchors.fill: parent
                sunken: listPopup.visible || (moreMouse.pressed && moreMouse.containsMouse)
            }
            MotifArrow {
                anchors.centerIn: parent
                width: Math.round(root.tile * 0.36) | 1
                height: Math.round(root.tile * 0.2)
                sunken: listPopup.visible
                // points away from the edge into the screen
                up: Plasmoid.location !== PlasmaCore.Types.TopEdge
                rotation: Plasmoid.location === PlasmaCore.Types.LeftEdge ? 90
                        : Plasmoid.location === PlasmaCore.Types.RightEdge ? -90 : 0
            }
            MouseArea {
                id: moreMouse
                anchors.fill: parent
                onClicked: listPopup.visible = !listPopup.visible
            }
            PlasmaCore.ToolTipArea {
                anchors.fill: parent
                mainText: tray.available ? i18np("%1 more entry", "%1 more entries", root.overflowCount)
                                         : i18n("No system tray in the same panel")
                location: Plasmoid.location
                active: !listPopup.visible
            }
        }
    }

    // ---------- List of the remaining entries ----------
    PlasmaCore.Dialog {
        id: listPopup
        type: PlasmaCore.Dialog.PopupMenu
        flags: Qt.WindowStaysOnTopHint
        hideOnWindowDeactivate: true
        location: Plasmoid.location
        visualParent: moreTile
        // laid out like a drawer (CDE subpanel, common/Subpanel.qml), which draws its own frame
        backgroundHints: PlasmaCore.Dialog.NoBackground
        mainItem: Subpanel {
            id: listPanel
            title: i18n("Status")
            contentWidth: list.width
            contentHeight: list.implicitHeight
            onCloseRequested: listPopup.visible = false
            Keys.onEscapePressed: listPopup.visible = false
            // popup in the front panel color like CDE drawers (option frontpanel-color)
            Kirigami.Theme.inherit: !Scheme.usePanelColor
            Kirigami.Theme.backgroundColor: Scheme.usePanelColor ? Scheme.panelColor : undefined
            FrameTint {}

            ColumnLayout {
                id: list
                property int maxLabel: 0
                width: Math.max(Kirigami.Units.gridUnit * 15, maxLabel + Kirigami.Units.iconSizes.medium + 4 * Kirigami.Units.largeSpacing)
                height: implicitHeight
                spacing: 3

                component ListRow: Item {
                    id: row
                    property alias iconSource: rowIcon.source
                    property alias text: rowLabel.text
                    property string info
                    property bool sunken: false
                    property bool attention: false
                    signal clicked(var mouse)
                    signal labelWidth(int w)
                    Layout.fillWidth: true
                    implicitHeight: Kirigami.Units.iconSizes.medium + 2 * Kirigami.Units.smallSpacing + 4
                    // flat entry as in a CDE subpanel: focus frame on hover, sunken while pressed
                    EntryFrame {
                        anchors.fill: parent
                        hovered: rowMouse.containsMouse
                        pressed: row.sunken || (rowMouse.pressed && rowMouse.containsMouse)
                    }
                    // CDE indicator lamp: lit while the entry wants attention
                    Lamp {
                        x: 2
                        anchors.verticalCenter: parent.verticalCenter
                        height: Math.round(parent.height * 0.5)
                        on: row.attention
                    }
                    // icon slot on the left; entries put their TrayItemIcon there (iconSlot)
                    readonly property alias iconSlot: slot
                    Item {
                        id: slot
                        x: Kirigami.Units.smallSpacing + 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: Kirigami.Units.iconSizes.medium
                        height: width
                        Kirigami.Icon { id: rowIcon; anchors.fill: parent; visible: source !== "" }
                    }
                    ColumnLayout {
                        x: slot.x + slot.width + Kirigami.Units.largeSpacing
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - Kirigami.Units.smallSpacing - 2
                        spacing: 0
                        PlasmaComponents3.Label {
                            id: rowLabel
                            textFormat: Text.PlainText
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            Component.onCompleted: row.labelWidth(implicitWidth)
                        }
                        PlasmaComponents3.Label {
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: row.info.split("\n")[0]
                            textFormat: Text.PlainText
                            font: Kirigami.Theme.smallFont
                            opacity: 0.7
                            elide: Text.ElideRight
                        }
                    }
                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => row.clicked(mouse)
                    }
                }

                // active entries that got no tile, then the others
                Component {
                    id: listEntry
                    ListRow {
                            id: entry
                            // from the enclosing Loader (repeater delegate)
                            readonly property var model: parent?.model ?? null
                            readonly property int index: parent?.index ?? -1
                            text: model?.displayText ?? ""
                            info: entryIcon.title !== text ? entryIcon.title : entryIcon.subTitle
                            sunken: entryIcon.expanded
                            // effectiveStatus folds NeedsAttention into Active
                            attention: model?.status === PlasmaCore.Types.NeedsAttentionStatus
                            onLabelWidth: w => list.maxLabel = Math.max(list.maxLabel, w)
                            onClicked: mouse => mouse.button === Qt.RightButton ? entryIcon.contextMenu() : entryIcon.activate()
                            TrayItemIcon {
                                id: entryIcon
                                parent: entry.iconSlot
                                anchors.fill: parent
                                model: entry.model
                                index: entry.index
                                tray: tray
                                interactive: false
                                anchorSelf: false
                                onAboutToActivate: {
                                    listPopup.visible = false;
                                    tray.popupAnchor = moreTile;
                                }
                            }
                        }
                }
                Repeater {
                    model: listPopup.visible ? trayActive : null
                    delegate: Loader {
                        required property var model
                        required property int index
                        active: index >= root.shownTiles
                        visible: active
                        Layout.fillWidth: true
                        sourceComponent: listEntry
                    }
                }
                Repeater {
                    model: listPopup.visible ? trayPassive : null
                    delegate: Loader {
                        required property var model
                        required property int index
                        Layout.fillWidth: true
                        sourceComponent: listEntry
                    }
                }
                ListRow {
                    iconSource: "configure"
                    text: i18n("Configure System Tray…")
                    onLabelWidth: w => list.maxLabel = Math.max(list.maxLabel, w)
                    onClicked: {
                        listPopup.visible = false;
                        tray.configureTray();
                    }
                }
            }
        }
    }
}
