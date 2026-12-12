// SPDX-License-Identifier: GPL-2.0-or-later
// kded module: keeps the exact Motif colors in ~/.config/gtk-{3,4}.0/colors.css. kde-gtk-config rewrites
// those files at login and on every color scheme change, which drops the block.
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
            }
        });
        watch();
        m_timer.start();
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

    QFileSystemWatcher m_files;
    KConfigWatcher::Ptr m_watcher;
    QTimer m_timer;
};

K_PLUGIN_CLASS_WITH_JSON(SchieferModule, "schieferkded.json")

#include "schieferkded.moc"
