#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Captures the boot screen in isolation: Plymouth with its x11 renderer in its own KWin session,
# as namespace root (bwrap) with a private /dev, /run and network, so neither the real Plymouth,
# the graphics card nor the consoles are touched.
#   PLY_PREFIX=<plymouth 22 build with --enable-tracing> plymouth/test-plymouth.sh out.png [scene]
#   scenes: boot (default: units of this machine), password (ZFS passphrase prompt),
#           password-retry (the same prompt after a rejected key),
#           password-enter (OK button pressed, as right after Enter), shutdown
#   BR_WIDTH/BR_HEIGHT: screen size (default 1600x1000), BR_MM: its height in mm (default 0: scale by pixels)
#   PALETTE: palette of the images (default: schiefer)
#   PROMPT: password prompt (default: a ZFS one)
# The distribution build of Plymouth works too but logs nothing; PLY_PREFIX=/usr for that.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$(realpath -m "$1")"; SCENE="${2:-boot}"
case "$SCENE" in boot|password|password-retry|password-enter|shutdown) ;; *) echo "$0: unknown scene $SCENE" >&2; exit 2 ;; esac
P="${PLY_PREFIX:?set PLY_PREFIX to a Plymouth 22 installation prefix}"
T="$(mktemp -d)"; trap '[ -n "${KEEP:-}" ] && echo "$T" >&2 || rm -rf "$T"' EXIT
TH="$T/themes/schiefer"; mkdir -p "$TH"
"$HERE/schiefer-plymouth-info" --template "$HERE/schiefer/schiefer.script.in" --out "$TH/schiefer.script" \
    --screen-mm "${BR_MM:-0}" --palettes "$HERE/palettes" --palette "${PALETTE:-schiefer}"
PROMPT="${PROMPT:-Enter passphrase for 'coyote':}"
# the prompt goes into a sed replacement, a script string and a heredoc
case "$PROMPT" in *[\|\&\"\$\`\\]*) echo "$0: PROMPT must not contain | & \" \$ \` or \\" >&2; exit 2 ;; esac
# no one types in the test, so the script starts as if this prompt had already been answered once
if [ "$SCENE" = password-retry ]; then
    sed -i 's|^PwDone\[""\] = 0;.*|&\nPwDone["'"$PROMPT"'"] = 1;|' "$TH/schiefer.script"
    grep -qF "PwDone[\"$PROMPT\"] = 1;" "$TH/schiefer.script" || { echo "$0: PwDone line not found in the script" >&2; exit 1; }
fi
# Enter cannot be typed here; the scene shows the pressed button with a few bullets and keeps it
if [ "$SCENE" = password-enter ]; then
    sed -i 's|^    ShowEntry("", l_bullets);|    ShowEntry("", 7); PressButton(); PressFrames = 100000;|' "$TH/schiefer.script"
    grep -qF 'PressFrames = 100000;' "$TH/schiefer.script" || { echo "$0: ShowEntry line not found in the script" >&2; exit 1; }
fi
sed -e "s|^ImageDir=.*|ImageDir=$TH/images|" -e "s|^ScriptFile=.*|ScriptFile=$TH/schiefer.script|" \
    "$HERE/schiefer/schiefer.plymouth" > "$TH/schiefer.plymouth"
MODE=boot; [ "$SCENE" = shutdown ] && MODE=shutdown
# active units of this machine, sorted by name, as the status feed
systemctl list-units --type=service,mount,target --state=active --no-legend --plain 2>/dev/null \
    | awk '{print $1}' | head -n 80 > "$T/units"
cat > "$T/feed.sh" <<FEED
C="$P/bin/plymouth"
n=0
while read -r u; do
    "\$C" update --status="\$u"; sleep 0.04; n=\$((n + 1))
    case "$SCENE" in password*) [ \$n = 14 ] && { "\$C" ask-for-password --prompt="$PROMPT" --command=true & sleep 1.5; break; };; esac
    [ \$n = 20 ] && [ "$SCENE" = boot ] && "\$C" update-root-fs --new-root-dir=/sysroot
done < "$T/units"
FEED
cat > "$T/inner.sh" <<INNER
#!/bin/bash
bwrap --unshare-user --uid 0 --gid 0 --dev-bind / / --dev /dev --proc /proc --tmpfs /run --bind /run/user /run/user \
  --bind "$T/themes" "$P/share/plymouth/themes" --unshare-net --unshare-pid --die-with-parent \
  bash -c '
    "$P/sbin/plymouthd" --no-daemon --mode=$MODE --no-boot-log --ignore-serial-consoles \
        --kernel-command-line="rhgb splash plymouth.debug=stream:$T/ply.log plymouth.ignore-udev plymouth.splash=schiefer" 2>"$T/ply.err" &
    D=\$!
    sleep 1.5
    "$P/bin/plymouth" show-splash; sleep 0.5
    . "$T/feed.sh"
    sleep 1; touch "$T/ready"; sleep 3
    "$P/bin/plymouth" quit; wait \$D
  ' &
B=\$!
for i in \$(seq 240); do [ -e "$T/ready" ] && break; sleep 0.25; done
spectacle -b -n -f -o "$OUT" >/dev/null 2>&1
wait \$B
INNER
chmod +x "$T/inner.sh"
# KWin, spectacle and kglobalaccel write state and caches; keep them out of the real home (kwinoutputconfig.json)
mkdir -p "$T/config" "$T/state" "$T/data" "$T/cache"
export XDG_CONFIG_HOME="$T/config" XDG_STATE_HOME="$T/state" XDG_DATA_HOME="$T/data" XDG_CACHE_HOME="$T/cache"
# services the test bus starts (portal, ksecretd) outlive dbus-run-session; stop them after KWin,
# but only on the private bus, never on the bus of the calling session
cat > "$T/session.sh" <<SESSION
#!/bin/bash
kwin_wayland --virtual --width "${BR_WIDTH:-1600}" --height "${BR_HEIGHT:-1000}" \\
    --socket "plyshot-$$" --xwayland --no-lockscreen --exit-with-session "$T/inner.sh"
[ "\$DBUS_SESSION_BUS_ADDRESS" = "${DBUS_SESSION_BUS_ADDRESS:-none}" ] && exit
for p in \$(pgrep -u "\$(id -u)"); do
    [ "\$p" = "\$\$" ] && continue
    tr '\\0' '\\n' < /proc/\$p/environ 2>/dev/null | grep -qxF "DBUS_SESSION_BUS_ADDRESS=\$DBUS_SESSION_BUS_ADDRESS" && kill "\$p" 2>/dev/null
done
sleep 1
SESSION
chmod +x "$T/session.sh"
timeout 120 dbus-run-session -- "$T/session.sh" >/dev/null 2>&1 || true
grep -E "script|error|Error" "$T/ply.log" 2>/dev/null | grep -v "^.*trying to load group" | tail -n 5 >&2 || true
[ -s "$OUT" ] && echo "$OUT"
