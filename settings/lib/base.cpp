// SPDX-License-Identifier: GPL-2.0-or-later
#include "internal.h"
#include "schieferconfig.h"

#include <KConfig>
#include <KConfigGroup>
#include <KLocalizedString>

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>

#include <unistd.h>

namespace Schiefer
{

// ---------------------------------------------------------------- Paths and files

static QString envDir(const char *name, const QString &fallback)
{
    const QString v = qEnvironmentVariable(name);
    return v.isEmpty() ? fallback : v;
}

QString configHome()
{
    return envDir("XDG_CONFIG_HOME", QDir::homePath() + QStringLiteral("/.config"));
}

QString dataHome()
{
    return envDir("XDG_DATA_HOME", QDir::homePath() + QStringLiteral("/.local/share"));
}

const QStringList SYSTEM_DATA_DIRS = {QStringLiteral(SCHIEFER_ROOT "/usr/local/share"), QStringLiteral(SCHIEFER_ROOT "/usr/share")};

QStringList dataDirs()
{
    // Root helpers get a fixed list, never one from the environment.
    const QString v = geteuid() == 0 ? QString() : qEnvironmentVariable("XDG_DATA_DIRS");
    return v.isEmpty() ? SYSTEM_DATA_DIRS : v.split(QLatin1Char(':'), Qt::SkipEmptyParts);
}

QString realPath(const QString &p)
{
    const QString c = QFileInfo(p).canonicalFilePath();
    return c.isEmpty() ? QDir::cleanPath(p) : c;
}

bool lexists(const QString &p)
{
    const QFileInfo fi(p);
    return fi.exists() || fi.isSymLink();
}

QByteArray readBytes(const QString &path, bool *ok)
{
    QFile f(path);
    const bool opened = f.open(QIODevice::ReadOnly);
    if (ok) {
        *ok = opened;
    }
    return opened ? f.readAll() : QByteArray();
}

QString readText(const QString &path, bool *ok)
{
    return QString::fromUtf8(readBytes(path, ok));
}

void writeText(const QString &path, const QString &text)
{
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate) || f.write(text.toUtf8()) < 0 || !f.flush()) {
        throw Error{i18n("cannot write %1: %2", path, f.errorString())};
    }
}

bool saveBytes(const QString &path, const QByteArray &data)
{
    bool exists = false;
    if (readBytes(path, &exists) == data && exists) {
        return false;
    }
    QSaveFile f(path);
    if (!f.open(QIODevice::WriteOnly) || f.write(data) < 0 || !f.commit()) {
        throw Error{i18n("cannot write %1: %2", path, f.errorString())};
    }
    return true;
}

bool asBool(const QString &v, bool fallback)
{
    if (v.isEmpty()) {
        return fallback;
    }
    const QString s = v.trimmed().toLower();
    return s == QLatin1String("true") || s == QLatin1String("1") || s == QLatin1String("yes") || s == QLatin1String("on");
}

// ---------------------------------------------------------------- KConfig

static KConfigGroup openGroup(KConfig &cfg, const QStringList &groups)
{
    KConfigGroup g = cfg.group(groups.first());
    for (qsizetype i = 1; i < groups.size(); ++i) {
        g = g.group(groups.at(i));
    }
    return g;
}

// Same cascade as kreadconfig6 (~/.config/kdedefaults, /etc/xdg); kdeglobals only for kdeglobals itself.
static KConfig::OpenFlags cascade(const QString &file)
{
    return file == QLatin1String("kdeglobals") ? KConfig::FullConfig : KConfig::NoGlobals;
}

QString readEntry(const QString &file, const QStringList &groups, const QString &key, const QString &fallback)
{
    KConfig cfg(file, cascade(file));
    const QString v = openGroup(cfg, groups).readEntry(key, QString());
    return v.isEmpty() ? fallback : v;
}

bool enabled(const SchieferConfig::BoolEntry &e)
{
    return asBool(readEntry(SchieferConfig::File, {e.group}, e.key), e.fallback);
}

void writeEntry(const QString &file, const QStringList &groups, const QString &key, const QVariant &value, bool notify)
{
    KConfig cfg(file, cascade(file));
    KConfigGroup g = openGroup(cfg, groups);
    const KConfig::WriteConfigFlags flags = notify ? KConfig::Persistent | KConfig::Notify : KConfig::Persistent;
    if (!value.isValid()) {
        g.deleteEntry(key, flags);
    } else if (value.typeId() == QMetaType::Bool) {
        g.writeEntry(key, value.toBool(), flags);
    } else {
        g.writeEntry(key, value.toString(), flags);
    }
    if (!cfg.sync()) {
        throw Error{i18n("cannot write %1", file)};
    }
}

}
