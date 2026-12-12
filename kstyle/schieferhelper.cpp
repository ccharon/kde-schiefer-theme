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

void Helper::renderMotifArrow(QPainter *painter, const QRectF &rectF, const QColor &fill, const QColor &base, ArrowOrientation orientation, bool sunken) const
{
    QColor hi = bevelLight(base), lo = bevelDark(base);
    if (sunken) {
        std::swap(hi, lo);
    }
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, false);
    QRect r = rectF.toAlignedRect();
    if (bevelDeviceScale(painter)) {
        r = beginDevicePixels(painter, r); // Schiefer: whole device pixels with fractional scaling
    }
    const bool vertical = orientation == ArrowUp || orientation == ArrowDown;
    // arrow-local: "length" runs from the tip to the base, "span" across it
    const int length = vertical ? r.height() : r.width();
    const int span = vertical ? r.width() : r.height();
    if (length < 3 || span < 3) {
        painter->restore();
        return;
    }
    // device rect for a run [a, b] across, at step i from the tip
    auto run = [&](int i, int a, int b) -> QRect {
        switch (orientation) {
        case ArrowUp:
            return QRect(r.left() + a, r.top() + i, b - a + 1, 1);
        case ArrowDown:
            return QRect(r.left() + a, r.bottom() - i, b - a + 1, 1);
        case ArrowLeft:
            return QRect(r.left() + i, r.top() + a, 1, b - a + 1);
        default:
            return QRect(r.right() - i, r.top() + a, 1, b - a + 1);
        }
    };
    // the edge on the "a" side faces up (left/right arrows) or left (up/down arrows): light;
    // the "b" side faces down or right: dark. The base faces down (up arrow), right (left
    // arrow): dark; up (down arrow), left (right arrow): light.
    const bool baseLight = orientation == ArrowDown || orientation == ArrowRight;
    int prevA = (span - 1) / 2, prevB = span / 2;
    for (int i = 0; i < length; ++i) {
        const qreal half = (i + 1) * span / (2.0 * length);
        const int a = qBound(0, qRound(span / 2.0 - half), span - 1);
        const int b = qBound(a, qRound(span / 2.0 + half) - 1, span - 1);
        if (i == length - 1) {
            painter->fillRect(run(i, a, b), baseLight ? hi : lo);
            painter->fillRect(run(i, a, a), hi);
            painter->fillRect(run(i, b, b), lo);
            break;
        }
        painter->fillRect(run(i, a, b), fill);
        // edge pixels, including the steps where the edge moves by more than one pixel
        // light: from a up to the previous row's edge; dark: from the previous row's edge to b
        painter->fillRect(run(i, a, qBound(a, prevA - 1, b)), hi);
        painter->fillRect(run(i, qBound(a, prevB + 1, b), b), lo);
        prevA = a;
        prevB = b;
    }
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
}
