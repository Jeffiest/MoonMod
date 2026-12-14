-- TQ-06 "Do you have any sidequests?" option and TQ-23 flavour / default replies.
-- Enhanced: Dialogues.cs:1409-1626 SetDialogueOptions (menu text), 520-870 (isSidequest branches per area), 546 (default reply),
-- TownCharacter.cs:526-575 (the option is the 4th choice of the outside menus and Yellow Drops' shop / storage menus; not the
-- storage keepers' menus). The engine adds the label to those menus (E20); this picks the reply when it is chosen.
E.feature("TQ-06", E.quests.NEEDS_OPTION, function(E)
  local Q = E.quests
  -- Which menus get the option (Dialogues.cs:1417-1433, TownCharacter.cs:526-575): the outside menus and the interior
  -- "Hello. / Do you have any sidequests?" menus of the four towns, and Yellow Drops' shop and storage menus. The engine's menu
  -- selector keeps it off the storage keepers' menus (Hag, Couscous, Basker, Enga) and drops it from shopkeepers while an ally walks.
  local MENUS = {
    {0, "outside"}, {0, "interior"}, {1, "outside"}, {1, "interior"}, {2, "outside"}, {2, "interior"}, {3, "outside"}, {3, "interior"},
    {23, "yd_shop"}, {23, "yd_storage"},
  }
  local added = {}
  local function add_options()
    for _, m in ipairs(MENUS) do
      local key = m[1] .. m[2]
      if not added[key] then
        local r = E.call("characters.talk_option_add", {area = m[1], label = Q.OPTION_LABEL, menu = m[2]})
        if not r and not added.fallback then
          -- an engine without the menu selector: one option per area, shown in every menu of it
          added.fallback = true
          Q.log_once("menu_selector", "TQ-06: characters.talk_option_add rejected the menu selector, adding the option to whole areas")
        end
        if not r and added.fallback then r = E.call("characters.talk_option_add", {area = m[1], label = Q.OPTION_LABEL}) end
        if r then added[key] = true end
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
