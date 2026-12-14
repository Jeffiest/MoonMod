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
-- AREAS ARE MapNo. Enhanced's "area" is the byte 0x202A2518 = MapNo (0-3 the towns, 4 the factory, 14 Brownboo, 19 Queens
-- Sea, 23 Yellow Drops, 38 Dark Heaven, interiors 11/13/33/35/37, -1 credits). Chronicle's world.get().area_id is
-- cur_georama, the dungeon LAST ENTERED (0..6), so it is never used here. The MapNo is world.get().map_no, present only
-- in town/edit mode (CA:2836); E.town.on_map_change polls it (and takes map_no from game.world.location_changed when the
-- engine adds it to the payload). Review town_shops findings 12-15.
--
-- Engine shapes (merged engine, claude/engine-merged 167b5a7; plan/engine-docs/E18-E19.md): event game.party.town_menu_select
--   {character, previous, area}; party.town_menu_rule_set {allow, block_areas = MapNos, reset_on_map_change?}; party.town_ally_rules_set
--   one call with MapNo-keyed lists (skip_event_init_maps, event_blocks), no per-map re-sending. An engine whose rules take only the
--   per-map booleans is still driven (see apply_rules). Where the engine does not do something yet (the reset to Toan, the switch
--   while the menu is open) a Lua fallback works today and is a no-op once the engine does it.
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

E.town = E.town or {}

