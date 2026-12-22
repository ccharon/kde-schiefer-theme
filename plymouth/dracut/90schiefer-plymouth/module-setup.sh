#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# dracut module: writes the Schiefer boot screen script with the details of this machine and
# the kernel being built (Plymouth reads it from ScriptFile in schiefer.plymouth) and the images of
# the system palette (ImageDir), and copies both into the initramfs. Active only while "schiefer"
# is the default Plymouth theme.

SCHIEFER_INFO=/usr/libexec/schiefer/schiefer-plymouth-info
SCHIEFER_SCRIPT=/var/lib/schiefer/plymouth/schiefer.script
SCHIEFER_IMAGES=/var/lib/schiefer/plymouth/images
PLYMOUTH_BOOT_DURATION=/var/lib/plymouth/boot-duration

check() {
    [[ -x "${dracutsysrootdir-}$SCHIEFER_INFO" ]] || return 1
    require_binaries plymouth-set-default-theme || return 1
    [[ "$(plymouth-set-default-theme 2>/dev/null)" == schiefer ]] || return 1
    return 0
}

depends() {
    echo plymouth
}

install() {
    local failed=0
    if ! "${dracutsysrootdir-}$SCHIEFER_INFO" --kernel "${kernel:-$(uname -r)}" \
        --template "${dracutsysrootdir-}/usr/share/plymouth/themes/schiefer/schiefer.script.in" \
        --palettes "${dracutsysrootdir-}/usr/share/schiefer/plymouth" \
        --palette-file "${dracutsysrootdir-}/etc/schiefer/palette" \
        --out "${dracutsysrootdir-}$SCHIEFER_SCRIPT"; then
        dwarn "schiefer-plymouth: could not write $SCHIEFER_SCRIPT"
        failed=1
    fi
    # Without script or images the theme shows nothing, not even the passphrase prompt, and after a failed
    # run they may not match. dracut ignores the return code, so this initramfs boots with "details".
    local pngs=("${dracutsysrootdir-}$SCHIEFER_IMAGES"/*.png)
    if [[ $failed -eq 1 || ! -s "${dracutsysrootdir-}$SCHIEFER_SCRIPT" || ! -e "${pngs[0]}" ]]; then
        derror "schiefer-plymouth: $SCHIEFER_SCRIPT or the images in $SCHIEFER_IMAGES are missing or stale, using the details theme"
        local conf="${initdir}/etc/plymouth/plymouthd.conf"
        mkdir -p "${conf%/*}"
        if grep -q '^Theme=' "$conf" 2>/dev/null; then
            sed -i 's/^Theme=.*/Theme=details/' "$conf"
        elif grep -q '^\[Daemon\]' "$conf" 2>/dev/null; then
            sed -i 's/^\[Daemon\]/&\nTheme=details/' "$conf"
        else
            printf '[Daemon]\nTheme=details\n' >> "$conf"
        fi
        return 1
    fi
    inst_simple "$SCHIEFER_SCRIPT"
    # The plymouth module ran first and copied ImageDir as it was before this run, possibly in
    # another palette.
    rm -rf "${initdir}$SCHIEFER_IMAGES"
    inst_dir "$SCHIEFER_IMAGES"
    local f
    for f in "${dracutsysrootdir-}$SCHIEFER_IMAGES"/*.png; do
        [[ -e "$f" ]] && inst_simple "${f#"${dracutsysrootdir-}"}"
    done
    # Plymouth's progress estimate needs the times of the last boot, which dracut's plymouth module leaves out.
    # plymouthd writes them with the locale's decimal separator, but parses them in the C locale in the
    # initramfs, so the copy gets decimal points.
    local src="${dracutsysrootdir-}$PLYMOUTH_BOOT_DURATION"
    if [[ -r "$src" ]]; then
        inst_dir "${PLYMOUTH_BOOT_DURATION%/*}"
        # never write through a link another module may have put there (it could point to the host file)
        rm -f "${initdir}$PLYMOUTH_BOOT_DURATION"
        LC_ALL=C sed -E 's/^([0-9]+),([0-9]+):/\1.\2:/' "$src" > "${initdir}$PLYMOUTH_BOOT_DURATION"
    fi
}
