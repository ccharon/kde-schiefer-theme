#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Captures the lock screen in isolation (own KWin session, kscreenlocker_greet --testing):
#   greeter/test-lock.sh out.png [dialog]     "dialog" shows the password panel right away
# Builds the shell copy with settings/build/bin/schiefer-lockscreen-refresh in a test directory; the real
# session stays untouched.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(realpath -m "$1")"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
cp -rL "$ROOT/greeter/lockscreen" "$T/lock"
[ "${2:-}" = dialog ] && sed -i 's/SchieferLock { anchors.fill: parent }/SchieferLock { anchors.fill: parent; testShowDialog: true }/' "$T/lock/LockScreen.qml"
# Gentoo installs helpers to /usr/libexec, Debian to /usr/lib/<triplet>/libexec.
GREET=""
for c in /usr/libexec/kscreenlocker_greet /usr/lib/*/libexec/kscreenlocker_greet; do
    [ -x "$c" ] && { GREET="$c"; break; }
done
[ -n "$GREET" ] || { echo "kscreenlocker_greet not found" >&2; exit 1; }
REFRESH="$ROOT/settings/build/bin/schiefer-lockscreen-refresh"
[ -x "$REFRESH" ] || { echo "build settings/ first (cmake -S settings -B settings/build -G Ninja)" >&2; exit 1; }
# an empty copy with the marker counts as stale, so the refresh builds it
mkdir -p "$T/data/plasma/shells/org.kde.plasma.desktop"
touch "$T/data/plasma/shells/org.kde.plasma.desktop/.schiefer-lockscreen"
XDG_DATA_HOME="$T/data" SCHIEFER_LOCKSCREEN_DIR="$T/lock" XDG_DATA_DIRS=/usr/share "$REFRESH"
BR_LOG="$T/log" BR_DATA_DIRS="$T/data" "$ROOT/tools/screenshot.sh" "$OUT" "$GREET --testing"
grep -E "qml|QML|Warning|Blocked|TypeError" "$T/log" >&2 && exit 1 || true
