#!/usr/bin/env python3
"""Make the two Dark Cloud Mod Manager (dcmm) mods from this repo.

    python3 ports/dcmm/make_dcmm.py [--out DIR]        # default: ports/dcmm/out (gitignored)

writes, for rebell0w's Dark Cloud Mod Manager (https://github.com/rebell0w/dark-cloud-mod-manager):

    <out>/MoonFactory/            code mod: MoonFactory's Chronicle + Kazarov changes as dcmm patches
    <out>/Gundorada Enhanced/     content mod (requires MoonFactory): the Enhanced Lua package in data/moonmod/
    <out>/MoonFactory.zip, <out>/Gundorada-Enhanced.zip       for dcmm's "Install .zip..."

ports/dcmm/recut/ holds MoonMod's ports/chronicle patches re-cut against Chronicle 9418a55 plus dcmm's own base
patch (base/chronicle-base.patch), so dcmm's apply_hunks takes every hunk exactly. ports/dcmm/patches/ is the same
with each hunk's context trimmed so it still applies after the other mods' patches (tools/trim_context.py), plus
zz-dcmm-data-mods.patch. Check them with ports/dcmm/tools/apply_check.py or `dcmod.py test --base <tree>`
(see README.md). Nothing from the game is included.
"""
from __future__ import annotations

import argparse
import json
import shutil
import sys
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
PATCHES = HERE / "patches"
COMPAT = HERE / "with"           # with/<other dcmm mod>/*.patch -> MoonFactory/patches/with/<other mod>/
ENHANCED = REPO / "mods" / "gundorada.enhanced"

MOONFACTORY = "MoonFactory"
ENHANCED_NAME = "Gundorada Enhanced"
URL = "https://github.com/Jeffiest/MoonMod"
CHRONICLE_COMMIT = (REPO / "ports" / "chronicle" / "CHRONICLE_COMMIT").read_text(encoding="utf-8").strip()
COMPAT_JSON = json.loads((HERE / "compat.json").read_text(encoding="utf-8"))
FIXED_TIME = (2026, 1, 1, 0, 0, 0)   # zips are reproducible


def zip_name(mod_id: str) -> str:
    """dcmm's own naming: 'Modern Grass & Relief' -> 'Modern-Grass-Relief.zip'."""
    import re
    return re.sub(r"[^A-Za-z0-9]+", "-", mod_id).strip("-") + ".zip"


def write_json(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def make_moonfactory(out: Path, version: str) -> Path:
    folder = out / MOONFACTORY
    patches = folder / "patches"
    patches.mkdir(parents=True)
    for patch in sorted(PATCHES.glob("*.patch")):      # applied by dcmm in file-name order
        shutil.copyfile(patch, patches / patch.name)
    if COMPAT.is_dir():
        for other in sorted(p for p in COMPAT.iterdir() if p.is_dir()):
            for patch in sorted(other.glob("*.patch")):
                target = patches / "with" / other.name
                target.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(patch, target / patch.name)
    meta = {
        "name": MOONFACTORY,
        "version": version,
        "author": "Jeffiest (MoonFactory); packaged for the Dark Cloud Mod Manager",
        "description": (
            "Code mod. MoonFactory, the Lua mod framework and in-game Mod Manager of MoonMod, built into the game. "
            "Mods written for MoonFactory (Lua packages) load from the Mod Manager's content mods "
            "(data/moonmod/<package>, on by default) or from the mods folder beside the game (off until you switch "
            "them on in the game's Mod Manager). Also raises limits: 256 monster slots, 48x48 floor grid, 64 rooms, "
            "64 chests, 384 events. Needs a rebuild (Build & Play). Not co-op safe: leave it off for co-op. "
            f"Made for Chronicle {CHRONICLE_COMMIT[:8]} with the Mod Manager's base patch."
        ),
        "url": URL,
        "requires": [],
        # last in the load order: its hunks are cut to apply on top of the other code mods' (tools/trim_context.py)
        "load_after": COMPAT_JSON["load_after"],
        "incompatible": COMPAT_JSON["incompatible"],
    }
    write_json(folder / "mod.json", meta)
    return folder


def make_enhanced(out: Path, version: str) -> Path:
    folder = out / ENHANCED_NAME
    package = folder / "data" / "moonmod" / "gundorada.enhanced"
    package.mkdir(parents=True)
    source_meta = json.loads((ENHANCED / "mod.json").read_text(encoding="utf-8"))
    for item in sorted(ENHANCED.iterdir()):
        if item.is_file():
            shutil.copyfile(item, package / item.name)
    meta = {
        "name": ENHANCED_NAME,
        "version": source_meta.get("version", version),
        "author": source_meta.get("author", "Gundorada Workshop; MoonFactory port by Jeffiest"),
        "description": (
            "Content mod. " + source_meta.get("description", "").rstrip() +
            " Runs on MoonFactory (the MoonFactory mod must be on). Its settings are in the game's Mod Manager."
        ),
        "url": "https://github.com/Gundorada-Workshop/DarkCloud-Enhanced",
        "requires": [MOONFACTORY],
        "load_after": [],
        "incompatible": [],
    }
    write_json(folder / "mod.json", meta)
    return folder


def pack(folder: Path, out: Path) -> Path:
    path = out / zip_name(folder.name)
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for file in sorted(p for p in folder.rglob("*") if p.is_file()):
            info = zipfile.ZipInfo(f"{folder.name}/{file.relative_to(folder).as_posix()}", FIXED_TIME)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            z.writestr(info, file.read_bytes())
    return path


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--out", type=Path, default=HERE / "out")
    parser.add_argument("--version", default=None, help="MoonFactory's mod.json version (default: Enhanced's)")
    args = parser.parse_args(argv)
    out: Path = args.out.resolve()
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    enhanced_version = json.loads((ENHANCED / "mod.json").read_text(encoding="utf-8"))["version"]
    version = args.version or enhanced_version
    folders = [make_moonfactory(out, version), make_enhanced(out, version)]
    for folder in folders:
        print(f"{folder}  ->  {pack(folder, out)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
