# MoonFactory and Gundorada Enhanced for the Dark Cloud Mod Manager

[rebell0w's Dark Cloud Mod Manager](https://github.com/rebell0w/dark-cloud-mod-manager) ("dcmm") builds Chronicle (the
Dark Cloud PC port) with a set of *code mods*, each a folder of patches, and plays it with *content mods*. This folder
turns MoonMod into two dcmm mods, so MoonFactory and the Dark Cloud Enhanced Lua mod can be installed next to
rebell0w's mods:

| dcmm mod | Kind | What it is |
| --- | --- | --- |
| **MoonFactory** | code | MoonFactory (the Lua mod framework and in-game Mod Manager) as patches to Chronicle and Kazarov. |
| **Gundorada Enhanced** | content, requires MoonFactory | The [Dark Cloud Enhanced](../../mods/gundorada.enhanced/README.md) port, as a MoonFactory package. |

Nothing from the game is in them; you build from your own disc, as dcmm does for any mod.

## Install

1. Get `MoonFactory.zip` and `Gundorada-Enhanced.zip` (from a MoonMod release, or make them: `python3 ports/dcmm/make_dcmm.py`,
   which writes them to `ports/dcmm/out/`).
2. In dcmm press **Install .zip...** for each. Turn both on (dcmm's **Fix Load Order** puts Gundorada Enhanced below
   MoonFactory).
3. **Build & Play.** The first build is a full build of the game; MoonFactory adds a few hundred files.

In the game, MoonFactory's own **Mod Manager** is on the Options menu / title screen as usual. The packages dcmm
installs (Gundorada Enhanced) start **on**: dcmm's switch is the one that decides whether they are there. They can still
be switched off in the in-game Mod Manager (that choice is saved and then wins). Packages you put in the usual `mods/`
folder beside Chronicle still start off, as before. A package id found in both places takes the dcmm copy (it is logged).
Mechanism: dcmm starts the game with `--data port/run/data_modded`, the folder its content mods are copied into;
MoonFactory reads `<data>/moonmod/<package>/` (`patches/zz-dcmm-data-mods.patch`).

## What does not work

- **Co-op.** MoonFactory is not co-op safe: the dcmm mod has no `coop/` folder, so dcmm leaves it out of co-op builds
  (and says so). Do not use it with dcmm's co-op.
- **These rebell0w mods cannot be on together with MoonFactory**: *Beyond the Walls*, *Companions of Terra*, *Dev
  Tools*, *First Person Combat*, *Georama Plus*, *Modern Camera*, *Modern Grass & Relief*, *More Dungeons*, *Norune
  Farmyard* (it needs Companions of Terra). They change the very lines MoonFactory changes (a different value for the
  same constant, the same `if`, the same call), so no ordering fixes it: it needs someone to merge the two changes by
  hand. dcmm lists both as clashing (`error: MoonFactory does not work together with ...`) when you turn both on. Details below.
- The in-game check of any combination beyond "the patches apply and the tests pass" was not run.

## Checks that were run (see also `tools/`)

Against Chronicle `9418a550` + dcmm's base patch (`base/chronicle-base.patch`), with dcmm's own `dcmm_core` /
`modkit`, rebell0w's mods at commit `64099caf...` and the Mod Manager at `0ae7c077...`:

- every hunk of `patches/*.patch` (and of the plain re-cut in `recut/`) applies with `apply_hunks` (exact match, no fuzz);
- MoonFactory alone and with Gundorada Enhanced; MoonFactory with each of the 17 compatible rebell0w code mods, and with
  all of them together: no hunk fails that does not already fail without MoonFactory (`tools/compat_test.py`);
- each of the 9 mods above does clash (so the list is not stale);
- native Linux build of the patched tree and `darkcloud_tests --gtest_filter='MoonMod*'`.

`dcmod.py test` as shipped by rebell0w exits 1 on its own: rebell0w's mods clash with each other in the "every code mod"
sets (Modern Movement and Modern Grass & Relief against others, Seasons and Modern Movement), with or without MoonFactory.
With MoonFactory on the list, the greedy "every code mod" set simply leaves MoonFactory out (it is incompatible with some
of the first mods it adds), so `tools/compat_test.py` is the check that includes it. CI runs both
(`.github/workflows/dcmm.yml`).

## How the patches were made

