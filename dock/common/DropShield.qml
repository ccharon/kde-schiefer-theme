/*
 * Takes file drags without dropping anything, so the panel does not open a gap for a new widget
 * while files pass over front panel parts or the space between them. Covers the applet, its share
 * of the gaps to the neighbors and the panel's height; drop areas declared after it come first.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQuick
import org.kde.draganddrop as DragAndDrop

DragAndDrop.DropArea {
    required property var row   // DockRow of the applet

    x: -row.shieldLeft
    y: row.active ? -row.me.y : 0
    width: parent.width + row.shieldLeft + row.shieldRight
    height: row.active ? row.winSize.height : parent.height
    preventStealing: true
    onDragEnter: event => { if (event.mimeData.hasUrls) event.accept(Qt.IgnoreAction); else event.ignore(); }
    onDrop: event => event.accept(Qt.IgnoreAction)
}
