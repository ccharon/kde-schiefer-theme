/*
 * Schiefer drawing blocks of the Qt style that Breeze does not have: Motif bevels, arrows, frames,
 * focus ring, option menu indicator and dial. Kept out of breezehelper.cpp so a Breeze update only
 * has to merge the changed spots there (UPSTREAM.md).
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */

#include "breezehelper.h"

#include "breezestyleconfigdata.h"
#include "schieferbevel.h"
#include "schiefercolors.h"

#include <KColorUtils>

#include <QImage>
#include <QPainter>
#include <QtMath>

#include <algorithm>
#include <cmath>

namespace Schiefer
{
using namespace SchieferBevel;

//______________________________________________________________________________
// Schiefer: building blocks; edge colors from the Motif formula (common/schiefercolors.h)
QColor Helper::bevelLight(const QColor &base) const
{
    return SchieferColors::topShadow(base);
}

QColor Helper::bevelDark(const QColor &base) const
{
    return SchieferColors::bottomShadow(base);
}

QColor Helper::bevelSelect(const QColor &base) const
{
    return SchieferColors::selectColor(base);
}

int Helper::bevelWidth() const
{
    return StyleConfigData::thinBevels() ? 1 : 2;
}

void Helper::renderBevel(QPainter *painter, const QRectF &rectF, const QColor &base, bool sunken, int width) const
{
    const QRect rect = rectF.toAlignedRect();
    QColor hi = bevelLight(base), lo = bevelDark(base);
    if (sunken) {
        std::swap(hi, lo);
    }
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, false);
    // Schiefer: with fractional scaling in device pixels, edge width = round(width * factor)
    if (const qreal scale = bevelDeviceScale(painter)) {
        fillBevel(painter, beginDevicePixels(painter, rect), hi, lo, qMax(1, qRound(width * scale)));
    } else {
        fillBevel(painter, rect, hi, lo, width);
    }
    painter->restore();
}

void Helper::renderBevelPanel(QPainter *painter, const QRectF &rectF, const QColor &fill, const QColor &base, bool sunken, int width, int inset) const
{
    // Schiefer: inset and edge in whole device pixels with fractional scaling
    if (const qreal scale = bevelDeviceScale(painter)) {
        QColor hi = bevelLight(base), lo = bevelDark(base);
        if (sunken) {
            std::swap(hi, lo);
        }
        painter->save();
        painter->setRenderHint(QPainter::Antialiasing, false);
        const int d = qRound(inset * scale);
        const QRect r = beginDevicePixels(painter, rectF.toAlignedRect()).adjusted(d, d, -d, -d);
        if (fill.isValid() && !r.isEmpty()) {
            painter->fillRect(r, fill);
        }
        fillBevel(painter, r, hi, lo, qMax(1, qRound(width * scale)));
        painter->restore();
        return;
    }

    const QRect rect = rectF.toAlignedRect().adjusted(inset, inset, -inset, -inset);
    if (fill.isValid()) {
        painter->save();
        painter->setRenderHint(QPainter::Antialiasing, false);
        painter->fillRect(rect, fill);
        painter->restore();
    }
    renderBevel(painter, rect, base, sunken, width);
}

