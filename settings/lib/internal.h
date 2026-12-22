// SPDX-License-Identifier: GPL-2.0-or-later
// Helpers shared by the source files of the settings library. The root helper links only base.cpp and
// palettes.cpp, so nothing there may need the session (processes, D-Bus, the user's applications).
#pragma once

#include "schiefersettings.h"

namespace SchieferConfig
{
struct BoolEntry;
}

namespace Schiefer
{

// ---------------------------------------------------------------- base.cpp

extern const QStringList SYSTEM_DATA_DIRS;
QString realPath(const QString &p);
// true for dangling symlinks too
bool lexists(const QString &p);
// Raw bytes: files of the user may have any encoding.
QByteArray readBytes(const QString &path, bool *ok = nullptr);
QString readText(const QString &path, bool *ok = nullptr);
// In place; throws Error.
void writeText(const QString &path, const QString &text);
// Atomic, and only on a change. Returns true when the file changed; throws Error.
bool saveBytes(const QString &path, const QByteArray &data);
bool asBool(const QString &v, bool fallback);
// Value of a boolean schieferrc option.
bool enabled(const SchieferConfig::BoolEntry &e);

// ---------------------------------------------------------------- session.cpp

struct Proc {
    bool ok = false;
    QString out;
    QString err;
};
Proc run(const QString &prog, const QStringList &args, int timeout = 30000);
// Waits with a running event loop but without user input, so clicks cannot start other work in between.
void pause(int ms);
QString jsStr(const QString &s);
void dbusCall(const QString &service, const QString &path, const QString &iface, const QString &method);

// ---------------------------------------------------------------- gtk.cpp

// Options of the GTK theme (options.txt) by name; throws Error without the installed theme.
QHash<QString, bool> gtkState();
void gtkSet(Changes &changes, const QString &name, bool on);
void gtkReload(Changes &changes);

// ---------------------------------------------------------------- mozilla.cpp

extern const QStringList MOZ_APPS;
QString mozillaName(const QString &app);
bool mozillaEnabled(const QString &app);
bool mozillaRunning(const QString &profile);
void mozillaWrite(Changes &c, const QString &app, bool on);

// ---------------------------------------------------------------- lockscreen.cpp

void lockRemove(Changes &c);

// ---------------------------------------------------------------- palettes.cpp

QStringList desktopColorsOf(const QString &path);
// "r,g,b" or "#rrggbb"; invalid for anything else
QColor schemeValue(const QString &v);

}
