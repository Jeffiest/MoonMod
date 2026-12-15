-- TQ-06 "Do you have any sidequests?" option and TQ-23 flavour / default replies.
-- Enhanced: Dialogues.cs:1409-1626 SetDialogueOptions (menu text), 520-870 (isSidequest branches per area), 546 (default reply),
-- TownCharacter.cs:526-575 (the option is the 4th choice of the outside menus and Yellow Drops' shop / storage menus; not the
-- storage keepers' menus). The engine adds the label to those menus (E20); this picks the reply when it is chosen.
E.feature("TQ-06", E.quests.NEEDS_OPTION, function(E)
  local Q = E.quests
  -- Which menus get the option (Dialogues.cs:1417-1433, TownCharacter.cs:526-575): the outside menus and the interior
  -- "Hello. / Do you have any sidequests?" menus of the four towns, and Yellow Drops' shop and storage menus, but not the storage
  -- keepers' menus (Hag, Couscous, Basker, Enga) in the towns. The engine (TOWN TalkOptionAdd) takes `menus` / `except_menus`
  -- (kinds outside, interior, plain, shop, storage) and keeps ONE rule per (mod, area, label), so there is one call per area.
  -- Not expressible: "not for shopkeepers while an ally walks" (only_while_toan is per rule, not per kind): shopkeepers keep the
  -- option with an ally, which GAPS.md lists.
  local RULES = {
    {area = 0, menus = {"outside", "interior", "shop"}, except_menus = {"storage"}},
    {area = 1, menus = {"outside", "interior", "shop"}, except_menus = {"storage"}},
    {area = 2, menus = {"outside", "interior", "shop"}, except_menus = {"storage"}},
    {area = 3, menus = {"outside", "interior", "shop"}, except_menus = {"storage"}},
    {area = 23, menus = {"shop", "storage"}},
  }
  local added = {}
  local function add_options()
    for _, rule in ipairs(RULES) do
      if not added[rule.area] then
        local r, err = E.call("characters.talk_option_add",
          {area = rule.area, label = Q.OPTION_LABEL, menus = rule.menus, except_menus = rule.except_menus})
        if r then added[rule.area] = true
        else Q.log_once("option_" .. rule.area, "TQ-06: characters.talk_option_add refused for area " .. rule.area .. ": " .. tostring(err and err.message)) end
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
    E.call("characters.talk_override", {area = ev.area, npc = npc, text = text, once = true})   -- sticky otherwise: it would become the greeting
  end)
end)
