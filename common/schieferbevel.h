/*
 * Motif bevels in whole device pixels, shared by the Qt style (kstyle/) and the window decoration (kdecoration/).
 *
 * Depends only on QPainter; included through include_directories ../common.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#pragma once

#include <QPainter>
#include <QRect>
#include <QTransform>

#include <cmath>

namespace SchieferBevel
{
// Edge like fillRect without AA (x.5 rounds up, as the widget clips do), with tolerance for rounding errors
inline int snapToDevice(qreal v)
{
    return int(std::floor(v + 0.5 + 1e-4));
}

// logical in device pixels; switches the painter to device coordinates (save() and restore() around it)
inline QRect beginDevicePixels(QPainter *painter, const QRectF &logical)
{
    const QTransform t = painter->deviceTransform();
    const QRectF m = t.mapRect(logical);
    painter->setWorldTransform(t.inverted() * painter->worldTransform());
    return QRect(QPoint(snapToDevice(m.left()), snapToDevice(m.top())), QPoint(snapToDevice(m.right()) - 1, snapToDevice(m.bottom()) - 1));
}

// Light top/left, dark bottom/right, `width` rings of one pixel in the current coordinate system;
// corners split diagonally
inline void fillBevel(QPainter *painter, const QRect &rect, const QColor &hi, const QColor &lo, int width)
{
    for (int i = 0; i < width; ++i) {
        const int x = rect.left() + i, y = rect.top() + i;
        const int w = rect.width() - 2 * i, h = rect.height() - 2 * i;
        if (w <= 0 || h <= 0) {
            break;
        }
        painter->fillRect(QRect(x, y, w, 1), hi); // top
        painter->fillRect(QRect(x, y, 1, h), hi); // left
        painter->fillRect(QRect(x + 1, y + h - 1, w - 1, 1), lo); // bottom
        painter->fillRect(QRect(x + w - 1, y + 1, 1, h - 1), lo); // right
    }
}

// Logical-to-device scale factor if the transform is a translation plus a uniform fractional
// scale (for example 1.25 or 1.5); otherwise 0, and drawing stays in logical pixels. Integer
// factors (1, 2, 3) give even edges anyway.
inline qreal bevelDeviceScale(const QPainter *painter)
{
    const QTransform t = painter->deviceTransform();
    if (t.type() > QTransform::TxScale || t.m11() <= 0 || !qFuzzyCompare(t.m11(), t.m22()) || qFuzzyCompare(t.m11(), qreal(qRound(t.m11())))) {
        return 0;
    }
    return t.m11();
}

// Ring of `width` logical pixels, `offset` logical pixels inside `logical`, on the same device grid as
// the bevels of the Qt style
inline void fillRing(QPainter *painter, const QRect &logical, const QColor &color, int offset, int width)
{
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing, false);
    if (const qreal scale = bevelDeviceScale(painter)) {
        const int d = qRound(offset * scale);
        fillBevel(painter, beginDevicePixels(painter, logical).adjusted(d, d, -d, -d), color, color, qMax(1, qRound(width * scale)));
    } else {
        fillBevel(painter, logical.adjusted(offset, offset, -offset, -offset), color, color, width);
    }
    painter->restore();
}
}
