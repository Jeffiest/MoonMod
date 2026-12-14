-- Yellow Drops storage-side quests, both through the sidequest option (area 23, NPC byte ids 0 and 1).
-- Boss gate: all six characters recruited (Enhanced: byte 0x21CD9551 == 6, Dialogues.cs:1025, 1062).

-- TQ-16 Ledan's puzzle -> Magical Crystal 234. Enhanced: Dialogues.cs:1018-1056, SideQuestManager.cs:1215 CheckItemsForMCQuest,
-- TownCharacter.cs:1348-1358 (reward). Flags ledan_progress (0, 1 puzzle open, 2 rewarded), ledan_done (0, 1 solved, 2 paid).
E.feature("TQ-16", E.quests.NEEDS_OPTION, function(E)
  local Q = E.quests
  local ORDER = {167, 175, 150, 159}                -- bag slots 1-4, in order (SideQuestManager.cs:1218-1245)
  local function solved()
    local owned = Q.owned_order()
    for i, id in ipairs(ORDER) do if owned[i] ~= id then return false end end
    return true
  end
  Q.on_sidequest(23, 0, function()
    local T = E.data.quest_text.ledan
    local progress = Q.get("ledan_progress")
    if progress == 0 then
      if Q.party_count() ~= 6 then return T.boss_not_found end
      Q.set("ledan_progress", 1)                    -- the PNACH "talked" flag (A5C05C78.pnach:219-220)
      return T.intro_progress0
    elseif progress == 1 then
      if solved() then
        Q.set("ledan_done", 1)
        if Q.give(234) then Q.set("ledan_done", 2); Q.set("ledan_progress", 2) end
        return T.solved
      end
      Q.set("ledan_done", 0)
      return T.puzzle_hint
    end
    return T.already_rewarded
  end)
end)

-- TQ-17 the Storage keeper's challenge text and reward -> Map 233. Enhanced: Dialogues.cs:1056-1100, TownCharacter.cs:1360-1367.
-- The dungeon module runs the challenge: samba_progress (0 none, 1 active, 2 rewarded) and samba_done (set to 1 on success).
-- Not ported here: the C# also writes 255 to 0x21CDD7C6 on the first talk (Dialogues.cs:1070), a dungeon-progress byte for the
-- Moon Sea; the dungeon module owns that.
E.feature("TQ-17", E.quests.NEEDS_OPTION, function(E)
  local Q = E.quests
  Q.on_sidequest(23, 1, function()
    local T = E.data.quest_text.samba_storage
    local progress = Q.get("samba_progress")
    if progress == 0 then
      if Q.party_count() ~= 6 then return T.boss_not_found end
      Q.set("samba_progress", 1)                    -- A5C05C78.pnach:228-231
      return T.challenge_first
    elseif progress == 1 then
      if Q.get("samba_done") == 0 then return T.challenge_repeat end
      if Q.give(233) then Q.set("samba_progress", 2); Q.set("samba_done", 2) end
      return T.reward
    end
    return T.already_rewarded
  end)
end)
