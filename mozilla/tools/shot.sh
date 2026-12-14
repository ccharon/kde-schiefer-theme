#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Screenshot of Firefox or Thunderbird with the Schiefer CSS, in Xvfb with a throwaway profile.
# Without Xvfb and xdotool: tools/shot-wayland.sh (Wayland, views set up through Marionette).
#
#   tools/shot.sh firefox|thunderbird OUT.png [URL] [PALETTE]
#
# PALETTE: a Schiefer color scheme file (e.g. ../colors/SchieferBasalt.colors), default
#   ../colors/Schiefer.colors. It becomes the kdeglobals of a temporary XDG_CONFIG_HOME.
# Environment:
#   FIREFOX, THUNDERBIRD  program to start (default: firefox-esr or firefox, thunderbird)
#   WAIT                  seconds until the screenshot (default 12)
#   ACTIONS               shell commands run before the screenshot, with DISPLAY set, for example
#                         ACTIONS='xdotool key alt+f; sleep 1' to open a menu
#   PLAIN=1               without the Schiefer CSS (for comparison)
#   KEEP=1                keep the temporary directory and print its path
#   SIZE                  screen size, default 1280x900
set -euo pipefail
HERE="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
app=${1:?firefox|thunderbird}
out=${2:?output png}
url=${3:-}
palette=${4:-$HERE/../colors/Schiefer.colors}
size=${SIZE:-1280x900}

case "$app" in
    firefox) prog=${FIREFOX:-$(command -v firefox-esr || command -v firefox)} ;;
    thunderbird) prog=${THUNDERBIRD:-$(command -v thunderbird)} ;;
    *) echo "unknown app $app" >&2; exit 2 ;;
esac

tmp=$(mktemp -d "${TMPDIR:-/tmp}/schiefer-shot.XXXXXX")
cleanup() {
    [ -n "${xpid:-}" ] && kill "$xpid" 2>/dev/null || true
    [ -n "${apid:-}" ] && kill "$apid" 2>/dev/null || true
    if [ -n "${KEEP:-}" ]; then echo "kept $tmp" >&2; else rm -rf "$tmp"; fi
}
trap cleanup EXIT

mkdir -p "$tmp/config" "$tmp/profile"
cp "$palette" "$tmp/config/kdeglobals"
cat > "$tmp/profile/user.js" <<'EOF'
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.startup.homepage_override.mstone", "ignore");
user_pref("datareporting.policy.dataSubmissionEnabled", false);
user_pref("browser.tabs.warnOnClose", false);
user_pref("security.sandbox.content.level", 0);
user_pref("mail.shell.checkDefaultClient", false);
user_pref("mail.provider.suppress_dialog_on_startup", true);
user_pref("mailnews.start_page.enabled", false);
user_pref("app.donation.eoy.version.viewed", 999);
EOF
if [ "$app" = thunderbird ]; then
    # Local Folders with a few messages, so folder list, message list and message header show up
    cat >> "$tmp/profile/user.js" <<'EOF2'
user_pref("mail.accountmanager.accounts", "account1");
user_pref("mail.accountmanager.localfoldersserver", "server1");
user_pref("mail.account.account1.server", "server1");
user_pref("mail.server.server1.type", "none");
user_pref("mail.server.server1.hostname", "Local Folders");
user_pref("mail.server.server1.name", "Local Folders");
user_pref("mail.server.server1.userName", "nobody");
user_pref("mail.server.server1.directory-rel", "[ProfD]Mail/Local Folders");
EOF2
    mkdir -p "$tmp/profile/Mail/Local Folders"
    for i in 1 2 3 4 5 6; do
        cat <<EOF2
From - Mon Nov 23 10:0$i:00 2026
From: Sender $i <sender$i@example.org>
To: nobody@example.org
Subject: Test message number $i about the CDE look
Date: Mon, 23 Nov 2026 10:0$i:00 +0100
Message-ID: <test$i@example.org>
Content-Type: text/plain; charset=UTF-8

Body of message $i.

EOF2
    done > "$tmp/profile/Mail/Local Folders/Inbox"
    : > "$tmp/profile/Mail/Local Folders/Trash"
fi
if [ -z "${PLAIN:-}" ]; then
    # the same files and lines as the settings module writes
    chrome=$tmp/profile/chrome
    mkdir -p "$chrome/schiefer"
    cp "$HERE/common/"{motif,bevels,pages,scrollbars,forms}.css "$HERE/$app/chrome.css" "$HERE/$app/content.css" "$chrome/schiefer/"
    echo "/* off */" > "$chrome/schiefer/diamond.css"
    XDG_CONFIG_HOME="$tmp/config" python3 "$HERE/tools/make_colors.py" "$chrome/schiefer/schiefer-colors.css"
    echo '@import url("schiefer/chrome.css");' > "$chrome/userChrome.css"
    echo '@import url("schiefer/content.css");' > "$chrome/userContent.css"
    grep '^user_pref(' "$HERE/common/prefs.js" >> "$tmp/profile/user.js"
fi

disp=:$((90 + RANDOM % 9))
Xvfb "$disp" -screen 0 "${size}x24" >/dev/null 2>&1 &
xpid=$!
sleep 1
args=(--no-remote --profile "$tmp/profile")
[ -n "$url" ] && args+=("$url")
DISPLAY=$disp GDK_BACKEND=x11 MOZ_DISABLE_CONTENT_SANDBOX=1 XDG_CONFIG_HOME="$tmp/config" \
    "$prog" "${args[@]}" >"$tmp/app.log" 2>&1 &
apid=$!
sleep "${WAIT:-12}"
if [ -n "${ACTIONS:-}" ]; then
    DISPLAY=$disp bash -c "$ACTIONS"
fi
DISPLAY=$disp import -window root "$out"
echo "$out"
