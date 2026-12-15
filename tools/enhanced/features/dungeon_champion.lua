-- RS-21 Champion (mini boss). Enhanced: MiniBoss.cs (all), Dungeon.cs:277-640 (CheckSpawns, DoMinibossSpawn, MiniBossMessage),
-- Dungeon.cs:1243-1257 (CheckMiniBossStamina). Numbers in E.data.champion.
-- Ops: entities.query{all=true} (all 15 slots), entities.set_stats (hp, max_hp, reward_exp, reward_money, drop_item; E11: item_resist, gold_drop_chance,
-- anger_frames, sent in a second call so an engine without E11 still gets the stat changes), entities.scale_set, world.get.
-- State: E.champion = {rolled, entity, slot, id}.
--
-- Upstream defect fixed (D4): when the champion holds a gate key, upstream moves the key to a random one of the 15 slots, possibly the
-- champion itself (the champion's own drop then overwrites it and the key is lost), an empty slot or a flying enemy. Here the key goes to
-- a live, non-flying enemy that is not the champion and does not already hold a key (Wise Owl has three holders), and the champion is
-- skipped if that move fails or no such enemy exists. Enemies are read with the all-slot query (dormant monsters included).
local C = E.data.champion
E.champion = E.champion or {rolled = false}
E.enemy_scales = E.enemy_scales or {}      -- handle -> size set by a mod (Tall Hammer never shrinks the champion's 1.5)

local function in_set(set, id) return set[id] ~= nil end

-- GetDungeonWeaponsTable (CustomChests.cs:107-135) through the data tables.
function E.weapon_table(dungeon, floor)
  local rule = E.data.chest_rules.weapon_table_by_dungeon[dungeon]
  if not rule then return nil end
  local name = rule.all or (floor <= E.data.chest_rules.first_half_max_floor[dungeon] and rule.first or rule.second)
  return E.data.chest_weapons[name]
end

local function pick(t) return t[E.rng.next(#t) + 1] end

-- MiniBoss.cs:113-147: what the champion drops.
local function roll_item(dungeon, floor)
  local weapons = E.weapon_table(dungeon, floor)
  if E.rng.next(100) < C.item_roll.backfloor_key.value then
    return E.data.dungeons.backfloor_keys[dungeon] or E.data.dungeons.backfloor_key_default, "key"
  elseif E.rng.next(100) < C.item_roll.weapon.value then
    return pick(weapons), "weapon"
  elseif E.rng.next(100) < C.item_roll.attachment.value then
    if E.rng.next(100) < C.item_roll.attachment.lucky.value then return pick(C.attachments_lucky), "attachment" end
    return pick(C.attachments_unlucky), "attachment"
  else
    if E.rng.next(100) < C.item_roll.item.lucky.value then return pick(C.items_lucky), "item" end
    return pick(C.items_unlucky), "item"
  end
end
E.champion_roll_item = roll_item

local function is_key(dungeon, item)
  for _, k in ipairs(E.data.dungeons.gate_keys[dungeon] or {}) do if k == item then return true end end
  return false
end

E.feature("champion", {"entities.query", "entities.set_stats", "entities.scale_set"}, function()
  local pending = nil          -- {dungeon, floor, tries, entity, id, ...}
  local warned_e11, warned_anger = false, false

  -- The 15 enemy slots as Enhanced sees them: slot -> monster record (dormant ones included), and the count of normal enemies.
  local function slots()
    local list, by = E.monsters_all()
    local n_normal = 0
    for _, m in ipairs(list or {}) do
      if in_set(C.normal_enemy_ids, m.native_model_id) then n_normal = n_normal + 1 end
    end
    return by or {}, n_normal, list ~= nil
  end

  local function apply(m, dungeon, floor, item)
    local e = m.entity_id
    local hp = m.health and m.health.current or 1
    local exp = m.combat and m.combat.reward_exp or 0
    local gold = m.combat and m.combat.reward_money or 0
    local r = E.call("entities.set_stats", {
      entity = e, max_hp = math.min(1000000, hp * C.hp_mult), hp = math.min(1000000, hp * C.hp_mult),
      reward_exp = math.min(32767, exp * C.abs_mult), reward_money = gold * C.gold_mult, drop_item = item})
    if not r then return false end
    if E.call("entities.scale_set", {entity = e, scale = C.scale_size}) then E.enemy_scales[e] = C.scale_size end
    -- Two calls: the engine refuses a whole call when one field is out of range, so a refused anger must not take the
    -- resistance and the drop chance with it (older engines; the merged one drops bad fields and lists them in `refused`).
    -- anger_frames is the raw word 79 * 65536 ("angry for good"), valid 0..2147483647 on the merged engine.
    local x, xe = E.call("entities.set_stats", {entity = e, item_resist = C.item_resist_percent, gold_drop_chance = C.drop_chance})
    if not x and not warned_e11 then
      warned_e11 = true
      E.log("warn", "champion: item_resist / gold_drop_chance refused: " .. tostring(xe and xe.message))
    end
    local y, ye = E.call("entities.set_stats", {entity = e, anger_frames = C.anger_frames_max})
    if not y and not warned_anger then
      warned_anger = true
      E.log("warn", "champion: anger_frames refused: " .. tostring(ye and ye.message))
    end
    return true
  end

  -- MiniBoss.cs:42-155 MiniBossSpawn, with the recursion (skipFirstRoll) as a loop. Returns the champion record or nil.
  local function spawn(by, dungeon, floor)
    if E.rng.next(C.spawn_roll.range) > C.spawn_roll.value then return nil end        -- rnd.Next(100) <= 30
    local n, m
    for _ = 1, 1000 do
      n = E.rng.next(15)
      m = by[n]
      if m and m.native_model_id and m.native_model_id > 0 and not in_set(C.flying_enemy_ids, m.native_model_id) then break end
      m = nil
    end
    if not m then return nil end
    local key = m.definition and m.definition.drop_item
    if key and is_key(dungeon, key) then                                               -- MiniBoss.cs:70-90
      local target
      for _ = 1, 1000 do
        local t = E.rng.next(15)
        local mt = by[t]
        if t ~= n and mt and E.monster_alive(mt) and mt.native_model_id and not in_set(C.flying_enemy_ids, mt.native_model_id)
           and not (mt.definition and is_key(dungeon, mt.definition.drop_item)) then target = mt; break end
      end
      if not target or not E.call("entities.set_stats", {entity = target.entity_id, drop_item = key}) then return nil end   -- key not moved: no champion
    end
    local item = roll_item(dungeon, floor)
    if not apply(m, dungeon, floor, item) then return nil, true end
    return m, false, item
  end

  local function announce()                                   -- MiniBossMessage, Dungeon.cs:672-694
    local waited = 0
    local t
    t = E.every(E.ms(100), function()
      waited = waited + 100
      if E.pad.walking() or waited >= 8000 then
        E.cancel(t)
        local p = E.data.popups.mysterious_enemy_warning
        E.popup(p.text, p.ms)
      end
    end)
  end

  local function attempt()
    local p = pending
    if not p then return end
    local by, n_normal, ok = slots()
    p.tries = p.tries + 1
    local ready = ok and next(by) ~= nil
    if not ready and p.tries < 100 then return end                                    -- wait for spawns, 10 s at most (CheckSpawns)
    E.cancel(p.timer)
    pending = nil
    if n_normal <= C.min_normal_enemies.value then return end                         -- Dungeon.cs:614-617 "Not enough normal enemies"
    local m, failed = spawn(by, p.dungeon, p.floor)
    if m then
      E.champion.rolled, E.champion.entity, E.champion.slot, E.champion.id = true, m.entity_id, m.slot, m.native_model_id
      announce()
    end
  end

  E.on_floor(function(f, reason)
    if reason == "back_floor" then                             -- the party really went down (world.get().back_floor)
      E.champion.rolled = false                                -- CheckMiniBossStamina: back floor clears the roll (Dungeon.cs:1253)
    elseif reason == "new_floor" then
      E.champion.rolled, E.champion.entity = false, nil
      for k in pairs(E.enemy_scales) do E.enemy_scales[k] = nil end
      if pending then E.cancel(pending.timer) end
      pending = nil
      if not f.event_floor then
        pending = {dungeon = f.dungeon, floor = f.floor, tries = 0}
        pending.timer = E.every(E.ms(100), attempt)
      end
    elseif reason == "left" then
      for k in pairs(E.enemy_scales) do E.enemy_scales[k] = nil end
      if pending then E.cancel(pending.timer) end
      pending = nil
    end
  end)
end)
