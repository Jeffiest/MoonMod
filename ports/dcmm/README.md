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
- **These rebell0w mods cannot be on together with MoonFactory**: *Beyond the Walls*, *Companions of Terra*,
  *First Person Combat*, *Georama Plus*, *Norune Farmyard* (it needs Companions of Terra). Each pair changes the same
  lines in a way that needs both features rewritten to cooperate, not just moved (reasons below). dcmm lists both as
  clashing (`error: MoonFactory does not work together with ...`) when you turn both on.
- The in-game check of any combination beyond "the patches apply and the tests pass" was not run.

## Checks that were run (see also `tools/`)

Against Chronicle `9418a550` + dcmm's base patch (`base/chronicle-base.patch`), with dcmm's own `dcmm_core` /
`modkit`, rebell0w's mods at commit `64099caf...` and the Mod Manager at `0ae7c077...`:

- every hunk of `patches/*.patch` (and of the plain re-cut in `recut/`) applies with `apply_hunks` (exact match, no fuzz);
- MoonFactory alone and with Gundorada Enhanced; MoonFactory with each of the 21 compatible rebell0w code mods, and with
  all of them together: no hunk fails that does not already fail without MoonFactory (`tools/compat_test.py`);
- each of the 5 mods above does clash (so the list is not stale);
- native Linux build of the patched tree and `darkcloud_tests --gtest_filter='MoonMod*'`.

`dcmod.py test` as shipped by rebell0w exits 1 on its own: rebell0w's mods clash with each other in the "every code mod"
sets (Modern Movement and Modern Grass & Relief against others, Seasons and Modern Movement), with or without MoonFactory.
With MoonFactory on the list, the greedy "every code mod" set simply leaves MoonFactory out (it is incompatible with some
of the first mods it adds), so `tools/compat_test.py` is the check that includes it. CI runs both
(`.github/workflows/dcmm.yml`).

## How the patches were made

| Folder | What |
| --- | --- |
| `recut/` | `ports/chronicle/moonfactory-chronicle.patch` and `moonfactory-kazarov.patch` re-cut against `9418a55` + dcmm's base patch (Kazarov paths get the `tools/kazarov/` prefix). Where the base patch and MoonFactory changed the same lines they were merged by hand: `app/gameloop.cpp` (town hot reload and `--georama-stock` grant both kept), `main.cpp` (`--edit-dir` and `--georama-stock`), `game/sound.cpp` (a mod's music wins, else the soundtrack option's asynchronous recording), `game/btsysscript.cpp` (the hot-reload layout call and the co-op script op), `game/editloop.cpp` (`--jump room:` and `--jump house:`), `dataset.cpp`, `gameutil.cpp` and a few more merged cleanly by line. Afterwards five MoonFactory edits were moved to places rebell0w's mods do not touch (table below), so `recut/` is no longer a purely mechanical re-cut; behaviour with MoonFactory alone is unchanged. |
| `patches/` | What dcmm gets. The re-cut with each hunk's context cut down to lines no other rebell0w mod touches (`tools/trim_context.py`; hunks that sat across another mod's insertion are split), plus `zz-dcmm-data-mods.patch` (the `<data>/moonmod` folder). Applied alone, the result is byte-identical to the re-cut. |
| `compat.json` | The `load_after` (MoonFactory goes last) and `incompatible` lists written into MoonFactory's `mod.json`. |
| `with/<mod>/` | Compatibility patches for `patches/with/<mod>/` (none yet: every clash found is a real conflict of the same lines). |

Regenerate `patches/` after rebell0w's mods change (needs their mods folder and the base tree):

    python3 ports/dcmm/tools/trim_context.py ports/dcmm/recut/moonfactory-chronicle.patch ports/dcmm/patches/moonfactory-chronicle.patch --base BASE_TREE MODS_DIR
    python3 ports/dcmm/tools/trim_context.py ports/dcmm/recut/moonfactory-kazarov.patch ports/dcmm/patches/moonfactory-kazarov.patch --base BASE_TREE MODS_DIR

The patches are made for Chronicle `9418a550` only (`ports/chronicle/CHRONICLE_COMMIT`); dcmm builds that commit.

## Conflicts with rebell0w's mods

Patch level (from `tools/compat_test.py`; "hunks" = MoonFactory hunks that no longer match once the other mod is on).
Nine mods first clashed. Four needed nothing but moving MoonFactory's edit to a place the other mod does not touch (the
patch applies whether or not the other mod is on, and MoonFactory alone behaves the same):

