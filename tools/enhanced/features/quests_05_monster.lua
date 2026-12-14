-- TQ-18 monster-slaying quests. Enhanced: SideQuestManager.cs:96-205 (dialogue), 640-733 GenerateMonsterQuest, 859-905
-- (reward), TownCharacter.cs:1098-1170 (state machine). Per NPC flags mq_<name>_progress (0 none, 1 active, 2 done),
-- _intro (first talk seen), _dungeon (id 0-6), _enemyidx (index into the dungeon's enemy list), _enemy (the game's enemy id,
-- what the dungeon module matches kills against), _left (kills still needed). The dungeon module decrements _left and sets
-- progress 2 (Dungeon.cs:485-565). Reward: Powerup Powder 178 and flag first_monster_quest_done.
E.feature("TQ-18", E.quests.NEEDS_OPTION, function(E)
  local Q = E.quests
  local D = E.data.dungeons
  local NPCS = {
    {name = "macho", area = 0, npc = 12592}, {name = "gob", area = 1, npc = 13618},
    {name = "jake", area = 2, npc = 13108}, {name = "bonka", area = 3, npc = 14388},
  }
  local NAMES = {[0] = D.DBCEnemies, D.WOFEnemies, D.ShipwreckEnemies, D.SMEnemies, D.MoonSeaEnemies, D.GOFEnemies, D.DBCEnemies}
  local IDS = {[0] = D.DBCEnemyIDs, D.WOFEnemyIDs, D.ShipwreckEnemyIDs, D.SMEnemyIDs, D.MoonSeaEnemyIDs, D.GOFEnemyIDs, D.DBCEnemyIDs}

  -- Enhanced: SideQuestManager.cs:640-733. Unlocked dungeons = leading dungeons (max 6) whose floor byte is not 255, so the
  -- roll Next(0, dngs) never reaches 6: the Demon Shaft slot cannot be rolled (upstream, D4 keep).
  local function generate(k)
    local floors = Q.floors()
    local dngs = 0
    for id = 0, 5 do
      if floors[id] ~= nil and floors[id] ~= -1 then dngs = dngs + 1 else break end
    end
    local retries, dungeon, enemy_idx, enemy_id = 0, 0, 0, 0
    while true do
      dungeon = E.rng.next(0, dngs)
      enemy_idx = E.rng.next(0, 4)                  -- DBCEnemies.Length for every dungeon (SideQuestManager.cs:660-709)
      if dungeon == 0 and Q.get("first_monster_quest_done") == 0 then enemy_idx = 1 end   -- first quest: Dashers (:667)
      enemy_id = IDS[dungeon][enemy_idx + 1]
      local dup = false
      for _, o in ipairs(NPCS) do if Q.get("mq_" .. o.name .. "_enemy") == enemy_id then dup = true end end
      if not dup then break end
      retries = retries + 1
      if retries > 50 then break end                -- give up and allow the duplicate (:722)
    end
    local kills = E.rng.next(8, 19)
    Q.set("mq_" .. k .. "_dungeon", dungeon)
    Q.set("mq_" .. k .. "_enemyidx", enemy_idx)
    Q.set("mq_" .. k .. "_left", kills)
    Q.set("mq_" .. k .. "_enemy", enemy_id)
    return dungeon, enemy_idx, kills
  end

  for _, o in ipairs(NPCS) do
    local k = o.name
    Q.on_sidequest(o.area, o.npc, function()
      local T = E.data.quest_text.monster[k]
      local function key(s) return "mq_" .. k .. "_" .. s end
      if Q.get(key("intro")) == 0 then Q.set(key("intro"), 1); return T.intro end
      local progress = Q.get(key("progress"))
      if progress == 0 then
        local dungeon, idx, kills = generate(k)
        Q.set(key("progress"), 1)
        return Q.fmt(T.assign_template, {count = kills, enemy = NAMES[dungeon][idx + 1], dungeon = D.names[dungeon]})
      elseif progress == 1 then
        local dungeon, idx = Q.get(key("dungeon")), Q.get(key("enemyidx"))
        return Q.fmt(T.still_on_quest_template, {enemy = NAMES[dungeon][idx + 1], dungeon = D.names[dungeon], count = Q.get(key("left"))})
      end
      if not Q.give(178) then return T.completed end   -- SideQuestManager.cs:884 MonsterQuestReward; stays "done" until it fits
      Q.set("first_monster_quest_done", 1)
      Q.set(key("progress"), 0)
      return T.completed
    end)
  end
end)
