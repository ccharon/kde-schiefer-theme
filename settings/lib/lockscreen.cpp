// SPDX-License-Identifier: GPL-2.0-or-later
#include "internal.h"

#include <KLocalizedString>

#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>

namespace Schiefer
{

// ---------------------------------------------------------------- Lock screen
// Plasma 6 loads the lock screen only from the shell package, so the Plasma shell is copied to ~/.local/share
// (same ID, takes precedence) with Schiefer's lockscreen; KPackage rejects symlinks out of the package.
// schiefer-lockscreen-refresh rebuilds the copy at login after updates.

static const QString SHELL_ID = QStringLiteral("org.kde.plasma.desktop");
static const QString LOCK_MARKER = QStringLiteral(".schiefer-lockscreen");
// session/schiefer-lockscreen.sh.in tests the same names
static const QStringList LOCK_MARKERS = {LOCK_MARKER, QStringLiteral(".schiefer-sperrbildschirm")};

static QString lockTarget()
{
    return dataHome() + QStringLiteral("/plasma/shells/") + SHELL_ID;
}

static bool lockIsOurs(const QString &target)
{
    for (const QString &m : LOCK_MARKERS) {
        if (QFileInfo::exists(target + QLatin1Char('/') + m)) {
            return true;
        }
    }
    return false;
}

QVariant lockRead()
{
    const QString target = lockTarget();
    if (!lexists(target)) {
        return false;
    }
    return lockIsOurs(target) ? QVariant(true) : QVariant();
}

static std::pair<QString, QString> lockSources()
{
    QString shell;
    QString ours = qEnvironmentVariable("SCHIEFER_LOCKSCREEN_DIR");
    const QString home = realPath(dataHome());
    for (const QString &d : dataDirs()) {
        const QString s = d + QStringLiteral("/plasma/shells/") + SHELL_ID;
        if (shell.isEmpty() && realPath(d) != home && QFileInfo(s + QStringLiteral("/metadata.json")).isFile()) {
            shell = s;
        }
        const QString o = d + QStringLiteral("/schiefer/lockscreen");
        if (ours.isEmpty() && QFileInfo(o + QStringLiteral("/SchieferLock.qml")).isFile()) {
            ours = o;
        }
    }
    return {shell, ours};
}

// Hash over names, sizes and times of both sources; changes after Plasma or Schiefer updates.
static QString lockFingerprint(const QString &shell, const QString &ours)
{
    QStringList parts;
    for (const QString &base : {shell, ours}) {
        QStringList files;
        QDirIterator it(base, QDir::Files | QDir::Hidden, QDirIterator::Subdirectories | QDirIterator::FollowSymlinks);
        while (it.hasNext()) {
            const QFileInfo fi(it.next());
            files << QStringLiteral("%1:%2:%3").arg(QDir(base).relativeFilePath(fi.filePath())).arg(fi.size()).arg(fi.lastModified().toSecsSinceEpoch());
        }
        files.sort();
        parts << files;
    }
    return QString::fromLatin1(QCryptographicHash::hash(parts.join(QLatin1Char('\n')).toUtf8(), QCryptographicHash::Sha256).toHex());
}

// Copies files and directories, following symlinks.
static bool copyTree(const QString &src, const QString &dst)
{
    const QFileInfo fi(src);
    if (!fi.isDir()) {
        QFile::remove(dst);
        return QFile::copy(src, dst);
    }
    if (!QDir().mkpath(dst)) {
        return false;
    }
    const QStringList names = QDir(src).entryList(QDir::AllEntries | QDir::Hidden | QDir::NoDotAndDotDot | QDir::System);
    for (const QString &name : names) {
        if (!copyTree(src + QLatin1Char('/') + name, dst + QLatin1Char('/') + name)) {
            return false;
        }
    }
    return true;
}

static void removePath(const QString &p)
{
    const QFileInfo fi(p);
    if (fi.isDir() && !fi.isSymLink()) {
        QDir(p).removeRecursively();
    } else if (lexists(p)) {
        QFile::remove(p);
    }
}

void lockBuild(bool onlyIfStale)
{
    const auto [shell, ours] = lockSources();
    if (shell.isEmpty()) {
        throw Error{i18n("Plasma shell %1 not found.", SHELL_ID)};
    }
    if (ours.isEmpty()) {
        throw Error{i18n("The Schiefer lock screen is not installed.")};
    }
    const QString target = lockTarget();
    if (lexists(target) && !lockIsOurs(target)) {
        throw Error{i18n("%1 does not belong to Schiefer and was left untouched.", target)};
    }
    const QString fp = lockFingerprint(shell, ours);
    if (onlyIfStale && readText(target + QLatin1Char('/') + LOCK_MARKER).contains(QStringLiteral("fingerprint=") + fp)) {
        return;
    }
    const QString fresh = target + QStringLiteral(".schiefer-new");
    QDir(fresh).removeRecursively();
    if (!copyTree(shell, fresh)) {
        QDir(fresh).removeRecursively();
        throw Error{i18n("Cannot copy the Plasma shell to %1.", fresh)};
    }
    // config.qml, LockOsd, MediaControls and so on stay from Plasma
    const QString lockdir = fresh + QStringLiteral("/contents/lockscreen");
    for (const QString &name : QDir(ours).entryList(QDir::AllEntries | QDir::Hidden | QDir::NoDotAndDotDot)) {
        removePath(lockdir + QLatin1Char('/') + name);
        if (!copyTree(ours + QLatin1Char('/') + name, lockdir + QLatin1Char('/') + name)) {
            QDir(fresh).removeRecursively();
            throw Error{i18n("Cannot copy the Schiefer lock screen to %1.", lockdir)};
        }
    }
    try {
        writeText(fresh + QLatin1Char('/') + LOCK_MARKER,
                  QStringLiteral("# generated by Schiefer: copy of the Plasma shell with the Schiefer lock screen\nshell=%1\nschiefer=%2\nfingerprint=%3\n")
                      .arg(shell, ours, fp));
    } catch (const Error &) {
        QDir(fresh).removeRecursively();
        throw;
    }
    const QString old = target + QStringLiteral(".schiefer-old");
    QDir(old).removeRecursively();
    if (lexists(target) && !QDir().rename(target, old)) {
        QDir(fresh).removeRecursively();
        throw Error{i18n("Cannot replace %1.", target)};
    }
    if (!QDir().rename(fresh, target)) {
        QDir().rename(old, target);
        QDir(fresh).removeRecursively();
        throw Error{i18n("Cannot create %1.", target)};
    }
    QDir(old).removeRecursively();
}

void lockRemove(Changes &c)
{
    const QString target = lockTarget();
    if (lockIsOurs(target)) {
        QDir(target).removeRecursively();
        c.notes << i18n("Log out and in again: the running Plasma session still uses the removed copy of its shell.");
    } else if (lexists(target)) {
        throw Error{i18n("%1 does not belong to Schiefer and was left untouched.", target)};
    }
}

}
