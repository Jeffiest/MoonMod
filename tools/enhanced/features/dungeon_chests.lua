-- RS-23/24/27 chest randomizer, RS-25 Map/Magical Crystal ownership, RS-26 clown rewards.
-- Enhanced: CustomChests.cs (all). Tables in E.data.chest_items / chest_weapons / backfloor_items / clown / chest_rules / quest_chest_items.
-- Ops: dungeons.chests_get (read), dungeons.chests_set + dungeons.clown_rewards_set (E13), items.owned, items.storage (E23, optional),
-- player.tuning_set (map/monster reveal).
--   dungeons.chests_get{back_floor=bool} lists the used, non-mimic boxes with their real slot number in .chest (holes are normal);
--   everything below indexes by that slot number (0-based), never by list position.
--   dungeons.chests_set{back_floor, chests = {{index = chest number, item, large, trap}}}   large = weapon (big) chest, trap 0..5 on those
--   Front and back floor are done in one pass on the new floor: game.dungeon.generated{back_floor=true} arrives at floor load, while
--   the party is still on the front floor, so the back floor's chests are read with chests_get{back_floor=true}.
--   dungeons.clown_rewards_set{big = {id}, small = {id}}   one id: Enhanced writes the rolled item into every reward slot
-- Chronicle 2: E.chronicle2_owned() (set by the weapons module); absent means false.
-- Deviations: chests_get leaves mimics out, so the mimic skip (CC:436-438, id <= 40) is a safety check only. The clown is rolled when a floor is
-- built (and again on a game.dungeon.clown event if the engine sends one), not when the clown appears (CheckClown, Dungeon.cs:826-844).
local D, R = E.data, E.data.chest_rules

