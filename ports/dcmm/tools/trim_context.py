#!/usr/bin/env python3
"""Shrink the context of a patch's hunks so they still apply after other mods' patches.

dcmm applies a mod's hunks by exact line match, so a hunk whose context lines were changed by another code mod (or
which spans a place where that mod inserted lines) does not apply when both are on. MoonFactory's patch is applied
last (load_after), on top of the other mods' changes, so each of its hunks is cut down to the context that no other
mod touches. Other mods' patches are read in the original source's line numbers ("-" lines are changed, a "+" run
sits in a gap between two lines):

    trim_context.py IN.patch OUT.patch --base SOURCE_DIR MODS_DIR|OTHER.patch [...]

Reports hunks that cannot be saved: they remove a line another mod changes, or are left with no context at all.
"""
from __future__ import annotations

import os
import re
import sys
from collections import defaultdict

HUNK = re.compile(r"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@(.*)$")


def strip(p: str) -> str | None:
    p = p.split("\t")[0].strip()
    if p == "/dev/null":
        return None
    return p[2:] if p.startswith(("a/", "b/")) else p


def read_lines(path: str) -> list[str]:
    with open(path, encoding="utf-8", errors="surrogateescape", newline="") as f:
        return f.read().split("\n")


def parse(lines: list[str]):
    """-> [(file, header_lines_before_first_hunk_start_index, [hunks])] as a flat structure:
    items: ('raw', line) or ('file', path_new, path_old) or ('hunk', start_old, [(tag, text)], tail)"""
    out = []
    i = 0
    cur_old = cur_new = None
    while i < len(lines):
        line = lines[i]
        m = HUNK.match(line)
        if m:
            old_n = int(m.group(2)) if m.group(2) is not None else 1
            new_n = int(m.group(4)) if m.group(4) is not None else 1
            body, o, n = [], 0, 0
            i += 1
            while i < len(lines) and (o < old_n or n < new_n or (lines[i].startswith("\\"))):
                t = lines[i]
                if t.startswith("\\"):
                    body.append(("\\", t[1:]))
                    i += 1
                    continue
                tag, s = (t[:1], t[1:]) if t else (" ", "")
                if tag == " ":
                    o += 1
                    n += 1
                elif tag == "-":
                    o += 1
                elif tag == "+":
                    n += 1
                body.append((tag, s))
                i += 1
            out.append(("hunk", int(m.group(1)), body, m.group(5), cur_old, cur_new, line))
            continue
        if line.startswith("--- ") and i + 1 < len(lines) and lines[i + 1].startswith("+++ "):
            cur_old, cur_new = strip(line[4:]), strip(lines[i + 1][4:])
        out.append(("raw", line))
        i += 1
    return out


def locate(lines: list[str], old: list[str], want: int):
    """Where `old` matches in `lines` nearest to `want` (0-based), like dcmm's apply_hunks; None if nowhere."""
    want = min(max(0, want), len(lines))
    for d in range(0, len(lines) + 1):
        for cand in ((want - d, want + d) if d else (want,)):
            if 0 <= cand and cand + len(old) <= len(lines) and \
                    all(lines[cand + k].rstrip() == old[k].rstrip() for k in range(len(old))):
                return cand
    return None