| Folder | What |
| --- | --- |
| `recut/` | `ports/chronicle/moonfactory-chronicle.patch` and `moonfactory-kazarov.patch` re-cut against `9418a55` + dcmm's base patch (Kazarov paths get the `tools/kazarov/` prefix). Where the base patch and MoonFactory changed the same lines they were merged by hand: `app/gameloop.cpp` (town hot reload and `--georama-stock` grant both kept), `main.cpp` (`--edit-dir` and `--georama-stock`), `game/sound.cpp` (a mod's music wins, else the soundtrack option's asynchronous recording), `game/btsysscript.cpp` (the hot-reload layout call and the co-op script op), `game/editloop.cpp` (`--jump room:` and `--jump house:`), `dataset.cpp`, `gameutil.cpp` and a few more merged cleanly by line. |
| `patches/` | What dcmm gets. The re-cut with each hunk's context cut down to lines no other rebell0w mod touches (`tools/trim_context.py`; hunks that sat across another mod's insertion are split), plus `zz-dcmm-data-mods.patch` (the `<data>/moonmod` folder). Applied alone, the result is byte-identical to the re-cut. |
| `compat.json` | The `load_after` (MoonFactory goes last) and `incompatible` lists written into MoonFactory's `mod.json`. |
| `with/<mod>/` | Compatibility patches for `patches/with/<mod>/` (none yet: every clash found is a real conflict of the same lines). |

Regenerate `patches/` after rebell0w's mods change (needs their mods folder and the base tree):

    python3 ports/dcmm/tools/trim_context.py ports/dcmm/recut/moonfactory-chronicle.patch ports/dcmm/patches/moonfactory-chronicle.patch --base BASE_TREE MODS_DIR
    python3 ports/dcmm/tools/trim_context.py ports/dcmm/recut/moonfactory-kazarov.patch ports/dcmm/patches/moonfactory-kazarov.patch --base BASE_TREE MODS_DIR

The patches are made for Chronicle `9418a550` only (`ports/chronicle/CHRONICLE_COMMIT`); dcmm builds that commit.

## Conflicts with rebell0w's mods

Patch level (from `tools/compat_test.py`; "hunks" = MoonFactory hunks that no longer match once the other mod is on):

| rebell0w mod | Result | What collides |
| --- | --- | --- |
| Chests, Distant Hills, Dungeon Floors, Enemies, Fishing Overhaul, Game Fixes, HD Texture Loader, Instruments, Modern Movement, Modern Sky, More Options, Remastered World Map, Seasons, Shader Packs, Shops, Waving Cloth, Weather | patches go on, alone and all together | shared files only (e.g. `editloop.cpp`, `dun/gameloop.cpp`, `texture.cpp`), different lines |
| Georama Plus | incompatible (3 hunks) | the Georama plot capacity: it changes `24` in `editground.cpp`, `editpartsinfo.cpp`, `editloop.cpp`; MoonFactory turns the same `24` into its 56-plot `CHRONICLE_GEORAMA_PART_CAPACITY` |
| Companions of Terra, Norune Farmyard | incompatible (2 hunks) | `menu_manual.cpp` (the Journal's category window gets a Character page in both) and `randomitem.cpp` (pickup distance/tokens) |
| More Dungeons, Beyond the Walls | incompatible (1 and 3 hunks) | `dun/movechara.cpp` entrance window (`InitDunEnterMenu` call), `dungeonmap.cpp`, `sound.cpp` |
| First Person Combat | incompatible (1 hunk) | `dun/movechara.cpp`: the `GamePad.Down(PAD_R2)` condition |
| Modern Camera | incompatible (1 hunk) | `editloop.cpp` camera call |
| Modern Grass & Relief | incompatible (1 hunk) | `visualvu1.cpp` |
| Dev Tools | incompatible (4 hunks) | `app/gameloop.cpp` (`GiveOnArrival`), `dun/gameloop.cpp` (`DunMoveChara()` call site), `main.cpp` usage text |

Behaviour overlaps, read from the mods' `mod.json` descriptions and patched files (not run in the game; the patches go on
but these may fight over the same thing):

| rebell0w mod | Overlap with MoonFactory / Enhanced |
| --- | --- |
| Shops, Chests, Enemies (Creation Kit) | Enhanced adds chest loot, shop slots and champion enemies at run time through Lua; a Creation Kit project that also edits `shops.json` / `chests.json` / `enemies.json` changes the same tables. Whichever applies last wins; use one or the other for a given shop or chest. |
| Dungeon Floors (Creation Kit) | Floors made in the World Editor assume Chronicle's native floor grid and room counts; MoonFactory raises them (48 x 48 grid, 64 rooms, 256 monster slots). Patches go on; floors saved before were not checked in the game. |
| More Options | More Options adds audio sliders and a banner choice; Enhanced has its own *mute music* and *no battle music* settings (in the MoonFactory manager). They do not touch each other's settings but both can silence music. |
| Instruments, Seasons, Weather, Fishing Overhaul, Shader Packs | Hook the same game loop files as MoonFactory's hooks (different lines); no behaviour overlap found. Fishing Overhaul and Enhanced both change items; Enhanced does not touch fishing. |
| Companions of Terra (incompatible anyway) | Enhanced also adds allies in town with new dialogue. |
| Dev Tools (incompatible anyway) | Enhanced has cheat codes; Dev Tools has a console that gives items. |
| Georama Plus (incompatible anyway) | MoonFactory has its own Georama API and 56 plots. |

If a mod's patches change, `tools/compat_test.py` and CI say which of these lists to update.