namespace
{
// Port of Motif's XmeDrawArrow (lib/Xm/DrArrow.c): the rectangles of an arrow in the box (x, y, width,
// height), which includes a 1 px margin. Edges are 2 px stair steps; shadow 1 redraws a smaller flat arrow
// inside, which leaves the edge pixel only on every other row as in CDE.
void motifArrowRects(QPainter *painter, int x, int y, int width, int height, int shadow, ArrowOrientation dir, const QColor &top, const QColor &bottom, const QColor &center)
{
    int size, xOffset = 0, yOffset = 0;
    if (width > height) {
        size = height - 2;
        xOffset = (width - height) / 2;
    } else {
        size = width - 2;
        yOffset = (height - width) / 2;
    }
    if (size < 1) {
        return;
    }
    const bool upLeft = dir == ArrowUp || dir == ArrowLeft;
    if (dir == ArrowRight || dir == ArrowLeft) {
        std::swap(xOffset, yOffset);
    }
    QList<QRect> t, b, c;
    int wwidth = size, yy = size - 1 + yOffset, start = 1 + xOffset;
    while (wwidth > 0) {
        if (wwidth == 1) {
            t << QRect(start, yy + 1, 1, 1);
        } else if (wwidth == 2) {
            if (size == 2 || upLeft) {
                t << QRect(start, yy, 2, 1) << QRect(start, yy + 1, 1, 1);
                b << QRect(start + 1, yy + 1, 1, 1);
            }
        } else if (start == 1 + xOffset) {
            if (upLeft) {
                t << QRect(start, yy, 2, 1) << QRect(start, yy + 1, 1, 1);
                b << QRect(start + 1, yy + 1, 1, 1);
            } else {
                t << QRect(start, yy, 2, 1);
                b << QRect(start, yy + 1, 2, 1);
            }
            b << QRect(start + 2, yy, wwidth - 2, 2);
        } else {
            t << QRect(start, yy, 2, 2);
            b << (wwidth == 3 ? QRect(start + wwidth - 1, yy, 1, 2) : QRect(start + wwidth - 2, yy, 2, 2));
            if (wwidth > 4) {
                c << QRect(start + 2, yy, wwidth - 4, 2);
            }
        }
        ++start;
        wwidth -= 2;
        yy -= 2;
    }
    if (!upLeft) {
        std::swap(t, b);
    }
    // the lists describe an up arrow; mirror or transpose for the other directions
    const int w = width - 2, h = height - 2;
    auto place = [&](QRect r) {
        switch (dir) {
        case ArrowLeft:
            r = QRect(r.y(), r.x(), r.height(), r.width());
            break;
        case ArrowRight:
            r = QRect(r.y(), r.x(), r.height(), r.width());
            r.moveTo(w - r.x() - r.width() + 2, h - r.y() - r.height() + 2);
            break;
        case ArrowDown:
            r.moveTo(w - r.x() - r.width() + 2, h - r.y() - r.height() + 2);
            break;
        default:
            break;
        }
        return r.translated(x, y);
    };
    if (shadow) {
        for (const QRect &r : std::as_const(t)) {
            painter->fillRect(place(r), top);
        }
        for (const QRect &r : std::as_const(b)) {
            painter->fillRect(place(r), bottom);
        }
    } else {
        for (const QRect &r : std::as_const(t)) {
            painter->fillRect(place(r), center);
        }
        for (const QRect &r : std::as_const(b)) {
            painter->fillRect(place(r), center);
        }
    }
    if (shadow == 1) {
        motifArrowRects(painter, x + 1, y + 1, width - 2, height - 2, 0, dir, top, bottom, center);
    } else {
        for (const QRect &r : std::as_const(c)) {
            painter->fillRect(place(r), center);
        }
    }
}
}

void Helper::renderMotifArrow(QPainter *painter, const QRectF &rectF, const QColor &fill, const QColor &base, ArrowOrientation orientation, bool sunken) const
{
    QColor hi = bevelLight(base), lo = bevelDark(base);
    if (sunken) {
        std::swap(hi, lo);
    }
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, false);
    QRect r = rectF.toAlignedRect();
    int shadow = bevelWidth();
    // Schiefer: with fractional scaling the arrow is drawn at device size, its edges as wide as the bevels
    if (const qreal scale = bevelDeviceScale(painter)) {
        r = beginDevicePixels(painter, r);
        shadow = qMax(1, qRound(shadow * scale));
    }
    // XmeDrawArrow knows edges of 1 and 2 px only
    motifArrowRects(painter, r.x() - 1, r.y() - 1, r.width() + 2, r.height() + 2, qMin(shadow, 2), orientation, hi, lo, fill);
    painter->restore();
}

void Helper::renderStipple(QPainter *painter, const QRectF &rectF, const QColor &color) const
{
    painter->save();
    // squares of one logical pixel, rounded to whole device pixels so the pattern stays even; under
    // rotation or shear it stays in logical pixels
    int cell = 1;
    QRect r = rectF.toAlignedRect();
    const QTransform t = painter->deviceTransform();
    if (t.type() <= QTransform::TxScale) {
        cell = qMax(1, qRound(t.m11()));
        r = beginDevicePixels(painter, r);
    }
    QImage tile(2 * cell, 2 * cell, QImage::Format_ARGB32_Premultiplied);
    tile.fill(Qt::transparent);
    {
        QPainter p(&tile);
        p.fillRect(0, 0, cell, cell, color);
        p.fillRect(cell, cell, cell, cell, color);
    }
    painter->setBrushOrigin(r.topLeft());
    painter->fillRect(r, QBrush(tile));
    painter->restore();
}

