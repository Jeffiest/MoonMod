-- RS-33/34/35 Escape Powder and Repair Powder as active items, and the item flags that allow it.
-- Enhanced: Dungeon.cs:1073-1186 CheckActiveItems, 1188-1241 CheckDungeonLeaving / CheckEscapePowders; TownCharacter.cs:112-126.
-- Ops: items.definition_set (E15, flags applied at start and after each save load), items.quick_slots, items.remove,
-- player.get / player.state, weapons.durability_set, world.get, input.state (E.pad), dungeons.leave or world.transition.
--
-- Square pressed alone, in a dungeon, with the selected active slot (quick_slots entry with .selected, else the first slot that
-- holds the powder), and the player idle/walking/running (action_no 0, 1, 2 or 18; Dungeon.cs:1085) ...
--   Escape Powder (175): first press shows the prompt and opens a confirm window: Square is taken again from 500 ms after the first
--     press (spam guard) until 3000 ms after it (DunEscapeConfirmTimer). Square must be released between the two presses
--     (squareActive stays set while it is held).
--   Repair Powder (177): restores the equipped weapon to full durability if it is below the maximum (not used up otherwise).
-- Not ported: the "not facing a door" test (0x21D5676D / 0x21D56770), no op for it.
local ESCAPE, REVIVAL, REPAIR, AUTO_REPAIR = 175, 176, 177, 183
local IDLE_ACTIONS = {[0] = true, [1] = true, [2] = true, [18] = true}

-- TownCharacter.cs:112-126. Items 233/234 (map, crystal) sort 8; 241/243 (lamp, shell ring) become discardable.
E.item_definitions = {
  {id = ESCAPE, equippable = true, stackable = true, active_slot = true},   -- :117-118 (0x2027D808 = 0, 0x2027D7F8 = 2)
  {id = REVIVAL, stackable = true},                                         -- :119
  {id = REPAIR, equippable = true, stackable = true},                       -- :120
  {id = AUTO_REPAIR, stackable = true},                                     -- :121
  {id = 243, discardable = true},                                           -- :112 shell ring (0x2027DD50)
  {id = 241, discardable = true},                                           -- :113 magical lamp (0x2027DD28)
  {id = 233, sort = 8},                                                     -- :114 map (0x2027DC80)
  {id = 234, sort = 8},                                                     -- :115 magical crystal (0x2027DC94)
}

E.feature("item_flags", {"items.definition_set"}, function()
  local function apply() for _, d in ipairs(E.item_definitions) do E.call("items.definition_set", d) end end
  apply()
  E.on("game.save.loaded", apply)
end)

E.feature("active_powders", {"items.quick_slots", "input.state", "player.state"}, function()
  local square_active = false
  local confirm, spam_ok = false, false
  local used_active_escape = false

  local function slot_of(item)
    local q = E.call("items.quick_slots")
    if not q then return nil end
    local first
    for _, s in ipairs(q) do
      if s.selected then return (s.item_no == item and (s.count or 0) > 0) and s or nil end
      if not first and s.item_no == item and (s.count or 0) > 0 then first = s end
    end
    return first
  end

  local function use_one(item) E.call("items.remove", {id = item, count = 1}) end

  local function tick()
    if not E.floor.in_dungeon or not E.pad.walking() then return end
    if E.pad.mask() ~= E.pad.BTN.Square then square_active = false; return end   -- buttonInputs == Square (Dungeon.cs:1075)
    local st = E.call("player.state")
    if not (st and st.active and IDLE_ACTIONS[st.action_no]) then return end
    local esc, rep = slot_of(ESCAPE), slot_of(REPAIR)
    if esc then
      if not square_active then
        if not confirm then
          square_active = true
          local p = E.data.popups.escape_powder_leave_prompt
          E.popup(p.text, p.ms)
          confirm, spam_ok = true, false
          E.after(E.ms(500), function() spam_ok = true end)
          E.after(E.ms(3000), function() confirm = false end)
        elseif spam_ok then
          square_active = true
          used_active_escape = true
          use_one(ESCAPE)
          E.leave_dungeon()
        end
      end
    elseif rep then
      if not square_active then
        local pl = E.call("player.get")
        local w = pl and pl.weapon
        if w and w.durability and w.durability_max and w.durability < w.durability_max then
          E.call("weapons.durability_set", {id = w.item_no, durability = w.durability_max, character = pl.character, slot = w.slot})
          local p = E.data.popups.repair_powder_used
          E.popup(p.text, p.ms)
          use_one(REPAIR)
          square_active = true
        end
      end
    end
  end

  E.every(1, tick)
  E.on_floor(function(f, reason)
    if reason == "new_floor" then used_active_escape = false end     -- Dungeon.cs:293
  end)

  -- RS-35: the game's own Leave Dungeon (menu Escape Powder) also uses up one Escape Powder from the active slots when the
  -- bag holds none. Needs an event for a native Escape use: game.item_used {item_no = 175} (extended to native uses) or
  -- game.dungeon.left_by_escape. Enhanced: CheckDungeonLeaving, Dungeon.cs:1188-1241 (command 171).
  local function menu_escape()
    if used_active_escape then return end
    local q = E.call("items.quick_slots")
    local bag_has = false
    local o = E.call("items.owned")
    -- The bag count excludes the active slots.
    local active = 0
    for _, s in ipairs(q or {}) do if s.item_no == ESCAPE then active = active + (s.count or 0) end end
    for _, it in ipairs(o and o.items or {}) do if it.item_no == ESCAPE then bag_has = (it.count - active) > 0 end end
    if not bag_has and active > 0 then use_one(ESCAPE) end         -- first active slot first (0x21CDD8AE, B0, B2)
  end
  E.on("game.item_used", function(ev)
    if ev.item_no == ESCAPE and ev.native then menu_escape() end
  end)
  E.on("game.dungeon.left_by_escape", function() menu_escape() end)
end)
