-- RS-20 Floor tracking and the event/boss floor list. Publishes E.floor and E.on_floor for the other dungeon modules.
-- Enhanced: Dungeon.cs:248-316 (floor change detection, per-floor reset), Dungeon.cs:451-482 (GetDungeonEventFloors).
--
-- E.floor = {dungeon, floor, back_floor, event_floor, in_dungeon}   (dungeon/floor are the game's native ids; floor 0-based)
-- E.on_floor(fn): fn(E.floor, reason) with reason one of
--   "new_floor"  a front floor was built (Enhanced: currentFloor ~= prevFloor, Dungeon.cs:288). The floor's back floor is built
--                right after it (game.dungeon.generated{back_floor=true} arrives while the party is still on the front floor), so
--                modules that treat the back floor (chests, clown) do so in this same pass.
--   "back_floor" the party really went down to the back floor (world.get().back_floor became true; Dungeon.cs:1253)
--   "front_floor" the party came back up from the back floor
--   "resumed"    the party is on a floor again with no rebuild (game.dungeon.resumed)
--   "left"       the party left the dungeon (Enhanced: prevFloor = 200, Dungeon.cs:340)
-- E.floor_listeners is the plain list behind it. Handlers are registered at load time, so E.floor is already updated
-- when any module's own game.dungeon.* handler runs.
E.floor = E.floor or {dungeon = nil, floor = nil, back_floor = false, event_floor = false, in_dungeon = false}
E.floor_listeners = E.floor_listeners or {}

function E.on_floor(fn) table.insert(E.floor_listeners, fn) end

function E.is_event_floor(dungeon, floor)
  local list = E.data.dungeons.event_floors[dungeon]
  if not list then return false end
  for _, f in ipairs(list) do if f == floor then return true end end
  return false
end

local function notify(reason)
  for _, fn in ipairs(E.floor_listeners) do
    local ok, err = pcall(fn, E.floor, reason)
    if not ok then E.log("error", "floor listener (" .. reason .. "): " .. tostring(err)) end
  end
end

-- The all-slot monster read (entities.query{all=true}): 15 slots, each with a state field (-1 = empty slot). Returns the list
-- of non-empty slot records and a by-slot table, or nil when the engine cannot do it (the callers then do nothing, never guess).
function E.monster_alive(m)
  if m.state == -1 then return false end
  if m.health and m.health.current ~= nil then return m.health.current > 0 end
  return (m.state or 0) >= 1
end
function E.monsters_all()
  local q = E.call("entities.query", {all = true})
  if not q or type(q.entities) ~= "table" then return nil end
  local list, by = {}, {}
  for _, m in ipairs(q.entities) do
    if m.state ~= -1 and m.slot and m.slot < 15 then list[#list + 1] = m; by[m.slot] = m end
  end
  return list, by
end
-- Live monsters left on the floor: world.get().monsters_left when the engine has it, else counted from the all-slot read; nil if unknown.
function E.monsters_left()
  local w = E.call("world.get")                      -- fresh: called from kill events, where the per-tick cache may be stale
  if w and type(w.monsters_left) == "number" then return w.monsters_left end
  local list = E.monsters_all()
  if not list then return nil end
  local n = 0
  for _, m in ipairs(list) do if E.monster_alive(m) then n = n + 1 end end
  return n
end

local prebuilt = nil     -- {dungeon, floor} built in town by quick passage; the first "resumed" for it is the real new floor

local function set(dungeon, floor, back, reason)
  local f = E.floor
  f.dungeon, f.floor, f.back_floor, f.in_dungeon = dungeon, floor, back and true or false, true
  f.event_floor = E.is_event_floor(dungeon, floor)
  notify(reason)
end

-- game.dungeon.generated{back_floor=true} fires at floor load, while the party is on the front floor: it does not mean the party is
-- on the back floor, so it never changes E.floor (the back floor is processed in the new_floor pass).
E.on("game.dungeon.generated", function(ev)
  if ev.dungeon_id == nil or ev.back_floor then return end
  if ev.prebuild then prebuilt = {ev.dungeon_id, ev.floor_id}; return end          -- built while the party is still in town
  prebuilt = nil
  set(ev.dungeon_id, ev.floor_id, false, "new_floor")
end)
E.on("game.dungeon.resumed", function(ev)
  if ev.dungeon_id == nil then return end
  local pre = prebuilt
  prebuilt = nil
  if pre and pre[1] == ev.dungeon_id and pre[2] == ev.floor_id then
    set(ev.dungeon_id, ev.floor_id, false, "new_floor")                              -- a prebuilt first floor is a new floor
  else
    set(ev.dungeon_id, ev.floor_id, false, "resumed")
  end
end)

-- Seed E.floor from world.get() when the party is on a floor that no event announced (resume, hot reload, mod switched on mid-floor).
-- Fixed (event / boss) floors publish nothing (game.dungeon.generated comes only from the random-floor builder), so when E.floor
-- is stale, i.e. world.get names another dungeon or floor, that is a new floor.
local function seed(only_if_unset)
  local w = E.world and E.world() or E.call("world.get")
  if not (w and w.context == "dungeon" and w.dungeon_id ~= nil and w.floor_id ~= nil) then return end
  if E.floor.in_dungeon then
    if only_if_unset then return end
    if E.floor.dungeon ~= w.dungeon_id or E.floor.floor ~= w.floor_id then
      prebuilt = nil
      set(w.dungeon_id, w.floor_id, false, "new_floor")
    end
    return
  end
  set(w.dungeon_id, w.floor_id, w.back_floor == true, "resumed")
end

E.on("game.scene.entered", function(ev)
  if ev.scene_id == "dungeon" then
    seed()
  elseif E.floor.in_dungeon then
    E.floor.in_dungeon = false
    E.floor.dungeon, E.floor.floor, E.floor.back_floor, E.floor.event_floor = nil, nil, false, false
    notify("left")
  end
end)

E.feature("dungeon_floor", function()
  E.after(1, function() seed(true) end)
  -- The real entry to / exit from the back floor (GAME_TASK_URA_SWAP) is only visible in world.get().back_floor.
  E.every(E.ms(250), function()
    if not E.floor.in_dungeon then return end
    local w = E.world and E.world() or E.call("world.get")
    if not w or w.context ~= "dungeon" then return end
    if w.back_floor == nil then return end
    local back = w.back_floor == true
    if back ~= E.floor.back_floor then
      E.floor.back_floor = back
      notify(back and "back_floor" or "front_floor")
    end
  end)
end)

-- Leave the dungeon now: GAME_TASK_ESCAPE_INIT (Dungeon.cs:1060 debug command 170), the game picks the town itself. dungeons.leave is
-- required (world.transition cannot reach the Shipwreck, Sun & Moon, Moon Sea, Gallery or Demon Shaft towns). True only if it worked.
function E.leave_dungeon()
  if not E.has("dungeons.leave") then return false end
  return E.call("dungeons.leave", {}) ~= nil
end