void Helper::renderEtchedFrame(QPainter *painter, const QRectF &rectF, const QColor &base) const
{
    const QRect r = rectF.toAlignedRect();
    // Schiefer: with fractional scaling both lines have the same device pixel width
    if (const qreal scale = bevelDeviceScale(painter)) {
        painter->save();
        painter->setRenderHint(QPainter::Antialiasing, false);
        const QRect d = beginDevicePixels(painter, r);
        const int w = qMax(1, qRound(scale));
        fillBevel(painter, d.adjusted(0, 0, -w, -w), bevelDark(base), bevelLight(base), w);
        fillBevel(painter, d.adjusted(w, w, 0, 0), bevelLight(base), bevelDark(base), w);
        painter->restore();
        return;
    }
    // sunken 1 px edge outside, raised 1 px edge inside -> etched groove
    renderBevel(painter, r.adjusted(0, 0, -1, -1), base, true, 1);
    renderBevel(painter, r.adjusted(1, 1, 0, 0), base, false, 1);
}

void Helper::renderSunkenField(QPainter *painter, const QRectF &rect, const QPalette &palette, bool hasFocus, bool fill) const
{
    const QRect r = rect.toAlignedRect();
    const QColor window = palette.color(QPalette::Window);
    if (bevelWidth() == 1) {
        // CDE (enableThinThickness): 1 px highlight ring outside, in the focus color when focused,
        // then the 1 px sunken edge (Motif highlightThickness 1, shadowThickness 1)
        if (const qreal scale = bevelDeviceScale(painter)) {
            // ring and edge share the 2 logical px frame width, so the viewport covers neither
            painter->save();
            painter->setRenderHint(QPainter::Antialiasing, false);
            const QRect dev = beginDevicePixels(painter, r);
            const int edge = qMax(1, qRound(scale));
            const int ring = qMax(1, qFloor(2 * scale + 1e-4) - edge);
            const QRect inner = dev.adjusted(ring, ring, -ring, -ring);
            if (fill && !inner.isEmpty()) {
                painter->fillRect(inner, palette.color(QPalette::Base));
            }
            fillBevel(painter, inner, bevelDark(window), bevelLight(window), edge);
            if (hasFocus) {
                fillBevel(painter, dev, palette.color(QPalette::Highlight), palette.color(QPalette::Highlight), ring);
            }
            painter->restore();
            return;
        }
        renderBevelPanel(painter, r, fill ? palette.color(QPalette::Base) : QColor(), window, true, 1, 1);
        if (hasFocus) {
            fillRing(painter, r, palette.color(QPalette::Highlight), 0, 1);
        }
        return;
    }
    if (const qreal scale = bevelDeviceScale(painter)) {
        // at most the 2 logical px frame width, so the viewport covers no edge row
        painter->save();
        painter->setRenderHint(QPainter::Antialiasing, false);
        const QRect dev = beginDevicePixels(painter, r);
        if (fill && !dev.isEmpty()) {
            painter->fillRect(dev, palette.color(QPalette::Base));
        }
        fillBevel(painter, dev, bevelDark(window), bevelLight(window), qMax(1, qFloor(2 * scale + 1e-4)));
        painter->restore();
    } else {
        renderBevelPanel(painter, r, fill ? palette.color(QPalette::Base) : QColor(), window, true, 2);
    }
    if (hasFocus) {
        fillRing(painter, r, SchieferColors::focusColor(palette.color(QPalette::Highlight)), 0, 1);
    }
}

//______________________________________________________________________________
void Helper::renderFocusRing(QPainter *painter, const QRect &rect, const QPalette &palette) const
{
    fillRing(painter, rect, SchieferColors::focusColor(palette.color(QPalette::Highlight)), 0, 1);
}

//______________________________________________________________________________
void Helper::renderOptionMenuIndicator(QPainter *painter, const QRectF &rect, const QColor &base, bool enabled) const
{
    // Motif option menu indicator: a small raised bar
    const QRect r = rect.toAlignedRect();
    const int w = qMin(12, r.width()), h = qMin(7, r.height()); // Schiefer: never larger than rect
    if (w < 4 || h < 4) {
        return;
    }
    const QRect bar(r.left() + (r.width() - w) / 2, r.top() + (r.height() - h) / 2, w, h);
    renderBevelPanel(painter, bar, enabled ? base : QColor(), base, false, bevelWidth());
}

