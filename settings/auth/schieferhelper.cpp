// SPDX-License-Identifier: GPL-2.0-or-later
// KAuth helper (root): palette and backdrop of the login screen and the boot screen for all users.
#include "schiefersettings.h"

#include <KAuth/ActionReply>
#include <KAuth/HelperSupport>

class SchieferHelper : public QObject
{
    Q_OBJECT
public Q_SLOTS:
    KAuth::ActionReply apply(const QVariantMap &args)
    {
        QStringList notes;
        try {
            Schiefer::systemApply(args.value(QStringLiteral("palette")).toString(), args.value(QStringLiteral("backdrop")).toString(), notes);
        } catch (const Schiefer::Error &e) {
            KAuth::ActionReply reply = KAuth::ActionReply::HelperErrorReply();
            reply.setErrorDescription(e.message);
            return reply;
        }
        KAuth::ActionReply reply = KAuth::ActionReply::SuccessReply();
        reply.addData(QStringLiteral("notes"), notes);
        return reply;
    }
};

KAUTH_HELPER_MAIN("org.kde.schiefer.system", SchieferHelper)

#include "schieferhelper.moc"
