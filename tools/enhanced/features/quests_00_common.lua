-- Quests and town dialogue: shared helpers (E.quests). Ported from DarkCloud-Enhanced Dialogues.cs, SideQuestManager.cs,
-- TownCharacter.cs (Enhanced: file:line cited where each rule lives). Flags are kept with E.flag / E.set_flag instead of the
-- unused save bytes 0x21CE43FE-0x21CE449F listed in Resources/enhancedmodflagaddresses.txt.
--
-- Engine ops used (ENGINE_OPS.md): E20 characters.talk_override {area,npc,text}, characters.talk_option_add {area,label},
-- events game.npc.talk {area,npc,talker} and game.npc.option {area,npc,option}; E21 game.fish.caught {fish_id,size,area},
-- fishing.points_add {amount}, fishing.weights_set {multiplier,except}, fishing.visible_set {area,visible};
-- E22 player.caps_set; E23 items.storage {items, attachments}; items.attachments_bag (E5);
-- items.owned first_slot; dungeons.limit_zone_set; fishing.points_multiplier_set.
-- The talk event's `npc` is the game's NPC id as the C# uses it: the 16-bit character id in the four Georama towns and Sun & Moon,
-- the byte id in Brownboo (area 14) and Yellow Drops (area 23); `talker` is the walking character id ("toan" or nil = Toan).

local Q = {hooks = {}, sq = {}}
E.quests = Q
Q.OPTION_LABEL = "Do you have any sidequests?"   -- Enhanced: Dialogues.cs:1417 (4th talk option)

