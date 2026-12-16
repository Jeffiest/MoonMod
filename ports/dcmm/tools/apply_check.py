#!/usr/bin/env python3
"""Put patch files, in the order given, on a copy of a Chronicle tree with the Mod Manager's own code (dcmm_core's
parse_patch and apply_hunks: exact line match, no fuzz). Every hunk must apply.

    apply_check.py MANAGER_DIR BASE_TREE PATCH [PATCH ...] [--out DIR]

MANAGER_DIR  checkout of rebell0w/dark-cloud-mod-manager      BASE_TREE  Chronicle with its base patch applied
--out DIR    keep the patched copy there (otherwise a temporary folder, removed afterwards)
Patch paths are repo-relative from the Chronicle root (tools/kazarov/... for Kazarov). Exit code 1 if a hunk fails.
"""
import os
import shutil
import sys
import tempfile

args = sys.argv[1:]
keep = None
if '--out' in args:
    keep = args[args.index('--out') + 1]
    del args[args.index('--out'):args.index('--out') + 2]
manager, base, *patches = args
sys.path.insert(0, manager)
import dcmm_core as core  # noqa: E402

out = keep or tempfile.mkdtemp(prefix='dcmm-apply-')
shutil.rmtree(out, ignore_errors=True)
shutil.copytree(base, out, symlinks=True, ignore=shutil.ignore_patterns('.git'))
bad = 0
for pf in patches:
    with open(pf, encoding='utf-8', errors='surrogateescape') as f:
        parsed = core.parse_patch(f.read())
    hunks_ok = 0
    if not parsed:
        print('FAIL', pf, 'has no changes in it')
        bad += 1
    for old, new, hunks in parsed:
        o, n = core.strip_prefix(old), core.strip_prefix(new)
        rel = n or o
        path = os.path.join(out, *rel.split('/'))
        label = f'{os.path.basename(pf)} / {rel}'
        try:
            if n is None:
                os.remove(path)
                continue
            if o is None:
                text = ''
            elif os.path.isfile(path):
                with open(path, encoding='utf-8', errors='surrogateescape', newline='') as f:
                    text = f.read()
            else:
                raise core.PatchError(f'{label}: file not found in the source')
            result = core.apply_hunks(text, hunks, label)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w', encoding='utf-8', errors='surrogateescape', newline='') as f:
                f.write(result)
            hunks_ok += len(hunks)
        except core.PatchError as e:
            print('FAIL', e)
            bad += 1
    print(f'{os.path.basename(pf)}: {len(parsed)} file(s), {hunks_ok} hunk(s) applied')
print('failures:', bad)
if not keep:
    shutil.rmtree(out, ignore_errors=True)
sys.exit(1 if bad else 0)