-- Merge helper for player.tuning_set (it replaces the owner's whole set). Shared by name with other modules.
E.tuning = E.tuning or {}
function E.tuning_merge(fields)
  for k, v in pairs(fields) do E.tuning[k] = v end
  return E.call("player.tuning_set", E.tuning)
end

local function chronicle2() return E.chronicle2_owned and E.chronicle2_owned() and true or false end

local function half_table(map, dungeon, floor)               -- first / second / all by dungeon (CC:143-362)
  local rule = map[dungeon]
  if not rule then return nil end
  if rule.all then return rule.all end
  return (floor <= R.first_half_max_floor[dungeon]) and rule.first or rule.second
end

local function copy(t) local o = {}; for i, v in ipairs(t) do o[i] = v end; return o end
local function pick(t) return t[E.rng.next(#t) + 1] end

-- Static tables of CustomChests.cs that the code rewrites at run time keep their last written value for the whole session.
local clown_small = copy(D.clown.clownCommonSmallTable)     -- index 23 (Lua 24): CC:188-323, quirk: never written for dungeons 0 and 6
local QUEST_NAME = {[0] = "laura", [1] = "ro", [2] = "phil", [3] = "zabo", [6] = "cool"}   -- CC:170-358 / quest_hint_<name>
E.clown_small_table = function() return clown_small end

local function owned_count(id)
  local r = E.call("items.owned")
  local n = 0
  for _, it in ipairs(r and r.items or {}) do if it.item_no == id then n = n + it.count end end
  return n
end
local function owned_anywhere(id)                            -- CheckItemQuestReward(id): bag and storage
  if owned_count(id) > 0 then return true end
  if E.has("items.storage") then
    local s = E.call("items.storage")
    for _, v in ipairs(s and s.items or {}) do if v == id or (type(v) == "table" and v.item_no == id) then return true end end
  end
  return false
end

local armed = nil            -- itemQuestSpawn / itemQuestitemID, carried from the front floor's build to the back floor's
E.chest_quest_armed = function() return armed end

local function roll_item_quest(item, threshold)               -- CC:714-731
  if E.rng.next(0, 100) > threshold then
    if not owned_anywhere(item) then armed = item end
  end
end

-- RS-25 and RS-23/24/27 --------------------------------------------------------------------------------------------------
E.feature("map_crystal", {"player.tuning_set", "items.owned"}, function()
  E.on_floor(function(f, reason)
    if reason == "left" or reason == "resumed" or reason == "front_floor" then return end
    -- CC:376-377, 567-576: owning the Map / Magical Crystal (bag) switches them on for the floor.
    E.tuning_merge({map_reveal = owned_count(233) > 0, monster_reveal = owned_count(234) > 0})
  end)
end)

E.feature("chest_randomizer", {"dungeons.chests_get", "dungeons.chests_set", "items.owned"}, function()
  local pending
  -- The floor is already built when the chests are read, so the edit goes in at once (now = true: the floor the player is on). A
  -- queued edit is tagged with its floor and dropped by a build of another floor, so it is the fallback for the back floor while the
  -- player is on the front (the engine refuses now there) and for engines without `now`.
  local function put(a)
    a.now = true
    if E.call("dungeons.chests_set", a) then return end
    a.now = nil
    E.call("dungeons.chests_set", a)
  end

  local function front(f, by_slot, c2)
    local d, floor = f.dungeon, f.floor
    local items = copy(D.chest_items[half_table(R.item_table_by_dungeon, d, floor)])
    local weapons = D.chest_weapons[half_table(R.weapon_table_by_dungeon, d, floor)]
    if d == 6 then items[R.demonshaft_index5.index + 1] = floor <= R.demonshaft_index5.floor_max and 231 or 181 end   -- CC:331, 343
    armed = nil                                                                  -- CC:140 itemQuestSpawn = false
    if QUEST_NAME[d] then                                                        -- CC:170-173 ... 355-358
      local q = E.flag("quest_hint_" .. QUEST_NAME[d])
      if q == 1 or q == true then
        for _, row in ipairs(D.quest_chest_items) do
          if row.dungeon == d then roll_item_quest(row.item, row.threshold) end
        end
      end
    end
    local big = R.big_chest_base + R.big_chest_per_dungeon * d                   -- CC:364-366
    if c2 then big = 2 * big - 1000 end                                          -- CC:368-372
    local has_map, has_mc = owned_count(233) > 0, owned_count(234) > 0           -- CC:376-377 (bag only)
    local first_is_map = by_slot[0] ~= nil and by_slot[0].item_id == 233         -- CC:381 firstChestItem == 233 (slot 0)
    local owns = has_map or has_mc
    local start
    if first_is_map then start = owns and 0 or 2 else start = owns and 1 or 3 end   -- offsets 0x00/0x80/0x40/0xC0 (CC:384-403)
    local out = {}
    for i = 0, 7 do
      local chest = by_slot[start + i]                                          -- window slots start .. start+7
      local spawn = true
      if i <= 1 and owns then spawn = (i == 0 and has_map) or (i == 1 and has_mc) end   -- CC:410-430
      if chest and spawn and chest.item_id > R.mimic_id_skip.value then
        if E.rng.next(R.chest_size_roll_range) < big then                        -- item chest
          local v = pick(items)
          if v == R.powerup_item and not c2 then                                  -- CC:447-455
            if E.rng.next(100) < R.powerup_reroll.value then v = pick(items) end
          end
          out[#out + 1] = {index = chest.chest, item = v, large = false}
        else                                                                      -- weapon chest
          out[#out + 1] = {index = chest.chest, item = pick(weapons), large = true, trap = E.rng.next(R.trap_roll_range)}
        end
      end
    end
    return out
  end

  local function back(f, by_slot)
    local d, floor = f.dungeon, f.floor
    local weapons = D.chest_weapons[half_table(R.weapon_table_by_dungeon, d, floor)]
    local c2 = chronicle2()
    local big = R.big_chest_base + R.big_chest_per_dungeon * d
    if c2 then big = 2 * big - 1000 end
    local spawned = false                                                         -- itemQuestSpawned = false (CC:497)
    local out = {}
    for i = 0, 6 do
      local size = E.rng.next(R.chest_size_roll_range)                            -- rolled before the mimic check (CC:499-501)
      local chest = by_slot[i]
      if chest and chest.item_id > R.mimic_id_skip.value then
        if size < big then
          local v = pick(D.backfloor_items)
          if v == R.powerup_item then                                             -- CC:512-519: no Chronicle 2 check on the back floor
            if E.rng.next(100) < R.backfloor_powerup_reroll.value then v = pick(D.backfloor_items) end
          end
          if armed and not spawned then v = armed; spawned = true end             -- CC:522-529
          out[#out + 1] = {index = chest.chest, item = v, large = false}
        else
          out[#out + 1] = {index = chest.chest, item = pick(weapons), large = true, trap = E.rng.next(R.trap_roll_range)}
        end
      end
    end
    return out
  end

  local function slots_of(g)
    local by, any = {}, false
    for _, c in ipairs(g.chests or {}) do if c.chest ~= nil then by[c.chest] = c; any = true end end
    return by, any
  end

  local function try()
    local p = pending
    if not p then return end
    p.tries = p.tries + 1
    local c2 = chronicle2()
    if not p.front_done then
      local g = E.call("dungeons.chests_get")
      if g and g.back_floor ~= true then
        local by, any = slots_of(g)
        if any then
          p.front_done = true
          local chests = front(p.f, by, c2)
          if #chests > 0 then put({back_floor = false, chests = chests}) end
        end
      end
    end
    if p.front_done and not p.back_done then                                      -- the back floor is built right after the front one
      p.back_tries = p.back_tries + 1
      local g = E.call("dungeons.chests_get", {back_floor = true})
      local by, any = {}, false
      if g and g.back_floor == true then by, any = slots_of(g) end
      if any then
        p.back_done = true
        local chests = back(p.f, by)
        if #chests > 0 then put({back_floor = true, chests = chests}) end
      end
    end
    if (p.front_done and (p.back_done or p.back_tries >= 100)) or (not p.front_done and p.tries >= 100) then
      E.cancel(p.timer); pending = nil
    end
  end

  E.on_floor(function(f, reason)
    if reason == "left" or reason == "resumed" then
      if pending then E.cancel(pending.timer); pending = nil end
      return
    end
    if reason ~= "new_floor" then return end
    if pending then E.cancel(pending.timer); pending = nil end
    if f.event_floor then return end                                              -- only floors that start CheckSpawns (Dungeon.cs:301)
    pending = {f = {dungeon = f.dungeon, floor = f.floor}, tries = 0, back_tries = 0}
    pending.timer = E.every(E.ms(100), try)
    try()
  end)
end)

-- RS-26 Clown ------------------------------------------------------------------------------------------------------------
E.feature("clown_rewards", {"dungeons.clown_rewards_set"}, function()
  local function roll(f)
    local d, floor = f.dungeon, f.floor
    local rule = D.clown.table_map[d]
    if not rule then return end
    local half = rule.all or ((floor <= R.first_half_max_floor[d]) and rule.first or rule.second)
    if D.clown.small_index23_by_dungeon[d] then clown_small[24] = D.clown.small_index23_by_dungeon[d] end   -- CC:188-323
    local function table_for(name) if name == "clownCommonSmallTable" then return clown_small end return D.clown[name] end
    local lucky = chronicle2() and R.clown_lucky_chance.chronicle2 or R.clown_lucky_chance.normal           -- CC:579-586
    local function one(weapon_tbl, common_tbl)
      if E.rng.next(100) >= lucky then return pick(weapon_tbl) end                                         -- CC:590-592
      return pick(common_tbl)
    end
    local big = one(D.clown[half.big], D.clown.clownCommonBigTable)
    local small = one(table_for(half.small), clown_small)
    E.call("dungeons.clown_rewards_set", {big = {big}, small = {small}})
    E.last_clown = {big = big, small = small}
  end
  E.on_floor(function(f, reason)
    if reason == "new_floor" and not f.event_floor then roll(f) end
  end)
  E.on("game.dungeon.clown", function() if E.floor.in_dungeon and not E.floor.event_floor then roll(E.floor) end end)
end)
