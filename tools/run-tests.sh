#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Builds what the tests need outside the source tree and runs all of them. Needs no session and changes no settings.
#   tools/run-tests.sh [BUILD_DIR]      (default: a temporary directory; a kept one makes the next run faster)
# Exit code 1 if a test failed; the log of a failed test is printed.
set -uo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
if [ $# -gt 0 ]; then
    B="$(realpath -m "$1")"; mkdir -p "$B" || exit 1
else
    B="$(mktemp -d)"; trap 'rm -rf "$B"' EXIT
fi

build() { # source directory, name, cmake arguments
    cmake -S "$ROOT/$1" -B "$B/$2" -G Ninja "${@:3}" && cmake --build "$B/$2"
}
decoration() {
    build kdecoration decoration && build kdecoration/test decotest \
        && SCHIEFER_DECO_PLUGIN="$B/decoration/bin/schiefer.so" QT_QPA_PLATFORM=offscreen "$B/decotest/decotest"
}
settings() {
    local sys="$B/system"
    mkdir -p "$sys/etc/schiefer" "$sys/usr/share/color-schemes" && echo jade > "$sys/etc/schiefer/palette" \
        && cp "$ROOT"/colors/*.colors "$sys/usr/share/color-schemes/" || return 1
    build settings settings -DSCHIEFER_ROOT="$sys" && build settings/test settings-test \
        && SCHIEFER_KCM="$B/settings/bin/plasma/kcms/systemsettings/kcm_schiefer.so" \
            ctest --test-dir "$B/settings-test" --output-on-failure
}
colors() { python3 "$ROOT/common/test_colors.py"; }
greeter() { "$ROOT/greeter/test-keys.sh"; }
dock() { "$ROOT/dock/test-keys.sh"; }

declare -A pid
for t in colors greeter dock decoration settings; do
    "$t" > "$B/$t.log" 2>&1 &
    pid[$t]=$!
done
rc=0
for t in "${!pid[@]}"; do
    if wait "${pid[$t]}"; then
        echo "ok    $t"
    else
        rc=1
        echo "FAIL  $t"
        tail -n 60 "$B/$t.log" | sed 's/^/      /'
    fi
done
exit $rc
