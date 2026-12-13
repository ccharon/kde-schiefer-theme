// SPDX-License-Identifier: GPL-2.0-or-later
#include "kcm_schiefer.h"

#include "schiefersettings.h"

#include <KAuth/Action>
#include <KAuth/ExecuteJob>
#include <KLocalizedString>
#include <KPluginFactory>

#include <QPointer>

K_PLUGIN_CLASS_WITH_JSON(SchieferKcm, "kcm_schiefer.json")

namespace
{
class ValueMap : public QQmlPropertyMap
{
public:
    explicit ValueMap(QObject *parent)
        : QQmlPropertyMap(this, parent)
    {
    }
};
}

static const QString AUTH_ACTION = QStringLiteral("org.kde.schiefer.system.apply");

// "thin-bevels" -> "thinBevels"; QML property names cannot contain hyphens.
static QString keyOf(const QString &id)
{
    QString out;
    bool upper = false;
    for (const QChar c : id) {
        if (c == QLatin1Char('-')) {
            upper = true;
            continue;
        }
        out += upper ? c.toUpper() : c;
        upper = false;
    }
    return out;
}

static QVariantMap paletteMap(const Schiefer::Palette &p)
{
    QVariantList desktop;
    for (const QColor &c : p.desktopColors) {
        desktop << c;
    }
    return {
        {QStringLiteral("id"), p.id},
        {QStringLiteral("name"), p.name},
        {QStringLiteral("desktopColors"), desktop},
        {QStringLiteral("window"), p.window},
        {QStringLiteral("windowText"), p.windowText},
        {QStringLiteral("selection"), p.selection},
        {QStringLiteral("frontPanel"), p.frontPanel.isValid() ? p.frontPanel : p.window},
    };
}

SchieferKcm::SchieferKcm(QObject *parent, const KPluginMetaData &data, const QVariantList &args)
    : KQuickConfigModule(parent, data)
    , m_values(new ValueMap(this))
    , m_page(args.value(0).toString())
{
    connect(this, &KAbstractConfigModule::activationRequested, this, [this](const QVariantList &args) {
        m_page = args.value(0).toString();
        Q_EMIT pageChanged();
    });
    setButtons(Help | Default | Apply);
    for (const Schiefer::Option &o : Schiefer::options()) {
        if (!o.noDefault) {
            m_defaults.insert(keyOf(o.id), o.defaultValue);
        }
        if (o.isNumber()) {
            m_ranges.insert(keyOf(o.id), QVariantMap{{QStringLiteral("min"), o.min}, {QStringLiteral("max"), o.max}});
        }
    }
    connect(m_values, &QQmlPropertyMap::valueChanged, this, &SchieferKcm::updateState);
}

void SchieferKcm::load()
{
    m_plasmaRunning = Schiefer::plasmaRunning();
    m_saved.clear();
    m_unavailable.clear();
    for (const Schiefer::Option &o : Schiefer::options()) {
        QVariant v;
        try {
            v = o.read();
        } catch (const Schiefer::Error &) {
        }
        if (!v.isValid() && o.noTarget) {
            m_unavailable << keyOf(o.id);
        }
        if (o.needsPlasma && !m_plasmaRunning) {
            m_unavailable << keyOf(o.id);
        }
        m_saved.insert(keyOf(o.id), v);
    }

    m_palettes.clear();
    QString current;
    const QString scheme = Schiefer::currentScheme();
    for (const Schiefer::Palette &p : Schiefer::palettes()) {
        m_palettes << paletteMap(p);
        if (p.scheme == scheme) {
            current = p.id;
        }
    }
    m_saved.insert(QStringLiteral("palette"), current);

    m_systemPalettes.clear();
    for (const Schiefer::Palette &p : Schiefer::palettes(true)) {
        m_systemPalettes << paletteMap(p);
    }
    m_saved.insert(QStringLiteral("systemPalette"), Schiefer::systemPaletteRead());
    m_saved.insert(QStringLiteral("systemBackdrop"), Schiefer::systemBackdropRead());

    for (auto it = m_saved.cbegin(); it != m_saved.cend(); ++it) {
        m_values->insert(it.key(), it.value());
    }
    Q_EMIT stateChanged();
    updateState();
}

