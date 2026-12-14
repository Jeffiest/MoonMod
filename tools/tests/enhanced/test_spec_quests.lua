-- Conformance tests for the side quests, written from the ORIGINAL C# only (DarkCloud-Enhanced, "Dark Cloud Improved
-- Version/"): SideQuestManager.cs, Dialogues.cs, TownCharacter.cs, Dungeon.cs, Resources/PNACH/A5C05C78.pnach.
-- Every label names the C# file:line it checks. Expected texts are converted from the C# strings by hand with the port's
-- language-file notation (^ -> \n, ¤ -> {page}, ´ -> ', Ť..Ō -> {name1}..{name6}); they do not come from the port's data.
--
-- Interface assumed (not from the C#; stated so failures can be told apart):
--   E20  event game.npc.talk {area, npc, talker} and game.npc.option {area, npc, option}; the reply is the `text` of the
--        last characters.talk_override {area, npc, text} call. npc = character id, or the NPC byte id in areas 14/23.
--   E21  event game.fish.caught {fish_id, size, area}; size is the native float, compared as floor(size*10) cm
--        (TownCharacter.cs:1471-1474); fishing.points_add {amount}; fishing.points_multiplier_set {multiplier, except}; fishing.visible_set.
--   E22  player.caps_set {max_hp_cap, thirst_cap, defense_cap}.   E23  items.storage -> {items, weapons, attachments}; items.attachments_bag -> {attachments}.
--   characters.get(id) returning defense and max_water as well (for the Mayor's caps check).
--   dungeons.list -> {native_id, deepest_floor_reached} with -1 = locked (stands in for the bytes at 0x21CDD80B..11).
--   Randomness through E.rng.next(a, b) with C# Random.Next semantics (core.lua); the tests replace it with a script.
--   Monster kills: game.enemy_defeated in a dungeon whose monster's native_model_id is the quest's enemy id
--        (Dungeon.cs:489 compares the enemy byte at +0x1E with the stored id).
--   Port flag names used where the C# state is set by code outside town (Dungeon.cs): cheats_used, samba_done, mayor_sub.
return function(T)
  local check, eq, deq = T.check, T.eq, T.deep_eq

  local ITEMS = {}
  for n = 0, 400 do ITEMS[n] = "Item " .. n end

  local function world(o)
    o = o or {}
    local g = T.new_game({no_load = true, items = ITEMS, party_size = o.party_size,
                          supports = {"game.npc.talk", "game.npc.option", "game.fish.caught"}})
    local f = g.fake
    g.over, g.options, g.points, g.weights, g.visible, g.caps = {}, {}, {}, {}, {}, {}
    g.storage = {items = {}, weapons = {}, attachments = {}}
    g.attach = {}
    g.floors = o.floors or {[0] = 3, 3, 3, 3, -1, -1, -1}
    g.stats = {}
    f:engine_ops({"characters.talk_override", "characters.talk_option_add", "fishing.points_add", "fishing.points_multiplier_set",
                  "dungeons.limit_zone_set", "fishing.visible_set", "player.caps_set", "player.caps_clear"}, {
      ["characters.talk_override"] = function(a) g.over[#g.over + 1] = a end,
      ["characters.talk_option_add"] = function(a) g.options[#g.options + 1] = a end,
      ["fishing.points_add"] = function(a) g.points[#g.points + 1] = a.amount end,
      ["fishing.points_multiplier_set"] = function(a) g.weights[#g.weights + 1] = a end,
      ["fishing.visible_set"] = function(a) g.visible[#g.visible + 1] = a end,
      ["player.caps_set"] = function(a) g.caps[#g.caps + 1] = a end,
      ["player.caps_clear"] = function() g.caps[#g.caps + 1] = "clear" end,
    })
    f:define_op("items.storage", function() return g.storage end)
    f:define_op("dungeons.list", function()
      local out = {}
      for id = 0, 6 do out[#out + 1] = {native_id = id, deepest_floor_reached = g.floors[id]} end
      return out
    end)
    -- the engine's items.owned never lists attachments; the bag's come from items.attachments_bag
    f:define_op("items.attachments_bag", function()
      local out = {}
      for i, no in ipairs(g.attach) do out[i] = {slot = i, id = "chronicle:item:" .. no, item_no = no} end
      return {attachments = out}
    end)
    g.mod.on_load()
    g.E = g.mod.E
    g.rolls, g.queue = {}, {}
    g.E.rng.next = function(a, b)
      g.rolls[#g.rolls + 1] = {a, b}
      local v = table.remove(g.queue, 1)
      if v == nil then if b == nil then return 0 end return a end
      return v
    end
    function g.script(_, ...) g.queue = {...}; g.rolls = {} end
    local last_area = nil
    local function at(area, talker)
      f.s.area_id = area
      f.s.town_active = talker or "toan"
      if last_area ~= nil and last_area ~= area then
        g:emit("game.world.location_changed", {area_id = area, context = "georama", previous = {area_id = last_area}})
      end
      last_area = area
    end
    function g.talk(_, area, npc, talker) at(area, talker); g:emit("game.npc.talk", {area = area, npc = npc, talker = talker or "toan"}) end
    function g.ask(_, area, npc, talker)
      at(area, talker)
      g:emit("game.npc.option", {area = area, npc = npc, option = "Do you have any sidequests?", talker = talker or "toan"})
    end
    function g.last(_) return g.over[#g.over] and g.over[#g.over].text end
    -- entering a floor: scene change plus the floor-built event (assumed: game.dungeon.generated {dungeon_id, floor_id, back_floor})
    function g.dungeon(_, d, fl)
      f:enter_dungeon(d, fl)
      g:emit("game.dungeon.generated", {dungeon_id = d, floor_id = fl, back_floor = false})
      g:tick(2)
    end
    function g.catch(_, id, size, area) g:emit("game.fish.caught", {fish_id = id, size = size or 5.0, area = area}) end
    return g
  end
  local function no_errors(g, what) eq(#g.fake:error_logs(), 0, what .. ": no error logged" .. (g.fake:error_logs()[1] and (" (" .. g.fake:error_logs()[1].message .. ")") or "")) end

  -- ======================================================================================================================
  -- TQ-18 Monster slaying quests
  -- ======================================================================================================================
  local DONE = "Well done, you completed it!\nHere's your reward: a Powerup Powder!"          -- SideQuestManager.cs:117
  local function assign(n, enemy, dng) return "Your quest is to defeat at least\n" .. n .. " " .. enemy .. " in " .. dng .. ".\nGood luck!" end
  local function still(enemy, dng, n) return "You're still on the quest to defeat\n" .. enemy .. " in " .. dng .. ",\njust " .. n .. " left!" end

  do
    local g = world()                                    -- dungeons 0-3 unlocked
    g:script()
    g:ask(0, 12592)
    eq(g:last(), "Prove me your true strength!\nI can assign you some\nMonster Slaying quests.{page}The Monster Slayer quests are\ntasks to kill a random amount\nof random enemies in any dungeon\nyou have unlocked.{page}Talk to me again to get your first quest!",
       "Macho first talk: intro (SideQuestManager.cs:122; first-talk flag set TownCharacter.cs:1121)")
    eq(#g.rolls, 0, "Macho intro rolls nothing (SideQuestManager.cs:120-123)")
    g:script(2, 3, 11)
    g:ask(0, 12592)
    eq(g:last(), assign(11, "Pirate's Chariots", "Shipwreck"), "Macho assigns kills/enemy/dungeon (SideQuestManager.cs:107, 680-684)")
    deq(g.rolls, {{0, 4}, {0, 4}, {8, 19}}, "monster rolls: Next(0, 4 unlocked dungeons), Next(0,4), Next(8,19) (SideQuestManager.cs:660, 679, 723)")
    g:script()
    g:ask(0, 12592)
    eq(g:last(), still("Pirate's Chariots", "Shipwreck", 11), "Macho repeats the quest, no re-roll (SideQuestManager.cs:113)")
    eq(#g.rolls, 0, "an active quest rolls nothing (SideQuestManager.cs:109-114)")

    -- kills in the dungeon (Dungeon.cs:483-503)
    g:dungeon(2, 3)
    for i = 1, 10 do g.fake:kill_monster(g.fake:spawn_monster({native_model_id = 25, kind = 25})) end
    g.fake:kill_monster(g.fake:spawn_monster({native_model_id = 24, kind = 24}))
    g.fake:enter_town()
    g:ask(0, 12592)
    eq(g:last(), still("Pirate's Chariots", "Shipwreck", 1), "10 of 11 Pirate's Chariots killed, other enemies do not count (Dungeon.cs:489-494)")
    g:dungeon(2, 4)
    local boxes_before = #g.fake:notices() + #g.fake:boxes()
    g.fake:kill_monster(g.fake:spawn_monster({native_model_id = 25, kind = 25}))
    local saw = false
    for _, m in ipairs(g.fake:notices()) do if m:find("You completed Macho's quest!", 1, true) then saw = true end end
    for _, b in ipairs(g.fake:boxes()) do if b.text:find("You completed Macho's quest!", 1, true) then saw = true end end
    check(saw and #g.fake:notices() + #g.fake:boxes() > boxes_before, "last kill shows \"You completed Macho's quest! Well done!\" (Dungeon.cs:499)")
    g.fake:enter_town()
    g:ask(0, 12592)
    eq(g:last(), DONE, "Macho completed: reward line (SideQuestManager.cs:117)")
    eq(g.fake:count(178), 1, "reward is one Powerup Powder 178 (SideQuestManager.cs:884-893, TownCharacter.cs:1114)")
    -- next talk generates a new quest; the stale enemy id 25 of Macho's finished quest still counts as a duplicate
    g:script(2, 3, 2, 0, 9)
    g:ask(0, 12592)
    eq(g:last(), assign(9, "Gunnys", "Shipwreck"), "after the reward the next talk assigns a new quest (TownCharacter.cs:1110)")
    eq(#g.rolls, 5, "a finished quest's stored enemy id (25) still blocks a repeat: rerolled (SideQuestManager.cs:702 reads 0x21CE4406 regardless of progress)")
    eq(g.fake:count(178), 1, "no second Powerup Powder on assigning")
    no_errors(g, "monster quest flow")
  end

  do -- first-quest rule: Dashers forced while no monster quest has ever been completed
    local g = world()
    g:ask(0, 12592)
    g:script(0, 3, 8)
    g:ask(0, 12592)
    eq(g:last(), assign(8, "Dashers", "Divine Beast Cave"), "first quest in the Cave is forced to Dashers (SideQuestManager.cs:665-669)")
    deq(g.rolls, {{0, 4}, {0, 4}, {8, 19}}, "the enemy roll is still drawn, then overridden (SideQuestManager.cs:664)")
    -- a quest elsewhere is not forced
    g:ask(1, 13618)
    eq(g:last(), "I might be a cook, but I'm also\na hunter, and I respect those\nwho can fight.{page}That being said, I can assign you\nsome Monster Slaying quests.", "Gob intro (SideQuestManager.cs:149)")
    g:script(3, 0, 18)
    g:ask(1, 13618)
    eq(g:last(), assign(18, "Golems", "Sun & Moon Temple"), "Gob: Sun & Moon Golems x18, 18 is the top of Next(8,19) (SideQuestManager.cs:7,11,723)")
    -- complete Macho's (Dashers, id 6) quest, then the Cave is no longer forced
    g:dungeon(0, 1)
    for i = 1, 8 do g.fake:kill_monster(g.fake:spawn_monster({native_model_id = 6, kind = 6})) end
    g.fake:enter_town()
    g:ask(0, 12592)
    eq(g:last(), DONE, "Dashers x8 completes Macho's quest")
    g:ask(2, 13108)
    eq(g:last(), "A message from King:\nTo gain more reputation for the\nelections, we need to show that we\ncan be strong.{page}How about you kill some evil monsters\nand let us take the credit?{page}I can assign you Monster Slaying quests.", "Jake intro (SideQuestManager.cs:176)")
    g:script(0, 3, 10)
    g:ask(2, 13108)
    eq(g:last(), assign(10, "Dragons", "Divine Beast Cave"), "after a completed monster quest the Cave rolls freely: Dragons (SideQuestManager.cs:665, 893-896)")
    g:ask(3, 14388)
    eq(g:last(), "To survive against the fearful\nenemies in your travels, you can\nalways use some training.{page}I can assign you some Monster Slaying\nquests.", "Chief Bonka intro (SideQuestManager.cs:203)")
    g:script(5, 1, 12)
    g:ask(3, 14388)
    eq(g:last(), assign(12, "Jokers", "Gallery of Time"), "Bonka: Gallery of Time Jokers (SideQuestManager.cs:13, 25)")
    g:dungeon(5, 2)
    for i = 1, 12 do g.fake:kill_monster(g.fake:spawn_monster({native_model_id = 48, kind = 48})) end
    local saw = false
    for _, m in ipairs(g.fake:notices()) do if m:find("You completed Chief Bonka's quest!", 1, true) then saw = true end end
    for _, b in ipairs(g.fake:boxes()) do if b.text:find("You completed Chief Bonka's quest!", 1, true) then saw = true end end
    check(saw, "Bonka popup \"You completed Chief Bonka's quest!\" (Dungeon.cs:557)")
    no_errors(g, "first-quest rule")
  end

  do -- dungeon count: up to six unlocked, Demon Shaft never
    local g = world({floors = {[0] = 3, 3, 3, 3, 3, 3, 10}})
    g:ask(0, 12592)
    g:script(5, 3, 8)
    g:ask(0, 12592)
    eq(g.rolls[1] and g.rolls[1][2], 6, "all seven unlocked: dungeon roll is Next(0,6), the Demon Shaft slot is never counted (SideQuestManager.cs:645-656, 660)")
    eq(g:last(), assign(8, "Alexanders", "Gallery of Time"), "dungeon 5 Alexanders (SideQuestManager.cs:13, 25)")
    local g1 = world({floors = {[0] = 3, -1, -1, -1, -1, -1, -1}})
    g1:ask(0, 12592)
    g1:script(0, 2, 8)
    g1:ask(0, 12592)
    eq(g1.rolls[1] and g1.rolls[1][2], 1, "only the Cave unlocked: Next(0,1) (SideQuestManager.cs:645-656)")
    local g2 = world({floors = {[0] = 3, 3, -1, 3, -1, -1, -1}})
    g2:ask(0, 12592)
    g2:script(1, 2, 8)
    g2:ask(0, 12592)
    eq(g2.rolls[1] and g2.rolls[1][2], 2, "the count stops at the first locked dungeon (SideQuestManager.cs:647-654 break)")
  end

  do -- 50 duplicate retries then the duplicate is accepted
    local g = world({floors = {[0] = 3, -1, -1, -1, -1, -1, -1}})
    g:ask(0, 12592); g:script(0, 1, 8); g:ask(0, 12592)          -- Macho: Dashers (6)
    g:ask(1, 13618)
    local q = {}
    for i = 1, 51 do q[#q + 1] = 0; q[#q + 1] = 1 end
    q[#q + 1] = 13
    g:script(table.unpack(q))
    g:ask(1, 13618)
    eq(g:last(), assign(13, "Dashers", "Divine Beast Cave"), "after 51 duplicate draws the duplicate quest is given (SideQuestManager.cs:702-719)")
    eq(#g.rolls, 103, "51 dungeon+enemy draws then the kills draw (retries > 50 gives up, SideQuestManager.cs:713)")
    -- a duplicate only against one of the 4 monster quests: Gob's own enemy changes nothing for the next
    no_errors(g, "retries")
  end

  do -- duplicate reroll
    local g = world()
    g:ask(0, 12592); g:script(0, 0, 8); g:ask(0, 12592)          -- Macho: Dashers (forced, id 6)
    g:ask(1, 13618)
    g:script(0, 2, 1, 2, 14)
    g:ask(1, 13618)
    eq(g:last(), assign(14, "Mimics", "Wise Owl Forest"), "Gob: a roll equal to Macho's enemy id is rerolled (SideQuestManager.cs:702-707)")
    deq(g.rolls, {{0, 4}, {0, 4}, {0, 4}, {0, 4}, {8, 19}}, "reroll draws dungeon and enemy again, kills once at the end")
  end

  -- ======================================================================================================================
  -- TQ-19 / TQ-20 Fishing quests
  -- ======================================================================================================================
  local function fq_points(g) return g.points[#g.points] end
  local function nicely(n) return "Nicely done!\nHere's your reward: " .. n .. " Fishing Points!" end    -- SideQuestManager.cs:252

  do -- Pike
    local g = world()
    g:ask(0, 13872)
    eq(g:last(), "Oh, I bet you can already guess what\nI have in store for you.{page}That's right, Fishing Quests!{page}There are 2 types of fishing quests,\nand whenever you talk to me,\nI can assign you one of them.{page}I hope you like fishing!", "Pike intro (SideQuestManager.cs:257)")
    g:script(49, 2, 2)
    g:ask(0, 13872)
    eq(g:last(), "Your quest is to catch\n2 Nonkies at the Norune Pond.\nGood luck!", "Pike type 0: whichQuest 49 < 50 (SideQuestManager.cs:214-220)")
    deq(g.rolls, {{100}, {0, 4}, {2, 3}}, "Pike type 0 rolls Next(100), Next(0,4), Next(2,3) (SideQuestManager.cs:214, 912, 915)")
    g:catch(7, 5.0, 0)
    g:catch(2, 5.0, 1)
    g:ask(0, 13872)
    eq(g:last(), "You're still on the quest to catch\nNonkies at the Norune Pond,\njust 2 left!", "another fish or another area does not count (TownCharacter.cs:1456-1460, area 0 only)")
    g:catch(2, 5.0, 0)
    g:ask(0, 13872)
    eq(g:last(), "You're still on the quest to catch\nNonkies at the Norune Pond,\njust 1 left!", "one left (SideQuestManager.cs:234)")
    g:catch(2, 5.0, 0)
    g:script(40)
    g:ask(0, 13872)
    eq(g:last(), nicely(80), "Pike reward 40 x 2 (SideQuestManager.cs:1106-1110, 252)")
    deq(g.rolls, {{35, 66}}, "Pike reward Next(35,66) (SideQuestManager.cs:1108)")
    deq(g.points, {80}, "80 Fishing Points added once (SideQuestManager.cs:1155-1161, TownCharacter.cs:1180)")
    -- type 1 (size window)
    g:script(50, 100)
    g:ask(0, 13872)
    eq(g:last(), "Your quest is to catch any fish\nof a size from 100 cm to 105 cm\nat the Norune Pond.\nGood luck!", "Pike type 1 at whichQuest 50, window +5 (SideQuestManager.cs:223-226, 1009-1013)")
    deq(g.rolls, {{100}, {80, 141}}, "Pike size Next(80,141) (SideQuestManager.cs:1009)")
    g:ask(0, 13872)
    eq(g:last(), "You're still on the quest to catch any\nfish of a size from 100 cm to 105 cm\nat the Norune Pond.\nGood luck!", "Pike type 1 repeat (SideQuestManager.cs:239)")
    g:catch(1, 9.99, 0)
    g:catch(1, 10.6, 0)
    g:ask(0, 13872)
    check(g:last():find("You're still on the quest", 1, true) ~= nil, "99 cm and 106 cm are outside 100-105 (floor(size*10), TownCharacter.cs:1471-1476)")
    g:catch(1, 10.59, 0)
    g:script(90)
    g:ask(0, 13872)
    eq(g:last(), nicely(90), "105 cm (inclusive max) completes; reward Next(max-30,max) + 0 at Norune (SideQuestManager.cs:1137-1139)")
    deq(g.rolls, {{75, 105}}, "type 1 reward roll Next(75,105) (SideQuestManager.cs:1137)")
    no_errors(g, "Pike")
  end

  do -- Pao
    local g = world()
    g:ask(1, 13362)
    eq(g:last(), "Show me your hunting skills!{page}Wait, you don't hunt anything?{page}Well, I guess fishing could count\nas hunting. I can give you some\nFishing Quests.{page}Keep in mind that there are two\nfishing locations here!", "Pao intro (SideQuestManager.cs:336)")
    g:script(70, 10, 3, 1, 2)
    g:ask(1, 13362)
    eq(g:last(), "Your quest is to catch\n2 Nonkies at the\nMatataki Waterfall. Good luck!", "Pao waterfall: Mardan rerolled once to Nonkies (SideQuestManager.cs:935-940, 281)")
    deq(g.rolls, {{100}, {100}, {0, 5}, {0, 5}, {2, 3}}, "Pao rolls location Next(100) first, then type, fish, reroll, count (SideQuestManager.cs:268-269, 935-948)")
    g:catch(2, 5.0, 1); g:catch(2, 5.0, 1)
    g:script(43)
    g:ask(1, 13362)
    eq(g:last(), nicely(86), "Pao reward Next(43,74) x 2 (SideQuestManager.cs:1112-1116)")
    deq(g.rolls, {{43, 74}}, "Pao reward roll")
    g:script(70, 10, 4, 3)
    g:ask(1, 13362)
    eq(g:last(), "Your quest is to catch\n1 Mardan Garayan at the\nMatataki Waterfall. Good luck!", "a reroll landing on Mardan keeps it, count 1 (SideQuestManager.cs:937-947)")
    deq(g.rolls, {{100}, {100}, {0, 5}, {0, 5}}, "no count roll for Mardan/Baron at the waterfall (SideQuestManager.cs:943-945)")
    g:catch(5, 5.0, 1)
    g:script(73)
    g:ask(1, 13362)
    eq(g:last(), nicely(146), "Mardan reward doubled: 73 x 1 x 2 (SideQuestManager.cs:1117-1120)")
    g:script(10, 10, 0, 2)
    g:ask(1, 13362)
    eq(g:last(), "Your quest is to catch\n2 Baku Bakus anywhere in\nMatataki Village. Good luck!", "pond Baku Baku is 'anywhere in Matataki' (SideQuestManager.cs:918-931, 285)")
    g:ask(1, 13362)
    eq(g:last(), "You're still on the quest to catch\nBaku Bakus anywhere in Matataki\nVillage, just 2 left!", "repeat text for location 2 (SideQuestManager.cs:311)")
    g:catch(4, 5.0, 1); g:catch(4, 5.0, 1)
    g:script(50)
    g:ask(1, 13362)
    eq(g:last(), nicely(100), "Baku Baku reward not doubled")
    g:script(10, 10, 2, 2)
    g:ask(1, 13362)
    eq(g:last(), "Your quest is to catch\n2 Tartons at the\nMatataki Pond. Good luck!", "pond Tartons (SideQuestManager.cs:15, 277)")
    g:catch(10, 5.0, 1); g:catch(10, 5.0, 1)
    g:script(43); g:ask(1, 13362)
    g:script(80, 50, 120)
    g:ask(1, 13362)
    eq(g:last(), "Your quest is to catch any fish\nof a size from 120 cm to 125 cm\nanywhere in Matataki Village.\nGood luck!", "Pao type 1: 80-140 +5 (SideQuestManager.cs:1015-1019, 292)")
    deq(g.rolls, {{100}, {100}, {80, 141}}, "Pao type 1 rolls")
    g:catch(9, 12.5, 1)
    g:script(100)
    g:ask(1, 13362)
    eq(g:last(), nicely(110), "Pao size reward Next(95,125) + 10 (SideQuestManager.cs:1137-1142)")
    deq(g.rolls, {{95, 125}}, "Pao size reward roll")
    no_errors(g, "Pao")
  end

  do -- Sam: Queens Sea only, 3-quest special reward
    local g = world()
    g:ask(2, 13363)
    eq(g:last(), "Fighting monsters in the dungeons\nmust be exhausting.{page}Why don't you relax with\nsome Fishing Quests?{page}Talk to me for Fishing Quests...\noh by the way, I also have\na special reward!", "Sam intro (SideQuestManager.cs:438)")
    g:script(10, 4, 2)
    g:ask(2, 13363)
    eq(g:last(), "Your quest is to catch\n2 Hamahamas at the Queens Sea.{page}Additionally, if you can complete\n3 more quests for me, I'll give\nyou a special reward!", "Sam type 0 with 3 quests to go (SideQuestManager.cs:355-358)")
    deq(g.rolls, {{100}, {0, 5}, {2, 3}}, "Sam rolls (SideQuestManager.cs:349, 962-965)")
    g:catch(13, 5.0, 2); g:catch(13, 5.0, 2)
    g:ask(2, 13363)
    eq(g:last(), "You're still on the quest to catch\nHamahamas at the Queens Sea,\njust 2 left!{page}Additionally, if you can complete\n3 more quests for me, I'll give\nyou a special reward!", "catches in Queens town (area 2) do not count; only the Queens Sea, area 19 (TownCharacter.cs:1622-1700)")
    g:catch(13, 5.0, 19); g:catch(13, 5.0, 19)
    g:script(60)
    g:ask(2, 13363)
    eq(g:last(), "Nicely done!\nHere's your reward: 120 Fishing Points!{page}If you can complete 2 more quests for\nme, I'll give you a special reward!", "Sam reward with 2 to go (counter raised on completion, TownCharacter.cs:1681-1686; SideQuestManager.cs:425-428)")
    deq(g.rolls, {{51, 82}}, "Sam reward Next(51,82) (SideQuestManager.cs:1124)")
    g:script(50, 120)
    g:ask(2, 13363)
    eq(g:last(), "Your quest is to catch any fish\nof a size from 120 cm to 130 cm\nat the Queens Sea.{page}Additionally, if you can complete\n2 more quests for me, I'll give\nyou a special reward!", "Sam type 1: 90-160 +10 (SideQuestManager.cs:1021-1025, 369-372)")
    deq(g.rolls, {{100}, {90, 161}}, "Sam size roll Next(90,161)")
    g:catch(3, 13.09, 19)
    g:script(110)
    g:ask(2, 13363)
    eq(g:last(), "Nicely done!\nHere's your reward: 130 Fishing Points!{page}If you can complete 1 more quests for\nme, I'll give you a special reward!", "Sam size reward Next(100,130) + 20 (SideQuestManager.cs:1143-1146)")
    deq(g.rolls, {{100, 130}}, "Sam size reward roll")
    g:script(10, 0, 2)
    g:ask(2, 13363)
    g:catch(0, 5.0, 19); g:catch(0, 5.0, 19)
    g:script(51)
    g:ask(2, 13363)
    eq(g:last(), "Awesome,\nyou completed 3 quests for me!{page}As a special reward, you can now\nsee the fish at the Queens Sea!\nCool, right?{page}I'll also give the regular quest\nreward: here's 102 fishing points!", "third quest: special reward text (SideQuestManager.cs:420-424)")
    eq(fq_points(g), 102, "and the regular points (51 x 2)")
    local vis = false
    for _, v in ipairs(g.visible) do if v.visible == true and (v.area == nil or v.area == 19) then vis = true end end
    check(vis, "fish become visible at the Queens Sea (TownCharacter.cs:1155-1158, 1730-1733)")
    g:script(10, 0, 2)
    g:ask(2, 13363)
    eq(g:last(), "Your quest is to catch\n2 Bobos at the Queens Sea.\nGood luck!", "after three quests no hint (SideQuestManager.cs:360-363)")
    no_errors(g, "Sam")
  end

  do -- Devia
    local g = world()
    g:ask(3, 13109)
    eq(g:last(), "I heard some tourists like to fish at\nthe Oasis, since you can apparently\nfind rare fish in there.{page}And speaking of fishing... would you\nlike some Fishing Quests?", "Devia intro (SideQuestManager.cs:492)")
    g:script(10, 3, 3, 2)
    g:ask(3, 13109)
    eq(g:last(), "Your quest is to catch\n2 Mardan Garayans at the Oasis.\nGood luck!", "Oasis Mardan after its one reroll: count Next(1,3) can be 2 (SideQuestManager.cs:969-978)")
    deq(g.rolls, {{100}, {0, 5}, {0, 5}, {1, 3}}, "Devia Mardan rolls Next(100), Next(0,5), Next(0,5), Next(1,3)")
    g:catch(5, 5.0, 3); g:catch(5, 5.0, 3)
    g:script(60)
    g:ask(3, 13109)
    eq(g:last(), nicely(120), "Devia reward Next(60,91) x 2 (SideQuestManager.cs:1128-1132)")
    deq(g.rolls, {{60, 91}}, "Devia reward roll")
    g:script(10, 4, 4)
    g:ask(3, 13109)
    eq(g:last(), "Your quest is to catch\n1 Baron Garayan at the Oasis.\nGood luck!", "Oasis Baron count 1 without a roll (SideQuestManager.cs:980-983)")
    deq(g.rolls, {{100}, {0, 5}, {0, 5}}, "Baron: no count roll")
    g:catch(17, 5.0, 3)
    g:script(90); g:ask(3, 13109)
    eq(g:last(), nicely(90), "Baron 90 x 1, not doubled at Devia (SideQuestManager.cs:1128-1132)")
    g:script(10, 0, 2)
    g:ask(3, 13109)
    eq(g:last(), "Your quest is to catch\n2 Negies at the Oasis.\nGood luck!", "Oasis Negies x2")
    g:catch(14, 5.0, 3); g:catch(14, 5.0, 3)
    g:script(60); g:ask(3, 13109)
    g:script(99, 180)
    g:ask(3, 13109)
    eq(g:last(), "Your quest is to catch any fish\nof a size from 180 cm to 185 cm\nat the Oasis.\nGood luck!", "Devia type 1: 100-180 +5 (SideQuestManager.cs:1027-1031, 461)")
    deq(g.rolls, {{100}, {100, 181}}, "Devia size roll Next(100,181)")
    g:catch(16, 18.5, 3)
    g:script(155)
    g:ask(3, 13109)
    eq(g:last(), nicely(185), "Devia size reward Next(155,185) + 30 (SideQuestManager.cs:1147-1150)")
    deq(g.rolls, {{155, 185}}, "Devia size reward roll")
    no_errors(g, "Devia")
  end

  do -- Mardan swords at fishing start (TownCharacter.cs:1848-1875, 1412-1438)
    for _, c in ipairs({{278, 2}, {279, 3}, {280, 5}}) do
      local g = world()
      g.fake:define_weapon({item_no = 258, owner = "toan", name = "Dagger"})
      g.fake:define_weapon({item_no = c[1], owner = "toan", name = "Mardan " .. c[1]})
      g.game.weapons.give({id = "chronicle:weapon:258"})
      g.game.weapons.give({id = "chronicle:weapon:" .. c[1]})
      g.game.weapons.equip({id = "chronicle:weapon:" .. c[1], character = "toan"})
      g.fake.s.area_id = 0
      g:tick(400)
      local w = g.weights[#g.weights]
      check(w ~= nil and w.multiplier == c[2], "weapon " .. c[1] .. " equipped multiplies fish fishing points by " .. c[2] .. " (TownCharacter.cs:1853-1869)")
      deq(w and w.except, {5, 17}, "Mardan (5) and Baron (17) are not multiplied (TownCharacter.cs:1416-1419)")
    end
    local g = world()
    g.fake:define_weapon({item_no = 258, owner = "toan", name = "Dagger"})
    g.fake:define_weapon({item_no = 280, owner = "toan", name = "Arise Mardan"})
    g.game.weapons.give({id = "chronicle:weapon:258"})
    g.game.weapons.give({id = "chronicle:weapon:280"})       -- owned, not equipped
    g:tick(400)
    local w = g.weights[#g.weights]
    check(w == nil or w.multiplier == nil or w.multiplier == 1, "an owned but unequipped Mardan does nothing: Toan's equipped weapon slot is read (TownCharacter.cs:1850-1851)")
  end

  -- ======================================================================================================================
  -- TQ-21 Rumours, TQ-23 replies
  -- ======================================================================================================================
  do
    local g = world()
    local R = {
      {0, 13360, 171, "laura", "I heard some whispers that if\nyou venture to the backfloors in the\nDivine Beast Cave, you might\ncome across a rare item.{page}Apparently it's a some\nkind of powder.",
       "Did you find that rare item yet?\nApparently it can be found somewhere in\nthe backfloors of Divine Beast Cave.",
       "Oh, you found it? Great!\nIt's a medusa powder?{page}You ask me how to use it?\nSorry, I don't know what it is.", "SideQuestManager.cs:501-513"},
      {1, 12594, 173, "ro", "One of the Wise Owl Forest's owls\ntold me that somewhere deep at the\nbacksides of the Forest, you can\nfind some mysterious item.{page}It's said to be an ancient item, and\nof which purpose had never been\nable to be fulfilled.",
       "Have you found the ancient item yet?\nIt's said to be somewhere at the\nbackfloors of Wise Owl Forest.",
       "You have acquired the ancient item?\nYou say it's a warp powder?{page}Hmmm, something like that sounds too\npowerful, maybe that's why it hasn't\nbeen able to show its potential.", "SideQuestManager.cs:522-534"},
      {2, 12852, 243, "phil", "There are some more details I\ndidn't tell you about the Queen.{page}It's rumoured that when she sank\nto the bottom of the Shipwreck,\nher wedding ring got lost.{page}The ring might still be somewhere\ndeep in the Shipwreck. Do you\nthink you can find it?",
       "The Queen's wedding ring could\nbe hiding somewhere at the backside\nof Shipwreck. Good luck searching!",
       "You found the Queen's wedding ring?\nI see, so the rumours were true!\nInteresting.{page}You can keep the ring, who knows\nwhere you might need it\nin your adventure.", "SideQuestManager.cs:543-555"},
      {3, 12341, 172, "zabo", "A long time ago, there used to be\nthis rare and mysterious yellow\npowder, and no, I'm not talking\nabout repair powder.{page}The true details of this powder are\nunknown, but the ancients might have\nleft one at the dark side of\nthe Sun & Moon Temple.",
       "Did you find the powder yet?\nThere might still be one somewhere at\nthe dark side of Sun & Moon Temple.",
       "I see that you have found the\nmysterious powder. I believe the\nancients used to call it\na Hardening Powder.{page}I wish we knew more about it.", "SideQuestManager.cs:564-576"},
    }
    for i, r in ipairs(R) do
      g:ask(r[1], r[2])
      eq(g:last(), r[5], r[4] .. ": first talk is the rumour (" .. r[8] .. ")")
      g:ask(r[1], r[2])
      eq(g:last(), r[6], r[4] .. ": after the rumour flag, item not found (" .. r[8] .. "; flag TownCharacter.cs:1263-1290)")
      if i % 2 == 1 then g.game.items.give({id = r[3]}) else g.storage.items[#g.storage.items + 1] = r[3] end
      g:ask(r[1], r[2])
      eq(g:last(), r[7], r[4] .. ": item " .. r[3] .. (i % 2 == 1 and " in the bag" or " in storage") .. " (SideQuestManager.cs:1163-1191)")
    end
    -- King: lamp in the bag only
    g.storage.items[#g.storage.items + 1] = 241
    g:ask(2, 13107)
    eq(g:last(), "I don't need you to do sidequests,\nthose are for my henchmen.", "King: a lamp in storage does not count, bag only (Dialogues.cs:716, CheckItemQuestReward(241,true,false))")
    g.game.items.give({id = 241})
    g:ask(2, 13107)
    eq(g:last(), "What do you want?{page}Wait... that lamp...{page}...that cursed lamp...{page}NO! Get it away from me!", "King: Magical Lamp in the bag (Dialogues.cs:719)")
    -- flavour and default replies
    g:ask(0, 12849); eq(g:last(), "I needed your help earlier,\nbut I'm okay now.{page}You see, I slipped on this\npink thing which made me all\nslow and slimey.{page}Well, I survived from that disaster.", "Claude 12849 (Dialogues.cs:536)")
    g:ask(0, 14640); eq(g:last(), "Did you buy bombs from Gaffer's shop?\nPlease be careful {name1},\nI just want you to come home safely.", "Paige 14640 to Toan (Dialogues.cs:540-543)")
    g:ask(0, 14640, "goro"); eq(g:last(), "Sorry, I don't have any quests currently.", "Paige to an ally: default (Dialogues.cs:544-547)")
    g:ask(1, 14386); eq(g:last(), "I wish you happened to be there.{page}One day I accidentally ventured\ntoo deep into the forest and\nwas surronded by monsters.{page}Luckily, I had this red pouch which\nallowed me to get back to safety.", "Matataki 14386 (Dialogues.cs:633)")
    g:ask(1, 13106); eq(g:last(), "Unless I was made of Gilda, I wouldn't\nbuy fish bait from Mr. Mustache.\nWith the right weapon, you can find\nplenty of bait in the forest.", "Matataki 13106 (Dialogues.cs:637)")
    g:ask(2, 13364); eq(g:last(), "There was a large fight a while ago.{page}I almost wanted to call you for help.\nThere was this thief who suddenly\ntook a sip of something and\nbecame more powerful.{page}Thanks to the strength of Macho\nBrothers's bloodline, I was able\nto deal with him myself.", "Queens 13364 (Dialogues.cs:728)")
    g:ask(3, 13877); eq(g:last(), "How about you get me out of here?{page}I wish I had something to\nblow up this darn door.{page}Oh wait, I probably shouldn't\nbe in the cell then.", "Gron 13877 (Dialogues.cs:815)")
    g:ask(0, 13104); eq(g:last(), "Sorry, I don't have any quests currently.", "Gina 13104: default (Dialogues.cs:546)")
    g:ask(3, 13876, "xiao"); eq(g:last(), "Sorry, I don't have any quests currently.", "Jibubu to an ally: default (Dialogues.cs:819)")
    no_errors(g, "rumours")
  end

  -- ======================================================================================================================
  -- TQ-13 Pickle
  -- ======================================================================================================================
  local P_ITEMS = {132, 133, 134, 135, 145, 146, 147, 148, 149, 150, 151, 152, 153, 154, 155, 159, 160, 161, 162, 163, 164, 165, 166, 167, 168, 169, 170, 174, 175, 176, 177, 178, 181, 183, 185, 186, 187, 188, 189, 190, 192, 193, 197, 199, 224, 225, 226, 227, 228, 229, 230, 231, 235, 245, 246, 247, 253}   -- Dialogues.cs:168
  local P_ATT = {81, 82, 83, 84, 85, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120}  -- Dialogues.cs:167
  local P_ULT = {{280, "toan"}, {295, "toan"}, {296, "toan"}, {297, "toan"}, {298, "toan"}, {312, "xiao"}, {313, "xiao"}, {324, "goro"}, {329, "goro"}, {341, "ruby"}, {345, "ruby"}, {356, "ungaga"}, {357, "ungaga"}, {372, "osmond"}, {373, "osmond"}}  -- Dialogues.cs:169
  local P_SEC = {171, 172, 173, 191, 233, 234, 241, 243}                                       -- Dialogues.cs:170
  local P_INTRO = "Hey there, wanderer! Would you like\nto know your collection progress?\nWhenever you talk to me, I'll check\nyour obtained items and weapons.{page}You need to be either carrying them\nor have them in your storage.{page}Can you make it to the 100% collection?\nIt won't be easy, but if you commit\nto it, you can achieve anything!\nGood luck!"  -- Dialogues.cs:2253
  local P_NOT = "Hmm, seems like you don't have\n100% collection yet. Don't worry,\nit's a massive achievement to reach!{page}Keep in mind that all quest items and\ncharacter stat-boosting items are not\npart of the collection.\nGood luck!"   -- Dialogues.cs:905
  local P_WOW = "WOW! Congratulations,\nyou've actually done it!\nYou collected everything!{page}As a present, have this old key.\nYou should totally try\nif you can use it somewhere!"   -- Dialogues.cs:895
  local function pickle(a, u, s, extra)
    return "You have collected:\n" .. a .. " / 89 obtainable items and attachments\n" .. u .. " / 15 obtainable ultimate weapons\n" .. s .. " / 8 secret items{page}" .. extra
  end   -- Dialogues.cs:908
  local function own_all(g, opts)
    opts = opts or {}
    for i, id in ipairs(P_ITEMS) do
      if i <= 3 then g.fake:set_quick(i, id, 1)                    -- active slots (Dialogues.cs:1938-1946)
      elseif i <= 30 then g.fake:give_bag(id)                      -- bag (1948-1956)
      else g.storage.items[#g.storage.items + 1] = id end         -- storage (1957-1966)
    end
    for i, id in ipairs(P_ATT) do
      if opts.attachments_in_storage and i > 16 then g.storage.attachments[#g.storage.attachments + 1] = id
      else g.attach[#g.attach + 1] = id end                         -- bag attachments (1976-1984)
    end
    for i, w in ipairs(P_ULT) do
      g.fake:define_weapon({item_no = w[1], owner = w[2], name = "U" .. w[1]})
      if i % 2 == 0 then g.game.weapons.give({id = "chronicle:weapon:" .. w[1]})   -- carried (2004-2013)
      else g.storage.weapons[#g.storage.weapons + 1] = w[1] end                    -- storage weapons (2015-2024)
    end
    for i, id in ipairs(P_SEC) do
      if i % 2 == 0 then g.fake:give_bag(id) else g.storage.items[#g.storage.items + 1] = id end
    end
  end

  do
    local g = world()
    g:talk(14, 9)
    eq(g:last(), P_INTRO, "Pickle first talk: intro (Dialogues.cs:881-884; talk flag via PNACH A5C05C78.pnach:168-170)")
    g:talk(14, 9)
    eq(g:last(), pickle(0, 0, 0, P_NOT), "Pickle with nothing: 0/89, 0/15, 0/8 (Dialogues.cs:886-908)")
    g.fake:give_bag(132); g.fake:give_bag(132); g.fake:give_bag(136); g.fake:give_bag(180)
    g.storage.items[1] = 132
    g.attach[1] = 81; g.attach[2] = 81
    g:talk(14, 9)
    eq(g:last(), pickle(2, 0, 0, P_NOT), "duplicates count once and stat items (136, 180) are not part of it (Dialogues.cs:1967-1973)")
    g.fake.s.bag = {}; g.storage.items = {}; g.attach = {}
    own_all(g)
    g:talk(14, 9)
    eq(g:last(), pickle(89, 15, 8, P_WOW), "Pickle 100%: active slots, bag, storage, attachments, carried and stored weapons all count (Dialogues.cs:1936-2047)")
    eq(g.fake:count(248), 1, "reward: Flame Key 248 into the bag (Dialogues.cs:896-901)")
    g:talk(14, 9)
    eq(g:last(), pickle(89, 15, 8, P_WOW), "Pickle again: same text")
    eq(g.fake:count(248), 1, "the key is given only once while owned (Dialogues.cs:896-897)")
    g.game.items.remove({id = 248})
    g.storage.items[#g.storage.items + 1] = 248
    g:talk(14, 9, "ruby")
    eq(g.fake:count(248), 0, "a key in storage also counts as owned (CheckItemQuestReward bag+storage, SideQuestManager.cs:1163-1191)")
    eq(g:last(), pickle(89, 15, 8, P_WOW), "Pickle answers an ally too (Dialogues.cs:877 has no ally check; PNACH :201-207)")
    no_errors(g, "Pickle")
  end
  do -- 88 of 89: one attachment missing
    local g = world()
    g:talk(14, 9)
    own_all(g)
    table.remove(g.attach, #g.attach)
    g:talk(14, 9)
    eq(g:last(), pickle(88, 15, 8, P_NOT), "88/89 is not complete")
    eq(g.fake:count(248), 0, "no key")
  end
  do -- attachments kept in house storage (30 storage attachment slots)
    local g = world()
    g:talk(14, 9)
    own_all(g, {attachments_in_storage = true})
    g:talk(14, 9)
    eq(g:last(), pickle(89, 15, 8, P_WOW), "attachments in the house storage count (Dialogues.cs:1986-1995, 0x21CE3FE8 x30)")
  end
  do -- cheats suffix
    local g = world()
    g:talk(14, 9)
    own_all(g)
    g.E.set_flag("cheats_used", 1)
    g:talk(14, 9)
    eq(g:last(), pickle(89, 15, 8, P_WOW .. "{page}I hope you didn't\nuse any cheats!... right?"), "cheats-used flag adds the suffix (Dialogues.cs:889-895)")
  end

  -- ======================================================================================================================
  -- TQ-14 Mint (17 fish -> Saving Book 191)
  -- ======================================================================================================================
  do
    local g = world()
    g:talk(14, 5)
    eq(g:last(), "Do you like fishing?\nI have a great challenge for you.{page}Catch all 17 different types of fish,\nand I will reward you with a rare item!{page}You can talk to me again\nto know your current progress.", "Mint first talk (Dialogues.cs:920-923)")
    g:talk(14, 5)
    local t = g:last() or ""
    check(t:find("You still have to\nfind the following fish:{page}Bobo\nGobbler\nNonky\nKaiji{page}Baku Baku\nMardan Garayan\nGummy\nNiler{page}Umadakara\nTarton\nPiccoly\nBon{page}Hamahama\nNegie\nDen\nHeela\nBaron Garayan", 1, true) == 1,
          "Mint lists all 17 missing, a page after every 4th, fish 8 skipped (Dialogues.cs:2099-2131, 948)")
    for id = 0, 17 do if id ~= 5 and id ~= 12 and id ~= 15 and id ~= 17 then g:catch(id, 5.0, id < 9 and 0 or 2) end end
    g:talk(14, 5)
    eq(g:last(), "You still have to\nfind the following fish:{page}Mardan Garayan\nBon\nDen\nBaron Garayan{page}Come back when you have caught them!\nGood luck!", "four missing: trailing separator removed (Dialogues.cs:2127-2130, 948)")
    g:catch(5, 5.0, 3); g:catch(12, 5.0, 19); g:catch(15, 5.0, 3)
    g:talk(14, 5)
    eq(g.fake:count(191), 0, "16 of 17: no book")
    g:catch(17, 5.0, 1)
    g:talk(14, 5)
    eq(g:last(), "So you have completed my challenge?{page}Cool, you truly are a Master of Fishing!\nHere, have this rare book that\nI found the other day.{page}I don't know what it does, but\nmaybe some people collect them.", "17 fish: reward line (Dialogues.cs:936-939)")
    eq(g.fake:count(191), 1, "Saving Book 191 given (Dialogues.cs:2077-2081, TownCharacter.cs:906-918)")
    g:talk(14, 5)
    eq(g:last(), "I already gave you my reward,\nbut if you somehow lose it you\ncan ask for another!", "book owned (Dialogues.cs:930-933)")
    eq(g.fake:count(191), 1, "no second book while owned")
    g.game.items.remove({id = 191})
    g.storage.items[1] = 191
    g:talk(14, 5)
    eq(g:last(), "I already gave you my reward,\nbut if you somehow lose it you\ncan ask for another!", "book in storage counts as owned (Dialogues.cs:2066-2075)")
    g.storage.items = {}
    g:talk(14, 5)
    eq(g:last(), "What? You lost the reward??{page}Well, I have another one here,\ndon't lose it again!", "lost book: re-claim line (Dialogues.cs:940-943)")
    eq(g.fake:count(191), 1, "and a new book")
    no_errors(g, "Mint")
  end

  -- ======================================================================================================================
  -- TQ-15 Cool
  -- ======================================================================================================================
  do
    local g = world()
    local LOCKED = "Have you heard about this?{page}There is a legend that somewhere at\nnorth-east of the Matataki Village,\nyou can find an very long evil tower.{page}If you happen to find it, come back\nto me. I might have more to tell."
    g:talk(14, 3)
    eq(g:last(), LOCKED, "Cool with the Demon Shaft locked (Dialogues.cs:956-959)")
    g:talk(14, 3)
    eq(g:last(), LOCKED, "still the legend: the hint flag is set only once the Demon Shaft is unlocked (PNACH A5C05C78.pnach:190-192)")
    g.floors[6] = 0
    g:talk(14, 3)
    eq(g:last(), "According to a legend, there is a\nrare artifact hidden somewhere in\nthe darkness of the Demon Shaft.{page}I heard it's so valuable that\nnot even money can buy it.", "Demon Shaft unlocked: artifact (Dialogues.cs:960-963)")
    g:talk(14, 3)
    eq(g:last(), "Have you found the Demon Shaft's\nlegendary artifact yet? Try searching\nbehind every stone and WALL.", "then: not found (Dialogues.cs:972-975)")
    g.storage.items[1] = 241
    g:talk(14, 3)
    eq(g:last(), "What's that?\nYou found the rare artifact?{page}Magical lamp... hmmm....{page}If you don't know what to do with it,\nyou should try speaking to someone\nin Queens, there's plenty of\nartifact merchandise.", "lamp in storage counts for Cool (Dialogues.cs:967-971)")
    g:talk(14, 7)
    eq(g:last(), "Hello.", "another Brownboo villager says Hello. to Toan (Dialogues.cs:990-993)")
    no_errors(g, "Cool")
  end

  -- ======================================================================================================================
  -- TQ-16 Ledan, TQ-17 Storage
  -- ======================================================================================================================
  local BOSS = "Have you seen our Boss anywhere?{page}Go search for him first.\nCome back to me if you find him."     -- Dialogues.cs:1027, 1064
  local HINT = "I want you to show me certain\nfour items in a correct order. Place\nthose items in the first four slots\nof your inventory.{page}What are the items?\nI'm not straight up telling them!\nHowever...{page}In the Blue Terra, your homeworld,\nyou might have met some people\nwho needed something.{page}Perhaps they are the\nclue to the right answer?"   -- Dialogues.cs:1046
  do
    local g = world({party_size = 5})
    g:ask(23, 0)
    eq(g:last(), BOSS, "Ledan before all six are recruited (Dialogues.cs:1025-1028)")
    g:ask(23, 0)
    eq(g:last(), BOSS, "progress stays 0 while the Boss is missing (PNACH A5C05C78.pnach:222-224 needs ally amount > 5)")
    g.fake.s.chars.osmond.in_party = true
    g:ask(23, 0)
    eq(g:last(), "I have an extremely valuable crystal.{page}I know you are strong,\nbut if you want my crystal, you need\nto prove that you are smart as well!{page}I have a puzzle for you.\nTalk to me again if you\nwish to know more.", "Ledan intro once six are recruited (Dialogues.cs:1031)")
    g:ask(23, 0)
    eq(g:last(), HINT, "empty bag: hint (Dialogues.cs:1043-1047)")
    for _, id in ipairs({1, 167, 175, 150, 159}) do g.fake:give_bag(id) end
    g:ask(23, 0)
    eq(g:last(), HINT, "the four items one slot late are wrong (Dialogues.cs:1033; SideQuestManager.cs:1215-1250 checks slots 1-4)")
    eq(g.fake:count(234), 0, "no crystal")
    g.fake.s.bag = {}
    for _, id in ipairs({167, 175, 159, 150}) do g.fake:give_bag(id) end
    g:ask(23, 0)
    eq(g:last(), HINT, "wrong order 167,175,159,150")
    g.fake.s.bag = {}
    for _, id in ipairs({167, 175, 150, 159, 1}) do g.fake:give_bag(id) end
    g:ask(23, 0)
    eq(g:last(), "That's correct, well done!\nYou solved the puzzle!{page}As a reward, have this\nultra-rare Magical Crystal.{page}While this is in your inventory,\nit works similar to the\nMagical Crystal you find in the\ndungeons, but it is always activated!{page}Also, the Magical Crystal you\nfind in dungeons gets replaced\nwith extra loot. Worth it, right?", "167,175,150,159 in slots 1-4 (Dialogues.cs:1036-1041)")
    eq(g.fake:count(234), 1, "Magical Crystal 234 given (TownCharacter.cs:1339-1347)")
    g:ask(23, 0)
    eq(g:last(), "I already gave you my reward,\nyou don't need a second crystal!", "Ledan afterwards (Dialogues.cs:1049-1052)")
    eq(g.fake:count(234), 1, "only one crystal")
    no_errors(g, "Ledan")
  end
  do
    local g = world({party_size = 5})
    g:ask(23, 1)
    eq(g:last(), BOSS, "Storage before all six are recruited (Dialogues.cs:1062-1065)")
    g.fake.s.chars.osmond.in_party = true
    g:ask(23, 1)
    eq(g:last(), "I have a challenge to test\nyour true strength.{page}If you can conquer Moon Sea Floor 7's\nbackside only with {name1} and\nonly using Dagger, you can have\nmy reward.{page}The healing fountains are also\ndisabled there, so be sure to stock up.", "Storage challenge (Dialogues.cs:1067-1070)")
    g:ask(23, 1)
    eq(g:last(), "If you can conquer Moon Sea Floor 7's\nbackside only with {name1} and\nonly using Dagger, you can have\nmy reward.{page}The healing fountains are also\ndisabled there, so be sure to stock up.", "Storage repeat while not done (Dialogues.cs:1074-1077)")
    g.E.set_flag("samba_done", 1)                          -- set by Dungeon.cs on clearing the floor
    g:ask(23, 1)
    eq(g:last(), "You completed the challenge? Extraordinary!{page}Here, you can have this special Map.{page}While this is in your inventory,\nit works similar to the Map you find\nin the dungeons, but it is\nalways activated!{page}Also, the Map you find in dungeons\ngets replaced with extra loot.\nPretty cool, huh?", "Storage reward text (Dialogues.cs:1078-1081)")
    eq(g.fake:count(233), 1, "Map 233 given (TownCharacter.cs:1349-1356)")
    g:ask(23, 1)
    eq(g:last(), "I already gave you my reward,\nyou don't need a second map!", "Storage afterwards (Dialogues.cs:1084-1087)")
    eq(g.fake:count(233), 1, "only one map")
  end

  -- ======================================================================================================================
  -- TQ-22 Mayor
  -- ======================================================================================================================
  local ALL = {"toan", "xiao", "goro", "ruby", "ungaga", "osmond"}
  local function stats(g, hp, def, water) for _, id in ipairs(ALL) do g.fake:set_char(id, {max_hp = hp, defense = def, max_water = water}) end end
  local function reward(item) return "Nicely done!\nHere's your reward: " .. item .. "." end          -- SideQuestManager.cs:1461
  local function mayor_at_phase2()
    local g = world()
    g:talk(14, 9); own_all(g); g:talk(14, 9)               -- 100% through Pickle (sets 0x21CE4463)
    g:ask(0, 13361)                                        -- "Woah" -> phase 1
    g:ask(0, 13361)                                        -- phase 1 text -> phase 2
    return g
  end
  do
    local g = world({floors = {[0] = 0, -1, -1, -1, -1, -1, -1}})   -- a fresh game (0x21CE702A meaning unknown: avoid that branch)
    g:ask(0, 13361)
    eq(g:last(), "I might have some quests for you later.{page}But for now, come back when\nyou're more experienced.", "Mayor default (SideQuestManager.cs:603-606)")
    g:emit("game.world.location_changed", {area_id = -1, map_no = -1, previous = {area_id = 51}})   -- credits (TownCharacter.cs:1879-1883)
    g:ask(0, 13361)
    eq(g:last(), "I knew you could do it!\nNow that the Dark Genie has been\ndefeated, we can live in peace!{page}What's that?\nYou want to do more sidequests?{page}Hmm... don't you have one more\ndungeon to complete?", "Mayor after the credits (SideQuestManager.cs:594-597)")
    g.fake:define_weapon({item_no = 298, owner = "toan", name = "Chronicle 2"})
    g.game.weapons.give({id = "chronicle:weapon:298"})
    g:ask(0, 13361)
    eq(g:last(), "You conquered the Demon Shaft?\nWell done!{page}Unfortunately you're still not\nready for my quests.{page}Come back when you've obtained\neverything in this world.{page}Perhaps someone at the Brownboo\nVillage can give more details?", "Mayor with Chronicle 2 (SideQuestManager.cs:585-593)")
    eq(#g.caps, 0, "no cap change before the unlock")
    g:ask(0, 13361)
    eq(g:last(), "You conquered the Demon Shaft?\nWell done!{page}Unfortunately you're still not\nready for my quests.{page}Come back when you've obtained\neverything in this world.{page}Perhaps someone at the Brownboo\nVillage can give more details?", "phase stays 0 without the 100% flag (TownCharacter.cs:1316-1320)")
  end
  do
    local g = world()
    g:talk(14, 9); own_all(g); g:talk(14, 9)
    g:ask(0, 13361)
    eq(g:last(), "Woah, you truly are something!{page}You know what?\nSince you proved your determination\nto collect everything, how about\ndoing some bonus sidequests?{page}You already got so far, so why not\nkeep going, right?", "Mayor with 100% (SideQuestManager.cs:587-590)")
    g:ask(0, 13361)
    eq(g:last(), "After you left Norune, I happened\nto collect a bunch of Fruit of Edens,\nGourds and Defence items.{page}I'll assign you some slightly\nchallenging Dungeon quests, and for\nthe reward you'll get one of the\nrandom boost items, as long as\nyou're not maxed on them.{page}All your party members's maximum\nhealth has increased to 250,\nmaximum thirst to 12 and\nmaximum defence to 99.{page}Do you have what it takes\nto max your abilities?", "Mayor phase 1 text (SideQuestManager.cs:608-616)")
    deq(g.caps[#g.caps], {max_hp_cap = 250, thirst_cap = 110, defense_cap = 99}, "caps HP 250 (SideQuestManager.cs:610-615), thirst 110.0 (PNACH :266, 0x42DC0000), defence 99")
    stats(g, 200, 50, 100)
    g:script(42, 3)
    g:ask(0, 13361)
    eq(g:last(), "Clear the backside of the floor 42\nin Demon Shaft, using only {name4}.{page}You can buy backfloor keys from Fairy King.", "Mayor task: floor 42 with Ruby (SideQuestManager.cs:1252-1264)")
    deq(g.rolls, {{1, 100}, {0, 6}}, "Mayor rolls Next(1,100) then Next(0,6) (SideQuestManager.cs:1256-1257)")
    g:script()
    g:ask(0, 13361)
    eq(g:last(), "Clear the backside of the floor 42\nin Demon Shaft, using only {name4}.{page}You can buy backfloor keys from Fairy King.", "Mayor repeats the task, no rolls (SideQuestManager.cs:1266-1276)")
    eq(#g.rolls, 0, "no rolls on repeat")
    -- reward priorities (SideQuestManager.cs:1278-1464)
    g.E.set_flag("mayor_sub", 2)
    g:script(200)
    g:ask(0, 13361)
    eq(g:last(), reward("Fruit of Eden"), "Next(300) = 200 (>= 200): HP first -> Fruit of Eden (SideQuestManager.cs:1316-1322, 1384-1388)")
    deq(g.rolls, {{300}}, "reward roll Next(300)")
    eq(g.fake:count(180), 1, "item 180 given with the reward reply (TownCharacter.cs:1331-1338)")
    g:script(7, 1)
    g:ask(0, 13361)
    eq(g:last(), "Clear the backside of the floor 7\nin Demon Shaft, using only {name2}.{page}You can buy backfloor keys from Fairy King.", "after the reward the next talk sets a new task (TownCharacter.cs:1333-1334)")
    g.E.set_flag("mayor_sub", 2)
    stats(g, 250, 50, 100)
    g:script(299, 0)
    g:ask(0, 13361)
    eq(g:last(), reward("Fluffy Doughnut"), "HP maxed, roll 299: defence next, Toan's Fluffy Doughnut 136 (SideQuestManager.cs:1320-1323, 1411-1416)")
    eq(g.fake:count(136), 1, "item 136 given")
    -- per-ally defence item: only allies below 99 can be drawn, Next(6) until one fits
    g.E.set_flag("mayor_sub", 2)
    stats(g, 200, 99, 100)
    g.fake:set_char("osmond", {defense = 98})
    g:script(150, 0, 3, 5)
    g:ask(0, 13361)
    eq(g:last(), reward("Carrot Cookie"), "100-199: defence first; Next(6) redrawn until a not-maxed ally (Osmond 141) (SideQuestManager.cs:1326-1329, 1406-1452)")
    deq(g.rolls, {{300}, {6}, {6}, {6}}, "defence ally draws use Next(6) (SideQuestManager.cs:1409)")
    g.E.set_flag("mayor_sub", 2)
    stats(g, 200, 50, 100)
    local items = {[0] = "Fluffy Doughnut", "Fish Candy", "Grass Cake", "Witch Parfait", "Scorpion Jerky", "Carrot Cookie"}
    for ally = 0, 5 do
      g.E.set_flag("mayor_sub", 2)
      g:script(100, ally)
      g:ask(0, 13361)
      eq(g:last(), reward(items[ally]), "defence item for ally " .. ally .. " = " .. (136 + ally) .. " " .. items[ally] .. " (SideQuestManager.cs:1411-1446)")
    end
    -- < 100: thirst first
    g.E.set_flag("mayor_sub", 2)
    g:script(99)
    g:ask(0, 13361)
    eq(g:last(), reward("Gourd"), "Next(300) = 99: thirst first -> Gourd 182 (SideQuestManager.cs:1340-1344, 1389-1393)")
    -- < 100 with thirst maxed: Next(100) > 50 -> HP else DEF
    stats(g, 200, 50, 120)
    g.E.set_flag("mayor_sub", 2)
    g:script(0, 51)
    g:ask(0, 13361)
    eq(g:last(), reward("Fruit of Eden"), "thirst maxed, Next(100) = 51 > 50 -> HP (SideQuestManager.cs:1347-1357)")
    deq(g.rolls, {{300}, {100}}, "second roll Next(100)")
    g.E.set_flag("mayor_sub", 2)
    g:script(0, 50, 2)
    g:ask(0, 13361)
    eq(g:last(), reward("Grass Cake"), "Next(100) = 50 -> defence (SideQuestManager.cs:1359-1368)")
    -- the thirst check is < 120 while the cap is 110: thirst 110 is still "below"
    stats(g, 250, 99, 110)
    g.E.set_flag("mayor_sub", 2)
    g:script(250)
    g:ask(0, 13361)
    eq(g:last(), reward("Gourd"), "HP and DEF maxed, thirst 110 < 120: still a Gourd (SideQuestManager.cs:1300-1304 compares with 120)")
    no_errors(g, "Mayor")
  end
  do -- all maxed
    local g = mayor_at_phase2()
    stats(g, 250, 99, 120)
    g:script(5, 0); g:ask(0, 13361)
    g.E.set_flag("mayor_sub", 2)
    g:script()
    g:ask(0, 13361)
    eq(g:last(), "I can't believe it!{page}You actually went and\nmaxed all the stats!{page}Thank you for completing all\nmy quests, and also...{page}Thank you for playing the Enhanced Mod!", "all maxed (SideQuestManager.cs:1305-1310)")
    eq(#g.rolls, 0, "nothing rolled when all are maxed (return before Next(300))")
    g:ask(0, 13361)
    eq(g:last(), "I have no more quests to give.\nPerhaps you've finally\nachieved everything?", "then phase 3 (TownCharacter.cs:1336-1338, SideQuestManager.cs:634)")
  end
  do -- caps on load once unlocked (TownCharacter.cs:126-134)
    local g = T.new_game({no_load = true, items = ITEMS, supports = {"game.npc.talk", "game.npc.option", "game.save.loaded", "game.save.written"}})
    local caps = {}
    for _, p in ipairs({"characters.talk_override", "characters.talk_option_add", "items.storage"}) do g.fake:define_op(p, function() return {items = {}, weapons = {}} end) end
    g.fake:define_op("player.caps_set", function(a) caps[#caps + 1] = a; return {set = true} end)
    g.mod.on_load()
    local n0 = #caps
    g.mod.E.set_flag("mayor_phase", 2)
    g.fake:save()
    g.fake:load_save(1, 7)
    check(#caps > n0, "caps re-applied after loading a save past the unlock (TownCharacter.cs:126-134)")
  end
end
