/*
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#include "schieferendcap.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QGuiApplication>
#include <QMenu>
#include <QQuickItem>
#include <QQuickWindow>
#include <QScreen>

#include <KConfigGroup>
#include <Plasma/Applet>
#include <Plasma/Containment>
#include <Plasma/ContainmentActions>
#include <Plasma/PluginLoader>

SchieferEndcap::SchieferEndcap(QObject *parent)
    : QObject(parent)
{
}

SchieferEndcap::~SchieferEndcap()
{
    delete m_menu;
    delete m_launcher;
}

bool SchieferEndcap::menuOpen() const
{
    return m_menu && m_menu->isVisible();
}

void SchieferEndcap::programMenu(QObject *appletObject, QQuickItem *anchor)
{
    auto *applet = qobject_cast<Plasma::Applet *>(appletObject);
    if (!applet || !anchor || !anchor->window()) {
        return;
    }
    if (m_menu) {
        m_menu->close();
        return;
    }
    if (!m_launcher) {
        // the plugin builds its actions from KServiceGroup on every call
        m_launcher = Plasma::PluginLoader::self()->loadContainmentActions(applet->containment(), QStringLiteral("org.kde.applauncher"));
        if (!m_launcher) {
            qWarning("schiefer endcap: containment action org.kde.applauncher not found");
            return;
        }
        m_launcher->setParent(this);
        // reads showAppsByName (default: program names, as on the desktop)
        m_launcher->restore(applet->config().group(QStringLiteral("ProgramMenu")));
    }

    auto *menu = new QMenu;
    menu->setAttribute(Qt::WA_DeleteOnClose);
    menu->addActions(m_launcher->contextualActions());
    if (menu->isEmpty()) {
        delete menu;
        return;
    }
    m_menu = menu;
    connect(menu, &QMenu::aboutToHide, this, &SchieferEndcap::menuOpenChanged, Qt::QueuedConnection);
    connect(menu, &QObject::destroyed, this, &SchieferEndcap::menuOpenChanged);

    // as a popup of the panel window, on the side of the anchor that faces the free screen area
    menu->winId();
    menu->windowHandle()->setTransientParent(anchor->window());
    const QPointF topLeft = anchor->mapToGlobal(QPointF(0, 0));
    const QSize size = menu->sizeHint();
    const QRect screen = anchor->window()->screen() ? anchor->window()->screen()->geometry() : QRect();
    const bool below = topLeft.y() + anchor->height() / 2 < screen.center().y();
    const bool leftAligned = topLeft.x() + anchor->width() / 2 < screen.center().x();
    QPoint pos(qRound(leftAligned ? topLeft.x() : topLeft.x() + anchor->width() - size.width()),
               qRound(below ? topLeft.y() + anchor->height() : topLeft.y() - size.height()));
    menu->popup(pos);
    Q_EMIT menuOpenChanged();
}

void SchieferEndcap::kwinShortcut(const QString &name)
{
    QDBusMessage msg = QDBusMessage::createMethodCall(QStringLiteral("org.kde.kglobalaccel"),
                                                      QStringLiteral("/component/kwin"),
                                                      QStringLiteral("org.kde.kglobalaccel.Component"),
                                                      QStringLiteral("invokeShortcut"));
    msg << name;
    QDBusConnection::sessionBus().asyncCall(msg);
}
