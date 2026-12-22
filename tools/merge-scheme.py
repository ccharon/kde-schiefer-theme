#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Merges a color scheme into a kdeglobals file for a test session, as plasma-apply-colorscheme does.

    python3 -I tools/merge-scheme.py SCHEME.colors KDEGLOBALS     (KDEGLOBALS is created if missing)

Color groups the scheme lacks are removed, or the test would show a mix of two palettes. The widget
style becomes Schiefer.
"""
import configparser
import os
import sys


def ini():
    cp = configparser.ConfigParser(interpolation=None, strict=False)
    cp.optionxform = str
    return cp


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    scheme_path, target_path = sys.argv[1:]
    scheme, target = ini(), ini()
    with open(scheme_path, encoding="utf-8") as f:
        scheme.read_file(f)
    target.read(target_path, encoding="utf-8")
    for section in target.sections():
        if section.startswith("Colors:") or section in ("ColorEffects:Disabled", "ColorEffects:Inactive", "Schiefer", "WM"):
            target.remove_section(section)
    # readers of the [Schiefer] group, such as the dock, open color-schemes/<name>.colors
    target.read_dict({s: dict(scheme.items(s)) for s in scheme.sections() if s != "General"})
    target.read_dict({"General": {"ColorScheme": os.path.splitext(os.path.basename(scheme_path))[0]},
                      "KDE": {"widgetStyle": "Schiefer"}})
    with open(target_path, "w", encoding="utf-8") as f:
        target.write(f, space_around_delimiters=False)


if __name__ == "__main__":
    main()
