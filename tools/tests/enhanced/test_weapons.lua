-- Tests of tools/enhanced/features/weapons_*.lua. The fake has no weapon-definition ops, so each test installs its own
-- (weapons.get / list / definition_set / attachments_get ...) with fake:define_op BEFORE the mod loads.
return function(T)
  local check, eq = T.check, T.eq
  local CH = {"toan", "xiao", "goro", "ruby", "ungaga", "osmond"}

  local function owner_of(id)
    if id <= 298 then return "toan" elseif id <= 313 then return "xiao" elseif id <= 330 then return "goro"
    elseif id <= 346 then return "ruby" elseif id <= 362 then return "ungaga" else return "osmond" end
  end

  -- setup{context, supports, ops = function(g, W)}: W.defs[id], W.sets (definition_set log)
  local function setup(o)
    o = o or {}
    local sup = {"game.enemy_hit", "game.weapon.upgraded", "game.player.hit", "game.player.charge", "game.dungeon.door_opened",
                 "game.dungeon.generated"}
    for _, s in ipairs(o.supports or {}) do sup[#sup + 1] = s end
    local g = T.new_game({no_load = true, context = o.context or "dungeon", supports = sup})
    local W = {defs = {}, sets = {}, fake = g.fake}
    for id = 257, 376 do
      W.defs[id] = {id = "chronicle:weapon:" .. id, item_no = id, native_item_no = id, owner = owner_of(id),
        stats = {attack = 10, endurance = 5, speed = 5, magic = 3, durability = 50}, stat_caps = {attack = 99, magic = 40},
        elements = {0, 0, 0, 0, 0}, monster_effectiveness = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0}, socket_count = 2,
        build_up_masks = {0, 0}, flags = 0, instances = {}}
    end
    local function d(v)
      if type(v) ~= "table" then return v end
      local t = {}
      for k, x in pairs(v) do t[k] = d(x) end
      return t
    end
    for id = 257, 376 do g.fake:define_weapon({item_no = id, owner = owner_of(id)}) end
    g.fake:define_op("weapons.get", function(sel)
      local no = type(sel) == "table" and sel.id or sel
      if type(no) == "string" then no = tonumber(no:match("(%d+)$")) end
      if not W.defs[no] then return nil, {code = "failed", message = "no weapon"} end
      return d(W.defs[no])
    end)
    g.fake:define_op("weapons.list", function()
      local t = {}
      for id = 257, 376 do t[#t + 1] = {item_no = id} end
      return t
    end)
    g.fake:define_op("weapons.definition_set", function(a)
      local w = W.defs[a.id]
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
      return {item_no = a.id, changed = true}
    end)
    if o.ops then o.ops(g, W) end
    g.mod.on_load()
    if os.getenv('WDBG') then for _, l in ipairs(g.fake.s.logs) do if l.level == 'error' or l.message:find('weapons_') and not l.message:find('is off') then print(l.message) end end end
    return g, W
  end

  -- weapons.get carries the 6-byte hole[]: the extra socket is a read-modify-write of it (merged engine)
  do
    local g, W = setup({ops = function(g, W)
      W.defs[271].hole = {2, 1, 0, 0, 2, 0}      -- not the retail shape: a byte the mod must keep
      W.defs[357].hole = {2, 1, 1, 0, 0, 9}
    end})
    T.deep_eq(W.defs[271].hole, {2, 1, 1, 0, 2, 0}, "Heaven's Cloud: byte 3 set, the other bytes read from weapons.get are kept")
    T.deep_eq(W.defs[357].hole, {2, 1, 1, 1, 0, 9}, "Babel's Spear: byte 4 set, the sixth byte kept")
  end

  -- PW-11..18 ------------------------------------------------------------------------------------------------------
  do
    local g, W = setup()
    local b = W.defs[259]
    eq(b.stats.endurance, 30, "PW-11 Baselard endurance 30")
    eq(W.defs[263].stats.speed, 70, "Antique Sword speed 70")
    eq(W.defs[263].elements[1], 15, "Antique Sword fire 15")
    local k = W.defs[265]
    eq(k.stats.durability, 50, "Kitchen Knife whp 50")
    eq(k.elements[3], 8, "Kitchen Knife thunder 8 (value written, not the comment)")
    eq(k.monster_effectiveness[3], 90, "Kitchen Knife sea 90")
    eq(W.defs[269].flags, 32 << 8, "Macho Sword effect set 2 = Abs Up in the flags high byte")
    eq(W.defs[311].flags, 16 << 8, "Matador critical")
    eq(W.defs[271].socket_count, 3, "Heaven's Cloud third socket")
    eq(W.defs[357].socket_count, 4, "Babel's Spear fourth socket")
    T.deep_eq(W.defs[271].hole, {2, 1, 1, 0, 0, 0}, "Heaven's Cloud hole[] (W-01: sockets via hole, not hole_num)")
    T.deep_eq(W.defs[357].hole, {2, 1, 1, 1, 0, 0}, "Babel's Spear hole[]")
    eq(W.defs[292].monster_effectiveness[10], 8, "7 Branch mage 8")
    eq(W.defs[298].stat_caps.attack, 999, "Chronicle 2 max attack 999")
    eq(W.defs[333].build_up_masks[1], 8200, "Bandit's Ring build-up (Int at +0)")
    eq(W.defs[343].build_up_masks[1], 8256, "Pocklekul build-up (UShort)")
    eq(W.defs[333].stat_caps.attack, 50, "Bandit's Ring max attack 50")
    eq(W.defs[344].stat_caps.magic, 65, "Thorn Armlet max magic 65")
    eq(W.defs[343].elements[5], 0, "Pocklekul holy 0")
    -- additive loops: +10/+10/+15 Ungaga except Babel's Spear and the broken stick 347
    eq(W.defs[348].stats.attack, 20, "Ungaga stick attack +10")
    eq(W.defs[348].stat_caps.attack, 109, "Ungaga stick max attack +10")
    eq(W.defs[348].stats.endurance, 20, "Ungaga stick endurance +15")
    eq(W.defs[357].stats.attack, 10, "Babel's Spear is excluded from the Ungaga loop")
    eq(W.defs[347].stats.attack, 10, "Broken Fighting Stick untouched")
    eq(W.defs[364].stats.attack, 25, "Osmond gun attack +15")
    eq(W.defs[375].stat_caps.attack, 114, "Osmond gun max attack +15")
    eq(W.defs[363].stats.attack, 10, "Broken Machine Gun untouched")
    eq(W.defs[369].build_up_masks[1], 386, "Skunk build-up 386")
    -- D4: Athena's Armlet row is not applied
    eq(W.defs[340].flags, 0, "D4: Athena's Armlet gets no Abs Up (upstream wrote the wrong row)")
    -- one definition_set per weapon
    local seen = {}
    for _, s in ipairs(W.sets) do check(not seen[s.id] or s.flags, "one balance write per weapon " .. s.id); seen[s.id] = true end
  end

  do -- guard: already patched table is left alone; Kitchen Knife build-up bytes 5-6 cleared
    local g, W = setup({ops = function(g, W) W.defs[259].stats.endurance = 30; W.defs[348].stats.attack = 10 end})
    eq(W.defs[348].stats.attack, 10, "Baselard endurance 30 means already patched: nothing applied again")
    local g2, W2 = setup({ops = function(g, W) W.defs[265].build_up_masks = {0xFFFFFFFF, 0xFFFFFFFF} end})
    eq(W2.defs[265].build_up_masks[1], 0xFFFFFFFF, "Kitchen Knife mask0 untouched")
    eq(W2.defs[265].build_up_masks[2], 0xFF0000FF, "Kitchen Knife build-up bytes 5-6 cleared")
  end

  do -- engine without definition_set: the features are off, the mod loads
    local g = T.new_game({no_load = true, unsupported = {"weapons.definition_set"}})
    g.mod.on_load()
    check(#g.fake:error_logs() == 0, "no error without weapons.definition_set")
  end

  -- Lamb thresholds / prices ----------------------------------------------------------------------------------------
  do
    local calls = {}
    local g = setup({ops = function(g, W) g.fake:define_op("game.constants_set", function(a) calls[#calls + 1] = a; return {changed = true} end) end})
    local lamb
    for _, c in ipairs(calls) do if c.lamb_wolf_threshold then lamb = c end end
    eq(lamb and lamb.lamb_wolf_threshold, 0.5, "PW-13 Lamb wolf threshold 0.5")
    eq(lamb and lamb.lamb_human_threshold, 0.5, "PW-13 Lamb stat threshold 0.5")
    local g2 = setup()
    eq(g2.fake:price(259).buy, 500, "Baselard buy 500")
    eq(g2.fake:price(259).sell, 167, "Baselard sell 167")
    eq(g2.fake:price(298).buy, 32767, "Chronicle 2 buy clamped to the engine's 32767")
    eq(g2.fake:price(298).sell, 15000, "Chronicle 2 sell 15000")
    eq(g2.fake:price(375).buy, 9000, "Swallow buy 9000")
  end

  -- PW-19 -----------------------------------------------------------------------------------------------------------
  local function rolls(seq)
    local i = 0
    return function(a, b) i = i + 1; return seq[i] or 99 end
  end
  do
    local g, W = setup()
    -- Heaven's Cloud: outer < 50, inner < 50 -> poison (32, set 2 cleared); all others get 99 (no effect)
    g:tick(2)   -- the first tick runs other modules' on_state_loaded rolls
    g.E.rng.next = rolls({10, 10})
    g:tick(60)    -- E.every runs once per 60 ticks; any 60-tick window holds exactly one pass
    eq(W.defs[271].flags, 32, "Heaven's Cloud rolled Poison")
    g.E.rng.next = rolls({10, 90})
    g:tick(60)
    eq(W.defs[271].flags, 16 << 8, "Heaven's Cloud rolled Critical (set 1 cleared)")
    g.E.rng.next = rolls({90})
    g:tick(60)
    eq(W.defs[271].flags, 0, "Heaven's Cloud rolled nothing")
    eq(W.defs[293].flags, 0, "Dusack: no effect on a failed roll")
    -- order: Heaven, Dark, BigBang, Atlamillia (2 draws when outer succeeds), Dusack ...
    g.E.rng.next = rolls({99, 99, 99, 99, 10})
    g:tick(60)
    eq(W.defs[293].flags, 128, "Dusack rolled Steal (the 'Dagger' block)")
    g.E.rng.next = rolls({99, 10, 90})
    g:tick(60)
    eq(W.defs[273].flags, 64, "Dark Cloud rolled Stop (set 1 only)")
    g.E.rng.next = rolls({99, 99, 99, 99, 10})
    g:tick(60)
    local n = #W.sets
    g.E.rng.next = rolls({99, 99, 99, 99, 10})
    g:tick(60)
    eq(#W.sets, n, "an unchanged roll writes nothing")
  end

  -- PW-10 -----------------------------------------------------------------------------------------------------------
  do
    local att = {}
    local g, W = setup({context = "town", ops = function(g, W)
      W.defs[258].instances = {{character = "toan", slot = 0, level = 2, equipped = true,
        stats = {attack = 20, endurance = 10, speed = 10, magic = 5}, elements = {0, 0, 0, 0, 0}}}
      W.defs[260].instances = {{character = "toan", slot = 1, level = 2, equipped = false,
        stats = {attack = 30, endurance = 10, speed = 10, magic = 5}, elements = {0, 0, 0, 0, 0}}}
      g.fake:define_op("weapons.attachments_get", function(a)
        local first = att[a.character .. a.slot]
        return {attachments = {first or {slot = 0, occupied = false}}}
      end)
      g.fake:define_op("weapons.stats_set", function(a)
        local w = W.defs[a.id].instances
        for _, i in ipairs(w) do if i.slot == a.slot then
          if a.level then i.level = a.level end
          for _, k in ipairs({"attack", "endurance", "speed", "magic"}) do if a[k] then i.stats[k] = a[k] end end end end
        return {changed = true}
      end)
    end})
    g:tick(250)
    eq(W.defs[258].instances[1].stats.attack, 20, "no sphere: nothing changes")
    att.toan0 = {slot = 0, occupied = true, item_no = 90, sphere_weapon_no = 0}
    att.toan1 = {slot = 0, occupied = true, item_no = 90, sphere_weapon_no = 0}
    g:tick(250)
    local s = W.defs[258].instances[1].stats
    eq(s.attack, 23, "PW-10 empty sphere: +5-level (3) attack")
    eq(s.magic, 8, "magic +3")
    g:tick(250)
    eq(W.defs[258].instances[1].stats.attack, 23, "applied once")
    -- D4: removing the sphere reverts the SAME weapon, and slot 1's state is untouched
    att.toan0 = nil
    g:tick(250)
    eq(W.defs[258].instances[1].stats.attack, 20, "sphere removed: the weapon is reverted")
    eq(W.defs[260].instances[1].stats.attack, 33, "D4: the other weapon keeps its +3 (no cross-slot reset)")
    att.toan1 = nil
    g:tick(250)
    eq(W.defs[260].instances[1].stats.attack, 30, "the other weapon reverts later with its own stored value")
    att.toan0 = {slot = 0, occupied = true, item_no = 90, sphere_weapon_no = 7}
    g:tick(250)
    eq(W.defs[258].instances[1].stats.attack, 20, "a synthesised sphere does not count")
  end

  -- RS-36 -----------------------------------------------------------------------------------------------------------
  do
    local g, W = setup({context = "town", ops = function(g, W)
      W.defs[296].instances = {{character = "toan", slot = 2, level = 1, equipped = false, stats = {}, elements = {0, 0, 40, 0, 0}}}
      g.fake:define_op("weapons.stats_set", function(a) W.defs[296].instances[1].elements = a.elem; return {changed = true} end)
    end})
    local f = g.E.wx.zeus_max_attack
    eq(f(0), 199, "SoZ max attack at 0 banked")
    eq(f(200), 299, "at 200"); eq(f(201), 299, "201"); eq(f(203), 300, "203 -> 299 + 1")
    eq(f(500), 399, "500"); eq(f(1000), 499, "1000"); eq(f(1010), 500, "1010"); eq(f(2000), 599, "2000"); eq(f(2040), 601, "2040")
    g.fake:enter_town()
    eq(W.defs[296].stat_caps.attack, 199, "applied on load with nothing banked")
    W.defs[296].instances[1].level = 2
    g:emit("game.weapon.upgraded", {})
    eq(g.E.flag("zeus_thunder"), 40, "level-up banks the weapon's Thunder")
    eq(W.defs[296].instances[1].elements[3], 0, "the weapon's Thunder is zeroed")
    eq(W.defs[296].stat_caps.attack, 219, "max attack = 199 + 40/2")
    W.defs[296].instances[1].elements = {0, 0, 29990, 0, 0}
    W.defs[296].instances[1].level = 3
    g:emit("game.weapon.upgraded", {})
    eq(g.E.flag("zeus_thunder"), 30000, "bank capped at 30000")
    W.defs[296].stat_caps.attack = 1
    g.fake:emit("game.scene.entered", {scene_id = "town"})
    eq(W.defs[296].stat_caps.attack, 599 + 28000 // 20, "re-applied after load / scene entry")
  end

  -- Abilities -------------------------------------------------------------------------------------------------------
  local function dungeon_world(g, char, weapon, extra)
    g.fake.s.active = char
    local slot = 0
    g.fake.s.weapons[char][slot] = {item_no = weapon, level = 1, attack = 40, endurance = 5, speed = 5, magic = 5, durability = 50,
      durability_f = 50.0, elements = {0, 0, 0, 0, 0}, vs_monster = {}, flags = 0, experience = 0}
    g.fake.s.equipped[char] = slot
    if g.E.uncache then g.E.uncache() end   -- E.player() caches per tick
  end
  local function use_fake_weapons(g, W)
    -- player.get of the fake reads S.weapons; weapons.get stays the test's
  end

  do -- Bone Rapier
    local calls = {}
    local g, W = setup({supports = {"dungeons.bone_door_rule_set"}, ops = function(g, W)
      g.fake:define_op("dungeons.bone_door_rule_set", function(a) calls[#calls + 1] = a.open_with; return {changed = true} end)
    end})
    g.fake.s.weapons.toan[0] = {item_no = 290, level = 1, attack = 1, endurance = 1, speed = 1, magic = 1, durability = 5, durability_f = 5.0, elements = {}, vs_monster = {}, flags = 0, experience = 0}
    g.fake.s.equipped.toan = 0
    g:tick(20)
    eq(calls[#calls], "square", "RS-43 equipped: bone doors open with Square")
    g:emit("game.dungeon.door_opened", {kind = "bone"})
    eq(#g.fake:boxes() + #g.fake.s.notices, 1, "the Rattle me bones message shows")
    g:emit("game.dungeon.door_opened", {kind = "bone"})
    eq(#g.fake:boxes() + #g.fake.s.notices, 1, "only once per floor")
    g.fake.s.equipped.toan = nil
    g:tick(20)
    eq(calls[#calls], "default", "unequipped: back to the default rule")
    eq(#calls, 2, "only on change")
  end

  do -- Chronicle Sword
    local dmg, poison, nums = {}, {}, {}
    local g, W = setup({supports = {"effects.damage_number", "combat.damage"}, ops = function(g, W)
      g.fake:define_op("combat.damage", function(a) dmg[#dmg + 1] = a; return {} end)
      g.fake:define_op("effects.damage_number", function(a) nums[#nums + 1] = a; return {} end)
      g.fake:define_op("entities.tint", function(a) return {} end)
    end})
    g.fake.s.weapons.toan[0] = {item_no = 297, level = 1, attack = 1, endurance = 1, speed = 1, magic = 1, durability = 5, durability_f = 5.0, elements = {}, vs_monster = {}, flags = 0, experience = 0}
    g.fake.s.equipped.toan = 0
    local prim = g.fake:spawn_monster({hp = 100, position = {x = 10, y = 0, z = 0}})
    local near = g.fake:spawn_monster({hp = 100, position = {x = 30, y = 0, z = 0}})     -- d 30: half
    local mid = g.fake:spawn_monster({hp = 100, position = {x = 0, y = 0, z = 200}})     -- d 200: 20%
    local far = g.fake:spawn_monster({hp = 100, position = {x = 400, y = 0, z = 0}})
    local weak = g.fake:spawn_monster({hp = 3, position = {x = 0, y = 0, z = 60}})        -- d 60: 80% -> floor
    g.fake:emit("game.enemy_hit", {attacker = "toan", native_weapon_id = 297, entity = g.fake:handle(prim), damage = 50})
    local by = {}
    for _, d in ipairs(dmg) do by[d.entity] = d.amount end
    eq(by[g.fake:handle(near)], 25, "d < 50: floor(dmg/2)")
    eq(by[g.fake:handle(mid)], 10, "d = 200: floor(50 * 20 / 100)")
    eq(by[g.fake:handle(weak)], 2, "HP floor 1: damage hp - 1")
    check(by[g.fake:handle(prim)] == nil and by[g.fake:handle(far)] == nil, "the primary and far enemies take nothing")
    eq(#nums, 3, "a number per splashed enemy")
    g.fake:emit("game.enemy_hit", {attacker = "toan", native_weapon_id = 296, entity = g.fake:handle(prim), damage = 50})
    eq(#dmg, 3, "another weapon: no splash")
  end

  do -- Angel Gear
    local g, W = setup({ops = function(g, W)
      W.defs[313].instances = {{character = "xiao", slot = 0, equipped = true, flags = 0, stats = {}}}
    end})
    dungeon_world(g, "xiao", 313)
    for _, c in ipairs(CH) do g.fake.s.chars[c].hp = 50 end
    g.fake.s.chars.goro.hp = 0
    g:tick(20)
    eq(g.fake:hp("toan"), 51, "RS-47 first +1 HP at once")
    eq(g.fake:hp("xiao"), 51, "Xiao too without Heal")
    eq(g.fake:hp("goro"), 0, "a fallen character is not healed")
    g:tick(120)
    eq(g.fake:hp("toan"), 51, "not before 5 s")
    g:tick(200)
    eq(g.fake:hp("toan"), 52, "+1 per 5 s")
    W.defs[313].instances[1].flags = 8 << 8
    g:tick(320)
    check(g.fake:hp("xiao") == 52, "Xiao skipped when her weapon has Heal (hp stays)")
    g.fake.s.chars.ruby.hp = g.fake.s.chars.ruby.max_hp
    local before = g.fake:hp("ruby")
    g:tick(320)
    eq(g.fake:hp("ruby"), before, "full HP is not healed")
  end

  do -- Tall Hammer
    local scales = {}
    local g = setup({ops = function(g, W) end})
    dungeon_world(g, "goro", 324)
    local m = g.fake:spawn_monster({hp = 50})
    local h = g.fake:handle(m)
    g.fake:emit("game.enemy_hit", {attacker = "goro", native_weapon_id = 324, entity = h, damage = 5})
    check(math.abs(m.scale - (1.0 - 0.099915)) < 1e-9, "RS-48 -0.099915 per hit")
    for _ = 1, 10 do g.fake:emit("game.enemy_hit", {attacker = "goro", native_weapon_id = 324, entity = h, damage = 5}) end
    eq(m.scale, 0.5, "floor at the engine's 0.5 minimum")
    local champ = g.fake:spawn_monster({hp = 50})
    g.E.enemy_scales[g.fake:handle(champ)] = 1.5
    g.fake:emit("game.enemy_hit", {attacker = "goro", native_weapon_id = 324, entity = g.fake:handle(champ), damage = 5})
    eq(champ.scale, 1.0, "a champion (1.5) never shrinks")
  end

  do -- Inferno formula
    local g = setup()
    local f = g.E.wx.inferno_attack
    -- total 120: t//100 = 1; hp 50% missing -> +50; thirst 40% missing -> +20
    eq((f(100, 20, 50, 100, 60, 100)), 120 + 50 + 20, "RS-49 integer formula")
    eq((f(300, 100, 100, 100, 100, 100)), 350, "capped at 350")
    eq((f(99, 0, 1, 100, 100, 100)), 99, "total < 100: t//100 = 0 -> no boost")
    eq((f(250, 0, 30, 100, 100, 100)), 250 + math.floor(2 * 70.0), "t//100 = 2, 70% missing")
  end

  do -- Tall Hammer on the engine with player.weapon_runtime_set: the 0.05 scale floor, not 0.5
    local g = setup({supports = {"player.weapon_runtime_set"}, ops = function(g) g.fake:engine_ops({"player.weapon_runtime_set"}) end})
    dungeon_world(g, "goro", 324)
    local m = g.fake:spawn_monster({hp = 50})
    local h = g.fake:handle(m)
    for _ = 1, 10 do g.fake:emit("game.enemy_hit", {attacker = "goro", native_weapon_id = 324, entity = h, damage = 5}) end
    check(m.scale < 0.5 and math.abs(m.scale - (1.0 - 8 * 0.099915)) < 1e-6,
      "RS-48 with the 0.05 floor the hits shrink past 0.5 to the C#'s ~0.2 (got " .. tostring(m.scale) .. ")")
  end

  do -- Inferno on the engine with player.weapon_runtime_set: the attack is sent, no multiplier formula
    local sets, clears, formulas = {}, 0, 0
    local g, W = setup({supports = {"combat.register_formula", "player.weapon_runtime_set", "player.weapon_runtime_clear", "weapons.attachments_get"},
      ops = function(g, W)
        g.fake:engine_ops({"player.weapon_runtime_set", "player.weapon_runtime_clear"}, {
          ["player.weapon_runtime_set"] = function(a) sets[#sets + 1] = a.attack; return {attack = a.attack, base_attack = 0} end,
          ["player.weapon_runtime_clear"] = function() clears = clears + 1; return {cleared = true} end})
        g.fake:define_op("weapons.attachments_get", function() return {attachments = {}} end)
        g.fake:define_op("combat.register_formula", function() formulas = formulas + 1; return {} end)
      end})
    dungeon_world(g, "goro", 329)            -- attack 40; Goro at full HP and thirst: no boost
    g:tick(20)
    eq(sets[#sets], 40, "RS-49 the live weapon's attack goes to player.weapon_runtime_set")
    eq(formulas, 0, "...and no multiplier formula is registered")
    local n = #sets
    g:tick(20)
    eq(#sets, n, "an unchanged attack is not sent again")
    g.fake.s.weapons.goro[0].attack = 150; g.E.uncache()
    g.fake.s.chars.goro.hp = 1
    g:tick(20)
    check(sets[#sets] > 150 and sets[#sets] <= 32767, "hurt: the attack rises (" .. tostring(sets[#sets]) .. ")")
    g.fake.s.equipped.goro = nil
    g.E.uncache()
    g:tick(20)
    eq(clears, 1, "unequipped: player.weapon_runtime_clear hands the attack back")
  end

  do -- Chronicle Sword: the engine's player_distance wins over the XZ distance
    local dmg = {}
    local g = setup({supports = {"effects.damage_number", "combat.damage"}, ops = function(g)
      g.fake:define_op("combat.damage", function(a) dmg[#dmg + 1] = a; return {} end)
      g.fake:define_op("effects.damage_number", function() return {} end)
      g.fake:define_op("entities.tint", function() return {} end)
    end})
    g.fake.s.weapons.toan[0] = {item_no = 297, level = 1, attack = 1, endurance = 1, speed = 1, magic = 1, durability = 5, durability_f = 5.0, elements = {}, vs_monster = {}, flags = 0, experience = 0}
    g.fake.s.equipped.toan = 0
    local prim = g.fake:spawn_monster({hp = 100, position = {x = 10, y = 0, z = 0}})
    local a = g.fake:spawn_monster({hp = 100, position = {x = 30, y = 0, z = 0}})     -- XZ d 30 (half), engine says 200 (20%)
    local b = g.fake:spawn_monster({hp = 100, position = {x = 400, y = 0, z = 0}})    -- XZ 400 (none), engine says 100 (40%)
    local orig = g.game.entities.query
    g.fake:define_op("entities.query", function(q)
      local r = orig(q)
      for _, m in ipairs(r.entities) do
        if m.entity_id == g.fake:handle(a) then m.player_distance = 200 elseif m.entity_id == g.fake:handle(b) then m.player_distance = 100 end
      end
      return r
    end)
    g.fake:emit("game.enemy_hit", {attacker = "toan", native_weapon_id = 297, entity = g.fake:handle(prim), damage = 50})
    local by = {}
    for _, d in ipairs(dmg) do by[d.entity] = d.amount end
    eq(by[g.fake:handle(a)], 10, "RS-45 d = 200 from player_distance: floor(50 * 20 / 100), not the XZ half")
    eq(by[g.fake:handle(b)], 20, "d = 100 from player_distance: hit although the XZ distance is 400")
  end

  do -- Mobius Ring: E9 release info with orb_ids
    local orbs = {}
    local g, W = setup({supports = {"combat.orb_damage_set"}, ops = function(g, W)
      W.defs[341].instances = {{character = "ruby", slot = 0, equipped = true, stats = {magic = 10}}}
      g.fake:define_op("combat.orb_damage_set", function(a) orbs[#orbs + 1] = a.damage; return {orbs = 1} end)
    end})
    dungeon_world(g, "ruby", 341)
    g:emit("game.player.charge", {character = "ruby", level = 1, flash = true})
    g:emit("game.player.charge", {character = "ruby", flash = false, released = true, orb_ids = {3, 4}})
    g:tick(12)
    eq(orbs[#orbs], 75, "RS-50 a release with orb_ids keeps writing the charged damage")
    local n = #orbs
    g:tick(12)
    check(#orbs > n, "...repeatedly while the orbs fly")
    g:emit("game.player.charge", {character = "ruby", level = 1, flash = true})
    g:emit("game.player.charge", {character = "ruby", flash = false, released = true, orb_ids = {}})
    n = #orbs
    g:tick(12)
    eq(#orbs, n, "a release with an empty orb_ids (cancelled charge) stops the window: nothing written")
  end

  do -- Hercules, Babel, Supernova, Star Breaker
    local stat, stops = {}, {}
    local g = setup({supports = {"combat.status_add"}, ops = function(g, W)
      g.fake:define_op("combat.status_add", function(a) stops[#stops + 1] = a; return {} end)
    end})
    dungeon_world(g, "ungaga", 356)
    g:tick(20)   -- baseline HP
    g.E.rng.next = function() return 10 end
    g.fake.s.chars.ungaga.hp = g.fake.s.chars.ungaga.hp - 5   -- any HP drop (not only a hit event)
    g:tick(20)
    check(g.fake.s.chars.ungaga.status.stamina, "RS-52 30%: Stamina when hurt")
    g.fake.s.chars.ungaga.status.stamina = nil
    g.E.rng.next = function() return 30 end
    g.fake.s.chars.ungaga.hp = g.fake.s.chars.ungaga.hp - 5
    g:tick(20)
    check(not g.fake.s.chars.ungaga.status.stamina, "roll 30 is not < 30")
    dungeon_world(g, "ungaga", 357)
    local a = g.fake:spawn_monster({hp = 50})
    local b = g.fake:spawn_monster({hp = 50, revealed = false})
    g.E.rng.next = function() return 5 end
    g.fake:emit("game.enemy_hit", {attacker = "ungaga", native_weapon_id = 357, entity = g.fake:handle(a), damage = 1})
    eq(#stops, 2, "RS-53 6%: stop every enemy on the floor (state == 2; the fake cannot tell unrevealed ones, the engine refuses them)")
    eq(stops[1].duration_frames, 300, "5 s stop")
    g.E.rng.next = function() return 6 end
    g.fake:emit("game.enemy_hit", {attacker = "ungaga", native_weapon_id = 357, entity = g.fake:handle(a), damage = 1})
    eq(#stops, 2, "roll 6 does not proc")
    -- Supernova: 11% (<= 10), effect by Next(4)
    stops = {}
    dungeon_world(g, "osmond", 373)
    local seq = {10, 3}   -- proc, effect 3 = goo (slow)
    local i = 0
    g.E.rng.next = function() i = i + 1; return seq[i] or 99 end
    g.fake:emit("game.enemy_hit", {attacker = "osmond", native_weapon_id = 373, entity = g.fake:handle(a), damage = 1})
    g.fake:emit("game.enemy_hit", {attacker = "osmond", native_weapon_id = 373, entity = g.fake:handle(a), damage = 1})
    g:tick(35)   -- spread first run: 15..29 frames
    eq(#stops, 1, "RS-54 one roll per enemy per 250 ms window")
    eq(stops[1] and stops[1].status, "slow", "effect 3 = goo")
    -- Star Breaker
    local given = {}
    g.fake:define_op("items.give", function(x) given[#given + 1] = x; return {} end)
    g.E.rng.next = function() return 1 end
    dungeon_world(g, "osmond", 372)
    g.fake:emit("game.enemy_defeated", {})
    g.fake:emit("game.enemy_defeated", {})
    g:tick(20)
    eq(#given, 1, "RS-55 one roll for kills in a window; 2% -> Synthsphere")
  end

  do -- 7th Heaven
    local bag, given = {}, {}
    local g = setup({supports = {"items.attachments_bag", "items.attachment_give"}, ops = function(g, W)
      g.fake:define_op("items.attachments_bag", function() return {attachments = bag} end)
      g.fake:define_op("items.attachment_give", function(a) given[#given + 1] = a; bag[#bag + 1] = {slot = #bag, id = a.id, stats = a.stats}; return {} end)
    end})
    dungeon_world(g, "toan", 295)
    g:tick(20)
    bag[#bag + 1] = {slot = 0, id = 82, stats = {ice = 3}}
    g:tick(20)
    eq(#given, 1, "RS-44 a new non-gem attachment is copied")
    eq(given[1].id, 82, "same id")
    g:tick(40)
    eq(#given, 1, "the copy is not copied again")
    g.E.rng.next = function() return 60 end
    bag[#bag + 1] = {slot = 2, id = 96, stats = {}}
    g:tick(20)
    eq(#given, 1, "a gem needs a 50% roll")
    g.E.rng.next = function() return 10 end
    bag[#bag + 1] = {slot = 3, id = 97, stats = {}}
    g:tick(20)
    eq(#given, 2, "gem copied when roll < 50")
  end

  do -- Secret Armlet
    local circles = {{index = 0, effect = 7, used = false}, {index = 1, effect = 2, used = false}}
    local g = setup({supports = {"dungeons.circles_get", "dungeons.circles_set"}, ops = function(g, W)
      g.fake:define_op("dungeons.circles_get", function() return {back_floor = false, circles = circles} end)
      g.fake:define_op("dungeons.circles_set", function(a) for _, c in ipairs(a.circles) do circles[c.index + 1].effect = c.effect end; return {} end)
    end})
    g.E.rng.next = function(n) return n - 1 end
    dungeon_world(g, "ruby", 345)
    g:tick(20)
    eq(circles[1].effect, 4, "RS-51 negative circle becomes Next(5)")
    eq(circles[2].effect, 2, "a positive circle is left")
    dungeon_world(g, "ruby", 341)
    g:tick(20)
    eq(circles[2].effect, 9, "unequipped: circles re-rolled Next(10)")
  end

  do -- Mobius Ring
    local orbs = {}
    local g, W = setup({supports = {"combat.orb_damage_set"}, ops = function(g, W)
      W.defs[341].instances = {{character = "ruby", slot = 0, equipped = true, stats = {magic = 10}}}
      g.fake:define_op("combat.orb_damage_set", function(a) orbs[#orbs + 1] = a.damage; return {} end)
    end})
    dungeon_world(g, "ruby", 341)       -- attack 40 + magic 10 = 50
    g:emit("game.player.charge", {character = "ruby", level = 1, flash = true})
    check(g.fake:last_notice():find("Total damage 75"), "RS-50 first flash: 50 + 25")
    g:emit("game.player.charge", {character = "ruby", level = 2, flash = true})
    check(g.fake:last_notice():find("Total damage 112"), "second flash: 75 + 37")
    g:tick(6)
    eq(orbs[#orbs], 112, "orb damage set after the flash")
    g:emit("game.player.charge", {character = "ruby", level = 1, flash = true})
    check(g.fake:last_notice():find("Total damage 75"), "a new charge starts again")
  end

  -- Chronicle 2 -----------------------------------------------------------------------------------------------------
  do
    local g, W = setup({supports = {"items.storage"}, ops = function(g, W)
      g.fake:define_op("items.storage", function() return {items = {}, weapons = {}} end)
    end})
    check(not g.E.chronicle2_owned(), "RS-46 not owned")
    W.defs[298].instances = {{character = "toan", slot = 3}}
    check(g.E.chronicle2_owned(), "owned in Toan's weapons")
    W.defs[298].instances = {}
    local g2 = setup({supports = {"items.storage"}, ops = function(g, W)
      g.fake:define_op("items.storage", function() return {items = {}, weapons = {298}} end)
    end})
    check(g2.E.chronicle2_owned(), "owned in storage")
  end

  -- TQ-D2 -----------------------------------------------------------------------------------------------------------
  do
    local N = function(...) return ... end
    local up = function(e, a, s) return setup and nil end
  end
  do
    local g = setup()
    local nx = g.E.wx.next_element
    local all = {[0] = 1, 1, 1, 1, 1}
    eq(nx(0, "up", all, false), 5, "Up from Fire wraps to None")
    eq(nx(5, "up", all, false), 4, "Up from None: Holy")
    eq(nx(0, "up", all, true), 4, "Ruby skips None going up")
    eq(nx(4, "down", all, false), 5, "Down from Holy: None")
    eq(nx(5, "down", all, false), 0, "Down from None: Fire")
    eq(nx(4, "down", all, true), 0, "Ruby skips None going down")
    eq(nx(0, "down", {[0] = 1, 0, 1, 0, 0}, false), 2, "empty elements are skipped")
    eq(nx(2, "down", {[0] = 0, 0, 1, 0, 0}, false), 5, "only None is always eligible")
    eq(nx(2, "down", {[0] = 0, 0, 0, 0, 0}, true), nil, "Ruby with nothing eligible: no change (C# loops forever)")
  end

  do
    local set = {}
    local g, W = setup({supports = {"weapons.element_set", "player.state"}, ops = function(g, W)
      g.fake:define_op("weapons.element_set", function(a) set[#set + 1] = a.element; return {} end)
      g.fake:define_op("player.state", function() return {active = true, motion = 1} end)
    end})
    dungeon_world(g, "toan", 258)
    W.defs[258].instances = {{character = "toan", slot = 0, equipped = true, elements = {10, 0, 5, 0, 0}, stats = {}}}
    g.fake.s.weapons.toan[0].elements = {10, 0, 5, 0, 0}
    g.fake.s.world_walking = true
    g.fake:hold("Gamepad:dpdown")
    g.fake:tick(1)
    g.fake:release("Gamepad:dpdown")
    eq(set[1], "thunder", "TQ-D2 Down from Fire (strongest) goes to the next element held: Thunder")
    check(g.fake:last_notice():find("Changed current attribute to Thunder"), "popup text")
    g.fake:press("Gamepad:dpdown")
    g.fake:tick(1)
    eq(#set, 1, "debounced 1.1 s")
    g.fake:tick(80)
    g.fake:press("Gamepad:dpup")
    g.fake:tick(1)
    eq(set[2], "fire", "Up goes back")
  end
end
