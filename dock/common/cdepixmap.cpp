/*
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#include "cdepixmap.h"

#include "schiefercolors.h"

#include <QFile>
#include <QPainter>
#include <QQuickWindow>
#include <QRegularExpression>

#include <algorithm>
#include <cmath>

CdePixmap::CdePixmap(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    setAntialiasing(false);
    setSmooth(false);
}

void CdePixmap::setSource(const QString &source)
{
    if (source == m_source) {
        return;
    }
    m_source = source;
    load();
    Q_EMIT sourceChanged();
}

void CdePixmap::setMaxScale(int maxScale)
{
    if (maxScale == m_maxScale) {
        return;
    }
    m_maxScale = maxScale;
    updateScale();
    update();
    Q_EMIT maxScaleChanged();
}

void CdePixmap::setBase(const QColor &base)
{
    if (base == m_base) {
        return;
    }
    m_base = base;
    render();
    Q_EMIT baseChanged();
}

// X11 color as written in CDE icons: #rrrrggggbbbb, #rrggbb or a name
static QColor xColor(const QString &value)
{
    if (value.compare(QLatin1String("none"), Qt::CaseInsensitive) == 0) {
        return QColor();
    }
    if (value.startsWith(QLatin1Char('#')) && value.size() == 13) {
        return QColor(value.mid(1, 2).toInt(nullptr, 16), value.mid(5, 2).toInt(nullptr, 16), value.mid(9, 2).toInt(nullptr, 16));
    }
    return QColor::fromString(value);
}

void CdePixmap::load()
{
    // parsed icons by path: the lamp switches its source twice a second while it blinks
    static QHash<QString, std::pair<QList<Entry>, QList<QList<int>>>> cache;
    if (const auto it = cache.constFind(m_source); it != cache.cend()) {
        m_entries = it->first;
        m_pixels = it->second;
        render();
        return;
    }
    m_pixels.clear();
    m_entries.clear();
    QFile f(m_source);
    if (!f.open(QIODevice::ReadOnly)) {
        qWarning("CdePixmap: cannot open %s", qPrintable(m_source));
        render();
        return;
    }
    // the quoted strings of the XPM, in order: header, colors, pixel rows
    QStringList strings;
    static const QRegularExpression quoted(QStringLiteral("\"([^\"]*)\""));
    const QString text = QString::fromLatin1(f.readAll());
    for (auto it = quoted.globalMatch(text); it.hasNext();) {
        strings << it.next().captured(1);
    }
    const QStringList header = strings.value(0).split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
    if (header.size() < 4) {
        render();
        return;
    }
    const int w = header[0].toInt(), h = header[1].toInt(), n = header[2].toInt(), cpp = header[3].toInt();
    // the compiled-in icons are small; anything else is not a CDE icon
    if (w < 1 || h < 1 || n < 1 || w > 1024 || h > 1024 || n > 4096 || cpp < 1 || cpp > 4 || strings.size() < 1 + n + h) {
        render();
        return;
    }
    QHash<QString, int> index;
    for (int i = 0; i < n; ++i) {
        const QString line = strings[1 + i];
        const QStringList parts = line.mid(cpp).split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
        Entry e;
        for (int p = 0; p + 1 < parts.size(); p += 2) {
            if (parts[p] == QLatin1String("s")) {
                e.symbol = parts[p + 1];
            } else if (parts[p] == QLatin1String("c")) {
                e.color = xColor(parts[p + 1]);
            }
        }
        index.insert(line.left(cpp), m_entries.size());
        m_entries << e;
    }
    // crop to the visible pixels, so layout and centering use the drawn shape
    QList<QList<int>> all;
    int left = w, right = -1, top = h, bottom = -1;
    for (int y = 0; y < h; ++y) {
        const QString row = strings[1 + n + y];
        QList<int> r;
        for (int x = 0; x < w; ++x) {
            const int k = index.value(row.mid(x * cpp, cpp), -1);
            const bool visible = k >= 0 && m_entries[k].color.isValid() && m_entries[k].symbol != QLatin1String("none");
            r << (visible ? k : -1);
            if (visible) {
                left = std::min(left, x);
                right = std::max(right, x);
                top = std::min(top, y);
                bottom = std::max(bottom, y);
            }
        }
        all << r;
    }
    for (int y = top; y <= bottom; ++y) {
        m_pixels << all[y].mid(left, right - left + 1);
    }
    cache.insert(m_source, {m_entries, m_pixels});
    render();
}

void CdePixmap::render()
{
    const int h = m_pixels.size();
    const int w = h ? m_pixels[0].size() : 0;
    const auto motif = SchieferColors::motifColors(m_base.isValid() ? m_base : QColor(0xae, 0xb2, 0xc3));
    m_image = QImage(w, h, QImage::Format_ARGB32_Premultiplied);
    m_image.fill(Qt::transparent);
    for (int y = 0; y < h; ++y) {
        for (int x = 0; x < w; ++x) {
            const int k = m_pixels[y][x];
            if (k < 0) {
                continue;
            }
            const Entry &e = m_entries[k];
            QColor c = e.color;
            if (e.symbol == QLatin1String("background")) {
                c = m_base.isValid() ? m_base : c;
            } else if (e.symbol == QLatin1String("topShadowColor")) {
                c = motif.topShadow;
            } else if (e.symbol == QLatin1String("bottomShadowColor")) {
                c = motif.bottomShadow;
            } else if (e.symbol == QLatin1String("selectColor")) {
                c = motif.select;
            }
            m_image.setPixel(x, y, c.rgba());
        }
    }
    updateScale();
    update();
}

void CdePixmap::updateScale()
{
    const qreal dpr = window() ? window()->effectiveDevicePixelRatio() : 1.0;
    int scale = std::max(1, int(std::lround(dpr)));
    if (m_maxScale > 0) {
        scale = std::min(scale, m_maxScale);
    }
    if (scale != m_scale) {
        m_scale = scale;
        Q_EMIT pixelScaleChanged();
    }
    setImplicitSize(m_image.width() * m_scale / dpr, m_image.height() * m_scale / dpr);
}

void CdePixmap::itemChange(ItemChange change, const ItemChangeData &value)
{
    QQuickPaintedItem::itemChange(change, value);
    if (change == ItemSceneChange || change == ItemDevicePixelRatioHasChanged) {
        updateScale();
        update();
    }
}

void CdePixmap::paint(QPainter *painter)
{
    // draw in device pixels of the texture: one icon pixel becomes m_scale x m_scale of them.
    // The scale to the texture sits in the world transform or in the device's pixel ratio
    painter->resetTransform();
    const qreal deviceRatio = painter->device()->devicePixelRatioF();
    painter->scale(1 / deviceRatio, 1 / deviceRatio);
    painter->setRenderHint(QPainter::SmoothPixmapTransform, false);
    painter->drawImage(QRect(0, 0, m_image.width() * m_scale, m_image.height() * m_scale), m_image);
}
