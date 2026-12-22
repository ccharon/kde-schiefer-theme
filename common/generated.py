# SPDX-License-Identifier: GPL-2.0-or-later
"""--check of the generators whose output is committed: they write into a temporary directory instead,
and compare() reports every committed file that differs from the generated one."""
import filecmp
import os
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def wants_check():
    """True if --check is among the arguments; removes it so the generator parses the rest."""
    if "--check" not in sys.argv:
        return False
    sys.argv.remove("--check")
    return True


def tempdir():
    return tempfile.TemporaryDirectory(prefix="schiefer-check-")


def files(base):
    out = set()
    for dp, _, fs in os.walk(base):
        out.update(os.path.relpath(os.path.join(dp, f), base) for f in fs)
    return out


def compare(new, old, exact=False, same=None):
    """Compares the files generated into new with those in old. exact: old must hold no other files
    (a directory the generator owns as a whole). same(new file, old file) replaces the comparison byte by
    byte. Prints what is out of date; returns the exit code."""
    if same is None:
        def same(a, b):
            return filecmp.cmp(a, b, shallow=False)
    names = files(new) | (files(old) if exact else set())
    stale = [os.path.join(old, n) for n in sorted(names)
             if not (os.path.isfile(os.path.join(new, n)) and os.path.isfile(os.path.join(old, n))
                     and same(os.path.join(new, n), os.path.join(old, n)))]
    for path in stale:
        print("out of date:", os.path.relpath(path, ROOT))
    if stale:
        print("run", os.path.relpath(os.path.abspath(sys.argv[0]), ROOT))
    return 1 if stale else 0
