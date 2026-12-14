-- Tests of features/town_*.lua: ally switching (TQ-01), ally rules (TQ-02/09, RS-73/84), texts (TQ-05/10/11), clock
-- (TQ-24), credits (TQ-25), Jibubu (RS-83).
return function(T)
  local eq, check = T.eq, T.check

  local OPS = {
    ["party.town_menu_rule_set"] = function(a) return {ok = true} end,
    ["party.town_ally_rules_set"] = function(a) return {ok = true} end,
    ["world.clock_areas_set"] = function(a) return {ok = true} end,
  }
  local function new(opts, before_load)
    opts = opts or {}
    opts.no_load = true
    local g = T.new_game(opts)
    local rec = {overrides = {}, rules = {}, menu_rules = {}, clock = {}}
    g.rec = rec
    g.fake:define_op("party.town_menu_rule_set", function(a) rec.menu_rules[#rec.menu_rules + 1] = a; return {ok = true} end)
    g.fake:define_op("party.town_ally_rules_set", function(a) rec.rules[#rec.rules + 1] = a; return {ok = true} end)
    g.fake:define_op("world.clock_areas_set", function(a) rec.clock[#rec.clock + 1] = a; return {ok = true} end)
    g.fake:define_op("scripts.override", function(a, fn) rec.overrides[a.id] = fn; return {ok = true} end)
    if before_load then before_load(g) end
    g.mod.on_load()
    return g
  end
  -- The rules are keyed on MapNo (world.get().map_no, present in town only); area_id is the last dungeon (0..6).
  local function area(g, m) g.fake.s.map_no = m; g.fake.s.area_id = 5 end     -- last dungeon 5, whatever the town
  local function moved(g, from, to)
    area(g, to)
    g:tick(15)                                  -- the map poll runs every quarter second
  end

  -- TQ-01 / RS-71 ---------------------------------------------------------------------------------------------------
  do
    local g = new()
    T.deep_eq(g.rec.menu_rules[1], {allow = true, block_areas = {4}}, "the menu rule: allowed, blocked in MapNo 4")
    T.deep_eq(g.rec.menu_rules[2], {allow = true, block_areas = {4}, reset_on_map_change = true}, "and the engine's reset-to-Toan option is asked for")
    area(g, 0)
    g:emit("game.party.town_menu_select", {character = "xiao"})
    eq(g.fake.s.town_active, "xiao", "choosing Xiao in the Allies menu walks as Xiao")
    g:emit("game.party.town_menu_select", {character = "toan"})
    eq(g.fake.s.town_active, "toan", "choosing Toan switches back")
    g.fake.s.chars.ruby.max_hp = 0
    g:emit("game.party.town_menu_select", {character = "ruby"})
    eq(g.fake.s.town_active, "toan", "an ally who has not joined is refused")
    area(g, 4); g:tick(15)
    g:emit("game.party.town_menu_select", {character = "goro"})
    eq(g.fake.s.town_active, "toan", "MapNo 4 (the factory) blocks the switch")
    check(#g.fake:error_logs() == 0, "no error")
  end

  do -- the dungeon last entered is not the map: last dungeon 4 must not block the towns (finding 12)
    local g = new()
    g.fake.s.map_no = 1; g.fake.s.area_id = 4
    g:tick(15)
    g:emit("game.party.town_menu_select", {character = "goro"})
    eq(g.fake.s.town_active, "goro", "area_id 4 (Moon Sea last entered) does not block a town")
  end

  do -- the menu is open: town_set_active is refused until walking again; the choice is retried (finding 13)
    local g = new()
    area(g, 0)
    local walking = false
    g.fake:define_op("party.town_set_active", function(a)
      if not walking then return nil, {code = "failed", message = "town character selection requires an active town scene"} end
      if g.fake.s.chars[a.id].max_hp <= 0 then return nil, {code = "failed", message = "the selected character has not joined the native party"} end
      g.fake.s.town_active = a.id; return {active = a.id}
    end)
    g:emit("game.party.town_menu_select", {character = "ruby"})
    g:tick(60)
    eq(g.fake.s.town_active, "toan", "refused while the menu is open")
    walking = true
    g:tick(20)
    eq(g.fake.s.town_active, "ruby", "applied on the first tick after the menu closes")
    local n = g.fake:call_count("party.town_set_active")
    g:tick(60)
    eq(g.fake:call_count("party.town_set_active"), n, "and the retry stops")
    check(#g.fake:error_logs() == 0, "no error")
  end

  do -- the engine may send the menu cursor index (RS-71's native value) instead of an id
    local g = new()
    area(g, 0)
    g:emit("game.party.town_menu_select", {character = 2})
    eq(g.fake.s.town_active, "goro", "cursor 2 = Goro")
  end

  do -- Toan restored when the MapNo changes (TownCharacter.cs:859-912); a town-to-town move leaves area_id unchanged
    local g = new()
    area(g, 0)
    g:emit("game.party.town_menu_select", {character = "goro"})
    eq(g.fake.s.town_active, "goro", "Goro walks")
    g:tick(30)
    eq(g.fake.s.town_active, "goro", "same map: stays")
    moved(g, 0, 1)
    eq(g.fake.s.town_active, "toan", "map change restores Toan")
    g:emit("game.party.town_menu_select", {character = "xiao"})
    g.fake.s.map_no = 33                       -- a house of the same town
    g:tick(15)
    eq(g.fake.s.town_active, "toan", "an interior counts as a map change")
  end

  do -- the restore retries until the new map is walkable (town_set_active refused while loading)
    local g = new()
    area(g, 0)
    g:emit("game.party.town_menu_select", {character = "goro"})
    local walking = false
    g.fake:define_op("party.town_set_active", function(a)
      if not walking then return nil, {code = "failed", message = "town character selection requires an active town scene"} end
      g.fake.s.town_active = a.id; return {active = a.id}
    end)
    g.fake.s.map_no = 2; g:tick(15)
    eq(g.fake.s.town_active, "goro", "not walkable yet")
    walking = true; g:tick(30)
    eq(g.fake.s.town_active, "toan", "Toan restored on the first walking tick")
  end

  do -- off on an engine without E18
    local g = T.new_game({no_load = true})
    g.mod.on_load()
    check(#g.fake:logs_matching("town_allies is off") == 1, "town_allies off when E18 is missing")
  end

  -- TQ-02 / RS-73 / RS-84 / TQ-09 / TQ-03 --------------------------------------------------------------------------
  do
    local g = new({}, function(g) area(g, 0) end)
    local r = g.rec.rules[#g.rec.rules]
    T.deep_eq(r, {stairs = false, fade_events = false, fishing = false, house_doors = "complete_or_parts", xiao_fp_height = 5.0,
                  skip_event_init_maps = {11, 13, 14, 33, 35, 37},
                  event_blocks = {{map = 3, interior = "i04h01"}, {map = 1, interior = "i02h02"}, {map = 2, interior = "i03h07"}}},
              "Norune (MapNo 0): no stairs, no walk events, fishing off, Xiao first-person height 5.0, event points off at init in 6 maps, talk-event blocks")
    eq(r.event_points, nil, "event_points is left at its default: the skip list does it per map")
    moved(g, 0, 14)
    r = g.rec.rules[#g.rec.rules]
    eq(r.fishing, true, "Brownboo: fishing allowed")
    for _, a in ipairs({0, 1, 19, 3}) do
      moved(g, 5, a)
      eq(g.rec.rules[#g.rec.rules].fishing, false, "MapNo " .. a .. ": fishing off")
    end
    moved(g, 0, 2)
    r = g.rec.rules[#g.rec.rules]
    eq(r.fishing, true, "Queens: fishing allowed")
    local n = #g.rec.rules
    g:tick(60)
    eq(#g.rec.rules, n, "rules are re-sent on a map change only")
  end

  do -- an engine whose E19 takes only the per-map booleans: the old per-map rules
    local g = T.new_game({no_load = true})
    local rules = {}
    g.fake:define_op("party.town_menu_rule_set", function(a) return {ok = true} end)
    g.fake:define_op("world.clock_areas_set", function(a) return {ok = true} end)
    g.fake:define_op("party.town_ally_rules_set", function(a)
      for k in pairs(a) do
        if k ~= "stairs" and k ~= "event_points" and k ~= "fishing" and k ~= "house_doors" and k ~= "xiao_fp_height" then
          return nil, {code = "invalid_argument", message = "party.town_ally_rules_set expects {stairs?, event_points?, fishing?, house_doors?, xiao_fp_height?}"}
        end
      end
      rules[#rules + 1] = a
      return {ok = true}
    end)
    g.fake:define_op("scripts.override", function(a, fn) return {ok = true} end)
    area(g, 0)
    g.mod.on_load()
    T.deep_eq(rules[#rules], {stairs = false, event_points = true, fishing = false, house_doors = "complete_or_parts", xiao_fp_height = 5.0},
              "old engine, Norune: the per-map booleans")
    moved(g, 0, 14)
    eq(rules[#rules].event_points, false, "old engine, Brownboo: event points off")
    eq(rules[#rules].fishing, true, "old engine, Brownboo: fishing allowed")
    for _, a in ipairs({11, 13, 33, 35, 37}) do
      moved(g, 0, a)
      eq(rules[#rules].event_points, false, "old engine, MapNo " .. a .. ": event points off")
    end
  end

  do -- event blocks: wired, empty by default, skip only for an ally, only in their map, only while the condition holds
    local g = new({}, function(g) area(g, 0) end)
    local fn = g.rec.overrides["native.event.run"]
    check(type(fn) == "function", "native.event.run override installed")
    eq(fn({program_no = 120}).handled, false, "unknown programs run (tables are empty: verify in game)")
    local flag = true
    g.E.town.event_blocks.jibubu_talk[1] = {program_no = 120, map_no = 33, when = function() return flag end}
    g.E.town.rebuild_blocks()
    g:emit("game.party.town_menu_select", {character = "xiao"})
    area(g, 33)
    eq(fn({program_no = 120}).handled, true, "an ally walking in MapNo 33: the listed program is skipped")
    eq(fn({program_no = 121}).handled, false, "other programs run")
    flag = false
    eq(fn({program_no = 120}).handled, false, "the C# condition no longer holds: runs")
    flag = true
    area(g, 35)
    eq(fn({program_no = 120}).handled, false, "the same program number in another map runs")
    area(g, 33)
    g.fake.s.town_active = "toan"
    eq(fn({program_no = 120}).handled, false, "Toan walking: the event runs")
  end

  do -- talk camera table kept for the engine
    local g = new()
    T.deep_eq(g.E.town.talk_camera[1], {2544, 9}, "Xiao talk camera Matataki 2544/9")
    T.deep_eq(g.E.town.talk_camera[38], {48, 7}, "Dark Heaven 48/7")
  end

  -- TQ-05 / 09 / 10 / 11 text ------------------------------------------------------------------------------------------
  do
    local g = new()
    eq(g.fake:call_count("text.set"), 51, "the real keys (data/text_keys.lua): intro, Fairy King, 49 finished lines are set at load")
    local c = g.E.town.text_counts
    eq(c.skipped, 0, "none skipped")
    eq(g.E.town.TEXT_KEYS, g.E.data.text_keys, "TEXT_KEYS is the generated key table")
  end
  do
    local g = new({}, function(g)
      local K = {fishing_disabled = {}, finished = {norune = {}, matataki = {}, queens = {}, muska = {}}}
      g.E.town.TEXT_KEYS = K
      K.intro = "gedit.e01.e01talk.1"
      K.fairy_king_renee = "gedit.e01.e01talk.2"
      K.fishing_disabled[0] = "gedit.e01.e01talk.3"
      K.finished.norune.macho = "gedit.e01.e01talk.4"
    end)
    check(g.fake:text("gedit.e01.e01talk.1"):find("An Enhanced journey!!", 1, true), "intro text set")
    check(g.fake:text("gedit.e01.e01talk.2"):find("call your allies everywhere", 1, true), "Fairy King text set")
    eq(g.fake:text("gedit.e01.e01talk.3"), nil, "the fishing text is not set while Toan walks (finding 22)")
    area(g, 0)
    g:emit("game.party.town_menu_select", {character = "xiao"})
    eq(g.fake:text("gedit.e01.e01talk.3"), "Only {name1} is able to fish here.", "an ally chosen: the fishing-disabled text for Norune is set")
    g:emit("game.party.town_menu_select", {character = "toan"})
    eq(g.fake:text("gedit.e01.e01talk.3"), nil, "Toan again: the text is cleared")
    g:emit("game.party.town_menu_select", {character = "goro"})
    moved(g, 0, 1)
    eq(g.fake:text("gedit.e01.e01talk.3"), nil, "a map change back to Toan clears it")
    check(g.fake:text("gedit.e01.e01talk.4"):find("Fighting is what a person lives for", 1, true), "Macho's finished line set")
    eq(g.E.town.text_counts.set, 3, "three set at load (the fishing text waits for an ally)")
  end

  -- TQ-24 -------------------------------------------------------------------------------------------------------------
  do
    local g = new()
    T.deep_eq(g.rec.clock[1], {areas = {23, 38, 40}, fixed_lighting = true, full_bgm = true},
              "clock runs in Yellow Drops, Dark Heaven and area 40, with the PNACH's fixed lighting and full-volume music (RS-78)")
  end

  do -- an E17 from before the fixed-lighting / full-BGM fields refuses them: the clock alone is still set
    local g = T.new_game({no_load = true})
    local sets = {}
    g.fake:define_op("world.clock_areas_set", function(a)
      for k in pairs(a) do if k ~= "areas" then return nil, {code = "invalid_argument", message = "world.clock_areas_set expects {areas = {MapNo values}}"} end end
      sets[#sets + 1] = a; return {ok = true}
    end)
    g.mod.on_load()
    T.deep_eq(sets, {{areas = {23, 38, 40}}}, "old E17: the clock areas without the lighting and music fields")
  end

  -- TQ-25 -------------------------------------------------------------------------------------------------------------
  do
    local g = new()
    eq(g.E.town.game_cleared(), false, "not cleared at first")
    g:tick(120)
    eq(g.E.town.game_cleared(), false, "an ordinary map does not clear")
    g:emit("game.world.location_changed", {area_id = 5, previous = {area_id = 4}})
    eq(g.E.town.game_cleared(), false, "area_id never means the credits")
    g:emit("game.world.location_changed", {area_id = 0, map_no = -1})
    eq(g.E.town.game_cleared(), false, "a map_no of -1 means nothing: the credits are read from world.get().game_cleared")
    g.fake.s.game_cleared = true
    g:tick(61)
    eq(g.E.town.game_cleared(), true, "world.get().game_cleared (the GameClearFlag the ending's save sets) sets the cleared flag within a second")
    eq(g.fake:slot_data("slot:1:7").flags.game_cleared, true, "and it is saved")
  end
  do -- an engine whose world.get has no game_cleared: never set; read at a scene entry too
    local g = new()
    g.fake.s.game_cleared = nil
    g:tick(200)
    eq(g.E.town.game_cleared(), false, "no field, no flag")
    g.fake.s.game_cleared = true
    g:emit("game.scene.entered", {scene_id = "town"})
    eq(g.E.town.game_cleared(), true, "a scene entry reads it at once")
  end
  do -- Demon Shaft lock with a known story value
    local g = new()
    g.E.town.credits_config(7, nil)
    g.fake:define_op("world.story_value_get", function(a) return {id = a.id, value = g.sv or 5} end)
    local sets = {}
    g.fake:define_op("world.story_value_set", function(a) sets[#sets + 1] = a; return {id = a.id, value = a.value} end)
    g:emit("game.world.location_changed", {area_id = 1, previous = {area_id = 0}})
    T.deep_eq(sets[#sets], {id = 7, value = 0}, "not cleared: the visit count is held at 0")
    g.sv = 0
    g.fake.s.game_cleared = true
    g:tick(61)
    T.deep_eq(sets[#sets], {id = 7, value = 1}, "credits: visit count raised to 1")
    local n = #sets
    g:emit("game.world.location_changed", {area_id = 1, previous = {area_id = 0}})
    eq(#sets, n, "cleared: no more locking")
  end

  -- RS-83 -------------------------------------------------------------------------------------------------------------
  do
    local g = new()
    local sets = {}
    g.fake:define_op("world.map_flag_set", function(a) sets[#sets + 1] = a; return {} end)
    area(g, 3); g:tick(15)
    eq(#sets, 0, "Jibubu flag unknown (nil): nothing written")
    g.E.town.credits_config(nil, {map_id = 3, flag_id = 9})
    area(g, 0); g:tick(15)
    area(g, 3); g:tick(15)
    T.deep_eq(sets[1], {map_id = 3, flag_id = 9, value = true}, "with a flag id, entering MapNo 3 (Muska Racka) sets it")
    local n = #sets
    g.fake.s.area_id = 3; area(g, 1); g.fake.s.area_id = 3; g:tick(15)
    eq(#sets, n, "area_id 3 (last dungeon Sun & Moon) alone does nothing")
  end
end
