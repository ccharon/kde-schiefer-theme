#!/bin/bash
# Renders the test gallery offscreen with the Schiefer style and color scheme.
#   ./render.sh out.png [style] [gallery arguments ...]   (style: Schiefer (default) or Breeze for comparison)
#   SCHIEFERRC=file ./render.sh ...  -> use this schieferrc (to test options); defaults apply otherwise
#   BUILD=dir ./render.sh ...        -> another build directory (default kstyle/build)
#   gallery arguments: see the head of test/gallery.cpp (--extras, --rtl, --menu view, --busy out2.png ...)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$(realpath -m "${1:-$HERE/gallery.png}")"; shift || true
STYLE=Schiefer
if [ $# -gt 0 ] && [ "${1#--}" = "$1" ]; then STYLE="$1"; shift; fi
BUILD="$(realpath -m "${BUILD:-$HERE/build}")"
PLUGIN="$BUILD/plugins/styles/schiefer6.so"
[ -e "$PLUGIN" ] || { echo "$PLUGIN missing: build kstyle first (cmake --build kstyle/build)" >&2; exit 1; }
CFG=$(mktemp -d)
trap 'rm -rf "$CFG"' EXIT
cp "${XDG_CONFIG_HOME:-$HOME/.config}/kdeglobals" "$CFG/kdeglobals" 2>/dev/null
if [ -n "${SCHIEFERRC:-}" ]; then
    cp "$SCHIEFERRC" "$CFG/schieferrc" || { echo "cannot read SCHIEFERRC=$SCHIEFERRC" >&2; exit 1; }
fi
python3 -I - "${COLORS:-$HERE/../colors/Schiefer.colors}" "$CFG/kdeglobals" <<'PY' || { echo "cannot merge the color scheme" >&2; exit 1; }
import configparser, sys
s=configparser.ConfigParser(interpolation=None,strict=False); s.optionxform=str
with open(sys.argv[1], encoding="utf-8") as f: s.read_file(f)
d=configparser.ConfigParser(interpolation=None,strict=False); d.optionxform=str; d.read(sys.argv[2])
for sec in s.sections():
    if sec=="General": continue
    if not d.has_section(sec): d.add_section(sec)
    for k,v in s.items(sec): d.set(sec,k,v)
if not d.has_section("KDE"): d.add_section("KDE")
d.set("KDE","widgetStyle","Schiefer")
with open(sys.argv[2],"w") as f: d.write(f,space_around_delimiters=False)
PY
rm -f "$OUT"
XDG_CONFIG_HOME="$CFG" QT_PLUGIN_PATH="$BUILD/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}" \
QT_QPA_PLATFORM=offscreen QT_QPA_PLATFORMTHEME=kde \
"$BUILD/bin/retrogallery" -style "$STYLE" --grab "$OUT" "$@" >"$CFG/log" 2>&1
grep -v "^qt.qpa\|propagateSizeHints" "$CFG/log" | head -5
[ -s "$OUT" ] || { echo "no image produced" >&2; exit 1; }
echo "$OUT"
