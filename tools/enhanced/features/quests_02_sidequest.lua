-- TQ-06 "Do you have any sidequests?" option and TQ-23 flavour / default replies.
-- Enhanced: Dialogues.cs:1409-1626 SetDialogueOptions (menu text), 520-870 (isSidequest branches per area), 546 (default reply),
-- TownCharacter.cs:640-700 (the option is the 4th choice of the outside menus, the storage keepers' menus, and Yellow Drops'
-- shop / storage menus). The engine adds the label to those menus (E20); this picks the reply when it is chosen.
E.feature("TQ-06", E.quests.NEEDS_OPTION, function(E)
  local Q = E.quests
  local AREAS = {0, 1, 2, 3, 23}                    -- the four Georama towns and Yellow Drops
  local added = {}
  local function add_options()
    for _, area in ipairs(AREAS) do
      if not added[area] then
        local r = E.call("characters.talk_option_add", {area = area, label = Q.OPTION_LABEL})
        if r then added[area] = true end
      end
    end
  end
  add_options()
  E.on("game.scene.entered", add_options)         -- retried until the engine takes them

  -- Enhanced: Dialogues.cs:536-546, 633-637, 719-728, 815. Entries with `src` 719 / 723 are the King's two lines.
  local function flavour(area, npc)
    for _, f in ipairs(E.data.town_text.sidequest_flavour) do
      if f.area == area and f.id == npc then
        if npc == 13107 then                          -- King: reacts to the Magical Lamp in the bag (Dialogues.cs:716)
          local has = Q.has_item(241, true, false)
          if (f.src == "Dialogues.cs:719") == has then return f.text end
        elseif npc == 14640 then                      -- Paige: only for Toan (Dialogues.cs:540)
          local t = E.call("party.town_active")
          if t and t.id == "toan" then return f.text end
          return nil
        else
          return f.text
        end
      end
    end
    return nil
  end

  E.on("game.npc.option", function(ev)
    if ev.option ~= Q.OPTION_LABEL then return end
    local npc = tonumber(ev.npc) or ev.npc
    local handler = Q.sq[ev.area] and Q.sq[ev.area][npc]
    local text = handler and handler({area = ev.area, npc = npc})
    text = text or flavour(ev.area, npc) or E.data.town_text.default_sidequest_reply
    E.call("characters.talk_override", {area = ev.area, npc = npc, text = text})
  end)
end)
