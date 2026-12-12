#!/bin/bash
# Keyboard tests of the lock screen (greeter/test/tst_lock.qml) offscreen, without kscreenlocker.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
cp "$ROOT/greeter/lockscreen/SchieferLock.qml" "$ROOT/greeter/lockscreen/PasswordSync.qml" "$ROOT/greeter/test/tst_lock.qml" "$T/"
cp -rL "$ROOT/greeter/kit" "$T/kit"
printf 'singleton PasswordSync 1.0 PasswordSync.qml\n' > "$T/qmldir"
RUNNER="$(command -v qmltestrunner6 || command -v qmltestrunner || echo /usr/lib64/qt6/bin/qmltestrunner)"
XDG_CONFIG_HOME="$T/xdg/config" XDG_STATE_HOME="$T/xdg/state" XDG_DATA_HOME="$T/xdg/data" XDG_CACHE_HOME="$T/xdg/cache" \
    QT_QPA_PLATFORM=offscreen "$RUNNER" -input "$T/tst_lock.qml"
