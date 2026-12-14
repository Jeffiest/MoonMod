-- Weapons: base-table rebalance (PW-11..18), Lamb thresholds (PW-13), weapon prices, special-effect reroll (PW-19),
-- empty Synth Sphere +5 (PW-10), Sword of Zeus thunder bank (RS-36). Also the helpers the other weapons_* files share (E.wx).
--
-- definition_set field map (WEAPON_DATA, DC_Web itemdata.hpp): whp -> durability, attack/endurance/speed/magic, maxattack ->
-- attack_max, maxmagic -> magic_max, fire..holy -> elem[1..5], dinoslayer..mage -> vs_monster[1..10], effect (set 1) ->
-- low byte of flags, effect2 (set 2) -> high byte of flags (Weapons.cs:3589-3590 offsets 0x744/0x745 = flags +0x38/+0x39),
-- buildup (8 bytes at +0x3C) -> buildup_mask0 (bytes 0-3) / buildup_mask1 (bytes 4-7), synth3/synth4 -> see below.
-- NOT expressible: a single socket byte (definition_set only takes the whole 6-entry hole[] array, which weapons.get does
-- not return), so "synth slot N = 1" raises hole_num to at least N; and weapons.stats_set has no level field (PW-10).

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
    flags = d.flags or 0, holes = d.socket_count or 0, m0 = masks[1] or 0, m1 = masks[2] or 0,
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
  elseif f == "synth3" then st.holes = math.max(st.holes, 3)
  elseif f == "synth4" then st.holes = math.max(st.holes, 4)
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
          flags = st.flags, hole_num = st.holes, buildup_mask0 = st.m0, buildup_mask1 = st.m1}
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
E.feature("weapons_lamb", {"game.constants_set"}, function(E)
  local t = E.data.lamb_thresholds
  E.call("game.constants_set", {lamb_wolf_threshold = t[1].value, lamb_human_threshold = t[2].value})
end)

-- Weapon prices. Enhanced: Shop.cs:67-81 (newBuyPrices / newSellPrices from 0x20291E40). shops.set_price takes 0..32767
-- (s16 price list), so values above are clamped; they were ushorts upstream.
E.feature("weapons_prices", {"shops.set_price"}, function(E)
  for _, p in ipairs(E.data.weapon_prices) do
    local buy, sell = p.buy, p.sell
    if buy > 32767 or sell > 32767 then
      E.log("warn", ("weapons_prices: %s price clamped to 32767 (engine limit)"):format(p.name))
      buy, sell = math.min(buy, 32767), math.min(sell, 32767)
    end
    E.call("shops.set_price", {item_id = p.id, buy_price = buy, sell_price = sell})
  end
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
          E.call("weapons.definition_set", {id = row.id, flags = f})
        end
      end
    end
  end
  E.every(E.ms(1000), function() for _, row in ipairs(E.data.weapon_effect_rolls) do roll_row(row) end end)
end)

-- PW-10: empty Synth Sphere in the first socket makes the weapon +5 stats. Enhanced: Weapons.cs:69-3306 (poll 64 ms,
-- only in the customize menu, hovered weapon). Port: poll every 500 ms outside dungeon play (no menu event exists).
-- The weapon level cannot be set (no op), so only the stats change; revert keys on the sphere being gone.
-- D4: Weapons.cs:144 reset the former-stats of Toan slot 2 instead of slot 0; here the state is per weapon and the
-- revert restores the same weapon.
E.feature("weapons_synth_sphere", {"weapons.attachments_get", "weapons.stats_set"}, function(E)
  local cfg = E.data.synth_sphere
  local ids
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
  local function bump(inst, id, delta)
    local st = inst.stats
    local f = function(v) return math.max(0, math.min(32767, v + delta)) end
    E.call("weapons.stats_set", {id = id, character = inst.character, slot = inst.slot, attack = f(st.attack),
      endurance = f(st.endurance), speed = f(st.speed), magic = f(st.magic)})
  end
  local function scan()
    if W.walking() then return end
    for _, id in ipairs(all_ids()) do
      local d = defn(id)
      for _, inst in ipairs(d and d.instances or {}) do
        local k = key(inst.character, inst.slot)
        local s = E.flag(k)
        if s and s.id ~= id then s = nil; E.set_flag(k, nil) end
        local diff = cfg.target_level - (inst.level or 0)
        if s or diff > 0 then
          if empty_sphere(id, inst.character, inst.slot) then
            if diff > 0 and not s then
              bump(inst, id, diff)
              E.set_flag(k, {id = id, former = diff})
            end
          elseif s then
            bump(inst, id, -s.former)
            E.set_flag(k, nil)
          end
        end
      end
    end
  end
  E.every(E.ms(cfg.poll_ms * 8), scan)
  W.synth_scan = scan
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
  local function apply() E.call("weapons.definition_set", {id = SOZ, attack_max = W.zeus_max_attack(E.flag("zeus_thunder", 0))}) end
  local function bank(inst)
    local thunder = inst.elements and inst.elements[3] or 0
    local stored = math.min(30000, E.flag("zeus_thunder", 0) + thunder)
    local el = copy(inst.elements or {0, 0, 0, 0, 0}); el[3] = 0
    E.call("weapons.stats_set", {id = SOZ, character = inst.character, slot = inst.slot, elem = el})
    -- Enhanced: HUD element thunder (2) becomes none (5) when it was the weapon's active element.
    if inst.equipped and E.has("weapons.element_set") and W.element_of and W.element_of(inst.character, inst.slot) == "thunder" then
      E.call("weapons.element_set", {element = "none"})
      W.set_element(inst.character, inst.slot, "none")
    end
    E.set_flag("zeus_thunder", stored)
    apply()
  end
  local function check()
    local d = defn(SOZ)
    for _, inst in ipairs(d and d.instances or {}) do
      local k = inst.character .. ":" .. inst.slot
      if last[k] ~= nil and inst.level > last[k] then bank(inst) end
      last[k] = inst.level
    end
  end
  W.zeus_check = check
  E.on("game.weapon.upgraded", check)
  E.on("game.save.loaded", apply)
  E.on("game.scene.entered", function(ev) if ev.scene_id ~= "title" then apply(); check() end end)
  E.every(E.ms(1000), check)
end)
