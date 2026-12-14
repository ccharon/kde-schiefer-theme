/*
 * Schiefer: small helpers for the dock widgets (launching, desktops, session)
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#pragma once

#include <QObject>
#include <QQuickItem>
#include <QUrl>
#include <QVariantMap>
#include <qqmlregistration.h>

class SchieferHelper : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Helper)

public:
    explicit SchieferHelper(QObject *parent = nullptr);

    // name, icon, genericName of a launcher (.desktop, applications: URL or file)
    Q_INVOKABLE QVariantMap launcherData(const QUrl &url) const;
    // desktop entry id of an application launcher ("org.kde.dolphin"); empty for anything else
    Q_INVOKABLE QString appId(const QUrl &url) const;
    // SingleMainWindow=true in the .desktop file: the program never wants a second window
    Q_INVOKABLE bool singleMainWindow(const QUrl &url) const;
    // open a launcher: also runs programs and scripts (like a click in the launcher menu)
    Q_INVOKABLE void openUrl(const QUrl &url);
    // open an entry of the folder drawer: files only with their application, never execute;
    // .desktop launchers go through the KIO trust check (executable bit or standard location)
    Q_INVOKABLE void openFile(const QUrl &url);
    // true for application launchers (applications: URLs, .desktop files): dropped, they are installed
    Q_INVOKABLE bool isLauncher(const QUrl &url) const;
    // targets that take dropped files: launchers, folders, the trash; never executables or plain files
    Q_INVOKABLE bool takesDrops(const QUrl &target) const;
    // files dropped onto target, as in Dolphin (KIO::drop): an application opens them, a folder
    // offers copy, move and link, the trash takes them. context: item whose window owns the dialogs
    Q_INVOKABLE void dropOnto(const QUrl &target, const QList<QUrl> &urls, int modifiers, QQuickItem *context);
    // files dropped with a command line; %f %F %u %U as in a desktop entry's Exec key
    Q_INVOKABLE void runDropCommand(const QString &command, const QList<QUrl> &urls);
    // "choose application" dialog; result through launcherChosen()
    Q_INVOKABLE void chooseLauncher(const QString &tag);

    Q_INVOKABLE void setCurrentDesktop(const QString &id);
    Q_INVOKABLE void lockScreen();
    // KDE dialog with all choices (sleep, hibernate, restart, shut down, log out)
    Q_INVOKABLE void powerPrompt();
    // test helper: true if the environment variable SCHIEFER_DOCK_OPEN equals title
    Q_INVOKABLE bool testOpen(const QString &title) const;
    Q_INVOKABLE QString testValue() const;

Q_SIGNALS:
    void launcherChosen(const QString &url, const QString &tag);
};