def touched(patch_files: list[str], base: str):
    """{file: (changed lines, gaps)} in the original source's line numbers (1-based); gap g = between lines g and g+1.
    Each mod's patches are put on the original source one after the other (a later patch may build on an earlier one,
    and a patch's own line numbers are only near the truth), keeping track of which original line every line is."""
    removed, gaps = defaultdict(set), defaultdict(set)
    originals = {}

    def original(rel):
        if rel not in originals:
            try:
                with open(os.path.join(base, *rel.split("/")), encoding="utf-8", errors="surrogateescape",
                          newline="") as f:
                    originals[rel] = f.read().splitlines()
            except OSError:
                originals[rel] = None
        return originals[rel]

    by_mod = defaultdict(list)
    for pf in patch_files:
        by_mod[os.path.dirname(os.path.dirname(pf)) if os.path.basename(os.path.dirname(pf)) == "patches" else
               os.path.dirname(pf)].append(pf)
    for mod, files in by_mod.items():
        state = {}                                          # rel -> (lines now, base line number of each, or None)
        for pf in files:
            offsets = defaultdict(int)
            for item in parse(read_lines(pf)):
                if item[0] != "hunk":
                    continue
                _, start, body, _, old, new, _h = item
                rel = new or old
                if old is None or new is None:
                    continue
                if rel not in state:
                    lines = original(rel)
                    if lines is None:
                        continue
                    state[rel] = (list(lines), list(range(1, len(lines) + 1)))
                lines, prov = state[rel]
                olds = [s for tag, s in body if tag in " -"]
                news = [s for tag, s in body if tag in " +"]
                want = (start - 1 if olds else start) + offsets[rel]
                at = locate(lines, olds, want)
                if at is None:
                    print(f"note: {os.path.basename(pf)}: hunk at {start} of {rel} does not apply to the original "
                          "source alone; not counted", file=sys.stderr)
                    continue
                offsets[rel] = at - (start - 1 if olds else start) + len(news) - len(olds)
                new_prov, k = [], at
                for tag, _s in body:
                    if tag == " ":
                        new_prov.append(prov[k])
                        k += 1
                    elif tag == "-":
                        if prov[k] is not None:
                            removed[rel].add(prov[k])
                        k += 1
                    elif tag == "+":
                        before = [x for x in prov[:at] + new_prov if x is not None]
                        gaps[rel].add(before[-1] if before else 0)
                        new_prov.append(None)
                lines[at:at + len(olds)] = news
                prov[at:at + len(olds)] = new_prov
    return removed, gaps


def best_block(core_old_start, core_old_n, lead_n, trail_n, rem, gap):
    """Most context (lead, trail) around a change whose old lines run core_old_start.. that no other mod touches."""
    def ok(lk, tk):
        a, b = core_old_start - lk, core_old_start + core_old_n + tk - 1
        if b < a or any(a <= r <= b for r in rem):
            return False
        return not any(a <= g < b for g in gap)
    best = None
    for lk in range(lead_n, -1, -1):
        for tk in range(trail_n, -1, -1):
            if ok(lk, tk):
                score = (lk + tk, min(lk, tk))
                if best is None or score > best[0]:
                    best = (score, lk, tk)
    return None if best is None else (best[1], best[2])


