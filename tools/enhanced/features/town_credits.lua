-- Game clear (TQ-25) and Jibubu (RS-83).
--
-- Enhanced: TownCharacter.cs:1877-1916. At the credits (area id -1) a custom "game cleared" byte (0x21CE448B) is set
--   and the Demon Shaft visit count (0x21CE70A0) is raised to 1 if 0; DemonShaftUnlockCheck sets that count back to 0
--   while the world map is open and the flag is still 0, so Demon Shaft stays locked until the game is cleared.
--   After the credits the save menu is forced open.
-- Here: the credits are seen as game.world.location_changed with area_id == -1; E.flag("game_cleared") records it
--   (E.town.game_cleared() reads it for the cheat module, which must not unlock Demon Shaft before). The visit-count lock
--   needs the native story value id behind 0x21CE70A0, which is not known: DEMON_SHAFT_VISIT stays nil (verify in
--   game); with an id it is written 0 until cleared and 1 at the credits (world.story_value_set).
-- Native already: Chronicle's world map shows Demon Shaft only after the game is cleared, so the lock matters only if a
--   mod/cheat opens it early. The "forced save after the credits" is an upstream PS2 fix (menu byte writes) and is not
--   ported; check in game whether Chronicle already saves after the credits.
-- RS-83 (PNACH 280-282): in Muska Racka (area 3) two data words (0x1D3CB68, 0x1D3CB6C) are forced to 1, "Jibubu stays
--   inside". The words are not a known map flag; JIBUBU stays nil (verify in game) and with {map_id, flag_id} it is
--   written true on entering area 3 (world.map_flag_set).

E.town = E.town or {}
E.feature("town_credits", function(E)
  local DEMON_SHAFT_VISIT = nil          -- story value id, verify in game
  local JIBUBU = nil                     -- {map_id = ?, flag_id = ?}, verify in game
  local CREDITS_AREA = -1                -- TownCharacter.cs:1879

  function E.town.game_cleared() return E.flag("game_cleared", false) == true end

  local function lock()
    if DEMON_SHAFT_VISIT and not E.town.game_cleared() then
      E.call("world.story_value_set", {id = DEMON_SHAFT_VISIT, value = 0})
    end
  end

  E.on("game.world.location_changed", function(ev)
    if ev.area_id == CREDITS_AREA and not E.town.game_cleared() then
      E.set_flag("game_cleared", true)                                 -- 0x21CE448B = 1
      if DEMON_SHAFT_VISIT then
        local v = E.call("world.story_value_get", {id = DEMON_SHAFT_VISIT})
        if v and v.value == 0 then E.call("world.story_value_set", {id = DEMON_SHAFT_VISIT, value = 1}) end
      end
    elseif ev.area_id == 3 and JIBUBU then
      E.call("world.map_flag_set", {map_id = JIBUBU.map_id, flag_id = JIBUBU.flag_id, value = true})
    else
      lock()
    end
  end)
  E.town.credits_config = function(visit, jibubu) DEMON_SHAFT_VISIT = visit; JIBUBU = jibubu end
end)
