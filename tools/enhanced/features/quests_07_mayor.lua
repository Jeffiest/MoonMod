-- TQ-22 Mayor post-game quests. Enhanced: SideQuestManager.cs:582-640 (phase texts), 1252-1466 (SetMayorSidequest,
-- GetMayorSidequest, GetMayorSidequestReward), TownCharacter.cs:126-135 and 1319-1345 (state machine).
-- Flags: mayor_phase (21CE4464: 0 locked, 1 unlocked, 2 quests, 3 finished), mayor_sub (21CE4468: 0 none, 1 challenge set,
-- 2 done - the dungeon module sets 2), mayor_floor (4469, Demon Shaft back floor 1-99), mayor_ally (446A, 0-5), mayor_done (446B).
-- Read from other modules: collection_100 (Pickle, TQ-13), game_cleared (the credits flag 21CE448B), cheats not needed.
-- The stat caps (E22 player.caps_set 250 / 110 / 99) apply from phase 1 on and are re-applied on every load.
E.feature("TQ-22", {"characters.talk_override", "characters.talk_option_add", "game.npc.option", "player.caps_set"}, function(E)
  local Q = E.quests
  local T = E.data.quest_text.mayor
  local CHARS = {"toan", "xiao", "goro", "ruby", "ungaga", "osmond"}
  local DEF_ITEMS = {[0] = 136, 137, 138, 139, 140, 141}
  local DEF_NAMES = {[0] = T.reward_name.ally_def.toan_fluffy_doughnut, T.reward_name.ally_def.xiao_fish_candy,
                     T.reward_name.ally_def.goro_grass_cake, T.reward_name.ally_def.ruby_witch_parfait,
                     T.reward_name.ally_def.ungaga_scorpion_jerky, T.reward_name.ally_def.osmond_carrot_cookie}
  -- Enhanced compares thirst with < 120 (SideQuestManager.cs:1300) although the cap is 110 (PNACH 265-266): kept, so the
  -- "all maxed" ending cannot be reached, as upstream.
  local HP_CAP, DEF_CAP, THIRST_CHECK = 250, 99, 120

  -- Retail caps (restored while the phase is 0, e.g. an older save loaded in the same session). The C# thirst cap is a per-frame
  -- conditional that reverts by itself (PNACH 265-266); the HP cap bytes stay once written (TownCharacter.cs:125-127).
  -- Values: see plan/GAPS.md (retail numbers to confirm in the engine).
  local MAYOR_CAPS = {max_hp_cap = 250, thirst_cap = 110, defense_cap = 99}
  -- Phase 0 gives the caps back with player.caps_clear (no arguments): the engine's retail caps are per character (max HP
  -- 170/140/170/140/180/160, Gourd thirst 90), so there is no single set of retail numbers to send.
  local function apply_caps()
    if Q.get("mayor_phase") ~= 0 then E.call("player.caps_set", MAYOR_CAPS) else E.call("player.caps_clear") end
  end
  if Q.get("mayor_phase") ~= 0 then apply_caps() end   -- nothing to undo at startup
  Q.on_state_loaded(apply_caps)                   -- a load can bring any phase: raised or retail caps

  -- Per-character stats from characters.get (hp/max_hp, defense, max_water for all six). nil = the engine does not report it:
  -- logged once and flagged unknown, so the pool never changes silently and "all maxed" is never concluded from missing data.
  local function stat(i)
    local c = E.call("characters.get", {id = CHARS[i + 1]})
    if type(c) ~= "table" then return {unknown = true} end
    local s = {hp = c.max_hp, def = c.defense, water = c.max_water}
    if s.hp == nil or s.def == nil or s.water == nil then
      s.unknown = true
      Q.log_once("mayor_stats", "TQ-22: characters.get lacks defense / max_water, Mayor rewards for them are not offered")
    end
    return s
  end
  local function below(v, cap) return type(v) == "number" and v < cap end

  -- Enhanced: SideQuestManager.cs:1274-1466 GetMayorSidequestReward. Returns text, item id (or nil).
  local function reward()
    local hps, defs, thirsts = false, false, false
    local weak_def, unknown = {}, false
    for i = 0, 5 do
      local s = stat(i)
      if s.unknown then unknown = true end
      if below(s.hp, HP_CAP) then hps = true end
      if below(s.def, DEF_CAP) then defs = true; weak_def[i] = true end
      if below(s.water, THIRST_CHECK) then thirsts = true end
    end
    if not hps and not defs and not thirsts then
      if unknown then return Q.fmt(T.reward_template, {item = T.reward_name.none}), nil, true end
      Q.set("mayor_done", 1)
      return T.all_stats_maxed, nil
    end
    local hp_r, def_r, th_r = false, false, false
    local roll = E.rng.next(300)
    if roll >= 200 then
      if hps then hp_r = true elseif defs then def_r = true else th_r = true end
    elseif roll >= 100 then
      if defs then def_r = true elseif thirsts then th_r = true else hp_r = true end
    else
      if thirsts then th_r = true
      else
        local r2 = E.rng.next(100)
        if r2 > 50 then
          if hps then hp_r = true else def_r = true end
        else
          if defs then def_r = true else hp_r = true end
        end
      end
    end
    local item, name
    if hp_r then item, name = 180, T.reward_name.fruit_of_eden
    elseif th_r then item, name = 182, T.reward_name.gourd
    else
      local count = 0
      while not item and count < 1000 do
        local ally = E.rng.next(6)
        if weak_def[ally] then item, name = DEF_ITEMS[ally], DEF_NAMES[ally] end
        count = count + 1
      end
      if not item then name = T.reward_name.none end
    end
    return Q.fmt(T.reward_template, {item = name}), item
  end

  local function task_text(template)
    return Q.fmt(template, {floor = Q.get("mayor_floor"), ally = "{name" .. (Q.get("mayor_ally") + 1) .. "}"})
  end

  Q.on_sidequest(0, 13361, function()
    local phase = Q.get("mayor_phase")
    if phase == 0 then
      local text
      if Q.get("collection_100") == 1 then
        text = T.phase0.bonus_unlock_talk
        Q.set("mayor_phase", 1)                       -- TownCharacter.cs:1316
        apply_caps()
      elseif Q.has_weapon(298) then text = T.phase0.chronicle2_owned
      elseif Q.get("game_cleared") == 1 then text = T.phase0.genie_beaten
      else
        local journey = false
        for _, floor in pairs(Q.floors()) do if floor > 0 then journey = true end end
        text = journey and T.phase0.journey_progress or T.phase0.default
      end
      return text
    elseif phase == 1 then
      Q.set("mayor_phase", 2)                         -- the shop rotation refresh (DailyShopItem) belongs to the shops module
      apply_caps()
      return T.phase1.stat_boost_intro
    elseif phase == 2 then
      local sub = Q.get("mayor_sub")
      if sub == 0 then
        Q.set("mayor_floor", E.rng.next(1, 100))      -- Next(1,100): floor 1-99 (SideQuestManager.cs:1257)
        Q.set("mayor_ally", E.rng.next(0, 6))
        Q.set("mayor_sub", 1)
        return task_text(T.task_set_template)
      elseif sub == 1 then
        return task_text(T.task_get_template)
      end
      local text, item, blocked = reward()
      if blocked then return text end                 -- stats unknown: keep sub 2 and try again next talk
      if item then
        if not Q.give(item) then return text end      -- keeps sub 2 until it fits
      end
      Q.set("mayor_sub", 0)
      if Q.get("mayor_done") == 1 then Q.set("mayor_phase", 3) end
      return text
    end
    return T.no_more_quests
  end)
end)
