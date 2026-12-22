// SPDX-License-Identifier: GPL-2.0-or-later
// kded module: keeps the exact Motif colors in ~/.config/gtk-{3,4}.0/colors.css. kde-gtk-config rewrites
// those files at login and on every color scheme change, which drops the block.
// Rebuilds the GTK theme overlay at login after an update of the theme.
// Also keeps the Schiefer CSS in the Firefox and Thunderbird profiles in step with the scheme and the
// installed package, and puts it into profiles made since.
#include "schieferconfig.h"
#include "schiefersettings.h"

#include <KConfigWatcher>
#include <KDEDModule>
#include <KPluginFactory>
#include <KSharedConfig>

#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QTimer>

class SchieferModule : public KDEDModule
{
    Q_OBJECT
public:
    SchieferModule(QObject *parent, const QVariantList &)
        : KDEDModule(parent)
    {
        m_timer.setSingleShot(true);
        // kde-gtk-config may write more than once in a row
        m_timer.setInterval(300);
        connect(&m_timer, &QTimer::timeout, this, &SchieferModule::update);
        connect(&m_files, &QFileSystemWatcher::fileChanged, this, &SchieferModule::changed);
        connect(&m_files, &QFileSystemWatcher::directoryChanged, this, &SchieferModule::changed);

        m_watcher = KConfigWatcher::create(KSharedConfig::openConfig(SchieferConfig::File, KConfig::SimpleConfig));
        connect(m_watcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group) {
            if (group.name() == SchieferConfig::MotifColors.group) {
                m_timer.start();
            } else if (group.name() == SchieferConfig::MozillaGroup || group.name() == SchieferConfig::RadioDiamond.group) {
                // repairs a sync that read an option just before it changed; [Style] holds diamond and thin edges
                m_mozillaTimer.start();
            }
        });
        m_mozillaTimer.setSingleShot(true);
        m_mozillaTimer.setInterval(300);
        connect(&m_mozillaTimer, &QTimer::timeout, this, &SchieferModule::updateMozilla);
        m_globals = KConfigWatcher::create(KSharedConfig::openConfig(QStringLiteral("kdeglobals")));
        connect(m_globals.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group) {
            if (group.name() == QLatin1String("General") || group.name() == QLatin1String("WM") || group.name().startsWith(QLatin1String("Colors:"))) {
                m_mozillaTimer.start();
            }
        });
        watch();
        m_timer.start();
        m_mozillaTimer.start();
        try {
            Schiefer::gtkRefresh();
        } catch (const Schiefer::Error &e) {
            qWarning("Schiefer: %s", qPrintable(e.message));
        }
    }

private:
    void watch()
    {
        // ~/.config only while a gtk-*.0 directory is missing, to see it appear
        QStringList paths;
        bool missing = false;
        for (const QString &f : Schiefer::gtkColorsFiles()) {
            paths << QFileInfo(f).path() << f;
            missing = missing || !QFileInfo::exists(QFileInfo(f).path());
        }
        if (missing) {
            paths << Schiefer::configHome();
        } else if (m_files.directories().contains(Schiefer::configHome())) {
            m_files.removePath(Schiefer::configHome());
        }
        for (const QString &p : std::as_const(paths)) {
            if (QFileInfo::exists(p) && !m_files.files().contains(p) && !m_files.directories().contains(p)) {
                m_files.addPath(p);
            }
        }
    }

    void changed()
    {
        // a file replaced by rename drops out of the watcher
        watch();
        m_timer.start();
    }

    void update()
    {
        QStringList errors;
        Schiefer::gtkColorsWrite(Schiefer::gtkColorsEnabled(), &errors);
        for (const QString &e : std::as_const(errors)) {
            qWarning("Schiefer: %s", qPrintable(e));
        }
    }

    void updateMozilla()
    {
        QStringList errors;
        Schiefer::mozillaSync(&errors);
        for (const QString &e : std::as_const(errors)) {
            qWarning("Schiefer: %s", qPrintable(e));
        }
    }

    QFileSystemWatcher m_files;
    KConfigWatcher::Ptr m_watcher;
    KConfigWatcher::Ptr m_globals;
    QTimer m_timer;
    QTimer m_mozillaTimer;
};

K_PLUGIN_CLASS_WITH_JSON(SchieferModule, "schieferkded.json")

#include "schieferkded.moc"
