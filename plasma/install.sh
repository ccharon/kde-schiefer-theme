#!/bin/bash
# Regenerates the Plasma theme, copies it to ~/.local/share and activates it.
#   Back: plasma-apply-desktoptheme default; rm -r ~/.local/share/plasma/desktoptheme/schiefer
# While the copy exists it takes precedence over the packaged theme in /usr/share.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/desktoptheme/schiefer"
STAMP=".schiefer-install-sh"
if [ -e "$DEST" ] && [ ! -e "$DEST/$STAMP" ]; then
    echo "$DEST exists and was not made by this script. Remove or rename it first." >&2
    exit 1
fi
python3 "$HERE/make_plasma_theme.py" >/dev/null
mkdir -p "$(dirname "$DEST")"
# stamped copy next to the target first, so a failed copy never leaves an unstamped directory
TMP="$(mktemp -d "$DEST.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
cp -r "$HERE/schiefer/." "$TMP/"
touch "$TMP/$STAMP"
rm -rf "$DEST"
mv "$TMP" "$DEST"
plasma-apply-desktoptheme schiefer
echo "Remove $DEST after installing the package, otherwise this copy stays in use."
