#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Captures the splash screen or the logout dialog in isolation (own KWin session):
#   greeter/test-lnf.sh splash out.png        ksplashqml --test (stages advance by themselves in test mode)
#   greeter/test-lnf.sh logout out.png        ksmserver-logout-greeter --windowed
#   SCHIEFER_TEST_HOST=name SCHIEFER_TEST_USER=name   shown instead of the real host and user (for previews)
# The global theme package is copied with symlinks resolved (KPackage rejects symlinks leaving the package).
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WAS="$1"; OUT="$(realpath -m "$2")"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/plasma/look-and-feel"
cp -rL "$ROOT/lookandfeel/schiefer.desktop" "$T/plasma/look-and-feel/"
C="$T/plasma/look-and-feel/schiefer.desktop/contents"
# values go in as JSON strings, so quotes in them stay text
SCHIEFER_TEST_HOST="${SCHIEFER_TEST_HOST:-}" SCHIEFER_TEST_USER="${SCHIEFER_TEST_USER:-}" python3 -I - "$C/splash/Splash.qml" "$C/logout/Logout.qml" <<'PY'
import json, os, sys
host, user = os.environ["SCHIEFER_TEST_HOST"], os.environ["SCHIEFER_TEST_USER"]
found = {"host": 0, "user": 0}
for path in sys.argv[1:]:
    with open(path, encoding="utf-8") as f:
        text = f.read()
    if host:
        found["host"] += text.count("kuser.host")
        text = text.replace("kuser.host", json.dumps(host))
    if user:
        found["user"] += text.count("kuser.loginName")
        text = text.replace("kuser.fullName || kuser.loginName", json.dumps(user)).replace("kuser.loginName", json.dumps(user))
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
# the real name would show if the QML stopped reading kuser this way
for key, wanted in (("host", host), ("user", user)):
    if wanted and not found[key]:
        sys.exit(f"SCHIEFER_TEST_{key.upper()}: nothing to replace in the QML")
PY
case "$WAS" in
    splash) CMD="ksplashqml --test --window schiefer.desktop" ;;
    logout) G=$(ls /usr/libexec/ksmserver-logout-greeter /usr/lib/*/libexec/ksmserver-logout-greeter 2>/dev/null | head -1)
            [ -n "$G" ] || { echo "ksmserver-logout-greeter not found" >&2; exit 1; }
            CMD="$G --windowed --lookandfeel schiefer.desktop" ;;
    *) echo "splash|logout" >&2; exit 1 ;;
esac
BR_LOG="$T/log" BR_DATA_DIRS="$T" "$ROOT/tools/screenshot.sh" "$OUT" "$CMD"
grep -E "qml|QML|Warning|Blocked|TypeError" "$T/log" >&2 && exit 1 || true
