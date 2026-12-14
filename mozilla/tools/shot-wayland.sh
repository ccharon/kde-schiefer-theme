#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Screenshot of Firefox or Thunderbird with the Schiefer CSS, in an isolated KWin session (tools/screenshot.sh)
# with a throwaway profile. Needs no X server; the view is set up by a chrome script through Marionette.
#
#   tools/shot-wayland.sh firefox|thunderbird OUT.png [VIEW.js] [PALETTE]
#
# VIEW.js: steps for tools/marionette.py, see tools/views/ (default: views/<app>-main.js).
# PALETTE: a Schiefer color scheme file, default ../colors/Schiefer.colors.
# Environment:
#   PLAIN=1      without the Schiefer CSS        FORMS=0     web form controls off
#   DIAMOND=1    radio buttons as diamonds        THICK=1     2 px edges
#   FIREFOX, THUNDERBIRD  program to start (default firefox, thunderbird)
set -euo pipefail
HERE="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"

if [ "${1:-}" = --launch ]; then
    # inside the KWin session: profile, style sheets, start
    app=$2 port=$3 tmp=$4
    p=$tmp/profile
    mkdir -p "$p"
    cat > "$p/user.js" <<EOT
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.startup.homepage_override.mstone", "ignore");
user_pref("browser.startup.page", 0);
user_pref("datareporting.policy.dataSubmissionEnabled", false);
user_pref("browser.tabs.warnOnClose", false);
user_pref("browser.search.suggest.enabled", false);
user_pref("mail.shell.checkDefaultClient", false);
user_pref("mail.provider.suppress_dialog_on_startup", true);
user_pref("mailnews.start_page.enabled", false);
user_pref("app.donation.eoy.version.viewed", 999);
user_pref("marionette.port", $port);
EOT
    if [ "$app" = thunderbird ]; then
        # a POP account (never polled) for the compose window, Local Folders with six messages
        cat >> "$p/user.js" <<'EOT'
user_pref("mail.accountmanager.accounts", "account2,account1");
user_pref("mail.accountmanager.defaultaccount", "account2");
user_pref("mail.accountmanager.localfoldersserver", "server1");
user_pref("mail.account.account1.server", "server1");
user_pref("mail.account.account2.server", "server2");
user_pref("mail.account.account2.identities", "id1");
user_pref("mail.identity.id1.fullName", "Test User");
user_pref("mail.identity.id1.useremail", "test@example.org");
user_pref("mail.identity.id1.valid", true);
user_pref("mail.server.server1.type", "none");
user_pref("mail.server.server1.hostname", "Local Folders");
user_pref("mail.server.server1.name", "Local Folders");
user_pref("mail.server.server1.userName", "nobody");
user_pref("mail.server.server1.directory-rel", "[ProfD]Mail/Local Folders");
user_pref("mail.server.server2.type", "pop3");
user_pref("mail.server.server2.hostname", "127.0.0.1");
user_pref("mail.server.server2.userName", "test");
user_pref("mail.server.server2.name", "test@example.org");
user_pref("mail.server.server2.login_at_startup", false);
user_pref("mail.server.server2.check_new_mail", false);
EOT
        mkdir -p "$p/Mail/Local Folders"
        for i in 1 2 3 4 5 6; do
            printf 'From - Mon Nov 23 10:0%s:00 2026\nFrom: Sender %s <sender%s@example.org>\nTo: nobody@example.org\nSubject: Test message number %s about the CDE look\nDate: Mon, 23 Nov 2026 10:0%s:00 +0100\nMessage-ID: <test%s@example.org>\nContent-Type: text/plain; charset=UTF-8\n\nBody of message %s.\n\n' $i $i $i $i $i $i $i
        done > "$p/Mail/Local Folders/Inbox"
        : > "$p/Mail/Local Folders/Trash"
    fi
    if [ -z "${PLAIN:-}" ]; then
        # the same files as mozillaInstall() in settings/lib/schiefersettings.cpp
        c=$p/chrome
        mkdir -p "$c/schiefer"
        cp "$HERE/common/"{motif,bevels,pages,scrollbars}.css "$HERE/$app/chrome.css" "$HERE/$app/content.css" "$c/schiefer/"
        if [ -n "${DIAMOND:-}" ]; then cp "$HERE/common/diamond.css" "$c/schiefer/"; else echo "/* off */" > "$c/schiefer/diamond.css"; fi
        if [ "${FORMS:-1}" = 1 ]; then cp "$HERE/common/forms.css" "$c/schiefer/"; else echo "/* off */" > "$c/schiefer/forms.css"; fi
        [ -n "${THICK:-}" ] && printf '[Style]\nThinBevels=false\n' >> "$XDG_CONFIG_HOME/schieferrc"
        python3 -I "$HERE/tools/make_colors.py" "$c/schiefer/schiefer-colors.css"
        echo '@import url("schiefer/chrome.css");' > "$c/userChrome.css"
        echo '@import url("schiefer/content.css");' > "$c/userContent.css"
        grep '^user_pref(' "$HERE/common/prefs.js" >> "$p/user.js"
    fi
    if [ "$app" = firefox ]; then prog=${FIREFOX:-firefox}; else prog=${THUNDERBIRD:-thunderbird}; fi
    exec "$prog" --no-remote --marionette --remote-allow-system-access --profile "$p"
fi

app=${1:?firefox|thunderbird}
out=$(realpath -m "${2:?output png}")
view=$(realpath "${3:-$HERE/tools/views/$app-main.js}")
palette=${4:-$ROOT/colors/Schiefer.colors}
case "$app" in firefox|thunderbird) ;; *) echo "unknown app $app" >&2; exit 2 ;; esac
tmpdir=${TMPDIR:-/tmp}
# tools/screenshot.sh splits the start command on spaces and the Marionette command is quoted with '
case "$HERE$tmpdir" in *[\ \']*) echo "shot-wayland.sh: paths with spaces or quotes are not supported" >&2; exit 2 ;; esac
tmp=$(mktemp -d "$tmpdir/schiefer-shot.XXXXXX")
trap '[ -s "$tmp/marionette.log" ] && cat "$tmp/marionette.log" >&2; rm -rf "$tmp"' EXIT
port=$((28000 + RANDOM % 1000))
BR_COLORS=$palette BR_LOG="$tmp/app.log" \
BR_SHELL_CMD="python3 -I '$HERE/tools/marionette.py' $port '$view' '$HERE/tools/views' 2>>'$tmp/marionette.log'" \
    "$ROOT/tools/screenshot.sh" "$out" "$HERE/tools/shot-wayland.sh --launch $app $port $tmp"
