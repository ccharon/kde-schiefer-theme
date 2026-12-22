#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Starts a nested KWin window with the Schiefer decoration.
# Installs nothing; your configuration stays untouched (separate test config directory).
#   ./test-nested.sh            -> opens KWrite and Konsole in the test window
#   ./test-nested.sh dolphin    -> other applications
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CFG="$(mktemp -d)"
trap 'rm -rf "$CFG"' EXIT
cp "${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals" "$CFG/kdeglobals" 2>/dev/null || true
python3 -I "$HERE/../tools/merge-scheme.py" "$HERE/../colors/Schiefer.colors" "$CFG/kdeglobals"
cat > "$CFG/kwinrc" <<CFG
[org.kde.kdecoration2]
library=schiefer
theme=
ButtonsOnLeft=M
ButtonsOnRight=IAX
CFG
export QT_PLUGIN_PATH="$HERE/build/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
export XDG_CONFIG_HOME="$CFG" XDG_STATE_HOME="$CFG/state" XDG_DATA_HOME="$CFG/data" XDG_CACHE_HOME="$CFG/cache"
APPS=("$@"); [ ${#APPS[@]} -eq 0 ] && APPS=(kwrite konsole)
kwin_wayland --width 1200 --height 800 --no-lockscreen --exit-with-session "${APPS[0]}" "${APPS[@]:1}"
