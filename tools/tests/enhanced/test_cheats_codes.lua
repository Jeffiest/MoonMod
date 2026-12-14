-- RS-13..18 cheat codes and RS-03 soft reset.
require("test_dungeon_support")
local S = package.loaded.enh_dev_support
return function(T)
  local check, eq = T.check, T.eq

  local function game(dungeon, floor, opts)
    opts = opts or {}
    opts.context = "town"; opts.supports = {"ui.message_box"}
    local g = S.new_game(T, opts)
    g.fake:enter_dungeon(dungeon or 0, floor or 2)
    g:emit("game.dungeon.generated", {dungeon_id = dungeon or 0, floor_id = floor or 2, back_floor = false})
    g.st.walking = false                                    -- paused
    return g
  end
  local function tap(g, name)
    local key = g.E.pad.KEY[name]
    g.fake:hold(key); g:tick(3); g.fake:release(key); g:tick(3)
  end
  local function enter(g, names) for _, n in ipairs(names) do tap(g, n) end end
  local function boxes(g) local t = {}; for _, b in ipairs(g.fake:boxes()) do t[#t + 1] = b.text end; return t end
  local function has(g, text) for _, t in ipairs(boxes(g)) do if t == text then return true end end return false end

  local CODES = {
    godmode = {"Down", "Up", "Square", "Circle", "Select", "Right", "Left", "Circle", "Square", "R1"},
    broken = {"Triangle", "L1", "R2", "Cross", "Left", "Up", "L2", "Circle", "Right", "Select"},
    powder = {"L2", "Down", "Select", "Square", "Triangle", "R2", "Up", "Right", "L1", "Cross"},
    money = {"R2", "Left", "L3", "Cross", "Up", "Select", "R1", "Triangle", "Square", "Down"},
    unlock = {"R3", "Triangle", "Up", "Select", "L2", "R2", "Left", "Select", "Circle", "R1"},
  }

  do -- the button table
    local g = S.new_game(T, {})
    local b = g.E.pad.BTN
    eq(b.L2, 1, "L2 = 1"); eq(b.Square, 128, "Square = 128"); eq(b.Start, 2048, "Start = 2048"); eq(b.Left, 32768, "Left = 32768")
    -- the codes as masks (CheatCodes.cs:41-56)
    local want = {godmode = {16384, 4096, 128, 32, 256, 8192, 32768, 32, 128, 8}}
    T.deep_eq(g.E.cheat_codes.godmode, want.godmode, "God Mode sequence in bit values")
    eq(#g.E.cheat_codes.unlock_floors, 10, "ten inputs")
  end

  do -- God Mode toggle
    local g = game()
    enter(g, CODES.godmode)
    eq(g.st.formula and g.st.formula.operation, "multiply", "incoming damage formula registered")
    eq(g.st.formula.value, 0, "x0: no damage")
    check(has(g, "^BCheater!!\n God Mode activated!^W"), "activation message (CheatCodes.cs:192)")
    eq(g.E.flag("cheats_used"), 1, "cheats_used flag set (0x21CE446C)")
    enter(g, CODES.godmode)
    eq(g.st.formula.value, 1, "the same code again turns it off")
    check(has(g, "^RCheat de-activated - God Mode^W"), "deactivation message")
  end

  do -- Broken Dagger, powders, gilda, floors
    local g = game()
    enter(g, CODES.broken)
    local a = g.calls("attachment")[1]
    eq(a and a.id, 90, "Synthsphere record"); check(a.stats == nil, "the 32 raw bytes of CheatCodes.cs:310-342, not stats")
    -- attachmentValues[0..31] as the C# assigns them (CheatCodes.cs:310-342)
    T.deep_eq(a.bytes, {90, 0, 1, 0, 226, 54, 0, 0, 0, 3, 0, 3, 0, 3, 0, 3, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99},
      "InitializeBD: sphere weapon 1, flags 14050, four stats of 768, five elements and ten slayers 99")
    eq(#a.bytes, 32, "32 bytes")
    check(has(g, "^BCheater!!\n Broken Dagger acquired!^W"), "message")
    enter(g, CODES.powder)
    eq(g.fake:count(178), 10, "ten Powerup Powders")
    check(has(g, "^BCheater!!\n Acquired 10 Powerup Powders!!^W"), "message")
    enter(g, CODES.money)
    eq(g.fake:gilda(), 65535, "Gilda set to 65535 in two adds")
    check(has(g, "^BCheater!!\n Acquired Max Gilda!^W"), "message")
    enter(g, CODES.unlock)
    T.deep_eq(g:calls("deepest")[1], {dungeon = 0, floor = 14}, "DBC: deepest floor 14 (CheatCodes.cs:243)")
    check(has(g, "^BCheater!!\n Unlocked all floors in this dungeon!^W"), "message")
  end

  do -- floor value by dungeon
    local want = {[0] = 14, [1] = 16, [2] = 17, [3] = 17, [4] = 14, [5] = 24, [6] = 99}
    for d, f in pairs(want) do
      local g = game(d, 2)
      enter(g, CODES.unlock)
      eq(g:calls("deepest")[1] and g:calls("deepest")[1].floor, f, "dungeon " .. d .. " unlocks floor " .. f)
    end
  end

  do -- only while paused; buffer rules
    local g = game()
    g.st.walking = true
    enter(g, CODES.godmode)
    eq(g.st.formula, nil, "playing: nothing is read")
    g.st.walking = false
    enter(g, {"Up"}); enter(g, CODES.godmode)
    check(g.st.formula ~= nil, "extra leading input: the last ten decide")
    eq(g.E.cheats_state and #g.E.cheats_state().inputs, 0, "the buffer is cleared on a match")
    local g2 = game()
    local bad = {table.unpack(CODES.godmode)}; bad[10] = "L1"
    enter(g2, bad)
    eq(g2.st.formula, nil, "a wrong last input does not match")
    eq(g2.E.flag("cheats_used"), nil, "no flag")
    local g3 = game()
    local dup = {"Down", "Up", "Up", "Square"}
    enter(g3, dup)
    T.deep_eq(g3.E.cheats_state().inputs, {16384, 4096, 128}, "a repeated button is added once (previousInputs only moves on a non-zero input)")
    local g4 = game()
    enter(g4, {"Down", "Up"})
    g4.fake:hold(g4.E.pad.KEY.Square); g4.fake:hold(g4.E.pad.KEY.Circle); g4:tick(3)
    g4.fake:release(g4.E.pad.KEY.Square); g4.fake:release(g4.E.pad.KEY.Circle); g4:tick(3)
    eq(#g4.E.cheats_state().inputs, 3, "a chord is one input with both bits")
    eq(g4.E.cheats_state().inputs[3], 160, "128 | 32")
  end

  do -- 11 inputs keep only ten
    local g = game()
    enter(g, {"Up", "Down", "Up", "Down", "Up", "Down", "Up", "Down", "Up", "Down", "Left"})
    eq(#g.E.cheats_state().inputs, 10, "ten inputs at most")
    eq(g.E.cheats_state().inputs[1], 16384, "the oldest was dropped")
  end

  do -- missing ops
    local g = S.new_game(T, {unsupported = {"input.state"}})
    check(#g.fake:logs_matching("cheats_codes is off") == 1, "off without input.state")
    local h = game(0, 2, {unsupported = {"items.attachment_give"}})
    enter(h, CODES.broken)
    check(has(h, "^BCheater!!\n Broken Dagger acquired!^W"), "without E5 the message shows but nothing is given")
  end

  -- Soft reset -------------------------------------------------------------------------------------------------------------
  local SIX = {"L1", "L2", "R1", "R2", "Select", "Start"}
  local function hold_all(g) for _, n in ipairs(SIX) do g.fake:hold(g.E.pad.KEY[n]) end end
  local function release_all(g) for _, n in ipairs(SIX) do g.fake:release(g.E.pad.KEY[n]) end end

  do
    local g = S.new_game(T, {context = "town"})
    hold_all(g); g:tick(100)
    eq(g.st.title, nil, "not before 2 s")
    g:tick(40)
    eq(g.st.title, 1, "after 2 s the game returns to the title (CheatCodes.cs:134-143)")
    release_all(g); g:tick(200)
    eq(g.st.title, 1, "no more once the buttons are let go")
  end

  do
    local g = S.new_game(T, {context = "town"})
    hold_all(g); g:tick(60); release_all(g); g:tick(100)
    eq(g.st.title, nil, "released before 2 s: no reset")
    hold_all(g); g.fake:release(g.E.pad.KEY.Start); g:tick(150)
    eq(g.st.title, nil, "five of the six: no reset")
    local d = game()
    hold_all(d); d:tick(130)
    eq(d.st.title, 1, "works in a dungeon too, outside the paused gate")
    local off = S.new_game(T, {unsupported = {"game.return_to_title"}})
    check(#off.fake:logs_matching("soft_reset is off") == 1, "off without E3")
  end
end
