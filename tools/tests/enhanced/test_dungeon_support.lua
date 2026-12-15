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
  -- ops the test lists as unsupported stay unsupported (the helpers below would otherwise define them again)
  local no = {}
  for _, p in ipairs(opts.unsupported or {}) do no[p] = true end
  local raw_define = fake.define_op
  function fake:define_op(path, fn) if not no[path] then return raw_define(self, path, fn) end end
  local st = {walking = true, calls = {}, chests = {}, selection = nil, motion = 0, character = nil}
  G.st = st
  local function rec(name, a) st.calls[#st.calls + 1] = {name = name, args = a}; return a end
  function G.calls(a, b) local name = b or a; local t = {}; for _, c in ipairs(st.calls) do if c.name == name then t[#t + 1] = c.args end end; return t end

  -- All 15 monster slots as entities.query{all=true} gives them (state: -1 empty, 0 dead, 1 dormant, 2 awake); st.no_all = an engine
  -- without the all-slot read; st.no_monsters_left = a world.get without monsters_left.
  local function all_slots()
    local out = {}
    for slot, m in pairs(fake.s.monsters) do
      out[#out + 1] = {id = "chronicle:monster-slot:" .. slot, entity_id = "chronicle:monster:" .. slot .. ":" .. m.generation, type = "monster",
        slot = slot, revealed = m.revealed, state = m.hp <= 0 and 0 or (m.dormant and 1 or 2),
        definition = {kind = m.kind or 0, family = 0, name_id = 0, drop_item = m.drop_item or -1},
        health = {current = m.hp, maximum = m.max_hp}, combat = {defense = m.defense, reward_exp = m.exp, reward_money = m.money},
        position = m.position, native_model_id = m.native_model_id}
    end
    table.sort(out, function(x, y) return x.slot < y.slot end)
    return out
  end
  local base_query = fake.game.entities.query
  fake:define_op("entities.query", function(a)
    if type(a) == "table" and a.all then
      if st.no_all then return nil, {code = "invalid", message = "unsupported entity query filter"} end
      if fake.s.context ~= "dungeon" then return nil, {code = "failed", message = "no active dungeon entity state"} end
      local l = all_slots()
      return {type = "monster", count = #l, entities = l}
    end
    local r = base_query(a)
    if r and st.awake_only then       -- the real op lists only awake monsters
      local keep = {}
      for _, m in ipairs(r.entities) do if not fake.s.monsters[m.slot].dormant then keep[#keep + 1] = m end end
      r.entities, r.count = keep, #keep
    end
    return r
  end)
  fake:define_op("world.get", function()
    local s = fake.s
    local in_dun = s.context == "dungeon"
    local r = {context = in_dun and "dungeon" or "georama", day = s.day, area_id = 0, dungeon_id = in_dun and s.dungeon_id or nil,
               floor_id = in_dun and s.floor or nil}
    if in_dun then
      r.walking = st.walking; r.back_floor = st.on_back and true or false; r.paused = (not st.walking) or nil
      if st.paused ~= nil then r.paused = st.paused end
      if st.no_paused then r.paused = nil end
      if not st.no_monsters_left then
        local n = 0
        for _, m in pairs(s.monsters) do if m.hp > 0 then n = n + 1 end end
        r.monsters_left = n
      end
    end
    return r
  end)
  fake:define_op("player.state", function()
    if fake.s.context ~= "dungeon" then return {active = false} end
    return {active = true, character = st.character or fake.s.active, motion = st.motion, action_no = 0, action_on = 0}
  end)
  local base_quick = fake.game.items.quick_slots
  fake:define_op("items.quick_slots", function()
    local q = base_quick()
    if q and not st.no_selected then for _, e in ipairs(q) do e.selected = (e.slot == (st.selected or fake.s.quick_selected)) end end
    return q
  end)
  local base_remove = fake.game.items.remove
  fake:define_op("items.remove", function(a)
    if a.quick_slot then
      st.removed_from = a.quick_slot
      local q = fake.s.quick[a.quick_slot]
      if not q or q.item_no ~= a.id or (q.count or 0) < 1 then return nil, {code = "failed", message = "empty slot"} end
      q.count = q.count - 1
      if q.count == 0 then q.item_no = nil end
      return {removed = 1}
    end
    return base_remove(a)
  end)
  -- input.pad_get: the game's pad word (keyboard included); only when opts.pad_get. st.pad_word wins; else built from held gamepad keys.
  if opts.pad_get then
    local KEYS = {L2 = 1, R2 = 2, leftshoulder = 4, rightshoulder = 8, y = 16, b = 32, a = 64, x = 128, back = 256, leftstick = 512,
                  rightstick = 1024, start = 2048, dpup = 4096, dpright = 8192, dpdown = 16384, dpleft = 32768}
    fake:define_op("input.pad_get", function()
      st.pad_calls = (st.pad_calls or 0) + 1
      local w = st.pad_word or 0
      for k, bit in pairs(KEYS) do if fake.s.held["Gamepad:" .. k] or fake.s.held["Key:" .. k] then w = w | bit end end
      return {buttons = w}
    end)
  end
  local base_get = fake.game.player.get
  fake:define_op("player.get", function()
    local r = base_get()
    if r and st.weapon then r.weapon = st.weapon end
    return r
  end)
  fake:define_op("dungeons.selection", function() return st.selection end)
  fake:define_op("dungeons.chests_get", function(a)
    if fake.s.context ~= "dungeon" then return nil, {code = "failed", message = "not in a dungeon"} end
    if a and a.back_floor then
      if st.no_back_get then return nil, {code = "invalid", message = "chests_get takes no arguments"} end
      return {back_floor = true, chests = st.back_chests or {}}
    end
    return {back_floor = st.on_back and true or false, chests = st.chests}
  end)
  -- the shared strict stubs (engine_stubs.lua) with recorders in the shapes the tests read; ops the test lists as unsupported stay out
  local want = {"dungeons.chests_set", "dungeons.clown_rewards_set", "dungeons.deepest_floor_set", "dungeons.fountain_heal_set", "dungeons.leave",
                "player.tuning_set", "combat.register_player_formula", "items.attachment_give", "items.definition_set", "game.constants_set",
                "game.return_to_title", "render.fov_scale_set", "render.fov_scale_clear", "audio.se_mute_set", "audio.se_mute_clear", "audio.bgm_stop"}
  if opts.battle_bgm_rule then want[#want + 1] = "dungeons.battle_bgm_rule_set" end   -- the merged engine's rule op (opt in)
  local paths = {}
  for _, p in ipairs(want) do if not no[p] then paths[#paths + 1] = p end end
  fake:engine_ops(paths, {
    ["dungeons.chests_set"] = function(a) rec("chests_set", a); st.chests_set = a; st.sets = st.sets or {}; st.sets[a.back_floor and "back" or "front"] = a end,
    ["dungeons.clown_rewards_set"] = function(a) rec("clown", a); st.clown = a end,
    ["dungeons.deepest_floor_set"] = function(a) rec("deepest", a) end,
    ["dungeons.fountain_heal_set"] = function(a) rec("fountain", a); st.fountain = a.enabled; st.fountain_args = a end,
    ["dungeons.leave"] = function() rec("leave", {}); st.left = (st.left or 0) + 1 end,
    ["player.tuning_set"] = function(a) rec("tuning", a); st.tuning = a end,
    ["combat.register_player_formula"] = function(a) rec("formula", a); st.formula = a end,
    ["items.attachment_give"] = function(a) rec("attachment", a) end,
    ["items.definition_set"] = function(a) rec("itemdef", a) end,
    ["game.constants_set"] = function(a) rec("constants", a); st.constants = a end,
    ["game.return_to_title"] = function() st.title = (st.title or 0) + 1 end,
    ["render.fov_scale_set"] = function(a) rec("fov", a); st.fov = a.scale end,
    ["render.fov_scale_clear"] = function() st.fov = nil end,
    ["audio.se_mute_set"] = function(a) rec("mute", a); st.mute = a end,
    ["audio.se_mute_clear"] = function() st.mute = nil end,
    ["audio.bgm_stop"] = function() st.bgm_stops = (st.bgm_stops or 0) + 1 end,
    ["dungeons.battle_bgm_rule_set"] = function(a) rec("bgm_rule", a); st.bgm_rule = a end,
  })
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

-- A chest list as dungeons.chests_get gives it: the real slot number (0-based) in .chest. holes = {slot, ...} leaves those slot numbers out
-- (mimics and unused boxes are not listed), the remaining ids take the remaining slots in order.
function S.chests(ids, holes)
  local skip = {}
  for _, h in ipairs(holes or {}) do skip[h] = true end
  local t, slot = {}, 0
  for _, id in ipairs(ids) do
    while skip[slot] do slot = slot + 1 end
    t[#t + 1] = {chest = slot, large = false, opened = false, item_id = id, x = slot, z = slot}
    slot = slot + 1
  end
  return t
end

return function() end
