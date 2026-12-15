-- TQ-19 / TQ-20 fishing quests. Enhanced: SideQuestManager.cs:206-495 (dialogue), 906-1145 (generation, reward),
-- TownCharacter.cs:1171-1260 (state machine), 1387-1836 CheckFishingQuest (catch tracking), 1848 CheckMardanSword.
-- Per NPC flags fq_<name>_progress (0 none, 1 active, 2 done), _intro, _type (0 catch N of a fish, 1 size window), _fishidx,
-- _fish (fish id), _left, _orig, _min, _max, _loc (Pao: 0 pond, 1 waterfall, 2 anywhere). Sam: fq_sam_count (0-4), sam_special.
-- The catch event (E21) carries the fish size as the game's raw float, so the window test keeps the C# floor(size * 10)
-- (TownCharacter.cs:1481).
E.feature("TQ-19", {"characters.talk_override", "characters.talk_option_add", "game.npc.option", "game.fish.caught",
                    "fishing.points_add", "fishing.visible_set"}, function(E)
  local Q = E.quests
  local D = E.data.dungeons
  -- town = the town whose pond the C# reads (0x202A2518), fa = the fishing area the catch event reports.
  local NPCS = {
    pike = {area = 0, npc = 13872, fa = 0, names = D.NorunePondFish, ids = D.NorunePondFishIDs, pts = {35, 66}, bonus = 0, size = {80, 141, 5}},
    pao = {area = 1, npc = 13362, fa = 1, pts = {43, 74}, bonus = 10, size = {80, 141, 5}},
    sam = {area = 2, npc = 13363, fa = 19, names = D.QueensSeaFish, ids = D.QueensSeaFishIDs, pts = {51, 82}, bonus = 20, size = {90, 161, 10}},
    devia = {area = 3, npc = 13109, fa = 3, names = D.MuskaOasisFish, ids = D.MuskaOasisFishIDs, pts = {60, 91}, bonus = 30, size = {100, 181, 5}},
  }
  local ORDER = {"pike", "pao", "sam", "devia"}
  local function f(k, s) return "fq_" .. k .. "_" .. s end

  -- Enhanced: SideQuestManager.cs:925-1018 GenerateFishingQuestOne. Returns fish name, count; writes the quest bytes.
  local function gen_catch(k, matataki_roll)
    local o = NPCS[k]
    local idx, name, id, count
    if k == "pike" then
      idx = E.rng.next(0, #o.names); name, id = o.names[idx + 1], o.ids[idx + 1]; count = E.rng.next(2, 3)
    elseif k == "pao" then
      local loc
      if matataki_roll < 50 then
        idx = E.rng.next(0, #D.MatatakiPondFish)
        name, id = D.MatatakiPondFish[idx + 1], D.MatatakiPondFishIDs[idx + 1]
        count = E.rng.next(2, 3)
        loc = (idx == 0) and 2 or 0
      else
        idx = E.rng.next(0, #D.MatatakiWaterfallFish)
        if idx == 3 or idx == 4 then idx = E.rng.next(0, #D.MatatakiWaterfallFish) end
        name, id = D.MatatakiWaterfallFish[idx + 1], D.MatatakiWaterfallFishIDs[idx + 1]
        if idx == 3 or idx == 4 then count = 1 else count = E.rng.next(2, 3) end
        loc = (idx == 0) and 2 or 1
      end
      Q.set(f(k, "loc"), loc)
    elseif k == "sam" then
      idx = E.rng.next(0, #o.names); name, id = o.names[idx + 1], o.ids[idx + 1]; count = E.rng.next(2, 3)
    else
      idx = E.rng.next(0, #o.names)
      if idx == 3 or idx == 4 then idx = E.rng.next(0, #o.names) end
      name, id = o.names[idx + 1], o.ids[idx + 1]
      if idx == 3 then count = E.rng.next(1, 3) elseif idx == 4 then count = 1 else count = E.rng.next(2, 3) end
    end
    Q.set(f(k, "fishidx"), idx); Q.set(f(k, "fish"), id); Q.set(f(k, "left"), count); Q.set(f(k, "orig"), count)
    return name, count
  end

  -- Enhanced: SideQuestManager.cs:1020-1066 GenerateFishingQuestTwo.
  local function gen_size(k)
    local s = NPCS[k].size
    local start = E.rng.next(s[1], s[2])
    Q.set(f(k, "min"), start); Q.set(f(k, "max"), start + s[3])
    return start, start + s[3]
  end

  local function fish_name(k)
    local idx = Q.get(f(k, "fishidx")) + 1
    if k == "pao" then
      return (Q.get(f(k, "loc")) == 1 and D.MatatakiWaterfallFish or D.MatatakiPondFish)[idx]
    end
    return NPCS[k].names[idx]
  end

  -- Enhanced: SideQuestManager.cs:1089-1145 RollFishingQuestReward / RollFishingQuestTwoReward.
  local function roll_reward(k)
    local o = NPCS[k]
    if Q.get(f(k, "type")) == 0 then
      local base = E.rng.next(o.pts[1], o.pts[2])
      local points = base * Q.get(f(k, "orig"))
      if k == "pao" then
        local fid = Q.get(f(k, "fish"))
        if fid == 5 or fid == 17 then points = points * 2 end
      end
      return points
    end
    local max = Q.get(f(k, "max"))
    return E.rng.next(max - 30, max) + o.bonus
  end


  local function handler(k)
    local o = NPCS[k]
    return function()
      local T = E.data.quest_text.fishing[k]
      if Q.get(f(k, "intro")) == 0 then Q.set(f(k, "intro"), 1); return T.intro end
      local progress = Q.get(f(k, "progress"))
      local count_done = k == "sam" and Q.get("fq_sam_count") or 4
      local left = 3 - count_done
      local hint = k == "sam" and count_done < 3
      if progress == 0 then
        local matataki_roll = k == "pao" and E.rng.next(100) or 0
        local which = E.rng.next(100)
        local text
        if which < 50 then
          Q.set(f(k, "type"), 0)
          local name, count = gen_catch(k, matataki_roll)
          local v = {count = count, fish = name, left = left}
          if k == "pao" then
            local loc = Q.get(f(k, "loc"))
            text = Q.fmt(loc == 0 and T.assign_catch_pond_template or loc == 1 and T.assign_catch_waterfall_template
                         or T.assign_catch_anywhere_template, v)
          elseif k == "sam" then text = Q.fmt(hint and T.assign_catch_hint_template or T.assign_catch_template, v)
          else text = Q.fmt(T.assign_catch_template, v) end
        else
          Q.set(f(k, "type"), 1)
          local mn, mx = gen_size(k)
          local v = {min = mn, max = mx, left = left}
          if k == "sam" then text = Q.fmt(hint and T.assign_size_hint_template or T.assign_size_template, v)
          else text = Q.fmt(T.assign_size_template, v) end
        end
        Q.set(f(k, "progress"), 1)
        return text
      elseif progress == 1 then
        if Q.get(f(k, "type")) == 0 then
          local v = {fish = fish_name(k), count = Q.get(f(k, "left")), left = left}
          if k == "pao" then
            local loc = Q.get(f(k, "loc"))
            return Q.fmt(loc == 0 and T.still_catch_pond_template or loc == 1 and T.still_catch_waterfall_template
                         or T.still_catch_anywhere_template, v)
          elseif k == "sam" then return Q.fmt(hint and T.still_catch_hint_template or T.still_catch_template, v) end
          return Q.fmt(T.still_catch_template, v)
        end
        local v = {min = Q.get(f(k, "min")), max = Q.get(f(k, "max")), left = left}
        if k == "sam" then return Q.fmt(hint and T.still_size_hint_template or T.still_size_template, v) end
        return Q.fmt(T.still_size_template, v)
      end
      -- progress 2: roll the reward, pay it, reset
      local points = roll_reward(k)
      if not E.call("fishing.points_add", {amount = points}) then return nil end
      local text
      if k == "sam" and count_done == 3 then
        text = Q.fmt(T.three_quests_done, {points = points})
        Q.set("sam_special", 1)
        E.call("fishing.visible_set", {area = 19, visible = true})
      elseif k == "sam" and count_done < 3 then
        text = Q.fmt(T.complete_hint_template, {points = points, left = left})
      else
        text = Q.fmt(T.complete, {points = points})
      end
      Q.set(f(k, "progress"), 0)
      return text
    end
  end
  for _, k in ipairs(ORDER) do Q.on_sidequest(NPCS[k].area, NPCS[k].npc, handler(k)) end

  -- Catch tracking. Enhanced: TownCharacter.cs:1449-1500 (and the three copies for areas 1, 19, 3).
  E.on("game.fish.caught", function(ev)
    for _, k in ipairs(ORDER) do
      local o = NPCS[k]
      if o.fa == ev.area and Q.get(f(k, "progress")) == 1 then
        local done = false
        if Q.get(f(k, "type")) == 0 then
          if tonumber(ev.fish_id) == Q.get(f(k, "fish")) then
            local left = Q.get(f(k, "left")) - 1
            Q.set(f(k, "left"), math.max(left, 0))
            done = left <= 0
          end
        else
          local size = math.floor((tonumber(ev.size) or 0) * 10)
          done = Q.get(f(k, "min")) <= size and Q.get(f(k, "max")) >= size
        end
        if done then
          Q.set(f(k, "progress"), 2)
          if k == "sam" and Q.get("fq_sam_count") < 4 then Q.set("fq_sam_count", Q.get("fq_sam_count") + 1) end
        end
      end
    end
  end)

  -- TQ-20 Sam's reward: the fish become visible at the Queens Sea. Sent on every state load with the flag's value, so a save
  -- without it (or a new game) after one with it hides them again. Not at setup: the flag read there is the last slot used.
  local function apply_visible()
    E.call("fishing.visible_set", {area = 19, visible = Q.get("sam_special") == 1})
  end
  Q.on_state_loaded(apply_visible)

  -- Mardan Eins / Twei / Arise Mardan equipped by Toan: fishing points of the fish x2 / x3 / x5 except Mardan (5) and Baron (17).
  -- Enhanced: TownCharacter.cs:1411-1440 (two ints per fish record, FPavg), applied when fishing starts (CheckMardanSword,
  -- :1848-1875); here whenever the weapon changes. Optional: without fishing.points_multiplier_set only this part is off.
  local MARDAN = {[278] = 2, [279] = 3, [280] = 5}
  local current = 1
  function Q.mardan_multiplier()
    for id, mult in pairs(MARDAN) do
      local w = E.call("weapons.get", id)
      for _, inst in ipairs(type(w) == "table" and w.instances or {}) do
        if inst.character == "toan" and inst.equipped then return mult end
      end
    end
    return 1
  end
  local function check_mardan()
    if not E.has("fishing.points_multiplier_set") then
      Q.log_once("points_multiplier", "TQ-19: fishing.points_multiplier_set is missing, the Mardan sword fishing bonus is off")
      return
    end
    local m = Q.mardan_multiplier()
    if m ~= current then
      if E.call("fishing.points_multiplier_set", {multiplier = m, except = {5, 17}}) then current = m end
    end
  end
  -- the engine may reset the multiplier on load: send it again
  Q.on_state_loaded(function() current = 1; check_mardan() end)
  E.on("game.scene.entered", check_mardan)
  E.every(180, check_mardan)
end)