def trim(patch_in: str, others: list[str], base: str, context: int = 3):
    removed, gaps = touched(others, base)
    items = parse(read_lines(patch_in))
    out, report = [], []
    delta = 0
    for item in items:
        if item[0] == "raw":
            if item[1].startswith("diff --git"):
                delta = 0
            out.append(item[1])
            continue
        _, start, body, tail, old, new, header = item
        rel = new or old
        marks, marker = [], {}
        for tag, s in body:
            if tag == "\\":
                marker[len(marks) - 1] = s
            else:
                marks.append((tag, s))
        added = sum(t == "+" for t, _ in marks) - sum(t == "-" for t, _ in marks)
        if old is None or new is None:                      # a file added or deleted: nothing to match against
            out.append(header)
            for k, (tg, s) in enumerate(marks):
                out.append(tg + s)
                if k in marker:
                    out.append("\\" + marker[k])
            delta += added
            continue
        rem, gap = removed.get(rel, set()), gaps.get(rel, set())
        old_ln, ln = [], start
        for tg, _s in marks:
            old_ln.append(ln)
            if tg in " -":
                ln += 1
        changed = [k for k, (tg, _s) in enumerate(marks) if tg in "+-"]
        groups, cur = [], [changed[0]]
        for k in changed[1:]:
            if all(marks[x][0] == " " for x in range(cur[-1] + 1, k)) and k > cur[-1] + 1:
                groups.append(cur)
                cur = [k]
            else:
                cur.append(k)
        groups.append(cur)

        def emit(lo, hi, lk, tk, first_k, last_k):
            """hunk of marks[first_k - lk : last_k + 1 + tk]"""
            nonlocal delta
            s_idx, e_idx = first_k - lk, last_k + 1 + tk
            nb = marks[s_idx:e_idx]
            old_n = sum(tg in " -" for tg, _ in nb)
            new_n = sum(tg in " +" for tg, _ in nb)
            if old_n:
                first_old = next(old_ln[x] for x in range(s_idx, e_idx) if marks[x][0] in " -")
                ns, nw = first_old, first_old + delta
            else:                                           # nothing old: git's way, the line before
                ns = old_ln[first_k] - 1
                nw = ns + delta + 1
            out.append(f"@@ -{ns}{',' + str(old_n) if old_n != 1 else ''} +{nw}{',' + str(new_n) if new_n != 1 else ''} @@{tail}")
            for x in range(s_idx, e_idx):
                out.append(marks[x][0] + marks[x][1])
                if x in marker:
                    out.append("\\" + marker[x])
            delta += sum(tg == "+" for tg, _ in nb) - sum(tg == "-" for tg, _ in nb)

        def context_before(k, floor):
            n = 0
            while k - 1 - n >= floor and marks[k - 1 - n][0] == " " and n < context:
                n += 1
            return n

        def context_after(k, ceil):
            n = 0
            while k + 1 + n < ceil and marks[k + 1 + n][0] == " " and n < context:
                n += 1
            return n

        first_k, last_k = changed[0], changed[-1]
        lead_n, trail_n = context_before(first_k, 0), context_after(last_k, len(marks))
        core_old_start = old_ln[first_k]
        core_old_n = sum(tg in " -" for tg, _ in marks[first_k:last_k + 1])
        whole = best_block(core_old_start, core_old_n, lead_n, trail_n, rem, gap)
        if whole is not None:
            emit(0, 0, whole[0], whole[1], first_k, last_k)
            if whole != (lead_n, trail_n):
                report.append(f"{rel} @@ -{start}: context {lead_n}/{trail_n} -> {whole[0]}/{whole[1]}")
            continue
        # split: each group of changes alone with the context beside it
        start_delta = delta
        pieces, unsaved = [], False
        for gi, grp in enumerate(groups):
            a, b = grp[0], grp[-1]
            floor = groups[gi - 1][-1] + 1 if gi else 0
            ceil = groups[gi + 1][0] if gi + 1 < len(groups) else len(marks)
            ln_ = context_before(a, floor)
            tn_ = context_after(b, ceil)
            c_old = old_ln[a]
            c_n = sum(tg in " -" for tg, _ in marks[a:b + 1])
            blk = best_block(c_old, c_n, ln_, tn_, rem, gap)
            if blk is None:
                unsaved = True
                blk = (ln_, tn_)
            pieces.append((blk[0], blk[1], a, b))
        # the contexts of neighbouring pieces may overlap on shared lines; keep them (each hunk stands alone)
        for lk, tk, a, b in pieces:
            emit(0, 0, lk, tk, a, b)
        report.append(f"{rel} @@ -{start}: split in {len(pieces)}" + ("; part cannot be saved" if unsaved else ""))
    return "\n".join(out), report


def main(argv):
    if len(argv) < 3:
        print(__doc__)
        return 2
    others = []
    base = None
    rest = argv[2:]
    if "--base" in rest:
        base = rest[rest.index("--base") + 1]
        del rest[rest.index("--base"):rest.index("--base") + 2]
    if base is None:
        print("--base DIR (the original source with the Mod Manager's base patch) is needed")
        return 2
    for arg in rest:
        if os.path.isdir(arg):          # a mods folder: every mod's own patches (not patches/with/)
            for mod in sorted(os.listdir(arg)):
                folder = os.path.join(arg, mod, "patches")
                if os.path.isdir(folder) and not mod.startswith((".", "_")):
                    others += [os.path.join(folder, f) for f in sorted(os.listdir(folder))
                               if f.lower().endswith((".patch", ".diff"))]
        else:
            others.append(arg)
    text, report = trim(argv[0], others, base)
    with open(argv[1], "w", encoding="utf-8", errors="surrogateescape", newline="") as f:
        f.write(text)
    for r in report:
        print(r)
    print(f"{len(report)} hunk(s) changed or flagged")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
