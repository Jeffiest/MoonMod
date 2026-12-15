-- Brownboo NPCs and rumour villagers. Brownboo (area 14) NPC byte ids: 9 Pickle, 5 Mint, 3 Cool (Dialogues.cs:877-1000).

-- TQ-13 Pickle's collection tracker. Enhanced: Dialogues.cs:877-917, 1936-2047 CheckItems, lists at Dialogues.cs:167-170.
E.feature("TQ-13", {"characters.talk_override", "game.npc.talk", "items.storage"}, function(E)
  local Q = E.quests
  local FLAME_KEY = 248
  local ATTACHMENTS = {81, 82, 83, 84, 85, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120}   -- Dialogues.cs:167
  local ITEMS = {132, 133, 134, 135, 145, 146, 147, 148, 149, 150, 151, 152, 153, 154, 155, 159, 160, 161, 162, 163, 164, 165, 166, 167, 168, 169, 170, 174, 175, 176, 177, 178, 181, 183, 185, 186, 187, 188, 189, 190, 192, 193, 197, 199, 224, 225, 226, 227, 228, 229, 230, 231, 235, 245, 246, 247, 253}   -- :168
  local ULT = {280, 295, 296, 297, 298, 312, 313, 324, 329, 341, 345, 356, 357, 372, 373}   -- :169
  local SECRET = {171, 172, 173, 191, 233, 234, 241, 243}                                    -- :170
  Q.PICKLE = {attachments = ATTACHMENTS, items = ITEMS, ultimates = ULT, secrets = SECRET}

  local function count(list, set)
    local n = 0
    for _, id in ipairs(list) do if set[id] then n = n + 1 end end
    return n
  end

  -- Items and attachments in bag, active slots and storage; weapons in every character's bag and in storage (all id < 380).
  function Q.pickle_counts()
    local set = Q.item_set(true, true)
    for _, id in ipairs(ULT) do if Q.has_weapon(id) then set[id] = true end end
    return count(ITEMS, set) + count(ATTACHMENTS, set), count(ULT, set), count(SECRET, set)
  end

  Q.hook(10, function(ev)
    if ev.area ~= 14 or ev.npc ~= 9 then return nil end
    local T = E.data.quest_text.pickle
    if Q.get("pickle_talked") == 0 then
      Q.set("pickle_talked", 1)                         -- the PNACH's "talked" flag (A5C05C78.pnach:168-170)
      return T.intro
    end
    local obtained, ult, secret = Q.pickle_counts()
    local total = #ITEMS + #ATTACHMENTS
    local extra
    if obtained == total and ult == #ULT and secret == #SECRET then
      local suffix = ""
      if Q.get("cheats_used") == 1 then suffix = T.cheat_suffix end
      extra = Q.fmt(T.complete_reward, {cheat_suffix = suffix})
      if not Q.has_item(FLAME_KEY, true, true) then
        if Q.give(FLAME_KEY) then Q.set("collection_100", 1) end
      end
    else
      extra = T.incomplete
    end
    return Q.fmt(T.collected_template, {obtained = obtained, total = total, ult = ult, ult_total = #ULT,
                                       secret = secret, secret_total = #SECRET, extra = extra})
  end)
  Q.ensure_talk()
end)

-- TQ-14 Mint's fish dex. Enhanced: Dialogues.cs:918-951, 2049-2133, TownCharacter.cs:1838 FishAcquiredFlag.
E.feature("TQ-14", {"characters.talk_override", "game.npc.talk", "game.fish.caught"}, function(E)
  local Q = E.quests
  local SAVING_BOOK = 191
  local ALLFISH = {[0] = "Bobo", "Gobbler", "Nonky", "Kaiji", "Baku Baku", "Mardan Garayan", "Gummy", "Niler", "null", "Umadakara",
                   "Tarton", "Piccoly", "Bon", "Hamahama", "Negie", "Den", "Heela", "Baron Garayan"}   -- Dialogues.cs:178

  E.on("game.fish.caught", function(ev)                       -- every catch anywhere sets that fish's flag
    local id = tonumber(ev.fish_id)
    if id and id >= 0 and id <= 17 then Q.set("fish_" .. id, 1) end
  end)

  -- Names not yet caught: "\n" between names, a page break after the 4th, 8th and 12th (Dialogues.cs:2100-2125).
  function Q.fish_missing()
    local parts, n = {}, 0
    for i = 0, 17 do
      if i ~= 8 and Q.get("fish_" .. i) ~= 1 then
        n = n + 1
        parts[#parts + 1] = ALLFISH[i]
        if n == 4 or n == 8 or n == 12 then parts[#parts + 1] = "{page}" else parts[#parts + 1] = "\n" end
      end
    end
    -- the C# leaves a trailing line break unless the count is 4/8/12 (then it removes the page mark); it is dropped either way
    if n > 0 then parts[#parts] = nil end
    return table.concat(parts), n
  end

  Q.hook(10, function(ev)
    if ev.area ~= 14 or ev.npc ~= 5 then return nil end
    local T = E.data.quest_text.mint
    if Q.get("mint_talked") == 0 then Q.set("mint_talked", 1); return T.talk_first end
    local list, missing = Q.fish_missing()
    if missing > 0 then return Q.fmt(T.incomplete_template, {fish_list = list}) end
    Q.set("mint_complete", 1)
    if Q.has_item(SAVING_BOOK, true, true) then return T.already_has_reward end
    local first = Q.get("mint_reward") == 0
    -- With a full bag Q.give notifies and the reward flag stays unset; the text is shown either way, as the C# always shows it
    -- (otherwise no later hook matches Mint and the stock line would play).
    if Q.give(SAVING_BOOK) then Q.set("mint_reward", 1) end
    return first and T.complete_reward or T.lost_reward_reclaim
  end)
  Q.ensure_talk()
end)

-- TQ-15 Cool's legend hints. Enhanced: Dialogues.cs:952-1000; the PNACH sets the hint flag (21CE4455) only once Demon Shaft is
-- unlocked (A5C05C78.pnach:190-192); CustomChests reads it, here as flag quest_hint_cool.
E.feature("TQ-15", {"characters.talk_override", "game.npc.talk"}, function(E)
  local Q = E.quests
  Q.hook(10, function(ev)
    if ev.area ~= 14 or ev.npc ~= 3 then return nil end
    local T = E.data.quest_text.cool
    if Q.get("quest_hint_cool") == 0 then
      local shaft = Q.floors()[6]
      if shaft == nil or shaft < 0 then return T.legend_demon_shaft_locked end
      Q.set("quest_hint_cool", 1)
      return T.artifact_demon_shaft_unlocked
    end
    if Q.has_item(241, true, true) then return T.lamp_in_inventory end
    return T.lamp_not_found
  end)
  Q.ensure_talk()
end)

-- TQ-21 rumour villagers. Enhanced: SideQuestManager.cs:496-580, TownCharacter.cs:1272-1296. First talk sets
-- quest_hint_<name> (the dungeon module rolls the item into back-floor chests); later talks react to the item in bag or storage.
E.feature("TQ-21", E.quests.NEEDS_OPTION, function(E)
  local Q = E.quests
  local RUMOURS = {
    {name = "laura", area = 0, npc = 13360, item = 171},
    {name = "ro", area = 1, npc = 12594, item = 173},
    {name = "phil", area = 2, npc = 12852, item = 243},
    {name = "zabo", area = 3, npc = 12341, item = 172},
  }
  for _, r in ipairs(RUMOURS) do
    Q.on_sidequest(r.area, r.npc, function()
      local T = E.data.quest_text.rumour[r.name]
      local flag = "quest_hint_" .. r.name
      if Q.get(flag) == 0 then Q.set(flag, 1); return T.intro end
      if Q.has_item(r.item, true, true) then return T.item_found end
      return T.item_not_found
    end)
  end
end)