-- Map watching ------------------------------------------------------------------------------------------------------
-- E.town.map_no() is the MapNo last seen (nil outside a town or when unknown); E.town.on_map_change(fn(new, old)) runs fn
-- when it changes, including to and from nil (a dungeon). Polled once a quarter second; a world.get that fails is "no
-- information" and changes nothing. The poll starts with the first listener.
do
  local last, listeners, started = nil, {}, false
  local function update(m)
    if m == last then return end
    local old = last
    last = m
    for _, fn in ipairs(listeners) do
      local ok, err = pcall(fn, m, old)
      if not ok then E.log("error", "map change: " .. tostring(err)) end
    end
  end
  local function poll()
    local w = E.world()
    if type(w) == "table" then update(type(w.map_no) == "number" and w.map_no or nil) end
  end
  function E.town.map_no() return last end
  function E.town.poll_map() poll() end
  function E.town.on_map_change(fn)
    listeners[#listeners + 1] = fn
    if not started then
      started = true
      E.every(E.ms(250), poll)
      -- the engine may add map_no to the location event (review D); then the change is seen at once
      E.on("game.world.location_changed", function(ev)
        if type(ev.map_no) == "number" then update(ev.map_no) end
      end)
      E.on("game.scene.entered", function() poll() end)
      poll()
    end
  end
end

-- Listeners told which character walks ("toan" or an ally): called before the map reload that follows a switch, so a
-- text set for the reload (town_text, TQ-09) applies to it.
E.town.walker_listeners = E.town.walker_listeners or {}
function E.town.walker_changed(id)
  for _, fn in ipairs(E.town.walker_listeners) do
    local ok, err = pcall(fn, id)
    if not ok then E.log("error", "walker change: " .. tostring(err)) end
  end
end

-- RS-71 / TQ-01 -------------------------------------------------------------------------------------------------------
E.feature("town_allies", {"party.town_set_active", "party.town_menu_rule_set"}, function(E)
  local BLOCKED_MAPS = {4}        -- PNACH RS-71: the Allies menu always beeps in MapNo 4 (the factory)
  -- Menu cursor index 0..5 (RS-71's native value) in party order, for an engine event that sends the index.
  local CURSOR_IDS = {[0] = "toan", "xiao", "goro", "ruby", "ungaga", "osmond"}
  local RETRY_FRAMES = E.ms(250)
  local GIVE_UP_FRAMES = 60 * 20  -- the choice is dropped if the map never becomes walkable again

  local walker = "toan"           -- the character this mod last asked for
  local pending                   -- {id, until_frame}: a choice made in the menu, waiting for the walk state
  local retry
  local restoring, restoring_until

  local function blocked_here()
    local m = E.town.map_no()
    for _, b in ipairs(BLOCKED_MAPS) do if m == b then return true end end
    return false
  end

  local function set_walker(id)
    walker = id
    E.town.walker_changed(id)
  end

  -- town_set_active is refused while the menu is open (it needs ED_MODE_WALK, CA:2326-2328), so a choice made in the
  -- menu is kept and retried each quarter second until the player walks again (Enhanced reloads at once through
  -- EditInit, PNACH 0x1F7DB4). A refusal for a character who has not joined is final (that is the beep).
  local function try_pending()
    if not pending then return end
    local res, err = E.call("party.town_set_active", {id = pending.id})
    if res then
      pending = nil
    elseif err and tostring(err.message):find("not joined", 1, true) then
      pending = nil
      if walker ~= "toan" then set_walker("toan") end
    elseif E.frame >= pending.until_frame then
      E.log("warn", "town_allies: switch to " .. pending.id .. " dropped: " .. tostring(err and err.message))
      pending = nil
      if walker ~= "toan" then set_walker("toan") end
    end
    if not pending and retry then E.cancel(retry); retry = nil end
  end

  -- TownCharacter.cs:222-306 / PNACH 0x1F7DB4: the menu choice reloads the map as that character.
  E.on("game.party.town_menu_select", function(ev)
    local id = ev.character
    if type(id) == "number" then id = CURSOR_IDS[id] end
    if type(id) ~= "string" then return end
    if blocked_here() then return end
    if restoring then E.cancel(restoring); restoring = nil end
    -- RS-71 checks the party size, the engine checks max HP > 0 (finding 16): refuse an ally not in the party list too.
    if id ~= "toan" and E.has("party.list") then
      local list = E.call("party.list")
      if type(list) == "table" then
        local found = false
        for _, c in ipairs(list) do if c.id == id then found = true end end
        if not found then return end
      end
    end
    -- not recruited: town_set_active refuses and the engine's rule gives the beep (coMeSePlay)
    if id ~= walker then set_walker(id) end         -- before the reload so a text set for it applies (TQ-09)
    pending = {id = id, until_frame = E.frame + GIVE_UP_FRAMES}
    try_pending()
    if pending and not retry then retry = E.every(RETRY_FRAMES, try_pending) end
  end)

  -- TownCharacter.cs:859-912: Toan is restored when the map changes. g_town_character persists across map loads
  -- (CA:2332, 14333-14341), so the engine option reset_on_map_change does it before the load; until the engine has it,
  -- the first walking tick of the new map sets Toan (the model reloads visibly, which is the fallback's cost).
  local function restore_toan()
    if restoring and E.frame > restoring_until then E.cancel(restoring); restoring = nil; return end
    local cur = E.call("party.town_active")
    if type(cur) == "table" and cur.id == "toan" then
      if restoring then E.cancel(restoring); restoring = nil end
      return
    end
    if type(cur) == "table" and cur.id then
      local res = E.call("party.town_set_active", {id = "toan"})
      if res and restoring then E.cancel(restoring); restoring = nil end
    end
  end
  E.town.on_map_change(function(new, old)
    if pending then pending = nil end
    if walker ~= "toan" then set_walker("toan") end
    if new ~= nil and not restoring then
      restoring_until = E.frame + GIVE_UP_FRAMES
      restoring = E.every(RETRY_FRAMES, restore_toan)
      restore_toan()
    end
  end)

  E.call("party.town_menu_rule_set", {allow = true, block_areas = BLOCKED_MAPS})
  -- The engine option that resets to Toan on a map change, if this engine has it (the call is refused otherwise).
  E.call("party.town_menu_rule_set", {allow = true, block_areas = BLOCKED_MAPS, reset_on_map_change = true})
  E.town.restore_toan = restore_toan
end)

-- TQ-02 / RS-73 / RS-84 / TQ-09 / TQ-03 -------------------------------------------------------------------------------
E.feature("town_ally_rules", {"party.town_active", "party.town_ally_rules_set", "scripts.override"}, function(E)
  local EVENT_POINTS_OFF = {[11] = true, [13] = true, [33] = true, [35] = true, [37] = true, [14] = true}  -- TC:393-401 (MapNo)
  local FISHING_OFF = {[0] = true, [1] = true, [19] = true, [3] = true}                                    -- TC:1069-1096 (MapNo)
  local XIAO_FP_HEIGHT = 5.0                                                                               -- PNACH 0x16A094

  -- Native event program numbers (native.event.run `program_no`) to skip while an ally walks. UNKNOWN: they have to be
  -- read in game (log context.program_no while standing at each door/NPC), so every list is empty. verify in game.
  -- Each entry is {program_no =, map_no =, when = function() -> bool}: the program only counts in that MapNo (a bare
  -- program number would also block same-numbered programs in other maps, RS-73), and `when` is the C# condition (Yaya
  -- only while 0x21F10004 == 0, TownCharacter.cs:402-405; the mayor door only while 0x21F10014 == 1, :406-409). The
  -- callback gets only program_no (docs/api/world.md:264), so the MapNo is read from world.get in it.
  -- Where the MapNo is known: Jibubu = Muska Racka interior 1, Bunbuku = Matataki interior 2, Yaya = Queens interior 5,
  -- Basker = Queens interior 7 (PNACH 65-88 / RS-73; the interior MapNos are 11/13/33/35/37, not matched to those yet).
  local BLOCKS = {
    cutscene_skips = {},   -- RS-73: the two `jal`s at 0x17A24C / 0x17A27C (PNACH 143-147), skipped for allies
    jibubu_talk = {},      -- Muska Racka interior 1 (PNACH 65-88, nop 0x19DEA8)
    bunbuku_talk = {},     -- Matataki interior 2
    yaya_talk = {},        -- Queens interior 5 (only until the Yaya flag, TownCharacter.cs:402-405)
    basker_menu = {},      -- Queens interior 7 (item-menu event, nop 0x173008)
    joker_door = {},       -- TQ-02: Queens, Joker's house door (TownCharacter.cs:354-373)
    yellow_drops_bunny = {}, -- TQ-02: Yellow Drops trade-quest bunny (TownCharacter.cs:384-391)
    mayor_door = {},       -- TQ-02/RS-75: the mayor's door event while the options flag is on (TownCharacter.cs:406-409)
    submarine = {},        -- TQ-09: the Queens Sea submarine is disabled for allies (TownCharacter.cs:1086-1087)
  }
  E.town.event_blocks = BLOCKS

  local blocked = {}   -- [program_no] = list of entries
  local function rebuild()
    blocked = {}
    for _, list in pairs(BLOCKS) do
      for _, entry in ipairs(list) do
        local e = type(entry) == "table" and entry or {program_no = entry}   -- a bare number blocks it in every map
        if e.program_no then
          blocked[e.program_no] = blocked[e.program_no] or {}
          table.insert(blocked[e.program_no], e)
        end
      end
    end
  end
  rebuild()
  E.town.rebuild_blocks = rebuild

  local function ally_walking()
    local cur = E.call("party.town_active")
    return type(cur) == "table" and cur.id ~= nil and cur.id ~= "toan"
  end

  local function blocks_here(program_no)
    local entries = blocked[program_no]
    if not entries then return false end
    local w = E.call("world.get")
    local map_no = type(w) == "table" and w.map_no or nil
    for _, e in ipairs(entries) do
      if (e.map_no == nil or e.map_no == map_no) and (e.when == nil or e.when()) then return true end
    end
    return false
  end

  local ok, err = E.call("scripts.override", {id = "native.event.run"}, function(ctx)
    if blocked[ctx.program_no] and ally_walking() and blocks_here(ctx.program_no) then return {handled = true} end
    return {handled = false}
  end)
  if not ok then E.log("warn", "town_ally_rules: native.event.run override not installed: " .. tostring(err and err.message)) end

  -- E19 rules (apply only while a character other than Toan walks; MapNo-keyed, so one call covers every map):
  --   stairs = false              RS-73 ladders (PNACH 0x16C0A4 / 0x16C0B0)
  --   fade_events = false         RS-73 cutscenes (0x17A24C / 0x17A27C = the walk's queued FadeOutToEvent events)
  --   house_doors                 TQ-02 Georama houses open when complete or every part is collected
  --   fishing = false             TQ-09 in MapNo 0, 1, 3 and 19 (FISHING_OFF) only, so it is the one field sent per map; the engine tells
  --                               the mod through game.fishing.refused and town_text shows "Only {name1} is able to fish here."
  --   xiao_fp_height = 5.0        RS-84 (retail 14; the engine keeps it in the xiao_fp_height constant, which is its only path)
  --   skip_event_init_maps        RS-84 event points off at map init in 11, 13, 14, 33, 35, 37 (TC:393-401, EVENT_POINTS_OFF)
  --   event_blocks                RS-73 talk events nopped inside Jibubu's, Bunbuku's and Basker's houses (any program: the PNACH
  --                               nops the call itself). The interior names are inferred from the PNACH's interior ids 1, 2 and 7
  --                               ("i0<town>h0<id>", like the engine's i04h04): unverified, a wrong name blocks nothing. Yaya's
  --                               (only while a flag is off), the Joker door, the Yellow Drops bunny and the mayor door need a story
  --                               flag id or a program number that is not known yet (GAPS.md); they stay in E.town.event_blocks
  --                               for the native.event.run override above.
  local ENGINE_EVENT_BLOCKS = {
    {map = 3, interior = "i04h01"},      -- Jibubu (Muska Racka interior 1)
    {map = 1, interior = "i02h02"},      -- Bunbuku (Matataki interior 2)
    {map = 2, interior = "i03h07"},      -- Basker's item menu (Queens interior 7)
  }
  local function sorted_keys(set)
    local out = {}
    for k in pairs(set) do out[#out + 1] = k end
    table.sort(out)
    return out
  end
  local mode = nil     -- "map" (the one-call rules) or "legacy" (an engine whose E19 takes per-map booleans only)

  -- The rules replace each other (one set per mod), so the whole set is sent again on every map change: only `fishing` varies by MapNo.
  local function apply_rules(map_no)
    local known = type(map_no) == "number"
    local fishing = not (known and FISHING_OFF[map_no])
    if mode ~= "legacy" then
      local res, e = E.call("party.town_ally_rules_set", {
        stairs = false,
        fade_events = false,
        fishing = fishing,
        house_doors = "complete_or_parts",     -- incl. Enhanced's 5-part exceptions (Claude's house MapNo 0 h4, Cacao's 1 h1)
        xiao_fp_height = XIAO_FP_HEIGHT,
        skip_event_init_maps = sorted_keys(EVENT_POINTS_OFF),
        event_blocks = ENGINE_EVENT_BLOCKS,
      })
      if res then mode = "map"; return end
      if mode == "map" then E.log("warn", "town_ally_rules: rules not set: " .. tostring(e and e.message)); return end
      E.log("info", "town_ally_rules: this engine takes only the per-map rules (" .. tostring(e and e.message) .. ")")
      mode = "legacy"
    end
    if not known then return end
    local res, e = E.call("party.town_ally_rules_set", {
      stairs = false,
      event_points = not EVENT_POINTS_OFF[map_no],
      fishing = fishing,
      house_doors = "complete_or_parts",
      xiao_fp_height = XIAO_FP_HEIGHT,
    })
    if not res then E.log("warn", "town_ally_rules: rules not set: " .. tostring(e and e.message)) end
  end
  E.town.apply_ally_rules = apply_rules

  E.town.on_map_change(function(new) apply_rules(new) end)
  apply_rules(E.town.map_no())
end)
