# Dark Cloud Enhanced

A port of **Dark Cloud Enhanced Mod v1.0.1** by **Gundorada Workshop**
([github.com/Gundorada-Workshop/DarkCloud-Enhanced](https://github.com/Gundorada-Workshop/DarkCloud-Enhanced), BSD
2-Clause) to MoonFactory, for Chronicle (Dark Cloud). Enhanced was a PS2 mod that worked from outside the emulator,
writing into the game's memory. This port does the same things through MoonFactory's `game.*` API, so it runs inside
Chronicle with no emulator. The ideas, text, tables and rules are Gundorada Workshop's; the port is by Jeffiest. The
upstream licence is in [`LICENSE-DarkCloud-Enhanced.txt`](LICENSE-DarkCloud-Enhanced.txt).

It adds allies you can walk around town with (and new dialogue from every resident for each of them), repeatable and
unique side quests, champion enemies, new chest and shop contents, a rebalance of nearly every weapon with new weapon
abilities, active Escape and Repair Powders, an element swap on the D-pad, cheat codes and more. The
[status table](#what-is-ported) says what carries over one for one and what does not.

## Install

The mod needs the engine work in this repository's Chronicle patch (version 0.2.0 of the mod and the patch go
together): about 45 operations and events that did not exist before, such as `party.town_menu_rule_set`,
`characters.talk_override`, `dungeons.chests_set` and `weapons.element_set` (see the
[operation index](../../docs/api/OPERATIONS.md)). On an older engine each part that needs a missing operation switches
itself off and says so in the game's log; the rest runs.

1. Build Chronicle with MoonFactory from a [MoonMod release](../../ports/chronicle/README.md) (or the patch).
2. Copy this folder to `Chronicle\mods\gundorada.enhanced\` (a release already has it).
3. Start the game, open **Options > Game > Mod Manager**, select *Dark Cloud Enhanced* and turn it on.

Nothing is asked of your saves. Unlike upstream, which refuses saves not started with it, the mod runs on any save and
keeps its own state (quest progress, the champion's roll, the daily shop item, banked Thunder) separately for each
save slot, and for the autosave. It is safe to turn off: nothing it wrote to the game outlasts the mod except what it
gave you (items, Gilda) and the weapons in your save.

## Settings

The upstream options page, as Mod Manager settings. Each applies at once.

| Setting | What it does |
| :-- | :-- |
| Enable Increased FOV | A wider view (0.875 of the horizontal scale), through `render.fov_scale_set`. |
| Disable Low Weapon HP Beeping Sounds | Mutes the warning beep when a weapon is nearly worn out. |
| Disable Battle Music | The dungeon's battle music crossfade and the floor ambience stop; music already playing keeps playing. On the last floor of a dungeon they stay. |
| Disable Character Attack Sounds | Mutes the 14 attack voices of the six heroes. |
| Mute all music | Silences music from the next area on, as upstream (it updates after changing area). Turns battle music off as well. |

Upstream's "graphical improvements" option is not here; see below.

## Online co-op

`"coop": "host_only"`. A guest does not need the mod, and does not get its rules: the host's game plays Enhanced and
guests play retail rules for weapons, shops, chests and cheats. In a visit the host's game runs the floor's monsters,
every game builds the floors from the room's seed and keeps its own loot, and doors are shared as events, so
Enhanced on the host alone does not put a guest out of step. Kept host-only because the mod's state lives in the
host's save. This is by reasoning from how a visit works and has not been checked in a two-game visit.

## Running with other mods

For anything two mods both override, **the mod later in load order wins**: native shop lists, item prices, weapon
definitions, and the shared constants. Enhanced rewrites the stock of Gaffer, the attachment shop and seven shops'
daily slot, prices for the baits, amulets, keys and every weapon, and the base stats of most weapons. A mod that loads
after it (for example Dungeon+, or Randomizer, which shuffles shops and weapon stats) keeps what it sets, and the log
says `mod 'X' takes over ... (the later mod in load order wins)`. A mod that loads before it loses those things to
Enhanced. Put the mod you want to win later with `load_after`. The rule is written up in the
[API reference](../../docs/api/runtime.md#one-owner-the-later-mod-in-load-order-wins-claims).

The one-owner operations Enhanced also holds, which a second mod's call is refused for, naming Enhanced: the item
flags for Escape and Repair Powders, the clown's rewards, the town Allies page, the walking ally's rules, the talk
text of residents, the bone-door rule, the battle-music rule, fishing weights and the weapon's live attack.

## What is ported

Legend: **ported** is the same rules and numbers as upstream, read from its source. **Ported, deviation** says what
differs. **Needs engine** is the operation or data the engine would have to add; the rest of the feature runs without
it. **Not ported** has the reason. Names like `RS-43` are the entries of the port's inventory of the upstream source.

### Town

| Upstream change | Status |
| :-- | :-- |
| Allies can be used in town areas and indoors | Ported, deviation. The town menu's Allies page switches the walking character (recruited allies only, otherwise the error beep), blocked in the factory as upstream. While an ally walks: no stairs, two cutscenes skipped, Georama houses open only when complete or when every part is collected, no event points in six maps, no fishing ("Only Toan is able to fish here"), Xiao's first-person eye height 5.0. The blocks on talk events in Jibubu's, Bunbuku's and Basker's houses use interior names inferred from upstream and not yet checked in game. Not in: the blocks for Yaya, Joker's door, the Yellow Drops bunny, the mayor's door and the submarine, which need event program numbers and flag ids read from the running game. |
| Town NPCs have all-new dialogue for each ally | Ported (680 lines, two alternating per ally and resident, eight areas). Needs engine: the name tokens (`{name1}`) in the rest of the town's text follow the walking ally upstream; here they still name a fixed hero. Upstream's "Hello." placeholder for Toan in Brownboo is kept for six villagers; whether upstream really shows it is uncertain. |
| New repeatable side quests for some NPCs | Ported: "Do you have any sidequests?" as a fourth choice on the talk menu, the four monster-slaying quests, the fishing quests, the Mayor's post-game quests. Upstream's own defects are kept where a player would notice them: the Demon Shaft cannot be rolled for a monster quest, and the first monster quest's target is fixed. |
| New unique side quests for some NPCs | Ported: Ledan's bag-order puzzle for the Magical Crystal, the storage challenge for the Map (with Samba's challenge), Mint's fish quest for the Saving Book, Sam's three-quest reward (the Queens Sea fish become visible), the hint and rumour villagers. Deviation: with an ally walking, Mint's talk flag, Cool's hint flag and Mint's Saving Book are set as for Toan, so the intro does not repeat forever; upstream only does this for Toan. |
| Pickle (Brownboo) tracks the player's % completion | Ported: counts the bag and house storage (items, weapons, attachments) against the 89/15/8 lists, and gives the Flame Key at 100%. |
| Time is tracked in Yellow Drops and Dark Heaven Castle; a clock is added there | Ported through `world.clock_areas_set` (areas 23, 38, 40), with fixed lighting and full-volume town music there. |
| Town music starts earlier in the day | Ported (the silent window ends at 9, retail 11). |
| Increased radius from where a fish can pull down a bait | Ported (bite distance 2.0, retail 1.0). Matador's 2000-point fishing prize cost is **needs engine** (no fishing prize cost field). |
| Mayor: raised stat limits | Ported: max HP 250, thirst 110 (maximum water 120) and defence 99 through `player.caps_set`. Deviation: where upstream tests a counter nobody identified for the Mayor's "journey" text, the port uses "the deepest floor reached is above 0". |
| Credits: Demon Shaft stays locked until the game is cleared | Ported, deviation. The mod notes the game's own clear flag. The visit-count lock is **needs engine** data (the native story value id); Chronicle already shows Demon Shaft only after the game is cleared. |
| After the credits the save menu is forced open | Not ported: an upstream PS2 fix; not checked whether Chronicle needs it. |
| Jibubu stays inside (Muska Racka) | Not ported: the two data words are not a known map flag (**needs engine** data: the flag id). |
| Xiao's camera in town talks | **Needs engine**: `render.town_camera_set` cannot express the two per-area fields. |

### Shops

| Upstream change | Status |
| :-- | :-- |
| New daily-cycle item slot in some shops | Ported: seven shops, rotation by day modulo 5, the seven items kept in the save. |
| Reduced selling price of baits | Ported: each bait sells for a quarter of what the shop charges, read from the game's own price. |
| Prices of the Treasure Key and the Amulets | Ported (also the back-floor keys, and Hardening Powder selling for 1 Gilda). |
| Prices of all weapons | Ported. Prices go up to 65535 with this release's engine; on an older engine without the wider price range, the 7 weapons priced above 32767 are clamped to 32767 and logged once. |
| Endurance attachment removed from Gaffer's shop | Ported (Gaffer's list moves up; the attachment shop gains the Metal and Mimic Breakers). The Fairy King also sells the Crystal Eyeball for 5000 Gilda after the Mayor unlock. |

### Dungeon

| Upstream change | Status |
| :-- | :-- |
| Swap weapon elements quickly via D-pad Up/Down | Ported, deviation. `weapons.element_set` does what the element picker does, with Ruby's orb refresh. Osmond's element byte has no read, so Osmond may be offered "none". |
| Chance to spawn a stronger enemy on a floor (champion) | Ported: 31% per normal floor with more than three ground enemies, 1.5 times the size, three times the HP, ABS and Gilda, item resistance, permanent anger, a fixed drop table. Fixed upstream defect: the gate key the champion holds goes to another live, non-flying enemy, never back to the champion or to an empty slot. |
| Can exit the dungeon at the floor selection screen | Ported (`dungeons.leave`). |
| Weapon loot tables adjusted per dungeon; big chest spawns adjusted; weapons can drop in back floors | Ported (the chest randomizer: item and weapon tables by dungeon and half, back-floor weapons, quest items in back-floor chests, the clown's rewards). Deviation: the clown's reward is rolled when the floor is built, not when the clown appears; a Map or Magical Crystal in the bag gives the always-on map and crystal. |
| Repair Powders and Escape Powders usable as active items; Repair, Escape and Revival stackable in active slots | Ported: Square with the powder in the selected active slot, with the confirm window for Escape. Not ported: the "not facing a door" test for Square, and spending an active-slot powder on the menu's own Escape (the engine already falls back from the bag to the quick slots; check in game that one is used). |
| Mystery Circle "Funds Increased" 2.2x to 1.5x | Ported. |
| Floor-clear message when all enemies are defeated | Ported, with upstream's quirk that a floor with no enemies shows it at once. |
| Samba's and the Mayor's challenges, monster-kill quests | Ported (fountain healing is switched off during the challenges). |
| Shorter Fog Gate cutscene; faster item throwing for Ungaga | **Needs engine**: the values live in loaded event and animation data, not in code, so `game.constants_set` skips them. Both stay retail; the mod still sends them and logs the skip once. |

### General

| Upstream change | Status |
| :-- | :-- |
| Soft reboot to the title (hold R1+R2+L1+L2+Select+Start) | Ported, held for 2 seconds as upstream's code does (its change log says 3). |
| Page 2 options: graphical improvements | Not ported: eleven PS2 code patches for the emulator's rendering. |
| Page 2 options: weapon-breaking beep, battle music, attack voices, all music | Ported (the settings above). |
| Cheat codes: Broken Dagger Attachment, God Mode, Power Up Powders, Max Money, Unlock Floors | Ported, with upstream's button sequences, read while the dungeon is paused. Deviation: God Mode is damage times 0 through a formula, so hits can still stagger. |
| Cheat codes: Special Menus Parts 1 and 2 (the retail debug menus, R3 and L3) | Not ported: Chronicle has no operation to open them. |
| Enhanced save marker, PCSX2 attach, PNACH handshake, developer tab, TAS, ISO patcher | Not ported: they only existed because Enhanced was an external process. |

### Fixes

| Upstream fix | Status |
| :-- | :-- |
| Broken Dagger glitch (a very strong attachment from shop menus) | Not ported: not checked whether Chronicle has it. The Broken Dagger cheat is ported (`items.attachment_give` with the raw record). |
| Out-of-bounds menu cursor | Not ported: a PS2 menu bug; not checked on Chronicle. |
| Flapping Duster could not spawn in the Gallery of Time | Ported through the chest tables, which include it. |
| The game did not save after the credits | Not ported (see above). |

### Weapons

| Upstream change | Status |
| :-- | :-- |
| Stats, prices, slots and builds rebalanced (about 60 weapons across the six heroes, including Ungaga +10/+10/+15, Osmond +15/+15, and the removed build-ups) | Ported as upstream: the base table, so weapons already in a save keep their stats. Deviation: the Athena's Armlet "Abs Up" is not applied. Upstream writes it to the wrong table row, so it never took effect; the port keeps what upstream effectively does. |
| Lamb's Sword: three slots, Wolf Mode at 50% | Ported (`game.constants_set`, both thresholds). |
| Chance of Poison, Critical, Stop, Heal, Steal, Drain on ten weapons; +ABS on Macho Sword | Ported: the effect bytes are re-rolled each second as upstream; Macho Sword's second effect byte is set in the base table. |
| An empty Synth Sphere in the first socket makes the weapon +5 | Ported (needs `weapons.stats_set` with `level`). |
| Sword of Zeus banks Thunder into Max Attack | Ported (banked value kept per save). |
| Bone Rapier: bone doors open with Square | Ported (`dungeons.bone_door_rule_set`). |
| 7th Heaven: copies new attachments | Ported (`items.attachment_give`; gems 50%). |
| Chronicle: splash damage by distance, floating numbers, a poison finish | Ported (`combat.damage`, `effects.damage_number`). |
| Chronicle 2: weapon-chest odds, always a weapon from the clown, no Powerup reroll; Max Attack 999 | Ported (needs the weapon in the bag or the house storage). |
| Angel Gear, Tall Hammer, Inferno | Ported: +1 HP every 5 seconds for the party; each hit shrinks the enemy (never the champion); attack grows with missing HP and thirst. |
| Mobius Ring, Secret Armlet | Ported: charge flashes deal 1.5 times, "Total damage" message (`game.player.charge`, `combat.orb_damage_set`); only positive magic circles (`dungeons.circles_set`). |
| Hercules' Wrath, Babel Spear, Supernova, Star Breaker | Ported: Stamina for 30 seconds when hurt; stop-all 6% for 5 seconds; random stop, poison, anger or goo; 2% Synthsphere on a kill. |
| Mardan Eins, Twei and Arise Mardan | Ported: the Fishing Points of fish are doubled, tripled or times five, except Mardan and the Baron. |
| Texts of the new abilities (for example "Bones and rocks may break my locks") | Not ported as weapon descriptions: the item menu keeps retail text. The popups and messages the abilities show are ported. |

## Building the mod

`main.lua` is generated: edit the sources in `tools/enhanced/` (`src/`, `data/`, `features/`) and run

```
python3 -I tools/enhanced/build.py          # rewrite mods/gundorada.enhanced/main.lua
python3 -I tools/enhanced/build.py --check  # fail when main.lua is out of date (CI)
```

## Tests

`lua tools/tests/enhanced/run.lua` runs every `tools/tests/enhanced/test_*.lua` against a fake game (about 1900 checks),
with the Lua in `vendor/lua-5.5.1`. The `enhanced` workflow runs it, and the build check, on every change to the mod.
