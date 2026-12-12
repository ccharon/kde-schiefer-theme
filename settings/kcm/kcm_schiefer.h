// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <KQuickConfigModule>

#include <QQmlPropertyMap>
#include <QVariantMap>

class SchieferKcm : public KQuickConfigModule
{
    Q_OBJECT
    // Current values by camelCase key ("thinBevels", "palette", "systemPalette", ...). Undefined: mixed.
    Q_PROPERTY(QQmlPropertyMap *values READ values CONSTANT)
    Q_PROPERTY(QVariantMap defaults READ defaultValues CONSTANT)
    // Number options by key: {min, max}
    Q_PROPERTY(QVariantMap ranges READ ranges CONSTANT)
    // Keys whose option has nothing to switch right now (for example no launcher in the panels)
    Q_PROPERTY(QStringList unavailable READ unavailable NOTIFY stateChanged)
    Q_PROPERTY(QVariantList palettes READ palettes NOTIFY stateChanged)
    Q_PROPERTY(QVariantList systemPalettes READ systemPalettes NOTIFY stateChanged)
    Q_PROPERTY(bool plasmaRunning READ plasmaRunning NOTIFY stateChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QStringList notes READ notes NOTIFY messagesChanged)
    Q_PROPERTY(QStringList errors READ errors NOTIFY messagesChanged)
    // Tab to show: "colors", "controls", "windows", "desktop", "dock" or "login" (first module argument)
    Q_PROPERTY(QString page READ page NOTIFY pageChanged)

public:
    SchieferKcm(QObject *parent, const KPluginMetaData &data, const QVariantList &args);

    QQmlPropertyMap *values() const
    {
        return m_values;
    }
    QVariantMap defaultValues() const
    {
        return m_defaults;
    }
    QVariantMap ranges() const
    {
        return m_ranges;
    }
    QStringList unavailable() const
    {
        return m_unavailable;
    }
    QVariantList palettes() const
    {
        return m_palettes;
    }
    QVariantList systemPalettes() const
    {
        return m_systemPalettes;
    }
    bool plasmaRunning() const
    {
        return m_plasmaRunning;
    }
    bool busy() const
    {
        return m_busy;
    }
    QStringList notes() const
    {
        return m_notes;
    }
    QStringList errors() const
    {
        return m_errors;
    }
    QString page() const
    {
        return m_page;
    }

    Q_INVOKABLE void dismissMessages();

public Q_SLOTS:
    void load() override;
    void save() override;
    void defaults() override;

Q_SIGNALS:
    void stateChanged();
    void busyChanged();
    void messagesChanged();
    void pageChanged();

private:
    void updateState();
    void applySystem();
    void setBusy(bool busy);
    void done();

    QQmlPropertyMap *m_values;
    QVariantMap m_saved;
    QVariantMap m_defaults;
    QVariantMap m_ranges;
    QStringList m_unavailable;
    QVariantList m_palettes;
    QVariantList m_systemPalettes;
    bool m_plasmaRunning = false;
    bool m_busy = false;
    QStringList m_notes;
    QStringList m_errors;
    QString m_page;
    // set while save() runs
    QStringList m_pendingNotes;
    QStringList m_pendingErrors;
};
