/*
 * Schiefer drawer applet
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#include "schieferdrawer.h"

#include <QJsonArray>
#include <QQmlEngine>
#include <QQuickItem>

#include <KPluginFactory>
#include <PlasmaQuick/SharedQmlEngine>

using namespace Qt::StringLiterals;

SchieferDrawer::SchieferDrawer(QObject *parent, const KPluginMetaData &data, const QVariantList &args)
    : Plasma::Applet(parent, data, args)
{
}

// the controllers belong to the shared QML engine, which outlives the applet
SchieferDrawer::~SchieferDrawer()
{
    if (!m_faceController)
        return;
    // faces first: deleted along with the controller they would re-evaluate against a null controller
    qDeleteAll(m_faceController->findChildren<QQuickItem *>(Qt::FindDirectChildrenOnly));
    delete m_faceController;
}

KConfigGroup SchieferDrawer::meterGroup() const
{
    return config().group(u"Meter"_s);
}

KSysGuard::SensorFaceController *SchieferDrawer::faceController()
{
    if (m_faceController)
        return m_faceController;

    KConfigGroup cg = meterGroup();
    const bool fresh = !cg.exists();
    // the shared engine is the one the applet's QML runs in
    auto qmlObject = new PlasmaQuick::SharedQmlEngine();
    m_faceController = new KSysGuard::SensorFaceController(cg, qmlObject->engine().get(), new QQmlEngine(this));
    qmlObject->deleteLater();

    if (fresh) {
        m_faceController->setFaceId(u"org.kde.ksysguard.linechart"_s);
        // the drawer's title bar names the meter already
        m_faceController->setShowTitle(false);
        // the battery id carries its serial number; the pattern matches any battery
        m_faceController->setHighPrioritySensorIds(QJsonArray{u"cpu/all/usage"_s,
                                                              u"cpu/all/maximumTemperature"_s,
                                                              u"power/.*/chargePercentage"_s});
    }
    return m_faceController;
}

KSysGuard::SensorFaceController *SchieferDrawer::workaroundController(QQuickItem *context)
{
    KConfigGroup cg = meterGroup();
    auto controller = new KSysGuard::SensorFaceController(cg, qmlEngine(context), new QQmlEngine(context));
    connect(context, &QObject::destroyed, controller, &QObject::deleteLater);
    return controller;
}

void SchieferDrawer::configChanged()
{
    Plasma::Applet::configChanged();
    if (m_faceController) {
        KConfigGroup cg = meterGroup();
        m_faceController->loadConfig(cg);
    }
}

K_PLUGIN_CLASS_WITH_JSON(SchieferDrawer, "metadata.json")

#include "schieferdrawer.moc"
