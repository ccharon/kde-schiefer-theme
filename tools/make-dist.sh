#!/bin/bash
# Packs the source tarball and the ebuilds (run as a normal user).
#   tools/make-dist.sh      -> dist/schiefer-<VERSION>.tar.xz and dist/overlay/x11-themes/*
# Fixed order, owner and modes: within one working tree, unchanged files give the same checksum.
# Modification times stay real on purpose: Qt discards its QML cache (~/.cache/*/qmlcache) only when the
# source file time changes. With a fixed time the old QML code would keep running after an update.
set -euo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
V="$(tr -d '[:space:]' < "$ROOT/VERSION")"
[[ "$V" =~ ^[0-9]+(\.[0-9]+)*$ ]] || { echo "Invalid VERSION in $ROOT/VERSION: '$V'" >&2; exit 1; }
DIST="$ROOT/dist"

FILES=(
    VERSION README.md UPSTREAM.md LICENSE LICENSES
    colors common palettes
    gtk/Schiefer
    kdecoration/CMakeLists.txt kdecoration/schiefer.json kdecoration/retrodecoration.cpp kdecoration/retrodecoration.h
    kstyle
    lookandfeel
    plasma/make_plasma_theme.py
    wallpaper/apply.sh wallpaper/make_wallpaper_package.py wallpaper/tiles
    wallpaper/plugin/CMakeLists.txt wallpaper/plugin/package wallpaper/plugin/shaders wallpaper/plugin/po
    cursors/make_cursors.py
    kwin/tabbox
    settings
    dock
    greeter
    plymouth
    konsole/Schiefer.colorscheme konsole/Schiefer.profile
    konsole/SchieferBroica.colorscheme konsole/SchieferBroica.profile konsole/mc-schiefer.ini konsole/make_konsole.py
    konsole/kmscon
    mozilla/common mozilla/firefox mozilla/thunderbird
)
# check first, then delete dist/
for f in "${FILES[@]}" packaging/x11-themes tools/install-overlay.sh; do
    [ -e "$ROOT/$f" ] || { echo "Missing: $f" >&2; exit 1; }
done
grep -qx "Version=$V" "$ROOT/greeter/sddm/schiefer/metadata.desktop" || { echo "greeter/sddm/schiefer/metadata.desktop: Version is not $V" >&2; exit 1; }
for m in lookandfeel/schiefer.desktop wallpaper/plugin/package dock/console dock/drawer dock/endcap dock/iconbox dock/tiles; do
    grep -q "\"Version\": \"$V\"" "$ROOT/$m/metadata.json" || { echo "$m/metadata.json: Version is not $V" >&2; exit 1; }
done
# the layout script detects the backdrop plugin by its id
id="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Id"])' "$ROOT/wallpaper/plugin/package/metadata.json")"
grep -qF "/$id/metadata.json" "$ROOT/lookandfeel/schiefer.desktop/contents/layouts/org.kde.plasma.desktop-layout.js" \
    || { echo "layout script does not look for the backdrop plugin '$id'" >&2; exit 1; }
# the tarball packs the working tree, which must equal HEAD; SCHIEFER_DIRTY=1 only warns (local test installs)
if git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    # a released version must keep its tarball, or the published Manifest no longer matches
    if tag="$(git -C "$ROOT" rev-parse -q --verify "refs/tags/v$V^{commit}")" \
        && [ "$tag" != "$(git -C "$ROOT" rev-parse HEAD)" ]; then
        echo "v$V is tagged on another commit. Raise VERSION first." >&2
        [ "${SCHIEFER_DIRTY:-}" = 1 ] || exit 1
        echo "SCHIEFER_DIRTY=1: packing anyway; DISTDIR then holds a tarball that differs from the release." >&2
    fi
    untracked="$(git -C "$ROOT" ls-files --others --exclude-standard -- "${FILES[@]}" packaging/x11-themes tools/install-overlay.sh | grep -vE '(^|/)(build|__pycache__)/|^(kstyle|greeter|settings)/test/|^kstyle/render\.sh$|comparison\.png$' || true)"
    changed="$(git -C "$ROOT" diff --name-only HEAD -- "${FILES[@]}" packaging/x11-themes tools/install-overlay.sh)"
    if [ -n "$untracked$changed" ]; then
        printf 'Not committed:\n%s\n' "$(printf '%s\n%s' "$untracked" "$changed" | sed '/^$/d')" >&2
        [ "${SCHIEFER_DIRTY:-}" = 1 ] || exit 1
    fi
fi
rm -rf "$DIST"
# layout.conf/repo_name: lets `ebuild` build the packages straight from dist/overlay (test without root)
mkdir -p "$DIST/overlay/metadata" "$DIST/overlay/profiles"
printf 'masters = gentoo\nthin-manifests = true\n' > "$DIST/overlay/metadata/layout.conf"
echo schiefer-dist > "$DIST/overlay/profiles/repo_name"
tar -C "$ROOT" --transform "s,^,schiefer-$V/,SH" \
    --exclude=build --exclude=.upstream-base --exclude=__pycache__ --exclude=comparison.png \
    --anchored --exclude='kstyle/preview*.png' --exclude=kstyle/test --exclude=greeter/test --exclude=settings/test --exclude=kstyle/render.sh \
    --sort=name --owner=0 --group=0 --numeric-owner --mode=u+rwX,go+rX,go-w \
    -cJf "$DIST/schiefer-$V.tar.xz" "${FILES[@]}"

for d in "$ROOT"/packaging/x11-themes/*/; do
    pkg="$(basename "$d")"
    mkdir -p "$DIST/overlay/x11-themes/$pkg"
    cp "$d/metadata.xml" "$DIST/overlay/x11-themes/$pkg/"
    cp "$d/$pkg.ebuild" "$DIST/overlay/x11-themes/$pkg/$pkg-$V.ebuild"
done
# self-contained: dist/ can be copied to another machine and installed there
cp "$ROOT/VERSION" "$DIST/"
install -m 0755 "$ROOT/tools/install-overlay.sh" "$DIST/"
echo "Tarball: $DIST/schiefer-$V.tar.xz ($(du -h --apparent-size "$DIST/schiefer-$V.tar.xz" | cut -f1))"
echo "Ebuilds: $(cd "$DIST/overlay" && find . -name '*.ebuild' | sort | tr '\n' ' ')"
