#!/bin/bash
# Installs the Schiefer GTK theme (GTK3 and GTK4) from the repository and activates it like System Settings does.
#   Back: rm -r "${XDG_DATA_HOME:-$HOME/.local/share}/themes/Schiefer"; qdbus6 org.kde.kded6 /modules/gtkconfig org.kde.GtkConfig.setGtkTheme Breeze
# The copy takes the place of the GTK option overlay of System Settings; while it exists, GTK options there
# cannot be changed. An overlay or any other directory not made by this script is left untouched.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/themes/Schiefer"
STAMP=".schiefer-install-sh"
command -v qdbus6 >/dev/null || { echo "qdbus6 not found" >&2; exit 1; }
if [ -e "$DEST" ] && [ ! -e "$DEST/$STAMP" ]; then
    echo "$DEST exists and was not made by this script (System Settings overlay?). Remove or rename it first." >&2
    exit 1
fi
mkdir -p "$(dirname "$DEST")"
# stamped copy next to the target first, so a failed copy never leaves an unstamped directory
TMP="$(mktemp -d "$DEST.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
cp -r "$HERE/Schiefer/." "$TMP/"
touch "$TMP/$STAMP"
rm -rf "$DEST"
mv "$TMP" "$DEST"
qdbus6 org.kde.kded6 /modules/gtkconfig org.kde.GtkConfig.setGtkTheme Schiefer
echo "GTK theme Schiefer active. Restart GTK applications (Firefox, Thunderbird ...)."
echo "Remove $DEST after installing the package, otherwise this copy stays in use."
