-- Town allies: switching (TQ-01, RS-70, RS-71) and the rules that apply while an ally walks (TQ-02, RS-73, RS-84,
-- TQ-03, TQ-09, TQ-27 note). Two features: town_allies (engine ops E18 + party.town_set_active) and town_ally_rules
-- (E19 + native.event.run override).
--
-- Enhanced: TownCharacter.cs:222-306 (Allies menu in town: the highlighted ally decides the model file; leaving the
--   menu without choosing writes the old one back) and PNACH 0x1F7DB4 (RS-71): the menu's confirm calls EditInit
--   (reload the map as that character) when the party holds that ally, else coMeSePlay (the error beep); in area 4
--   (half 0x2A2518 == 4) it is always the beep. Here the engine's menu hook (E18) fires game.party.town_menu_select and
--   the mod answers with party.town_set_active, which itself refuses an ally that has not joined (max HP <= 0).
-- Enhanced: TownCharacter.cs:859-912 (when a new area begins, the model path is forced back to Toan's chara/c01d.chr
--   and event points are re-enabled). Here: the walker goes back to Toan when the area id changes.
-- Enhanced: TownCharacter.cs:312-420 (TQ-02) and Dialogues.cs:1696-1774 (TQ-09): restrictions while an ally walks:
--   no stairs, two cutscenes skipped, Georama houses open only when complete or when every part is collected, event
--   points off in areas 11, 13, 33, 35, 37, 14 (TownCharacter.cs:393-401), fishing off in areas 0, 1, 19, 3
--   (TownCharacter.cs:1069-1096, Only Toan is able to fish here), Xiao first-person height 5.0 (PNACH 0x16A094).
--
-- Engine: party.town_menu_rule_set + event game.party.town_menu_select (E18), party.town_set_active, party.town_active,
-- party.town_ally_rules_set (E19), world.get (area id), scripts.override native.event.run.

E.town = E.town or {}

-- Xiao's talk camera per area (TownCharacter.cs:454-501: ushort at 0x202A2A6C, byte at 0x202A2A6E, written while Xiao
-- walks). render.town_camera_set is an overhead walking camera ({height, back}); it cannot express these two fields,
-- so they are kept here for the engine op that takes them (report: E19 needs `xiao_talk_camera = {[area] = {a, b}}`).
E.town.talk_camera = {
  [0]  = {0, 9},      -- Norune
  [1]  = {2544, 9},   -- Matataki
  [2]  = {2306, 9},   -- Queens
  [3]  = {2306, 9},   -- Muska Racka
  [14] = {6, 0},      -- Brownboo
  [23] = {55, 6},     -- Yellow Drops
  [38] = {48, 7},     -- Dark Heaven Castle
  [42] = {72, 6},     -- Muska Racka (outside)
}

-- RS-71 / TQ-01 -------------------------------------------------------------------------------------------------------
E.feature("town_allies", {"party.town_set_active", "party.town_menu_rule_set"}, function(E)
  local BLOCKED_AREAS = {4}       -- PNACH RS-71: the Allies menu always beeps in area 4

  local function area()
    local w = E.call("world.get")
    return type(w) == "table" and w.area_id or nil
  end

  -- TownCharacter.cs:222-306 / PNACH 0x1F7DB4: the menu choice reloads the map as that character.
  E.on("game.party.town_menu_select", function(ev)
    local id = ev.character
    if type(id) ~= "string" then return end
    local a = area()
    for _, blocked in ipairs(BLOCKED_AREAS) do if a == blocked then return end end
    -- not recruited: town_set_active refuses and the engine's rule gives the beep (coMeSePlay)
    E.call("party.town_set_active", {id = id})
  end)

  -- TownCharacter.cs:859-912: Toan is restored when the area changes.
  local function restore_toan()
    local cur = E.call("party.town_active")
    if type(cur) == "table" and cur.id and cur.id ~= "toan" then
      E.call("party.town_set_active", {id = "toan"})
    end
  end
  E.on("game.world.location_changed", function(ev)
    local prev = ev.previous
    if type(prev) == "table" and prev.area_id ~= nil and ev.area_id ~= prev.area_id then restore_toan() end
  end)

  E.call("party.town_menu_rule_set", {allow = true, block_areas = BLOCKED_AREAS})
  E.town.restore_toan = restore_toan
end)

