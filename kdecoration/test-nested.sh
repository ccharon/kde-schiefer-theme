#!/bin/bash
# Starts a nested KWin window with the Schiefer decoration.
# Installs nothing; your configuration stays untouched (separate test config directory).
#   ./test-nested.sh            -> opens KWrite and Konsole in the test window
#   ./test-nested.sh dolphin    -> other applications
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CFG="$(mktemp -d)"
trap 'rm -rf "$CFG"' EXIT
cp "${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals" "$CFG/kdeglobals" 2>/dev/null || true
# merge the Schiefer color scheme (all groups from the .colors file)
python3 -I - "$HERE/../colors/Schiefer.colors" "$CFG/kdeglobals" <<'PY'
import configparser, sys
src = configparser.ConfigParser(interpolation=None, strict=False); src.optionxform = str
with open(sys.argv[1], encoding="utf-8") as f: src.read_file(f)
dst = configparser.ConfigParser(interpolation=None, strict=False); dst.optionxform = str
dst.read(sys.argv[2])
for sec in src.sections():
    if sec == "General": continue
    if not dst.has_section(sec): dst.add_section(sec)
    for k, v in src.items(sec): dst.set(sec, k, v)
if not dst.has_section("General"): dst.add_section("General")
dst.set("General", "ColorScheme", "Schiefer")
with open(sys.argv[2], "w") as f: dst.write(f, space_around_delimiters=False)
PY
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
