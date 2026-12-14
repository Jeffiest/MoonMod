-- RS-13..18 Cheat codes: a 10-input buffer read while the dungeon is paused. RS-19 (debug menus) is not ported.
-- Enhanced: CheatCodes.cs:36-185 (Monitor), 187-272 (the cheats). Poll every 50 ms (3 ticks).
-- Ops: input.pad_get or input.bind/state (E.pad), world.get (.paused), combat.register_player_formula (God Mode), items.give, items.attachment_give (E5),
-- economy.get/add, dungeons.deepest_floor_set (E4). Debug menus (CheatCodes.cs:233-241, DebugOptions 275-300, the retail
-- item/dungeon debug menus) are skipped: no op exists to open them; the two code sequences are not read.
local P = E.pad
local B = P.BTN
local function seq(...) local t = {}; for _, n in ipairs({...}) do t[#t + 1] = B[n] end; return t end

-- CheatCodes.cs:41-56 sequences, exactly.
local CODES = {
  godmode = seq("Down", "Up", "Square", "Circle", "Select", "Right", "Left", "Circle", "Square", "R1"),               -- :42
  broken_dagger = seq("Triangle", "L1", "R2", "Cross", "Left", "Up", "L2", "Circle", "Right", "Select"),             -- :44
  powerup_powders = seq("L2", "Down", "Select", "Square", "Triangle", "R2", "Up", "Right", "L1", "Cross"),           -- :46
  max_money = seq("R2", "Left", "L3", "Cross", "Up", "Select", "R1", "Triangle", "Square", "Down"),                  -- :48
  unlock_floors = seq("R3", "Triangle", "Up", "Select", "L2", "R2", "Left", "Select", "Circle", "R1"),               -- :54
}
E.cheat_codes = CODES

-- CheatCodes.cs:310-342 InitializeBD: the 32 raw bytes of the Broken Dagger attachment record (items.attachment_give accepts `bytes`),
-- which the engine lays over ATTACH_LIST (itemdata.hpp): item_no 90, sphere_weapon_no 1, sphere_flags 14050 (226, 54), sphere_level 0,
-- four s16 stats with the 3 in the HIGH byte (768 each), five elements 99, ten slayers 99, and the last byte. The id is written by
-- the engine from `id`. attachmentValues[0..31] in order:
local BROKEN_DAGGER = {90, 0, 1, 0, 226, 54, 0, 0, 0, 3, 0, 3, 0, 3, 0, 3,
                       99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99}
E.broken_dagger_bytes = BROKEN_DAGGER

local P_ = E.data.popups

E.feature("cheats_codes", {"input.state", "world.get"}, function()
  local inputs, previous, god = {}, 0, false

  local function add(m)                                        -- CheatCodes.cs:149-166 Add
    if #inputs == 10 then table.remove(inputs, 1) end
    inputs[#inputs + 1] = m
  end
  local function matches(code)                                 -- CheatCodes.cs:172-185 CheckSequence
    if #inputs ~= #code then return false end
    for i = 1, #code do if inputs[i] ~= code[i] then return false end end
    inputs = {}
    return true
  end
  local function used() E.set_flag("cheats_used", 1) end        -- Memory.WriteByte(0x21CE446C, 1), FL:108

  local function say(p) E.popup(p.text, p.ms) end

  local function toggle_god()                                   -- CheatCodes.cs:187-199 (Ultraman 0 -> 2, else -> 0)
    god = not god
    -- Incoming player damage x0 while on; x1 puts it back (there is no unregister).
    E.call("combat.register_player_formula", {id = "enh_godmode", operation = "multiply", value = god and 0 or 1})
    say(god and P_.cheat_godmode_on or P_.cheat_godmode_off)
  end
  local function broken_dagger()                                -- :203-208
    say(P_.cheat_broken_dagger)
    if E.has("items.attachment_give") then
      local r, err = E.call("items.attachment_give", {id = 90, bytes = BROKEN_DAGGER})
      if not r then E.log("warn", "Broken Dagger: items.attachment_give refused: " .. tostring(err and err.message)) end
    end
  end
  local function powerup_powders()                              -- :210-218
    say(P_.cheat_powerup_powders_10)
    E.call("items.give", {id = 178, count = 10})
  end
  local function max_money()                                    -- :220-225: gilda = 65535
    say(P_.cheat_max_gilda)
    local g = E.call("economy.get")
    local need = 65535 - (g and g.amount or 0)
    while need > 0 do
      local n = math.min(need, 32767)
      local r = E.call("economy.add", {amount = n})
      if not r or (r.added or 0) <= 0 then break end
      need = need - r.added
    end
  end
  local function unlock_floors()                                -- :243-272 UnlockFloors(current dungeon)
    local d = E.floor.dungeon
    local u = d and E.data.dungeons.unlock_floors[d]
    if u and E.has("dungeons.deepest_floor_set") then E.call("dungeons.deepest_floor_set", {dungeon = d, floor = u.floor}) end
    say(P_.cheat_unlock_all_floors)
  end

  E.every(E.ms(50), function()
    if not P.paused() then return end                           -- Player.CheckDunIsPaused() = gameTask 155 (world.get().paused)
    local m = P.mask()
    if m ~= 0 and m ~= previous then add(m); previous = m end   -- previous only moves on a non-zero input (CheatCodes.cs:68-75)
    if matches(CODES.godmode) then toggle_god(); used() end
    if matches(CODES.broken_dagger) then broken_dagger(); used() end
    if matches(CODES.powerup_powders) then powerup_powders(); used() end
    if matches(CODES.max_money) then max_money(); used() end
    if matches(CODES.unlock_floors) then unlock_floors(); used() end
  end)
  E.cheats_state = function() return {inputs = inputs, god = god} end
end)
