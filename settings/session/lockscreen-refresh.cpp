// SPDX-License-Identifier: GPL-2.0-or-later
// Run at login before plasmashell starts: rebuilds the user's copy of the Plasma shell with the Schiefer
// lock screen when Plasma or Schiefer were updated. Does nothing without such a copy.
#include "schiefersettings.h"

#include <QCoreApplication>

#include <cstdio>
#include <exception>

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    if (Schiefer::lockRead() != QVariant(true)) {
        return 0;
    }
    try {
        Schiefer::lockBuild(true);
    } catch (const Schiefer::Error &e) {
        fprintf(stderr, "schiefer-lockscreen-refresh: %s\n", qPrintable(e.message));
        return 1;
    } catch (const std::exception &e) {
        fprintf(stderr, "schiefer-lockscreen-refresh: %s\n", e.what());
        return 1;
    }
    return 0;
}
