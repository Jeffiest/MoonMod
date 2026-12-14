-- Weapon abilities RS-43..RS-55 and the Chronicle 2 ownership check (RS-46). Enhanced: CustomEffects.cs, dispatched by
-- Dungeon.cs:84-259 only in dungeon walking mode, unpaused, with the weapon equipped on its owner (W.equipped).
-- Hit events: game.enemy_hit {attacker, native_weapon_id, entity, damage}; kills: game.enemy_defeated.

local W = E.wx
local IDS = W.CHARS
local function rng(n) return E.rng.next(n) end

-- Does this hit belong to weapon `no` of character `char`?
local function mine(ev, no, char)
  local wid = ev.native_weapon_id
  if wid == nil and type(ev.weapon_id) == "string" then wid = tonumber(ev.weapon_id:match("(%d+)$")) end
  if wid ~= no then return false end
  local a = ev.attacker
  if a ~= nil then
    if type(a) == "number" then a = IDS[a + 1] end
    if a ~= char then return false end
  end
  return W.equipped(char, no)
end

local function monsters()
  local q = E.call("entities.query", {type = "monster"})
  return q and q.entities or {}
end

-- RS-46 helper: Toan owns Chronicle 2 (298) in his weapons, or in house storage (CE:76-108; storage needs E23).
function E.chronicle2_owned()
  local d = W.defn(298)
  for _, i in ipairs(d and d.instances or {}) do if i.character == "toan" then return true end end
  if E.has("items.storage") then
    local s = E.call("items.storage")
    for _, w in ipairs(s and s.weapons or {}) do
      local no = type(w) == "table" and (w.item_no or w.id) or w
      if no == 298 or no == "chronicle:weapon:298" then return true end
    end
  end
  return false
end

-- RS-43 Bone Rapier (CE:25-74; Dungeon.cs:96-132). Doors open with Square while it is equipped.
E.feature("weapons_bone_rapier", {"dungeons.bone_door_rule_set"}, function(E)
  local on, shown = false, false
  E.every(E.ms(250), function()
    -- Only inside the walking gate (Dungeon.cs:96-132): a pause or menu must not flip the rule to default and back.
    if not W.walking() then return end
    local want = W.equipped("toan", 290)
    if want ~= on then
      on = want
      E.call("dungeons.bone_door_rule_set", {open_with = want and "square" or "default"})
    end
  end)
  local function reset() shown = false end
  E.on("game.scene.entered", reset)
  E.on("game.dungeon.generated", reset)
  E.on("game.dungeon.door_opened", function(ev)   -- CE:46-57, once per floor (doorIsOpen)
    if ev.kind == "bone" and not shown and W.equipped("toan", 290) then
      shown = true
      local p = E.data.popups.ominous_voice_rattle_me_bones
      E.popup(p.text, p.ms)
    end
  end)
end)

