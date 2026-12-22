#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Keyboard tests of the lock screen and the SDDM theme (greeter/test/) offscreen, with mock objects.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
cp "$HERE/lockscreen/SchieferLock.qml" "$HERE/lockscreen/PasswordSync.qml" "$HERE"/test/tst_*.qml "$T/"
cp -rL "$HERE/kit" "$T/kit"
cp -rL "$HERE/sddm/schiefer" "$T/sddm"
printf 'singleton PasswordSync 1.0 PasswordSync.qml\n' > "$T/qmldir"
RUNNER="$(PATH="$PATH:/usr/lib64/qt6/bin:/usr/lib/qt6/bin" command -v qmltestrunner6 qmltestrunner | head -n 1)" || true
[ -n "$RUNNER" ] || { echo "qmltestrunner not found" >&2; exit 1; }
export XDG_CONFIG_HOME="$T/xdg/config" XDG_STATE_HOME="$T/xdg/state" XDG_DATA_HOME="$T/xdg/data" XDG_CACHE_HOME="$T/xdg/cache"
export QT_QPA_PLATFORM=offscreen
for test in "$T"/tst_*.qml; do
    "$RUNNER" -input "$test"
done
