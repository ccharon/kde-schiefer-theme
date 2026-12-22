// SPDX-License-Identifier: GPL-2.0-or-later
#include "internal.h"

#include <KLocalizedString>

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusError>
#include <QDBusMessage>
#include <QElapsedTimer>
#include <QEventLoop>
#include <QProcess>
#include <QStandardPaths>
#include <QTimer>

namespace Schiefer
{

// ---------------------------------------------------------------- Processes

static bool have(const QString &prog)
{
    return !QStandardPaths::findExecutable(prog).isEmpty();
}

Proc run(const QString &prog, const QStringList &args, int timeout)
{
    Proc r;
    if (!have(prog)) {
        r.err = i18n("%1 is not installed", prog);
        return r;
    }
    QProcess p;
    p.start(prog, args);
    if (!p.waitForFinished(timeout)) {
        p.kill();
        p.waitForFinished();
        r.err = i18n("%1 did not finish", prog);
        return r;
    }
    r.out = QString::fromUtf8(p.readAllStandardOutput());
    r.err = QString::fromUtf8(p.readAllStandardError()).trimmed();
    r.ok = p.exitStatus() == QProcess::NormalExit && p.exitCode() == 0;
    return r;
}

void pause(int ms)
{
    QEventLoop loop;
    QTimer::singleShot(ms, &loop, &QEventLoop::quit);
    loop.exec(QEventLoop::ExcludeUserInputEvents);
}

// ---------------------------------------------------------------- Plasma scripting

bool plasmaRunning()
{
    auto *iface = QDBusConnection::sessionBus().interface();
    return iface && iface->isServiceRegistered(QStringLiteral("org.kde.plasmashell"));
}

QString plasmaJs(const QString &script, int timeoutMs)
{
    // The settings page reads several values in a row; after one timeout the other reads fail at once.
    static QElapsedTimer hung;
    if (timeoutMs == ReadTimeout && hung.isValid() && !hung.hasExpired(10000)) {
        throw Error{i18n("Plasma does not respond.")};
    }
    if (!plasmaRunning()) {
        throw Error{i18n("Plasma is not running. This setting needs a running Plasma session.")};
    }
    QDBusMessage msg = QDBusMessage::createMethodCall(QStringLiteral("org.kde.plasmashell"),
                                                      QStringLiteral("/PlasmaShell"),
                                                      QStringLiteral("org.kde.PlasmaShell"),
                                                      QStringLiteral("evaluateScript"));
    msg << script;
    const QDBusMessage reply = QDBusConnection::sessionBus().call(msg, QDBus::Block, timeoutMs);
    if (reply.type() != QDBusMessage::ReplyMessage) {
        const auto type = QDBusError(reply).type();
        if (type == QDBusError::NoReply || type == QDBusError::Timeout || type == QDBusError::TimedOut) {
            hung.start();
        }
        throw Error{i18n("Plasma script failed: %1", reply.errorMessage())};
    }
    hung.invalidate();
    return reply.arguments().value(0).toString().trimmed();
}

QString jsStr(const QString &s)
{
    QString e = s;
    e.replace(QLatin1Char('\\'), QStringLiteral("\\\\")).replace(QLatin1Char('"'), QStringLiteral("\\\""));
    return QLatin1Char('"') + e + QLatin1Char('"');
}

void dbusCall(const QString &service, const QString &path, const QString &iface, const QString &method)
{
    QDBusConnection::sessionBus().call(QDBusMessage::createMethodCall(service, path, iface, method), QDBus::Block, 10000);
}

}
