#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Find SVGs that Qt 6.11's renderer rejects as too deeply nested (limit 32, <use> resolved).
Usage: tools/svg-depth.py DIR_OR_FILE...   prints "depth file" for every file over the limit.
Exits 1 if a file is over the limit, unreadable, or a path does not exist."""
import gzip, os, sys
import xml.etree.ElementTree as ET

LIMIT = 32
HREF = ('{http://www.w3.org/1999/xlink}href', 'href')


def load(path):
    with open(path, 'rb') as f:
        data = f.read()
    if data[:2] == b'\x1f\x8b':
        data = gzip.decompress(data)
    return ET.fromstring(data)


def depth_of(root):
    ids = {e.get('id'): e for e in root.iter() if e.get('id')}

    def walk(e, d, chain):
        best = d
        for c in e:
            best = max(best, walk(c, d + 1, chain))
        if e.tag.endswith('}use') or e.tag == 'use':
            ref = next((e.get(h) for h in HREF if e.get(h)), '')
            target = ids.get(ref[1:]) if ref.startswith('#') else None
            if target is not None:
                if target in chain:
                    return 10**6          # recursive <use>
                best = max(best, walk(target, d + 1, chain | {target}))
        return best if best < 10**6 else 10**6
    return walk(root, 0, frozenset())


def files(args):
    for a in args:
        if not os.path.exists(a):
            raise FileNotFoundError(a)
        if os.path.isfile(a):
            yield a
        for dp, _, fs in os.walk(a):
            for f in fs:
                if f.endswith(('.svg', '.svgz')):
                    yield os.path.join(dp, f)


if len(sys.argv) < 2:
    sys.exit(__doc__)
failed = False
try:
    for f in files(sys.argv[1:]):
        try:
            d = depth_of(load(f))
        except Exception as e:
            print(f'error {f}: {e}', file=sys.stderr)
            failed = True
            continue
        if d > LIMIT:
            print('recursive' if d >= 10**6 else d, f)
            failed = True
except FileNotFoundError as e:
    sys.exit(f'{e}: no such file or directory')
sys.exit(1 if failed else 0)
