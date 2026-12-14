-- Weapons: base-table rebalance (PW-11..18), Lamb thresholds (PW-13), weapon prices, special-effect reroll (PW-19),
-- empty Synth Sphere +5 (PW-10), Sword of Zeus thunder bank (RS-36). Also the helpers the other weapons_* files share (E.wx).
--
-- definition_set field map (WEAPON_DATA, DC_Web itemdata.hpp): whp -> durability, attack/endurance/speed/magic, maxattack ->
-- attack_max, maxmagic -> magic_max, fire..holy -> elem[1..5], dinoslayer..mage -> vs_monster[1..10], effect (set 1) ->
-- low byte of flags, effect2 (set 2) -> high byte of flags (Weapons.cs:3589-3590 offsets 0x744/0x745 = flags +0x38/+0x39),
-- buildup (8 bytes at +0x3C) -> buildup_mask0 (bytes 0-3) / buildup_mask1 (bytes 4-7), synth3/synth4 -> `hole`.
-- Sockets: the game reads hole[i] only (hole_num is unused by src/game), and definition_set takes the whole 6-entry hole[]
-- array. weapons.get returns that array (`hole`, 6 socket bytes), so the extra socket is a read-modify-write of it (byte 2 for
-- "synth3", byte 3 for "synth4", 0-based). An engine whose weapons.get has no `hole` gets the retail arrays (itemdata.cpp:1220) with
-- the extra socket set: E.data.weapon_holes.
-- PW-10 (Synth Sphere +5) needs weapons.stats_set `level` (1..99); the feature probes for it (W.level_supported).

local W = E.wx
local defn = W.defn

local function copy(t) local o = {}; for i, v in ipairs(t) do o[i] = v end; return o end

-- PW-11..18 ---------------------------------------------------------------------------------------------------------
local ELEM = {fire = 1, ice = 2, thunder = 3, wind = 4, holy = 5}
local MON = {dinoslayer = 1, undead = 2, sea = 3, stone = 4, plant = 5, beast = 6, sky = 7, metal = 8, mimic = 9, mage = 10}
local SCALAR = {whp = "durability", attack = "attack", endurance = "endurance", speed = "speed", magic = "magic",
                maxattack = "attack_max", maxmagic = "magic_max"}
local WIDTH = {Byte = 1, UShort = 2, Int = 4, UInt = 4}

local function load_state(id)
  local d = defn(id)
  if not d then return nil end
  local masks = d.build_up_masks or {0, 0}
  return {
    durability = d.stats.durability, attack = d.stats.attack, endurance = d.stats.endurance, speed = d.stats.speed,
    magic = d.stats.magic, attack_max = d.stat_caps and d.stat_caps.attack, magic_max = d.stat_caps and d.stat_caps.magic,
    elem = copy(d.elements or {0, 0, 0, 0, 0}), vs = copy(d.monster_effectiveness or {0, 0, 0, 0, 0, 0, 0, 0, 0, 0}),
    flags = (d.flags or 0) & 0x7FFF, hole = nil, base_hole = type(d.hole) == "table" and #d.hole == 6 and copy(d.hole) or nil,
    m0 = masks[1] or 0, m1 = masks[2] or 0,
  }
end

-- Little-endian write of `width` bytes of `value` at byte `sub` of the 8-byte build-up field.
local function write_buildup(st, sub, width, value)
  local bytes = {}
  for i = 0, 3 do bytes[i] = (st.m0 >> (8 * i)) & 0xFF; bytes[4 + i] = (st.m1 >> (8 * i)) & 0xFF end
  for i = 0, width - 1 do bytes[sub + i] = (value >> (8 * i)) & 0xFF end
  st.m0, st.m1 = 0, 0
  for i = 0, 3 do st.m0 = st.m0 | (bytes[i] << (8 * i)); st.m1 = st.m1 | (bytes[4 + i] << (8 * i)) end
end

local function apply_row(st, row, value)
  local f, w = row.field, row.width
  if SCALAR[f] then st[SCALAR[f]] = value
  elseif ELEM[f] then st.elem[ELEM[f]] = value
  elseif MON[f] then st.vs[MON[f]] = value
  elseif f == "effect" then st.flags = (st.flags & 0xFF00) | (value & 0xFF)
  elseif f == "effect2" then st.flags = (st.flags & 0x00FF) | ((value & 0xFF) << 8)
  elseif f == "synth3" or f == "synth4" then
    if st.base_hole then
      st.hole = st.hole or copy(st.base_hole)
      st.hole[f == "synth3" and 3 or 4] = 1                  -- Weapons.cs:3347-3386 hole[2] = 1, :3540 hole[3] = 1 (0-based)
    else
      st.hole = copy(E.data.weapon_holes[f])
    end
  elseif f == "buildup" then write_buildup(st, row.sub or 0, WIDTH[w] or 2, value)
  else return false end
  return true
