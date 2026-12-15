-- RS-33/34/35 Escape Powder and Repair Powder as active items, and the item flags that allow it.
-- Enhanced: Dungeon.cs:1073-1186 CheckActiveItems, 1188-1241 CheckDungeonLeaving / CheckEscapePowders; TownCharacter.cs:112-126.
-- Ops: items.definition_set (E15, flags applied at start and after each save load), items.quick_slots (needs .selected), items.remove
-- (from the selected quick slot), player.get / player.state (.motion), weapons.durability_set, world.get, E.pad, dungeons.leave (required).
--
-- Square pressed alone, in a dungeon, with the powder in the SELECTED active slot (quick_slots entry with .selected; no fallback to
-- another slot), and the player idle/walking/running (motion 0, 1, 2 or 18; Dungeon.cs:1085) ...
--   Escape Powder (175): first press shows the prompt and opens a confirm window: Square is taken again from 500 ms after the first
--     press (spam guard) until 3000 ms after it (DunEscapeConfirmTimer). Square must be released between the two presses
--     (squareActive stays set while it is held). The powder is used up only after the leave was accepted.
--   Repair Powder (177): restores the equipped weapon to full durability if it is below the maximum (not used up otherwise).
-- Not ported: the "not facing a door" test (0x21D5676D / 0x21D56770), no op for it.
-- The menu Escape Powder (RS-35, CheckDungeonLeaving) is not handled here: see plan/GAPS.md.
local ESCAPE, REVIVAL, REPAIR, AUTO_REPAIR = 175, 176, 177, 183
local IDLE_MOTIONS = {[0] = true, [1] = true, [2] = true, [18] = true}   -- player.state().motion (btactstatus main_motion)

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
  if E.on_state_loaded then E.on_state_loaded(apply) else E.on("game.save.loaded", apply) end
end)

E.feature("active_powders", {"items.quick_slots", "player.state"}, function()
  local square_active = false
  local confirm, spam_ok = false, false

  -- The selected active slot, if it holds this powder.
  local function slot_of(item)
    local q = E.call("items.quick_slots")
    if not q then return nil end
    for _, s in ipairs(q) do
      if s.selected then return (s.item_no == item and (s.count or 0) > 0) and s or nil end
    end
    return nil
  end

  -- One powder from the selected quick slot (Dungeon.cs:1106-1112, 1161-1168); a plain remove if the engine cannot address the slot.
  local function use_one(item, slot)
    if E.call("items.remove", {id = item, count = 1, quick_slot = slot.slot}) then return end
    E.call("items.remove", {id = item, count = 1})
  end

  local function tick()
    if not E.floor.in_dungeon then return end
    if not E.pad.down("Square") then square_active = false; return end             -- one read first
    if not E.pad.walking() then return end
    if E.pad.mask() ~= E.pad.BTN.Square then square_active = false; return end      -- buttonInputs == Square (Dungeon.cs:1075)
    local st = E.call("player.state")
    if not (st and st.active and IDLE_MOTIONS[st.motion]) then return end
    local esc, rep = E.has("dungeons.leave") and slot_of(ESCAPE), slot_of(REPAIR)   -- no leave op: no prompt that does nothing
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
          if E.leave_dungeon() then use_one(ESCAPE, esc) end                         -- the powder goes only when the leave worked
        end
      end
    elseif rep then
      if not square_active then
        local pl = E.call("player.get")
        local w = pl and pl.weapon
        if w and w.durability and w.durability_max and w.durability < w.durability_max then
          -- the powder is spent only when the repair worked
          if not E.call("weapons.durability_set", {id = w.item_no, durability = w.durability_max, character = pl.character, slot = w.slot}) then return end
          local p = E.data.popups.repair_powder_used
          E.popup(p.text, p.ms)
          use_one(REPAIR, rep)
          square_active = true
        end
      end
    end
  end

  E.every(1, tick)
end)
