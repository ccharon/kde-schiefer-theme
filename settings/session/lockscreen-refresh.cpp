// SPDX-License-Identifier: GPL-2.0-or-later
// Run at login before plasmashell starts: rebuilds the user's copy of the Plasma shell with the Schiefer
// lock screen when Plasma or Schiefer were updated. Silent; does nothing without such a copy.
#include "schiefersettings.h"

#include <QCoreApplication>

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    if (Schiefer::lockRead() != QVariant(true)) {
        return 0;
    }
    try {
        Schiefer::lockBuild(true);
    } catch (const Schiefer::Error &) {
        return 1;
    }
    return 0;
}
