-- RS-37 monster-kill quest counting, RS-38 Samba's challenge, RS-39 Mayor's challenge.
-- Enhanced: Dungeon.cs:484-567 (CheckEnemyKill), 640-660 and SideQuestManager.cs:842-875 (which quests are active),
-- Dungeon.cs:831-1050 (CheckSidequests, SambaChallengeQuest, MayorQuest).
-- Flags (E.flag), agreed with the quests module:
--   mq_<macho|gob|jake|bonka>_progress (0 none, 1 active, 2 done), _dungeon, _enemy (the game's enemy id kills are matched against),
--   _enemyidx (quests module only), _left (kills left)
--   samba_progress (1 = the challenge is on offer), samba_done (1 = done)
--   mayor_sub (1 = challenge on offer, 2 = done), mayor_floor (the floor is mayor_floor - 1), mayor_ally (character id 0-5)
-- Ops: game.enemy_defeated (event), entities.query, player.get / player.state, dungeons.fountain_heal_set (E16), world.get.
-- "Animation id 26/27" (throwing, byte 0x21DC4484 = main_motion) is player.state().motion. Slots 0..7 are read with the all-slot query.
-- Deviations: Deaths are counted from game.enemy_defeated
-- (native_model_id) instead of scanning hp words; empty slots do not count as kills at floor start.
local QUESTS = {
  {npc = "macho", name = "quest_macho_done"}, {npc = "gob", name = "quest_gob_done"},
  {npc = "jake", name = "quest_jake_done"}, {npc = "bonka", name = "quest_bonka_done"},
}
local THROW = {[26] = true, [27] = true}
local DAGGERS = {[257] = true, [258] = true}
local CHAR_NO = {toan = 0, xiao = 1, goro = 2, ruby = 3, ungaga = 4, osmond = 5}

local function popup(name) local p = E.data.popups[name]; E.popup(p.text, p.ms) end
local function xeq(v) return v == 1 or v == true end

E.feature("monster_quests", function()
  local active = {}
  E.on_floor(function(f, reason)
    if reason == "new_floor" then
      for _, q in ipairs(QUESTS) do active[q.npc] = (E.flag("mq_" .. q.npc .. "_progress", 0) == 1) end   -- CheckCurrentDungeonQuests, read at floor start
    elseif reason == "left" then
      active = {}
    end
  end)
  E.on("game.enemy_defeated", function(ev)
    if E.floor.dungeon == 6 or not E.floor.in_dungeon then return end                    -- Dungeon.cs:693: not in Demon Shaft
    for _, q in ipairs(QUESTS) do
      local n = q.npc
      if active[n] and ev.native_model_id ~= nil and ev.native_model_id == E.flag("mq_" .. n .. "_enemy") then
        local left = E.flag("mq_" .. n .. "_left", 0) - 1
        if left < 0 then left = 0 end
        E.set_flag("mq_" .. n .. "_left", left)
        if left == 0 then
          popup(q.name)
          E.set_flag("mq_" .. n .. "_progress", 2)
          active[n] = false
        end
      end
    end
  end)
end)

E.feature("challenges", {"entities.query", "player.state"}, function()
  local C = {}                          -- per challenge: {check_done, active}
  local samba = {on_floor = false, checked = false, active = false}
  local mayor = {on_floor = false, checked = false, active = false}

  local off = false
  local function fountain(on)
    if on == not off then return end                        -- only send a change
    off = not on
    if E.has("dungeons.fountain_heal_set") then
      -- PNACH RS-76 pins healingSpeed at 10: the fountain tick does nothing, water included (thirst = false). An engine that
      -- only knows {enabled} refuses the extra field: retry with the plain form (HP only).
      if on then E.call("dungeons.fountain_heal_set", {enabled = true})
      elseif not E.call("dungeons.fountain_heal_set", {enabled = false, thirst = false}) then
        E.call("dungeons.fountain_heal_set", {enabled = false})
      end
    end
  end

  local function all_dead()                                       -- slots 0..7 all dead (enemieskilled == 8); empty slots count as dead
    local list = E.monsters_all()
    if not list then return false end                             -- no all-slot read: never complete on a guess
    for _, m in ipairs(list) do if m.slot < 8 and E.monster_alive(m) then return false end end
    return true
  end
  local function throwing()
    local st = E.call("player.state")
    return st and st.active and THROW[st.motion] or false
  end

  E.on_floor(function(f, reason)
    if reason == "new_floor" then
      fountain(true)                                              -- the game rewrote 0x21CE205C on a floor change
      samba.on_floor = f.dungeon == 4 and f.floor == 6 and xeq(E.flag("samba_progress"))   -- Dungeon.cs:831-836
      local m = false
      if f.dungeon == 6 and xeq(E.flag("mayor_sub")) then m = (f.floor == E.flag("mayor_floor", 0) - 1) end   -- :841-855
      mayor.on_floor = m
      samba.checked, samba.active, mayor.checked, mayor.active = false, false, false, false
    elseif reason == "left" then
      samba.on_floor, mayor.on_floor = false, false
      samba.active, mayor.active = false, false
      fountain(true)
    end
  end)

  E.every(E.ms(100), function()
    if not E.floor.in_dungeon then return end
    local walking = E.pad.walking()
    local pl = (samba.on_floor or mayor.on_floor) and E.call("player.get") or nil
    if not pl then return end
    if samba.on_floor then
      if not samba.checked and walking then                       -- floor active and HUD visible, once
        local w = pl.weapon
        local toan = pl.character == "toan"
        if toan and w and DAGGERS[w.item_no] then
          fountain(false)                                         -- 0x21CE205C = 0 (RS-76)
          popup("samba_quest_started")
          samba.active = true
        elseif toan then
          popup("samba_quest_not_started"); samba.active = false
        end                                                       -- any other character: no message (Dungeon.cs:928-944)
        samba.checked = true
      end
      if samba.active then
        local w = pl.weapon
        if not (w and DAGGERS[w.item_no]) or throwing() then
          E.after(E.ms(500), function() popup("samba_quest_cancelled") end)   -- Thread.Sleep(500) before the message
          samba.active = false
        elseif all_dead() then
          popup("samba_quest_completed")
          E.set_flag("samba_done", 1)
          samba.on_floor, samba.active = false, false
        end
      end
    end
    if mayor.on_floor then
      if not mayor.checked and walking then
        if CHAR_NO[pl.character] == E.flag("mayor_ally") then   -- 0x202A3570 == 0x21CE446A
          fountain(false)
          popup("mayor_quest_started")
          mayor.active = true
        else
          popup("mayor_quest_not_started"); mayor.active = false
        end
        mayor.checked = true
      end
      if mayor.active then
        if throwing() then
          E.after(E.ms(500), function() popup("mayor_quest_cancelled") end)
          mayor.active = false
        elseif all_dead() then
          popup("mayor_quest_completed")
          E.set_flag("mayor_sub", 2)
          mayor.on_floor, mayor.active = false, false
        end
      end
    end
  end)
  E.challenge_state = function() return {samba = samba, mayor = mayor} end
end)
