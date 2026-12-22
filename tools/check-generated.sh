#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Exits 1 if a committed generated file differs from what its generator writes now.
# Order as in the dependency chain: palettes -> colors -> tables, konsole, plymouth; patterns -> index tiles -> SDDM twill; GTK scroll bar arrows.
set -uo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
cd "$ROOT" || exit 1
rc=0
for cmd in "palettes/make_palette.py --check" \
           "wallpaper/make_patterns.py --check" \
           "wallpaper/plugin/make_index_tiles.py --check" \
           "greeter/make_backdrop.py --index --check" \
           "common/make_tables.py --check" \
           "konsole/make_konsole.py --check" \
           "plymouth/make_plymouth.py --check" \
           "gtk/tools/make_scrollbar_arrows.py --check"; do
    # shellcheck disable=SC2086
    python3 -I $cmd || rc=1
done
[ "$rc" = 0 ] && echo "all generated files are up to date"
exit "$rc"
