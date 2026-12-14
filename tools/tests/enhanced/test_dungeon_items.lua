-- RS-33/34/35 Escape Powder and Repair Powder as active items, and the item flags.
require("test_dungeon_support")
local S = package.loaded.enh_dev_support
return function(T)
  local check, eq = T.check, T.eq
  local SQ = "Gamepad:x"

  local function game(opts)
    opts = opts or {}
    opts.context = "town"; opts.supports = opts.supports or {"ui.message_box"}
    local g = S.new_game(T, opts)
    g.fake:enter_dungeon(0, 2)
    g:emit("game.dungeon.generated", {dungeon_id = 0, floor_id = 2, back_floor = false})
    return g
  end

  do -- item flags (TownCharacter.cs:112-126)
    local g = S.new_game(T, {})
    local defs = {}
    for _, d in ipairs(g.calls("itemdef")) do defs[d.id] = d end
    T.deep_eq(defs[175], {id = 175, equippable = true, stackable = true, active_slot = true}, "Escape Powder: equippable, stackable, active arrow")
    T.deep_eq(defs[176], {id = 176, stackable = true}, "Revival Powder stackable")
    T.deep_eq(defs[177], {id = 177, equippable = true, stackable = true}, "Repair Powder equippable and stackable")
    T.deep_eq(defs[183], {id = 183, stackable = true}, "Auto-Repair Powder stackable")
    eq(defs[233].sort, 8, "Map sorts at 8"); eq(defs[234].sort, 8, "Magical Crystal sorts at 8")
    eq(defs[241].discardable, true, "Magical Lamp discardable"); eq(defs[243].discardable, true, "Shell Ring discardable")
    eq(#g.calls("itemdef"), 8, "eight definitions")
    g:emit("game.save.loaded", {})
    eq(#g.calls("itemdef"), 16, "applied again after a save load")
    local off = S.new_game(T, {unsupported = {"items.definition_set"}})
    eq(#off.fake:logs_matching("item_flags is off"), 1, "off without the E15 op")
  end

  do -- Escape Powder: prompt, spam guard, confirm
    local g = game()
    g.fake:set_quick(1, 175, 3)
    g.fake:hold(SQ); g:tick(2)
    eq(#g.fake:boxes(), 1, "first Square shows the prompt")
    check(g.fake:boxes()[1].text:find("Are you sure you want to leave", 1, true) ~= nil, "prompt text (Dungeon.cs:1090)")
    eq(g.fake:boxes()[1].ms, 3000, "for 3000 ms")
    eq(g.st.left, nil, "no leave yet")
    g.fake:release(SQ); g:tick(2)
    g.fake:hold(SQ); g:tick(2)
    eq(g.st.left, nil, "a second Square inside 500 ms is the spam guard")
    g.fake:release(SQ); g:tick(30)
    g.fake:hold(SQ); g:tick(1)
    eq(g.st.left, 1, "a second Square after 500 ms leaves the dungeon")
    eq(g.fake:count(175), 2, "one Escape Powder used")
    g.fake:release(SQ)
  end

  do -- the window closes after 3 s
    local g = game()
    g.fake:set_quick(1, 175, 3)
    g.fake:hold(SQ); g:tick(2); g.fake:release(SQ)
    g:tick(190)
    g.fake:hold(SQ); g:tick(2)
    local prompts = 0
    for _, b in ipairs(g.fake:boxes()) do if b.text:find("Are you sure", 1, true) then prompts = prompts + 1 end end
    eq(prompts, 2, "after 3000 ms Square asks again")
    eq(g.st.left, nil, "and does not leave")
  end

  do -- a Square that is only held never confirms (squareActive stays set)
    local g = game()
    g.fake:set_quick(2, 175, 1)
    g.fake:hold(SQ); g:tick(40)
    eq(g.st.left, nil, "held Square: no leave (Dungeon.cs:1076-1108)")
  end

  do -- conditions: animation, walking, other buttons, no powder
    local g = game()
    g.fake:set_quick(1, 175, 1)
    g.st.action_no = 26
    g.fake:hold(SQ); g:tick(3)
    eq(#g.fake:boxes(), 0, "throwing animation: nothing (action 26)")
    g.st.action_no = 18; g:tick(2)
    eq(#g.fake:boxes(), 1, "action 18 counts as idle")
    g.fake:release(SQ); g:tick(2)
    local g2 = game()
    g2.fake:set_quick(1, 175, 1)
    g2.st.walking = false
    g2.fake:hold(SQ); g2:tick(3)
    eq(#g2.fake:boxes(), 0, "not walking (menu up): nothing")
    local g3 = game()
    g3.fake:set_quick(1, 175, 1)
    g3.fake:hold(SQ); g3.fake:hold("Gamepad:b"); g3:tick(3)
    eq(#g3.fake:boxes(), 0, "Square with another button is not Square alone")
    local g4 = game()
    g4.fake:hold(SQ); g4:tick(3)
    eq(#g4.fake:boxes(), 0, "no powder in an active slot: nothing")
  end

  do -- Repair Powder
    local g = game()
    g.fake:set_quick(1, 177, 2)
    g.st.weapon = {id = "chronicle:weapon:261", item_no = 261, slot = 0, durability = 10, durability_max = 50}
    local set
    g.fake:define_op("weapons.durability_set", function(a) set = a; g.st.weapon.durability = a.durability; return {} end)
    g.fake:hold(SQ); g:tick(2)
    eq(set and set.durability, 50, "durability restored to the maximum")
    eq(set and set.id, 261, "on the equipped weapon")
    eq(g.fake:boxes()[1].text, "Used Repair Powder!", "message (Dungeon.cs:1160)"); eq(g.fake:boxes()[1].ms, 2000, "2000 ms")
    eq(g.fake:count(177), 1, "one powder used")
    g.fake:release(SQ); g:tick(2)
    g.fake:hold(SQ); g:tick(3)
    eq(g.fake:count(177), 1, "a full weapon does not use a powder")
    eq(#g.fake:boxes(), 1, "...and shows nothing")
    eq(g.st.left, nil, "Repair Powder never leaves")
  end

  do -- RS-35: the game's own Leave Dungeon uses an active Escape Powder when the bag has none
    local g = game()
    g.fake:set_quick(1, 175, 2)
    g:emit("game.item_used", {item_no = 175, native = true})
    eq(g.fake:count(175), 1, "menu escape: one active Escape Powder used")
    local g2 = game()
    g2.fake:set_quick(1, 175, 2); g2.fake:give_bag(175, 1)
    g2:emit("game.item_used", {item_no = 175, native = true})
    eq(g2.fake:count(175), 3, "the bag has one: the game used that one, the active ones stay")
    local g3 = game()
    g3.fake:set_quick(1, 175, 2)
    g3.fake:hold(SQ); g3:tick(2); g3.fake:release(SQ); g3:tick(32); g3.fake:hold(SQ); g3:tick(1); g3.fake:release(SQ)
    eq(g3.fake:count(175), 1, "active escape used once")
    g3:emit("game.item_used", {item_no = 175, native = true})
    eq(g3.fake:count(175), 1, "...and not counted again for the same leave (dunUsedActiveEscape)")
    local g4 = game()
    g4.fake:set_quick(1, 175, 2)
    g4:emit("game.item_used", {item_no = 175})
    eq(g4.fake:count(175), 2, "an item use by a mod call is not a menu escape")
    g4:emit("game.dungeon.left_by_escape", {})
    eq(g4.fake:count(175), 1, "game.dungeon.left_by_escape does the same")
  end

  do -- the selected slot wins when the engine reports it
    local g = game()
    g.fake:set_quick(1, 175, 1); g.fake:set_quick(2, 177, 1)
    local base = g.game.items.quick_slots
    g.fake:define_op("items.quick_slots", function()
      local t = base(); t[2].selected = true; return t
    end)
    g.st.weapon = {item_no = 261, slot = 0, durability = 10, durability_max = 50}
    g.fake:define_op("weapons.durability_set", function() return {} end)
    g.fake:hold(SQ); g:tick(2)
    eq(g.fake:boxes()[1].text, "Used Repair Powder!", "so Square repairs and does not ask to leave")
  end
end
