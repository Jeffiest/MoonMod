-- Shared helpers for test_dungeon*.lua, test_options*.lua, test_cheats*.lua (not a test itself).
-- require("test_dungeon_support") loads this file; the helpers are in package.loaded.enh_dev_support.
-- new_game builds a mod from core + data + only the dungeon_/cheats_/options_ features, so other builders' files
-- cannot break these tests, and adds the engine ops those features need to the fake with fake:define_op.
local S = {}
package.loaded.enh_dev_support = S

local function read(p) local f = assert(io.open(p, "rb")); local s = f:read("a"); f:close(); return s end

function S.build(root, prefixes)
  local base = root .. "/tools/enhanced"
  local function ls(dir, glob)
    local t = {}
    local p = io.popen('ls "' .. dir .. '"/' .. glob .. ' 2>/dev/null')
    for l in p:lines() do t[#t + 1] = l end
    p:close(); table.sort(t); return t
  end
  local parts = {read(base .. "/src/core.lua") .. "\n"}
  for _, f in ipairs(ls(base .. "/data", "*.lua")) do parts[#parts + 1] = "do\n" .. read(f) .. "\nend\n" end
  for _, f in ipairs(ls(base .. "/features", "*.lua")) do
    local name = f:match("[^/]+$")
    for _, pre in ipairs(prefixes) do
      if name:find("^" .. pre) then parts[#parts + 1] = "do\n" .. read(f) .. "\nend\n"; break end
    end
  end
  local tail = read(base .. "/src/main_tail.lua")
  tail = tail:gsub("\nreturn mod%s*$", "\nmod.E = E\nreturn mod\n")
  parts[#parts + 1] = tail
  return table.concat(parts)
end

-- opts as T.new_game plus: ops = list of extra op groups to define ("dungeon", "chests", "constants", "audio", "return"),
-- no_load. Returns G = {fake, E, game, tick, emit, st} where G.st is the state of the extra ops.
function S.new_game(T, opts)
  opts = opts or {}
  local fake = T.Fake.new(opts)
  local G = {fake = fake, game = fake.game, moonmod = fake.moonmod}
  function G.tick(_, n) fake:tick(n) end
  function G.emit(_, name, payload) return fake:emit(name, payload) end
  local st = {walking = true, calls = {}, chests = {}, selection = nil, action_no = 0, character = nil}
  G.st = st
  local function rec(name, a) st.calls[#st.calls + 1] = {name = name, args = a}; return a end
  function G.calls(a, b) local name = b or a; local t = {}; for _, c in ipairs(st.calls) do if c.name == name then t[#t + 1] = c.args end end; return t end

  fake:define_op("world.get", function()
    local s = fake.s
    local in_dun = s.context == "dungeon"
    local r = {context = in_dun and "dungeon" or "georama", day = s.day, area_id = 0, dungeon_id = in_dun and s.dungeon_id or nil,
               floor_id = in_dun and s.floor or nil}
    if in_dun then r.walking = st.walking; r.back_floor = s.back_floor end
    return r
  end)
  fake:define_op("player.state", function()
    if fake.s.context ~= "dungeon" then return {active = false} end
    return {active = true, character = st.character or fake.s.active, action_no = st.action_no, action_on = 0}
  end)
  local base_get = fake.game.player.get
  fake:define_op("player.get", function()
    local r = base_get()
    if r and st.weapon then r.weapon = st.weapon end
    return r
  end)
  fake:define_op("dungeons.selection", function() return st.selection end)
  fake:define_op("dungeons.chests_get", function()
    if fake.s.context ~= "dungeon" then return nil, {code = "failed", message = "not in a dungeon"} end
    return {back_floor = fake.s.back_floor, chests = st.chests}
  end)
  fake:define_op("dungeons.chests_set", function(a) rec("chests_set", a); st.chests_set = a; return {changed = true} end)
  fake:define_op("dungeons.clown_rewards_set", function(a) rec("clown", a); st.clown = a; return {changed = true} end)
  fake:define_op("dungeons.deepest_floor_set", function(a) rec("deepest", a); return {changed = true} end)
  fake:define_op("dungeons.fountain_heal_set", function(a) rec("fountain", a); st.fountain = a.enabled; return {changed = true} end)
  fake:define_op("dungeons.leave", function() rec("leave", {}); st.left = (st.left or 0) + 1; return {queued = true} end)
  fake:define_op("player.tuning_set", function(a) rec("tuning", a); st.tuning = a; return {tuning = a} end)
  fake:define_op("combat.register_player_formula", function(a) rec("formula", a); st.formula = a; return {id = a.id} end)
  fake:define_op("items.attachment_give", function(a) rec("attachment", a); return {added = true} end)
  fake:define_op("items.definition_set", function(a) rec("itemdef", a); return {changed = true} end)
  fake:define_op("game.constants_set", function(a) rec("constants", a); st.constants = a; return {changed = true} end)
  fake:define_op("game.return_to_title", function() st.title = (st.title or 0) + 1; return {queued = true} end)
  fake:define_op("render.fov_scale_set", function(a) rec("fov", a); st.fov = a.scale; return {} end)
  fake:define_op("render.fov_scale_clear", function() st.fov = nil; return {} end)
  fake:define_op("audio.se_mute_set", function(a) rec("mute", a); st.mute = a; return {} end)
  fake:define_op("audio.se_mute_clear", function() st.mute = nil; return {} end)
  fake:define_op("audio.bgm_stop", function() st.bgm_stops = (st.bgm_stops or 0) + 1; return {} end)
  -- entities.set_stats with the E11 fields: strip them, remember them, pass the rest to the fake.
  local base_stats = fake.game.entities.set_stats
  st.e11 = {}
  fake:define_op("entities.set_stats", function(a)
    local e11, rest, only = {}, {}, true
    for k, v in pairs(a) do
      if k == "item_resist" or k == "gold_drop_chance" or k == "anger_frames" then e11[k] = v else rest[k] = v; if k ~= "entity" then only = false end end
    end
    if next(e11) then st.e11[a.entity] = st.e11[a.entity] or {}; for k, v in pairs(e11) do st.e11[a.entity][k] = v end end
    if only then return {entity = a.entity, changed = true} end
    return base_stats(rest)
  end)
  for _, id in ipairs(opts.item_ids or {90, 175, 177, 178, 233, 234, 171, 173, 243, 172, 241}) do fake:define_item(id) end

  local text = S.build(T.root, {"cheats_", "dungeon_", "options_"})
  local chunk = assert(load(text, "@enhanced-dev-build", "t"))
  G.mod = chunk()
  G.E = G.mod.E
  if not opts.no_load then G.mod.on_load() end
  return G
end

-- A chest list as dungeons.chests_get gives it.
function S.chests(ids)
  local t = {}
  for i, id in ipairs(ids) do t[i] = {chest = i, large = false, opened = false, item_id = id, x = i, z = i} end
  return t
end

return function() end