| rebell0w mod | Kind of clash | Fix in MoonFactory's patch |
| --- | --- | --- |
| More Dungeons | both rewrote the `InitDunEnterMenu(..., GameTakeResumeFloor())` call | MoonFactory's queued-floor and no-floor-menu rules now live inside `app::GameTakeResumeFloor()` (its only caller is that call), so the call is left as retail has it |
| Modern Camera | both changed the `else if (EdPadDown(0x40, 1) ...)` door condition | the town-ally door check moved to the `if (param->kind == ED_EVENT_POINT_DOOR ...)` line above it; same result (a dungeon door is never gated) |
| Modern Grass & Relief | both changed the vertex copy loop in `CreateVUdataFromMDTRemake` | the `replaced` guard is a `continue` line at the top of the loop instead of re-indenting the loop body |
| Dev Tools (3 clashes) | usage text end line; `DunMoveChara();` call; `GiveOnArrival` body | the `--georama-stock` help line sits after `--fast-load`; the hit-stop hold moved to the top of `DunMoveChara()` (it now also runs for the floor-opening warm-up steps, where no hit-stop is active); the Georama stock grant is its own `GeoramaStockGrantTick()` called after `GiveOnArrival();`, which is retail's again |

`sound.cpp` (Beyond the Walls' music name vs a mod's music) was fixed the same way: MoonFactory's mod-music override now
comes after the soundtrack lines instead of rewriting them (the recording request is still made when a mod's music wins;
`SetStream` then replaces it). Five stay incompatible, because the two mods define the same thing two ways:

| rebell0w mod | Hunks | Why it cannot be moved or merged by a patch |
| --- | --- | --- |
| Georama Plus | 3 | both raise the Georama plot count and both claim plots 24 and up for their own pieces: Georama Plus makes it 40 (`kGeoramaPlots`, a larger `CEditPartsInfo` and `EDIT_MAP_INFO`, its own save layout), MoonFactory makes it 56 with plots 24-55 registered by mods. Same arrays, same slots, two save layouts: one side's data would have to be renumbered. |
| Companions of Terra, Norune Farmyard | 2 | both add a sixth Journal category with the same index (5) and mode (101): *Character* (MoonFactory) and *Companions* (Companions of Terra), rewriting the same array, count and key handling; the dog's pickup reach in `randomitem.cpp` replaces the same `5.0f` as MoonFactory's per-pile distances. Showing both needs a seven-entry Journal menu written for both. |
| First Person Combat | 1 | it gives R2 a new meaning (toggle its first-person combat) on the very condition MoonFactory edits to let a mod toggle and veto the retail R2 aiming view. |
| Beyond the Walls | 1 | `dungeonmap.cpp`: both wrap the chest item expression `PresetSmallItemNo_Get(selectMapNo, floor_no, ...)` (MoonFactory with its zone-floor lookup and chest rules, Backrooms with `BackroomsChestItem`); the arguments MoonFactory changes are on that same call. |

The other 21 code mods go on with MoonFactory, alone and together.

Behaviour overlaps, read from the mods' `mod.json` descriptions and patched files (not run in the game; the patches go on
but these may fight over the same thing):

| rebell0w mod | Overlap with MoonFactory / Enhanced |
| --- | --- |
| Shops, Chests, Enemies (Creation Kit) | Enhanced adds chest loot, shop slots and champion enemies at run time through Lua; a Creation Kit project that also edits `shops.json` / `chests.json` / `enemies.json` changes the same tables. Whichever applies last wins; use one or the other for a given shop or chest. |
| Dungeon Floors (Creation Kit) | Floors made in the World Editor assume Chronicle's native floor grid and room counts; MoonFactory raises them (48 x 48 grid, 64 rooms, 256 monster slots). Patches go on; floors saved before were not checked in the game. |
| More Options | More Options adds audio sliders and a banner choice; Enhanced has its own *mute music* and *no battle music* settings (in the MoonFactory manager). They do not touch each other's settings but both can silence music. |
| Instruments, Seasons, Weather, Fishing Overhaul, Shader Packs | Hook the same game loop files as MoonFactory's hooks (different lines); no behaviour overlap found. Fishing Overhaul and Enhanced both change items; Enhanced does not touch fishing. |
| Companions of Terra (incompatible anyway) | Enhanced also adds allies in town with new dialogue. |
| Dev Tools | Enhanced has cheat codes; Dev Tools has a console that gives items. Both can be on; they do not share state. |
| Modern Camera | Enhanced has a *Enable Increased FOV* setting; Modern Camera has its own camera distance and angles. Both can be on; the camera that is set last wins. |
| Georama Plus (incompatible anyway) | MoonFactory has its own Georama API and 56 plots. |

If a mod's patches change, `tools/compat_test.py` and CI say which of these lists to update.