end

local function current_value(st, row)
  local f = row.field
  if SCALAR[f] then return st[SCALAR[f]] end
  if ELEM[f] then return st.elem[ELEM[f]] end
  if MON[f] then return st.vs[MON[f]] end
  return 0
end

function W.definition_args(id, st)
  return {id = id, durability = st.durability, attack = st.attack, endurance = st.endurance, speed = st.speed,
          magic = st.magic, attack_max = st.attack_max, magic_max = st.magic_max, elem = st.elem, vs_monster = st.vs,
          flags = st.flags & 0x7FFF, hole = st.hole, buildup_mask0 = st.m0, buildup_mask1 = st.m1}
end

E.feature("weapons_balance", {"weapons.definition_set"}, function(E)
  local guard = E.data.weapon_balance_guard
  -- Enhanced: Weapons.cs:3313: the whole block runs only while Baselard's endurance is not 30 (marks "already patched").
  local base = defn(guard.id)
  if base and base.stats.endurance == guard.value then
    E.log("info", "weapons_balance: Baselard endurance is already 30; the balance patch is already in the table")
    return
  end
  local states, order = {}, {}
  local function state(id)
    if not states[id] then states[id] = load_state(id); if states[id] then order[#order + 1] = id end end
    return states[id]
  end
  for _, row in ipairs(E.data.weapon_balance) do
    if row.base_id ~= W.BASE[row.char] then
      -- D4 (decision): Enhanced Weapons.cs:3516 writes Athena's Armlet "Abs Up" with the Dagger base (258) instead of the
      -- Ruby base (332), so it lands on no weapon. Ported as upstream effectively behaves: NOT applied.
      E.log("info", ("weapons_balance: row %s (%s) skipped: upstream wrote it to the wrong table row (%s)"):format(row.name, row.field, row.src))
    else
      local ids = row.ids or {row.id}
      for _, id in ipairs(ids) do
        local st = state(id)
        if st then
          -- Enhanced: Weapons.cs:3322-3558 (src on each row); op "add" is the Ungaga (3525-3540) / Osmond (3549-3558) loops.
          local v = row.value
          if row.op == "add" then v = (current_value(st, row) or 0) + row.value end
          apply_row(st, row, v)
        end
      end
    end
  end
  for _, id in ipairs(order) do
    local ok, err = E.call("weapons.definition_set", W.definition_args(id, states[id]))
    if not ok then E.log("warn", ("weapons_balance: weapon %d: %s"):format(id, err and err.message or "?")) end
  end
end)

-- PW-13: Lamb's Sword thresholds. Enhanced: Weapons.cs:3350-3352 (double at 0x202A1818 "transform", float at 0x202A188C
-- "stats"). Mapping to the engine names is an assumption (both values are 0.5): transform -> wolf, stats -> human.
-- Both literals take one shared value (0.5). SwordDmgCheck1 (dun/gameloop.cpp:3827, the crossing message / SE) has its
-- own 0.2 literal upstream; it is the engine's to read the same constant (not a separate key: an unknown key would fail
-- the whole constants_set call).
E.feature("weapons_lamb", {"game.constants_set"}, function(E)
  local t = E.data.lamb_thresholds
  local v = t[1].value   -- one shared constant: both literals are 0.5
  E.set_constants({lamb_wolf_threshold = v, lamb_human_threshold = v})
end)

