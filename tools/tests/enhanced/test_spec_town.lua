-- Conformance tests for town features, written from the ORIGINAL C# only (DarkCloud-Enhanced "Dark Cloud Improved
-- Version/": Dialogues.cs, TownCharacter.cs, DailyShopItem.cs, Shop.cs, Items.cs, Resources/PNACH/A5C05C78.pnach).
-- Every label names the C# file:line it checks.
--
-- Expected ally lines come from E.data.ally_dialogue, which was cross-checked against Dialogues.cs for 13 strings
-- (2257, 2271, 2283, 2300, 2420, 2580, 2915, 3045, 3127, 3128, 3129, 2870, 2880: all identical after notation
-- conversion); two are also written out literally below.
--
-- Interface assumed (not from the C#):
--   E20  game.npc.talk {area, npc, talker}; reply = text of the last characters.talk_override {area, npc, text};
--        characters.talk_option_add {area, label}. npc = character id, or NPC byte id in areas 14 and 23.
--   E18  game.party.town_menu_select {character}; party.town_menu_rule_set; the walking character is party.town_active.
--   E19  party.town_ally_rules_set {stairs, event_points, fishing, house_doors, xiao_fp_height}, re-sent per area.
--   E17  world.clock_areas_set {areas}.   Area changes: game.world.location_changed {area_id, previous = {area_id}}.
--   Shops: shop numbers from E.shops.numbers.<gaffer|wiseowl|jack|joker|brooke|ledan|fairyking>; the daily check runs on
--   game.tick (at least once a second); randomness through E.rng.next (C# Random.Next semantics).
--   Mayor unlock state for the Crystal Eyeball: port flag mayor_phase (0x21CE4464).
return function(T)
  local check, eq, deq = T.check, T.eq, T.deep_eq
  local ITEMS = {}
  for n = 0, 400 do ITEMS[n] = "Item " .. n end

  local function new(o)
    o = o or {}
    local g = T.new_game({no_load = true, items = ITEMS, party_size = o.party_size, day = o.day,
                          supports = {"game.npc.talk", "game.npc.option", "game.fish.caught", "game.party.town_menu_select", "game.save.loaded", "game.save.written"}})
    local f = g.fake
    g.over, g.options, g.rules, g.menu_rules, g.clock = {}, {}, {}, {}, {}
    f:engine_ops({"characters.talk_override", "characters.talk_option_add", "party.town_menu_rule_set", "party.town_ally_rules_set",
                  "world.clock_areas_set", "scripts.override", "items.storage"}, {
      ["characters.talk_override"] = function(a) g.over[#g.over + 1] = a end,
      ["characters.talk_option_add"] = function(a) g.options[#g.options + 1] = a end,
      ["party.town_menu_rule_set"] = function(a) g.menu_rules[#g.menu_rules + 1] = a end,
      ["party.town_ally_rules_set"] = function(a) g.rules[#g.rules + 1] = a end,
      ["world.clock_areas_set"] = function(a) g.clock[#g.clock + 1] = a end,
    })
    f:define_op("dungeons.list", function() local t = {}; for i = 0, 6 do t[#t + 1] = {native_id = i, deepest_floor_reached = i < 4 and 3 or -1} end; return t end)
    if o.before then o.before(g) end
    g.mod.on_load()
    g.E = g.mod.E
    g.area = nil
    function g.go(_, area)
      local prev = g.area
      -- Enhanced's "area" is MapNo: world.get().map_no (town mode); area_id is the dungeon last entered (review finding 12)
      f.s.map_no = area; f.s.area_id = 5
      g.area = area
      if prev ~= nil and prev ~= area then g:tick(15) end                -- the map poll runs every quarter second
    end
    function g.talk(_, area, npc, talker)
      g:go(area)
      g:emit("game.npc.talk", {area = area, npc = npc, talker = talker or "toan"})
    end
    function g.last(_) return g.over[#g.over] and g.over[#g.over].text end
    return g
  end
  local function no_errors(g, what)
    local e = g.fake:error_logs()
    eq(#e, 0, what .. ": no error logged" .. (e[1] and (" (" .. e[1].message .. ")") or ""))
  end

  -- ======================================================================================================================
  -- TQ-04 ally dialogue
  -- ======================================================================================================================
  do
    local g = new()
    local A = g.E.data.ally_dialogue
    local MACHO_X1 = "El Gato, how are you doing little buddy?\nNeed any food or water?"                         -- Dialogues.cs:2257
    local MACHO_X2 = "I see you following {name1} everywhere,\nI bet you taught him everything he knows!{page}Next time I go training in the Cave, I\ngotta bring you with me to watch my back!"  -- Dialogues.cs:2271
    g:talk(0, 12592, "xiao"); eq(g:last(), MACHO_X1, "Xiao -> Macho: first line (Dialogues.cs:2257, 523-569)")
    eq(g.over[#g.over].npc, 12592, "override is for the NPC talked to")
    g:talk(0, 13104, "xiao"); eq(g:last(), A[0].lines.xiao.first[2], "Gina's alternation is her own: first line (customDialoguesCheck[i] per NPC, Dialogues.cs:526, 1904-1913)")
    g:talk(0, 12592, "xiao"); eq(g:last(), MACHO_X2, "Xiao -> Macho again: second line (Dialogues.cs:2271, 1904-1913)")
    g:talk(0, 12592, "xiao"); eq(g:last(), MACHO_X1, "third talk: first again")
    g:talk(0, 12592, "xiao")                              -- next would be second
    g:talk(0, 12592, "goro"); eq(g:last(), A[0].lines.goro.first[0], "Goro: his own first line (Dialogues.cs:2288)")
    g:talk(0, 12592, "xiao"); eq(g:last(), MACHO_X1, "switching ally back resets that ally's alternation (Dialogues.cs:497-503)")
    g:talk(0, 12592, "xiao")                              -- second
    g:talk(1, 12594, "xiao"); eq(g:last(), A[1].lines.xiao.first[0], "Matataki Ro: first line (Dialogues.cs:2417)")
    g:talk(0, 12592, "xiao"); eq(g:last(), MACHO_X1, "area change resets the alternation (Dialogues.cs:217-229)")
    local n = #g.over
    g:talk(0, 12592, "toan"); eq(#g.over, n, "Toan gets no ally line in Norune (TownCharacter.cs:313, 428: ally only)")
    g:talk(2, 14132, "xiao"); eq(#g.over, n, "the llama 14132 gets no custom line (Dialogues.cs:1121-1124, TownCharacter.cs:430)")
    g:talk(2, 14644, "ruby"); eq(g:last(), A[2].lines.ruby.first[12], "Queens Jack (index 12) for Ruby (Dialogues.cs:119)")
    g:talk(3, 13876, "ungaga"); eq(g:last(), A[3].lines.ungaga.first[0], "Muska Jibubu (index 0) for Ungaga (Dialogues.cs:120)")
    g:talk(14, 7, "ruby"); eq(g:last(), A[14].lines.ruby.first[7], "Brownboo is indexed by NPC byte id: 7 (Dialogues.cs:985-990)")
    g:talk(14, 7, "ruby"); eq(g:last(), A[14].lines.ruby.second[7], "Brownboo byte 7 second line")
    g:talk(14, 12, "ruby"); eq(g:last(), A[14].lines.ruby.first[12], "Brownboo byte 12 (Dialogues.cs:123)")
    g:talk(23, 5, "osmond"); eq(g:last(), A[23].lines.osmond.first[5], "Yellow Drops byte id 5 (Dialogues.cs:1004-1017)")
    g:talk(23, 12, "osmond"); eq(g:last(), A[23].lines.osmond.first[12], "Yellow Drops byte id 12 (Dialogues.cs:122)")
    g:talk(42, 12337, "ungaga"); eq(g:last(), A[42].lines.ungaga.first[0], "area 42 NPC 12337 = index 0 (Dialogues.cs:121, 1100-1118)")
    g:talk(42, 13111, "ungaga"); eq(g:last(), A[42].lines.ungaga.first[1], "area 42 NPC 13111 = index 1")
    g:talk(38, 4242, "goro"); eq(g:last(), A[38].lines.goro.first, "Dark Heaven: single speaker, first (Dialogues.cs:1088-1099, 3129)")
    g:talk(38, 77, "goro"); eq(g:last(), A[38].lines.goro.second, "Dark Heaven: second line whatever the NPC (index 0 always)")
    g:talk(38, 4242, "goro"); eq(g:last(), A[38].lines.goro.first, "Dark Heaven: alternates back")
    no_errors(g, "ally dialogue")
  end
  do -- the area-38 slip (Dialogues.cs:262-266 writes customDialogues[0] of the previous area's array) is NOT copied
    local g = new()
    local A = g.E.data.ally_dialogue
    g:talk(0, 13104, "xiao")
    g:talk(38, 1, "xiao")
    eq(g:last(), A[38].lines.xiao.first, "Dark Heaven line for Xiao (Dialogues.cs:3127)")
    g:talk(0, 12592, "xiao")
    eq(g:last(), "El Gato, how are you doing little buddy?\nNeed any food or water?", "back in Norune Macho's line is intact (decision D4: slip fixed)")
    g:talk(0, 12592, "xiao")
    eq(g:last(), A[0].lines.xiao.second[0], "and his second line too")
  end
  do -- Brownboo quest NPCs answer allies with their quest text, not ally lines
    local g = new()
    g:talk(14, 9, "xiao")
    check((g:last() or ""):find("Hey there, wanderer! Would you like", 1, true) == 1, "Pickle (byte 9) talks quest text to an ally (Dialogues.cs:877-884)")
    g:talk(14, 5, "goro")
    check((g:last() or ""):find("Do you like fishing?", 1, true) == 1, "Mint (byte 5) talks quest text to an ally (Dialogues.cs:918-923)")
  end

  -- ======================================================================================================================
  -- TQ-06 sidequest option
  -- ======================================================================================================================
  do
    local g = new()
    local by = {}
    for _, o in ipairs(g.options) do by[o.area] = o.label end
    for _, a in ipairs({0, 1, 2, 3, 23}) do eq(by[a], "Do you have any sidequests?", "sidequest option in area " .. a .. " (Dialogues.cs:1417, 1449, 1475, 1501, 1529)") end
    for _, a in ipairs({14, 38, 42}) do eq(by[a], nil, "no sidequest option in area " .. a .. " (TownCharacter.cs:662-790: towns 0-3 and 23 only)") end
    local O = g.E.data.talk_options
    eq(O.norune.storage_hag.text, "   Can I check in some items?\n  Hello.\n  How should I rebuild Norune?\n  It's finished!", "storage-keeper menu has no sidequest line (Dialogues.cs:1425)")
    eq(O.queens.outside.text, "Hi.\n  Any requests for rebuilding Queens?\n  It's finished!\n  Do you have any sidequests?", "Queens menu (Dialogues.cs:1475)")
    eq(O.muska.storage_other.text, "Hi.\n  Any requests for building Muska Racka?\n  It's finished!\n  Do you have any sidequests?", "Muska inside, non-Enga (Dialogues.cs:1516)")
    eq(O.yellow_drops.storage.text, "Can I check in some items?\n  Hello.\n  Do you have any sidequests?", "Yellow Drops storage (Dialogues.cs:1536)")
  end

  -- ======================================================================================================================
  -- TQ-01 / TQ-02 / TQ-09 allies in town
  -- ======================================================================================================================
  do
    local g = new({party_size = 3})
    deq(g.menu_rules[1], {allow = true, block_areas = {4}}, "Allies menu: allowed, MapNo 4 (factory) beeps (PNACH A5C05C78.pnach:42-43)")
    g:go(0)
    g:emit("game.party.town_menu_select", {character = "goro"})
    eq(g.fake.s.town_active, "goro", "Goro (index 2) with 3 recruited walks (PNACH :14-18 ally amount > 2)")
    g:emit("game.party.town_menu_select", {character = "ruby"})
    eq(g.fake.s.town_active, "goro", "Ruby (index 3) not recruited with 3 allies: refused (PNACH :20-24 ally amount < 4 beeps)")
    g:emit("game.party.town_menu_select", {character = "toan"})
    eq(g.fake.s.town_active, "toan", "Toan always (PNACH :39-40)")
    g:emit("game.party.town_menu_select", {character = "xiao"})
    eq(g.fake.s.town_active, "xiao", "Xiao")
    g:go(4)
    g:emit("game.party.town_menu_select", {character = "goro"})
    eq(g.fake.s.town_active, "toan", "area change back to Toan, and area 4 refuses the switch (TownCharacter.cs:870-900; PNACH :42-43)")
    g:go(1)
    g:emit("game.party.town_menu_select", {character = "goro"})
    g:emit("game.world.location_changed", {area_id = 1, context = "georama", previous = {area_id = 1}})
    eq(g.fake.s.town_active, "goro", "no area change: the ally stays")
    g:go(2)
    eq(g.fake.s.town_active, "toan", "area change restores Toan (TownCharacter.cs:870-900)")
    no_errors(g, "ally switching")
  end
  do
    local g = new({before = function(g) g.fake.s.area_id = 2 end})
    local function at(a) g:go(a); return g.rules[#g.rules] end
    g:go(2)
    local skip = {}
    for _, m in ipairs((at(2) or {}).skip_event_init_maps or {}) do skip[m] = true end
    for _, a in ipairs({11, 13, 33, 35, 37, 14}) do
      check(skip[a], "ally: event points off in map " .. a .. " (TownCharacter.cs:414-421, skip_event_init_maps)")
    end
    for _, a in ipairs({0, 1, 19, 3}) do
      local r = at(a)
      eq(r and r.fishing, false, "ally: fishing off in area " .. a .. " (TownCharacter.cs:1069-1096)")
      check(not skip[a], "event points on in area " .. a)
    end
    local r = at(2)
    eq(r and r.fishing, true, "Queens town (2): fishing not blocked (TownCharacter.cs:1071-1094)")
    eq(r and r.stairs, false, "allies cannot use stairs (RS-73)")
    eq(r and r.house_doors, "complete_or_parts", "house doors: finished house or all parts (TownCharacter.cs:322-353)")
  end

  -- ======================================================================================================================
  -- TQ-24 clock
  -- ======================================================================================================================
  do
    local g = new()
    local set = {}
    for _, a in ipairs((g.clock[#g.clock] or {}).areas or {}) do set[a] = true end
    check(set[23] and set[38] and set[40], "clock runs in Yellow Drops 23, Dark Heaven 38 and area 40 (TownCharacter.cs:1371-1385)")
    local n = 0; for _ in pairs(set) do n = n + 1 end
    eq(n, 3, "and only those three")
  end

  -- ======================================================================================================================
  -- Shop prices (Shop.cs:9-82, called once from MainMenuThread.cs:26)
  -- ======================================================================================================================
  local BAITS = {[186] = 80, [187] = 102, [188] = 99, [189] = 3, [190] = 121, [193] = 200, [197] = 401, [199] = 1000}
  local function seeded(o)
    o = o or {}
    o.before = function(g)
      for n = 0, 17 do g.fake.s.shops[n].items = {1} end
      g.fake.s.shops[2].items = {186, 187, 188, 189}
      g.fake.s.shops[3].items = {190, 193, 197, 199}
      for id, buy in pairs(BAITS) do g.fake.s.prices[id] = {buy = buy, sell = 7} end
      g.fake.s.prices[172] = {buy = 300, sell = 50}
    end
    return new(o)
  end
  do
    local g = seeded()
    local function pr(id, b, s, src)
      local p = g.fake:price(id)
      eq(p.buy .. "/" .. p.sell, b .. "/" .. s, "item " .. id .. " price " .. b .. "/" .. s .. " (" .. src .. ")")
    end
    pr(181, 400, 200, "Treasure Chest Key, Shop.cs:12-13")
    pr(133, 400, 200, "Anti-Curse Amulet, Shop.cs:16-17")
    pr(134, 400, 200, "Anti-Goo Amulet, Shop.cs:20-21")
    for id, buy in pairs(BAITS) do pr(id, buy, buy // 4, "bait sell = buy/4, Shop.cs:24-33") end
    pr(224, 600, 300, "Tram Oil, Shop.cs:37-38")
    pr(225, 750, 375, "Sun Dew, Shop.cs:41-42")
    pr(226, 300, 150, "Flapping Fish, Shop.cs:45-46")
    pr(228, 900, 450, "Secret Path Key, Shop.cs:49-50")
    pr(229, 1200, 600, "Bravery Launch, Shop.cs:53-54")
    pr(230, 1500, 750, "Flapping Duster, Shop.cs:57-58")
    pr(257, 2, 1, "Dagger (broken), Shop.cs:67-81 index 0")
    pr(259, 500, 167, "Baselard, Shop.cs:67-81 index 2")
    pr(261, 2500, 833, "Wise Owl Sword, index 4")
    pr(277, 2, 1, "dummy weapon, index 20")
    pr(278, 12000, 4000, "Mardan Eins, index 21")
    pr(280, 30000, 10000, "Arise Mardan, index 23")
    pr(172, 300, 1, "Hardening Powder: TownCharacter.cs:116 writes byte 1 at 0x20291CEE = item 172's SELL field (price table 0x20291A3C + 4*id, cf. Shop.cs:12 181 -> 0x20291D10)")
    no_errors(g, "prices")
  end

  -- ======================================================================================================================
  -- RS-60 daily shop item (DailyShopItem.cs) and RS-61 Crystal Eyeball
  -- ======================================================================================================================
  local function contains(list, id) for _, x in ipairs(list or {}) do if x == id then return true end end return false end
  do
    local g = seeded({day = 3})
    g:go(0)
    g:tick(60)
    local rolls = {}
    g.E.rng.next = function(a, b) if b == nil then a, b = 0, a end; rolls[#rolls + 1] = {a, b}; return a end   -- Next(n) == Next(0,n)
    g.fake.s.day = 4
    g:tick(120)
    deq(rolls, {{0, 6}, {0, 3}, {0, 13}, {0, 10}, {0, 12}, {0, 6}, {0, 6}},
        "day 3 -> 4: one Next(0,len) per shop from rotation OLD day 3 % 5 = 3 (TownCharacter.cs:985-989, DailyShopItem.cs:69-114)")
    local N = g.E.shops and g.E.shops.numbers or {}
    local want = {gaffer = 132, wiseowl = 181, jack = 261, joker = 111, brooke = 95, ledan = 132, fairyking = 132}
    for k, id in pairs(want) do
      check(N[k] and contains(g.fake:shop(N[k]).items, id), k .. " sells " .. id .. " (index 0 of its day-4 table, DailyShopItem.cs:10-52)")
    end
    -- in a dungeon the day rises but nothing rerolls until back in town (TownCharacter.cs:213, 985: town loop only)
    rolls = {}
    g.fake:enter_dungeon(1, 2)
    g.fake.s.day = 7
    g:tick(240)
    eq(#rolls, 0, "no reroll in a dungeon")
    g.fake:enter_town()
    g:tick(120)
    deq(rolls, {{0, 7}, {0, 12}, {0, 13}, {0, 1}, {0, 7}, {0, 10}, {0, 3}},
        "back in town: ONE reroll from the last day seen in town (4 % 5 = 4) (TownCharacter.cs:985-989)")
    want = {gaffer = 259, wiseowl = 95, jack = 261, joker = 181, brooke = 169, ledan = 272, fairyking = 181}
    for k, id in pairs(want) do
      check(N[k] and contains(g.fake:shop(N[k]).items, id), k .. " sells " .. id .. " (day-5 tables; Fairy King's 5th is Day2, DailyShopItem.cs:53)")
    end
    rolls = {}
    g:tick(300)
    eq(#rolls, 0, "no reroll while the day stays")
    -- reapplied after a load (TownCharacter.cs:136 SetDailyItemsToShop at start)
    g.fake:save()                                         -- the game saves (E24), then the list is reset and the save reloaded
    g.fake.s.shops[N.joker or 0].items = {1}
    g.fake:load_save(1, 7)
    g:tick(60)
    check(contains(g.fake:shop(N.joker or 0).items, 181), "saved daily item written again after a load (DailyShopItem.cs:121-130)")
    check(not contains(g.fake:shop(N.fairyking or 0).items, 231), "no Crystal Eyeball before the Mayor unlock (DailyShopItem.cs:131)")
    g.E.set_flag("mayor_phase", 1)
    g.fake.s.day = 8
    g:tick(120)
    check(contains(g.fake:shop(N.fairyking or 0).items, 231), "Crystal Eyeball 231 in the Fairy King's shop once 0x21CE4464 != 0 (DailyShopItem.cs:131-135)")
    eq(g.fake:price(231).buy, 5000, "Crystal Eyeball costs 5000 (DailyShopItem.cs:134)")
    no_errors(g, "daily shop")
  end
end
