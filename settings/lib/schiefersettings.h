// SPDX-License-Identifier: GPL-2.0-or-later
// Schiefer options, palettes and system settings, shared by the KCM, the kded module and the helpers.
#pragma once

#include <QColor>
#include <QList>
#include <QSet>
#include <QString>
#include <QStringList>
#include <QVariant>

#include <functional>

namespace Schiefer
{

struct Error {
    QString message;
};

QString configHome();
QString dataHome();
QStringList dataDirs();

enum class Reload { Style, KWin, Plasma, Gtk };

// Collects what one apply run needs afterwards: notes for the user, reloads, and steps that must wait.
struct Changes {
    QStringList notes;
    QStringList errors;
    QSet<Reload> reloads;
    // Run about a second after the main steps, before the reloads.
    QList<std::function<void(Changes &)>> later;
};

// Runs `later`, then the reloads. Blocks with nested event loops.
void finish(Changes &changes);

// ---------------------------------------------------------------- KConfig and Plasma

QString readEntry(const QString &file, const QStringList &groups, const QString &key, const QString &fallback = {});
// An invalid value deletes the key.
void writeEntry(const QString &file, const QStringList &groups, const QString &key, const QVariant &value, bool notify);

bool plasmaRunning();
// For reads while the settings page loads: a hung plasmashell holds it up only once for this long.
constexpr int ReadTimeout = 3000;
QString plasmaJs(const QString &script, int timeoutMs = 30000);

// ---------------------------------------------------------------- Options

struct Option {
    QString id;
    QVariant defaultValue; // bool, or int for a number option
    int min = 0;
    int max = 0;
    bool needsPlasma = false;
    // An unknown state means there is nothing to switch (for example no launcher in the panels).
    bool noTarget = false;
    // "Defaults" leaves it unchanged.
    bool noDefault = false;
    // Invalid QVariant: mixed or unreadable.
    std::function<QVariant()> read;
    std::function<void(Changes &, const QVariant &)> write;

    bool isNumber() const
    {
        return defaultValue.typeId() == QMetaType::Int;
    }
};

const QList<Option> &options();
const Option *option(const QString &id);

// ---------------------------------------------------------------- Palettes

struct Palette {
    QString id; // "schiefer", "jade", ...
    QString scheme; // "SchieferJade"
    QString path;
    QString name; // localized display name
    QList<QColor> desktopColors;
    QColor window;
    QColor windowText;
    QColor selection;
    QColor frontPanel;
};

// system=true leaves out the user's data directory.
QList<Palette> palettes(bool system = false);
QString currentScheme();
void applyPalette(Changes &changes, const Palette &palette);

// ---------------------------------------------------------------- System palette (root)

QString systemPaletteRead();
// "1".."8" or "#rrggbb"
QString systemBackdropRead();
// Throws Error for anything else than 1-8 or #rrggbb.
QString backdropChoice(const QString &value);
// Writes /etc/schiefer/{palette,backdrop} and the SDDM theme override. Empty values stay unchanged.
void systemApply(const QString &palette, const QString &backdrop, QStringList &notes);

// ---------------------------------------------------------------- GTK colors and lock screen

// Adds (on) or removes (off) the exact Motif colors in both colors.css files; writes only on a change.
// Returns the number of files that have the block; write errors go to errors.
int gtkColorsWrite(bool on, QStringList *errors = nullptr);
bool gtkColorsEnabled();
// Rebuilds the user's GTK theme overlay when the installed theme has changed; without an overlay nothing.
void gtkRefresh();
QStringList gtkColorsFiles();

// ---------------------------------------------------------------- Firefox and Thunderbird

// "firefox" or "thunderbird": the profile directories from profiles.ini
QStringList mozillaProfiles(const QString &app);
// Refreshes the CSS, colors and preferences in every profile of the applications turned on, and resets the
// preferences of profiles turned off while they ran. Writes only what changed. Returns the names of
// running applications whose files changed: they show the change after a restart.
QStringList mozillaSync(QStringList *errors);

// true: Schiefer copy present, false: none, invalid: a copy that does not belong to Schiefer.
QVariant lockRead();
void lockBuild(bool onlyIfStale);

}
