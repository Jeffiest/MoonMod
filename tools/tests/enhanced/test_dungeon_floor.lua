-- RS-20 floor tracking, RS-22 floor-clear message, RS-32 leave from the floor-select screen, RS-30/31/81 constants.
require("test_dungeon_support")
local S = package.loaded.enh_dev_support
return function(T)
  local check, eq = T.check, T.eq

  do -- RS-20: E.floor, event floors, listeners, reasons
    local g = S.new_game(T, {context = "town"})
    local E = g.E
    local seen = {}
    g.fake:enter_dungeon(0, 2)
    eq(E.floor.dungeon, 0, "scene entry seeds E.floor from world.get (the resume path)"); eq(E.floor.floor, 2, "...floor too")
    E.on_floor(function(f, reason) seen[#seen + 1] = reason .. ":" .. tostring(f.dungeon) .. "/" .. tostring(f.floor) .. "/" .. tostring(f.event_floor) end)
    g:emit("game.dungeon.generated", {dungeon_id = 0, floor_id = 2, back_floor = false})
    T.deep_eq(seen, {"new_floor:0/2/false"}, "a built floor notifies listeners")
    eq(E.floor.dungeon, 0, "E.floor.dungeon"); eq(E.floor.floor, 2, "E.floor.floor"); check(E.floor.in_dungeon, "in_dungeon")
    g:emit("game.dungeon.generated", {dungeon_id = 0, floor_id = 3, back_floor = false})
    check(E.floor.event_floor, "DBC floor 3 is an event floor (Dungeon.cs:451)")
    g:emit("game.dungeon.generated", {dungeon_id = 0, floor_id = 3, back_floor = true})
    check(not E.floor.back_floor, "generated{back_floor=true} fires at floor load: the party is still on the front floor")
    eq(seen[#seen], "new_floor:0/3/true", "...and notifies nobody")
    g.st.on_back = true; g:tick(30)
    eq(seen[#seen], "back_floor:0/3/true", "the real entry (world.get().back_floor) has its own reason")
    check(E.floor.back_floor, "back_floor is published")
    g.st.on_back = false; g:tick(30)
    eq(seen[#seen], "front_floor:0/3/true", "coming back up")
    check(not E.floor.back_floor, "back_floor cleared")
    g:emit("game.dungeon.generated", {dungeon_id = 0, floor_id = 5, back_floor = false, prebuild = true})
    eq(E.floor.floor, 3, "a prebuild in town is ignored")
    g:emit("game.dungeon.resumed", {dungeon_id = 1, floor_id = 4})
    eq(seen[#seen], "resumed:1/4/false", "resumed floors notify with their own reason")
    g:emit("game.dungeon.generated", {dungeon_id = 2, floor_id = 0, back_floor = false, prebuild = true})
    g:emit("game.dungeon.resumed", {dungeon_id = 2, floor_id = 0})
    eq(seen[#seen], "new_floor:2/0/false", "a prebuilt first floor is reported as a new floor when the party arrives")
    g.fake:enter_town()
    eq(seen[#seen], "left:nil/nil/false", "leaving the dungeon clears E.floor")
    check(not E.floor.in_dungeon, "in_dungeon false in town")
    g:emit("game.scene.entered", {scene_id = "town"})
    eq(#seen, 7, "a second town scene does not notify again")
    -- the event-floor table of Dungeon.cs:451-482
    local want = {[0] = {3, 7, 14}, [1] = {8, 16}, [2] = {8, 17}, [3] = {8, 17}, [4] = {7, 14}, [5] = {24}, [6] = {99}}
    for d, list in pairs(want) do for _, f in ipairs(list) do check(E.is_event_floor(d, f), "event floor " .. d .. ":" .. f) end end
    check(not E.is_event_floor(6, 98), "Demon Shaft floor 98 is a normal floor")
    -- a failing listener is logged and does not stop the rest
    local ran = false
    E.on_floor(function() error("boom") end); E.on_floor(function() ran = true end)
    g:emit("game.dungeon.generated", {dungeon_id = 2, floor_id = 1, back_floor = false})
    check(ran, "a listener after a failing one still runs")
    check(#g.fake:logs_matching("floor listener.*boom") == 1, "the failure is logged")
  end

  do -- RS-22: floor clear message
    local g = S.new_game(T, {context = "town", supports = {"ui.message_box"}})
    local E = g.E
    g.fake:enter_dungeon(1, 2)
    local a = g.fake:spawn_monster({native_model_id = 8})
    local b = g.fake:spawn_monster({native_model_id = 12})
    g:emit("game.dungeon.generated", {dungeon_id = 1, floor_id = 2, back_floor = false})
    g:tick(120)
    eq(#g.fake:boxes(), 0, "no message while enemies live")
    g.fake:kill_monster(a)
    eq(#g.fake:boxes(), 0, "...or while one is left")
    g.fake:kill_monster(b)
    eq(#g.fake:boxes(), 1, "the last kill shows the floor-clear message")
    eq(g.fake:boxes()[1].ms, 4000, "for 4000 ms (Dungeon.cs:279)")
    check(g.fake:boxes()[1].text:find("There is no sign of monsters", 1, true) ~= nil, "text of game message 3319")
    check(g.fake:boxes()[1].text:find("Leave Dungeon", 1, true) ~= nil, "...with its second part")
    g.fake:spawn_monster({native_model_id = 8}); g.fake:kill_monster(g.fake.s.monsters[2])
    eq(#g.fake:boxes(), 1, "once per floor")
    g:emit("game.dungeon.generated", {dungeon_id = 1, floor_id = 3, back_floor = false})
    g.fake:clear_monsters()
    g:tick(61)
    eq(#g.fake:boxes(), 2, "quirk kept: a new floor with no enemies shows it at once")
  end

  do -- RS-22 also on event floors
    local g = S.new_game(T, {context = "town", supports = {"ui.message_box"}})
    g.fake:enter_dungeon(0, 14)
    local m = g.fake:spawn_monster({native_model_id = 112})
    g:emit("game.dungeon.generated", {dungeon_id = 0, floor_id = 14, back_floor = false})
    g.fake:kill_monster(m)
    eq(#g.fake:boxes(), 1, "boss floors show the message too (no event-floor test in Dungeon.cs:277)")
  end

  do -- RS-32: Circle pressed then released on the floor-select screen leaves
    local g = S.new_game(T, {context = "town"})
    g.st.selection = {dungeon_id = 1, floor_id = 0}
    g:tick(2)
    g.fake:hold("Gamepad:b"); g:tick(3)
    eq(g.st.left, nil, "pressing Circle does not leave yet")
    g.fake:release("Gamepad:b"); g:tick(2)
    eq(g.st.left, 1, "releasing Circle leaves through dungeons.leave")
    g:tick(5)
    eq(g.st.left, 1, "only once")
    g.st.selection = nil
    g.fake:hold("Gamepad:b"); g:tick(2); g.fake:release("Gamepad:b"); g:tick(2)
    eq(g.st.left, 1, "no floor-select screen, no leave")
    g.st.selection = {dungeon_id = 0, floor_id = 0}
    g.fake:hold("Gamepad:b"); g.fake:hold("Gamepad:x"); g:tick(2); g.fake:release("Gamepad:b"); g.fake:release("Gamepad:x"); g:tick(2)
    eq(g.st.left, 1, "Circle with another button is not Circle alone")
  end

  do -- RS-32 without dungeons.leave: nothing (world.transition cannot reach the dungeon towns)
    local g = S.new_game(T, {context = "town", unsupported = {"dungeons.leave"}})
    local sent
    g.fake:define_op("world.transition", function(a) sent = a; return {queued = true} end)
    g.st.selection = {dungeon_id = 2, floor_id = 0}
    g.fake:hold("Gamepad:b"); g:tick(2); g.fake:release("Gamepad:b"); g:tick(2)
    eq(sent, nil, "no world.transition fallback")
  end

  do -- one pad read first; input.pad_get (keyboard included) when the engine has it
    local g = S.new_game(T, {context = "town", pad_get = true})
    g.st.selection = {dungeon_id = 1, floor_id = 0}
    g.st.pad_word = 32; g:tick(3)
    g.st.pad_word = 0; g:tick(3)
    eq(g.st.left, 1, "Circle from the native pad word leaves")
  end

  do -- RS-30/31/81 constants
    do -- keys the engine does not bind come back in `ignored`: logged once, never an error
      local g2 = S.new_game(T, {})
      g2.fake:define_op("game.constants_set", function(a) return {ignored = {"fog_gate_frames", "fog_gate_step", "ungaga_throw_rate"}} end)
      local function count()
        local n = 0
        for _, l in ipairs(g2.fake.s.logs) do if l.message:find("game.constants_set ignored", 1, true) then n = n + 1 end end
        return n
      end
      g2.E.set_constants({lamb_wolf_threshold = 0.5}); g2.E.set_constants({lamb_wolf_threshold = 0.6}); g2.E.constants_ignored_logged = nil
      g2.E.set_constants({}); g2.E.set_constants({})
      eq(count(), 2, "the ignored keys are logged once per run (a flag resets it here)")
      eq(#g2.fake:error_logs(), 0, "...and not as an error")
    end
    local g = S.new_game(T, {})
    T.deep_eq(g.st.constants, {fog_gate_frames = 50, fog_gate_step = 30, ungaga_throw_rate = 44,
                                 trap_money_multiplier = 0.5, town_bgm_start_hour = 9.0, fishing_bite_radius = 2.0},
              "constants set at load")
    g.E.set_constants({lamb_wolf_threshold = 0.5})
    eq(g.st.constants.fog_gate_frames, 50, "set_constants keeps the others when another module adds one")
    eq(g.st.constants.lamb_wolf_threshold, 0.5, "...and adds its own")
    local n = #g.calls("constants")
    g.fake:enter_dungeon(3, 1)
    check(#g.calls("constants") > n, "re-applied on a dungeon scene")
  end

  do -- engine without the ops: features switch off, nothing fails
    local g = S.new_game(T, {unsupported = {"game.constants_set", "dungeons.selection", "entities.query"}})
    check(g.st.constants == nil, "no constants without the op")
    check(#g.fake:logs_matching("game_constants is off") == 1, "logged once")
    eq(#g.fake:error_logs(), 0, "no errors")
  end
end
