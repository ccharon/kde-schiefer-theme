#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Keyboard tests of the shared dock parts (dock/common) offscreen, with a stand-in for the color scheme.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
RUNNER="$(PATH="$PATH:/usr/lib64/qt6/bin:/usr/lib/qt6/bin" command -v qmltestrunner6 qmltestrunner | head -n 1)" || true
[ -n "$RUNNER" ] || { echo "qmltestrunner not found" >&2; exit 1; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
cp "$HERE"/common/*.qml "$HERE"/test/*.qml "$T/"
{
    echo "singleton Scheme 1.0 Scheme.qml"
    for f in "$HERE"/common/*.qml; do n="$(basename "$f" .qml)"; echo "$n 1.0 $n.qml"; done
} > "$T/qmldir"
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$RUNNER" -input "$T/tst_keys.qml"