void SchieferKcm::updateState()
{
    bool changed = false;
    for (auto it = m_saved.cbegin(); it != m_saved.cend(); ++it) {
        changed = changed || m_values->value(it.key()) != it.value();
    }
    setNeedsSave(changed);

    bool isDefault = true;
    for (auto it = m_defaults.cbegin(); it != m_defaults.cend(); ++it) {
        if (!m_unavailable.contains(it.key())) {
            isDefault = isDefault && m_values->value(it.key()) == it.value();
        }
    }
    setRepresentsDefaults(isDefault);

    const bool system = m_values->value(QStringLiteral("systemPalette")) != m_saved.value(QStringLiteral("systemPalette"))
        || m_values->value(QStringLiteral("systemBackdrop")) != m_saved.value(QStringLiteral("systemBackdrop"));
    setAuthActionName(system ? AUTH_ACTION : QString());
}

void SchieferKcm::defaults()
{
    for (auto it = m_defaults.cbegin(); it != m_defaults.cend(); ++it) {
        if (!m_unavailable.contains(it.key())) {
            m_values->insert(it.key(), it.value());
        }
    }
    updateState();
}

void SchieferKcm::setBusy(bool busy)
{
    if (m_busy != busy) {
        m_busy = busy;
        Q_EMIT busyChanged();
    }
}

void SchieferKcm::dismissMessages()
{
    m_notes.clear();
    m_errors.clear();
    Q_EMIT messagesChanged();
}

void SchieferKcm::save()
{
    if (m_busy) {
        return;
    }
    setNeedsSave(false);
    dismissMessages();
    setBusy(true);
    m_pendingNotes.clear();
    m_pendingErrors.clear();

    auto *changes = new Schiefer::Changes;
    // The palette goes first: turning on the pattern backdrop copies the desktop colors of the current scheme.
    const QString palette = m_values->value(QStringLiteral("palette")).toString();
    if (palette != m_saved.value(QStringLiteral("palette")).toString()) {
        for (const Schiefer::Palette &p : Schiefer::palettes()) {
            if (p.id == palette) {
                try {
                    Schiefer::applyPalette(*changes, p);
                } catch (const Schiefer::Error &e) {
                    changes->errors << e.message;
                }
            }
        }
    }
    for (const Schiefer::Option &o : Schiefer::options()) {
        const QString key = keyOf(o.id);
        const QVariant v = m_values->value(key);
        if (!v.isValid() || v == m_saved.value(key)) {
            continue;
        }
        try {
            o.write(*changes, o.isNumber() ? QVariant(v.toInt()) : QVariant(v.toBool()));
        } catch (const Schiefer::Error &e) {
            changes->errors << e.message;
        }
    }
    // System Settings may delete the module while the steps wait for GTK and the launcher
    QPointer<SchieferKcm> self(this);
    Schiefer::finish(changes, [this, self, changes]() {
        if (!self) {
            delete changes;
            return;
        }
        m_pendingNotes << changes->notes;
        m_pendingErrors << changes->errors;
        delete changes;
        applySystem();
    });
}

void SchieferKcm::applySystem()
{
    const QString palette = m_values->value(QStringLiteral("systemPalette")).toString();
    const QString backdrop = m_values->value(QStringLiteral("systemBackdrop")).toString();
    QVariantMap args;
    if (palette != m_saved.value(QStringLiteral("systemPalette")).toString()) {
        args.insert(QStringLiteral("palette"), palette);
    }
    if (backdrop != m_saved.value(QStringLiteral("systemBackdrop")).toString()) {
        args.insert(QStringLiteral("backdrop"), backdrop);
    }
    if (args.isEmpty()) {
        done();
        return;
    }
    KAuth::Action action(AUTH_ACTION);
    action.setHelperId(QStringLiteral("org.kde.schiefer.system"));
    action.setArguments(args);
    // the polkit prompt may stay open longer than the D-Bus default of 25 s
    action.setTimeout(10 * 60 * 1000);
    // synchronous, so the change is not lost when the dialog closes right after save()
    KAuth::ExecuteJob *job = action.execute();
    QPointer<SchieferKcm> self(this);
    // exec() also returns true when the application quits before the job ends
    bool finished = false;
    connect(job, &KJob::result, job, [&finished]() {
        finished = true;
    });
    const bool ok = job->exec() && finished;
    if (!self) {
        return;
    }
    if (!ok) {
        m_pendingErrors << (job->errorString().isEmpty() ? i18n("The login screen settings were not changed.") : job->errorString());
    } else {
        m_pendingNotes << job->data().value(QStringLiteral("notes")).toStringList();
    }
    done();
}

void SchieferKcm::done()
{
    load();
    m_notes = m_pendingNotes;
    m_errors = m_pendingErrors;
    m_notes.removeDuplicates();
    m_errors.removeDuplicates();
    Q_EMIT messagesChanged();
    setBusy(false);
}

#include "kcm_schiefer.moc"
