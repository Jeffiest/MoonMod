"""Apply patch files in order over a copy of a base tree with dcmm's own parse_patch/apply_hunks.
usage: driver.py MANAGER_DIR BASE_TREE OUT_TREE|- PATCH..."""
import os, shutil, sys
mgr, base, out, *patches = sys.argv[1:]
sys.path.insert(0, mgr)
import dcmm_core as core
if out != '-':
    shutil.rmtree(out, ignore_errors=True)
    shutil.copytree(base, out, symlinks=True)
else:
    out = base
bad = hunks_total = 0
for pf in patches:
    with open(pf, encoding='utf-8', errors='surrogateescape') as f:
        parsed = core.parse_patch(f.read())
    if not parsed:
        print('NO CHANGES', pf); bad += 1; continue
    nh = 0
    for old, new, hunks in parsed:
        o, n = core.strip_prefix(old), core.strip_prefix(new)
        rel = n or o
        p = os.path.join(out, *rel.split('/'))
        try:
            if n is None:
                os.remove(p); continue
            text = '' if o is None else open(p, encoding='utf-8', errors='surrogateescape', newline='').read() if os.path.isfile(p) else (_ for _ in ()).throw(core.PatchError('file not found'))
            res = core.apply_hunks(text, hunks, f'{os.path.basename(pf)} / {rel}')
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with open(p, 'w', encoding='utf-8', errors='surrogateescape', newline='') as f:
                f.write(res)
            nh += len(hunks)
        except core.PatchError as e:
            print('FAIL', e); bad += 1
    hunks_total += nh
    print(f'{os.path.basename(pf)}: {len(parsed)} files, {nh} hunks applied')
print('FAILURES:', bad)
sys.exit(1 if bad else 0)
