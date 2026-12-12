/*
 * Schiefer end piece: what its buttons and ribs do (program menu, KWin shortcuts)
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#pragma once

#include <QObject>
#include <QPointer>
#include <qqmlregistration.h>

class QMenu;
class QQuickItem;

namespace Plasma
{
class Applet;
class ContainmentActions;
}

class SchieferEndcap : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(EndcapActions)

    Q_PROPERTY(bool menuOpen READ menuOpen NOTIFY menuOpenChanged)

public:
    explicit SchieferEndcap(QObject *parent = nullptr);
    ~SchieferEndcap() override;

    bool menuOpen() const;

    // the program menu of the desktop's right click (containment action org.kde.applauncher),
    // opened at anchor towards the screen's free side
    Q_INVOKABLE void programMenu(QObject *applet, QQuickItem *anchor);
    // a KWin global shortcut by its internal name ("Show Desktop", "Overview")
    Q_INVOKABLE void kwinShortcut(const QString &name);

Q_SIGNALS:
    void menuOpenChanged();

private:
    QPointer<QMenu> m_menu;
    QPointer<Plasma::ContainmentActions> m_launcher;
};
