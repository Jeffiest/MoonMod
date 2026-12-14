-- RS-21 champion: roll, stats, scale, E11 fields, drop chain, key rule, arrival popup, back floor, event floors.
require("test_dungeon_support")
local S = package.loaded.enh_dev_support
return function(T)
  local check, eq = T.check, T.eq

  -- Scripted C# Random: next(n) pops the queue; an empty queue is a test failure (a roll that should not happen).
  local function script(E, values)
    local i, used = 0, {}
    E.rng.next = function(a, b)
      i = i + 1
      if values[i] == nil then error("unexpected random roll #" .. i) end
      used[#used + 1] = values[i]
      return values[i]
    end
    return function() return i end
  end

  local function floor_with(normal_ids, opts)
    opts = opts or {}
    local g = S.new_game(T, {context = "town", supports = {"ui.message_box"}, unsupported = {"dungeons.clown_rewards_set", "dungeons.chests_set"}})
    g.fake:enter_dungeon(opts.dungeon or 0, opts.floor or 2)
    local ms = {}
    for _, id in ipairs(normal_ids) do
      ms[#ms + 1] = g.fake:spawn_monster({native_model_id = id, hp = 50, exp = 10, money = 5, drop_item = opts.drops and opts.drops[#ms + 1]})
    end
    return g, ms
  end
  local function build(g, d, f) g:emit("game.dungeon.generated", {dungeon_id = d or 0, floor_id = f or 2, back_floor = false}) end

  do -- the champion: stats x3, size 1.5, E11 fields, key drop
    local g, ms = floor_with({1, 6, 35, 59, 1, 6})
    local E = g.E
    local rolls = script(E, {30, 2, 34})            -- spawn roll 30 (<= 30), slot 2, backfloor key roll 34 (< 35)
    build(g, 0, 2)
    g:tick(13)
    local m = ms[3]
    eq(m.max_hp, 150, "HP and max HP x3 (MiniBoss.cs:20)"); eq(m.hp, 150, "current HP x3")
    eq(m.exp, 30, "ABS (reward_exp) x3 (MiniBoss.cs:21)")
    eq(m.money, 15, "Gilda x3 (MiniBoss.cs:23)")
    eq(m.scale, 1.5, "size 1.5 (MiniBoss.cs:19)")
    eq(m.drop_item, 224, "35% roll: the dungeon's back-floor key (DBC 224)")
    local e = g.st.e11[g.fake:handle(m)]
    eq(e.item_resist, 10, "item resist 10 (MiniBoss.cs:22)"); eq(e.gold_drop_chance, 100, "drop chance 100 (MiniBoss.cs:24)")
    eq(e.anger_frames, 36000, "anger timer: 79 * 65536 frames in Enhanced (MiniBoss.cs:25, 106), the engine's 36000-frame limit here")
    eq(ms[1].max_hp, 50, "other enemies untouched")
    eq(g.E.enemy_scales[g.fake:handle(m)], 1.5, "the scale is recorded in E.enemy_scales")
    eq(rolls(), 3, "three rolls")
    check(g.E.champion.rolled and g.E.champion.slot == 2, "E.champion published")
    eq(g.fake:boxes()[1] and g.fake:boxes()[1].text, "A mysterious enemy lurks\naround. Be careful!", "arrival popup")
    eq(g.fake:boxes()[1].ms, 4000, "for 4000 ms")
  end

  do -- the 31%: 30 spawns, 31 does not
    local g = floor_with({1, 6, 35, 59, 1})
    local rolls = script(g.E, {31})
    build(g); g:tick(13)
    eq(g.E.champion.rolled, false, "roll 31 does not spawn (rnd.Next(100) <= 30)")
    eq(rolls(), 1, "and costs one roll")
    eq(#g.fake:boxes(), 0, "no popup")
  end

  do -- more than three normal enemies needed
    local g = floor_with({1, 6, 35})
    local rolls = script(g.E, {})
    build(g); g:tick(13)
    eq(rolls(), 0, "three normal enemies: no roll at all (Dungeon.cs:614-617)")
    local g2 = floor_with({1, 6, 35, 9, 9})                        -- two flying ones do not count
    local r2 = script(g2.E, {})
    build(g2); g2:tick(13)
    eq(r2(), 0, "flying enemies are not normal enemies")
  end

  do -- empty slot and flying slot: retry without the spawn roll
    local g, ms = floor_with({1, 6, 35, 59, 9, 1})                 -- slot 4 is a Hornet (9, flying)
    local rolls = script(g.E, {0, 4, 9, 4, 5, 99, 99, 99, 99, 0})  -- spawn, flying slot 4, empty slot 9, flying again, slot 5, items...
    build(g); g:tick(13)
    check(g.E.champion.rolled, "champion chosen after retries")
    eq(g.E.champion.slot, 5, "landed on the non-flying slot")
    eq(ms[6].max_hp, 150, "that enemy is the champion")
    eq(ms[5].max_hp, 50, "the flying enemy is not")
  end

  do -- the drop chain (MiniBoss.cs:113-147)
    local function drop(seq)
      local g, ms = floor_with({1, 6, 35, 59, 1}, {dungeon = 0, floor = 2})
      script(g.E, seq)
      build(g); g:tick(13)
      return ms[1].drop_item
    end
    eq(drop({0, 0, 35, 14, 2}), 262, "key fails (35), weapon (14 < 15): dbcFirstHalfWeapons[2] = 262")
    eq(drop({0, 0, 99, 99, 49, 29, 0}), 95, "attachment (49 < 50), lucky (29 < 30): gems[0] = 95")
    eq(drop({0, 0, 99, 99, 49, 30, 18}), 120, "attachment, unlucky (30): last of the 19 = 120")
    eq(drop({0, 0, 99, 99, 50, 29, 2}), 235, "item (50), lucky (29): 235")
    eq(drop({0, 0, 99, 99, 99, 99, 3}), 135, "item, unlucky: amulets[3] = 135")
    eq(drop({0, 0, 99, 15, 99, 0, 0}), 150, "weapon 15 is not < 15, attachment 99 fails, item lucky -> 150")
  end

  do -- weapon table follows the dungeon and half
    local g, ms = floor_with({1, 6, 35, 59, 1}, {dungeon = 0, floor = 9})
    script(g.E, {0, 0, 35, 0, 6})
    build(g, 0, 9); g:tick(13)
    eq(ms[1].drop_item, 304, "DBC floor 9 uses dbcSecondHalfWeapons[6] = 304")
  end

  do -- the key rule, fixed (D4): the key moves to a live non-flying enemy that is not the champion, never lost
    local g, ms = floor_with({1, 6, 35, 59, 1, 6}, {dungeon = 0, floor = 2, drops = {195}})
    script(g.E, {0, 0, 3, 99, 99, 99, 99, 0})
    build(g); g:tick(13)
    eq(ms[4].drop_item, 195, "the gate key (195) moves to the enemy the second roll picks")
    eq(ms[1].drop_item, 132, "the champion's own item replaces it")
    local g2, ms2 = floor_with({1, 6, 35, 59, 1, 6}, {dungeon = 0, floor = 2, drops = {195}})
    script(g2.E, {0, 0, 0, 3, 99, 99, 99, 99, 0})
    build(g2); g2:tick(13)
    eq(ms2[1].drop_item, 132, "champion has its own item")
    eq(ms2[4].drop_item, 195, "the roll that picks the champion itself is rejected and rolled again: the key is not lost")
    local g3, ms3 = floor_with({1, 6, 35, 59, 1, 9}, {dungeon = 0, floor = 2, drops = {195}})
    script(g3.E, {0, 0, 5, 9, 14, 2, 99, 99, 99, 99, 0})
    build(g3); g3:tick(13)
    eq(ms3[3].drop_item, 195, "a flying enemy (slot 5), an empty slot (9, 14) are rejected; slot 2 gets the key")
    eq(ms3[6].drop_item, nil, "the flying enemy has no key")
  end

  do -- event floor: nothing
    local g = floor_with({1, 6, 35, 59, 1}, {dungeon = 0, floor = 3})
    local rolls = script(g.E, {})
    build(g, 0, 3); g:tick(10)
    eq(rolls(), 0, "no champion on an event floor")
  end

  do -- back floor clears the roll flag; the champion is not rolled again
    local g = floor_with({1, 6, 35, 59, 1})
    script(g.E, {0, 0, 35, 0, 0})
    build(g); g:tick(13)
    check(g.E.champion.rolled, "rolled")
    g:emit("game.dungeon.generated", {dungeon_id = 0, floor_id = 2, back_floor = true})
    check(g.E.champion.rolled, "the back floor being built at floor load changes nothing")
    g.st.on_back = true; g:tick(30)
    eq(g.E.champion.rolled, false, "entering the back floor resets rolled (Dungeon.cs:1253)")
  end

  do -- popup waits for the HUD (walking), at most 8 s
    local g = floor_with({1, 6, 35, 59, 1})
    g.st.walking = false
    script(g.E, {0, 0, 35, 0, 0})
    build(g); g:tick(13)
    g:tick(60)
    eq(#g.fake:boxes(), 0, "no popup while the HUD is hidden")
    g.st.walking = true; g:tick(13)
    eq(#g.fake:boxes(), 1, "popup once play starts")
    local g2 = floor_with({1, 6, 35, 59, 1})
    g2.st.walking = false
    script(g2.E, {0, 0, 35, 0, 0})
    build(g2); g2:tick(13); g2:tick(490)
    eq(#g2.fake:boxes(), 1, "after 8 s it shows anyway (MiniBossMessage ms < 8000)")
  end

  do -- an engine without the E11 fields still gets the stat changes, one warning
    local g, ms = floor_with({1, 6, 35, 59, 1})
    local base = g.game.entities.set_stats
    g.fake:define_op("entities.set_stats", function(a)
      if a.item_resist or a.anger_frames then return nil, {code = "invalid_argument", message = "unsupported field"} end
      return base(a)
    end)
    script(g.E, {0, 0, 35, 0, 0})
    build(g); g:tick(13)
    eq(ms[1].max_hp, 150, "HP still x3")
    eq(#g.fake:logs_matching("item_resist / gold_drop_chance refused"), 1, "one warning for the resistance call")
    eq(#g.fake:logs_matching("anger_frames refused"), 1, "one warning for the anger call")
  end

  do -- enemy values are bounded by the engine's limits
    local g, ms = floor_with({1, 6, 35, 59, 1})
    ms[1].exp = 20000
    script(g.E, {0, 0, 35, 0, 0})
    build(g); g:tick(13)
    eq(ms[1].exp, 32767, "reward_exp is capped at the engine's 32767")
  end

  do -- weapon table helper
    local g = S.new_game(T, {})
    eq(g.E.weapon_table(0, 8)[1], 259, "floor 8 is still the first half"); eq(#g.E.weapon_table(0, 9), 7, "floor 9 is the second half")
    eq(#g.E.weapon_table(5, 30), 14, "Gallery: one table"); check(g.E.weapon_table(9, 1) == nil, "unknown dungeon: nil")
  end
end
