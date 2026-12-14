-- Shared pad reader: the PS2 button word Enhanced reads at Addresses.buttonInputs, built from input.state.
-- Enhanced: CheatCodes.cs:13-35 (Button flags). Used by the cheat codes, soft reset, Escape/Repair Powder and RS-32.
-- E.pad.mask() -> integer with the Button bits; E.pad.BTN names them. Cached per game tick.
-- (E.pad.down(name) reads one button with a single call.)
local BTN = {L2 = 1, R2 = 2, L1 = 4, R1 = 8, Triangle = 16, Circle = 32, Cross = 64, Square = 128, Select = 256,
             L3 = 512, R3 = 1024, Start = 2048, Up = 4096, Right = 8192, Down = 16384, Left = 32768}
local KEY = {L2 = "Gamepad:L2", R2 = "Gamepad:R2", L1 = "Gamepad:leftshoulder", R1 = "Gamepad:rightshoulder",
             Triangle = "Gamepad:y", Circle = "Gamepad:b", Cross = "Gamepad:a", Square = "Gamepad:x",
             Select = "Gamepad:back", L3 = "Gamepad:leftstick", R3 = "Gamepad:rightstick", Start = "Gamepad:start",
             Up = "Gamepad:dpup", Right = "Gamepad:dpright", Down = "Gamepad:dpdown", Left = "Gamepad:dpleft"}
local names = {}
for n in pairs(BTN) do names[#names + 1] = n end
table.sort(names, function(a, b) return BTN[a] < BTN[b] end)

local pad = {BTN = BTN, KEY = KEY, bound = false, cache_frame = -1, cache = 0}
E.pad = pad

function pad.bind()
  if pad.bound then return end
  pad.bound = true
  for _, n in ipairs(names) do E.call("input.bind", {id = "enh_pad_" .. n:lower(), keys = {KEY[n]}}) end
end

-- input.pad_get (engine): the game's own pad word after key mapping, keyboard included. Answers a number or a table with
-- buttons / mask / word / value. Without it the word is built from gamepad bindings only (keyboard players get nothing).
local function native_word()
  if not E.has("input.pad_get") then return nil end
  local r = E.call("input.pad_get", {})
  if type(r) == "number" then return r end
  if type(r) == "table" then
    for _, k in ipairs({"buttons", "mask", "word", "value"}) do if type(r[k]) == "number" then return r[k] end end
  end
  return nil
end

function pad.mask()
  if pad.cache_frame == E.frame then return pad.cache end
  local m = native_word()
  if m == nil then
    pad.bind()
    m = 0
    for _, n in ipairs(names) do
      local r = E.call("input.state", {id = "enh_pad_" .. n:lower()})
      if r and r.down then m = m | BTN[n] end
    end
  end
  pad.cache_frame, pad.cache = E.frame, m
  return m
end

-- Is this one button down (any combination)? One call, so per-tick polls read Square/Circle first and the whole word only when it is down.
function pad.down(name)
  if pad.cache_frame == E.frame then return pad.cache & BTN[name] ~= 0 end
  if E.has("input.pad_get") then return pad.mask() & BTN[name] ~= 0 end
  pad.bind()
  local r = E.call("input.state", {id = "enh_pad_" .. name:lower()})
  return r ~= nil and r.down == true
end

-- True while the party is on a floor and playing (not loading, not in a menu). Chronicle's world.get().walking.
function pad.walking()
  local w = E.world and E.world() or E.call("world.get")
  return w ~= nil and w.context == "dungeon" and w.walking == true
end
-- True on the dungeon pause screen (Enhanced: Player.CheckDunIsPaused = gameTask GAME_TASK_PAUSE): world.get().paused.
-- An engine without that field falls back to "a dungeon menu or pause is up" (walking == false), which also takes menus and loads.
function pad.paused()
  local w = E.world and E.world() or E.call("world.get")
  if w == nil or w.context ~= "dungeon" then return false end
  if w.paused ~= nil then return w.paused == true end
  return w.walking == false
end
