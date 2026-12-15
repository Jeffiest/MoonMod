#!/usr/bin/env python3
"""Do MoonFactory's dcmm patches go on with rebell0w's code mods? Uses dcmm's own code (dcmm_core / modkit), in memory.

    compat_test.py MANAGER_DIR MODS_DIR BASE_TREE

MANAGER_DIR  a checkout of rebell0w/dark-cloud-mod-manager (it holds dcmm_core.py, dcmod.py, modkit.py)
MODS_DIR     a folder of mods: rebell0w's plus the MoonFactory and Gundorada Enhanced folders make_dcmm.py wrote
BASE_TREE    Chronicle at the commit in base/base.json with base/chronicle-base.patch applied

Checks, each against the original source (nothing on disk changes):
  1. MoonFactory alone, and with Gundorada Enhanced.
  2. every code mod that MoonFactory does not list as incompatible, all together with MoonFactory: no problem the same
     set has without MoonFactory (rebell0w's own mods have a few against each other; those are not ours).
  3. each such mod (with what it requires) and MoonFactory.
  4. each mod MoonFactory lists as incompatible really does clash with it (so the list does not go stale: if it no
     longer does, this prints a notice and exits 3).
Exit 1 on a problem in 1-3.
"""
import json
import os
import sys

manager, mods_dir, base = sys.argv[1:4]
sys.path.insert(0, manager)
import dcmm_core as core  # noqa: E402
import modkit  # noqa: E402


mgr = core.Manager(manager, log=lambda *a: None)
mgr.settings['mods'] = mods_dir
by = {m.id: m for m in mgr.mods()}
MF = by['MoonFactory']
incompatible = set(json.load(open(os.path.join(MF.folder, 'mod.json'), encoding='utf-8'))['incompatible'])
order = modkit.sorted_order(mgr)


def read_base(rel):
    return core.read_text(os.path.join(base, *rel.split('/')))


def closure(mod_id):
    out, todo = set(), [mod_id]
    while todo:
        x = todo.pop()
        if x not in out and x in by:
            out.add(x)
            todo += modkit._names(modkit.meta_of(by[x]), 'requires')
    return out


def run(ids):
    return modkit.apply_in_memory([by[i] for i in order if i in ids], read_base)[1]


bad = stale = 0


def report(label, problems):
    global bad
    print(('ok   ' if not problems else 'FAIL ') + label)
    for p in problems:
        print('       ' + p)
    bad += bool(problems)


report('MoonFactory alone', run({'MoonFactory'}))
if 'Gundorada Enhanced' in by:
    report('MoonFactory + Gundorada Enhanced', run({'MoonFactory', 'Gundorada Enhanced'}))
code = [m for m in order if by[m].has_code and m not in ('MoonFactory', 'Gundorada Enhanced')]
usable = [m for m in code if not (closure(m) & incompatible)]
everything = set().union(*(closure(m) for m in usable)) if usable else set()
before = run(everything)
after = run(everything | {'MoonFactory'})
report(f'MoonFactory with {len(usable)} other code mod(s) together (problems the set already has without it: '
       f'{len(before)})', [p for p in after if p not in before])
for m in usable:
    report(f'MoonFactory + {m}', run(closure(m) | {'MoonFactory'}))
for m in sorted(incompatible):
    if m in by:
        problems = run(closure(m) | {'MoonFactory'})
        print(f'{"clash" if problems else "NOTICE"} {m}: ' + (f'{len(problems)} hunk(s) do not apply, as listed' if problems
              else 'no longer clashes: take it off the incompatible list'))
        stale += not problems
print(f'{bad} failing check(s)')
sys.exit(1 if bad else 3 if stale else 0)
