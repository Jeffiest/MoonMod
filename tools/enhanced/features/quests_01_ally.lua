-- TQ-04 ally dialogue. Enhanced: Dialogues.cs:202-1118 SetDialogue (the per-area NPC loops), 1904 ChangeDialogue,
-- 497-503 / 205-229 (alternation resets on ally or area change), 1136 (llama 14132 is not talkable).
-- Each NPC has two lines per ally; talking to the same NPC alternates first / second. Decision D4: the area-38 line
-- overwrite slip of the C# (Dialogues.cs:275/328/382/436/490 assign into the wrong arrays) is NOT copied: Dark Heaven Castle has one
-- speaker whose first / second lines alternate like everyone else's.
E.feature("TQ-04", {"characters.talk_override", "game.npc.talk"}, function(E)
  local Q = E.quests
  local state = {area = nil, talker = nil, alt = {}}
  local LLAMA = 14132

  local function is_ally(talker) return talker ~= nil and talker ~= "toan" end

  -- priority 5: bookkeeping only. Enhanced: Dialogues.cs:205-229 resets customDialoguesCheck when the area or the ally changes.
  Q.hook(5, function(ev)
    if ev.area ~= state.area or ev.talker ~= state.talker then
      state.area, state.talker, state.alt = ev.area, ev.talker, {}
    end
    return nil
  end)

  Q.hook(50, function(ev)
    if not is_ally(ev.talker) or ev.npc == LLAMA then return nil end
    local area = E.data.ally_dialogue[ev.area]
    local lines = area and area.lines[ev.talker]
    if not lines then return nil end
    local idx
    if area.key == "id" then
      for i, id in ipairs(area.npcs) do if id == ev.npc then idx = i - 1 break end end
    elseif area.key == "byte" then
      idx = ev.npc
    end                                              -- "single" (Dark Heaven): no index
    local first, second
    if area.key == "single" then first, second = lines.first, lines.second
    elseif idx ~= nil then first, second = lines.first[idx], lines.second[idx] end
    if first == nil then return nil end
    -- Dark Heaven (area 38) shares one alternation slot whatever the npc (Dialogues.cs:1088-1099)
    local key = area.key == "single" and "single" or tostring(ev.npc)
    local flip = state.alt[key] == 1               -- Enhanced: Dialogues.cs:1904 flips 0 <-> 1 once per talk
    state.alt[key] = flip and 0 or 1
    return (flip and second) or first
  end)

  -- priority 90: Brownboo villagers say "Hello." to Toan. Enhanced: Dialogues.cs:996.
  Q.hook(90, function(ev)
    if ev.area ~= 14 or is_ally(ev.talker) then return nil end
    for _, id in ipairs(E.data.ally_dialogue[14].npcs) do
      if id == ev.npc then return E.data.quest_text.cool.default_non_ally end
    end
    return nil
  end)

  Q.ensure_talk()
end)
