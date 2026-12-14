-- RS-22 Floor-clear message and RS-32 leave the dungeon from the floor-select screen.
--
-- RS-22. Enhanced: Dungeon.cs:276-282, Dayuppy.cs:1043-1060 (game message 3319, shown for 4000 ms), ReusableFunctions.cs:253-272.
-- The message is shown once per floor when no enemy is left alive. Upstream quirk kept: the test is "all 15 slots dead", so
-- a floor with no enemies at all shows it at once (Dungeon.cs:277 has no "was anyone ever alive" check). It also runs on
-- event and boss floors, and the flag resets on each new floor (Dungeon.cs:296). Text decoded from Dayuppy.cs:1043.
local CLEAR_TEXT = "There is no sign of monsters\non this floor. You can use your\nescape skill.\n^B\"Leave Dungeon\" available!^W"
E.floor_clear_text = CLEAR_TEXT

E.feature("floor_clear_message", {"entities.query"}, function()
  local shown = false
  local function check()
    if shown or not E.floor.in_dungeon then return end
    local q = E.call("entities.query", {type = "monster"})
    if q and (q.count or #(q.entities or {})) == 0 then
      shown = true
      E.popup(CLEAR_TEXT, 4000)                                 -- Dungeon.cs:279 (ms 4000)
    end
  end
  E.on_floor(function(f, reason)
    if reason == "new_floor" then
      shown = false                                             -- hasClearMessageShown = false (Dungeon.cs:296)
      E.after(E.ms(1000), check)                                -- floors with no enemies: at once (quirk)
    elseif reason == "back_floor" then
      E.after(E.ms(1000), check)
    end
  end)
  E.on("game.enemy_defeated", function() check() end)
end)

-- RS-32. Enhanced: Dungeon.cs:354-357 and 1052-1071 FloorSelectionScreen. With the floor menu up (dungeonMode == 4),
-- Circle pressed alone and then released leaves the dungeon (debug command 170).
E.feature("floor_select_leave", {"dungeons.selection", "input.state"}, function()
  local circle_down = false
  E.every(1, function()
    local s = E.call("dungeons.selection")
    if not s then circle_down = false; return end
    local m = E.pad.mask()
    if not circle_down then
      if m == E.pad.BTN.Circle then circle_down = true end       -- buttonInputs == Circle exactly
    elseif m ~= E.pad.BTN.Circle then
      circle_down = false
      E.leave_dungeon(s.dungeon_id)
    end
  end)
end)
