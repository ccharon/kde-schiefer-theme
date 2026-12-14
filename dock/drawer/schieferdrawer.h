/*
 * Schiefer drawer applet: provides the libksysguard face controller for the performance
 * meter face, set up the way Plasma's System Monitor widget does it
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#pragma once

#include <Plasma/Applet>

#include <faces/SensorFaceController.h>

class QQuickItem;

class SchieferDrawer : public Plasma::Applet
{
    Q_OBJECT
    // created on the first read, so drawers with other faces start no sensor queries;
    // constant for QML, which never sees it unset
    Q_PROPERTY(KSysGuard::SensorFaceController *faceController READ faceController CONSTANT)

public:
    SchieferDrawer(QObject *parent, const KPluginMetaData &data, const QVariantList &args);
    ~SchieferDrawer() override;

    KSysGuard::SensorFaceController *faceController();
    // the appearance page needs its own controller (KDE bug 424458)
    Q_INVOKABLE KSysGuard::SensorFaceController *workaroundController(QQuickItem *context);

public Q_SLOTS:
    void configChanged() override;

private:
    KConfigGroup meterGroup() const;

    KSysGuard::SensorFaceController *m_faceController = nullptr;
};
