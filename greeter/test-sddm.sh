#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Offscreen image of the SDDM theme (no window): greeter/test-sddm.sh out.png [WIDTH HEIGHT]
#   SCHIEFER_TEST_STAGE=empty|user|pass|busy  SCHIEFER_TEST_MENU=1  SCHIEFER_TEST_MSG=1  SCHIEFER_TEST_HOST=name
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$(realpath -m "$1")"; W="${2:-1600}"; H="${3:-1000}"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
cp -rL "$HERE/sddm/schiefer/." "$T/"
# as a JS string literal, whatever the name contains
TEST_USER="$(python3 -I -c 'import json, sys; print(json.dumps(sys.argv[1]))' "${SCHIEFER_TEST_USER:-$(id -un)}")"
cat > "$T/t.qml" <<QML
import QtQuick
Item { id: r; width: $W; height: $H
  Loader { id: l; width: $W; height: $H; source: "Main.qml" }
  Timer { interval: 1500; running: true; onTriggered: {
      const m = l.item; const st = "${SCHIEFER_TEST_STAGE:-}";
      if (st === "empty") m.askName("");
      else if (st) m.askName($TEST_USER);
      if (st === "pass" || st === "busy") { m.proceed(); }
      if (st === "busy") m.stage = "busy";
      if ("${SCHIEFER_TEST_MSG:-}") m.message = "Login incorrect. Please try again.";
      if ("${SCHIEFER_TEST_MENU:-}") m.openOptions();
  } }
  Timer { interval: 2500; running: true; onTriggered: {
      if (l.status !== Loader.Ready) console.error("Main.qml did not load");
      l.grabToImage(res => { if (res.saveToFile("$OUT.part.png")) console.log("schiefer-test: saved"); });
  } } }
QML
sed -i 's/MainScript=Main.qml/MainScript=t.qml/' "$T/metadata.desktop"
[ -n "${SCHIEFER_TEST_HOST:-}" ] && printf '[General]\nhostName=%s\n' "$SCHIEFER_TEST_HOST" > "$T/theme.conf.user"
rm -f "$OUT" "$OUT.part.png"
# the greeter has no quit in test mode: stop it once saveToFile has returned
XDG_CONFIG_HOME="$T/xdg/config" XDG_STATE_HOME="$T/xdg/state" XDG_DATA_HOME="$T/xdg/data" XDG_CACHE_HOME="$T/xdg/cache" \
    QT_QPA_PLATFORM=offscreen sddm-greeter-qt6 --test-mode --theme "$T" >"$T/log" 2>&1 &
PID=$!
for _ in $(seq 150); do
    grep -q "schiefer-test: saved" "$T/log" && break
    kill -0 "$PID" 2>/dev/null || break
    sleep 0.1
done
kill "$PID" 2>/dev/null || true
wait "$PID" 2>/dev/null || true
grep -q "schiefer-test: saved" "$T/log" && mv "$OUT.part.png" "$OUT"
rm -f "$OUT.part.png"
grep -vE "Socket error|^Reading|portal|High-DPI|Loading|Adding view|schiefer-test: saved|Signal received: SIGTERM" "$T/log" || true
[ -s "$OUT" ] || { echo "no image written" >&2; exit 1; }
