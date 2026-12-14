-- Conformance tests for the weapon side of the Enhanced port, written from the ORIGINAL C# only
-- (DarkCloud-Enhanced "Dark Cloud Improved Version": Weapons.cs, CustomEffects.cs, Dungeon.cs, Dayuppy.cs).
-- Every check names the C# file:line it checks. Expected values come from the C#, never from the port.
-- Port interfaces assumed (from ENGINE_OPS.md, docs/api and the builders' test helpers, not from feature code):
--   weapons.get / list / definition_set {id, attack, endurance, speed, magic, durability, attack_max, magic_max, elem[5],
--   vs_monster[10], flags = set1 | set2 << 8, hole_num, buildup_mask0, buildup_mask1}; weapons.attachments_get
--   {character, slot} -> {attachments = {{slot, occupied, item_no, sphere_weapon_no}}}; weapons.stats_set; events
--   game.enemy_hit {attacker, native_weapon_id, entity, damage}, game.player.hit {character}, game.enemy_defeated,
--   game.player.charge {character, level, flash}, game.weapon.upgraded; combat.damage {entity, amount};
--   combat.status_add {entity, status, duration_frames}; entities.set_stats E11 fields poison / anger_frames;
--   flag zeus_thunder; helpers E.wx.inferno_attack(base, attachments, hp, max_hp, thirst, max_thirst) and
--   E.wx.next_element(element 0-5, "up"|"down", amounts[0..4], ruby_rule); E.enemy_scales[handle].
return function(T)
  local check, eq = T.check, T.eq

  local real_random = math.random
  local function case(name, fn)
    local ok, err = xpcall(fn, debug.traceback)
    math.random = real_random
    if not ok then T.check(false, name .. ": ERROR " .. tostring(err)) end
  end

  -- Range-keyed C# Random (see test_spec_dungeon.lua); queue = list consumed in order for every range when given as map.q.
  local function rng(E, map, default)
    local R = {log = {}}
    local pos, qpos = {}, 0
    local function pick(n)
      R.log[#R.log + 1] = n
      local v
      if map and map.q then qpos = qpos + 1; v = map.q[qpos]
      else
        v = map and map[n]
        if type(v) == "table" then pos[n] = (pos[n] or 0) + 1; v = v[pos[n]] end
      end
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

  local function owner_of(id)
    if id <= 298 then return "toan" elseif id <= 313 then return "xiao" elseif id <= 330 then return "goro"
    elseif id <= 346 then return "ruby" elseif id <= 362 then return "ungaga" else return "osmond" end
  end
  local function d(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = d(x) end
    return t
  end

  local BASE_MASK0, BASE_MASK1 = 0xABCD0001, 0x12345678
  local BASE_FLAGS = {[269] = 0x0102, [271] = 0x0101, [273] = 0x0200, [275] = 0x0101, [276] = 0x0101, [293] = 0x0400,
                      [336] = 0x0002, [338] = 0x0004, [339] = 0x0008, [340] = 0x0000, [369] = 0x0100, [375] = 0x0200}

  -- setup{context, supports, ops = function(g, W)}: a full mod with a weapon table in W.defs.
  local function setup(o)
    o = o or {}
    local sup = {"game.enemy_hit", "game.weapon.upgraded", "game.player.hit", "game.player.charge", "game.dungeon.door_opened",
                 "game.dungeon.generated", "ui.message_box"}
    for _, s in ipairs(o.supports or {}) do sup[#sup + 1] = s end
    local g = T.new_game({no_load = true, context = o.context or "dungeon", dungeon_id = 0, floor = 2, supports = sup})
    local W = {defs = {}, sets = {}, stats_sets = {}, e11 = {}, fake = g.fake}
    for id = 257, 376 do
      W.defs[id] = {id = "chronicle:weapon:" .. id, item_no = id, native_item_no = id, owner = owner_of(id),
        stats = {attack = 10, endurance = 5, speed = 5, magic = 3, durability = 77}, stat_caps = {attack = 99, magic = 40},
        elements = {7, 7, 7, 7, 7}, monster_effectiveness = {9, 9, 9, 9, 9, 9, 9, 9, 9, 9}, socket_count = 2,
        build_up_masks = {BASE_MASK0, BASE_MASK1}, flags = BASE_FLAGS[id] or 0, instances = {}}
      g.fake:define_weapon({item_no = id, owner = owner_of(id)})
    end
    g.fake:define_op("weapons.get", function(sel)
      local no = type(sel) == "table" and sel.id or sel
      if type(no) == "string" then no = tonumber(no:match("(%d+)$")) end
      if not W.defs[no] then return nil, {code = "failed", message = "no weapon"} end
      return d(W.defs[no])
    end)
    g.fake:define_op("weapons.list", function()
      local t = {}
      for id = 257, 376 do t[#t + 1] = d(W.defs[id]) end
      return t
    end)
    g.fake:define_op("weapons.definition_set", function(a)
      local no = a.id
      if type(no) == "string" then no = tonumber(no:match("(%d+)$")) end
      local w = W.defs[no]
      if not w then return nil, {code = "invalid_argument", message = "id"} end
      W.sets[#W.sets + 1] = d(a)
      for _, k in ipairs({"attack", "endurance", "speed", "magic", "durability"}) do if a[k] then w.stats[k] = a[k] end end
      if a.attack_max then w.stat_caps.attack = a.attack_max end
      if a.magic_max then w.stat_caps.magic = a.magic_max end
      if a.elem then w.elements = d(a.elem) end
      if a.vs_monster then w.monster_effectiveness = d(a.vs_monster) end
      if a.flags then w.flags = a.flags end
      if a.hole then
        w.hole = a.hole; w.socket_count = 0
        for _, h in ipairs(a.hole) do if h ~= 0 then w.socket_count = w.socket_count + 1 end end
      end
      if a.buildup_mask0 then w.build_up_masks[1] = a.buildup_mask0 end
      if a.buildup_mask1 then w.build_up_masks[2] = a.buildup_mask1 end
      return {item_no = no, changed = true}
    end)
    g.fake:define_op("weapons.stats_set", function(a)
      W.stats_sets[#W.stats_sets + 1] = d(a)
      local no = a.id
      if type(no) == "string" then no = tonumber(no:match("(%d+)$")) end
      for _, i in ipairs((W.defs[no] or {}).instances or {}) do
        if (a.slot == nil or i.slot == a.slot) and (a.character == nil or i.character == a.character) then
          i.stats = i.stats or {}
          for _, k in ipairs({"attack", "endurance", "speed", "magic"}) do if a[k] then i.stats[k] = a[k] end end
          if a.level then i.level = a.level end
          if a.elem then i.elements = d(a.elem) end
          if a.flags then i.flags = a.flags end
        end
      end
      return {changed = true}
    end)
    local base_stats = g.game.entities.set_stats
    g.fake:define_op("entities.set_stats", function(a)
      local rest, only = {}, true
      for k, v in pairs(a) do
        if k == "item_resist" or k == "gold_drop_chance" or k == "anger_frames" or k == "poison" then
          W.e11[a.entity] = W.e11[a.entity] or {}; W.e11[a.entity][k] = v
        else rest[k] = v; if k ~= "entity" then only = false end end
      end
      if only then return {entity = a.entity, changed = true} end
      return base_stats(rest)
    end)
    if o.ops then o.ops(g, W) end
    g.mod.on_load()
    return g, W
  end

  local function texts(g)
    local t = {}
    for _, b in ipairs(g.fake:boxes()) do t[#t + 1] = b.text end
    for _, n in ipairs(g.fake:notices()) do t[#t + 1] = n end
    return t
  end
  local function has_text(g, s) for _, t in ipairs(texts(g)) do if t == s then return true end end return false end
  local function has_prefix(g, s) for _, t in ipairs(texts(g)) do if t:find(s, 1, true) == 1 then return true end end return false end

  local function equip(g, char, weapon, extra)
    g.fake.s.active = char
    local w = {item_no = weapon, level = 1, attack = 40, endurance = 5, speed = 5, magic = 5, durability = 50,
      durability_f = 50.0, elements = {0, 0, 0, 0, 0}, vs_monster = {}, flags = 0, experience = 0}
    for k, v in pairs(extra or {}) do w[k] = v end
    g.fake.s.weapons[char][0] = w
    g.fake.s.equipped[char] = 0
    if g.E.uncache then g.E.uncache() end
  end

  -- =================================================================================================================
  -- PW-11..18 weapon rebalance (Weapons.cs:3311-3566)
  -- =================================================================================================================
  case("rebalance table", function()
    local g, W = setup({context = "town"})
    local D = W.defs
    local function st(id, k) return D[id].stats[k] end
    eq(st(259, "endurance"), 30, "Weapons.cs:3324 Baselard endurance 30")
    eq(st(263, "speed"), 70, "Weapons.cs:3327 Antique Sword speed 70")
    eq(D[263].elements[1], 15, "Weapons.cs:3328 Antique Sword fire 15")
    eq(st(265, "durability"), 50, "Weapons.cs:3331 Kitchen Knife WHP 50")
    eq(st(265, "attack"), 25, "Weapons.cs:3332 Kitchen Knife attack 25")
    eq(st(265, "endurance"), 30, "Weapons.cs:3333 Kitchen Knife endurance 30")
    eq(D[265].elements[2], 0, "Weapons.cs:3334 Kitchen Knife ice 0")
    eq(D[265].elements[3], 8, "Weapons.cs:3335 Kitchen Knife thunder 8 (the value written; the comment says 0)")
    eq(D[265].monster_effectiveness[3], 90, "Weapons.cs:3336 Kitchen Knife Sea Killer 90")
    eq(D[265].build_up_masks[2], BASE_MASK1 & 0xFF0000FF, "Weapons.cs:3337 Kitchen Knife: UShort 0 at build-up+5 clears bytes 5-6 only")
    eq(D[265].build_up_masks[1], BASE_MASK0, "Weapons.cs:3337 Kitchen Knife: build-up bytes 0-3 untouched")
    eq(st(266, "endurance"), 33, "Weapons.cs:3340 Tsukikage endurance 33"); eq(st(266, "speed"), 80, "Weapons.cs:3341 Tsukikage speed 80")
    eq(D[269].flags, 0x0002 | (32 << 8), "Weapons.cs:3344 Macho Sword: effect set 2 byte = 32 (Abs Up), set 1 kept")
    eq(D[272].socket_count, 3, "Weapons.cs:3350 Lamb's Sword third slot")
    eq(D[274].socket_count, 3, "Weapons.cs:3355 Brave Ark third slot")
    eq(st(275, "speed"), 70, "Weapons.cs:3358 Big Bang speed 70")
    eq(st(283, "durability"), 35, "Weapons.cs:3361 Small Sword WHP 35"); eq(st(283, "magic"), 17, "Weapons.cs:3362 Small Sword magic 17")
    eq(D[283].monster_effectiveness[3], 0, "Weapons.cs:3363 Small Sword Sea Killer 0")
    eq(D[283].monster_effectiveness[8], 10, "Weapons.cs:3364 Small Sword Metal Breaker 10")
    eq(st(284, "durability"), 45, "Weapons.cs:3367 Sand Breaker WHP 45"); eq(D[284].socket_count, 3, "Weapons.cs:3369 Sand Breaker third slot")
    eq(st(285, "durability"), 60, "Weapons.cs:3372 Drain Seeker WHP 60")
    eq(st(287, "attack"), 45, "Weapons.cs:3379 Choora attack 45"); eq(D[287].elements[3], 15, "Weapons.cs:3382 Choora thunder 15")
    eq(D[287].monster_effectiveness[6], 15, "Weapons.cs:3384 Choora Beast Buster 15")
    eq(D[288].monster_effectiveness[10], 10, "Weapons.cs:3391 Claymore Mage Slayer 10")
    eq(D[289].elements[5], 15, "Weapons.cs:3399 Maneater holy 15"); eq(D[289].monster_effectiveness[9], 10, "Weapons.cs:3403 Maneater Mimic Breaker 10")
    eq(st(290, "durability"), 38, "Weapons.cs:3406 Bone Rapier WHP 38"); eq(st(290, "magic"), 26, "Weapons.cs:3407 Bone Rapier magic 26")
    eq(D[291].monster_effectiveness[7], 10, "Weapons.cs:3412 Sax Sky Hunter 10"); eq(D[291].elements[1], 6, "Weapons.cs:3411 Sax fire 6")
    T.deep_eq(D[292].monster_effectiveness, {7, 7, 7, 7, 7, 8, 7, 10, 7, 8}, "Weapons.cs:3418-3427 7 Branch Sword slayer row")
    eq(st(294, "magic"), 32, "Weapons.cs:3432 Cross Hinder magic 32")
    eq(D[298].stat_caps.attack, 999, "Weapons.cs:3435 Chronicle 2 max attack 999")
    eq(st(300, "attack"), 6, "Weapons.cs:3445 Wooden Slingshot attack 6"); eq(D[300].elements[1], 4, "Weapons.cs:3447 Wooden Slingshot fire 4")
    eq(D[302].build_up_masks[1], 128, "Weapons.cs:3450 Bandit Slingshot build-up (UInt) 128")
    eq(st(304, "endurance"), 30, "Weapons.cs:3454 Bone Slingshot endurance 30")
    eq(D[311].flags >> 8, 16, "Weapons.cs:3460 Matador: Critical in effect set 2")
    eq(st(319, "magic"), 10, "Weapons.cs:3470 Turtle Shell magic 10")
    eq(D[320].build_up_masks[1], 8, "Weapons.cs:3473 Big Bucks Hammer build-up (UInt) 8")
    eq(st(321, "durability"), 65, "Weapons.cs:3476 Frozen Tuna WHP 65")
    eq(st(328, "attack"), 30, "Weapons.cs:3482 Trial Hammer attack 30")
    eq(st(332, "magic"), 30, "Weapons.cs:3494 Gold Ring magic 30")
    eq(D[333].stat_caps.attack, 50, "Weapons.cs:3498 Bandit's Ring max attack 50")
    eq(D[333].build_up_masks[1], 8200, "Weapons.cs:3500 Bandit's Ring build-up (Int) 8200")
    eq(st(335, "attack"), 23, "Weapons.cs:3503 Platinum Ring attack 23")
    eq(D[343].elements[5], 0, "Weapons.cs:3508 Pocklekul holy 0")
    eq(D[343].build_up_masks[1], (BASE_MASK0 & 0xFFFF0000) | 8256, "Weapons.cs:3509 Pocklekul build-up is a UShort write: high bytes kept")
    eq(D[344].stat_caps.magic, 65, "Weapons.cs:3512 Thorn Armlet max magic 65")
    eq(D[344].build_up_masks[1], (BASE_MASK0 & 0xFFFF0000) | 128, "Weapons.cs:3513 Thorn Armlet build-up UShort 128")
    eq(D[340].flags, BASE_FLAGS[340], "D4 / Weapons.cs:3516 Athena's Armlet: upstream wrote another row, its flags stay")
    eq(D[369].build_up_masks[1], (BASE_MASK0 & 0xFFFF0000) | 386, "Weapons.cs:3558 Skunk build-up UShort 386")
    eq(D[357].socket_count, 4, "Weapons.cs:3540 Babel's Spear fourth slot")
  end)

  case("Ungaga and Osmond loops", function()
    local g, W = setup({context = "town"})
    local D = W.defs
    for _, id in ipairs({348, 352, 356, 360}) do
      eq(D[id].stats.attack, 20, "Weapons.cs:3525-3533 Ungaga weapon " .. id .. " attack +10")
      eq(D[id].stat_caps.attack, 109, "Weapons.cs:3534 Ungaga weapon " .. id .. " max attack +10")
      eq(D[id].stats.endurance, 20, "Weapons.cs:3535 Ungaga weapon " .. id .. " endurance +15")
    end
    eq(D[357].stats.attack, 10, "Weapons.cs:3527 Babel's Spear is excluded")
    eq(D[357].stats.endurance, 5, "Weapons.cs:3527 Babel's Spear endurance untouched")
    eq(D[347].stats.attack, 10, "Weapons.cs:3525 the loop starts at 348 (Broken Fighting Stick untouched)")
    eq(D[361].stats.attack, 10, "Weapons.cs:3525 the loop ends at 360")
    for _, id in ipairs({364, 369, 372, 375}) do
      eq(D[id].stats.attack, 25, "Weapons.cs:3549-3554 Osmond weapon " .. id .. " attack +15")
      eq(D[id].stat_caps.attack, 114, "Weapons.cs:3555 Osmond weapon " .. id .. " max attack +15")
      eq(D[id].stats.endurance, 5, "Weapons.cs:3549-3556 Osmond loop does not touch endurance")
    end
    eq(D[363].stats.attack, 10, "Weapons.cs:3549 the Osmond loop starts at the Machine Gun (364)")
    eq(D[376].stats.attack, 10, "Weapons.cs:3549 ...and ends at the Swallow (375)")
    g:emit("game.save.loaded", {}); g.fake:enter_town(); g.fake:enter_dungeon(0, 2); g:tick(120)
    eq(D[348].stats.attack, 20, "Weapons.cs:3313 applied once: loads and scene changes do not add +10 again")
    eq(D[364].stats.attack, 25, "Weapons.cs:3313 Osmond +15 not stacked")
  end)

  case("Lamb's Sword thresholds", function()
    local calls = {}
    setup({context = "town", ops = function(g) g.fake:define_op("game.constants_set", function(a) calls[#calls + 1] = d(a); return {changed = true} end) end})
    local wolf, human
    for _, c in ipairs(calls) do wolf = c.lamb_wolf_threshold or wolf; human = c.lamb_human_threshold or human end
    eq(wolf, 0.5, "Weapons.cs:3351 Lamb's Sword transforms at 50%")
    eq(human, 0.5, "Weapons.cs:3352 Lamb's Sword stat threshold 50%")
  end)

  -- =================================================================================================================
  -- PW-19 special-effect reroll (Weapons.cs:3571-3790)
  -- =================================================================================================================
  case("reroll of the 10 weapons", function()
    local function pass(seq)
      local g, W = setup({context = "town"})
      local R = rng(g.E, {[100] = seq}, 99)
      g:tick(60)    -- E.every's first run falls 1..60 ticks after load (spread, never later than one interval)
      return W.defs, R
    end
    local D, R = pass({50, 50, 50, 50, 50, 50, 50, 50, 50, 50})
    eq(D[271].flags, 0, "Weapons.cs:3613-3616 Heaven's Cloud roll 50 (not < 50): both effect bytes 0")
    eq(D[273].flags, 0x0200, "Weapons.cs:3639-3641 Dark Cloud no effect: only set 1 is cleared, set 2 kept")
    eq(D[275].flags, 0, "Weapons.cs:3665-3668 Big Bang no effect")
    eq(D[276].flags, 0, "Weapons.cs:3692-3695 Atlamillia no effect")
    eq(D[293].flags, 0x0400, "Weapons.cs:3708-3710 Dusack no Steal: set 1 = 0, set 2 kept")
    eq(D[336].flags, 0x0002, "Weapons.cs:3723-3725 Goddess Ring no Heal: set 2 = 0, set 1 kept")
    eq(D[338].flags, 0x0004, "Weapons.cs:3738-3740 Destruction Ring no Critical")
    eq(D[339].flags, 0x0008, "Weapons.cs:3753-3755 Satan's Ring no Drain")
    eq(D[369].flags, 0x0100, "Weapons.cs:3768-3770 Skunk no Poison: set 2 kept")
    eq(D[375].flags, 0x0200, "Weapons.cs:3783-3785 Swallow no Steal: set 2 kept")
    eq(R.count(100), 10, "Weapons.cs:3596-3777 one pass per second: ten Next(100) rolls when every outer roll fails")

    D = pass({49, 49, 49, 49, 49, 49, 49, 49, 49, 49, 49, 49, 49, 49})
    eq(D[271].flags, 32, "Weapons.cs:3598-3605 Heaven's Cloud 49/49: Poison, set 2 cleared")
    eq(D[273].flags, 0x0200 | 32, "Weapons.cs:3630-3632 Dark Cloud 49/49: Poison in set 1, set 2 kept")
    eq(D[275].flags, 16 << 8, "Weapons.cs:3654-3657 Big Bang 49/49: Critical, set 1 cleared")
    eq(D[276].flags, 8 << 8, "Weapons.cs:3681-3684 Atlamillia 49/49: Heal, set 1 cleared")
    eq(D[293].flags, 0x0400 | 128, "Weapons.cs:3704-3706 Dusack 49: Steal")
    eq(D[336].flags, 0x0002 | (8 << 8), "Weapons.cs:3719-3721 Goddess Ring 49: Heal")
    eq(D[338].flags, 0x0004 | (16 << 8), "Weapons.cs:3734-3736 Destruction Ring 49: Critical")
    eq(D[339].flags, 0x0008 | (4 << 8), "Weapons.cs:3749-3751 Satan's Ring 49: Drain")
    eq(D[369].flags, 0x0100 | 32, "Weapons.cs:3764-3766 Skunk 49: Poison")
    eq(D[375].flags, 0x0200 | 128, "Weapons.cs:3779-3781 Swallow 49: Steal")

    D = pass({0, 50, 0, 50, 0, 50, 0, 50})
    eq(D[271].flags, 16 << 8, "Weapons.cs:3607-3610 Heaven's Cloud second roll 50: Critical, set 1 cleared")
    eq(D[273].flags, 0x0200 | 64, "Weapons.cs:3634-3636 Dark Cloud second roll 50: Stop")
    eq(D[275].flags, 64, "Weapons.cs:3659-3662 Big Bang second roll 50: Stop, set 2 cleared")
    eq(D[276].flags, 64, "Weapons.cs:3686-3689 Atlamillia second roll 50: Stop, set 2 cleared")
  end)

  -- =================================================================================================================
  -- PW-10 empty Synth Sphere (Weapons.cs:76-3306)
  -- =================================================================================================================
  case("empty Synth Sphere makes +5", function()
    local att = {}
    local g, W = setup({context = "town", ops = function(g, W)
      local function inst(char, slot, level, a)
        return {character = char, slot = slot, level = level, equipped = slot == 0, stats = {attack = a, endurance = 10, speed = 11, magic = 6}, elements = {0, 0, 0, 0, 0}}
      end
      W.defs[258].instances = {inst("toan", 0, 2, 20)}
      W.defs[260].instances = {inst("toan", 1, 4, 30)}
      W.defs[262].instances = {inst("toan", 2, 3, 40)}
      W.defs[263].instances = {inst("toan", 3, 5, 50)}
      W.defs[264].instances = {inst("toan", 4, 7, 60)}
      W.defs[265].instances = {inst("toan", 5, 1, 70)}
      W.defs[300].instances = {inst("xiao", 0, 1, 15)}
      g.fake:define_op("weapons.attachments_get", function(a)
        local first = att[tostring(a.character) .. tostring(a.slot)]
        return {attachments = {first or {slot = 0, occupied = false}}}
      end)
    end})
    local SPH = function() return {slot = 0, occupied = true, item_no = 90, sphere_weapon_no = 0} end
    att.toan0, att.toan1, att.toan2, att.toan3, att.toan4 = SPH(), SPH(), SPH(), SPH(), SPH()
    att.toan5 = {slot = 0, occupied = true, item_no = 90, sphere_weapon_no = 12}
    att.xiao0 = SPH()
    g:tick(250)
    local i0 = W.defs[258].instances[1]
    T.deep_eq(i0.stats, {attack = 23, endurance = 13, speed = 14, magic = 9}, "Weapons.cs:111-122 level 2 + empty sphere: +3 to attack/endurance/speed/magic")
    eq(i0.level, 5, "Weapons.cs:118 the weapon becomes +5")
    eq(W.defs[260].instances[1].stats.attack, 31, "Weapons.cs:108,119 level 4: +1")
    eq(W.defs[263].instances[1].stats.attack, 50, "Weapons.cs:115 level 5: no change")
    eq(W.defs[264].instances[1].stats.attack, 60, "Weapons.cs:115 level 7: no change")
    eq(W.defs[265].instances[1].stats.attack, 70, "Weapons.cs:112 a synthesised sphere (sphere weapon set) does not count")
    eq(W.defs[300].instances[1].stats.attack, 19, "Weapons.cs:76 the listener covers every character (Xiao level 1: +4)")
    g:tick(250)
    eq(W.defs[258].instances[1].stats.attack, 23, "Weapons.cs:115,128 applied once (hasChangedBySynth)")
    att.toan0 = nil
    g:tick(250)
    T.deep_eq(W.defs[258].instances[1].stats, {attack = 20, endurance = 10, speed = 11, magic = 6}, "Weapons.cs:131-141 sphere removed at +5: stats reverted")
    eq(W.defs[258].instances[1].level, 2, "Weapons.cs:137 level reverted to 5 - stored difference")
    eq(W.defs[262].instances[1].stats.attack, 42, "Weapons.cs:144 / D4 the slot-0 revert does not touch slot 2")
    att.toan2 = nil
    g:tick(250)
    eq(W.defs[262].instances[1].stats.attack, 40, "D4 fix of Weapons.cs:144: slot 2 still reverts by its own stored +2")
  end)

  -- =================================================================================================================
  -- RS-36 Sword of Zeus (Dungeon.cs:1321-1397)
  -- =================================================================================================================
  case("Sword of Zeus max attack formula", function()
    local g, W = setup({context = "town"})
    local want = {
      {0, 199}, {1, 199}, {2, 200}, {199, 298}, {200, 299},          -- 199 + s/2
      {201, 299}, {202, 299}, {203, 300}, {500, 399},                -- 299 + (s-200)/3
      {501, 399}, {505, 400}, {1000, 499},                           -- 399 + (s-500)/5
      {1001, 499}, {1010, 500}, {2000, 599},                         -- 499 + (s-1000)/10
      {2001, 599}, {2020, 600}, {30000, 1999},                       -- 599 + (s-2000)/20
    }
    for _, p in ipairs(want) do
      g.E.set_flag("zeus_thunder", p[1])
      g.fake:enter_town(); g:tick(2)
      eq(W.defs[296].stat_caps.attack, p[2], "Dungeon.cs:1345-1396 banked Thunder " .. p[1] .. " -> max attack " .. p[2])
    end
  end)

  case("Sword of Zeus banks Thunder on level-up", function()
    local g, W = setup({context = "town", ops = function(g, W)
      W.defs[296].instances = {{character = "toan", slot = 2, level = 1, equipped = false, stats = {attack = 30}, elements = {0, 0, 40, 0, 0}}}
    end})
    g:tick(70)                                  -- let the port see the starting level (the C# reads it when the menu opens)
    local inst = W.defs[296].instances[1]
    inst.level = 2
    g:emit("game.weapon.upgraded", {}); g:tick(10)
    eq(g.E.flag("zeus_thunder"), 40, "Dungeon.cs:1328-1329,1339 a level-up banks the weapon's Thunder")
    eq(inst.elements and inst.elements[3], 0, "Dungeon.cs:1334 the weapon's Thunder is set to 0")
    eq(W.defs[296].stat_caps.attack, 219, "Dungeon.cs:1340,1391 max attack 199 + 40/2")
    inst.elements = {0, 0, 45, 0, 0}; inst.level = 3
    g:emit("game.weapon.upgraded", {}); g:tick(10)
    eq(g.E.flag("zeus_thunder"), 85, "Dungeon.cs:1329 banked values add up")
    eq(W.defs[296].stat_caps.attack, 241, "Dungeon.cs:1391 199 + 85/2 = 241")
    g.E.set_flag("zeus_thunder", 29990)
    inst.elements = {0, 0, 40, 0, 0}; inst.level = 4
    g:emit("game.weapon.upgraded", {}); g:tick(10)
    eq(g.E.flag("zeus_thunder"), 30000, "Dungeon.cs:1330-1333 the bank is capped at 30000")
  end)

  -- =================================================================================================================
  -- Weapon abilities (CustomEffects.cs)
  -- =================================================================================================================
  case("Chronicle Sword splash", function()
    local g = setup({supports = {"combat.damage"}, ops = function(g)
      g.fake:define_op("combat.damage", function(a)
        for _, m in pairs(g.fake.s.monsters) do if g.fake:handle(m) == a.entity then m.hp = m.hp - a.amount end end
        return {applied = true}
      end)
      g.fake:define_op("effects.damage_number", function() return {} end)
      g.fake:define_op("entities.tint", function() return {} end)
    end})
    equip(g, "toan", 297)
    local sp = function(x, z, hp) return g.fake:spawn_monster({hp = hp or 200, max_hp = 200, position = {x = x, y = 0, z = z}}) end
    local prim = sp(100, 0)
    local e49, e50, e150 = sp(0, 49), sp(0, -50), sp(150, 0)      -- e150 is 50 from the primary, 150 from the player
    local e299, e300, e0 = sp(0, 299), sp(0, 300), sp(0, 0)
    local weak = sp(-49, 0, 3)
    g:emit("game.enemy_hit", {attacker = "toan", native_weapon_id = 297, weapon_id = "chronicle:weapon:297", entity = g.fake:handle(prim), damage = 100})
    g:tick(10)
    eq(e49.hp, 150, "CustomEffects.cs:293-295 distance 49 (< 50): floor(100 / 2)")
    eq(e50.hp, 150, "CustomEffects.cs:299-304 distance 50: (300-50)/5 = 50%")
    eq(e150.hp, 170, "CustomEffects.cs:250,299 distance is to the PLAYER: 150 -> 30%")
    eq(e299.hp, 199, "CustomEffects.cs:299-303 distance 299: 0.2% raised to the 1% floor")
    eq(e300.hp, 200, "CustomEffects.cs:266 distance 300 is out of range")
    eq(e0.hp, 200, "CustomEffects.cs:268 distance 0 is skipped")
    eq(weak.hp, 1, "CustomEffects.cs:375-381 splash never kills: HP floor 1")
    eq(prim.hp, 200, "CustomEffects.cs:264 the enemy that was hit takes no splash")
    local before = e49.hp
    g:emit("game.enemy_hit", {attacker = "toan", native_weapon_id = 296, entity = g.fake:handle(prim), damage = 100}); g:tick(10)
    eq(e49.hp, before, "Dungeon.cs:114-121 only the Chronicle Sword splashes")
  end)

  case("Angel Gear", function()
    local function run(set2)
      local g, W = setup({ops = function(g, W)
        W.defs[313].instances = {{character = "xiao", slot = 0, equipped = true, flags = set2 << 8, stats = {}}}
      end})
      equip(g, "xiao", 313, {flags = set2 << 8})
      for _, c in ipairs({"toan", "xiao", "goro", "ruby", "ungaga", "osmond"}) do g.fake.s.chars[c].hp = 50 end
      g.fake.s.chars.goro.hp = 0
      g.fake.s.chars.ruby.hp = g.fake.s.chars.ruby.max_hp
      g:tick(20)
      return g
    end
    local g = run(0)
    eq(g.fake:hp("toan"), 51, "CustomEffects.cs:463 +1 HP (first heal at once)")
    eq(g.fake:hp("osmond"), 51, "CustomEffects.cs:468 the whole party")
    eq(g.fake:hp("xiao"), 51, "CustomEffects.cs:454-471 Xiao too when the weapon has no Heal")
    eq(g.fake:hp("goro"), 0, "CustomEffects.cs:465 HP 0 is not healed")
    eq(g.fake:hp("ruby"), g.fake.s.chars.ruby.max_hp, "CustomEffects.cs:466 full HP is not raised")
    g:tick(270)
    eq(g.fake:hp("toan"), 51, "CustomEffects.cs:429,474 nothing more before 5 s")
    g:tick(30)
    eq(g.fake:hp("toan"), 52, "CustomEffects.cs:429,474 +1 every 5000 ms")
    eq(run(8).fake:hp("xiao"), 50, "CustomEffects.cs:454 effect set 2 = 8 (Heal): Xiao skipped")
    eq(run(24).fake:hp("xiao"), 50, "CustomEffects.cs:454 set 2 = 24 (Heal+Critical, 24 % 16 = 8): Xiao skipped")
    eq(run(12).fake:hp("xiao"), 51, "CustomEffects.cs:454-455 set 2 = 12 (Heal+Drain, 12 % 16 > 11): counts as no Heal, Xiao healed")
  end)

  case("Tall Hammer", function()
    local g = setup()
    equip(g, "goro", 324)
    local m = g.fake:spawn_monster({hp = 50})
    local h = g.fake:handle(m)
    g:emit("game.enemy_hit", {attacker = "goro", native_weapon_id = 324, entity = h, damage = 5}); g:tick(20)
    check(math.abs(m.scale - 0.900085) < 1e-4, "CustomEffects.cs:512-526 one hit: 1000 steps of i*0.0001 from i=0.15 -> scale 1.0 - 0.099915 (got " .. tostring(m.scale) .. ")")
    g:emit("game.enemy_hit", {attacker = "goro", native_weapon_id = 324, entity = h, damage = 5}); g:tick(20)
    check(math.abs(m.scale - 0.80017) < 1e-4, "CustomEffects.cs:518-523 second hit: 0.80017 (got " .. tostring(m.scale) .. ")")
    local champ = g.fake:spawn_monster({hp = 50, scale = 1.5})
    if type(g.E.enemy_scales) == "table" then g.E.enemy_scales[g.fake:handle(champ)] = 1.5 end
    g:emit("game.enemy_hit", {attacker = "goro", native_weapon_id = 324, entity = g.fake:handle(champ), damage = 5}); g:tick(20)
    eq(champ.scale, 1.5, "CustomEffects.cs:518 size above 1.0 (a champion, 1.5) never shrinks")
  end)

  case("Inferno formula", function()
    local g = setup()
    local f = g.E.wx and g.E.wx.inferno_attack
    check(type(f) == "function", "interface: E.wx.inferno_attack")
    if type(f) ~= "function" then return end
    eq((f(100, 0, 50, 100, 100, 100)), 150, "CustomEffects.cs:541,564,568 total 100, 50% HP missing: 100 + 1*50")
    eq((f(199, 0, 50, 100, 0, 100)), 299, "CustomEffects.cs:564-566 199/100 = 1 (integer): +50 HP, +50 thirst (100%/2)")
    eq((f(99, 0, 10, 100, 10, 100)), 99, "CustomEffects.cs:564 total < 100: no boost")
    eq((f(300, 100, 25, 100, 50, 100)), 650, "CustomEffects.cs:559-566 400 capped at 350: 350 + 3*75 + 3*25")
    eq((f(100, 0, 100, 100, 75, 100)), 112, "CustomEffects.cs:566 1 * (25%/2 = 12.5) truncated to 12")
    eq((f(80, 40, 100, 100, 100, 100)), 120, "CustomEffects.cs:552-557 attachments count toward the total")
  end)

  case("Mobius Ring", function()
    local function run(atk, mag, flashes)
      local g, W = setup({supports = {"combat.orb_damage_set"}, ops = function(g, W)
        W.defs[341].instances = {{character = "ruby", slot = 0, equipped = true, stats = {attack = atk, magic = mag}}}
        g.fake:define_op("combat.orb_damage_set", function() return {} end)
      end})
      equip(g, "ruby", 341, {attack = atk, magic = mag})
      for i = 1, flashes do g:emit("game.player.charge", {character = "ruby", level = i, flash = true}); g:tick(2) end
      return g
    end
    local g = run(40, 10, 3)
    check(has_text(g, "Total damage 75"), "CustomEffects.cs:591,605,616 first flash: 50 + 50/2 = 75")
    check(has_text(g, "Total damage 112"), "CustomEffects.cs:605 second flash: 75 + 37 = 112")
    check(has_text(g, "Total damage 168"), "CustomEffects.cs:605 third flash: 112 + 56 = 168")
    local b
    for _, x in ipairs(g.fake:boxes()) do if x.text == "Total damage 75" then b = x end end
    eq(b and b.ms, 2000, "CustomEffects.cs:639 shown for sleep + 500 = 2000 ms")
    local h = run(5000, 1000, 2)
    check(has_text(h, "Total damage 9000"), "CustomEffects.cs:608 9000 is not over 9000")
    check(has_text(h, "Total damage is over 9000"), "CustomEffects.cs:608-610 13500: 'Total damage is over 9000'")
  end)

  case("Hercules' Wrath", function()
    for _, p in ipairs({{29, true}, {30, false}}) do
      local g = setup()
      equip(g, "ungaga", 356)
      local R = rng(g.E, {[100] = {p[1]}})
      g:tick(20)   -- baseline HP
      g.fake.s.chars.ungaga.hp = g.fake.s.chars.ungaga.hp - 5
      g:tick(20)
      eq(g.fake.s.chars.ungaga.status.stamina == true, p[2], "CustomEffects.cs:774-780 hurt, Next(100) = " .. p[1] .. ": Stamina " .. (p[2] and "given" or "not given"))
      check(R.count(100) >= 1, "CustomEffects.cs:774 rolled with Next(100)")
    end
  end)

  case("Babel's Spear", function()
    for _, p in ipairs({{5, 3}, {6, 0}}) do
      local stops = {}
      local g = setup({supports = {"combat.status_add"}, ops = function(g)
        g.fake:define_op("combat.status_add", function(a) stops[#stops + 1] = d(a); return {} end)
      end})
      equip(g, "ungaga", 357)
      local a = g.fake:spawn_monster({hp = 50})
      g.fake:spawn_monster({hp = 50, revealed = false})
      g.fake:spawn_monster({hp = 50})
      rng(g.E, {[100] = {p[1]}})
      g:emit("game.enemy_hit", {attacker = "ungaga", native_weapon_id = 357, entity = g.fake:handle(a), damage = 3}); g:tick(10)
      eq(#stops, p[2], "CustomEffects.cs:796-816 Next(100) = " .. p[1] .. ": stop on every rendered enemy (" .. p[2] .. ")")
      if p[2] > 0 then
        eq(stops[1].status, "stop", "CustomEffects.cs:801 freeze timer = Stop")
        eq(stops[1].duration_frames, 300, "CustomEffects.cs:801 300 frames (5 s)")
      end
    end
  end)

  case("Supernova", function()
    local function run(roll, effect)
      local stops = {}
      local g, W = setup({supports = {"combat.status_add"}, ops = function(g)
        g.fake:define_op("combat.status_add", function(a) stops[#stops + 1] = d(a); return {} end)
      end})
      equip(g, "osmond", 373)
      local m = g.fake:spawn_monster({hp = 50})
      local R = rng(g.E, {[100] = {roll}, [4] = {effect}})
      g:emit("game.enemy_hit", {attacker = "osmond", native_weapon_id = 373, entity = g.fake:handle(m), damage = 3}); g:tick(30)
      return stops, W.e11[g.fake:handle(m)] or {}, R
    end
    local s, e, R = run(10, 0)
    eq(s[1] and s[1].status, "stop", "CustomEffects.cs:852,859 Next(100) = 10 (<= 10, 11%), effect 0: Stop")
    eq(s[1] and s[1].duration_frames, 300, "CustomEffects.cs:859 freeze timer 300")
    check(R.count(4) == 1, "CustomEffects.cs:850 effect rolled with Next(4)")
    s = run(10, 3)
    eq(s[1] and s[1].status, "slow", "CustomEffects.cs:862 effect 3: Goo (slow)")
    s, e = run(10, 1)
    eq(e.poison, true, "CustomEffects.cs:860 effect 1: Poison")
    s, e = run(10, 2)
    eq(e.anger_frames, 300, "CustomEffects.cs:861 effect 2: Stamina (anger) timer 300")
    s, e, R = run(11, 0)
    eq(#s, 0, "CustomEffects.cs:852 Next(100) = 11: no effect")
    eq(R.count(4), 1, "CustomEffects.cs:849-850 the effect roll is drawn even when the proc fails")
  end)

  case("Star Breaker", function()
    for _, p in ipairs({{1, 1}, {2, 0}}) do
      local given = 0
      local g = setup({supports = {"items.attachment_give"}, ops = function(g)
        g.fake:define_item(90)
        local base = g.game.items.give
        g.fake:define_op("items.give", function(a) if tostring(a.id):match("90$") then given = given + (a.count or 1) end; return base(a) end)
        g.fake:define_op("items.attachment_give", function(a) if a.id == 90 then given = given + 1 end; return {added = true} end)
      end})
      equip(g, "osmond", 372)
      local m = g.fake:spawn_monster({hp = 50})
      rng(g.E, {[100] = {p[1]}})
      g.fake:kill_monster(m); g:tick(30)
      eq(given, p[2], "CustomEffects.cs:1024-1033 kill, Next(100) = " .. p[1] .. ": " .. (p[2] == 1 and "a Synthsphere (90)" or "nothing"))
      eq(has_text(g, "The Star Breaker sent\nyou a shooting star!"), p[2] == 1, "CustomEffects.cs:1036 message")
    end
  end)

  -- =================================================================================================================
  -- TQ-D2 D-pad element swap (Dayuppy.cs:586-701)
  -- =================================================================================================================
  case("element swap order", function()
    local g = setup()
    local nx = g.E.wx and g.E.wx.next_element
    check(type(nx) == "function", "interface: E.wx.next_element")
    if type(nx) ~= "function" then return end
    local all = {[0] = 5, 5, 5, 5, 5}
    eq(nx(0, "up", all, false), 5, "Dayuppy.cs:591-600 Up from Fire wraps to None")
    eq(nx(5, "up", all, false), 4, "Dayuppy.cs:604 Up from None: Holy")
    eq(nx(3, "up", {[0] = 5, 0, 0, 5, 0}, false), 0, "Dayuppy.cs:630-633 Up skips elements the weapon has none of")
    eq(nx(0, "up", all, true), 4, "Dayuppy.cs:593-595 Ruby: Up from Fire goes to Holy (no None)")
    eq(nx(0, "up", {[0] = 5, 0, 0, 5, 0}, true), 3, "Dayuppy.cs:593-633 Ruby: Up from Fire skips an empty Holy")
    eq(nx(3, "down", all, false), 4, "Dayuppy.cs:665 Down from Wind: Holy")
    eq(nx(4, "down", all, false), 5, "Dayuppy.cs:659 Down from Holy: None")
    eq(nx(5, "down", all, false), 0, "Dayuppy.cs:647-649 Down from None: Fire")
    eq(nx(4, "down", all, true), 0, "Dayuppy.cs:653-655 Ruby: Down from Holy wraps to Fire")
    eq(nx(5, "down", {[0] = 0, 5, 0, 0, 0}, false), 1, "Dayuppy.cs:685-693 Down skips empty elements")
    eq(nx(1, "down", {[0] = 0, 5, 0, 0, 0}, false), 5, "Dayuppy.cs:696-698 None is always allowed for others")
  end)
end