-- Weapon prices. Enhanced: Shop.cs:67-81 (newBuyPrices / newSellPrices from 0x20291E40; ushorts upstream). shops.set_price takes
-- 0..65535 in the engine that also has player.weapon_runtime_set (the items branch), 0..32767 (s16 price list) in the shipped one,
-- so values above the limit are clamped there. Every call's result is checked; a failed price is retried on later scenes (a
-- first pass with no save loaded fails), a few times, like shops_prices.
E.feature("weapons_prices", {"shops.set_price"}, function(E)
  local limit = E.has("player.weapon_runtime_set") and 65535 or 32767
  local todo, attempts, warned = {}, 0, false
  for _, p in ipairs(E.data.weapon_prices) do todo[#todo + 1] = p end
  local function pass()
    attempts = attempts + 1
    local left = {}
    for _, p in ipairs(todo) do
      local buy, sell = p.buy, p.sell
      if buy > limit or sell > limit then
        if not warned then E.log("warn", ("weapons_prices: %s price clamped to %d (engine limit)"):format(p.name, limit)) end
        warned = true
        buy, sell = math.min(buy, limit), math.min(sell, limit)
      end
      if not E.call("shops.set_price", {item_id = p.id, buy_price = buy, sell_price = sell}) then left[#left + 1] = p end
    end
    todo = left
    if #left > 0 and attempts >= 5 then E.log("warn", "weapons_prices: " .. #left .. " weapon prices not set") end
  end
  pass()
  E.on("game.scene.entered", function() if #todo > 0 and attempts < 5 then pass() end end)
end)

-- PW-19: every 1 s re-roll the special effect bytes of 10 weapons. Enhanced: Weapons.cs:3571-3788 (outer roll Next(100)
-- < 50, then for nested rows a second Next(100) < 50 picks the branch; the "Dagger" block is Dusack).
E.feature("weapons_effect_rolls", {"weapons.definition_set"}, function(E)
  local flags = {}
  local function cur(id)
    if flags[id] == nil then local d = defn(id); flags[id] = d and d.flags or 0 end
    return flags[id]
  end
  local function roll_row(row)
    local nested = row.kind ~= "single"
    local branch
    if E.rng.next(100) < row.roll_threshold then
      if nested then branch = (E.rng.next(100) < row.roll_threshold) and "A" or "B" else branch = "A" end
    else branch = "else" end
    for _, o in ipairs(row.outcomes) do
      if o.branch == branch then
        local f = cur(row.id)
        for _, w in ipairs(o.writes) do
          if w.field == "effect" then f = (f & 0xFF00) | w.value else f = (f & 0x00FF) | (w.value << 8) end
        end
        if f ~= flags[row.id] then
          flags[row.id] = f
          E.call("weapons.definition_set", {id = row.id, flags = f & 0x7FFF})
        end
      end
    end
  end
  E.every(E.ms(1000), function() for _, row in ipairs(E.data.weapon_effect_rolls) do roll_row(row) end end)
end)

-- PW-10: empty Synth Sphere in the first socket makes the weapon +5 (level and stats). Enhanced: Weapons.cs:69-3306
-- (poll 64 ms, only in the customize menu, hovered weapon, :115-145).
-- OFF until weapons.stats_set accepts `level` (probed once at load: the engine refuses unknown fields with "unsupported
-- weapon stat field"). Without the level the feature would only be a free stat bump.
-- Port: no menu event exists, so outside dungeon play every 2 s only the weapons known to be owned (a full weapons.get
-- sweep of all ids runs every 10 s to discover them) plus the equipped one are read. Per instance state (E.flag
-- "synth:<char>:<slot>") stores the applied per-stat deltas; the revert runs only while the weapon is still exactly +5
-- and the sphere is gone (Weapons.cs:131-145), and restores level 5 - former.
-- D4: Weapons.cs:144 reset the former-stats of Toan slot 2 instead of slot 0; here the state is per weapon.
local function level_supported()
  local _, err = E.call("weapons.stats_set", {id = 257, character = "toan", slot = 99, level = 5})
  return not (err and tostring(err.message):find("unsupported weapon stat field", 1, true))
end
W.level_supported = level_supported

E.feature("weapons_synth_sphere", {"weapons.attachments_get", "weapons.stats_set"}, function(E)
  if not level_supported() then
    E.log("info", "weapons_synth_sphere is off: weapons.stats_set has no level field in this engine")
    return
  end
  local cfg = E.data.synth_sphere
  local ids, owned = nil, {}
  local function all_ids()
    if ids then return ids end
    ids = {}
    for _, d in ipairs(E.call("weapons.list") or {}) do ids[#ids + 1] = d.item_no or d.native_item_no end
    return ids
  end
  local function key(c, s) return "synth:" .. c .. ":" .. s end
  local function empty_sphere(id, c, s)
    local a = E.call("weapons.attachments_get", {id = id, character = c, slot = s})
    local first = a and a.attachments and a.attachments[1]
    return first and first.occupied and first.item_no == cfg.socket_item_id and (first.sphere_weapon_no or 0) == cfg.synthesised_item_id
  end
  local STATS = {"attack", "endurance", "speed", "magic"}
  local function add(v, d) return math.max(0, math.min(32767, v + d)) end
  local function write(id, inst, deltas, level)
    local a = {id = id, character = inst.character, slot = inst.slot, level = level}
    for _, k in ipairs(STATS) do a[k] = add(inst.stats[k] or 0, deltas[k]) end
    return E.call("weapons.stats_set", a)
  end
  local function handle(id, d)
    local any = false
    for _, inst in ipairs(d.instances or {}) do
      any = true
      local k = key(inst.character, inst.slot)
      local s = E.flag(k)
      -- another weapon (other id, or no longer +5 after a level-up) in this slot: the stored bump no longer applies
      if s and (s.id ~= id or (inst.level or 0) ~= cfg.target_level) then s = nil; E.set_flag(k, nil) end
      local diff = cfg.target_level - (inst.level or 0)
      if s or diff > 0 then
        if empty_sphere(id, inst.character, inst.slot) then
          if diff > 0 and not s then
            local deltas = {}
            for _, st in ipairs(STATS) do deltas[st] = add(inst.stats[st] or 0, diff) - (inst.stats[st] or 0) end
            if write(id, inst, deltas, cfg.target_level) then E.set_flag(k, {id = id, former = diff, deltas = deltas}) end
          end
        elseif s then
          local neg = {}
          for _, st in ipairs(STATS) do neg[st] = -(s.deltas[st] or 0) end
          if write(id, inst, neg, cfg.target_level - s.former) then E.set_flag(k, nil) end
        end
      end
    end
    owned[id] = any or nil
  end
  local function scan(full)
    if W.walking() then return end
    if full then
      for _, id in ipairs(all_ids()) do local d = defn(id); if d then handle(id, d) end end
    else
      local p = W.player()
      local eq = p and p.weapon and (p.weapon.item_no or p.weapon.id)
      if eq then owned[eq] = true end
      for id in pairs(owned) do local d = defn(id); if d then handle(id, d) end end
    end
  end
  local last_full = -math.huge
  E.every(E.ms(2000), function()
    local full = E.frame - last_full >= E.ms(10000)
    if full and not W.walking() then last_full = E.frame end
    scan(full)
  end)
  W.synth_scan = function() scan(true) end
end)

-- RS-36: Sword of Zeus banks its Thunder on level-up into Max Attack. Enhanced: Dungeon.cs:1259-1397 (CheckWepLvlUp,
-- CheckSoZEffect, ChangeSoZMaxAtt) and TownCharacter.cs:140 (re-applied after a save load). Banked value: E.flag.
local SOZ = 296
function W.zeus_max_attack(s)
  if s > 200 then
    if s > 500 then
      if s > 1000 then
        if s > 2000 then return 599 + (s - 2000) // 20 end
        return 499 + (s - 1000) // 10
      end
      return 399 + (s - 500) // 5
    end
    return 299 + (s - 200) // 3
  end
  return 199 + s // 2
end

E.feature("weapons_zeus", {"weapons.definition_set"}, function(E)
  local last = {}
  local ELEMS = {"fire", "ice", "thunder", "wind", "holy"}
  local function apply() E.call("weapons.definition_set", {id = SOZ, attack_max = W.zeus_max_attack(E.flag("zeus_thunder", 0))}) end
  -- Dungeon.cs:1326-1329: thunder (2) -> none (5) when it was the active element, any other element is kept.
  -- weapons.stats_set recomputes best_elem from the largest element, so the active one is re-applied afterwards.
  local function bank(inst)
    local thunder = inst.elements and inst.elements[3] or 0
    local el = copy(inst.elements or {0, 0, 0, 0, 0}); el[3] = 0
    local active = W.best_elem_name(inst) or (W.element_of and W.element_of(inst.character, inst.slot))
    if not E.call("weapons.stats_set", {id = SOZ, character = inst.character, slot = inst.slot, elem = el}) then return false end
    E.set_flag("zeus_thunder", math.min(30000, E.flag("zeus_thunder", 0) + thunder))
    if inst.equipped and E.has("weapons.element_set") then
      local want = active
      if want == "thunder" then want = "none" end
      if want then
        if E.call("weapons.element_set", {element = want}) and W.set_element then W.set_element(inst.character, inst.slot, want) end
      end
    end
    apply()
    return true
  end
  local function check(baseline_only)
    -- Between a load at the title and the first scene the save data is already the new save's: never a level-up.
    if E.in_game and not E.in_game() then return end
    local d = defn(SOZ)
    for _, inst in ipairs(d and d.instances or {}) do
      local k = inst.character .. ":" .. inst.slot
      if not baseline_only and last[k] ~= nil and inst.level > last[k] then
        if not bank(inst) then goto continue end   -- failed write: nothing banked, the next check retries
      end
      last[k] = inst.level
      ::continue::
    end
  end
  W.zeus_check = function() check(false) end
  E.on("game.weapon.upgraded", function() check(false) end)
  -- Another save (or the title) must never count as a level-up (Dungeon.cs compares only inside the level-up menus):
  -- the starting levels are read right at the load, not at the first poll.
  W.on_state_loaded(function() last = {}; apply(); check(true) end)
  E.on("game.scene.entered", function(ev)
    if ev.scene_id == "title" then last = {}                 -- per-save: the levels of the game just left
    elseif ev.scene_id ~= "other" then apply(); check(false) end
  end)
  E.every(E.ms(1000), function() check(false) end)
end)