-- {%name%} placeholders (the C# string concatenations, see the comments in data/dialogue_town.lua).
function Q.fmt(template, vars)
  return (template:gsub("{%%([%w_]+)%%}", function(k)
    local v = vars and vars[k]
    if v == nil then return "" end
    return tostring(v)
  end))
end

-- Flags are numbers; another module may store a boolean (town_credits.lua stores game_cleared as true), so map true/false to 1/0.
function Q.get(name)
  local v = E.flag(name, 0)
  if v == true then return 1 elseif v == false or v == nil then return 0 end
  return v
end

-- Run fn when the saved state has been loaded (first non-title scene and every save load). Uses E.on_state_loaded from core.lua;
-- falls back to the game.save.loaded event on a core without it.
function Q.on_state_loaded(fn)
  if E.on_state_loaded then E.on_state_loaded(fn) else E.on("game.save.loaded", fn) end
end

-- Log a warning once per key (optional engine ops that are missing, shapes the engine does not report).
local logged = {}
function Q.log_once(key, text)
  if logged[key] then return end
  logged[key] = true
  E.log("warn", text)
end
function Q.set(name, v) E.set_flag(name, v) end

-- An item or weapon number from a number, a {item_no|id|native_item_no} table or "chronicle:item:N" / "chronicle:weapon:N".
function Q.idnum(v)
  if type(v) == "number" then return v end
  if type(v) == "table" then return Q.idnum(v.item_no or v.native_item_no or v.id) end
  if type(v) == "string" then
    local n = v:match("^chronicle:%a+:(%d+)$") or v:match("^(%d+)$")
    return n and tonumber(n) or nil
  end
  return nil
end

-- Item number -> first bag slot (index into item_pack.item[], 0-based) from items.owned entries' first_slot. Returns the table,
-- or nil when the engine does not report first_slot.
function Q.first_slots()
  local r = E.call("items.owned")
  if type(r) ~= "table" then return nil end
  local out, any = {}, false
  for _, it in ipairs(r.items or {}) do
    local n = Q.idnum(it)
    if n and type(it) == "table" and type(it.first_slot) == "number" then out[n] = it.first_slot; any = true end
  end
  return any and out or nil
end

-- Item ids held, in the order items.owned lists them (bag cells first, then quick slots; first appearance only).
-- Only the fallback for engines without first_slot.
function Q.owned_order()
  local out = {}
  local r = E.call("items.owned")
  if type(r) == "table" then
    for _, it in ipairs(r.items or {}) do out[#out + 1] = Q.idnum(it) end
  end
  return out
end

-- Attachment ids in the bag. items.owned never lists attachments; they come from items.attachments_bag (E5). Without that op the
-- bag's attachments are not counted (logged once) and only the rest of the collection is.
function Q.bag_attachments()
  local out = {}
  if not E.has("items.attachments_bag") then
    Q.log_once("attachments_bag", "quests: items.attachments_bag is missing, bag attachments are not counted (Pickle)")
    return out
  end
  local r = E.call("items.attachments_bag")
  local list = type(r) == "table" and (r.attachments or r.items or r) or {}
  for _, it in ipairs(list) do local n = Q.idnum(it); if n then out[#out + 1] = n end end
  return out
end

-- Set of item ids the player carries (bag, active slots, bag attachments) and optionally the house storage (E23).
function Q.item_set(bag, storage)
  local set = {}
  if bag then
    local r = E.call("items.owned")
    if type(r) == "table" then
      for _, it in ipairs(r.items or {}) do local n = Q.idnum(it); if n then set[n] = true end end
    end
    for _, n in ipairs(Q.bag_attachments()) do set[n] = true end
    local q = E.call("items.quick_slots")
    if type(q) == "table" then
      for _, s in ipairs(q) do local n = Q.idnum(s.item_no); if n and (s.count or 0) > 0 then set[n] = true end end
    end
  end
  if storage then
    local s = E.call("items.storage")
    if type(s) == "table" then
      for _, it in ipairs(s.items or {}) do local n = Q.idnum(it); if n and n > 0 then set[n] = true end end
      for _, it in ipairs(s.attachments or {}) do local n = Q.idnum(it); if n and n > 0 then set[n] = true end end
    end
  end
  return set
end

-- Enhanced: SideQuestManager.cs:1147 CheckItemQuestReward(itemID, checkinv, checkstorage)
function Q.has_item(id, bag, storage)
  if bag == nil then bag = true end
  if storage == nil then storage = true end
  return Q.item_set(bag, storage)[id] == true
end

-- Enhanced: SideQuestManager.cs:1181 CheckWeapon(weaponID): a weapon of that id in any character's bag or in storage.
function Q.has_weapon(id)
  local w = E.call("weapons.get", id)
  if type(w) == "table" and (w.owned_count or 0) > 0 then return true end
  local s = E.call("items.storage")
  if type(s) == "table" then
    for _, it in ipairs(s.weapons or {}) do if Q.idnum(it) == id then return true end end
  end
  return false
end

-- Put an item in the bag; false (and a notice) when it did not fit.
function Q.give(id)
  local r = E.call("items.give", {id = id})
  if type(r) == "table" and (r.added or 0) > 0 then return true end
  E.call("ui.notify", {message = "Your bag is full. Make room and talk again."})
  return false
end

-- Recruited characters among the six retail ones (Enhanced reads the byte 0x21CD9551, which counts only those); characters.list
-- also reports characters other mods registered.
local RETAIL = {toan = true, xiao = true, goro = true, ruby = true, ungaga = true, osmond = true}
function Q.party_count()
  local n = 0
  local r = E.call("characters.list")
  if type(r) == "table" then for _, c in ipairs(r) do if c.in_party and RETAIL[c.id] then n = n + 1 end end end
  return n
end

-- Dungeon id -> deepest floor reached (-1 = still locked: the C# byte 0xFF at 0x21CDD80B + id).
function Q.floors()
  local out = {}
  local r = E.call("dungeons.list")
  if type(r) == "table" then
    local list = r.dungeons or r
    for _, d in ipairs(list) do
      if d.native_id ~= nil and type(d.deepest_floor_reached) == "number" then out[d.native_id] = d.deepest_floor_reached end
    end
  end
  return out
end

-- Talk events ------------------------------------------------------------------------------------------------------------
-- Hooks: Q.hook(priority, fn(ev) -> text|nil). The first to return text wins and is applied with characters.talk_override.
function Q.hook(priority, fn)
  table.insert(Q.hooks, {p = priority, fn = fn})
  table.sort(Q.hooks, function(a, b) return a.p < b.p end)
end

local talk_registered = false
function Q.ensure_talk()
  if talk_registered then return end
  talk_registered = true
  E.on("game.npc.talk", function(ev)
    local npc = tonumber(ev.npc) or ev.npc
    local e = {area = ev.area, npc = npc, talker = ev.talker}
    for _, h in ipairs(Q.hooks) do
      local text = h.fn(e)
      if text then
        E.call("characters.talk_override", {area = e.area, npc = npc, text = text, once = true})   -- sticky in the engine: this talk only
        return
      end
    end
  end)
end

-- Sidequest-option handlers: Q.on_sidequest(area, npc, fn(ev) -> text). Looked up by the TQ-06 option handler.
function Q.on_sidequest(area, npc, fn)
  Q.sq[area] = Q.sq[area] or {}
  Q.sq[area][npc] = fn
end

Q.NEEDS_OPTION = {"characters.talk_override", "characters.talk_option_add", "game.npc.option"}
