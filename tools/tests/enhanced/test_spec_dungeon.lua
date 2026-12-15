-- Conformance tests for the dungeon side of the Enhanced port, written from the ORIGINAL C# only
-- (DarkCloud-Enhanced "Dark Cloud Improved Version": MiniBoss.cs, Dungeon.cs, CustomChests.cs, CheatCodes.cs).
-- Every check names the C# file:line it checks. Expected values are taken from the C#, never from the port.
-- Randomness: E.rng.next and math.random are stubbed so a roll's answer depends on its RANGE (C# Next(n)); every range a
-- feature asks for is logged, so a check can also assert that a roll was made with the C# range.
-- Port interfaces assumed (from the harness, ENGINE_OPS.md and the builders' test helpers, not from feature code):
--   events game.dungeon.generated {dungeon_id, floor_id, back_floor}, game.item_used {item_no, native}, game.dungeon.clown;
--   ops dungeons.chests_get / chests_set {back_floor, chests = {{index, item, large, trap}}}, dungeons.clown_rewards_set
--   {big = {ids}, small = {ids}}, dungeons.deepest_floor_set {dungeon, floor}, dungeons.leave, entities.set_stats E11
--   fields (item_resist, gold_drop_chance), combat.register_player_formula (God Mode), items.attachment_give;
--   E.chronicle2_owned(), E.pad.KEY[button], flags quest_hint_laura / quest_hint_cool, samba_progress / samba_done,
--   mayor_sub / mayor_floor / mayor_ally, cheats_used; test_dungeon_support's world.get().walking (false = paused) and
--   player.state().motion.
require("test_dungeon_support")
local S = package.loaded.enh_dev_support

return function(T)
  local check, eq = T.check, T.eq

  -- C# tables, transcribed mechanically from CustomChests.cs by a script (line numbers and lengths in the comments).
  local CC = {
    dbcFirstHalfItems = {145, 146, 147, 148, 148, 155, 149, 159, 181, 178, 150, 151, 151, 224, 199, 197, 186, 187, 188, 189, 190, 152, 153, 177, 177, 177, 174, 224, 155, 175, 177, 175, 174, 91, 92, 93, 94, 81, 82, 83, 84, 85, 112, 117, 114, 224, 135, 161, 162, 163, 164, 165, 166, 167, 168, 169, 170}, -- CustomChests.cs:12 (57)
    dbcSecondfHalfItems = {145, 146, 147, 148, 148, 155, 149, 159, 181, 178, 150, 151, 151, 224, 199, 197, 186, 187, 188, 189, 190, 152, 153, 177, 177, 224, 174, 176, 155, 175, 91, 92, 93, 94, 81, 82, 83, 84, 85, 111, 119, 120, 224, 135, 161, 162, 163, 164, 165, 166, 167, 168, 169, 170}, -- CustomChests.cs:13 (54)
    wiseowlFirstHalfItems = {177, 177, 175, 176, 174, 181, 178, 148, 155, 149, 145, 146, 147, 159, 199, 197, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91, 92, 93, 94, 81, 82, 83, 84, 85, 160, 160, 225, 225, 150, 178, 225, 225, 225, 225, 150, 151, 151, 152, 153, 154, 132, 133, 134, 135, 235, 166, 167, 168, 169, 170, 148}, -- CustomChests.cs:14 (62)
    wiseowlSecondHalfItems = {177, 177, 175, 176, 174, 181, 178, 148, 155, 149, 145, 146, 147, 159, 199, 197, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91, 92, 93, 94, 81, 82, 83, 84, 85, 150, 178, 225, 225, 225, 225, 150, 151, 151, 152, 153, 154, 132, 133, 134, 135, 235, 166, 167, 168, 169, 170, 148}, -- CustomChests.cs:15 (58)
    shipwreckFirstHalfItems = {177, 177, 175, 176, 174, 178, 181, 235, 148, 155, 149, 145, 146, 147, 159, 150, 151, 151, 152, 153, 166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91, 92, 93, 94, 81, 82, 83, 84, 85, 226, 226, 245, 132, 133, 134, 135, 148}, -- CustomChests.cs:16 (56)
    shipwreckSecondHalfItems = {177, 177, 175, 176, 174, 178, 181, 235, 148, 155, 149, 145, 146, 147, 159, 150, 151, 151, 152, 153, 166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91, 92, 93, 94, 81, 82, 83, 84, 85, 226, 226, 245, 132, 133, 134, 135, 148}, -- CustomChests.cs:17 (56)
    sunmoonFirstHalfItems = {177, 177, 175, 176, 174, 181, 178, 235, 228, 155, 149, 145, 146, 147, 159, 150, 151, 228, 152, 153, 166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91, 92, 93, 94, 81, 82, 83, 84, 85, 228, 132, 133, 134, 135}, -- CustomChests.cs:18 (53)
    sunmoonSecondHalfItems = {177, 177, 175, 176, 174, 181, 178, 235, 228, 155, 149, 145, 146, 147, 159, 150, 151, 228, 152, 153, 166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91, 92, 93, 94, 81, 82, 83, 84, 85, 228, 132, 133, 134, 135}, -- CustomChests.cs:19 (53)
    moonseaFirstHalfItems = {177, 177, 175, 176, 174, 181, 178, 235, 229, 155, 149, 145, 146, 147, 159, 150, 151, 229, 152, 153, 166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91, 92, 93, 94, 81, 82, 83, 84, 85, 229, 132, 133, 134, 135}, -- CustomChests.cs:20 (53)
    moonseaSecondHalfItems = {177, 177, 175, 176, 174, 181, 178, 235, 229, 155, 149, 145, 146, 147, 159, 150, 151, 229, 152, 153, 166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91, 92, 93, 94, 81, 82, 83, 84, 85, 229, 132, 133, 134, 135}, -- CustomChests.cs:21 (53)
    galleryItems = {177, 177, 175, 176, 174, 181, 178, 235, 155, 149, 145, 146, 147, 159, 150, 151, 230, 152, 153, 166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91, 92, 93, 94, 81, 82, 83, 84, 85, 230, 132, 133, 134, 135, 230}, -- CustomChests.cs:22 (53)
    demonshaftItems = {177, 177, 175, 176, 174, 231, 178, 235, 155, 149, 145, 146, 147, 159, 150, 231, 151, 152, 153, 166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 231, 231, 231, 94, 81, 82, 83, 84, 85, 91, 132, 133, 134, 135}, -- CustomChests.cs:23 (52)
    dbcFirstHalfWeapons = {259, 260, 262, 290}, -- CustomChests.cs:25 (4)
    dbcSecondHalfWeapons = {259, 260, 262, 270, 290, 301, 304}, -- CustomChests.cs:26 (7)
    wiseowlFirstHalfWeapons = {264, 270, 283, 284, 286, 291, 301, 303, 304}, -- CustomChests.cs:27 (9)
    wiseowlSecondHalfWeapons = {264, 270, 283, 284, 286, 291, 301, 303, 304, 316, 321, 328}, -- CustomChests.cs:28 (12)
    shipwreckFirstHalfWeapons = {261, 265, 282, 284, 286, 302, 305, 316, 319, 327, 328}, -- CustomChests.cs:29 (11)
    shipwreckSecondHalfWeapons = {261, 265, 282, 284, 286, 302, 305, 319, 327, 328, 333, 335, 343}, -- CustomChests.cs:30 (13)
    sunmoonFirstHalfWeapons = {263, 272, 282, 288, 293, 306, 318, 334, 337, 344}, -- CustomChests.cs:31 (10)
    sunmoonSecondHalfWeapons = {263, 272, 282, 288, 293, 306, 318, 334, 337, 344, 349, 350, 359}, -- CustomChests.cs:32 (13)
    moonseaFirstHalfWeapons = {272, 288, 281, 307, 322, 334, 344, 351, 352, 353}, -- CustomChests.cs:33 (10)
    moonseaSecondHalfWeapons = {272, 288, 281, 307, 322, 334, 344, 351, 352, 353, 365, 374}, -- CustomChests.cs:34 (12)
    galleryWeapons = {274, 281, 285, 292, 294, 308, 322, 336, 338, 339, 354, 360, 368, 375}, -- CustomChests.cs:35 (14)
    demonshaftWeapons = {276, 273, 275, 281, 285, 309, 311, 323, 325, 340, 338, 355, 359, 370, 371}, -- CustomChests.cs:36 (15)
    BackfloorItems = {91, 92, 93, 94, 81, 82, 83, 84, 85, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 161, 162, 163, 164, 165, 150, 151, 152, 153, 154, 132, 133, 134, 135, 235, 166, 167, 168, 169, 170, 178}, -- CustomChests.cs:39 (52)
    clownCommonBigTable = {148, 155, 149, 146, 147, 132, 133, 134, 135}, -- CustomChests.cs:41 (9)
    clownCommonSmallTable = {91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 186, 187, 188, 189, 190, 197, 199, 224}, -- CustomChests.cs:42 (24)
    dbcFirstHalfClownBigWeapons = {264, 270, 283, 291}, -- CustomChests.cs:52 (4)
    dbcSecondHalfClownBigWeapons = {264, 283, 291}, -- CustomChests.cs:53 (3)
    dbcSecondHalfClownSmallWeapons = {303, 303}, -- CustomChests.cs:54 (2)
    wiseowlFirstHalfClownBigWeapons = {261, 265, 286}, -- CustomChests.cs:55 (3)
    wiseowlFirstHalfClownSmallWeapons = {302, 305}, -- CustomChests.cs:56 (2)
    wiseowlSecondHalfClownBigWeapons = {261, 265, 286, 319, 320, 327}, -- CustomChests.cs:57 (6)
    wiseowlSecondHalfClownSmallWeapons = {302, 305}, -- CustomChests.cs:58 (2)
    shipwreckFirstHalfClownBigWeapons = {263, 288, 293, 318, 327}, -- CustomChests.cs:59 (5)
    shipwreckFirstHalfClownSmallWeapons = {302, 306}, -- CustomChests.cs:60 (2)
    shipwreckSecondHalfClownBigWeapons = {263, 288, 293, 318, 327}, -- CustomChests.cs:61 (5)
    shipwreckSecondHalfClownSmallWeapons = {302, 306, 334, 337, 344}, -- CustomChests.cs:62 (5)
    sunmoonFirstHalfClownBigWeapons = {272, 288, 322}, -- CustomChests.cs:63 (3)
    sunmoonFirstHalfClownSmallWeapons = {307, 334, 344}, -- CustomChests.cs:64 (3)
    sunmoonSecondHalfClownBigWeapons = {272, 288, 322, 351, 352, 353}, -- CustomChests.cs:65 (6)
    sunmoonSecondHalfClownSmallWeapons = {307, 334, 344}, -- CustomChests.cs:66 (3)
    moonseaFirstHalfClownBigWeapons = {274, 285, 292, 294, 323, 354, 360}, -- CustomChests.cs:67 (7)
    moonseaFirstHalfClownSmallWeapons = {308, 312, 336, 338, 339}, -- CustomChests.cs:68 (5)
    moonseaSecondHalfClownBigWeapons = {274, 285, 292, 294, 323, 354, 360}, -- CustomChests.cs:69 (7)
    moonseaSecondHalfClownSmallWeapons = {308, 312, 336, 338, 339, 368, 375}, -- CustomChests.cs:70 (7)
    galleryClownBigWeapons = {276, 273, 294, 285, 323, 355}, -- CustomChests.cs:71 (6)
    galleryClownSmallWeapons = {312, 336, 338, 339, 369, 370, 371}, -- CustomChests.cs:72 (7)
    demonshaftClownBigWeapons = {295, 296, 297, 324, 356, 357}, -- CustomChests.cs:73 (6)
    demonshaftClownSmallWeapons = {309, 340, 341, 372, 373}, -- CustomChests.cs:74 (5)
  }
  local function last(t) return t[#t] end

  local real_random = math.random
  local function case(name, fn)
    local ok, err = xpcall(fn, debug.traceback)
    math.random = real_random
    if not ok then T.check(false, name .. ": ERROR " .. tostring(err)) end
  end

  -- Range-keyed C# Random: map[n] is a value, a list consumed in order, or a function(n); missing -> default (0).
  -- A value >= n is clamped to n - 1, so a default of 1e9 means "the last index of whatever table is rolled".
  local function rng(E, map, default)
    local R = {log = {}}
    local pos = {}
    local function pick(n)
      R.log[#R.log + 1] = n
      local v = map and map[n]
      if type(v) == "table" then pos[n] = (pos[n] or 0) + 1; v = v[pos[n]] end
      if type(v) == "function" then v = v(n) end
      if v == nil then v = default or 0 end
      if n > 0 and v >= n then v = n - 1 end
      return v
    end
    E.rng.next = function(a, b) if b == nil then return pick(a) end return a + pick(b - a) end
    math.random = function(lo, hi)
      if lo == nil then return 0 end
      if hi == nil then return 1 + pick(lo) end
      return lo + pick(hi - lo + 1)
    end
    function R.count(n) local c = 0; for _, x in ipairs(R.log) do if x == n then c = c + 1 end end; return c end
    return R
  end

  local function new(opts)
    opts = opts or {}
    local o = {context = "town", supports = {"ui.message_box"}}
    for k, v in pairs(opts) do o[k] = v end
    return S.new_game(T, o)
  end
  local function gen(g, d, f, back, ticks)
    g:emit("game.dungeon.generated", {dungeon_id = d, floor_id = f, back_floor = back or false})
    g:tick(ticks or 30)
  end
  local function box_texts(g)
    local t = {}
    for _, b in ipairs(g.fake:boxes()) do t[#t + 1] = b.text end
    for _, n in ipairs(g.fake:notices()) do t[#t + 1] = n end
    return t
  end
  local function box(g, text)
    for _, b in ipairs(g.fake:boxes()) do if b.text == text then return b end end
    return nil
  end
  local function count_text(g, pat)
    local c = 0
    for _, t in ipairs(box_texts(g)) do if t:find(pat, 1, true) then c = c + 1 end end
    return c
  end

  -- =================================================================================================================
  -- Champion (MiniBoss.cs, Dungeon.cs:572-624)
  -- =================================================================================================================
  local function champ_floor(ids, d, f)
    local g = new({unsupported = {"dungeons.clown_rewards_set", "dungeons.chests_set"}})
    g.fake:enter_dungeon(d or 0, f or 2)
    local ms = {}
    for i, id in ipairs(ids) do ms[i] = g.fake:spawn_monster({native_model_id = id, hp = 40, max_hp = 40, exp = 7, money = 11}) end
    return g, ms
  end
  local NORMAL5 = {1, 3, 5, 6, 7}   -- Master Jacket, Skeleton Soldier, Statue, Dasher, Werewolf (Enemies.cs:196-200)

  case("champion stats", function()
    local g, ms = champ_floor(NORMAL5)
    local R = rng(g.E, {[100] = {30, 99, 99, 99, 99}, [15] = {2}, [4] = {3}})
    gen(g, 0, 2)
    local m = ms[3]
    eq(m.max_hp, 120, "MiniBoss.cs:101 champion max HP = start HP x3")
    eq(m.hp, 120, "MiniBoss.cs:100 champion HP x3")
    eq(m.exp, 21, "MiniBoss.cs:102 ABS x3")
    eq(m.money, 33, "MiniBoss.cs:104 Gilda x3")
    eq(m.scale, 1.5, "MiniBoss.cs:97-99 size 1.5")
    local e = g.st.e11[g.fake:handle(m)] or {}
    eq(e.item_resist, 10, "MiniBoss.cs:103 item resistance 10")
    eq(e.gold_drop_chance, 100, "MiniBoss.cs:105 drop chance 100")
    eq(ms[1].max_hp, 40, "MiniBoss.cs:57 only the picked enemy changes")
    eq(R.count(15), 1, "MiniBoss.cs:57 the enemy is picked with Next(15) (Enemies.cs:173: 15 floor slots)")
    eq(m.drop_item, 135, "MiniBoss.cs:142 item branch, unlucky: itemTableUnlucky[3] = 135")
    local b = box(g, "A mysterious enemy lurks\naround. Be careful!")
    check(b ~= nil, "Dungeon.cs:693 champion warning popup text")
    eq(b and b.ms, 4000, "Dungeon.cs:693 popup shown for 4000 ms")
  end)

  case("champion spawn roll <= 30", function()
    local g, ms = champ_floor(NORMAL5)
    rng(g.E, {[100] = {31}})
    gen(g, 0, 2)
    local any = false
    for _, m in ipairs(ms) do if m.max_hp ~= 40 then any = true end end
    check(not any, "MiniBoss.cs:48 Next(100) = 31 is not <= 30: no champion")
    eq(#box_texts(g), 0, "MiniBoss.cs:155 no warning popup")
    local g2, ms2 = champ_floor(NORMAL5)
    local R2 = rng(g2.E, {[100] = {30, 99, 99, 99, 99}, [15] = {0}})
    gen(g2, 0, 2)
    eq(ms2[1].max_hp, 120, "MiniBoss.cs:48 Next(100) = 30 spawns (31% chance)")
    check(R2.log[1] == 100, "MiniBoss.cs:48 the first roll of the floor is the Next(100) spawn roll")
  end)

  case("champion needs more than 3 normal enemies", function()
    local g = champ_floor({1, 3, 5, 9, 21, 42})        -- 3 normal + Hornet, Witch Hellza, Ghost (flying)
    local R = rng(g.E, {[100] = {0}})
    gen(g, 0, 2)
    eq(R.count(100), 0, "Dungeon.cs:617 three normal enemies (flying ones do not count): no spawn roll")
    local g2, ms2 = champ_floor({1, 3, 5, 6, 9})
    local R2 = rng(g2.E, {[100] = {0, 99, 99, 99, 99}, [15] = {1}})
    gen(g2, 0, 2)
    eq(ms2[2].max_hp, 120, "Dungeon.cs:617 four normal enemies: the champion is rolled")
  end)

  case("champion flying and empty-slot retries", function()
    local g, ms = champ_floor({9, 1, 3, 5, 6})          -- slot 0 is a Hornet (Enemies.cs:287)
    local R = rng(g.E, {[100] = {0, 99, 99, 99, 99}, [15] = {0, 12, 1}})
    gen(g, 0, 2)
    eq(ms[1].max_hp, 40, "MiniBoss.cs:63 a flying enemy is never the champion")
    eq(ms[2].max_hp, 120, "MiniBoss.cs:150,153 retries (flying slot 0, empty slot 12) land on slot 1")
    eq(R.count(15), 3, "MiniBoss.cs:57 three Next(15) picks")
    eq(R.count(100), 5, "MiniBoss.cs:150 retries skip the spawn roll: 1 spawn roll + 4 drop-chain rolls")
  end)

  case("champion drop chain", function()
    local function drop(d, f, seq, idx)
      local g, ms = champ_floor(NORMAL5, d, f)
      local map = {[100] = seq, [15] = {0}}
      for n, v in pairs(idx or {}) do map[n] = v end
      local R = rng(g.E, map, 1e9)
      gen(g, d, f)
      return ms[1].drop_item, R
    end
    local keys = {[0] = 224, 225, 226, 228, 229, 230, 231}
    for d, key in pairs(keys) do
      eq((drop(d, 2, {0, 34})), key, "MiniBoss.cs:114 + Dungeon.cs:421-447 Next(100) = 34 < 35: back-floor key of dungeon " .. d)
    end
    local v, R = drop(0, 2, {0, 35, 14})
    eq(v, last(CC.dbcFirstHalfWeapons), "MiniBoss.cs:124-127 key fails at 35, weapon at 14 < 15: DBC first-half weapon table")
    check(R.count(4) >= 1, "MiniBoss.cs:127 weapon picked with Next(4) = dbcFirstHalfWeapons length")
    eq((drop(0, 9, {0, 35, 14})), last(CC.dbcSecondHalfWeapons), "MiniBoss.cs:111 + CustomChests.cs:112 DBC floor 9: second-half weapons")
    eq((drop(5, 2, {0, 35, 0})), last(CC.galleryWeapons), "MiniBoss.cs:111 Gallery weapon table")
    eq((drop(0, 2, {0, 35, 15, 49, 29}, {[12] = {11}})), 106, "MiniBoss.cs:131-134 weapon 15 fails, attachment 49 < 50, lucky 29 < 30: gems[11] = 106")
    eq((drop(0, 2, {0, 35, 15, 49, 30}, {[19] = {0}})), 81, "MiniBoss.cs:135 unlucky attachment (30): table[0] = 81")
    eq((drop(0, 2, {0, 35, 15, 49, 30}, {[19] = {18}})), 120, "MiniBoss.cs:32-34 unlucky attachment table has 19 entries, last 120")
    eq((drop(0, 2, {0, 35, 15, 50, 29}, {[3] = {2}})), 235, "MiniBoss.cs:141 attachment 50 fails, lucky item (29): {150,178,235}[2] = 235")
    eq((drop(0, 2, {0, 35, 15, 50, 29}, {[3] = {1}})), 178, "MiniBoss.cs:35 lucky item table [1] = 178")
    eq((drop(0, 2, {0, 35, 15, 50, 30}, {[4] = {0}})), 132, "MiniBoss.cs:142 unlucky item (30): amulets[0] = 132")
  end)

  case("champion not on event floors or back floors", function()
    for d, f in pairs({[0] = 3, [1] = 8, [5] = 24}) do
      local g = champ_floor(NORMAL5, d, f)
      local R = rng(g.E, {[100] = {0}})
      gen(g, d, f)
      eq(R.count(15), 0, "Dungeon.cs:312 + 451-482 event floor " .. d .. ":" .. f .. " gets no champion")
    end
    local g, ms = champ_floor(NORMAL5, 0, 2)
    rng(g.E, {[100] = {0}})
    gen(g, 0, 2, true)
    local any = false
    for _, m in ipairs(ms) do if m.max_hp ~= 40 then any = true end end
    check(not any, "Dungeon.cs:296 a back floor keeps the floor number, so no new champion roll there")
  end)

  -- =================================================================================================================
  -- Chests (CustomChests.cs:137-577)
  -- =================================================================================================================
  local function chest_game(d, f, ids, extra)
    local o = {unsupported = {"dungeons.clown_rewards_set"}}
    for k, v in pairs(extra or {}) do o[k] = v end
    local g = new(o)
    g.fake:enter_dungeon(d, f)
    g.st.chests = S.chests(ids)
    return g
  end
  -- keyed by 1-based position: the engine's chest numbers are 0-based slots (chests_get .chest), so index + 1
  local function set_by_index(g, which)
    local t = {}
    local set = which and (g.st.sets or {})[which] or (not which and (g.st.sets or {}).front) or {}
    for _, c in ipairs(set.chests or {}) do t[c.index + 1] = c end
    return t
  end
  local function c2(g) g.E.chronicle2_owned = function() return true end end

  case("chest item/weapon odds per dungeon", function()
    for _, df in ipairs({{0, 2}, {3, 2}, {6, 10}}) do
      local d, f = df[1], df[2]
      local g = chest_game(d, f, {233, 234, 200, 201})
      local R = rng(g.E, {[1000] = {879 + 15 * d, 880 + 15 * d}})
      gen(g, d, f)
      local c = set_by_index(g)
      eq(c[3] and c[3].large, false, "CustomChests.cs:364-366,442 dungeon " .. d .. ": Next(1000) = " .. (879 + 15 * d) .. " < 880+15d is an item chest")
      eq(c[4] and c[4].large, true, "CustomChests.cs:442,464 dungeon " .. d .. ": " .. (880 + 15 * d) .. " is a weapon (big) chest")
      check(R.count(1000) >= 2, "CustomChests.cs:440 chest size rolled with Next(1000)")
    end
  end)

  case("chest odds with Chronicle 2", function()
    for _, df in ipairs({{0, 2, 760}, {6, 10, 940}}) do
      local d, f, b = df[1], df[2], df[3]
      local g = chest_game(d, f, {233, 234, 200, 201})
      c2(g)
      rng(g.E, {[1000] = {b - 1, b}})
      gen(g, d, f)
      local c = set_by_index(g)
      eq(c[3] and c[3].large, false, "CustomChests.cs:368-372 Chronicle 2, dungeon " .. d .. ": item threshold 2(880+15d)-1000 = " .. b .. ", " .. (b - 1) .. " is an item")
      eq(c[4] and c[4].large, true, "CustomChests.cs:368-372 Chronicle 2: " .. b .. " is a weapon chest")
    end
  end)

  case("chest weapon roll, trap roll", function()
    local g = chest_game(0, 2, {233, 234, 200})
    local R = rng(g.E, {[1000] = {999}, [4] = {1}, [6] = {4}})
    gen(g, 0, 2)
    local c = set_by_index(g)[3] or {}
    eq(c.item, CC.dbcFirstHalfWeapons[2], "CustomChests.cs:466-467 weapon chest: dbcFirstHalfWeapons[Next(4)]")
    eq(c.trap, 4, "CustomChests.cs:476 big chest trap = Next(6)")
    check(R.count(6) >= 1, "CustomChests.cs:476 trap rolled with Next(6)")
  end)

  case("chest half thresholds per dungeon", function()
    local rows = {
      {0, 8, CC.dbcFirstHalfWeapons, CC.dbcFirstHalfItems, "CustomChests.cs:147"},
      {0, 9, CC.dbcSecondHalfWeapons, CC.dbcSecondfHalfItems, "CustomChests.cs:158"},
      {1, 9, CC.wiseowlFirstHalfWeapons, CC.wiseowlFirstHalfItems, "CustomChests.cs:178"},
      {1, 10, CC.wiseowlSecondHalfWeapons, CC.wiseowlSecondHalfItems, "CustomChests.cs:190"},
      {2, 9, CC.shipwreckFirstHalfWeapons, CC.shipwreckFirstHalfItems, "CustomChests.cs:210"},
      {2, 10, CC.shipwreckSecondHalfWeapons, CC.shipwreckSecondHalfItems, "CustomChests.cs:222"},
      {3, 9, CC.sunmoonFirstHalfWeapons, CC.sunmoonFirstHalfItems, "CustomChests.cs:242"},
      {3, 10, CC.sunmoonSecondHalfWeapons, CC.sunmoonSecondHalfItems, "CustomChests.cs:254"},
      {4, 8, CC.moonseaFirstHalfWeapons, CC.moonseaFirstHalfItems, "CustomChests.cs:274"},
      {4, 9, CC.moonseaSecondHalfWeapons, CC.moonseaSecondHalfItems, "CustomChests.cs:286"},
      {5, 20, CC.galleryWeapons, CC.galleryItems, "CustomChests.cs:302"},
      {6, 60, CC.demonshaftWeapons, CC.demonshaftItems, "CustomChests.cs:329-344"},
    }
    for _, r in ipairs(rows) do
      local d, f, wt, it, ref = r[1], r[2], r[3], r[4], r[5]
      local g = chest_game(d, f, {233, 234, 200, 201})
      local R = rng(g.E, {[1000] = {999, 0}, [#it] = {#it - 1}}, 1e9)
      gen(g, d, f)
      local c = set_by_index(g)
      eq(c[3] and c[3].item, last(wt), ref .. " dungeon " .. d .. " floor " .. f .. ": weapon table (last entry)")
      check(R.count(#wt) >= 1, ref .. " dungeon " .. d .. " floor " .. f .. ": weapon rolled over its " .. #wt .. " entries")
      eq(c[4] and c[4].item, last(it), ref .. " dungeon " .. d .. " floor " .. f .. ": item table (last entry)")
      check(R.count(#it) >= 1, ref .. " dungeon " .. d .. " floor " .. f .. ": item rolled over its " .. #it .. " entries")
    end
  end)

  case("Demon Shaft index 5 swap at floor 49", function()
    local idx5 = {}
    for _, f in ipairs({49, 50}) do
      local g = chest_game(6, f, {233, 234, 200})
      rng(g.E, {[1000] = {0}, [#CC.demonshaftItems] = {5}})
      gen(g, 6, f)
      idx5[f] = (set_by_index(g)[3] or {}).item
    end
    eq(idx5[49], 231, "CustomChests.cs:329-331 Demon Shaft floor 49: demonshaftItems[5] = 231 (Crystal Eyeball)")
    eq(idx5[50], 181, "CustomChests.cs:343 Demon Shaft floor 50: demonshaftItems[5] = 181")
  end)

  local function powerup_index(t) for i, v in ipairs(t) do if v == 178 then return i - 1 end end end

  case("Powerup Powder reroll gates, front floor", function()
    local n, p = #CC.dbcFirstHalfItems, powerup_index(CC.dbcFirstHalfItems)
    local g = chest_game(0, 2, {233, 234, 200})
    local R = rng(g.E, {[1000] = {0}, [n] = {p, 0}, [100] = {79}})
    gen(g, 0, 2)
    eq((set_by_index(g)[3] or {}).item, CC.dbcFirstHalfItems[1], "CustomChests.cs:447-453 Powerup Powder, Next(100) = 79 < 80: rerolled once")
    local g2 = chest_game(0, 2, {233, 234, 200})
    rng(g2.E, {[1000] = {0}, [n] = {p, 0}, [100] = {80}})
    gen(g2, 0, 2)
    eq((set_by_index(g2)[3] or {}).item, 178, "CustomChests.cs:450 Next(100) = 80: Powerup Powder kept")
    local g3 = chest_game(0, 2, {233, 234, 200})
    c2(g3)
    local R3 = rng(g3.E, {[1000] = {0}, [n] = {p, 0}, [100] = {0}})
    gen(g3, 0, 2)
    eq((set_by_index(g3)[3] or {}).item, 178, "CustomChests.cs:447 with Chronicle 2 the front-floor Powerup Powder is never rerolled")
    eq(R3.count(100), 0, "CustomChests.cs:447 ...and no reroll roll is drawn")
  end)

  -- A floor whose front chests are the usual ones and whose back chests (chests_get{back_floor=true}) are back_ids.
  local function back_game(d, f, back_ids, holes)
    local g = chest_game(d, f, {233, 234, 200})
    g.st.back_chests = S.chests(back_ids, holes)
    return g
  end

  case("back floor chests", function()
    local nb = #CC.BackfloorItems
    eq(nb, 52, "CustomChests.cs:39 back-floor item table has 52 entries")
    local g = back_game(0, 2, {200, 201, 202, 203, 204, 205, 206, 207})
    c2(g)
    local R = rng(g.E, {[1000] = {0}, [nb] = {51, 0}, [100] = {79}})
    gen(g, 0, 2)
    local set = g.st.sets.back or {}
    eq(set.back_floor, true, "CustomChests.cs:495 back-floor chests are written")
    eq(#(set.chests or {}), 7, "CustomChests.cs:499 seven back-floor chests")
    eq((set_by_index(g, "back")[1] or {}).item, CC.BackfloorItems[1], "CustomChests.cs:512-518 back floor rerolls Powerup Powder (79 < 80) even with Chronicle 2")
    local g2 = back_game(0, 9, {200})
    rng(g2.E, {[1000] = {999}}, 1e9)
    gen(g2, 0, 9)
    eq((set_by_index(g2, "back")[1] or {}).item, last(CC.dbcSecondHalfWeapons), "CustomChests.cs:542-543 back-floor weapon chests use the floor's weapon table")
    eq((set_by_index(g2, "back")[1] or {}).large, true, "CustomChests.cs:547 back-floor weapon chest is big")
  end)

  case("mimic chests", function()
    local g = chest_game(0, 2, {233, 234, 40, 200})
    rng(g.E, {[1000] = {0, 999}})
    gen(g, 0, 2)
    local c = set_by_index(g)
    check(c[3] == nil, "CustomChests.cs:438 a chest holding id <= 40 is a mimic and is left alone")
    eq(c[4] and c[4].large, false, "CustomChests.cs:438-440 front floor: the mimic draws no size roll (the next chest gets the first one)")
    local g2 = back_game(0, 2, {30, 200})
    rng(g2.E, {[1000] = {999, 0}})
    gen(g2, 0, 2)
    local b = set_by_index(g2, "back")
    check(b[1] == nil, "CustomChests.cs:505 back-floor mimic left alone")
    eq(b[2] and b[2].large, false, "CustomChests.cs:501-503 back floor draws Next(1000) BEFORE the mimic check, so the mimic uses up 999")
  end)

  case("first chest: map, crystal and key", function()
    local function idx(g) local t = {}; for i in pairs(set_by_index(g)) do t[#t + 1] = i end; table.sort(t); return table.concat(t, ",") end
    local g = chest_game(0, 2, {233, 234, 200, 201, 202, 203, 204, 205, 206, 207, 208})
    rng(g.E, {}, 0); gen(g, 0, 2)
    eq(idx(g), "3,4,5,6,7,8,9,10", "CustomChests.cs:390 first chest 233, no Map/Crystal: offset 0x80, eight chests from the third")
    local g2 = chest_game(0, 2, {199, 233, 234, 200, 201, 202, 203, 204, 205, 206, 207, 208})
    rng(g2.E, {}, 0); gen(g2, 0, 2)
    eq(idx(g2), "4,5,6,7,8,9,10,11", "CustomChests.cs:401 first chest not 233, no Map/Crystal: offset 0xC0")
    local g3 = chest_game(0, 2, {233, 234, 200, 201, 202, 203, 204, 205, 206})
    g3.fake:give_bag(233, 1)
    rng(g3.E, {}, 0); gen(g3, 0, 2)
    eq(idx(g3), "1,3,4,5,6,7,8", "CustomChests.cs:386,413-428 Map owned: from chest 1, chest 2 (crystal) kept while the Crystal is not owned")
    local g4 = chest_game(0, 2, {199, 233, 234, 200, 201, 202, 203, 204, 205, 206})
    g4.fake:give_bag(234, 1)
    rng(g4.E, {}, 0); gen(g4, 0, 2)
    eq(idx(g4), "3,4,5,6,7,8,9", "CustomChests.cs:397,413-428 Crystal owned, first not 233: offset 0x40, i=0 skipped (no Map), i=1 randomized")
  end)

  case("quest item in back-floor chests", function()
    local function quest(d, f, flag, roll, back_rolls)
      local g = chest_game(d, f, {233, 234, 200})
      g.E.set_flag(flag, 1)
      g.st.back_chests = S.chests({200, 201, 202})
      local r1000 = {0}
      for _, v in ipairs(back_rolls) do r1000[#r1000 + 1] = v end     -- the front chest's size roll, then the back floor's
      rng(g.E, {[100] = {roll}, [1000] = r1000}, 0)
      gen(g, d, f)
      local out = {}
      for i = 1, 3 do out[i] = (set_by_index(g, "back")[i] or {}).item end
      return out
    end
    local o = quest(0, 2, "quest_hint_laura", 67, {999, 0, 0})
    eq(o[2], 171, "CustomChests.cs:170-172,522-528 Laura's quest, Next(0,100) = 67 > 66: the first back-floor ITEM chest holds 171")
    check(o[1] ~= 171 and o[3] ~= 171, "CustomChests.cs:524-527 only one chest, and not a weapon chest")
    local o2 = quest(0, 2, "quest_hint_laura", 66, {0, 0, 0})
    check(o2[1] ~= 171 and o2[2] ~= 171 and o2[3] ~= 171, "CustomChests.cs:717 Next(0,100) = 66 is not > 66: no quest item")
    local o3 = quest(6, 5, "quest_hint_cool", 85, {0, 0, 0})
    check(o3[1] ~= 241, "CustomChests.cs:357,717 Demon Shaft threshold 85: 85 gives nothing")
    local o4 = quest(6, 5, "quest_hint_cool", 86, {0, 0, 0})
    eq(o4[1], 241, "CustomChests.cs:357 Demon Shaft: 86 > 85 puts the Magical Lamp (241) in the first back-floor item chest")
  end)

  -- =================================================================================================================
  -- Clown (CustomChests.cs:579-712, Dungeon.cs:826-844)
  -- =================================================================================================================
  local function clown(d, f, map, opts)
    opts = opts or {}
    local g = new({unsupported = {"dungeons.chests_set"}})
    g.fake:enter_dungeon(d, f, opts.back)
    if opts.c2 then c2(g) end
    rng(g.E, map, 0)
    gen(g, d, f, opts.back)
    if not g.st.clown then g:emit("game.dungeon.clown", {}); g:tick(5) end
    return g.st.clown or {}
  end
  local function first(t) return t and t[1] end

  case("clown tables", function()
    local c = clown(1, 2, {[100] = {50, 49}, [3] = {2}, [24] = {23}})
    eq(first(c.big), 286, "CustomChests.cs:590-595 Wise Owl F1-9, Next(100) = 50 >= 50: big box from wiseowlFirstHalfClownBigWeapons[2]")
    eq(first(c.small), 225, "CustomChests.cs:188,637 small 49 < 50: common small table, index 23 = Sundew (225) in Wise Owl")
    local c2t = clown(6, 10, {[100] = {0, 0}}, {c2 = true})
    eq(first(c2t.big), CC.demonshaftClownBigWeapons[1], "CustomChests.cs:583-584 Chronicle 2: lucky chance 0, even roll 0 takes the weapon table")
    eq(first(c2t.small), CC.demonshaftClownSmallWeapons[1], "CustomChests.cs:622 Chronicle 2 small box: Demon Shaft small weapons")
    local g5 = clown(5, 3, {[100] = {49, 50}, [9] = {8}, [7] = {6}})
    eq(first(g5.big), 135, "CustomChests.cs:41,607 Gallery big 49: common big table[8] = 135")
    eq(first(g5.small), last(CC.galleryClownSmallWeapons), "CustomChests.cs:72,624 Gallery small 50: galleryClownSmallWeapons")
    local dbc = clown(0, 2, {[100] = {50, 50}, [4] = {3}, [24] = {0}})
    eq(first(dbc.big), last(CC.dbcFirstHalfClownBigWeapons), "CustomChests.cs:151 DBC F1-8 big weapons")
    eq(first(dbc.small), 91, "CustomChests.cs:152 DBC F1-8 'small weapons' is the common small table: [0] = 91")
    local back = clown(2, 10, {[100] = {50, 50}, [5] = {4, 4}}, {back = true})
    eq(first(back.big), last(CC.shipwreckSecondHalfClownBigWeapons), "CustomChests.cs:652-659 back-floor clown uses the same weapon tables")
    eq(first(back.small), last(CC.shipwreckSecondHalfClownSmallWeapons), "CustomChests.cs:684-689 back-floor small box")
    local g8 = new({unsupported = {"dungeons.chests_set"}})
    g8.fake:enter_dungeon(1, 8)
    rng(g8.E, {}, 0)
    gen(g8, 1, 8)
    g8:emit("game.dungeon.clown", {}); g8:tick(5)
    eq(g8.st.clown, nil, "Dungeon.cs:829 no clown reward change on an event floor")
  end)

  -- =================================================================================================================
  -- Floor clear (Dungeon.cs:277-282, 308)
  -- =================================================================================================================
  case("floor clear message once per floor", function()
    local g = new({unsupported = {"dungeons.chests_set", "dungeons.clown_rewards_set"}})
    g.fake:enter_dungeon(1, 2)
    local a = g.fake:spawn_monster({native_model_id = 8})
    local b = g.fake:spawn_monster({native_model_id = 12})
    rng(g.E, {[100] = {99}}, 0)
    gen(g, 1, 2)
    g.fake:kill_monster(a); g:tick(10)
    eq(#g.fake:boxes(), 0, "Dungeon.cs:277 not while an enemy lives")
    g.fake:kill_monster(b); g:tick(10)
    eq(#g.fake:boxes(), 1, "Dungeon.cs:277-279 all dead: the floor-clear message")
    eq(g.fake:boxes()[1] and g.fake:boxes()[1].ms, 4000, "Dungeon.cs:279 shown for 4000 ms")
    local c = g.fake:spawn_monster({native_model_id = 8}); g:tick(5); g.fake:kill_monster(c); g:tick(30)
    eq(#g.fake:boxes(), 1, "Dungeon.cs:281 once per floor (hasClearMessageShown)")
    g.fake:enter_dungeon(1, 3)
    local d = g.fake:spawn_monster({native_model_id = 8})
    gen(g, 1, 3)
    g.fake:kill_monster(d); g:tick(10)
    eq(#g.fake:boxes(), 2, "Dungeon.cs:308 a new floor resets it")
    local n = new({supports = {}, unsupported = {"dungeons.chests_set", "dungeons.clown_rewards_set"}})
    n.fake:enter_dungeon(1, 2)
    local m = n.fake:spawn_monster({native_model_id = 8})
    rng(n.E, {[100] = {99}}, 0)
    gen(n, 1, 2)
    n.fake:kill_monster(m); n:tick(10)
    eq(#n.fake:notices(), 1, "D5 / Dungeon.cs:279 without the game's message box it is a notification")
  end)

  -- =================================================================================================================
  -- Escape / Repair Powder as active items (Dungeon.cs:1073-1241)
  -- =================================================================================================================
  local function item_game()
    local g = new({unsupported = {"dungeons.chests_set", "dungeons.clown_rewards_set"}})
    g.fake:enter_dungeon(0, 2)
    rng(g.E, {[100] = {99}}, 0)
    gen(g, 0, 2)
    local SQ = (g.E.pad and g.E.pad.KEY and g.E.pad.KEY.Square) or "Gamepad:x"
    return g, SQ
  end
  local PROMPT = "^RAre you sure you want to leave?\n^WPress square to use Escape Powder."

  case("Escape Powder prompt and confirm", function()
    local g, SQ = item_game()
    g.fake:set_quick(1, 175, 2)
    g.fake:hold(SQ); g:tick(2); g.fake:release(SQ); g:tick(2)
    local b = box(g, PROMPT)
    check(b ~= nil, "Dungeon.cs:1090 confirm prompt text")
    eq(b and b.ms, 3000, "Dungeon.cs:1090 prompt for 3000 ms")
    eq(g.st.left, nil, "Dungeon.cs:1085-1094 the first press only asks")
    g:tick(36)                                  -- ~0.67 s after the first press
    g.fake:hold(SQ); g:tick(3); g.fake:release(SQ); g:tick(3)
    eq(g.st.left, 1, "Dungeon.cs:1098-1105 a second press after 500 ms leaves the dungeon")
    eq(g.fake:count(175), 1, "Dungeon.cs:1106-1108 one powder used")
  end)

  case("Escape Powder: second press held across the 500 ms spam guard", function()
    local g, SQ = item_game()
    g.fake:set_quick(1, 175, 2)
    g.fake:hold(SQ); g:tick(2); g.fake:release(SQ); g:tick(13)    -- second press at ~0.25 s
    g.fake:hold(SQ); g:tick(40); g.fake:release(SQ); g:tick(2)    -- held until ~0.9 s
    eq(g.st.left, 1, "Dungeon.cs:1098-1105,1182-1183 the check polls while Square is down: once the 500 ms flag sets, the held press leaves")
  end)

  case("Escape Powder: the 3 s window", function()
    local g, SQ = item_game()
    g.fake:set_quick(1, 175, 2)
    g.fake:hold(SQ); g:tick(2); g.fake:release(SQ)
    g:tick(168)                                 -- second press at ~2.83 s
    g.fake:hold(SQ); g:tick(2); g.fake:release(SQ); g:tick(2)
    eq(g.st.left, 1, "Dungeon.cs:1184-1185 a confirm inside 3000 ms leaves")
    local g2, SQ2 = item_game()
    g2.fake:set_quick(1, 175, 2)
    g2.fake:hold(SQ2); g2:tick(2); g2.fake:release(SQ2)
    g2:tick(195)                                -- ~3.3 s
    g2.fake:hold(SQ2); g2:tick(2); g2.fake:release(SQ2); g2:tick(2)
    eq(g2.st.left, nil, "Dungeon.cs:1185 after 3000 ms the press asks again instead of leaving")
    eq(count_text(g2, "Are you sure you want to leave?"), 2, "Dungeon.cs:1090 second prompt")
  end)

  case("Escape Powder: last powder empties the slot; animation gate", function()
    local g, SQ = item_game()
    g.fake:set_quick(2, 175, 1)
    g.fake.s.quick_selected = 2
    g.fake:hold(SQ); g:tick(2); g.fake:release(SQ); g:tick(40)
    g.fake:hold(SQ); g:tick(2); g.fake:release(SQ); g:tick(2)
    eq(g.st.left, 1, "Dungeon.cs:1105 leaves with the last powder")
    eq(g.fake:count(175), 0, "Dungeon.cs:1109-1111 last powder used: the active slot is emptied")
    for _, a in ipairs({3, 26}) do
      local g2, SQ2 = item_game()
      g2.fake:set_quick(1, 175, 1)
      g2.st.motion = a
      g2.fake:hold(SQ2); g2:tick(3); g2.fake:release(SQ2); g2:tick(2)
      eq(count_text(g2, "Are you sure"), 0, "Dungeon.cs:1083 animation " .. a .. " is not idle/run/walk/combat idle: no prompt")
    end
    for _, a in ipairs({0, 1, 2, 18}) do
      local g3, SQ3 = item_game()
      g3.fake:set_quick(1, 175, 1)
      g3.st.motion = a
      g3.fake:hold(SQ3); g3:tick(3); g3.fake:release(SQ3); g3:tick(2)
      eq(count_text(g3, "Are you sure"), 1, "Dungeon.cs:1083 animation " .. a .. " allows the prompt")
    end
  end)

  case("Repair Powder", function()
    local g, SQ = item_game()
    g.fake:set_quick(1, 177, 2)
    g.st.weapon = {id = "chronicle:weapon:261", item_no = 261, slot = 0, durability = 12, durability_max = 40}
    local sets = {}
    g.fake:define_op("weapons.durability_set", function(a) sets[#sets + 1] = a; g.st.weapon.durability = a.durability; return {} end)
    g.fake:hold(SQ); g:tick(2)
    eq(sets[1] and sets[1].durability, 40, "Dungeon.cs:1157-1159 durability below max: restored to the maximum")
    local b = box(g, "Used Repair Powder!")
    check(b ~= nil, "Dungeon.cs:1160 message text")
    eq(b and b.ms, 2000, "Dungeon.cs:1160 2000 ms")
    eq(g.fake:count(177), 1, "Dungeon.cs:1161-1163 one powder used")
    g.st.weapon.durability = 5; g:tick(10)
    eq(#sets, 1, "Dungeon.cs:1164 while Square stays down no second powder is used")
    g.fake:release(SQ); g:tick(2)
    g.st.weapon.durability = 40
    g.fake:hold(SQ); g:tick(3); g.fake:release(SQ); g:tick(2)
    eq(g.fake:count(177), 1, "Dungeon.cs:1157 a full weapon uses no powder")
    eq(#sets, 1, "Dungeon.cs:1157 ...and is not touched")
    eq(g.st.left, nil, "Repair Powder never leaves")
  end)

  -- Dungeon.cs:1188-1241 (menu Escape Powder consumption, RS-35) is NOT ported: the engine has no native-escape event and its own
  -- item removal already falls through bag -> quick slots (menu_draw.cpp:2882-2892); see plan/GAPS.md. The port must not double-spend.
  case("menu escape is not handled by the mod", function()
    local g = item_game()
    g.fake:set_quick(2, 175, 2)
    g:emit("game.item_used", {item_no = 175, native = true}); g:tick(3)
    eq(g.fake.s.quick[2].count, 2, "Dungeon.cs:1206 (RS-35) left to the engine's own removal: the mod does not remove a second powder")
  end)

  -- =================================================================================================================
  -- Samba and Mayor challenges (Dungeon.cs:846-1050)
  -- =================================================================================================================
  local function samba(weapon, active, floor)
    local g = new({unsupported = {"dungeons.chests_set", "dungeons.clown_rewards_set"}})
    g.E.set_flag("samba_progress", 1)
    g.fake:enter_dungeon(4, floor or 6)
    g.fake.s.active = active or "toan"
    g.st.weapon = {id = "chronicle:weapon:" .. weapon, item_no = weapon, slot = 0, durability = 10, durability_max = 10}
    local ms = {g.fake:spawn_monster({native_model_id = 1}), g.fake:spawn_monster({native_model_id = 1})}
    rng(g.E, {[100] = {99}}, 0)
    gen(g, 4, floor or 6, false, 10)
    g:tick(10)
    return g, ms
  end
  local SAMBA_START = "Samba's quest started!\nClear all enemies using only Dagger!\nUsing a throwable also\ncancels the mission."

  case("Samba challenge", function()
    local g, ms = samba(257)
    local b = box(g, SAMBA_START)
    check(b ~= nil, "Dungeon.cs:928-931 Toan with the Broken Dagger (257) on Moon Sea floor index 6: quest starts")
    eq(b and b.ms, 8000, "Dungeon.cs:931 8000 ms")
    g.fake:kill_monster(ms[1]); g:tick(10)
    eq(g.E.flag("samba_done"), nil, "Dungeon.cs:977 not done while an enemy lives")
    g.fake:kill_monster(ms[2]); g:tick(10)
    local d = box(g, "Samba's quest completed!\nWell done!")
    check(d ~= nil, "Dungeon.cs:979 completion text")
    eq(d and d.ms, 4000, "Dungeon.cs:979 4000 ms")
    eq(g.E.flag("samba_done"), 1, "Dungeon.cs:980 completion flag")
    g:tick(60)
    eq(count_text(g, "Samba's quest completed!"), 1, "Dungeon.cs:981 completed once")
    local w = samba(300)
    local nb = box(w, "Samba's quest did not start.\nRe-enter with Dagger equipped.")
    check(nb ~= nil, "Dungeon.cs:939-941 Toan without a dagger: did not start")
    eq(nb and nb.ms, 4000, "Dungeon.cs:941 4000 ms")
    local x = samba(258, "xiao")
    eq(count_text(x, "Samba's quest"), 0, "Dungeon.cs:928,939 another character than Toan: neither message")
    local f = samba(258, "toan", 5)
    eq(count_text(f, "Samba's quest"), 0, "Dungeon.cs:848 only Moon Sea floor index 6")
    local t, tm = samba(258)
    t.st.motion = 26; t:tick(60)
    local cb = box(t, "Samba's quest has been cancelled.\nRe-enter in order to activate it.")
    check(cb ~= nil, "Dungeon.cs:955-958 a throw (animation 26) cancels")
    eq(cb and cb.ms, 4000, "Dungeon.cs:958 4000 ms")
    t.st.motion = 0
    t.fake:kill_monster(tm[1]); t.fake:kill_monster(tm[2]); t:tick(20)
    eq(t.E.flag("samba_done"), nil, "Dungeon.cs:953,959 a cancelled quest does not complete")
  end)

  local function mayor(ally_no, active, floor)
    local g = new({unsupported = {"dungeons.chests_set", "dungeons.clown_rewards_set"}})
    g.E.set_flag("mayor_sub", 1); g.E.set_flag("mayor_floor", 11); g.E.set_flag("mayor_ally", ally_no)
    g.fake:enter_dungeon(6, floor or 10)
    g.fake.s.active = active
    local m = g.fake:spawn_monster({native_model_id = 1})
    rng(g.E, {[100] = {99}}, 0)
    gen(g, 6, floor or 10, false, 10)
    g:tick(10)
    return g, m
  end

  case("Mayor challenge", function()
    local g, m = mayor(3, "ruby")
    local b = box(g, "Mayor's quest started!\nClear all enemies.\nCannot change character.\nThrowables are not allowed.")
    check(b ~= nil, "Dungeon.cs:862,992-995 floor = flag - 1 with the asked ally: quest starts")
    eq(b and b.ms, 5000, "Dungeon.cs:995 5000 ms")
    g.fake:kill_monster(m); g:tick(10)
    check(box(g, "Mayor's quest completed!\nWell done!") ~= nil, "Dungeon.cs:1045 completion text")
    eq(g.E.flag("mayor_sub"), 2, "Dungeon.cs:1046 completion writes 2")
    local w = mayor(3, "goro")
    check(box(w, "Mayor's quest did not start.\nRe-enter with correct ally.") ~= nil, "Dungeon.cs:1006 wrong ally")
    local f = mayor(3, "ruby", 11)
    eq(count_text(f, "Mayor's quest"), 0, "Dungeon.cs:862 floor equal to the flag itself: nothing")
    local t, tm = mayor(3, "ruby")
    t.st.motion = 27; t:tick(60)
    check(box(t, "Mayor's quest has been cancelled.\nRe-enter in order to re-attempt it.") ~= nil, "Dungeon.cs:1020-1023 throw (27) cancels")
    t.st.motion = 0
    t.fake:kill_monster(tm); t:tick(20)
    eq(t.E.flag("mayor_sub"), 1, "Dungeon.cs:1018 cancelled: flag stays 1")
  end)

  -- =================================================================================================================
  -- Cheat codes (CheatCodes.cs)
  -- =================================================================================================================
  local CODES = {
    godmode = {"Down", "Up", "Square", "Circle", "Select", "Right", "Left", "Circle", "Square", "R1"},          -- CheatCodes.cs:42
    broken = {"Triangle", "L1", "R2", "Cross", "Left", "Up", "L2", "Circle", "Right", "Select"},              -- :44
    powder = {"L2", "Down", "Select", "Square", "Triangle", "R2", "Up", "Right", "L1", "Cross"},              -- :46
    money = {"R2", "Left", "L3", "Cross", "Up", "Select", "R1", "Triangle", "Square", "Down"},                -- :48
    unlock = {"R3", "Triangle", "Up", "Select", "L2", "R2", "Left", "Select", "Circle", "R1"},                -- :54
  }
  local function cheat_game(d)
    local g = new({unsupported = {"dungeons.chests_set", "dungeons.clown_rewards_set"}})
    g.fake:define_item(178)
    g.fake:enter_dungeon(d or 0, 2)
    rng(g.E, {[100] = {99}}, 0)
    gen(g, d or 0, 2, false, 5)
    g.st.walking = false
    return g
  end
  local function tap(g, name)
    local key = g.E.pad.KEY[name]
    g.fake:hold(key); g:tick(4); g.fake:release(key); g:tick(4)
  end
  local function enter(g, list) for _, n in ipairs(list) do tap(g, n) end end

  case("cheat: God Mode", function()
    local g = cheat_game()
    enter(g, CODES.godmode)
    local b = box(g, "^BCheater!!\n God Mode activated!^W")
    check(b ~= nil, "CheatCodes.cs:77-81,192 God Mode code: activation message")
    eq(b and b.ms, 3000, "CheatCodes.cs:192 3000 ms")
    eq(g.st.formula and g.st.formula.value, 0, "CheatCodes.cs:193 God Mode on: incoming damage x0")
    eq(g.E.flag("cheats_used"), 1, "CheatCodes.cs:87 cheats-used flag")
    enter(g, CODES.godmode)
    check(box(g, "^RCheat de-activated - God Mode^W") ~= nil, "CheatCodes.cs:83-85,198 the same code toggles it off")
    eq(g.st.formula and g.st.formula.value, 1, "CheatCodes.cs:199 God Mode off")
  end)

  case("cheat: sequence rules", function()
    local g = cheat_game()
    enter(g, {"Cross", "L1", "Triangle"})
    enter(g, CODES.powder)
    eq(g.fake:count(178), 10, "CheatCodes.cs:152-156,177 the buffer keeps the last 10 inputs: junk before the code is fine")
    local g2 = cheat_game()
    local wrong = {table.unpack(CODES.powder)}; wrong[9], wrong[10] = wrong[10], wrong[9]
    enter(g2, wrong)
    eq(g2.fake:count(178), 0, "CheatCodes.cs:177 order matters")
    local g3 = cheat_game()
    g3.st.walking = true
    enter(g3, CODES.powder)
    eq(g3.fake:count(178), 0, "CheatCodes.cs:66 inputs count only while the game is paused")
    local g4 = cheat_game()
    enter(g4, {"L2", "Down", "Select", "Select", "Square", "Triangle", "R2", "Up", "Right", "L1", "Cross"})
    eq(g4.fake:count(178), 10, "CheatCodes.cs:70-73 the same button twice in a row is one input (previousInputs)")
  end)

  case("cheat: items, gilda, floors", function()
    local g = cheat_game()
    enter(g, CODES.powder)
    eq(g.fake:count(178), 10, "CheatCodes.cs:214-217 ten Powerup Powders (178)")
    local p = box(g, "^BCheater!!\n Acquired 10 Powerup Powders!!^W")
    check(p ~= nil, "CheatCodes.cs:213 message")
    enter(g, CODES.money)
    eq(g.fake:gilda(), 65535, "CheatCodes.cs:224 Gilda = 65535")
    check(box(g, "^BCheater!!\n Acquired Max Gilda!^W") ~= nil, "CheatCodes.cs:223 message")
    enter(g, CODES.broken)
    local a = g:calls("attachment")[1]
    eq(a and a.id, 90, "CheatCodes.cs:207,310 Broken Dagger cheat: Synthsphere record (90)")
    check(box(g, "^BCheater!!\n Broken Dagger acquired!^W") ~= nil, "CheatCodes.cs:206 message")
    local want = {[0] = 14, [1] = 16, [2] = 17, [3] = 17, [4] = 14, [5] = 24, [6] = 99}
    for d, f in pairs(want) do
      local gd = cheat_game(d)
      enter(gd, CODES.unlock)
      local c = gd:calls("deepest")[1]
      eq(c and c.floor, f, "CheatCodes.cs:245-267 unlock floors, dungeon " .. d .. " -> " .. f)
      local m = box(gd, "^BCheater!!\n Unlocked all floors in this dungeon!^W")
      eq(m and m.ms, 3500, "CheatCodes.cs:271 message for 3500 ms")
      eq(gd.E.flag("cheats_used"), 1, "CheatCodes.cs:127 cheats-used flag")
    end
  end)
end
