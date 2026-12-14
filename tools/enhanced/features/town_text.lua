-- Town text replaced through the language-file layer: TQ-05 ("It's finished!" lines), TQ-09 text (fishing disabled for
-- allies), TQ-10 (Fairy King in Renee's house), TQ-11 (new-game intro). TQ-12 is reported, not coded (see below).
--
-- Enhanced: Dialogues.cs:3143-3204 (49 finished lines), Dialogues.cs:1696-1774 (fishing text, one per area),
--   Dialogues.cs:1776-1838 (Fairy King), Dialogues.cs:1840-1902 (intro "An Enhanced journey!!"). Enhanced writes these
--   as raw bytes into the loaded message memory; Chronicle replaces a message by its language-file key with text.set
--   (key = message file key + "." + message id, docs/api/assets.md, DC_Web docs/LOCALIZATION.md), applied when the
--   message file next loads.
-- The text itself comes from E.data.dialogue_town (already in language-file notation).
--
-- TQ-09's fishing text is set per walker, not at load (see fishing_text below).
--
-- KEYS: the message keys cannot be derived here. No lang-export of the disc is available on this machine (DC_Web
-- documents `darkcloud --export-text`, which needs the user's own data). Every entry is nil = verify in game: run the
-- export, find the message of the original line (Enhanced's own byte addresses name them: intro 0x20370A4E; Fairy
-- King 0x20425014; fishing 0x204334F6 area 0, 0x2042F628 area 1, 0x20429AD6 area 19, 0x204305B8 area 3), put the key
-- string in. Message files of the town talk are named like gedit.e01.e01talk (Norune), see LOCALIZATION.md. A nil key
-- is skipped and counted in the log once.
--
-- TQ-12 (the name token follows the walking ally): Enhanced rewrites every {name1} (bytes 250 250) of all loaded
-- dialogue to the ally's token (Dialogues.cs:2135-2184). Chronicle's {nameN} codes name a FIXED character (clsmes.cpp
-- CharaNameCode), not the walker, and text.set cannot reach native messages en masse, so this cannot be done with the
-- current ops. Needs an engine option "name token 1 = town walker" (report).

E.town = E.town or {}
-- The keys come from data/text_keys.lua (lang-export of the PAL data, plan/text-keys.md); tests may overwrite fields.
E.town.TEXT_KEYS = E.data.text_keys or {
  intro = nil, fairy_king_renee = nil,
  fishing_disabled = {[0] = nil, [1] = nil, [19] = nil, [3] = nil},   -- per MapNo
  finished = {norune = {}, matataki = {}, queens = {}, muska = {}},
}

E.feature("town_text", {"text.set"}, function(E)
  local KEYS = E.town.TEXT_KEYS
  local texts = E.data.town_text
  local finished = E.data.finished_dialogue
  local AREA_OF_FISHING_TEXT = {norune = 0, matataki = 1, queens = 19, muska = 3}

  local set, skipped = 0, 0
  local function put(key, text)
    if not key then skipped = skipped + 1; return end
    local ok, err = E.call("text.set", {key = key, text = text})
    if ok then set = set + 1
    else E.log("warn", "town_text: " .. key .. " not set: " .. tostring(err and err.message)) end
  end

  put(KEYS.intro, texts.intro_norune_new_game)                       -- Dialogues.cs:1842
  put(KEYS.fairy_king_renee, texts.fairy_king_renee_house)           -- Dialogues.cs:1778
  -- TQ-09: "Only Toan is able to fish here." is Enhanced's text only while an ally walks (TownCharacter.cs:1069-1096,
  -- Dialogues.cs:1696-1715; the map reload restores the original for Toan). text.set lasts while the mod is loaded and
  -- applies on the next message-file load, so it is set when an ally is chosen (before the map reload that follows) and
  -- cleared when Toan walks again (town_allies tells the walker, E.town.walker_changed). Review finding 22.
  local fishing_set = false
  local function fishing_text(ally)
    if ally == fishing_set then return end
    fishing_set = ally
    for name, text in pairs(texts.fishing_disabled) do
      local key = KEYS.fishing_disabled[AREA_OF_FISHING_TEXT[name]]
      if not key then
        if ally then skipped = skipped + 1 end
      elseif ally then
        local ok, err = E.call("text.set", {key = key, text = text})
        if not ok then E.log("warn", "town_text: " .. key .. " not set: " .. tostring(err and err.message)) end
      else
        E.call("text.clear", {key = key})
      end
    end
  end
  table.insert(E.town.walker_listeners, function(id) fishing_text(id ~= "toan") end)
  for area, rows in pairs(finished) do                               -- Dialogues.cs:3143-3204
    for _, row in ipairs(rows) do
      put(KEYS.finished[area] and KEYS.finished[area][row.npc], row.text)
    end
  end
  if skipped > 0 then
    E.log("info", ("town_text: %d messages set, %d skipped (message keys not known yet)"):format(set, skipped))
  end
  E.town.text_counts = {set = set, skipped = skipped}
end)
