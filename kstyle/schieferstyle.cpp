/*
 * SPDX-FileCopyrightText: 2026 Schiefer authors
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
// Members of Style and ToolsAreaManager that Breeze does not have.
#include "breezestyle.h"
#include "breezetoolsareamanager.h"

#include <QCoreApplication>
#include <QMenu>
#include <QPainter>
#include <QStyleOptionSlider>

namespace Schiefer
{

// CDE arrows are bevelled squares of the trough's inner width lying in the trough, without a
// button around them, at the outer end of their area; the rest of the area towards the slider is trough.
// Armed, only the edges swap, the fill stays (Motif fills arrows with the background in both states).
int Style::motifArrowSize(const QStyleOptionComplex *option, const QRect &area, ScrollBarButtonType buttons) const
{
    const bool horizontal(option->state & State_Horizontal);
    const int bw = _helper->bevelWidth();
    const int length = horizontal ? area.width() : area.height();
    const int cross = horizontal ? area.height() : area.width();
    return qMin(cross - 2 * bw, (length - bw - 1) / (buttons == DoubleButton ? 2 : 1));
}

QStyle::SubControl Style::motifDoubleArrowHit(const QStyleOptionComplex *option, SubControl control, const QPoint &point) const
{
    const QRect area = scrollBarInternalSubControlRect(option, control);
    const bool horizontal(option->state & State_Horizontal);
    const bool rtl(horizontal && option->direction == Qt::RightToLeft);
    const bool atEnd = (control == SC_ScrollBarAddLine) != rtl;
    const int bw = _helper->bevelWidth();
    const int size = qMax(1, motifArrowSize(option, area, DoubleButton));
    // the left or upper square ends where drawMotifScrollBarArrows puts the other one
    const int boundary = atEnd ? (horizontal ? area.right() : area.bottom()) - bw - size + 1 : (horizontal ? area.left() : area.top()) + bw + size;
    const bool leftOrTop = (horizontal ? point.x() : point.y()) < boundary;
    return leftOrTop != rtl ? SC_ScrollBarSubLine : SC_ScrollBarAddLine;
}

void Style::drawMotifScrollBarArrows(const QStyleOptionSlider *option, QPainter *painter, const QRect &area, ScrollBarButtonType buttons, SubControl control) const
{
    const bool horizontal(option->state & State_Horizontal);
    const bool rtl(horizontal && option->direction == Qt::RightToLeft);
    const int bw = _helper->bevelWidth();
    const int arrows = buttons == DoubleButton ? 2 : 1;
    const int cross = horizontal ? area.height() : area.width();
    const int size = motifArrowSize(option, area, buttons);
    if (size < 3) {
        return;
    }
    // AddLine lies at the far end, mirrored in right-to-left layout
    const bool atEnd = (control == SC_ScrollBarAddLine) != rtl;
    // slot 0 is the outermost square
    auto square = [&](int slot) {
        const int along = atEnd ? (horizontal ? area.right() : area.bottom()) - bw - (slot + 1) * size + 1 : (horizontal ? area.left() : area.top()) + bw + slot * size;
        const int across = (horizontal ? area.top() : area.left()) + (cross - size) / 2;
        return horizontal ? QRect(along, across, size, size) : QRect(across, along, size, size);
    };
    const QColor button = option->palette.color(QPalette::Button);
    auto arrow = [&](const QRect &r, SubControl sc, ArrowOrientation orientation) {
        const bool pressed = (option->state & State_Sunken) && (option->activeSubControls & sc);
        _helper->renderMotifArrow(painter, r, button, button, orientation, pressed);
    };
    const ArrowOrientation back = horizontal ? (rtl ? ArrowRight : ArrowLeft) : ArrowUp;
    const ArrowOrientation forward = horizontal ? (rtl ? ArrowLeft : ArrowRight) : ArrowDown;
    if (arrows == 1) {
        arrow(square(0), control, control == SC_ScrollBarSubLine ? back : forward);
        return;
    }
    // double buttons: back and forward side by side in reading direction
    const QRect leftOrTop = square(atEnd ? 1 : 0);
    const QRect rightOrBottom = square(atEnd ? 0 : 1);
    arrow(rtl ? rightOrBottom : leftOrTop, SC_ScrollBarSubLine, back);
    arrow(rtl ? leftOrTop : rightOrBottom, SC_ScrollBarAddLine, forward);
}

void ToolsAreaManager::registerMenu(QWidget *menu)
{
    // a palette the application set on the menu stays
    if (menu->testAttribute(Qt::WA_SetPalette) && !menu->property("schiefer_menu_palette").toBool()) {
        return;
    }
    menu->setProperty("schiefer_header_menu", true);
    applyMenuPalette(menu);
}

// plasmashell and KWin show the menus of the workspace (desktop, panels, window menu)
static bool isWorkspaceProcess()
{
    static const bool workspace = [] {
        const QString name = QCoreApplication::applicationName();
        return name == QLatin1String("plasmashell") || name == QLatin1String("kwin") || name == QLatin1String("kwin_wayland")
            || name == QLatin1String("kwin_x11");
    }();
    return workspace;
}

void ToolsAreaManager::applyMenuPalette(QWidget *menu)
{
    if (isWorkspaceProcess()) {
        menu->setPalette(_workspaceMenuPalette);
        menu->setProperty("schiefer_menu_palette", true);
    } else if (_colorSchemeHasHeaderColor) {
        // without header colors the menu inherits the application palette
        menu->setPalette(_palette);
        menu->setProperty("schiefer_menu_palette", true);
    } else if (menu->property("schiefer_menu_palette").toBool()) {
        menu->setPalette(QPalette());
        menu->setProperty("schiefer_menu_palette", false);
    }
}

}
