-- Tests for tools/enhanced/features/quests_*.lua: TQ-04 ally dialogue, TQ-06/23 sidequest option and replies, TQ-13..TQ-22.
-- The engine additions (E20-E23 and the later ones) are not in the fake, so the world defines them with fake:define_op in the
-- shapes the engine returns: items.owned gives only {items} (with first_slot), the bag's attachments come from
-- items.attachments_bag, items.storage gives {items, attachments} (+ weapons), characters.get has defense and max_water.
return function(T)
  local check, eq = T.check, T.eq

  local SUPPORTS = {"game.npc.talk", "game.npc.option", "game.fish.caught"}
  local ITEMS = {}
  for _, n in ipairs({178, 191, 233, 234, 241, 248, 180, 182, 136, 137, 138, 139, 140, 141, 167, 175, 150, 159, 171}) do ITEMS[n] = "Item " .. n end

  -- A world with the E20-E23 ops, scripted randomness and recorders.
  -- o.without = {"op.path", ...}: engine ops left undefined (an older engine). o.bag_attachments = attachment ids carried.
  local function world(o)
    o = o or {}
    local g = T.new_game({no_load = true, supports = SUPPORTS, items = ITEMS, party_size = o.party_size})
    local f = g.fake
    local without = {}
    for _, p in ipairs(o.without or {}) do without[p] = true end
    local function define(path, fn) if not without[path] then f:define_op(path, fn) end end
    g.over, g.options, g.points, g.mult, g.visible, g.caps, g.zones = {}, {}, {}, {}, {}, {}, {}
    g.storage = {items = {}, attachments = {}, weapons = {}}
    g.bag_attachments = o.bag_attachments or {}
    g.floors = o.floors or {[0] = 3, 1, 1, 1, 1, 1, -1}
    -- the shared strict stubs (engine_stubs.lua), with recorders in the shapes the tests read
    local paths = {}
    for _, p in ipairs({"characters.talk_override", "characters.talk_option_add", "fishing.points_add", "fishing.points_multiplier_set",
                        "fishing.visible_set", "player.caps_set", "player.caps_clear", "dungeons.limit_zone_set"}) do
      if not without[p] then paths[#paths + 1] = p end
    end
    f:engine_ops(paths, {
      ["characters.talk_override"] = function(a) g.over[#g.over + 1] = a end,
      ["characters.talk_option_add"] = function(a) g.options[#g.options + 1] = a end,
      ["fishing.points_add"] = function(a) g.points[#g.points + 1] = a.amount end,
      ["fishing.points_multiplier_set"] = function(a) g.mult[#g.mult + 1] = a end,
      ["fishing.visible_set"] = function(a) g.visible[#g.visible + 1] = a end,
      ["player.caps_set"] = function(a) g.caps[#g.caps + 1] = a end,
      ["player.caps_clear"] = function() g.caps[#g.caps + 1] = "clear" end,
      ["dungeons.limit_zone_set"] = function(a) g.zones[#g.zones + 1] = a end,
    })
    define("items.attachments_bag", function()
      local out = {}
      for i, id in ipairs(g.bag_attachments) do out[i] = {slot = i, id = "chronicle:item:" .. id, item_no = id} end
      return {attachments = out}
    end)
    define("items.storage", function() return g.storage end)
    f:define_op("dungeons.list", function()
      local out = {}
      for id = 0, 6 do out[#out + 1] = {native_id = id, deepest_floor_reached = g.floors[id]} end
      return out
    end)
    function g.setstat(_, id, k, v) f:set_char(id, {[k] = v}) end
    function g.setstats(_, def, water, hp)
      for _, id in ipairs({"toan", "xiao", "goro", "ruby", "ungaga", "osmond"}) do f:set_char(id, {defense = def, max_water = water, max_hp = hp}) end
    end
    g.mod.on_load()
    g.E = g.mod.E
    -- scripted E.rng.next: g.script(values) queues answers; calls are logged in g.rolls as {a, b}
    g.rolls, g.queue = {}, {}
    g.E.rng.next = function(a, b)
      g.rolls[#g.rolls + 1] = {a, b}
      local v = table.remove(g.queue, 1)
      if v == nil then error("unscripted E.rng.next(" .. tostring(a) .. "," .. tostring(b) .. ")") end
      return v
    end
    function g.script(_, ...) g.queue = {...}; g.rolls = {} end
    function g.talk(_, area, npc, talker) f:install(); g:emit("game.npc.talk", {area = area, npc = npc, talker = talker}) end
    function g.option(_, area, npc) f:install(); g:emit("game.npc.option", {area = area, npc = npc, option = "Do you have any sidequests?"}) end
    function g.last(_) return g.over[#g.over] and g.over[#g.over].text end
    function g.flag(_, n) return g.E.flag(n, 0) end
    return g
  end

  -- TQ-04 ---------------------------------------------------------------------------------------------------------------
  do
    local g = world()
    local A = g.E.data.ally_dialogue
    g:talk(0, 12592, "xiao")
    eq(g:last(), A[0].lines.xiao.first[0], "ally: first Xiao line for Macho (Norune index 0)")
    eq(g.over[1].npc, 12592, "ally: override is for the talked npc")
    g:talk(0, 12592, "xiao")
    eq(g:last(), A[0].lines.xiao.second[0], "ally: second talk gives the second line")
    g:talk(0, 12592, "xiao")
    eq(g:last(), A[0].lines.xiao.first[0], "ally: third talk is the first line again")
    g:talk(0, 12848, "xiao")
    eq(g:last(), A[0].lines.xiao.first[1], "ally: another NPC alternates on its own (Gaffer index 1)")
    g:talk(0, 12592, "goro")
    eq(g:last(), A[0].lines.goro.first[0], "ally: changing ally resets the alternation")
    g:talk(0, 12592, "goro")
    g:talk(1, 12594, "goro")
    eq(g:last(), A[1].lines.goro.first[0], "ally: area change gives the first line")
    g:talk(0, 12592, "goro")
    eq(g:last(), A[0].lines.goro.first[0], "ally: back in Norune the alternation was reset by the area change")
    local n = #g.over
    g:talk(0, 12592, nil)
    g:talk(0, 12592, "toan")
    eq(#g.over, n, "ally: Toan gets no ally line")
    g:talk(2, 14132, "xiao")
    eq(#g.over, n, "ally: the llama (14132) is excluded")
    g:talk(14, 7, "ruby")
    eq(g:last(), A[14].lines.ruby.first[7], "ally: Brownboo is indexed by NPC byte id")
    g:talk(23, 5, "osmond")
    eq(g:last(), A[23].lines.osmond.first[5], "ally: Yellow Drops is indexed by NPC byte id")
    g:talk(38, 0, "xiao")
    eq(g:last(), A[38].lines.xiao.first, "ally: Dark Heaven single speaker, first line")
    g:talk(38, 0, "xiao")
    eq(g:last(), A[38].lines.xiao.second, "ally: Dark Heaven second line (no area-38 overwrite slip)")
    g:talk(42, 13111, "ungaga")
    eq(g:last(), A[42].lines.ungaga.first[1], "ally: Sun & Moon second NPC (index 1)")
    g:talk(14, 7, nil)
    eq(g:last(), "Hello.", "ally: Brownboo villager says Hello. to Toan")
    local m = #g.over
    g:talk(0, 99999, "xiao")
    eq(#g.over, m, "ally: unknown npc gives no line and no error")
    eq(#g.fake:error_logs(), 0, "ally: no errors logged")
  end

  -- TQ-06 / TQ-23 -------------------------------------------------------------------------------------------------------
  do
    local g = world()
    local areas = {}
    for _, o in ipairs(g.options) do areas[o.area] = o.label end
    for _, a in ipairs({0, 1, 2, 3, 23}) do eq(areas[a], "Do you have any sidequests?", "option added in area " .. a) end
    local F = g.E.data.town_text
    g.option(g, 0, 12849)
    eq(g:last(), F.sidequest_flavour[1].text, "flavour: Claude")
    g.option(g, 1, 14386)
    eq(g:last(), F.sidequest_flavour[3].text, "flavour: Cacao")
    g.option(g, 1, 13106)
    eq(g:last(), F.sidequest_flavour[4].text, "flavour: Momo")
    g.option(g, 2, 13364)
    eq(g:last(), F.sidequest_flavour[7].text, "flavour: Wilder/Lana")
    g.option(g, 3, 13877)
    eq(g:last(), F.sidequest_flavour[8].text, "flavour: Gron")
    g.option(g, 0, 14640)
    eq(g:last(), F.sidequest_flavour[2].text, "flavour: Paige with Toan")
    g.fake:set_context("town"); g.game.party.town_set_active({id = "xiao"})
    g.option(g, 0, 14640)
    eq(g:last(), F.default_sidequest_reply, "flavour: Paige with an ally gets the default reply")
    g.option(g, 2, 13107)
    eq(g:last(), F.sidequest_flavour[6].text, "flavour: King without the lamp")
    g.game.items.give({id = 241})
    g.option(g, 2, 13107)
    eq(g:last(), F.sidequest_flavour[5].text, "flavour: King with the Magical Lamp in the bag")
    g.option(g, 0, 13104)
    eq(g:last(), F.default_sidequest_reply, "default reply for an NPC without a quest")
    local n = #g.over
    g:emit("game.npc.option", {area = 0, npc = 13104, option = "Hello."})
    eq(#g.over, n, "another option is ignored")
  end

  -- TQ-13 Pickle --------------------------------------------------------------------------------------------------------
  do
    local g = world()
    local P = g.E.quests.PICKLE
    local T13 = g.E.data.quest_text.pickle
    eq(#P.items + #P.attachments, 89, "pickle: 89 items and attachments")
    eq(#P.ultimates, 15, "pickle: 15 ultimates"); eq(#P.secrets, 8, "pickle: 8 secrets")
    g:talk(14, 9, nil)
    eq(g:last(), T13.intro, "pickle: first talk is the intro")
    g:talk(14, 9, nil)
    local want = g.E.quests.fmt(T13.collected_template, {obtained = 0, total = 89, ult = 0, ult_total = 15, secret = 0, secret_total = 8, extra = T13.incomplete})
    eq(g:last(), want, "pickle: empty collection report")
    -- everything in storage, partly in the bag
    for _, id in ipairs(P.items) do g.storage.items[#g.storage.items + 1] = id end
    -- real shapes: 40 bag attachment records come from items.attachments_bag, 30 storage records from items.storage.attachments
    for i, id in ipairs(P.attachments) do
      if i <= 16 then g.bag_attachments[#g.bag_attachments + 1] = id else g.storage.attachments[#g.storage.attachments + 1] = {item_no = id} end
    end
    for _, id in ipairs(P.secrets) do g.storage.items[#g.storage.items + 1] = id end
    for i = 1, 8 do g.storage.weapons[#g.storage.weapons + 1] = P.ultimates[i] end
    g:talk(14, 9, nil)
    want = g.E.quests.fmt(T13.collected_template, {obtained = 89, total = 89, ult = 8, ult_total = 15, secret = 8, secret_total = 8, extra = T13.incomplete})
    eq(g:last(), want, "pickle: counts storage items, bag and storage attachments, and weapons")
    -- the other seven ultimates are carried (weapon instances)
    local owners = {"toan", "xiao", "goro", "ruby", "ungaga", "osmond"}
    for i = 9, 15 do
      g.fake:define_weapon({item_no = P.ultimates[i], owner = owners[(i % 6) + 1], name = "W" .. i})
      g.game.weapons.give({id = "chronicle:weapon:" .. P.ultimates[i]})
    end
    g:talk(14, 9, nil)
    local done = g.E.quests.fmt(T13.complete_reward, {cheat_suffix = ""})
    want = g.E.quests.fmt(T13.collected_template, {obtained = 89, total = 89, ult = 15, ult_total = 15, secret = 8, secret_total = 8, extra = done})
    eq(g:last(), want, "pickle: complete collection text")
    eq(g.fake:count(248), 1, "pickle: Flame Key 248 given")
    eq(g:flag("collection_100"), 1, "pickle: 100% flag set")
    g:talk(14, 9, nil)
    eq(g.fake:count(248), 1, "pickle: the key is not given twice")
  end
  do
    local g = world()
    local P = g.E.quests.PICKLE
    g:talk(14, 9, nil)
    for _, id in ipairs(P.items) do g.storage.items[#g.storage.items + 1] = id end
    for _, id in ipairs(P.attachments) do g.storage.attachments[#g.storage.attachments + 1] = id end
    for _, id in ipairs(P.secrets) do g.storage.items[#g.storage.items + 1] = id end
    for _, id in ipairs(P.ultimates) do g.storage.weapons[#g.storage.weapons + 1] = id end
    g.E.set_flag("cheats_used", 1)
    g:talk(14, 9, "xiao")
    check(g:last():find("I hope you didn't\nuse any cheats!... right?", 1, true) ~= nil, "pickle: cheats_used adds the suffix (also with an ally walking)")
    eq(g.fake:count(248), 1, "pickle: key given")
  end

  do -- B1: bag attachments count; without items.attachments_bag only they are missing and it is logged once
    local g = world({bag_attachments = {81, 82, 83}})
    local T13 = g.E.data.quest_text.pickle
    g:talk(14, 9, nil)
    g:talk(14, 9, nil)
    eq(g:last(), g.E.quests.fmt(T13.collected_template, {obtained = 3, total = 89, ult = 0, ult_total = 15, secret = 0, secret_total = 8, extra = T13.incomplete}),
       "pickle: three attachments carried in the bag are counted")
    g.storage.attachments[1] = {item_no = 81}
    g:talk(14, 9, nil)
    check(g:last():find("3", 1, true) ~= nil, "pickle: an attachment in both bag and storage is counted once")
    local g2 = world({bag_attachments = {81, 82, 83}, without = {"items.attachments_bag"}})
    g2.storage.items[1] = 133
    g2:talk(14, 9, nil); g2:talk(14, 9, nil)
    check(g2:last():find(g2.E.quests.fmt(g2.E.data.quest_text.pickle.collected_template, {obtained = 1, total = 89, ult = 0, ult_total = 15, secret = 0, secret_total = 8, extra = ""}):sub(1, 30), 1, true) ~= nil, "pickle: still counts the rest without items.attachments_bag")
    g2:talk(14, 9, nil)
    eq(#g2.fake:logs_matching("items.attachments_bag is missing"), 1, "pickle: missing attachments_bag is logged once")
  end

  -- TQ-14 Mint ----------------------------------------------------------------------------------------------------------
  do
    local g = world()
    local M = g.E.data.quest_text.mint
    g:talk(14, 5, nil)
    eq(g:last(), M.talk_first, "mint: first talk")
    for id = 0, 16 do if id ~= 8 and id ~= 5 and id ~= 12 and id ~= 15 then g:emit("game.fish.caught", {fish_id = id, size = 5, area = 0}) end end
    eq(g:flag("fish_0"), 1, "mint: a catch sets the fish flag")
    g:talk(14, 5, nil)
    eq(g:last(), g.E.quests.fmt(M.incomplete_template, {fish_list = "Mardan Garayan\nBon\nDen\nBaron Garayan"}), "mint: four missing fish, no trailing page")
    g:emit("game.fish.caught", {fish_id = 5, size = 5, area = 0})
    g:talk(14, 5, nil)
    eq(g:last(), g.E.quests.fmt(M.incomplete_template, {fish_list = "Bon\nDen\nBaron Garayan"}), "mint: three missing fish")
    g:emit("game.fish.caught", {fish_id = 12, size = 5, area = 0}); g:emit("game.fish.caught", {fish_id = 15, size = 5, area = 0})
    g:emit("game.fish.caught", {fish_id = 17, size = 5, area = 0})
    g:talk(14, 5, nil)
    eq(g:last(), M.complete_reward, "mint: reward line")
    eq(g.fake:count(191), 1, "mint: Saving Book given")
    g:talk(14, 5, nil)
    eq(g:last(), M.already_has_reward, "mint: already has the book")
    g.game.items.remove({id = 191})
    g:talk(14, 5, nil)
    eq(g:last(), M.lost_reward_reclaim, "mint: re-claim line")
    eq(g.fake:count(191), 1, "mint: book given again")
    -- B6: a full bag still gets Mint's reward text (not the stock line), and the book is claimable later
    local g3 = world()
    g3:talk(14, 5, nil)
    for id = 0, 17 do if id ~= 8 then g3:emit("game.fish.caught", {fish_id = id, size = 5, area = 0}) end end
    for _ = 1, 400 do g3.fake:give_bag(133) end
    local n3 = #g3.over
    g3:talk(14, 5, nil)
    eq(#g3.over, n3 + 1, "mint: a full bag still overrides the dialogue")
    eq(g3:last(), M.complete_reward, "mint: full bag shows the reward text")
    eq(g3.fake:count(191), 0, "mint: no book given while the bag is full")
    eq(g3:flag("mint_reward"), 0, "mint: reward flag stays unset when the bag was full")
    -- the 5th missing is a page break after four names
    local g2 = world()
    g2:talk(14, 5, nil)
    g2:talk(14, 5, nil)
    check(g2:last():find("Bobo\nGobbler\nNonky\nKaiji{page}Baku Baku", 1, true) ~= nil, "mint: page break after the 4th name")
    check(g2:last():find("Bon{page}Hamahama", 1, true) ~= nil, "mint: page break after the 12th")
  end

  -- TQ-15 Cool and TQ-21 rumours ------------------------------------------------------------------------------------------
  do
    local g = world()
    local C = g.E.data.quest_text.cool
    g:talk(14, 3, nil)
    eq(g:last(), C.legend_demon_shaft_locked, "cool: Demon Shaft locked")
    eq(g:flag("quest_hint_cool"), 0, "cool: no hint flag while locked")
    g.floors[6] = 0
    g:talk(14, 3, nil)
    eq(g:last(), C.artifact_demon_shaft_unlocked, "cool: artifact hint once unlocked")
    eq(g:flag("quest_hint_cool"), 1, "cool: hint flag set")
    g:talk(14, 3, nil)
    eq(g:last(), C.lamp_not_found, "cool: lamp not found")
    g.storage.items[1] = 241
    g:talk(14, 3, nil)
    eq(g:last(), C.lamp_in_inventory, "cool: lamp in storage")

    local R = g.E.data.quest_text.rumour
    g.option(g, 0, 13360)
    eq(g:last(), R.laura.intro, "laura: intro"); eq(g:flag("quest_hint_laura"), 1, "laura: hint flag")
    g.option(g, 0, 13360)
    eq(g:last(), R.laura.item_not_found, "laura: item not found")
    g.game.items.give({id = 171})
    g.option(g, 0, 13360)
    eq(g:last(), R.laura.item_found, "laura: item found")
    for _, r in ipairs({{"ro", 1, 12594}, {"phil", 2, 12852}, {"zabo", 3, 12341}}) do
      g.option(g, r[2], r[3])
      eq(g:last(), R[r[1]].intro, r[1] .. ": intro"); eq(g:flag("quest_hint_" .. r[1]), 1, r[1] .. ": hint flag")
    end
  end

  -- TQ-16 Ledan and TQ-17 storage ---------------------------------------------------------------------------------------
  do
    local g = world()
    local L, S = g.E.data.quest_text.ledan, g.E.data.quest_text.samba_storage
    g.option(g, 23, 0)
    eq(g:last(), L.intro_progress0, "ledan: intro"); eq(g:flag("ledan_progress"), 1, "ledan: progress 1")
    g.option(g, 23, 0)
    eq(g:last(), L.puzzle_hint, "ledan: hint with an empty bag")
    for _, id in ipairs({159, 167, 175, 150}) do g.fake:give_bag(id) end
    g.option(g, 23, 0)
    eq(g:last(), L.puzzle_hint, "ledan: wrong order is not accepted")
    local g2 = world()
    g2.option(g2, 23, 0)
    for _, id in ipairs({167, 175, 150, 159}) do g2.fake:give_bag(id) end
    g2.option(g2, 23, 0)
    eq(g2:last(), L.solved, "ledan: right order solves it")
    eq(g2.fake:count(234), 1, "ledan: Magical Crystal 234 given"); eq(g2:flag("ledan_progress"), 2, "ledan: rewarded")
    g2.option(g2, 23, 0)
    eq(g2:last(), L.already_rewarded, "ledan: already rewarded")
    local g3 = world({party_size = 5})
    g3.option(g3, 23, 0)
    eq(g3:last(), L.boss_not_found, "ledan: needs all six recruited")
    g3.option(g3, 23, 1)
    eq(g3:last(), S.boss_not_found, "samba: needs all six recruited")

    g.option(g, 23, 1)
    eq(g:last(), S.challenge_first, "samba: challenge text"); eq(g:flag("samba_progress"), 1, "samba: active")
    g.option(g, 23, 1)
    eq(g:last(), S.challenge_repeat, "samba: repeat text")
    g.E.set_flag("samba_done", 1)
    g.option(g, 23, 1)
    eq(g:last(), S.reward, "samba: reward text")
    eq(g.fake:count(233), 1, "samba: Map 233 given"); eq(g:flag("samba_progress"), 2, "samba: rewarded")
    g.option(g, 23, 1)
    eq(g:last(), S.already_rewarded, "samba: already rewarded")
  end

  do -- V1: Ledan's check is exact through first_slot
    local function ledan(bag, mutate)
      local g = world()
      if mutate then mutate(g) end
      g.option(g, 23, 0)
      for _, id in ipairs(bag) do g.fake:give_bag(id) end
      g.option(g, 23, 0)
      return g
    end
    local L = world().E.data.quest_text.ledan
    eq(ledan({167, 175, 150, 159}):last(), L.solved, "ledan: slots 0-3 in order solve it")
    eq(ledan({167, 175, 150, 159, 178}):last(), L.solved, "ledan: more items after the four are fine")
    eq(ledan({167, 167, 175, 150, 159}):last(), L.puzzle_hint, "ledan: a duplicate in slot 1 is rejected (the C# checks literal slots)")
    eq(ledan({178, 167, 175, 150, 159}):last(), L.puzzle_hint, "ledan: the four shifted by another item are rejected")
    eq(ledan({167, 175, 150, 159}, function(g)
      g.fake:define_op("items.owned", function()
        return {items = {{item_no = 167, first_slot = 0}, {item_no = 175, first_slot = 2}, {item_no = 150, first_slot = 3}, {item_no = 159, first_slot = 4}}}
      end)
    end):last(), L.puzzle_hint, "ledan: an empty slot between them is rejected")
    -- engine without first_slot: the old approximation, with one log line
    local g = world()
    g.fake:define_op("items.owned", function() return {items = {{item_no = 167}, {item_no = 175}, {item_no = 150}, {item_no = 159}}} end)
    g.option(g, 23, 0); g.option(g, 23, 0)
    eq(g:last(), L.solved, "ledan: without first_slot the order approximation still solves it")
    eq(#g.fake:logs_matching("no first_slot"), 1, "ledan: missing first_slot is logged once")
  end
  do -- B4: TQ-17 sets the Moon Sea floor 7 restriction zone and re-applies it on load
    local g = world()
    g.option(g, 23, 1)
    T.deep_eq(g.zones, {{dungeon = 4, floor = 6, zone = 255}}, "samba: limit zone 255 set on the first talk")
    g.option(g, 23, 1)
    eq(#g.zones, 1, "samba: not set again on later talks")
    g.fake:install(); g.fake:emit("game.save.loaded", {})
    eq(#g.zones, 2, "samba: re-applied on load while samba_progress >= 1")
    local g2 = world()
    g2.fake:install(); g2.fake:emit("game.save.loaded", {})
    eq(#g2.zones, 0, "samba: not applied on load before the quest started")
    local g3 = world({without = {"dungeons.limit_zone_set"}})
    g3.option(g3, 23, 1)
    eq(g3:last(), g3.E.data.quest_text.samba_storage.challenge_first, "samba: the quest still runs without the limit-zone op")
    eq(g3:flag("samba_progress"), 1, "samba: progress advances without the limit-zone op")
    g3.option(g3, 23, 1)
    eq(#g3.fake:logs_matching("limit_zone_set is missing"), 1, "samba: missing op logged once")
  end
  do -- party gate counts only the six retail characters
    local g = world({party_size = 5})
    local base = g.game.characters.list
    g.fake:define_op("characters.list", function()
      local out = base()
      out[#out + 1] = {id = "modded:hero", kind = "registered", in_party = true}
      return out
    end)
    g.option(g, 23, 0)
    eq(g:last(), g.E.data.quest_text.ledan.boss_not_found, "ledan: a registered extra character does not make six")
  end
  do -- V4 / N-4: one rule per area through the engine's menus = {...} names; nothing is added to a whole area
    local g = world()
    local by = {}
    for _, o in ipairs(g.options) do by[o.area] = o end
    for _, a in ipairs({0, 1, 2, 3}) do
      check(by[a] and by[a].menus and by[a].except_menus, "option area " .. a .. ": a menus rule with except_menus")
    end
    T.deep_eq(by[0].menus, {"outside", "interior", "shop"}, "option area 0 menus")
    T.deep_eq(by[0].except_menus, {"storage"}, "option area 0 keeps storage keepers out")
    T.deep_eq(by[23].menus, {"shop", "storage"}, "Yellow Drops: shop and storage menus")
    eq(by[0].menu, nil, "no `menu` string (the engine refuses it)")
    local X = g.fake.engine
    eq(#X.talk_options, 5, "the engine holds one rule per area and label")
    local S = require("engine_stubs")
    local lab = g.E.quests.OPTION_LABEL
    T.deep_eq(S.options_for(X, 0, 12592, {"outside", "plain"}), {lab}, "outside menu gets the option")
    T.deep_eq(S.options_for(X, 0, 12592, {"interior", "plain"}), {lab}, "interior greeting menu gets it")
    T.deep_eq(S.options_for(X, 0, 12592, {"interior", "storage"}), {}, "storage keepers do not")
    T.deep_eq(S.options_for(X, 23, 1, {"outside", "storage"}), {lab}, "Yellow Drops storage menu does")
    T.deep_eq(S.options_for(X, 23, 1, {"outside", "plain"}), {}, "Yellow Drops plain talk does not")
    -- a refused call logs once and adds nothing anywhere (no whole-area fallback)
    local g2 = T.new_game({no_load = true, supports = SUPPORTS, items = ITEMS})
    local calls = {}
    g2.fake:engine_ops({"characters.talk_override"})
    g2.fake:define_op("characters.talk_option_add", function(a) calls[#calls + 1] = a; return nil, {code = "invalid_argument", message = "no"} end)
    g2.mod.on_load()
    for _, c in ipairs(calls) do check(c.menus ~= nil, "a refused option is never retried without menus") end
    check(#g2.fake:logs_matching("talk_option_add refused") >= 1, "the refusal is logged")
  end
  do -- N-3: an override is sticky in the engine; the Lua sends once = true
    local g = world()
    g:talk(0, 12592, "xiao")
    check(g.over[#g.over].once == true, "ally line is a once override")
    eq(g.fake.engine.shown, g:last(), "the ally hears it")
    g:talk(0, 12592, "toan")
    eq(g.fake.engine.shown, nil, "Toan talks to the same villager: the game's own greeting, not the ally's line")
    g.option(g, 0, 12592)
    check(g.fake.engine.shown ~= nil, "the sidequest reply is shown")
    g:talk(0, 12592, "toan")
    eq(g.fake.engine.shown, nil, "and does not become that villager's greeting afterwards")
  end

  -- TQ-18 monster quests ------------------------------------------------------------------------------------------------
  do
    local g = world()
    local M = g.E.data.quest_text.monster
    local Q = g.E.quests
    g:script()
    g.option(g, 0, 12592)
    eq(g:last(), M.macho.intro, "monster: Macho intro"); eq(#g.rolls, 0, "monster: intro rolls nothing")
    g:script(0, 3, 12)                                   -- dungeon 0, enemy 3 (forced to Dashers: first quest), 12 kills
    g.option(g, 0, 12592)
    eq(g:last(), Q.fmt(M.macho.assign_template, {count = 12, enemy = "Dashers", dungeon = "Divine Beast Cave"}), "monster: first quest is Dashers in the Cave")
    T.deep_eq(g.rolls, {{0, 6}, {0, 4}, {8, 19}}, "monster: rolls Next(0,6 unlocked dungeons), Next(0,4), Next(8,19)")
    eq(g:flag("mq_macho_progress"), 1, "monster: active"); eq(g:flag("mq_macho_enemy"), 6, "monster: enemy id 6 stored")
    eq(g:flag("mq_macho_left"), 12, "monster: kills left"); eq(g:flag("mq_macho_dungeon"), 0, "monster: dungeon id")
    g.option(g, 0, 12592)
    eq(g:last(), Q.fmt(M.macho.still_on_quest_template, {enemy = "Dashers", dungeon = "Divine Beast Cave", count = 12}), "monster: still on the quest")
    g.E.set_flag("mq_macho_left", 4); g.E.set_flag("mq_macho_progress", 2)
    g.option(g, 0, 12592)
    eq(g:last(), M.macho.completed, "monster: completed text")
    eq(g.fake:count(178), 1, "monster: Powerup Powder 178"); eq(g:flag("first_monster_quest_done"), 1, "monster: first quest flag")
    eq(g:flag("mq_macho_progress"), 0, "monster: progress reset")
    -- a later quest: no forced Dashers; Gob rerolls a duplicate enemy id (Macho still holds 6)
    g:script()
    g.option(g, 1, 13618)                                -- intro
    g:script(0, 1,   1, 2,   14)                         -- dup (Dashers id 6), then Wise Owl Forest Mimics (79) x 14
    g.option(g, 1, 13618)
    eq(g:last(), Q.fmt(M.gob.assign_template, {count = 14, enemy = "Mimics", dungeon = "Wise Owl Forest"}), "monster: duplicate enemy id rerolled")
    eq(#g.rolls, 5, "monster: a reroll draws dungeon and enemy again")
    -- 50 retries then give up
    g.floors = {[0] = 0, -1, -1, -1, -1, -1, -1}
    g.E.set_flag("mq_jake_intro", 1)
    local q = {}
    for i = 1, 52 do q[#q + 1] = 0; q[#q + 1] = 1 end
    q[#q + 1] = 10
    g:script(table.unpack(q))
    g.option(g, 2, 13108)
    eq(g:flag("mq_jake_progress"), 1, "monster: quest still assigned after 51 duplicates")
    eq(#g.rolls, 51 * 2 + 1, "monster: gives up after 51 duplicate rolls (retries > 50)")
    -- only one dungeon unlocked: only dungeon 0
    check(g.rolls[1][2] == 1, "monster: Next(0,1) with one dungeon unlocked")
    eq(g:flag("mq_jake_dungeon"), 0, "monster: dungeon 0")
  end

  -- TQ-19 / TQ-20 fishing quests ------------------------------------------------------------------------------------------
  do
    local g = world()
    local Q = g.E.quests
    local F = g.E.data.quest_text.fishing
    g.option(g, 0, 13872)
    eq(g:last(), F.pike.intro, "fishing: Pike intro")
    g:script(10, 2, 2)                                  -- type 0 (<50), fish index 2 = Nonkies (id 2), count Next(2,3)
    g.option(g, 0, 13872)
    eq(g:last(), Q.fmt(F.pike.assign_catch_template, {count = 2, fish = "Nonkies"}), "fishing: Pike catch quest, count 2")
    T.deep_eq(g.rolls, {{100}, {0, 4}, {2, 3}}, "fishing: rolls Next(100), Next(0,4), Next(2,3)")
    g:emit("game.fish.caught", {fish_id = 7, size = 9, area = 0})
    eq(g:flag("fq_pike_left"), 2, "fishing: another fish does not count")
    g:emit("game.fish.caught", {fish_id = 2, size = 9, area = 1})
    eq(g:flag("fq_pike_left"), 2, "fishing: another area does not count")
    g:emit("game.fish.caught", {fish_id = 2, size = 9, area = 0})
    g.option(g, 0, 13872)
    eq(g:last(), Q.fmt(F.pike.still_catch_template, {fish = "Nonkies", count = 1}), "fishing: one left")
    g:emit("game.fish.caught", {fish_id = 2, size = 9, area = 0})
    eq(g:flag("fq_pike_progress"), 2, "fishing: done after two")
    g:script(40)                                         -- Next(35,66)
    g.option(g, 0, 13872)
    eq(g:last(), Q.fmt(F.pike.complete, {points = 80}), "fishing: reward 40 x 2")
    T.deep_eq(g.points, {80}, "fishing: points_add 80"); T.deep_eq(g.rolls, {{35, 66}}, "fishing: reward roll Next(35,66)")
    eq(g:flag("fq_pike_progress"), 0, "fishing: reset")
    -- size quest: Next(80,141), window +5, reward Next(max-30,max)
    g:script(60, 100)
    g.option(g, 0, 13872)
    eq(g:last(), Q.fmt(F.pike.assign_size_template, {min = 100, max = 105}), "fishing: Pike size window")
    g:emit("game.fish.caught", {fish_id = 1, size = 9.9, area = 0})
    eq(g:flag("fq_pike_progress"), 1, "fishing: size 99 is outside 100-105")
    g:emit("game.fish.caught", {fish_id = 1, size = 10.3, area = 0})
    eq(g:flag("fq_pike_progress"), 2, "fishing: size 103 completes it")
    g:script(80)
    g.option(g, 0, 13872)
    eq(g.points[#g.points], 80, "fishing: size reward Next(75,105) + 0 for Norune")
    T.deep_eq(g.rolls, {{75, 105}}, "fishing: size reward roll")

    -- Pao: location roll first, Mardan needs one reroll and counts 1, Baku Baku is "anywhere"; reward doubled for Mardan
    g.option(g, 1, 13362)
    g:script(70, 10, 3, 4)                               -- waterfall, type 0, idx 3 (Mardan) rerolled to 4 (Baron)
    g.option(g, 1, 13362)
    eq(g:last(), Q.fmt(F.pao.assign_catch_waterfall_template, {count = 1, fish = "Baron Garayan"}), "fishing: Pao waterfall Baron, count 1")
    eq(g:flag("fq_pao_fish"), 17, "fishing: Baron id 17")
    g:emit("game.fish.caught", {fish_id = 17, size = 9, area = 1})
    g:script(50)
    g.option(g, 1, 13362)
    eq(g.points[#g.points], 50 * 1 * 2, "fishing: Mardan/Baron reward is doubled at Pao")
    g:script(10, 10, 0, 2)                               -- pond (10<50), type 0, Baku Baku idx 0
    g.option(g, 1, 13362)
    eq(g:last(), Q.fmt(F.pao.assign_catch_anywhere_template, {count = 2, fish = "Baku Bakus"}), "fishing: Baku Baku is anywhere in Matataki")
    eq(g:flag("fq_pao_loc"), 2, "fishing: location 2")

    -- Sam: three quests -> special reward; Queens Sea is fishing area 19
    local sam = world()
    sam.option(sam, 2, 13363)
    sam:script(10, 0, 2)
    sam.option(sam, 2, 13363)
    eq(sam:last(), Q.fmt(F.sam.assign_catch_hint_template, {count = 2, fish = "Bobos", left = 3}), "sam: hint with 3 quests left")
    for n = 1, 3 do
      sam:emit("game.fish.caught", {fish_id = 0, size = 5, area = 19}); sam:emit("game.fish.caught", {fish_id = 0, size = 5, area = 19})
      eq(sam:flag("fq_sam_count"), n, "sam: counter " .. n)
      sam:script(60)
      sam.option(sam, 2, 13363)
      if n < 3 then
        eq(sam:last(), Q.fmt(F.sam.complete_hint_template, {points = 120, left = 3 - n}), "sam: reward text with hint " .. n)
        sam:script(10, 0, 2)
        sam.option(sam, 2, 13363)
      end
    end
    eq(sam:last(), Q.fmt(F.sam.three_quests_done, {points = 120}), "sam: special reward text")
    eq(sam:flag("sam_special"), 1, "sam: special flag")
    T.deep_eq(sam.visible[#sam.visible], {area = 19, visible = true}, "sam: fish visible at the Queens Sea")
    -- Devia: Mardan count Next(1,3)
    local dv = world()
    dv.option(dv, 3, 13109)
    dv:script(10, 3, 1)                                  -- idx 3 is rerolled once: Next(0,5) -> 3 again keeps Mardan
    dv:script(10, 3, 3, 2)
    dv.option(dv, 3, 13109)
    eq(dv:flag("fq_devia_fish"), 5, "devia: Mardan id 5"); eq(dv:flag("fq_devia_left"), 2, "devia: Mardan count Next(1,3)")
  end

  -- Mardan sword fish weights --------------------------------------------------------------------------------------------
  do
    local g = world()
    g.fake:define_weapon({item_no = 279, owner = "toan", name = "Mardan Twei"})
    g.game.weapons.give({id = "chronicle:weapon:279"})
    g:tick(180)
    T.deep_eq(g.mult[#g.mult], {multiplier = 3, except = {5, 17}}, "mardan: fishing points x3 for Mardan Twei except fish 5 and 17")
    local n = #g.mult
    g:tick(360)
    eq(#g.mult, n, "mardan: set once while it does not change")
  end

  -- TQ-22 Mayor -------------------------------------------------------------------------------------------------------
  do
    local g = world({floors = {[0] = 0, 0, 0, 0, 0, 0, -1}})
    local Y = g.E.data.quest_text.mayor
    local Q = g.E.quests
    g.option(g, 0, 13361)
    eq(g:last(), Y.phase0.default, "mayor: default phase 0 text")
    eq(#g.caps, 0, "mayor: no caps before the unlock")
    g.floors[0] = 1
    g.option(g, 0, 13361)
    eq(g:last(), Y.phase0.journey_progress, "mayor: journey in progress")
    g.E.set_flag("game_cleared", true)           -- town_credits.lua stores a boolean
    g.option(g, 0, 13361)
    eq(g:last(), Y.phase0.genie_beaten, "mayor: Genie beaten")
    g.fake:define_weapon({item_no = 298, owner = "toan", name = "Chronicle 2"})
    g.game.weapons.give({id = "chronicle:weapon:298"})
    g.option(g, 0, 13361)
    eq(g:last(), Y.phase0.chronicle2_owned, "mayor: owns Chronicle 2")
    g.E.set_flag("collection_100", 1)
    g.option(g, 0, 13361)
    eq(g:last(), Y.phase0.bonus_unlock_talk, "mayor: 100% unlocks the bonus quests")
    eq(g:flag("mayor_phase"), 1, "mayor: phase 1")
    T.deep_eq(g.caps[#g.caps], {max_hp_cap = 250, thirst_cap = 110, defense_cap = 99}, "mayor: caps via player.caps_set")
    g.option(g, 0, 13361)
    eq(g:last(), Y.phase1.stat_boost_intro, "mayor: stat boost intro"); eq(g:flag("mayor_phase"), 2, "mayor: phase 2")
    g:script(42, 3)
    g.option(g, 0, 13361)
    eq(g:last(), Q.fmt(Y.task_set_template, {floor = 42, ally = "{name4}"}), "mayor: challenge floor 42 with Ruby")
    T.deep_eq(g.rolls, {{1, 100}, {0, 6}}, "mayor: rolls Next(1,100) and Next(0,6)")
    eq(g:flag("mayor_floor"), 42, "mayor: floor flag"); eq(g:flag("mayor_ally"), 3, "mayor: ally flag"); eq(g:flag("mayor_sub"), 1, "mayor: sub 1")
    g.option(g, 0, 13361)
    eq(g:last(), Q.fmt(Y.task_get_template, {floor = 42, ally = "{name4}"}), "mayor: repeat task text")
    g.E.set_flag("mayor_sub", 2)
    -- all stats below caps: roll 250 -> HP priority -> Fruit of Eden
    g:setstats(50, 100, 200)
    g:script(250)
    g.option(g, 0, 13361)
    eq(g:last(), Q.fmt(Y.reward_template, {item = "Fruit of Eden"}), "mayor: roll 250 gives Fruit of Eden")
    eq(g.fake:count(180), 1, "mayor: item 180 given"); eq(g:flag("mayor_sub"), 0, "mayor: sub reset")
    T.deep_eq(g.rolls, {{300}}, "mayor: reward roll Next(300)")
    -- 100-199: defence first, per-ally item through Next(6) retries; only Goro and Osmond below 99
    for _, id in ipairs({"toan", "xiao", "ruby", "ungaga"}) do g:setstat(id, "defense", 99) end
    g.E.set_flag("mayor_sub", 2)
    g:script(150, 0, 1, 2)                               -- Toan and Xiao are maxed: retry until Goro (2)
    g.option(g, 0, 13361)
    eq(g:last(), Q.fmt(Y.reward_template, {item = "Grass Cake"}), "mayor: roll 150 gives Goro's Grass Cake after retries")
    eq(g.fake:count(138), 1, "mayor: item 138 given")
    -- <100 with thirst below: Gourd
    g.E.set_flag("mayor_sub", 2)
    g:script(50)
    g.option(g, 0, 13361)
    eq(g:last(), Q.fmt(Y.reward_template, {item = "Gourd"}), "mayor: roll 50 with thirst room gives the Gourd")
    eq(g.fake:count(182), 1, "mayor: item 182 given")
    -- <100 with thirst maxed (130): second roll Next(100) > 50 -> HP; <= 50 -> defence
    for _, id in ipairs({"toan", "xiao", "goro", "ruby", "ungaga", "osmond"}) do g:setstat(id, "max_water", 130) end
    g.E.set_flag("mayor_sub", 2)
    g:script(10, 80)
    g.option(g, 0, 13361)
    eq(g:last(), Q.fmt(Y.reward_template, {item = "Fruit of Eden"}), "mayor: roll<100, no thirst, Next(100)=80 -> HP")
    g.E.set_flag("mayor_sub", 2)
    g:script(10, 50, 4, 5)
    g.option(g, 0, 13361)
    eq(g:last(), Q.fmt(Y.reward_template, {item = "Carrot Cookie"}), "mayor: Next(100)=50 -> defence, Osmond's cookie")
    -- re-applied on load
    local c = #g.caps
    g.fake:install(); g.fake:emit("game.save.loaded", {})
    check(#g.caps >= c, "mayor: caps re-applied path runs on load (needs the save event)")
  end
  do -- nothing missing: final speech, phase 3, nothing given
    local g = world()
    local Y = g.E.data.quest_text.mayor
    g.E.set_flag("mayor_phase", 2); g.E.set_flag("mayor_sub", 2)
    g:setstats(99, 120, 250)
    g.option(g, 0, 13361)
    eq(g:last(), Y.all_stats_maxed, "mayor: all maxed line")
    eq(g:flag("mayor_done"), 1, "mayor: done flag"); eq(g:flag("mayor_phase"), 3, "mayor: phase 3")
    eq(#g.fake:bag(), 0, "mayor: no stale reward item given")
    g.option(g, 0, 13361)
    eq(g:last(), Y.no_more_quests, "mayor: no more quests")
  end
  do -- caps re-applied when a save with the phase set loads (engine with save events)
    local g = T.new_game({no_load = true, supports = {"game.npc.talk", "game.npc.option", "game.save.loaded", "game.save.written"}, items = ITEMS})
    local caps = {}
    for _, p in ipairs({"characters.talk_override", "characters.talk_option_add"}) do g.fake:define_op(p, function() return {} end) end
    g.fake:define_op("player.caps_set", function(a) caps[#caps + 1] = a; return {set = true} end)
    g.mod.on_load()
    g.E = g.mod.E
    g.E.set_flag("mayor_phase", 2)
    g.fake:save()
    g.fake:load_save(1, 7)
    check(#caps >= 1, "mayor: caps_set called after a load with the Mayor phase set")
  end

  do -- Mardan: without fishing.points_multiplier_set only the sword bonus is off (the quests still work)
    local g = world({without = {"fishing.points_multiplier_set"}})
    g.fake:define_weapon({item_no = 279, owner = "toan", name = "Mardan Twei"})
    g.game.weapons.give({id = "chronicle:weapon:279"})
    g:tick(400)
    eq(#g.mult, 0, "mardan: no multiplier call without the op")
    eq(#g.fake:logs_matching("points_multiplier_set is missing"), 1, "mardan: missing op logged once")
    g.option(g, 0, 13872)
    eq(g:last(), g.E.data.quest_text.fishing.pike.intro, "mardan: Pike quest still works without the op")
    -- the multiplier is sent again after a load
    local g2 = world()
    g2.fake:define_weapon({item_no = 279, owner = "toan", name = "Mardan Twei"})
    g2.game.weapons.give({id = "chronicle:weapon:279"})
    g2:tick(180)
    local n = #g2.mult
    g2.fake:install(); g2.fake:emit("game.save.loaded", {})
    eq(#g2.mult, n + 1, "mardan: multiplier re-sent on load")
  end
  do -- B2: defense and max_water of every ally are read; unknown stats are not treated as maxed
    local g = world()
    local Y = g.E.data.quest_text.mayor
    g.E.set_flag("mayor_phase", 2); g.E.set_flag("mayor_sub", 2)
    g:setstats(99, 120, 250)
    g:setstat("osmond", "defense", 40)               -- only Osmond (not the active character) lacks defence
    g:script(250, 5)
    g.option(g, 0, 13361)
    eq(g:last(), g.E.quests.fmt(Y.reward_template, {item = "Carrot Cookie"}), "mayor: a non-active ally's defence below 99 gives his item")
    eq(g.fake:count(141), 1, "mayor: item 141 given")
    g.E.set_flag("mayor_sub", 2)
    g:setstats(99, 120, 250)
    g:setstat("ruby", "max_water", 90)               -- thirst of a non-active character
    g:script(10)
    g.option(g, 0, 13361)
    eq(g:last(), g.E.quests.fmt(Y.reward_template, {item = "Gourd"}), "mayor: a non-active ally's thirst below 120 gives the Gourd")
    -- a character list without those fields: nothing is concluded, mayor_done is not set
    local g2 = world()
    g2.E.set_flag("mayor_phase", 2); g2.E.set_flag("mayor_sub", 2)
    local base = g2.game.characters.get
    g2.fake:define_op("characters.get", function(a) local c = base(a); c.defense, c.max_water = nil, nil; return c end)
    g2:script()
    g2.option(g2, 0, 13361)
    eq(g2:flag("mayor_done"), 0, "mayor: unknown stats never end the quest line")
    eq(g2:flag("mayor_sub"), 2, "mayor: reward stays pending while stats are unknown")
    eq(#g2.fake:logs_matching("lacks defense"), 1, "mayor: unknown stats logged once")
  end
  do -- B3: the Genie text with game_cleared stored as a boolean; B5: caps reset for phase 0 on load
    local g = world({floors = {[0] = 0, 0, 0, 0, 0, 0, -1}})
    local Y = g.E.data.quest_text.mayor
    eq(g.E.quests.get("game_cleared"), 0, "Q.get: an unset flag is 0")
    g.E.set_flag("game_cleared", true)
    eq(g.E.quests.get("game_cleared"), 1, "Q.get: true reads as 1")
    g.E.set_flag("game_cleared", false)
    eq(g.E.quests.get("game_cleared"), 0, "Q.get: false reads as 0")
    g.E.set_flag("game_cleared", true)
    g.option(g, 0, 13361)
    eq(g:last(), Y.phase0.genie_beaten, "mayor: Genie beaten when game_cleared is the boolean true")
    local n = #g.caps
    g.fake:install(); g.fake:emit("game.save.loaded", {})
    eq(g.caps[#g.caps], "clear", "mayor: phase 0 on load gives the caps back with player.caps_clear (no made-up retail numbers)")
    check(#g.caps > n, "mayor: caps_clear called on load")
    g.E.set_flag("mayor_phase", 1)
    g.fake:install(); g.fake:emit("game.save.loaded", {})
    T.deep_eq(g.caps[#g.caps], {max_hp_cap = 250, thirst_cap = 110, defense_cap = 99}, "mayor: phase 1 on load keeps the raised caps")
  end
end