-- TQ-02 / RS-73 / RS-84 / TQ-09 / TQ-03 -------------------------------------------------------------------------------
E.feature("town_ally_rules", {"party.town_active", "party.town_ally_rules_set", "scripts.override"}, function(E)
  local EVENT_POINTS_OFF = {[11] = true, [13] = true, [33] = true, [35] = true, [37] = true, [14] = true}  -- TC:393-401
  local FISHING_OFF = {[0] = true, [1] = true, [19] = true, [3] = true}                                    -- TC:1069-1096
  local XIAO_FP_HEIGHT = 5.0                                                                               -- PNACH 0x16A094

  -- Native event program numbers (native.event.run `program_no`) to skip while an ally walks. UNKNOWN: they have to be
  -- read in game (log context.program_no while standing at each door/NPC), so every list is empty. verify in game.
  -- The hook is installed anyway, so filling a list is all that is left to do.
  local BLOCKS = {
    cutscene_skips = {},   -- RS-73: the two `jal`s at 0x17A24C / 0x17A27C (PNACH 143-147), skipped for allies
    jibubu_talk = {},      -- Muska Racka interior 1 (PNACH 65-88, nop 0x19DEA8)
    bunbuku_talk = {},     -- Matataki interior 2
    yaya_talk = {},        -- Queens interior 5 (only until the Yaya flag, TownCharacter.cs:402-405)
    basker_menu = {},      -- Queens interior 7 (item-menu event, nop 0x173008)
    joker_door = {},       -- TQ-02: Queens, Joker's house door (TownCharacter.cs:354-373)
    yellow_drops_bunny = {}, -- TQ-02: Yellow Drops trade-quest bunny (TownCharacter.cs:384-391)
    mayor_door = {},       -- TQ-02/RS-75: the mayor's door event while the options flag is on (TownCharacter.cs:406-409)
  }
  E.town.event_blocks = BLOCKS

  local blocked = {}
  local function rebuild()
    blocked = {}
    for _, list in pairs(BLOCKS) do for _, no in ipairs(list) do blocked[no] = true end end
  end
  rebuild()
  E.town.rebuild_blocks = rebuild

  local function ally_walking()
    local cur = E.call("party.town_active")
    return type(cur) == "table" and cur.id ~= nil and cur.id ~= "toan"
  end

  local ok, err = E.call("scripts.override", {id = "native.event.run"}, function(ctx)
    if blocked[ctx.program_no] and ally_walking() then return {handled = true} end
    return {handled = false}
  end)
  if not ok then E.log("warn", "town_ally_rules: native.event.run override not installed: " .. tostring(err and err.message)) end

  -- E19 rules depend on the area (event points and fishing are only gated in some), so they are set per area.
  local function apply_rules(area)
    if type(area) ~= "number" then return end
    local res, e = E.call("party.town_ally_rules_set", {
      stairs = false,
      event_points = not EVENT_POINTS_OFF[area],
      fishing = not FISHING_OFF[area],
      house_doors = "complete_or_parts",
      xiao_fp_height = XIAO_FP_HEIGHT,
    })
    if not res then E.log("warn", "town_ally_rules: rules not set: " .. tostring(e and e.message)) end
  end
  E.town.apply_ally_rules = apply_rules

  E.on("game.world.location_changed", function(ev) apply_rules(ev.area_id) end)
  E.on("game.scene.entered", function()
    local w = E.call("world.get")
    if type(w) == "table" then apply_rules(w.area_id) end
  end)
  local w = E.call("world.get")
  if type(w) == "table" then apply_rules(w.area_id) end
end)
