/*
 * Schiefer: colors from the active color scheme for the dock widgets
 *  - motifColors(): edge colors from the Motif formula (common/schiefercolors.h)
 *  - desktopColors / frontPanel: group [Schiefer] of the scheme file (color-schemes/<name>.colors);
 *    KDE does not copy this group to kdeglobals, so the file itself is read.
 *    Updates when the scheme in kdeglobals changes (KConfigWatcher) or the file changes.
 *  - usePanelColor / panelColor: option `frontpanel-color` (schieferrc [Dock] FrontPanelColor).
 *    Applies only if the scheme has a FrontPanel color; otherwise the
 *    window color stays (Kirigami.Theme.backgroundColor).
 *  - tabRaise / ledge: schieferrc [Dock] TabRaise (pixels the drawer tabs grow upward)
 *    and Ledge (ledge at the bottom of the front panel); embossedLabels: EmbossedLabels.
 *    Defaults in common/schieferconfig.h.
 *  - activeTitle / activeTitleText: title bar colors of the active window (kdeglobals [WM]
 *    activeBackground/activeForeground), for the drawer title and the focus frame like dtwm;
 *    invalid if the scheme has none.
 *  - inactiveTitle / inactiveTitleText: the same for inactive windows (CDE color set 2), for the
 *    icon box (title, well and icon labels as in dtwm).
 *  - lampColor: lit indicator lamp and attention arrow (CDE FpindcY/FpupY, iconColor6).
 *  - hoverColor(): hover tint from the Motif formula, a third of the way to the light edge.
 *  - visibleOn(): a color for thin lines and bars on a surface, replaced by one of its Motif edges if
 *    it would not stand out.
 *  - tintFrames(): tints the Plasma frames (panel background, popup background) in the window
 *    of an item with the front panel color, or resets them.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#pragma once

#include "schieferconfig.h"

#include <KConfigWatcher>
#include <QColor>
#include <QFileSystemWatcher>
#include <QObject>
#include <QQuickItem>
#include <QQuickWindow>
#include <QStringList>
#include <QTimer>
#include <QVariantMap>
#include <qqmlregistration.h>

class SchieferScheme : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Scheme)
    QML_SINGLETON

    // empty if the scheme has no [Schiefer] group
    Q_PROPERTY(QStringList desktopColors READ desktopColors NOTIFY changed)
    // option frontpanel-color on and the scheme has FrontPanel
    Q_PROPERTY(bool usePanelColor READ usePanelColor NOTIFY changed)
    // front panel color if usePanelColor, otherwise invalid
    Q_PROPERTY(QColor panelColor READ panelColor NOTIFY changed)
    Q_PROPERTY(int tabRaise READ tabRaise NOTIFY changed)
    Q_PROPERTY(bool ledge READ ledge NOTIFY changed)
    Q_PROPERTY(bool embossedLabels READ embossedLabels NOTIFY changed)
    Q_PROPERTY(QColor activeTitle READ activeTitle NOTIFY changed)
    Q_PROPERTY(QColor activeTitleText READ activeTitleText NOTIFY changed)
    Q_PROPERTY(QColor inactiveTitle READ inactiveTitle NOTIFY changed)
    Q_PROPERTY(QColor inactiveTitleText READ inactiveTitleText NOTIFY changed)
    Q_PROPERTY(QColor lampColor READ lampColor CONSTANT)

public:
    explicit SchieferScheme(QObject *parent = nullptr);

    QStringList desktopColors() const { return m_desktopColors; }
    bool usePanelColor() const { return m_panelEnabled && m_frontPanel.isValid(); }
    QColor panelColor() const { return usePanelColor() ? m_frontPanel : QColor(); }
    int tabRaise() const { return m_tabRaise; }
    bool ledge() const { return m_ledge; }
    bool embossedLabels() const { return m_embossedLabels; }
    QColor activeTitle() const { return m_activeTitle; }
    QColor activeTitleText() const { return m_activeTitleText; }
    QColor inactiveTitle() const { return m_inactiveTitle; }
    QColor inactiveTitleText() const { return m_inactiveTitleText; }
    QColor lampColor() const { return QColor(0xff, 0xd7, 0x00); }

    // {top, bottom, select, foreground} for the base color, Motif formula
    Q_INVOKABLE QVariantMap motifColors(const QColor &base) const;
    // hover tint for the base color: a third of the way to the Motif light edge (light and dark)
    Q_INVOKABLE QColor hoverColor(const QColor &base) const;
    // color, or the Motif edge of it that stands out more from surface
    Q_INVOKABLE QColor visibleOn(const QColor &color, const QColor &surface) const;
    // tint the Plasma frames (widgets/panel-background, dialogs/background) in the window of item
    // (usePanelColor) or reset them; runs once per window in the next event loop pass
    Q_INVOKABLE void tintFrames(QQuickItem *item);

Q_SIGNALS:
    void changed();

private:
    void reload();
    void tintWindow(QQuickWindow *window) const;
    void scheduleReload();

    KConfigWatcher::Ptr m_watcher;
    QFileSystemWatcher m_files;
    QTimer m_timer;
    QString m_name;
    QString m_file;
    QStringList m_desktopColors;
    QColor m_frontPanel;
    bool m_panelEnabled = SchieferConfig::FrontPanelColor.fallback;
    int m_tabRaise = SchieferConfig::TabRaise.fallback;
    bool m_ledge = SchieferConfig::Ledge.fallback;
    bool m_embossedLabels = SchieferConfig::EmbossedLabels.fallback;
    QColor m_activeTitle;
    QColor m_activeTitleText;
    QColor m_inactiveTitle;
    QColor m_inactiveTitleText;
    KConfigWatcher::Ptr m_dockWatcher;
};
