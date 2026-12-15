-- RS-23/24/27 chest randomizer, RS-25 Map/Magical Crystal ownership, RS-26 clown rewards.
require("test_dungeon_support")
local S = package.loaded.enh_dev_support
return function(T)
  local check, eq = T.check, T.eq

  -- Scripted C# Random with a default once the script is used up.
  local function script(E, values, default)
    local i = 0
    E.rng.next = function(a, b)
      i = i + 1
      if values[i] ~= nil then return values[i] end
      return default or 0
    end
    return function() return i end
  end

  local function game(extra)
    local o = {context = "town", unsupported = {"dungeons.clown_rewards_set"}}
    for k, v in pairs(extra or {}) do o[k] = v end
    local g = S.new_game(T, o)
    g.fake:enter_dungeon(o.dungeon or 0, o.floor or 2)
    return g
  end
  local function build(g, d, f, back)
    g:emit("game.dungeon.generated", {dungeon_id = d or 0, floor_id = f or 2, back_floor = back or false})
    g:tick(2)
  end
  local function by_index(set)
    local t = {}
    for _, c in ipairs(set.chests) do t[c.index + 1] = c end      -- 1-based position; .index is the 0-based slot
    return t
  end

  do -- the data the code reads
    local D = (S.new_game(T, {no_load = true})).E.data
    eq(D.chest_rules.big_chest_base, 880, "880 (CustomChests.cs:364)"); eq(D.chest_rules.big_chest_per_dungeon, 15, "+15 per dungeon")
  end

  do -- first chest is the map, owning neither: skip two (offset 0x80), eight chests, item chests 880/1000
    local g = game()
    g.st.chests = S.chests({233, 234, 200, 201, 202, 203, 204, 205, 206, 207, 208})
    script(g.E, {100, 0, 900, 1, 3}, 0)
    build(g)
    local set = g.st.chests_set
    check(set ~= nil and set.back_floor == false, "chests_set called for the front floor")
    eq(set.now, true, "the built floor is edited at once (now = true), not queued for a later build")
    eq(#set.chests, 8, "eight chests (CC:406)")
    eq(set.chests[1].index, 2, "the map and crystal chests are skipped")
    eq(set.chests[8].index, 9, "...and the ninth chest is left alone")
    T.deep_eq(set.chests[1], {index = 2, item = 145, large = false}, "roll 100 < 880: item chest, dbcFirstHalfItems[1] = 145")
    T.deep_eq(set.chests[2], {index = 3, item = 260, large = true, trap = 3}, "roll 900: weapon chest, dbcFirstHalfWeapons[2], trap roll 3")
    eq(set.chests[3].large, false, "default rolls: item chests carry no trap"); eq(set.chests[3].trap, nil, "item chest: no trap")
  end

  do -- 879 is an item, 880 is a weapon (880 + 15 * 0)
    local g = game()
    g.st.chests = S.chests({233, 234, 200, 201})
    script(g.E, {879, 0, 880, 0, 0}, 0)
    build(g)
    eq(g.st.chests_set.chests[1].large, false, "879 < 880 is an item chest"); eq(g.st.chests_set.chests[2].large, true, "880 is a weapon chest")
    local g6 = game({dungeon = 6, floor = 10})
    g6.st.chests = S.chests({233, 234, 200, 201})
    script(g6.E, {969, 0, 970, 0, 0}, 0)
    build(g6, 6, 10)
    eq(g6.st.chests_set.chests[1].large, false, "Demon Shaft: 969 < 880 + 90"); eq(g6.st.chests_set.chests[2].large, true, "970 is a weapon chest")
  end

  do -- owning the Map: the map chest becomes loot, the crystal chest stays (i == 1 and not hasMC)
    local g = game()
    g:emit("game.item_given", {})
    g.fake:give_bag(233, 1)
    g.st.chests = S.chests({233, 234, 200, 201, 202, 203, 204, 205, 206, 207, 208})
    script(g.E, {}, 0)
    build(g)
    local c = by_index(g.st.chests_set)
    check(c[1] ~= nil, "chest 1 (the map's) is randomized")
    check(c[2] == nil, "chest 2 (the crystal's) is left alone while the crystal is not owned")
    eq(#g.st.chests_set.chests, 7, "seven chests: eight slots minus the untouched crystal one")
    check(c[3] ~= nil and c[8] ~= nil and c[9] == nil, "the slots run chest 1..8")
    check(g.st.tuning.map_reveal == true and g.st.tuning.monster_reveal == false, "the Map is always on, the crystal not")
  end

  do -- owning both
    local g = game()
    g.fake:give_bag(233, 1); g.fake:give_bag(234, 1)
    g.st.chests = S.chests({233, 234, 200, 201, 202, 203, 204, 205, 206})
    script(g.E, {}, 0)
    build(g)
    eq(#g.st.chests_set.chests, 8, "both owned: eight randomized chests, starting at the map's")
    check(g.st.tuning.map_reveal and g.st.tuning.monster_reveal, "both reveals on")
  end

  do -- first chest is a door key (not 233): skip 1 when owned, 3 when not
    local g = game()
    g.fake:give_bag(234, 1)
    g.st.chests = S.chests({199, 233, 234, 200, 201, 202, 203, 204, 205, 206})
    script(g.E, {}, 0)
    build(g)
    local c = by_index(g.st.chests_set)
    check(c[1] == nil, "the key chest is never touched (CC:381-392)")
    check(c[2] == nil, "map chest: not owned, i == 0 and hasMap false -> left")
    check(c[3] ~= nil, "crystal chest: i == 1 and hasMC -> randomized")
    local g2 = game()
    g2.st.chests = S.chests({199, 233, 234, 200, 201, 202, 203, 204, 205, 206, 207, 208})
    script(g2.E, {}, 0)
    build(g2)
    eq(g2.st.chests_set.chests[1].index, 3, "owning neither: skip key, map, crystal (offset 0xC0)")
  end

  do -- Chronicle 2 doubles the weapon share and drops the Powerup reroll
    local g = game()
    g.E.chronicle2_owned = function() return true end
    g.st.chests = S.chests({233, 234, 200, 201})
    script(g.E, {759, 0, 760, 0, 0}, 0)
    build(g)
    eq(g.st.chests_set.chests[1].large, false, "Chronicle 2, DBC: 759 < 760 item"); eq(g.st.chests_set.chests[2].large, true, "760 weapon")
    local g2 = game()
    g2.E.chronicle2_owned = function() return true end
    g2.st.chests = S.chests({233, 234, 200})
    local n = script(g2.E, {0, 9, 0, 0}, 0)
    build(g2)
    eq(g2.st.chests_set.chests[1].item, 178, "Chronicle 2: Powerup Powder is kept (no reroll)")
    eq(n(), 2, "...and the reroll roll is not even drawn")
  end

  do -- the Powerup reroll, 80%, front floor
    local g = game()
    g.st.chests = S.chests({233, 234, 200})
    script(g.E, {0, 9, 79, 0}, 0)
    build(g)
    eq(g.st.chests_set.chests[1].item, 145, "roll 79 < 80: rerolled once")
    local g2 = game()
    g2.st.chests = S.chests({233, 234, 200})
    script(g2.E, {0, 9, 80, 0}, 0)
    build(g2)
    eq(g2.st.chests_set.chests[1].item, 178, "roll 80: Powerup Powder stays")
  end

  do -- tables follow dungeon and half; Demon Shaft index 5
    local g = game({dungeon = 1, floor = 10})
    g.st.chests = S.chests({233, 234, 200})
    script(g.E, {0, 0}, 0)
    build(g, 1, 10)
    eq(g.st.chests_set.chests[1].item, g.E.data.chest_items.wiseowlSecondHalfItems[1], "Wise Owl floor 10: second-half table")
    local g2 = game({dungeon = 6, floor = 10})
    g2.st.chests = S.chests({233, 234, 200})
    script(g2.E, {0, 5}, 0)
    build(g2, 6, 10)
    eq(g2.st.chests_set.chests[1].item, 231, "Demon Shaft floor <= 49: index 5 is 231 (CC:331)")
    local g3 = game({dungeon = 6, floor = 60})
    g3.st.chests = S.chests({233, 234, 200})
    script(g3.E, {0, 5}, 0)
    build(g3, 6, 60)
    eq(g3.st.chests_set.chests[1].item, 181, "above 49: 181 (CC:343)")
  end

  do -- mimic ids and event floors
    local g = game()
    g.st.chests = S.chests({233, 234, 40, 41})
    script(g.E, {}, 0)
    build(g)
    local c = by_index(g.st.chests_set)
    check(c[3] == nil and c[4] ~= nil, "a chest id <= 40 is a mimic and skipped (CC:436)")
    local g2 = game({floor = 3})
    g2.st.chests = S.chests({233, 234, 200})
    build(g2, 0, 3)
    eq(g2.st.chests_set, nil, "no randomizing on an event floor")
  end

  do -- back floor: 7 chests, size rolled first, 178 reroll even with Chronicle 2, quest item replaces the first item chest
    local g = game()
    g.E.chronicle2_owned = function() return true end
    g.st.chests = S.chests({233, 234, 200})
    g.st.back_chests = S.chests({200, 201, 202, 203, 204, 205, 206, 207, 208})
    local n = script(g.E, {0, 0, 0, 51, 79, 0}, 0)      -- the front chest's size and item, then the back floor's
    build(g, 0, 2)
    local set = g.st.sets.back
    check(set.back_floor == true, "chests_set for the back floor")
    eq(#set.chests, 7, "seven back-floor chests (CC:496)")
    eq(g.E.data.backfloor_items[52], 178, "the table's 52nd entry is Powerup Powder")
    eq(set.chests[1].item, 91, "back floor: 178 is rerolled (79 < 80) even with Chronicle 2 (CC:512-519)")
  end

  do -- the quest item: front floor arms it (66 threshold), back floor delivers it once
    local g = game()
    g.E.set_flag("quest_hint_laura", 1)
    g.st.chests = S.chests({233, 234, 200})
    g.st.back_chests = S.chests({200, 201, 202})
    script(g.E, {67}, 0)
    build(g)
    eq(g.E.chest_quest_armed(), 171, "roll 67 > 66 arms item 171 (Medusa Powder)")
    eq(g.st.sets.back.chests[1].item, 171, "the first back-floor item chest holds it")
    check(g.st.sets.back.chests[2].item ~= 171, "...only the first")
    local g2 = game()
    g2.E.set_flag("quest_hint_laura", 1)
    g2.st.chests = S.chests({233, 234, 200})
    script(g2.E, {66}, 0)
    build(g2)
    eq(g2.E.chest_quest_armed(), nil, "roll 66 is not > 66")
    local g3 = game()
    g3.E.set_flag("quest_hint_laura", 1)
    g3.fake:give_bag(171, 1)
    g3.st.chests = S.chests({233, 234, 200})
    script(g3.E, {99}, 0)
    build(g3)
    eq(g3.E.chest_quest_armed(), nil, "already owned: not armed")
    local g4 = game()
    g4.st.chests = S.chests({233, 234, 200})
    local n = script(g4.E, {99}, 0)
    build(g4)
    eq(g4.E.chest_quest_armed(), nil, "quest flag off: no roll and not armed")
    local g5 = game({dungeon = 6, floor = 5})
    g5.E.set_flag("quest_hint_cool", 1)
    g5.st.chests = S.chests({233, 234, 200})
    script(g5.E, {85}, 0)
    build(g5, 6, 5)
    eq(g5.E.chest_quest_armed(), nil, "Demon Shaft threshold is 85: 85 is not > 85")
    local g6 = game({dungeon = 6, floor = 5})
    g6.E.set_flag("quest_hint_cool", 1)
    g6.st.chests = S.chests({233, 234, 200})
    script(g6.E, {86}, 0)
    build(g6, 6, 5)
    eq(g6.E.chest_quest_armed(), 241, "86 arms the Magical Lamp (241)")
  end

  do -- holes: a missing slot (mimic / unused box) must not shift the later chests (index by chest.chest)
    local g = game()
    g.st.chests = S.chests({233, 234, 200, 201, 202, 203, 204, 205, 206, 207, 208}, {1})   -- slot 1 (the crystal chest) is absent
    script(g.E, {}, 0)
    build(g)
    local idx = {}
    for _, c in ipairs(g.st.chests_set.chests) do idx[#idx + 1] = c.index end
    table.sort(idx)
    -- first is the map, owning neither: window starts at slot 2, slots 2..9 (not 2..9 shifted by the hole)
    eq(table.concat(idx, ","), "2,3,4,5,6,7,8,9", "window is slots start..start+7 by real slot number")
  end

  do -- chests that are not there yet are retried; the call is not made twice
    local g = game()
    g.st.chests = {}
    script(g.E, {}, 0)
    build(g)
    eq(g.st.chests_set, nil, "no chests yet")
    g.st.chests = S.chests({233, 234, 200})
    g:tick(8)
    check(g.st.chests_set ~= nil, "set once the floor has chests")
    local n = #g:calls("chests_set")
    g:tick(30)
    eq(#g:calls("chests_set"), n, "not again")
  end

  do -- a chest feature missing its op is off
    local g = S.new_game(T, {unsupported = {"dungeons.chests_set"}})
    eq(#g.fake:logs_matching("chest_randomizer is off"), 1, "chest randomizer off without chests_set")
  end

  do -- tuning merge helper keeps other modules' fields
    local g = game()
    g.E.tuning_merge({run_speed = 1.2})
    g.E.tuning_merge({map_reveal = true})
    T.deep_eq(g.st.tuning, {run_speed = 1.2, map_reveal = true}, "E.tuning_merge sends the union")
  end

  -- Clown ----------------------------------------------------------------------------------------------------------
  local function clown_game(extra)
    local o = {context = "town", unsupported = {"dungeons.chests_set"}}
    for k, v in pairs(extra or {}) do o[k] = v end
    local g = S.new_game(T, o)
    g.fake:enter_dungeon(o.dungeon or 1, o.floor or 2)
    return g
  end

  do
    local g = clown_game()
    script(g.E, {60, 1, 10, 23}, 0)
    build(g, 1, 2)
    T.deep_eq(g.st.clown, {big = {265}, small = {225}}, "big roll 60 >= 50: weapon table [2] = 265; small 10: common table, index 23 = 225 (Sundew)")
    local g1 = clown_game()
    script(g1.E, {49, 0}, 0)
    build(g1, 1, 2)
    eq(g1.st.clown.big[1], 148, "roll 49 < 50: common big table [1] = 148")
    -- the index-23 carry-over: DBC's "small weapons" table IS the common small table
    local g2 = clown_game({dungeon = 0})
    script(g2.E, {0, 0, 99, 23}, 0)
    build(g2, 0, 2)
    eq(g2.st.clown.small[1], 224, "fresh session, DBC: index 23 still 224 (never written for dungeon 0)")
    local carry = clown_game({dungeon = 5, floor = 3})
    script(carry.E, {0, 0, 0, 23}, 0)
    build(carry, 5, 3)
    eq(carry.E.clown_small_table()[24], 230, "Gallery writes 230 (Flapping Duster)")
    carry.fake:enter_dungeon(0, 2)
    script(carry.E, {0, 0, 99, 23}, 0)
    build(carry, 0, 2)
    eq(carry.st.clown.small[1], 230, "quirk kept: DBC then reads the value the last dungeon wrote")
    carry.fake:enter_dungeon(6, 2)
    script(carry.E, {0, 0, 99, 23}, 0)
    build(carry, 6, 2)
    eq(carry.E.clown_small_table()[24], 230, "Demon Shaft does not write index 23")
  end

  do -- Chronicle 2: always the weapon table; clown on a new clown event; event floors skip
    local g = clown_game()
    g.E.chronicle2_owned = function() return true end
    script(g.E, {0, 0, 0, 0}, 0)
    build(g, 1, 2)
    eq(g.st.clown.big[1], 261, "Chronicle 2: even roll 0 takes the weapon table")
    eq(g.st.clown.small[1], 302, "...for the small box too")
    local g2 = clown_game()
    script(g2.E, {99, 0, 99, 0}, 0)
    build(g2, 1, 2)
    local n = #g2:calls("clown")
    g2:emit("game.dungeon.clown", {})
    eq(#g2:calls("clown"), n + 1, "a clown event rerolls")
    local g3 = clown_game({floor = 8})
    build(g3, 1, 8)
    eq(g3.st.clown, nil, "no clown table change on an event floor (Dungeon.cs:828)")
  end
end
