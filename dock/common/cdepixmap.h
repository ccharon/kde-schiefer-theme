/*
 * Schiefer: CDE icon (XPM) in the colors of the panel, enlarged by whole device pixels.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#pragma once

#include <QColor>
#include <QImage>
#include <QQuickPaintedItem>
#include <qqmlregistration.h>

class CdePixmap : public QQuickPaintedItem
{
    Q_OBJECT
    QML_ELEMENT
    // resource path, for example ":/schiefer/cde/Fplock.s.pm"
    Q_PROPERTY(QString source READ source WRITE setSource NOTIFY sourceChanged)
    // color behind the icon; its Motif colors replace the symbolic shadow and select colors
    Q_PROPERTY(QColor base READ base WRITE setBase NOTIFY baseChanged)
    // device pixels per icon pixel: round(dpr), at most maxScale, at least 1
    Q_PROPERTY(int pixelScale READ pixelScale NOTIFY pixelScaleChanged)
    // upper limit for pixelScale, so icons next to each other share one pixel size; 0: no limit
    Q_PROPERTY(int maxScale READ maxScale WRITE setMaxScale NOTIFY maxScaleChanged)

public:
    explicit CdePixmap(QQuickItem *parent = nullptr);

    QString source() const { return m_source; }
    void setSource(const QString &source);
    QColor base() const { return m_base; }
    void setBase(const QColor &base);
    int pixelScale() const { return m_scale; }
    int maxScale() const { return m_maxScale; }
    void setMaxScale(int maxScale);

    void paint(QPainter *painter) override;

Q_SIGNALS:
    void sourceChanged();
    void baseChanged();
    void pixelScaleChanged();
    void maxScaleChanged();

protected:
    void itemChange(ItemChange change, const ItemChangeData &value) override;

private:
    struct Entry {
        QString symbol;
        QColor color;
    };
    void load();
    void render();
    void updateScale();

    QString m_source;
    QColor m_base;
    int m_scale = 1;
    int m_maxScale = 0;
    // pixels cropped to the visible part, as indexes into m_entries (-1: transparent)
    QList<QList<int>> m_pixels;
    QList<Entry> m_entries;
    QImage m_image;
};