-- RS-44 7th Heaven (CE:136-186): a new attachment (81..120) is copied; gems (95..106) with 50%.
E.feature("weapons_seventh_heaven", {"items.attachments_bag", "items.attachment_give"}, function(E)
  local seen
  local function snapshot()
    local r = E.call("items.attachments_bag")
    local list = r and (r.attachments or r.items or r) or {}
    local m = {}
    for i, a in ipairs(list) do m[a.slot or i] = a end
    return m, list
  end
  local function aid(a) return type(a.id) == "string" and tonumber(a.id:match("(%d+)$")) or a.id end
  E.every(E.ms(250), function()
    if not W.equipped("toan", 295) then seen = nil; return end
    local now = snapshot()
    if not seen then seen = now; return end
    local ids = {}
    for k in pairs(now) do if seen[k] == nil then ids[#ids + 1] = k end end
    table.sort(ids)
    seen = now
    local gave = false
    for _, k in ipairs(ids) do
      local a = now[k]
      local id = aid(a)
      if id >= 81 and id <= 120 then
        local gem = id >= 95 and id <= 106
        if not gem or rng(100) < 50 then
          local ok = E.call("items.attachment_give", {id = id, stats = a.stats})
          if ok then
            local p = E.data.popups.seventh_heaven_gift
            E.popup(p.text, p.ms)
            gave = true
          end
        end
        -- CE:171 restarts the watcher after a gem; here every new attachment of this window is handled in order
        -- (two in one 250 ms window both get their roll).
      end
    end
    if gave then seen = snapshot() end   -- the gifts themselves are not new attachments
  end)
end)

-- RS-45 Chronicle Sword (CE:188-420): splash to enemies 0 < d < 300; d < 50: floor(dmg/2) else
-- floor(dmg * max(1, (300-d)/5) / 100). HP floor 1, then poison (E11). Numbers via E8 (first 8 only, CE:361).
E.feature("weapons_chronicle_sword", {"game.enemy_hit", "entities.query", "combat.damage", "effects.damage_number"}, function(E)
  E.on("game.enemy_hit", function(ev)
    if not mine(ev, 297, "toan") then return end
    local dmg = ev.damage or 0
    local p = E.call("player.get")
    if not p or not p.position then return end
    local n = 0
    for _, m in ipairs(monsters()) do
      local h = m.entity_id
      if h ~= ev.entity and m.health.current > 0 and m.position then
        -- the engine's own distance to the player (entities.query player_distance) when it has it, else the XZ distance
        local d = m.player_distance
        if type(d) ~= "number" then
          local dx, dz = m.position.x - p.position.x, m.position.z - p.position.z
          d = math.sqrt(dx * dx + dz * dz)
        end
        if d > 0 and d < 300 then
          local amt
          if d < 50 then amt = dmg // 2
          else amt = math.floor(dmg * (math.max(1, (300 - d) / 5) / 100)) end
          E.call("entities.tint", {entity = h, color = {r = 255, g = 255, b = 255}, frames = 6})
          local hp = m.health.current
          if hp - amt < 1 then
            if hp > 1 then E.call("combat.damage", {entity = h, amount = hp - 1}) end
            E.call("entities.set_stats", {entity = h, poison = true})   -- CE:379 poisonPeriod = 1
          elseif amt >= 1 then
            E.call("combat.damage", {entity = h, amount = amt})
          end
          n = n + 1
          if n <= 8 and amt >= 1 then E.call("effects.damage_number", {entity = h, amount = amt}) end
        end
      end
    end
  end)
end)

-- RS-47 Angel Gear (CE:422-476): +1 HP every 5 s to the party; Xiao only if her weapon lacks Heal.
E.feature("weapons_angel_gear", {"player.set"}, function(E)
  local active, next_at = false, 0
  E.every(E.ms(250), function()
    local ok = W.equipped("xiao", 313)
    if not ok then active = false; return end
    if active and E.frame < next_at then return end
    active, next_at = true, E.frame + E.ms(5000)
    local heal_xiao = true
    local d = W.defn(313)
    for _, i in ipairs(d and d.instances or {}) do
      if i.character == "xiao" and i.equipped then
        local s2 = ((i.flags or 0) >> 8) & 0xFF
        if s2 % 16 >= 8 and s2 % 16 <= 11 then heal_xiao = false end
      end
    end
    for _, c in ipairs(IDS) do
      if c ~= "xiao" or heal_xiao then
        local ch = E.call("characters.get", c)
        if ch and ch.hp and ch.max_hp and ch.hp < ch.max_hp and ch.hp > 0 then
          E.call("player.set", {hp = ch.hp + 1, character = c})
        end
      end
    end
  end)
end)

-- RS-48 Tall Hammer (CE:478-531): -0.099915 (999.15 * 0.0001) per hit while size in [0.3, 1.0].
-- Deviation: the shipped entities.scale_set takes 0.5..3.0 (floor 0.5, not ~0.2); the engine that also has
-- player.weapon_runtime_set takes 0.05..3.0, so the hits shrink to the C#'s ~0.2. The size is a multiplier of the native
-- one, tracked here (champions: other modules record their scale in E.enemy_scales so they never shrink).
E.enemy_scales = E.enemy_scales or {}
E.feature("weapons_tall_hammer", {"game.enemy_hit", "entities.scale_set"}, function(E)
  local floor = E.has("player.weapon_runtime_set") and 0.05 or 0.5
  -- Enemy handles are per floor: forget the recorded sizes of the previous one (champion scales are re-recorded by
  -- their module when it spawns them).
  local function clear() for k in pairs(E.enemy_scales) do E.enemy_scales[k] = nil end end
  E.on("game.dungeon.generated", clear)
  E.on("game.enemy_hit", function(ev)
    if not mine(ev, 324, "goro") or not ev.entity then return end
    local size = E.enemy_scales[ev.entity] or 1.0
    if size >= 0.3 and size <= 1.0 then
      local n = math.max(floor, size - 999.15 * 0.0001)
      if E.call("entities.scale_set", {entity = ev.entity, scale = n}) then E.enemy_scales[ev.entity] = n end
    end
  end)
end)

-- RS-49 Inferno (CE:533-569): exact integer formula, applied as a multiplier formula on Goro's Inferno hits
-- (writing the saved weapon's attack would persist in the save). Deviation: damage scales by (T+boost)/T.
function W.inferno_attack(base, att, hp, maxhp, thirst, maxthirst)
  local t = base + att
  if t > 350 then t = 350 end
  local hpp = 100 - hp / maxhp * 100
  local thp = 100 - thirst / maxthirst * 100
  local hb = math.floor((t // 100) * hpp)
  local tb = math.floor((t // 100) * (thp / 2))
  return t + hb + tb, t
end
E.feature("weapons_inferno", {"combat.register_formula"}, function(E)
  local sent, runtime
  E.on("game.scene.entered", function() sent, runtime = nil, nil end)   -- a new floor may have dropped the formula: re-register
  E.on_state_loaded(function() sent, runtime = nil, nil end)            -- a title return / save load clears the engine's weapon runtime
  E.every(E.ms(250), function()
    if not W.equipped("goro", 329) then
      if runtime then runtime = nil; E.call("player.weapon_runtime_clear") end   -- hand the attack back at once
      return
    end
    local p = E.call("player.get")
    local c = E.call("characters.get", "goro")
    local th = E.call("player.thirst_get")
    if not (p and c and th and p.weapon) then return end
    local att = 0
    local a = E.call("weapons.attachments_get", {id = 329, character = "goro", slot = p.weapon.slot})
    for i, s in ipairs(a and a.attachments or {}) do if i <= 4 and s.attack then att = att + s.attack end end
    if not (c.max_hp and c.max_hp > 0 and th.max_water and th.max_water > 0) then return end   -- 0 would give NaN -> x100
    local new, _ = W.inferno_attack(p.weapon.attack, att, c.hp, c.max_hp, th.water, th.max_water)
    local real = p.weapon.attack + att
    if E.has("player.weapon_runtime_set") then
      -- The engine can hold the live weapon's attack: CE writes the new attack itself, so send it (not saved, dropped with the weapon).
      local attack = math.max(0, math.min(32767, math.floor(new)))
      if runtime ~= attack then
        if E.call("player.weapon_runtime_set", {attack = attack}) then runtime = attack end
      end
      return
    end
    local value = math.min(100, new / math.max(1, real))
    -- Registered once; re-registered (same id replaces) only when the factor changes, not every 250 ms.
    if sent == nil or math.abs(value - sent) > 1e-6 then
      if E.call("combat.register_formula", {id = "inferno", operation = "multiply", weapon_id = 329, character_id = 2,
        value = value}) then sent = value end
    end
  end)
end)

-- RS-50 Mobius Ring (CE:571-695): damage starts at attack+magic, += damage/2 per charge flash (cap 65535), message,
-- written to the live orbs after release. Needs E9.
-- The damage is bounded to the charge it belongs to: with release info from E9 (ev.released, optionally ev.orb_ids) the
-- window starts at the release and lasts 10 s; any new charge start (level restarts) or the next normal attack
-- (ev.released with no flash, or a player.charge level 0) ends it. Without release info (E9 sends flashes only) the
-- window starts at the last flash, lasts 10 s, and ends at the next charge start. Deviation: an uncharged orb attack
-- fired inside that window still gets the charged damage until E9 reports the release; and (CE:597-628) a release while
-- waiting for the next flash gets one extra x1.5 upstream, timing dependent, not reproduced.
E.feature("weapons_mobius", {"game.player.charge", "combat.orb_damage_set"}, function(E)
  local damage, last_level, pending_until, released
  local function stop() damage, pending_until, released, last_level = nil, nil, nil, nil end
  E.on("game.player.charge", function(ev)
    if ev.character ~= "ruby" or not W.equipped("ruby", 341) then return end
    if ev.released then
      -- E9 release info: the flashes are over, the orbs exist now.
      if damage then
        -- orb_ids: the orb-pool slots the release fired. None fired (a cancelled charge): nothing to write the damage to.
        if type(ev.orb_ids) == "table" and next(ev.orb_ids) == nil then stop(); return end
        released = true; pending_until = E.frame + E.ms(10000)
      end
      return
    end
    if ev.flash == false or (ev.level == 0 and not ev.flash) then stop(); return end   -- the next attack
    if damage == nil or (ev.level and last_level and ev.level <= last_level) then
      local p = W.player()
      local d = W.defn(341)
      local mag = 0
      for _, i in ipairs(d and d.instances or {}) do if i.character == "ruby" and i.equipped then mag = i.stats.magic end end
      damage = (p and p.weapon and p.weapon.attack or 0) + mag
      released = nil
    end
    last_level = ev.level
    if damage >= 65535 then damage = 65535 else damage = damage + damage // 2 end
    local msg = damage > 9000 and "Total damage is over 9000" or ("Total damage " .. damage)
    E.popup(msg, 2000)   -- sleep 1500 + 500 (CE:639)
    if not released then pending_until = E.frame + E.ms(10000) end
  end)
  E.every(3, function()
    if damage and pending_until then
      if E.frame > pending_until then stop()
      else
        local r = E.call("combat.orb_damage_set", {damage = damage})
        -- after the release the orbs are in flight: when none is left the window is over (the engine reports how many it wrote)
        if released and type(r) == "table" and r.orbs == 0 then stop() end
      end
    end
  end)
end)

-- RS-51 Secret Armlet (CE:697-756; Dungeon.cs:189-197): circles with a bad effect (> 4) get Next(5); unequipped,
-- all circles are re-rolled Next(10). Needs E10.
E.feature("weapons_secret_armlet", {"dungeons.circles_get", "dungeons.circles_set"}, function(E)
  local changed = false
  local back = false
  local function circles()
    local r = E.call("dungeons.circles_get")
    back = r ~= nil and r.back_floor == true
    return r and (r.circles or r) or {}
  end
  -- dungeons.circles_set takes exactly {index, effect} per circle (the side is the call's back_floor), applied to the floor given.
  local function write(list, f)
    local out = {}
    for _, c in ipairs(list) do
      local e = f(c)
      if e ~= nil then out[#out + 1] = {index = c.index, effect = e} end
    end
    if #out > 0 then
      local a = {circles = out}
      if back then a.back_floor = true end
      a.now = true                                      -- the floor is built: edit it now; a queued edit is only the fallback
      if not E.call("dungeons.circles_set", a) then a.now = nil; E.call("dungeons.circles_set", a) end
    end
    return #out > 0
  end
  E.on("game.dungeon.generated", function() changed = false end)
  E.every(E.ms(250), function()
    if not W.walking() then return end
    if W.equipped("ruby", 345) then
      if not changed then changed = write(circles(), function(c) if c.effect > 4 then return rng(5) end end) end
    elseif changed then
      write(circles(), function() return rng(10) end)
      changed = false
    end
  end)
end)

-- RS-52 Hercules' Wrath (CE:758-783): any HP drop of Ungaga seen over 100 ms (poison and other non-hit damage too)
-- gives a 30% chance of Stamina (1800 frames, the engine's native duration).
E.feature("weapons_hercules", {"characters.get", "player.status_add"}, function(E)
  local last
  E.every(E.ms(100), function()
    if not W.equipped("ungaga", 356) then last = nil; return end
    local c = E.call("characters.get", "ungaga")
    local hp = c and c.hp
    if not hp then return end
    if last and hp < last and rng(100) < 30 then E.call("player.status_add", {status = "stamina"}) end
    last = hp
  end)
end)

-- RS-53 Babel's Spear (CE:785-822): 6% per hit, stop 300 frames on every enemy with renderStatus == 2 (state == 2, on the floor).
E.feature("weapons_babel", {"game.enemy_hit", "combat.status_add", "entities.query"}, function(E)
  E.on("game.enemy_hit", function(ev)
    if not mine(ev, 357, "ungaga") then return end
    if rng(100) < 6 then
      for _, m in ipairs(monsters()) do
        if m.state == nil or m.state == 2 then E.call("combat.status_add", {entity = m.entity_id, status = "stop", duration_frames = 300}) end
      end
    end
  end)
end)

-- RS-54 Supernova (CE:824-1007): per enemy hit in a 250 ms window, Next(100) <= 10 (11%), then Next(4):
-- 0 stop 300, 1 poison, 2 anger/stamina 300, 3 goo (slow). Poison/anger need E11 (entities.set_stats).
E.feature("weapons_supernova", {"game.enemy_hit", "combat.status_add"}, function(E)
  local hit, order = {}, {}
  E.on("game.enemy_hit", function(ev)
    if mine(ev, 373, "osmond") and ev.entity and not hit[ev.entity] then hit[ev.entity] = true; order[#order + 1] = ev.entity end
  end)
  E.every(E.ms(250), function()
    local list = order
    hit, order = {}, {}
    for _, h in ipairs(list) do
      local proc, effect = rng(100), rng(4)
      if proc <= 10 then
        if effect == 0 then E.call("combat.status_add", {entity = h, status = "stop", duration_frames = 300})
        elseif effect == 1 then E.call("entities.set_stats", {entity = h, poison = true})
        elseif effect == 2 then E.call("entities.set_stats", {entity = h, anger_frames = 300})
        else E.call("combat.status_add", {entity = h, status = "slow", duration_frames = 1}) end
      end
    end
  end)
end)

-- RS-55 Star Breaker (CE:1009-1039): a kill within a 250 ms window, 2% (roll < 2), free attachment slot: Synthsphere (90).
E.feature("weapons_star_breaker", {"items.give"}, function(E)
  local kills = 0
  E.on("game.enemy_defeated", function() if W.equipped("osmond", 372) then kills = kills + 1 end end)
  E.every(E.ms(250), function()
    local k = kills
    kills = 0
    if k > 0 and rng(100) < 2 then
      if E.call("items.give", {id = 90}) then
        local p = E.data.popups.star_breaker_shooting_star
        E.popup(p.text, p.ms)
      end
    end
  end)
end)