//______________________________________________________________________________
void Helper::renderRetroDial(QPainter *painter, const QRectF &rect, const QPalette &palette, qreal angle, bool hasFocus, bool enabled) const
{
    const qreal size = qMin(rect.width(), rect.height()) - 2;
    if (size < 6) {
        return; // Schiefer: too small for well and ring
    }
    const QRectF outer(rect.center().x() - size / 2, rect.center().y() - size / 2, size, size);
    const QColor base = palette.color(QPalette::Window);
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, true);

    // sunken well
    painter->setPen(Qt::NoPen);
    painter->setBrush(bevelSelect(base)); // Schiefer: well in the Motif select color
    painter->drawEllipse(outer);
    const int bw = bevelWidth();
    QPen pen(bevelDark(base), bw);
    pen.setCapStyle(Qt::FlatCap);
    painter->setBrush(Qt::NoBrush);
    const QRectF ring = outer.adjusted(bw / 2.0, bw / 2.0, -bw / 2.0, -bw / 2.0);
    painter->setPen(pen);
    painter->drawArc(ring, 45 * 16, 180 * 16);
    pen.setColor(bevelLight(base));
    painter->setPen(pen);
    painter->drawArc(ring, 225 * 16, 180 * 16);

    // raised knob (only the well for very small dials)
    const QRectF knob = outer.adjusted(6, 6, -6, -6);
    if (knob.width() < 8) {
        painter->restore();
        return;
    }
    painter->setPen(Qt::NoPen);
    painter->setBrush(KColorUtils::mix(palette.color(QPalette::Button), Qt::white, 0.12));
    painter->drawEllipse(knob);
    const QRectF kring = knob.adjusted(1, 1, -1, -1);
    pen.setColor(bevelLight(base));
    painter->setPen(pen);
    painter->drawArc(kring, 45 * 16, 180 * 16);
    pen.setColor(bevelDark(base));
    painter->setPen(pen);
    painter->drawArc(kring, 225 * 16, 180 * 16);

    // notch as the pointer
    const QPointF c = knob.center();
    const qreal rk = knob.width() / 2;
    const QPointF dir(std::cos(angle), -std::sin(angle));
    const QPointF p1 = c + dir * (rk * 0.25), p2 = c + dir * (rk - 3);
    QColor notch = hasFocus ? SchieferColors::focusColor(palette.color(QPalette::Highlight)) : bevelDark(base).darker(130);
    if (!enabled) {
        notch = bevelDark(base);
    }
    painter->setPen(QPen(notch, 3, Qt::SolidLine, Qt::FlatCap));
    painter->drawLine(p1, p2);
    painter->restore();
}

void Helper::clipInsideFrame(QPainter *painter, const QRect &frameRect, int width) const
{
    if (const qreal scale = bevelDeviceScale(painter)) {
        const QTransform world = painter->worldTransform();
        const int d = qMax(1, qRound(width * scale));
        painter->setClipRect(beginDevicePixels(painter, frameRect).adjusted(d, d, -d, -d), Qt::IntersectClip);
        painter->setWorldTransform(world);
        return;
    }
    painter->setClipRect(frameRect.adjusted(width, width, -width, -width), Qt::IntersectClip);
}

void Helper::renderBevelPanelInsideFrame(QPainter *painter,
                                         const QRect &rect,
                                         const QRect &frameRect,
                                         int frameWidth,
                                         const QColor &fill,
                                         const QColor &base,
                                         bool sunken,
                                         int width) const
{
    const qreal scale = bevelDeviceScale(painter);
    if (!scale) {
        renderBevelPanel(painter, rect.intersected(frameRect.adjusted(frameWidth, frameWidth, -frameWidth, -frameWidth)), fill, base, sunken, width);
        return;
    }
    QColor hi = bevelLight(base), lo = bevelDark(base);
    if (sunken) {
        std::swap(hi, lo);
    }
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, false);
    const QTransform world = painter->worldTransform();
    const int d = frameWidth > 0 ? qMax(1, qRound(frameWidth * scale)) : 0;
    const QRect inner = beginDevicePixels(painter, frameRect).adjusted(d, d, -d, -d);
    painter->setWorldTransform(world);
    const QRect r = beginDevicePixels(painter, rect).intersected(inner);
    if (!r.isEmpty()) {
        if (fill.isValid()) {
            painter->fillRect(r, fill);
        }
        fillBevel(painter, r, hi, lo, qMax(1, qRound(width * scale)));
    }
    painter->restore();
}

