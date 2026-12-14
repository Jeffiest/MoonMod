-- Shared pad reader: the PS2 button word Enhanced reads at Addresses.buttonInputs, built from input.state.
-- Enhanced: CheatCodes.cs:13-35 (Button flags). Used by the cheat codes, soft reset, Escape/Repair Powder and RS-32.
-- E.pad.mask() -> integer with the Button bits; E.pad.BTN names them. Cached per game tick.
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

function pad.mask()
  pad.bind()
  if pad.cache_frame == E.frame then return pad.cache end
  local m = 0
  for _, n in ipairs(names) do
    local r = E.call("input.state", {id = "enh_pad_" .. n:lower()})
    if r and r.down then m = m | BTN[n] end
  end
  pad.cache_frame, pad.cache = E.frame, m
  return m
end

-- True while the party is on a floor and playing (not loading, not in a menu). Chronicle's world.get().walking.
function pad.walking()
  local w = E.call("world.get")
  return w ~= nil and w.context == "dungeon" and w.walking == true
end
-- True in a dungeon with a menu or pause up (Enhanced: Player.CheckDunIsPaused). walking == false is the closest read.
function pad.paused()
  local w = E.call("world.get")
  return w ~= nil and w.context == "dungeon" and w.walking == false
end
