#!/bin/bash
# Isolated screenshot of all Schiefer parts (decoration + Qt style + color scheme) with real applications.
# Runs in a separate KWin session with its own D-Bus; the real session stays untouched.
#   tools/screenshot.sh out.png [application ...]   (default: dolphin kwrite)
#   The application "plasmashell" starts the desktop with the Plasma theme from plasma/schiefer.
#   GTK applications use the theme gtk/Schiefer (BR_GTK_THEME=Breeze for comparison).
#   BR_SHELL_CMD="qdbus6 org.kde.plasmashell /PlasmaShell activateLauncherMenu" runs a command afterwards.
#   BR_DATA_DIRS=a:b prepends data directories (for example wallpaper/plugin/build/data for the backdrop plugin).
#   BR_COLORS=<file.colors> color scheme (default colors/Schiefer.colors); BR_LOG=<file> collects the applications' output.
#   BR_SCALE=1.5 scales the virtual output (tests fractional scaling; BR_WIDTH/BR_HEIGHT stay logical, the image gets larger).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(realpath -m "${1:-/tmp/schiefer.png}")"; shift || true
APPS=("$@"); [ ${#APPS[@]} -eq 0 ] && APPS=(dolphin kwrite)
if [ -z "${SCHIEFER_INNER:-}" ]; then
    # containers often have no login session and therefore no runtime directory
    RTD=""; [ -n "${XDG_RUNTIME_DIR:-}" ] || { RTD=$(mktemp -d); export XDG_RUNTIME_DIR="$RTD"; }
    # background services of the test session would otherwise inherit stdout and keep pipes open
    rm -f "$OUT"
    [ -x "$ROOT/gtk/tools/build/gtkcolors" ] || echo "gtk/tools/build/gtkcolors not built: GTK apps get no KDE colors" >&2
    SCHIEFER_INNER=1 SCHIEFER_OUTER_BUS="${DBUS_SESSION_BUS_ADDRESS:-none}" timeout 150 dbus-run-session -- "$0" "$OUT" "${APPS[@]}" >/dev/null 2>&1 </dev/null
    [ -n "$RTD" ] && rm -rf "$RTD"
    [ -s "$OUT" ] && echo "$OUT" || { echo "no image produced" >&2; exit 1; }
    exit 0
fi
# the inner part changes the bus activation environment, so it runs only on its own private bus
if [ -z "${SCHIEFER_OUTER_BUS:-}" ] || [ "$SCHIEFER_OUTER_BUS" = "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    echo "$0: SCHIEFER_INNER is set outside dbus-run-session" >&2; exit 1
fi
CFG="" DATA="" HOMEDATA="" K=""
PIDS=()
# clean up on interruption too (timeout sends TERM to the whole process group, Ctrl+C INT)
cleanup() {
    trap - EXIT INT TERM
    [ ${#PIDS[@]} -gt 0 ] && kill "${PIDS[@]}" 2>/dev/null
    sleep 1
    [ -n "$K" ] && kill "$K" 2>/dev/null
    sleep 1
    kill -9 ${PIDS[@]+"${PIDS[@]}"} $K 2>/dev/null
    # stop everything attached to the bus of this test session (services started by the bus
    # otherwise outlive dbus-run-session and keep for example the activities database open)
    # only on the private bus of dbus-run-session, never on the bus of the calling session
    [ -n "${SCHIEFER_OUTER_BUS:-}" ] && [ "$DBUS_SESSION_BUS_ADDRESS" != "$SCHIEFER_OUTER_BUS" ] && for p in $(pgrep -u "$(id -u)"); do
        [ "$p" = "$$" ] && continue
        tr '\0' '\n' < /proc/$p/environ 2>/dev/null | grep -qxF "DBUS_SESSION_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS" && kill "$p" 2>/dev/null
    done
    sleep 1
    rm -rf ${CFG:+"$CFG"} ${DATA:+"$DATA"} ${HOMEDATA:+"$HOMEDATA"}
}
trap cleanup EXIT
trap 'exit 130' INT TERM
CFG=$(mktemp -d)
cp ~/.config/kdeglobals "$CFG/kdeglobals" 2>/dev/null
python3 -I - "${BR_COLORS:-$ROOT/colors/Schiefer.colors}" "$CFG/kdeglobals" <<'PY'
import configparser, sys
s=configparser.ConfigParser(interpolation=None,strict=False); s.optionxform=str; s.read(sys.argv[1])
d=configparser.ConfigParser(interpolation=None,strict=False); d.optionxform=str; d.read(sys.argv[2])
for sec in list(d.sections()):
    if sec.startswith("Colors:") and not s.has_section(sec): d.remove_section(sec)
for sec in s.sections():
    if sec=="General": continue
    if not d.has_section(sec): d.add_section(sec)
    for k,v in s.items(sec): d.set(sec,k,v)
# scheme name matching the file (readers of the [Schiefer] group, such as the dock, open color-schemes/<name>.colors)
import os.path
if not d.has_section("General"): d.add_section("General")
d.set("General","ColorScheme",os.path.splitext(os.path.basename(sys.argv[1]))[0])
if not d.has_section("KDE"): d.add_section("KDE")
d.set("KDE","widgetStyle","Schiefer")
with open(sys.argv[2],"w") as f: d.write(f,space_around_delimiters=False)
PY
printf '[org.kde.kdecoration2]\nlibrary=schiefer\ntheme=\nButtonsOnLeft=M\nButtonsOnRight=IAX\n' > "$CFG/kwinrc"
# BR_DESKTOPS=4: number of virtual desktops (two rows)
[ -n "${BR_DESKTOPS:-}" ] && printf '[Desktops]\nNumber=%s\nRows=2\n' "$BR_DESKTOPS" >> "$CFG/kwinrc"
printf '[Theme]\nname=%s\n' "${BR_PLASMA_THEME:-schiefer}" > "$CFG/plasmarc"   # BR_PLASMA_THEME=default: Breeze for comparison
DATA=$(mktemp -d); mkdir -p "$DATA/plasma/desktoptheme"
mkdir -p "$DATA/color-schemes"; ln -s "$(realpath "${BR_COLORS:-$ROOT/colors/Schiefer.colors}")" "$DATA/color-schemes/"
ln -s "$ROOT/plasma/schiefer" "$DATA/plasma/desktoptheme/schiefer"
# separate data and state directories: services of the test session (kactivitymanagerd, ksecretd ...)
# must not open the databases of the real session; ~/.local/share stays readable
HOMEDATA=$(mktemp -d)
export XDG_DATA_DIRS="$DATA:${BR_DATA_DIRS:+$BR_DATA_DIRS:}$HOME/.local/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
export XDG_DATA_HOME="$HOMEDATA/data" XDG_STATE_HOME="$HOMEDATA/state" XDG_CACHE_HOME="$HOMEDATA/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME"
export XDG_CONFIG_HOME="$CFG"
# GTK: colors.css like kde-gtk-config, theme from gtk/Schiefer (comparison: BR_GTK_THEME=Breeze)
mkdir -p "$DATA/themes" "$CFG/gtk-3.0" "$CFG/gtk-4.0"
ln -s "$ROOT/gtk/Schiefer" "$DATA/themes/Schiefer"
ICONS=breeze
for v in gtk-3.0 gtk-4.0; do
    QT_QPA_PLATFORM=offscreen "$ROOT/gtk/tools/build/gtkcolors" > "$CFG/$v/colors.css" 2>/dev/null
    printf "@import 'colors.css';\n" > "$CFG/$v/gtk.css"
    printf '[Settings]\ngtk-font-name=Noto Sans, 10\ngtk-icon-theme-name=%s\n' "$ICONS" > "$CFG/$v/settings.ini"
done
export GTK_THEME="${BR_GTK_THEME:-Schiefer}"
# Services that the test D-Bus starts itself (for example the portal) must read the test configuration.
# Without --systemd this affects only the private bus of this session, not the real session.
export QT_PLUGIN_PATH="$ROOT/kdecoration/build/plugins:$ROOT/kstyle/build/plugins:$ROOT/dock/build/bin${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
export QT_STYLE_OVERRIDE=Schiefer
dbus-update-activation-environment XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME XDG_DATA_DIRS QT_PLUGIN_PATH QT_STYLE_OVERRIDE GTK_THEME
# one socket per run, so parallel test runs do not interfere
SOCK="brshot-$$"
kwin_wayland --virtual --width ${BR_WIDTH:-1280} --height ${BR_HEIGHT:-800} --scale "${BR_SCALE:-1}" --socket "$SOCK" --no-lockscreen >/dev/null 2>&1 &
K=$!
sleep 3
# --scale only enlarges the virtual screen; the output configuration sets the actual scale
[ -n "${BR_SCALE:-}" ] && { WAYLAND_DISPLAY=$SOCK kscreen-doctor "output.Virtual-0.scale.$BR_SCALE" >/dev/null 2>&1; sleep 1; }
LOG="${BR_LOG:-/dev/null}"
for a in "${APPS[@]}"; do WAYLAND_DISPLAY=$SOCK QT_QPA_PLATFORM=wayland $a >>"$LOG" 2>&1 & PIDS+=($!); sleep 3; done
sleep 3
[[ " ${APPS[*]} " == *" plasmashell "* ]] && sleep 6
[ -n "${BR_SHELL_CMD:-}" ] && { WAYLAND_DISPLAY=$SOCK QT_QPA_PLATFORM=wayland bash -c "$BR_SHELL_CMD" >/dev/null 2>&1; sleep 3; }
WAYLAND_DISPLAY=$SOCK QT_QPA_PLATFORM=wayland spectacle -b -n -f -o "$OUT" >/dev/null 2>&1
sleep 1
# cleanup (trap EXIT) takes care of the rest