// sunken Motif diamond in device pixels from the L1 distance of each pixel center to the
// midpoint; corners on whole device pixels, so edge pixels are exactly half covered.
// Upper half dark, lower half light (Motif XmeDrawDiamond splits horizontally).
void Helper::renderRadioDiamond(QPainter *painter, const QRectF &rect, const QColor &fill, const QColor &base) const
{
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, false);
    const QTransform t = painter->deviceTransform();
    qreal scale = 1;
    QRectF r = rect;
    if (t.type() <= QTransform::TxScale && t.m11() > 0 && qFuzzyCompare(t.m11(), t.m22())) {
        scale = t.m11();
        r = t.mapRect(rect);
        painter->setWorldTransform(t.inverted() * painter->worldTransform()); // device coordinates from here
    }

    // half diagonal: 1 logical pixel gap to the indicator border (20 px -> 9), edge 2 px
    const int h = qMax(3, qRound((qMin(rect.width(), rect.height()) / 2 - 1) * scale));
    const int d = qMin(h - 1, qMax(1, qRound(2 * scale)));
    const int cx = qRound(r.center().x()), cy = qRound(r.center().y());

    const QColor top = bevelDark(base), bottom = bevelLight(base);
    auto halfAlpha = [](QColor c) {
        c.setAlphaF(c.alphaF() / 2);
        return c;
    };
    const QColor topEdge = halfAlpha(top), bottomEdge = halfAlpha(bottom);
    const QColor topInner = KColorUtils::mix(top, fill, 0.5), bottomInner = KColorUtils::mix(bottom, fill, 0.5);

    for (int y = cy - h; y < cy + h; ++y) {
        const int dy = qAbs(2 * (y - cy) + 1); // twice the distance (odd)
        const bool upper = y < cy;
        // merge a run of the same color
        int runStart = cx - h;
        QColor runColor;
        bool runValid = false;
        for (int x = cx - h; x <= cx + h; ++x) {
            QColor c;
            bool valid = false;
            if (x < cx + h) {
                const int dist = (qAbs(2 * (x - cx) + 1) + dy) / 2; // L1 distance of the pixel center
                if (dist == h) {
                    c = upper ? topEdge : bottomEdge;
                    valid = true;
                } else if (dist < h && dist > h - d) {
                    c = upper ? top : bottom;
                    valid = true;
                } else if (dist == h - d) {
                    c = upper ? topInner : bottomInner;
                    valid = true;
                } else if (dist < h - d) {
                    c = fill;
                    valid = true;
                }
            }
            if (valid == runValid && (!valid || c == runColor)) {
                continue;
            }
            if (runValid) {
                painter->fillRect(QRect(runStart, y, x - runStart, 1), runColor);
            }
            runStart = x;
            runColor = c;
            runValid = valid;
        }
    }
    painter->restore();
}

void Helper::renderRetroSliderThumb(QPainter *painter, const QRectF &rect, const QColor &color, bool horizontal) const
{
    // Motif handle: oblong across the groove, with an etched center line
    QRect r = rect.toAlignedRect();
    if (horizontal) {
        r.adjust(0, 2, 0, -2);
    } else {
        r.adjust(2, 0, -2, 0);
    }
    if (r.isEmpty()) {
        return; // Schiefer: too small
    }
    renderBevelPanel(painter, r, color, color, false, bevelWidth());
    // etched center line only if there is room inside the edges
    if ((horizontal ? r.height() : r.width()) <= 4) {
        return;
    }
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, false);
    const QPoint c = r.center();
    if (horizontal) {
        painter->fillRect(QRect(c.x(), r.top() + 2, 1, r.height() - 4), bevelDark(color));
        painter->fillRect(QRect(c.x() + 1, r.top() + 2, 1, r.height() - 4), bevelLight(color));
    } else {
        painter->fillRect(QRect(r.left() + 2, c.y(), r.width() - 4, 1), bevelDark(color));
        painter->fillRect(QRect(r.left() + 2, c.y() + 1, r.width() - 4, 1), bevelLight(color));
    }
    painter->restore();
}

}
