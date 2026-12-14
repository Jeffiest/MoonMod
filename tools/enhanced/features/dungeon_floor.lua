-- RS-20 Floor tracking and the event/boss floor list. Publishes E.floor and E.on_floor for the other dungeon modules.
-- Enhanced: Dungeon.cs:248-316 (floor change detection, per-floor reset), Dungeon.cs:451-482 (GetDungeonEventFloors).
--
-- E.floor = {dungeon, floor, back_floor, event_floor, in_dungeon}   (dungeon/floor are the game's native ids; floor 0-based)
-- E.on_floor(fn): fn(E.floor, reason) with reason one of
--   "new_floor"  a front floor was built (Enhanced: currentFloor ~= prevFloor, Dungeon.cs:288)
--   "back_floor" the floor's back floor was built (Enhanced does not treat it as a new floor, Dungeon.cs:1253)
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

local function set(dungeon, floor, back, reason)
  local f = E.floor
  f.dungeon, f.floor, f.back_floor, f.in_dungeon = dungeon, floor, back and true or false, true
  f.event_floor = E.is_event_floor(dungeon, floor)
  notify(reason)
end

E.on("game.dungeon.generated", function(ev)
  if ev.prebuild or ev.dungeon_id == nil then return end   -- built while the party is still in town
  set(ev.dungeon_id, ev.floor_id, ev.back_floor, ev.back_floor and "back_floor" or "new_floor")
end)
E.on("game.dungeon.resumed", function(ev)
  if ev.dungeon_id == nil then return end
  set(ev.dungeon_id, ev.floor_id, false, "resumed")
end)
E.on("game.scene.entered", function(ev)
  if ev.scene_id ~= "dungeon" and E.floor.in_dungeon then
    E.floor.in_dungeon = false
    E.floor.dungeon, E.floor.floor, E.floor.back_floor, E.floor.event_floor = nil, nil, false, false
    notify("left")
  end
end)

-- Leave the dungeon now: the game's debug command 170 in Enhanced (Dungeon.cs:1060, CheatCodes.cs:139).
-- dungeons.leave (E3b) if the engine has it, else world.transition to the dungeon's town.
local TOWN = {[0] = "norune-village", [1] = "matataki-village", [2] = "queens", [3] = "muska-lacka",
              [4] = "yellow-drops", [5] = "yellow-drops", [6] = "yellow-drops"}   -- 4-6 are assumed, check in game
function E.leave_dungeon(dungeon)
  if E.has("dungeons.leave") then
    local ok = E.call("dungeons.leave", {})
    if ok then return true end
  end
  local d = dungeon or E.floor.dungeon
  local town = TOWN[d] or "norune-village"
  local r = E.call("world.transition", {id = "chronicle:location:" .. town})
  return r ~= nil
end

E.feature("dungeon_floor", function() end)
