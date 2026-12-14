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
  local function area(g, a) g.fake.s.area_id = a end
  local function moved(g, from, to)
    area(g, to)
    g:emit("game.world.location_changed", {area_id = to, previous = {area_id = from}})
  end

  -- TQ-01 / RS-71 ---------------------------------------------------------------------------------------------------
  do
    local g = new()
    T.deep_eq(g.rec.menu_rules[1], {allow = true, block_areas = {4}}, "the menu rule: allowed, blocked in area 4")
    area(g, 0)
    g:emit("game.party.town_menu_select", {character = "xiao"})
    eq(g.fake.s.town_active, "xiao", "choosing Xiao in the Allies menu walks as Xiao")
    g:emit("game.party.town_menu_select", {character = "toan"})
    eq(g.fake.s.town_active, "toan", "choosing Toan switches back")
    g.fake.s.chars.ruby.max_hp = 0
    g:emit("game.party.town_menu_select", {character = "ruby"})
    eq(g.fake.s.town_active, "toan", "an ally who has not joined is refused")
    area(g, 4)
    g:emit("game.party.town_menu_select", {character = "goro"})
    eq(g.fake.s.town_active, "toan", "area 4 blocks the switch")
    check(#g.fake:error_logs() == 0, "no error")
  end

  do -- Toan restored when the area changes
    local g = new()
    area(g, 0)
    g:emit("game.party.town_menu_select", {character = "goro"})
    eq(g.fake.s.town_active, "goro", "Goro walks")
    g:emit("game.world.location_changed", {area_id = 0, previous = {area_id = 0}})
    eq(g.fake.s.town_active, "goro", "same area: stays")
    moved(g, 0, 1)
    eq(g.fake.s.town_active, "toan", "area change restores Toan (TownCharacter.cs:859-912)")
    g:emit("game.world.location_changed", {area_id = 2})
    eq(g.fake.s.town_active, "toan", "an event with no previous snapshot does nothing")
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
    T.deep_eq(r, {stairs = false, event_points = true, fishing = false, house_doors = "complete_or_parts", xiao_fp_height = 5.0},
              "Norune: no stairs, fishing off, Xiao first-person height 5.0, event points on")
    moved(g, 0, 14)
    r = g.rec.rules[#g.rec.rules]
    eq(r.event_points, false, "Brownboo (14): event points off")
    eq(r.fishing, true, "Brownboo: fishing allowed")
    for _, a in ipairs({11, 13, 33, 35, 37}) do
      moved(g, 0, a)
      eq(g.rec.rules[#g.rec.rules].event_points, false, "area " .. a .. ": event points off")
    end
    for _, a in ipairs({0, 1, 19, 3}) do
      moved(g, 5, a)
      eq(g.rec.rules[#g.rec.rules].fishing, false, "area " .. a .. ": fishing off")
    end
    moved(g, 0, 2)
    r = g.rec.rules[#g.rec.rules]
    check(r.fishing and r.event_points, "Queens: both allowed")
    eq(T.Fake ~= nil, true, "fake present")
  end

  do -- event blocks: wired, empty by default, skip only for an ally
    local g = new({}, function(g) area(g, 0) end)
    local fn = g.rec.overrides["native.event.run"]
    check(type(fn) == "function", "native.event.run override installed")
    eq(fn({program_no = 120}).handled, false, "unknown programs run (tables are empty: verify in game)")
    g.E.town.event_blocks.jibubu_talk[1] = 120
    g.E.town.rebuild_blocks()
    eq(fn({program_no = 120}).handled, false, "Toan walking: the event runs")
    g:emit("game.party.town_menu_select", {character = "xiao"})
    eq(fn({program_no = 120}).handled, true, "an ally walking: the listed program is skipped")
    eq(fn({program_no = 121}).handled, false, "other programs run")
  end

  do -- talk camera table kept for the engine
    local g = new()
    T.deep_eq(g.E.town.talk_camera[1], {2544, 9}, "Xiao talk camera Matataki 2544/9")
    T.deep_eq(g.E.town.talk_camera[38], {48, 7}, "Dark Heaven 48/7")
  end

  -- TQ-05 / 09 / 10 / 11 text ------------------------------------------------------------------------------------------
  do
    local g = new()
    eq(g.fake:call_count("text.set"), 0, "with no message keys known nothing is set")
    local c = g.E.town.text_counts
    check(c.skipped > 40, "all lines are skipped and counted (" .. tostring(c.skipped) .. ")")
  end
  do
    local g = new({}, function(g)
      local K = g.E.town.TEXT_KEYS
      K.intro = "gedit.e01.e01talk.1"
      K.fairy_king_renee = "gedit.e01.e01talk.2"
      K.fishing_disabled[0] = "gedit.e01.e01talk.3"
      K.finished.norune.macho = "gedit.e01.e01talk.4"
    end)
    check(g.fake:text("gedit.e01.e01talk.1"):find("An Enhanced journey!!", 1, true), "intro text set")
    check(g.fake:text("gedit.e01.e01talk.2"):find("call your allies everywhere", 1, true), "Fairy King text set")
    eq(g.fake:text("gedit.e01.e01talk.3"), "Only {name1} is able to fish here.", "fishing-disabled text for Norune")
    check(g.fake:text("gedit.e01.e01talk.4"):find("Fighting is what a person lives for", 1, true), "Macho's finished line set")
    eq(g.E.town.text_counts.set, 4, "four set")
  end

  -- TQ-24 -------------------------------------------------------------------------------------------------------------
  do
    local g = new()
    T.deep_eq(g.rec.clock[1], {areas = {23, 38, 40}}, "clock runs in Yellow Drops, Dark Heaven and area 40")
  end

  -- TQ-25 -------------------------------------------------------------------------------------------------------------
  do
    local g = new()
    eq(g.E.town.game_cleared(), false, "not cleared at first")
    g:emit("game.world.location_changed", {area_id = 5, previous = {area_id = 4}})
    eq(g.E.town.game_cleared(), false, "ordinary area change does not clear")
    g:emit("game.world.location_changed", {area_id = -1, previous = {area_id = 51}})
    eq(g.E.town.game_cleared(), true, "the credits (area -1) set the cleared flag")
    eq(g.fake:slot_data("slot:1:7").flags.game_cleared, true, "and it is saved")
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
    g:emit("game.world.location_changed", {area_id = -1, previous = {area_id = 51}})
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
    g:emit("game.world.location_changed", {area_id = 3, previous = {area_id = 0}})
    eq(#sets, 0, "Jibubu flag unknown (nil): nothing written")
    g.E.town.credits_config(nil, {map_id = 3, flag_id = 9})
    g:emit("game.world.location_changed", {area_id = 3, previous = {area_id = 0}})
    T.deep_eq(sets[1], {map_id = 3, flag_id = 9, value = true}, "with a flag id, entering Muska Racka sets it")
  end
end
