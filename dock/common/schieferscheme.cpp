/*
 * Schiefer: colors from the active color scheme for the dock widgets
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#include "schieferscheme.h"

#include "schiefercolors.h"

#include <KConfig>
#include <KConfigGroup>
#include <KSharedConfig>

#include <Kirigami/Platform/PlatformTheme>

#include <QFile>
#include <QPointer>
#include <QQuickItem>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QtQml/qqml.h>

#include <algorithm>
#include <functional>

SchieferScheme::SchieferScheme(QObject *parent)
    : QObject(parent)
{
    m_timer.setSingleShot(true);
    m_timer.setInterval(150);
    connect(&m_timer, &QTimer::timeout, this, &SchieferScheme::reload);
    connect(&m_files, &QFileSystemWatcher::fileChanged, this, &SchieferScheme::scheduleReload);
    const QString rcFile = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QLatin1Char('/') + SchieferConfig::File;
    connect(&m_files, &QFileSystemWatcher::directoryChanged, this, [this, rcFile] {
        if (QFile::exists(rcFile)) {
            scheduleReload();
        }
    });

    auto cfg = KSharedConfig::openConfig(QStringLiteral("kdeglobals"));
    m_watcher = KConfigWatcher::create(cfg);
    connect(m_watcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group, const QByteArrayList &) {
        const QString n = group.name();
        if (n == QLatin1String("General") || n == QLatin1String("Schiefer") || n == QLatin1String("WM")) {
            scheduleReload();
        }
    });
    // dock options: schieferrc [Dock]
    m_dockWatcher = KConfigWatcher::create(KSharedConfig::openConfig(SchieferConfig::File, KConfig::NoGlobals));
    connect(m_dockWatcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group, const QByteArrayList &) {
        if (group.name() == SchieferConfig::DockGroup) {
            scheduleReload();
        }
    });
    reload();
}

void SchieferScheme::scheduleReload()
{
    m_timer.start();
}

QVariantMap SchieferScheme::motifColors(const QColor &base) const
{
    const auto m = SchieferColors::motifColors(base);
    return QVariantMap{{QStringLiteral("top"), m.topShadow},
                       {QStringLiteral("bottom"), m.bottomShadow},
                       {QStringLiteral("select"), m.select},
                       {QStringLiteral("foreground"), m.foreground}};
}

QColor SchieferScheme::hoverColor(const QColor &base) const
{
    // A third of the way from the base color to the Motif light edge: stays visibly below
    // the light edge (the relief stays readable) and looks similarly strong in light and dark palettes
    const QColor top = SchieferColors::motifColors(base).topShadow;
    const QColor b = base.toRgb();
    auto third = [](int from, int to) {
        return from + (to - from) / 3;
    };
    return QColor(third(b.red(), top.red()), third(b.green(), top.green()), third(b.blue(), top.blue()), b.alpha());
}

QColor SchieferScheme::visibleOn(const QColor &color, const QColor &surface) const
{
    return SchieferColors::visibleOn(color.toRgb(), surface.toRgb());
}

void SchieferScheme::tintFrames(QQuickItem *item)
{
    if (!item || !item->window()) {
        return;
    }
    // every dock applet in a window asks at the same moments: one walk per window and event loop pass.
    // The flag sits on the window, so the copies of this class in the other applet plugins see it too.
    QQuickWindow *window = item->window();
    static const char *pending = "_schieferTintPending";
    if (window->property(pending).toBool()) {
        return;
    }
    window->setProperty(pending, true);
    QTimer::singleShot(0, this, [this, window = QPointer<QQuickWindow>(window)] {
        if (window) {
            window->setProperty(pending, false);
            tintWindow(window);
        }
    });
}

void SchieferScheme::tintWindow(QQuickWindow *window) const
{
    if (!window->contentItem()) {
        return;
    }
    const QColor color = panelColor();
    // The panel background (shell Panel.qml) and popup background (DialogBackground) are
    // KSvg frames; they tint their ColorScheme-Background areas from their Kirigami.Theme.
    // Only the frame's own background color is set (does not affect children).
    std::function<void(QQuickItem *)> walk = [&](QQuickItem *it) {
        if (it->inherits("KSvg::FrameSvgItem")) {
            const QString path = it->property("imagePath").toString();
            if (path.endsWith(QLatin1String("widgets/panel-background")) || path.endsWith(QLatin1String("dialogs/background"))) {
                const bool tinted = it->property("_schieferTint").toBool();
                if (color.isValid() || tinted) {
                    auto *theme = qobject_cast<Kirigami::Platform::PlatformTheme *>(
                        qmlAttachedPropertiesObject<Kirigami::Platform::PlatformTheme>(it, true));
                    if (theme) {
                        theme->setCustomBackgroundColor(color);
                        it->setProperty("_schieferTint", color.isValid());
                    }
                }
            }
        }
        const auto children = it->childItems();
        for (QQuickItem *c : children) {
            walk(c);
        }
    };
    walk(window->contentItem());
}

void SchieferScheme::reload()
{
    auto globals = KSharedConfig::openConfig(QStringLiteral("kdeglobals"));
    globals->reparseConfiguration();
    const QString name = globals->group(QStringLiteral("General")).readEntry("ColorScheme", QString());

    // scheme file color-schemes/<name>.colors; ~/.local/share comes before /usr/share
    QString file;
    if (!name.isEmpty()) {
        file = QStandardPaths::locate(QStandardPaths::GenericDataLocation, QStringLiteral("color-schemes/") + name + QStringLiteral(".colors"));
    }
    KConfigGroup g;
    KConfig fileCfg(file.isEmpty() ? QStringLiteral("/nonexistent") : file, KConfig::SimpleConfig);
    if (!file.isEmpty() && fileCfg.hasGroup(QStringLiteral("Schiefer"))) {
        g = fileCfg.group(QStringLiteral("Schiefer"));
    } else {
        // fallback: [Schiefer] in kdeglobals (for example copied there by hand or by a test setup)
        g = globals->group(QStringLiteral("Schiefer"));
    }

    QStringList colors;
    const auto parts = g.readEntry("DesktopColors", QString()).split(QLatin1Char(','), Qt::SkipEmptyParts);
    for (const QString &p : parts) {
        const QColor c(p.trimmed());
        if (c.isValid()) {
            colors << c.name();
        }
    }
    QColor panel(g.readEntry("FrontPanel", QString()).trimmed());

    using namespace SchieferConfig;
    auto rc = KSharedConfig::openConfig(File, KConfig::NoGlobals);
    rc->reparseConfiguration();
    const bool panelEnabled = rc->group(FrontPanelColor.group).readEntry(FrontPanelColor.key, FrontPanelColor.fallback);
    const int tabRaise = SchieferConfig::clamp(TabRaise, rc->group(TabRaise.group).readEntry(TabRaise.key, TabRaise.fallback));
    const bool ledge = rc->group(Ledge.group).readEntry(Ledge.key, Ledge.fallback);
    const bool embossed = rc->group(EmbossedLabels.group).readEntry(EmbossedLabels.key, EmbossedLabels.fallback);
    // KDE writes the scheme's [WM] group into kdeglobals
    const KConfigGroup wm = globals->group(QStringLiteral("WM"));
    const QColor activeTitle = wm.readEntry("activeBackground", QColor());
    const QColor activeTitleText = wm.readEntry("activeForeground", QColor());
    const QColor inactiveTitle = wm.readEntry("inactiveBackground", QColor());
    const QColor inactiveTitleText = wm.readEntry("inactiveForeground", QColor());

    // watch the file (an atomic rewrite removes the watch, so add it again every time)
    if (!m_files.files().isEmpty()) {
        m_files.removePaths(m_files.files());
    }
    if (!file.isEmpty()) {
        m_files.addPath(file);
    }
    // kdeglobals itself too (scheme changes without a D-Bus notification, for example kwriteconfig6 without --notify)
    const QString configDir = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    m_files.addPath(configDir + QStringLiteral("/kdeglobals"));
    // schieferrc edited by hand; while it does not exist, the config directory sees it appear
    const QString rcFile = configDir + QLatin1Char('/') + SchieferConfig::File;
    if (!m_files.directories().isEmpty()) {
        m_files.removePaths(m_files.directories());
    }
    if (QFile::exists(rcFile)) {
        m_files.addPath(rcFile);
    } else {
        m_files.addPath(configDir);
    }

    if (name != m_name || file != m_file || colors != m_desktopColors || panel != m_frontPanel || panelEnabled != m_panelEnabled
        || tabRaise != m_tabRaise || ledge != m_ledge || embossed != m_embossedLabels || activeTitle != m_activeTitle || activeTitleText != m_activeTitleText
        || inactiveTitle != m_inactiveTitle || inactiveTitleText != m_inactiveTitleText) {
        m_inactiveTitle = inactiveTitle;
        m_inactiveTitleText = inactiveTitleText;
        m_activeTitle = activeTitle;
        m_activeTitleText = activeTitleText;
        m_panelEnabled = panelEnabled;
        m_tabRaise = tabRaise;
        m_ledge = ledge;
        m_embossedLabels = embossed;
        m_name = name;
        m_file = file;
        m_desktopColors = colors;
        m_frontPanel = panel;
        Q_EMIT changed();
    }
}
