-- Fake Chronicle adapter for the Dark Cloud Enhanced mod (mods/gundorada.enhanced), used by tools/tests/enhanced/run.lua.
--
-- Fake.new(opts) builds a fake world and returns it (and installs the globals `moonmod` and `game` unless
-- opts.install == false). Argument checks and result shapes follow the REAL adapter source,
-- ports/chronicle/moonfactory-chronicle.patch (patch line numbers below), and the docs; where neither names a shape the
-- result is marked INFERRED. A fake that accepts anything proves nothing, so unknown fields are refused, as the real
-- handlers do, with `nil, {code, message}`.
--
-- opts: settings (overrides of the mod.json defaults; a setting mod.json does not declare is an error unless
--       opts.allow_undeclared), supports (extra op / event paths reported supported, e.g. "ui.message_box" or
--       "game.save.written"), unsupported (op paths to make unsupported), fail_ops ({[path] = true}: the op fails),
--       context ("title" | "town" | "dungeon", default "town"), dungeon_id, floor, back_floor, day, party_size (1-6, default 6),
--       items ({[item_no] = name} item definitions), texts ({[key] = text} language-file messages), bag_capacity (default 40),
--       mod_json (path; default mods/gundorada.enhanced/mod.json under the repository root).
--
-- The world is fake.s: chars[id] {hp,max_hp,water,max_water,status,in_party}, active, gilda, bag (ordered cells), quick (3 slots),
-- item_defs, weapon_defs[item_no], weapons[char][slot], equipped[char], shops[n].items, prices[item_no], context,
-- dungeon_id/floor/back_floor/day/time_fraction, monsters[slot], notices, message_boxes, texts, slot, save, storage, input state.
--
-- Operations implemented (doc file:line; patch line of the real handler). Paths are the `moonmod.api.supports` /
-- `game.<domain>.<op>` names; supports() is true for exactly these plus opts.supports:
--   save.get(key) / save.set(key, value) / save.slot_id()   runtime.md:26-58 ; patch 54198 / 54230 / 43667
--   ui.notify{message, duration_frames?, icon?}             ui.md:23-38 ; patch 52869 (1-200 bytes, no control characters)
--   economy.get() / add{amount} / spend{amount}             player.md:486-497 ; patch 32830-32858
--   items.give{id,count?} / remove{id,count?}               items-weapons.md:22-60 ; patch 37719 / 37785
--   items.owned() / items.quick_slots()                     online.md:125-133 ; patch 44420 / 36409
--   items.quick_slot_select{slot} / quick_slot_use{slot}    items-weapons.md:46-49 ; SIMPLIFIED (use only spends one)
--   weapons.list() / get(sel) / give{id,character?} / equip{id,character?,slot?} / remove{id,character?,slot?} /
--     durability_set{id,durability,character?,slot?} / stats_set{id,...}   items-weapons.md:266-330 ; patch 37224-37500, 42456-42509
--   shops.list() / get(sel) / set_items{shop_no|id,items} / register_item / remove_item{shop_no|id,item_id} /
--     set_price{item_id,buy_price?,sell_price?}              items-weapons.md:484-510 ; patch 43161-43310
--     (the docs write shops.get({shop = n}); the handler reads a number, "chronicle:shop:N" or {shop_no|id}: the fake follows the handler)
--   party.list() / active() / set_active{id} / town_active() / town_set_active{id}   player.md:249-320 ; patch 32303-32420
--   characters.list() / get(id|{id})                         player.md:327-341 ; patch 30902 (CharacterDefinitionJson)
--   player.get() / set{hp|max_hp|water, character?} / heal{amount,character?} / damage{amount,character?} /
--     thirst_get() / thirst_set{water|restore, character?} / status_add{status} / status_remove{status}
--                                                            player.md:26-60,200-215 ; patch 31654-32000, 32766-32815
--   world.get() / world.set_time{fraction}                   world.md:22-55 ; patch 32860 (a town reports context "georama"; at the
--                                                            title there is no save, so it fails "no active save data")
--   entities.query{type="monster"} / get(handle) / set_stats{entity,...} / scale_set{entity,scale}
--                                                            combat.md:44-90 ; patch 35469 / 34633 / 34684 / 34860
--   input.bind{id,keys,context?} / unbind{id} / state{id} / consume{id}   ui.md:108-130 ; patch 37949-38015
--   text.get{key} / set{key,text} / clear{key}               assets.md:146-160 ; patch 38510-38545
--   ui.message_box{text, ms}   ENGINE ADDITION (decision D5), not in the docs or the patch: shape taken from core.lua E.popup;
--                              present only when opts.supports lists "ui.message_box".
--   fake:define_op("domain.op", fn)  installs any further op (engine additions) and marks it supported.
-- Events: game.tick{frame} (runtime.md:294; `frame` is what core.lua reads), game.scene.entered{scene_id, native_mode, frame}
--   (runtime.md:296-299), game.party.active_changed{previous, active, changed} (OPERATIONS.md, player.md:271), game.enemy_defeated
--   (fake:kill_monster), plus whatever fake:emit(name, payload) sends. game.save.written / game.save.loaded are engine
--   additions (E24): fake:save() / fake:load_save() emit them only when opts.supports lists them. Item, weapon and hp
--   events (game.item_given etc., OPERATIONS.md:790-800) are NOT emitted by the fake.

local F = {}

local function deepcopy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = deepcopy(x) end
  return t
end
F.deepcopy = deepcopy

local function fail(code, msg) return nil, {code = code, message = msg} end
local function invalid(msg) return fail("invalid_argument", msg) end
local function failed(msg) return fail("failed", msg) end

-- The repository root, from this file's own path (.../tools/tests/enhanced/fake_game.lua).
local here = debug.getinfo(1, "S").source:gsub("^@", "")
F.root = here:match("^(.*)[/\\]tools[/\\]tests[/\\]enhanced[/\\][^/\\]+$") or "."

-- A small JSON reader for mod.json -----------------------------------------------------------------------------------------
local function json_decode(s)
  local pos = 1
  local function ws() pos = s:find("[^ \t\r\n]", pos) or #s + 1 end
  local value
  local function str()
    local out, i = {}, pos + 1
    while true do
      local c = s:sub(i, i)
      if c == '"' then pos = i + 1; return table.concat(out) end
      if c == "\\" then
        local n = s:sub(i + 1, i + 1)
        local map = {n = "\n", t = "\t", r = "\r", b = "\b", f = "\f", ["/"] = "/", ["\\"] = "\\", ['"'] = '"'}
        if n == "u" then out[#out + 1] = utf8.char(tonumber(s:sub(i + 2, i + 5), 16)); i = i + 6
        else out[#out + 1] = map[n] or n; i = i + 2 end
      elseif c == "" then error("unterminated string in json")
      else out[#out + 1] = c; i = i + 1 end
    end
  end
  function value()
    ws()
    local c = s:sub(pos, pos)
    if c == "{" then
      local t = {}; pos = pos + 1; ws()
      if s:sub(pos, pos) == "}" then pos = pos + 1; return t end
      while true do
        ws(); local k = str(); ws(); assert(s:sub(pos, pos) == ":", "json: expected colon"); pos = pos + 1
        t[k] = value(); ws()
        local d = s:sub(pos, pos); pos = pos + 1
        if d == "}" then return t end
        assert(d == ",", "json: expected comma")
      end
    elseif c == "[" then
      local t = {}; pos = pos + 1; ws()
      if s:sub(pos, pos) == "]" then pos = pos + 1; return t end
      while true do
        t[#t + 1] = value(); ws()
        local d = s:sub(pos, pos); pos = pos + 1
        if d == "]" then return t end
        assert(d == ",", "json: expected comma")
      end
    elseif c == '"' then return str()
    elseif s:sub(pos, pos + 3) == "true" then pos = pos + 4; return true
    elseif s:sub(pos, pos + 4) == "false" then pos = pos + 5; return false
    elseif s:sub(pos, pos + 3) == "null" then pos = pos + 4; return nil
    else
      local num = s:match("^-?%d+%.?%d*[eE]?[+-]?%d*", pos)
      assert(num and #num > 0, "json: bad value at " .. pos)
      pos = pos + #num; return tonumber(num)
    end
  end
  return value()
end
F.json_decode = json_decode

local function read_file(path)
  local f = assert(io.open(path, "rb"), "cannot open " .. path)
  local s = f:read("a"); f:close(); return s
end
F.read_file = read_file

-- The six playable ids in engine order (kCharacterIds).
local IDS = {"toan", "xiao", "goro", "ruby", "ungaga", "osmond"}
local NATIVE_STATUSES = {freeze = true, stamina = true, poison = true, curse = true, goo = true}

local function only_fields(a, allowed, op)
  for k in pairs(a) do
    if not allowed[k] then return false, op .. " received an unsupported field: " .. tostring(k) end
  end
  return true
end

local function is_int(v) return math.type(v) == "integer" end

-- Item/weapon ids: a number or "chronicle:item:N" / "chronicle:weapon:N" (ReadItemNumber / ReadWeaponNumber).
local function parse_no(v, kind)
  if type(v) == "number" then return is_int(v) and math.tointeger(v) or nil end
  if type(v) == "table" then return parse_no(v.id or v.item_no or v.native_item_no, kind) end
  if type(v) ~= "string" then return nil end
  local n = v:match("^chronicle:" .. kind .. ":(%d+)$")
  if n then return tonumber(n) end
  return nil
end

function F.new(opts)
  opts = opts or {}
  local fake = {opts = opts}
  local S = {
    frame = 0,
    context = opts.context or "town",       -- "title" | "town" | "dungeon"
    dungeon_id = opts.dungeon_id, floor = opts.floor, back_floor = opts.back_floor or false,
    day = opts.day or 1, time_fraction = 0.25,
    chars = {}, active = "toan", town_active = "toan",
    gilda = 1000, gilda_limit = 65535,
    item_defs = {}, bag = {}, quick = {{}, {}, {}}, quick_selected = 1, quick_used = {},
    bag_capacity = opts.bag_capacity or 40,
    weapon_defs = {}, weapons = {}, equipped = {},
    shops = {}, prices = {},
    monsters = {}, next_slot = 0, gen = 0,
    notices = {}, message_boxes = {}, texts = {}, text_owner = {},
    slot = {slot_id = 1, slot_generation = 7},
    save = {},                               -- game.save data: key -> value
    storage = {},                            -- moonmod.storage
    player_pos = {x = 0, y = 0, z = 0}, heading = 0,
    bindings = {},                           -- local id -> {keys, context}
    held = {}, edge = {}, press_left = {},   -- physical button -> bool / frames left
    callbacks = {}, logs = {}, calls = {}, call_log = {},
  }
  fake.s = S

  -- mod.json: setting defaults ---------------------------------------------------------------------------------------------
  local mod_json_path = opts.mod_json or (F.root .. "/mods/gundorada.enhanced/mod.json")
  local manifest = json_decode(read_file(mod_json_path))
  fake.manifest = manifest
  local declared, values = {}, {}
  for _, st in ipairs(manifest.settings or {}) do declared[st.id] = st; values[st.id] = st.default end
  for id, v in pairs(opts.settings or {}) do
    if not declared[id] and not opts.allow_undeclared then
      error("setting '" .. id .. "' is not declared in " .. mod_json_path .. " (pass allow_undeclared to override anyway)", 3)
    end
    values[id] = v
  end
  fake.settings, fake.undeclared_reads = values, {}

  -- characters -------------------------------------------------------------------------------------------------------------
  local party_size = opts.party_size or 6
  for i, id in ipairs(IDS) do
    S.chars[id] = {hp = 100 + i * 10, max_hp = 100 + i * 10, water = 100.0, max_water = 100.0, status = {}, in_party = i <= party_size}
    S.weapons[id] = {}
  end
  local function in_party(id) return S.chars[id] and S.chars[id].in_party end
  local function status_ok() return S.context ~= "title" end      -- CurrentStatus(): a loaded save
  local NOSAVE = "the game has no active save data"
  local function char_no(id) for i, c in ipairs(IDS) do if c == id then return i - 1 end end end
  local function char_ref(id) return {id = id, character_id = char_no(id), active = S.active == id} end

  -- supports registry ------------------------------------------------------------------------------------------------------
  local impl = {}                -- path -> function
  local supported = {}
  for _, p in ipairs(opts.supports or {}) do supported[p] = true end
  local unsupported = {}
  for _, p in ipairs(opts.unsupported or {}) do unsupported[p] = true end
  local known_events = {["game.tick"] = true, ["game.scene.entered"] = true, ["game.scene.will_enter"] = true,
                        ["runtime.loaded"] = true, ["settings.changed"] = true, ["game.party.active_changed"] = true,
                        ["game.enemy_defeated"] = true}
  -- Op paths are "domain.op"; event names start with game., runtime. or settings.
  local function is_event(path) return path:match("^game%.") or path:match("^runtime%.") or path:match("^settings%.") end

  local game = {}
  local function define(path, fn)
    impl[path] = fn
    local domain, op = path:match("^([%w_]+)%.([%w_]+)$")
    assert(domain, "bad op path " .. path)
    game[domain] = game[domain] or {}
    game[domain][op] = function(...)
      S.calls[path] = (S.calls[path] or 0) + 1
      S.call_log[#S.call_log + 1] = {path = path, args = (...)}
      if opts.fail_ops and opts.fail_ops[path] then return fail("failed", path .. " failed in the harness") end
      if unsupported[path] then return fail("unsupported", path .. " is not in this engine") end
      return fn(...)
    end
  end
  fake.define_op = function(_, path, fn) define(path, fn); supported[path] = true end

  -- save -------------------------------------------------------------------------------------------------------------------
  local function valid_key(k) return type(k) == "string" and #k >= 1 and #k <= 128 end
  define("save.get", function(key)
    if not valid_key(key) then return invalid("expected a save key with 1-128 bytes") end
    if key == "__moonmod_schema_version" then return S.save[key] or 0 end
    return deepcopy(S.save[key])
  end)
  define("save.set", function(key, value)
    if not valid_key(key) then return invalid("expected a save key and JSON-compatible value") end
    if key == "__moonmod_schema_version" then return invalid("the save key is reserved by MoonFactory") end
    local function json_ok(v, depth)
      local t = type(v)
      if t == "function" or t == "userdata" or t == "thread" then return false end
      if t == "table" then
        if depth > 20 then return false end
        for k, x in pairs(v) do
          if type(k) ~= "string" and math.type(k) ~= "integer" then return false end
          if not json_ok(x, depth + 1) then return false end
        end
      end
      return true
    end
    if not json_ok(value, 0) then return invalid("mod save value is not valid JSON") end
    S.save[key] = deepcopy(value)       -- stored by value: later edits of the caller's table do not reach the save
    S.save_writes = (S.save_writes or 0) + 1
    return true
  end)
  define("save.slot_id", function()
    -- A sandbox / visit session belongs to no save slot (chronicle_adapter.cpp:13465).
    if S.slot and not S.session then return {slot_id = S.slot.slot_id, slot_generation = S.slot.slot_generation} end
    return {}                            -- both fields nil (runtime.md:50)
  end)

  -- ui ---------------------------------------------------------------------------------------------------------------------
  define("ui.notify", function(a)
    if type(a) ~= "table" then return invalid("expected a UI notification object") end
    if type(a.message) ~= "string" then return invalid("expected a non-empty notification message") end
    if #a.message == 0 or #a.message > 200 or a.message:find("%c") then
      return invalid("notification messages must contain 1-200 bytes without control characters")
    end
    local dur = 240
    if a.duration_frames ~= nil then
      if not is_int(a.duration_frames) or a.duration_frames < 1 or a.duration_frames > 3600 then
        return invalid("duration_frames must be an integer from 1 to 3600")
      end
      dur = a.duration_frames
    end
    if a.icon ~= nil then
      local badges = {freeze = 1, stamina = 1, poison = 1, curse = 1, goo = 1}
      if type(a.icon) ~= "string" or not (badges[a.icon] or a.icon:match("%.png$")) then
        return invalid("icon must be freeze, stamina, poison, curse, goo, or a png game path this mod registered")
      end
    end
    S.notices[#S.notices + 1] = {message = a.message, duration_frames = dur, icon = a.icon, frame = S.frame}
    return {queued = true, manager_open = false, duration_frames = dur}
  end)
  if supported["ui.message_box"] then
    define("ui.message_box", function(a)
      if type(a) ~= "table" then return invalid("expected {text, ms}") end
      local ok, why = only_fields(a, {text = true, ms = true}, "ui.message_box")
      if not ok then return invalid(why) end
      if type(a.text) ~= "string" or #a.text == 0 then return invalid("text must be a non-empty string") end
      if a.ms ~= nil and not is_int(a.ms) then return invalid("ms must be an integer") end
      S.message_boxes[#S.message_boxes + 1] = {text = a.text, ms = a.ms, frame = S.frame}
      return {shown = true}
    end)
  end

  -- economy ----------------------------------------------------------------------------------------------------------------
  local function read_amount(a)
    if type(a) ~= "table" or not only_fields(a, {amount = true}, "economy") or not is_int(a.amount) or a.amount < 1 or a.amount > 32767 then
      return nil
    end
    return a.amount
  end
  define("economy.get", function(a)
    if a ~= nil then return invalid("economy.get takes no arguments") end
    if not status_ok() then return failed(NOSAVE) end
    return {currency = "gilda", amount = S.gilda, max_amount = S.gilda_limit}
  end)
  define("economy.add", function(a)
    local n = read_amount(a)
    if not n then return invalid("expected {amount = integer from 1 to 32767}") end
    if not status_ok() then return failed(NOSAVE) end
    local before = S.gilda
    S.gilda = math.min(S.gilda_limit, before + n)
    return {currency = "gilda", previous = before, amount = S.gilda, added = S.gilda - before}
  end)
  define("economy.spend", function(a)
    local n = read_amount(a)
    if not n then return invalid("expected {amount = integer from 1 to 32767}") end
    if not status_ok() then return failed(NOSAVE) end
    local before = S.gilda
    if n > before then return failed("the wallet does not contain enough currency") end
    S.gilda = before - n
    return {currency = "gilda", previous = before, amount = S.gilda, spent = n}
  end)

  -- items ------------------------------------------------------------------------------------------------------------------
  for no, name in pairs(opts.items or {}) do S.item_defs[no] = name end
  local function item_id(no) return "chronicle:item:" .. no end
  local function count_of(no)
    local n = 0
    for _, st in ipairs(S.bag) do if st.item_no == no then n = n + st.count end end
    for _, q in ipairs(S.quick) do if q.item_no == no then n = n + q.count end end
    return n
  end
  local function occupied()
    local n = 0
    for _, st in ipairs(S.bag) do n = n + st.count end
    for _, q in ipairs(S.quick) do n = n + (q.count or 0) end
    return n
  end
  local function read_count(a)
    if a.count == nil then return 1 end
    if not is_int(a.count) or a.count < 1 or a.count > 999 then return nil end
    return a.count
  end
  define("items.give", function(a)
    if type(a) ~= "table" then return invalid("expected {id = Chronicle item id, count = optional integer}") end
    local ok, why = only_fields(a, {id = true, count = true}, "items.give"); if not ok then return invalid(why) end
    local no = parse_no(a.id, "item")
    if not no then return invalid("expected a Chronicle item number or stable item id") end
    if not S.item_defs[no] then return failed("no built-in Chronicle item has that id") end
    local req = read_count(a)
    if not req then return invalid("count must be an integer from 1 to 999") end
    if not status_ok() then return failed("the game has no active save inventory") end
    local added = 0
    while added < req and occupied() < S.bag_capacity do
      S.bag[#S.bag + 1] = {item_no = no, count = 1}; added = added + 1   -- each unit is one bag cell
    end
    return {id = item_id(no), requested = req, added = added, remaining_capacity = math.max(0, S.bag_capacity - occupied())}
  end)
  define("items.remove", function(a)
    if type(a) ~= "table" then return invalid("expected {id = Chronicle item id, count = optional integer}") end
    local ok, why = only_fields(a, {id = true, count = true}, "items.remove"); if not ok then return invalid(why) end
    local no = parse_no(a.id, "item")
    if not no then return invalid("expected a Chronicle item number or stable item id") end
    if not S.item_defs[no] then return failed("no built-in Chronicle item has that id") end
    local req = read_count(a)
    if not req then return invalid("count must be an integer from 1 to 999") end
    if not status_ok() then return failed("the game has no active save inventory") end
    local removed = 0
    -- the bag first (from its last cell), then the quick slots; the real order inside the item pack is INFERRED
    for i = #S.bag, 1, -1 do
      if removed < req and S.bag[i].item_no == no then table.remove(S.bag, i); removed = removed + 1 end
    end
    for _, q in ipairs(S.quick) do
      while removed < req and q.item_no == no and q.count > 0 do q.count = q.count - 1; removed = removed + 1 end
      if q.item_no and q.count == 0 then q.item_no = nil end
    end
    return {id = item_id(no), requested = req, removed = removed, remaining = count_of(no)}
  end)
  define("items.owned", function(a)
    if a ~= nil then return invalid("items.owned takes no arguments") end
    if not status_ok() then return failed("the game has no active save inventory") end
    local seen, items = {}, {}
    local function note(no, slot)
      if no and not seen[no] then
        seen[no] = true
        local c = count_of(no)
        -- first_slot: index into item_pack.item[] (0-based), only for bag cells; quick-slot-only items have none
        if c > 0 then items[#items + 1] = {id = item_id(no), item_no = no, count = c, name = S.item_defs[no] or ("Item " .. no), first_slot = slot} end
      end
    end
    for i, st in ipairs(S.bag) do note(st.item_no, i - 1) end
    for _, q in ipairs(S.quick) do note(q.item_no) end
    return {items = items}      -- like the engine: attachments are never listed here (items.attachments_bag has them)
  end)
  define("items.quick_slots", function(a)
    if a ~= nil then return invalid("items.quick_slots takes no arguments") end
    if not status_ok() then return failed("the game has no active save inventory") end
    local out = {}
    for i, q in ipairs(S.quick) do
      if q.item_no and (q.count or 0) > 0 then out[i] = {slot = i, item_no = q.item_no, id = item_id(q.item_no), count = q.count}
      else out[i] = {slot = i, count = 0} end      -- item_no / id are JSON null (nil in Lua)
    end
    return out
  end)
  local function read_slot(a, op)
    if type(a) ~= "table" or not only_fields(a, {slot = true}, op) or not is_int(a.slot) or a.slot < 1 or a.slot > 3 then return nil end
    return a.slot
  end
  define("items.quick_slot_select", function(a)
    local n = read_slot(a, "items.quick_slot_select"); if not n then return invalid("expected {slot = 1..3}") end
    if S.context ~= "dungeon" then return failed("quick slots can be selected only during active dungeon play") end
    local prev = S.quick_selected; S.quick_selected = n
    return {slot = n, previous = prev, changed = prev ~= n}
  end)
  define("items.quick_slot_use", function(a)
    -- SIMPLIFIED: the real op queues the native action-button path; the fake just spends one of the stack.
    local n = read_slot(a, "items.quick_slot_use"); if not n then return invalid("expected {slot = 1..3}") end
    if S.context ~= "dungeon" then return failed("quick slots can be used only during active dungeon play") end
    local q = S.quick[n]
    if not q.item_no or q.count < 1 then return failed("that quick slot is empty") end
    S.quick_selected = n
    S.quick_used[#S.quick_used + 1] = {slot = n, item_no = q.item_no}
    q.count = q.count - 1
    if q.count == 0 then q.item_no = nil end
    return {slot = n, queued = true}
  end)

  -- weapons ----------------------------------------------------------------------------------------------------------------
  local function wid(no) return "chronicle:weapon:" .. no end
  local function weapon_json(def, with_state)
    local r = {id = wid(def.item_no), item_no = def.item_no, native_item_no = def.item_no, kind = "weapon", owner = def.owner,
               stats = deepcopy(def.stats), stat_caps = deepcopy(def.stat_caps or {attack = 999, magic = 999}),
               elements = deepcopy(def.elements or {0, 0, 0, 0, 0}), socket_count = def.socket_count or 3,
               mod_owned = false, status = "registered", name = def.name}
    if not with_state then return r end
    if not status_ok() then return r end             -- ownership fields are nil without an active save
    local inst, by, eq = {}, {}, {}
    for _, c in ipairs(IDS) do
      for slot = 0, 10 do
        local w = S.weapons[c][slot]
        if w and w.item_no == def.item_no then
          by[#by + 1] = c
          local e = S.equipped[c] == slot
          if e then eq[#eq + 1] = c end
          inst[#inst + 1] = {character = c, slot = slot, equipped = e, level = w.level,
            stats = {attack = w.attack, endurance = w.endurance, speed = w.speed, magic = w.magic,
                     durability = w.durability, durability_current = w.durability_f},
            elements = deepcopy(w.elements), vs_monster = deepcopy(w.vs_monster), flags = w.flags,
            experience = w.experience, synthesis_count = 0}
        end
      end
    end
    r.owned_count, r.owned_by, r.equipped_by, r.instances = #inst, by, eq, inst
    return r
  end
  local function new_instance(def)
    return {item_no = def.item_no, level = 0, attack = def.stats.attack or 10, endurance = def.stats.endurance or 5, speed = def.stats.speed or 5,
            magic = def.stats.magic or 0, durability = def.stats.durability or 50, durability_f = (def.stats.durability or 50) + 0.0,
            elements = deepcopy(def.elements or {0, 0, 0, 0, 0}), vs_monster = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0}, flags = 0, experience = 0}
  end
  -- fake:define_weapon{item_no, owner, name, stats = {attack, endurance, speed, magic, durability}}: a weapon definition.
  function fake:define_weapon(def)
    assert(def.item_no and def.owner and S.chars[def.owner], "define_weapon needs item_no and a playable owner")
    def.stats = def.stats or {attack = 10, durability = 50}
    S.weapon_defs[def.item_no] = def
    return def
  end
  local function find_owned(sel)
    if type(sel) ~= "table" then return nil, invalid("expected {id = weapon_id, character = optional character_id, slot = optional 0-10}") end
    local no = parse_no(sel.id, "weapon")
    if not no then return nil, invalid("expected a Chronicle weapon id, item number, or selector object") end
    if not S.weapon_defs[no] then return nil, failed("no built-in Chronicle weapon has that id") end
    if not status_ok() then return nil, failed(NOSAVE) end
    local who = S.active
    if sel.character ~= nil then
      if type(sel.character) ~= "string" or not S.chars[sel.character] then
        return nil, invalid("character must be one of Chronicle's playable character ids")
      end
      who = sel.character
    end
    if sel.slot ~= nil and (not is_int(sel.slot) or sel.slot < 0 or sel.slot > 10) then return nil, invalid("slot must be an integer from 0 to 10") end
    local hits = {}
    for slot = 0, 10 do
      local w = S.weapons[who][slot]
      if w and w.item_no == no and (sel.slot == nil or sel.slot == slot) then hits[#hits + 1] = slot end
    end
    if #hits == 0 then return nil, failed("no owned weapon matches") end
    if #hits > 1 and sel.slot == nil then return nil, failed("slot is required when the character owns multiple copies") end
    return S.weapons[who][hits[1]], who, hits[1]
  end
  -- find_owned returns (w, who, slot) or (nil, nil, err); callers pass the error pair on.
  local function owned_or_err(sel, allowed, op)
    if type(sel) == "table" then
      local ok, why = only_fields(sel, allowed, op)
      if not ok then return nil, nil, {code = "invalid_argument", message = why} end
    end
    local w, who, slot = find_owned(sel)
    if not w then return nil, nil, slot end   -- find_owned returned nil, nil, {code, message}
    return w, who, slot
  end
  define("weapons.list", function(a)
    if a ~= nil then return invalid("weapons.list takes no arguments") end
    local keys = {}
    for no in pairs(S.weapon_defs) do keys[#keys + 1] = no end
    table.sort(keys)
    local out = {}
    for _, no in ipairs(keys) do out[#out + 1] = weapon_json(S.weapon_defs[no], false) end
    return out
  end)
  define("weapons.get", function(sel)
    local no = parse_no(sel, "weapon")
    if not no then return invalid("expected chronicle:weapon:<item_no>, a weapon item number, or a matching selector object") end
    if not S.weapon_defs[no] then return failed("no built-in Chronicle weapon has that id") end
    return weapon_json(S.weapon_defs[no], true)
  end)
  define("weapons.give", function(a)
    if type(a) ~= "table" then return invalid("expected {id = stable_weapon_id, character = optional character_id}") end
    local ok, why = only_fields(a, {id = true, character = true}, "weapons.give")
    if not ok or type(a.id) ~= "string" then return invalid(why or "weapons.give accepts only a stable weapon id and an optional character") end
    local no = parse_no(a.id, "weapon")
    if not no then return invalid("expected a stable Chronicle weapon id") end
    local def = S.weapon_defs[no]
    if not def then return failed("no registered Chronicle weapon has that id") end
    if not status_ok() then return failed(NOSAVE) end
    if a.character ~= nil and not S.chars[a.character] then return invalid("character must be one of Chronicle's playable character ids") end
    local who = a.character or def.owner
    if not in_party(who) then return failed("the selected character has not joined the party or cannot use this weapon") end
    if def.owner ~= who then return failed("the weapon is not compatible with the selected character") end
    for slot = 0, 10 do
      if not S.weapons[who][slot] then
        S.weapons[who][slot] = new_instance(def)
        local eq = S.equipped[who] == nil
        if eq then S.equipped[who] = slot end
        return {id = wid(no), native_item_no = no, slot = slot, added = true, equipped = eq}
      end
    end
    return failed("the selected character's weapon inventory has no free slot")
  end)
  define("weapons.equip", function(a)
    local w, who, slot_or_err = owned_or_err(a, {id = true, character = true, slot = true}, "weapons.equip")
    if not w then return nil, slot_or_err end
    if S.context == "title" then return failed("weapons.equip works only in an active Georama town or dungeon") end
    if not in_party(who) then return failed("the selected character has not joined the party") end
    local changed = S.equipped[who] ~= slot_or_err
    S.equipped[who] = slot_or_err
    return {id = wid(w.item_no), character = who, slot = slot_or_err, equipped = true, changed = changed}
  end)
  define("weapons.remove", function(a)
    local w, who, slot = owned_or_err(a, {id = true, character = true, slot = true}, "weapons.remove")
    if not w then return nil, slot end
    if S.equipped[who] == slot then return failed("the equipped weapon cannot be removed; equip another first") end
    S.weapons[who][slot] = nil
    return {id = wid(w.item_no), native_item_no = w.item_no, character = who, slot = slot, removed = true}
  end)
  define("weapons.durability_set", function(a)
    if type(a) ~= "table" or type(a.durability) ~= "number" then
      return invalid("expected {id = weapon_id, durability = 0..maximum, character = optional, slot = optional}")
    end
    if a.durability ~= a.durability or a.durability < 0 or a.durability > 32767 then
      return invalid("durability must be a finite number from 0 through the weapon's native maximum")
    end
    local w, who, slot = owned_or_err(a, {id = true, durability = true, character = true, slot = true}, "weapons.durability_set")
    if not w then return nil, slot end
    if a.durability > w.durability then return invalid("durability cannot exceed this weapon instance's native maximum") end
    local prev = w.durability_f
    w.durability_f = a.durability + 0.0
    return {id = wid(w.item_no), native_item_no = w.item_no, character = who, slot = slot, previous = prev,
            durability = w.durability_f, maximum = w.durability + 0.0, changed = prev ~= w.durability_f}
  end)
  define("weapons.stats_set", function(a)
    -- patch 42509; the result shape is INFERRED ({id, character, slot, changed}).
    local w, who, slot = owned_or_err(a, {id = true, character = true, slot = true, attack = true, endurance = true, speed = true,
      magic = true, durability = true, level = true, elem = true, vs_monster = true, flags = true}, "weapons.stats_set")
    if not w then return nil, slot end
    local changed = false
    for _, k in ipairs({"attack", "endurance", "speed", "magic", "durability"}) do
      if a[k] ~= nil then
        if not is_int(a[k]) or a[k] < 0 or a[k] > 32767 then return invalid(k .. " must be an integer from 0 to 32767") end
        if w[k] ~= a[k] then changed = true end
        w[k] = a[k]
        if k == "durability" and w.durability_f > a[k] then w.durability_f = a[k] + 0.0 end   -- the current fraction is kept in the real op; simplified
      end
    end
    if a.level ~= nil then
      if not is_int(a.level) or a.level < 1 or a.level > 99 then return invalid("level must be an integer from 1 to 99") end
      if w.level ~= a.level then changed = true end
      w.level = a.level
    end
    if a.elem ~= nil then
      if type(a.elem) ~= "table" or #a.elem ~= 5 then return invalid("elem takes five values") end
      w.elements = deepcopy(a.elem); changed = true
    end
    return {id = wid(w.item_no), character = who, slot = slot, changed = changed}
  end)

  -- shops ------------------------------------------------------------------------------------------------------------------
  for n = 0, 17 do S.shops[n] = {items = {}} end
  local function read_shop_no(sel)
    if type(sel) == "number" then if is_int(sel) and sel >= 0 and sel < 18 then return math.tointeger(sel) end return nil end
    if type(sel) == "string" then
      local n = sel:match("^chronicle:shop:(%d+)$"); n = n and tonumber(n)
      if n and n < 18 then return n end
      return nil
    end
    if type(sel) == "table" then
      if sel.shop_no ~= nil then return read_shop_no(sel.shop_no) end
      if sel.id ~= nil then return read_shop_no(sel.id) end
    end
    return nil
  end
  local function shop_item_no(v)
    local no = type(v) == "number" and is_int(v) and math.tointeger(v) or parse_no(v, "item") or parse_no(v, "weapon")
    if not no then return nil end
    if S.item_defs[no] or S.weapon_defs[no] then return no end
    return nil
  end
  local function price_of(no) return S.prices[no] or {buy = 100, sell = 50} end
  local function shop_json(n)
    local items = {}
    for i, no in ipairs(S.shops[n].items) do
      local p = price_of(no)
      items[i] = {slot = i - 1, item_no = no, id = S.weapon_defs[no] and wid(no) or item_id(no), buy_price = p.buy, sell_price = p.sell}
    end
    return {id = "chronicle:shop:" .. n, shop_no = n, currency = "gilda", item_count = #items, items = items}
  end
  define("shops.list", function(a)
    if a ~= nil then return invalid("shops.list takes no arguments") end
    local out = {}
    for n = 0, 17 do out[#out + 1] = shop_json(n) end
    return {shops = out}
  end)
  define("shops.get", function(sel)
    local n = read_shop_no(sel)
    if not n then return invalid("expected chronicle:shop:<0..17> or shop_no 0..17") end
    return shop_json(n)
  end)
  define("shops.set_items", function(a)
    if type(a) ~= "table" or type(a.items) ~= "table" then return invalid("expected {shop_no|id, items = array of at most 20 item or weapon ids}") end
    local n = read_shop_no(a); if not n then return invalid("expected valid shop_no (0..17) or id") end
    if #a.items > 20 then return invalid("items must contain no more than 20 goods") end
    local list = {}
    for i, v in ipairs(a.items) do
      local no = shop_item_no(v)
      if not no then return invalid("each item must identify a native Chronicle item or weapon") end
      list[i] = no
    end
    local changed = table.concat(list, ",") ~= table.concat(S.shops[n].items, ",")
    S.shops[n].items = list
    return {id = "chronicle:shop:" .. n, shop_no = n, item_count = #list, changed = changed}
  end)
  define("shops.register_item", function(a)
    if type(a) ~= "table" or a.item_id == nil then return invalid("expected {shop_no|id, item_id = item_or_weapon_id}") end
    local n = read_shop_no(a); if not n then return invalid("expected valid shop_no (0..17) or id") end
    local no = shop_item_no(a.item_id)
    if not no then return invalid("item_id must identify a valid Chronicle item, attachment, or weapon") end
    local list = S.shops[n].items
    for i, x in ipairs(list) do
      if x == no then return {id = "chronicle:shop:" .. n, shop_no = n, item_no = no, slot = i - 1, added = false, changed = false} end
    end
    if #list >= 20 then return failed("native Chronicle shop already holds the maximum number of goods") end
    list[#list + 1] = no
    return {id = "chronicle:shop:" .. n, shop_no = n, item_no = no, slot = #list - 1, added = true, changed = true}
  end)
  define("shops.remove_item", function(a)
    if type(a) ~= "table" or a.item_id == nil then return invalid("expected {shop_no|id, item_id = item_or_weapon_id}") end
    local n = read_shop_no(a); if not n then return invalid("expected valid shop_no (0..17) or id") end
    local no = shop_item_no(a.item_id)
    if not no then return invalid("item_id must identify a valid Chronicle item, attachment, or weapon") end
    local list = S.shops[n].items
    for i, x in ipairs(list) do
      if x == no then table.remove(list, i); return {id = "chronicle:shop:" .. n, shop_no = n, item_no = no, removed = true, changed = true} end
    end
    return failed("item is not listed in the specified shop")
  end)
  define("shops.set_price", function(a)
    if type(a) ~= "table" or a.item_id == nil or (a.buy_price == nil and a.sell_price == nil) then
      return invalid("expected {item_id, buy_price = optional 0..32767, sell_price = optional 0..32767}")
    end
    local no = shop_item_no(a.item_id)
    if not no then return invalid("item_id must identify a valid Chronicle item, attachment, or weapon") end
    local p = deepcopy(price_of(no))
    for _, k in ipairs({"buy", "sell"}) do
      local v = a[k .. "_price"]
      if v ~= nil then
        if not is_int(v) or v < 0 or v > (opts.price_max or 65535) then return invalid(k .. "_price must be an integer from 0 to 32767") end
        p[k] = v
      end
    end
    S.prices[no] = p
    return {item_no = no, buy_price = p.buy, sell_price = p.sell, changed = true}
  end)

  -- party / characters -----------------------------------------------------------------------------------------------------
  define("party.list", function(a)
    if a ~= nil then return invalid("party.list takes no arguments") end
    if not status_ok() then return failed(NOSAVE) end
    local out = {}
    for _, id in ipairs(IDS) do if in_party(id) then out[#out + 1] = char_ref(id) end end
    return out
  end)
  define("party.active", function(a)
    if a ~= nil then return invalid("party.active takes no arguments") end
    if not status_ok() then return failed(NOSAVE) end
    return char_ref(S.active)
  end)
  local function read_char_arg(a, op)
    if type(a) ~= "table" or not only_fields(a, {id = true}, op) or type(a.id) ~= "string" or not S.chars[a.id] then return nil end
    return a.id
  end
  define("party.set_active", function(a)
    local id = read_char_arg(a, "party.set_active")
    if not id then return invalid("expected {id = toan|xiao|goro|ruby|ungaga|osmond|<registered id>}") end
    if not status_ok() then return failed(NOSAVE) end
    if S.context ~= "dungeon" then return failed("party.set_active requires an active dungeon") end
    if not in_party(id) then return failed("the selected character is not in the native party") end
    if S.chars[id].hp <= 0 then return failed("the selected character is not alive") end
    local prev = S.active; S.active = id
    fake:emit("game.party.active_changed", {previous = prev, active = id, changed = prev ~= id})
    return {previous = prev, active = id, changed = prev ~= id}
  end)
  define("party.town_active", function(a)
    if a ~= nil then return invalid("party.town_active takes no arguments") end
    if S.context ~= "town" then return failed("town character selection requires an active town scene") end
    return {id = S.town_active, active = S.town_active}
  end)
  define("party.town_set_active", function(a)
    local id = read_char_arg(a, "party.town_set_active")
    if not id then return invalid("expected {id = toan|xiao|goro|ruby|ungaga|osmond|<registered id>}") end
    if S.context ~= "town" then return failed("town character selection requires an active town scene") end
    if id ~= "toan" and S.chars[id].max_hp <= 0 then return failed("the selected character has not joined the native party") end
    local prev = S.town_active; S.town_active = id
    S.town_set_log = S.town_set_log or {}; S.town_set_log[#S.town_set_log + 1] = id
    return {previous = prev, active = id, changed = prev ~= id}
  end)
  local function char_def(id)
    local c = S.chars[id]
    return {id = id, character_id = char_no(id), kind = "playable", in_party = c.in_party, active = S.active == id, hp = c.hp, max_hp = c.max_hp,
            defense = c.defense or 0, max_water = c.max_water}
  end
  define("characters.list", function(a)
    if a ~= nil then return invalid("characters.list takes no arguments") end
    if not status_ok() then return failed(NOSAVE) end
    local out = {}
    for _, id in ipairs(IDS) do out[#out + 1] = char_def(id) end
    return out
  end)
  define("characters.get", function(a)
    local id = type(a) == "string" and a or (type(a) == "table" and a.id)
    if type(id) ~= "string" or not S.chars[id] then return failed("no playable character has that id") end
    return char_def(id)
  end)

  -- player -----------------------------------------------------------------------------------------------------------------
  local function target(a)
    local id = S.active
    if a.character ~= nil then
      if type(a.character) ~= "string" then return nil end
      if a.character ~= "active" then
        if not S.chars[a.character] then return nil end
        id = a.character
      end
    end
    return id
  end
  define("player.get", function(a)
    if a ~= nil then return invalid("player.get takes no arguments") end
    if not status_ok() then return failed(NOSAVE) end
    local c = S.chars[S.active]
    local r = {character = S.active, character_id = char_no(S.active), hp = c.hp, max_hp = c.max_hp, water = c.water, max_water = c.max_water}
    local slot = S.equipped[S.active]
    local w = slot and S.weapons[S.active][slot]
    if w then
      r.weapon = {id = wid(w.item_no), item_no = w.item_no, slot = slot, attack = w.attack, endurance = w.endurance, speed = w.speed,
                  durability = w.durability_f, durability_max = w.durability}
    end
    if S.context == "dungeon" then
      r.position = deepcopy(S.player_pos); r.heading = S.heading; r.motion = 0; r.down = false
    end
    return r
  end)
  define("player.set", function(a)
    if type(a) ~= "table" then return invalid("expected {hp = integer} or {water = integer}, each with optional character") end
    if not only_fields(a, {hp = true, water = true, max_hp = true, character = true}, "player.set") then
      return invalid("player.set supports hp, max_hp or water and an optional character")
    end
    local n = (a.hp ~= nil and 1 or 0) + (a.water ~= nil and 1 or 0) + (a.max_hp ~= nil and 1 or 0)
    if n ~= 1 then return invalid("player.set requires exactly one of hp, max_hp or water") end
    if not status_ok() then return failed(NOSAVE) end
    local id = target(a); if not id then return invalid("character must be 'active' or a Chronicle playable character id") end
    local c = S.chars[id]
    if a.max_hp ~= nil then
      if not is_int(a.max_hp) or a.max_hp < 1 or a.max_hp > 999 then return invalid("max_hp must be an integer from 1 to 999") end
      local prev = c.max_hp; c.max_hp = a.max_hp; c.hp = math.min(c.hp, a.max_hp)
      return {character = id, previous_max_hp = prev, max_hp = c.max_hp, hp = c.hp}
    elseif a.hp ~= nil then
      if not is_int(a.hp) or a.hp < 0 or a.hp > c.max_hp then return invalid("hp must be within the selected character's native health range") end
      local prev = c.hp; c.hp = a.hp
      return {character = id, previous_hp = prev, hp = c.hp, max_hp = c.max_hp, changed = prev ~= c.hp}
    else
      if not is_int(a.water) or a.water < 0 or a.water > c.max_water then return invalid("water must be an integer from 0 through max_water") end
      local prev = c.water; c.water = a.water + 0.0
      return {character = id, previous_water = prev, water = c.water, max_water = c.max_water, changed = prev ~= c.water}
    end
  end)
  local function hp_change(a, sign, op, key)
    if type(a) ~= "table" or not only_fields(a, {amount = true, character = true}, op) or not is_int(a.amount) or a.amount < 1 or a.amount > 32767 then
      return invalid("amount must be an integer from 1 to 32767")
    end
    if not status_ok() then return failed(NOSAVE) end
    local id = target(a); if not id then return invalid("character must be 'active' or a Chronicle playable character id") end
    local c = S.chars[id]
    local before = c.hp
    c.hp = math.max(0, math.min(c.max_hp, before + sign * a.amount))
    return {character = id, character_id = char_no(id), hp = c.hp, max_hp = c.max_hp, [key] = math.abs(c.hp - before)}
  end
  define("player.heal", function(a) return hp_change(a, 1, "player.heal", "healed") end)
  define("player.damage", function(a) return hp_change(a, -1, "player.damage", "damaged") end)
  define("player.thirst_get", function(a)
    if a ~= nil then return invalid("player.thirst_get takes no arguments") end
    if not status_ok() then return failed(NOSAVE) end
    local c = S.chars[S.active]
    return {character = S.active, character_id = char_no(S.active), water = c.water, max_water = c.max_water,
            drain_per_frame = 0.0, drain_enabled = c.water > 0, water_drain_disable = false, step_disable = false, empty = c.water <= 0, frame = S.frame}
  end)
  define("player.thirst_set", function(a)
    if type(a) ~= "table" then return invalid("expected {water = number} or {restore = number}, each with optional character") end
    if not only_fields(a, {water = true, restore = true, character = true}, "player.thirst_set") then
      return invalid("player.thirst_set supports only water, restore, and optional character")
    end
    if (a.water == nil) == (a.restore == nil) then return invalid("player.thirst_set requires exactly one of water or restore") end
    if not status_ok() then return failed(NOSAVE) end
    local id = target(a); if not id then return invalid("character must be 'active' or a Chronicle playable character id") end
    local v = a.water or a.restore
    if type(v) ~= "number" or v ~= v or math.abs(v) > 32767 then return invalid("water and restore must be finite numbers within the native gauge range") end
    local c = S.chars[id]
    local prev = c.water
    local nxt = a.water and v or prev + v
    c.water = math.max(0.0, math.min(c.max_water, nxt + 0.0))
    return {character = id, previous = prev, water = c.water, max_water = c.max_water, changed = prev ~= c.water}   -- INFERRED shape
  end)
  local function status_args(a)
    if type(a) ~= "table" or not only_fields(a, {status = true, character = true}, "player.status") then return nil end
    if type(a.status) ~= "string" or not NATIVE_STATUSES[a.status] then return nil end
    if a.character ~= nil and a.character ~= "active" then return nil end
    return a.status
  end
  define("player.status_add", function(a)
    local st = status_args(a)
    if not st then return invalid("expected {status = freeze|stamina|poison|curse|goo, character = optional 'active'}") end
    if not status_ok() then return failed(NOSAVE) end
    S.chars[S.active].status[st] = true
    return {status = st, character = S.active, applied = true, active = true, duration_frames = 0}
  end)
  define("player.status_remove", function(a)
    local st = status_args(a)
    if not st then return invalid("expected {status = freeze|stamina|poison|curse|goo, character = optional 'active'}") end
    if not status_ok() then return failed(NOSAVE) end
    local had = S.chars[S.active].status[st] == true
    S.chars[S.active].status[st] = nil
    return {status = st, character = S.active, removed = had, active = false, duration_frames = 0}
  end)

  -- world ------------------------------------------------------------------------------------------------------------------
  define("world.get", function(a)
    if a ~= nil then return invalid("world.get takes no arguments") end
    if not status_ok() then return failed(NOSAVE) end
    if S.world_fail then return failed(S.world_fail) end       -- e.g. "the saved world area id is out of range" (cur_georama -1)
    local in_dun = S.context == "dungeon"
    -- Real engine (chronicle_adapter.cpp:2800-2840): area_id = cur_georama = the dungeon last entered (0..6); in a town
    -- (edit mode) map_no/town_map = MapNo (0..3 towns, 4 factory, 14, 19, 23, 38, interiors 11/13/33/35/37), absent elsewhere.
    local r = {context = in_dun and "dungeon" or "georama", day = S.day, area_id = S.area_id or 0,
               map_id = in_dun and S.dungeon_id or (S.area_id or 0), dungeon_id = in_dun and S.dungeon_id or nil,
               floor_id = in_dun and S.floor or nil, map_no = S.context == "town" and (S.map_no or 0) or nil,
               game_cleared = S.game_cleared == true,       -- the game's GameClearFlag (merged engine: always present)
               time = {fraction = S.time_fraction, native_time = S.time_fraction * 12, native_cycle_hours = 12}}
    if in_dun then
      r.back_floor = S.back_floor; r.walking = true; r.room_count = 6; r.floor_seed = 1
      r.paused = false; r.menu_open = false      -- paused: the pause screen only; menu_open: the pause / battle menu or a mod's menu (merged engine)
    end
    return r
  end)
  define("world.set_time", function(a)
    if type(a) ~= "table" or type(a.fraction) ~= "number" then return invalid("expected {fraction = number}") end
    if not only_fields(a, {fraction = true}, "world.set_time") then return invalid("world.set_time accepts only fraction") end
    if not status_ok() then return failed(NOSAVE) end
    S.time_fraction = a.fraction % 1.0
    return {fraction = S.time_fraction}              -- INFERRED shape
  end)

  -- entities ---------------------------------------------------------------------------------------------------------------
  local function handle_of(m) return "chronicle:monster:" .. m.slot .. ":" .. m.generation end
  local function monster_json(m)
    return {id = "chronicle:monster-slot:" .. m.slot, entity_id = handle_of(m), type = "monster", slot = m.slot, revealed = m.revealed,
            definition = {kind = m.kind or 0, family = 0, name_id = 0, drop_item = m.drop_item or -1},
            health = {current = m.hp, maximum = m.max_hp},
            combat = {defense = m.defense, reward_exp = m.exp, reward_money = m.money},
            status = {poison_frames = m.statuses.poison or 0, slow_frames = m.statuses.slow or 0, stun_frames = m.statuses.stun or 0},
            position = deepcopy(m.position), native_model_id = m.native_model_id, mod_owned = false,
            state = m.hp <= 0 and 0 or (m.dormant and 1 or 2),
            player_distance = (function() local p = S.player_pos
              if not (p and m.position) then return nil end
              local dx, dz = m.position.x - p.x, m.position.z - p.z
              return math.sqrt(dx * dx + dz * dz) end)()}
  end
  local function read_handle(h)
    local s, g = tostring(h):match("^chronicle:monster:(%d+):(%d+)$")
    if not s then return nil end
    return tonumber(s), tonumber(g)
  end
  local function monster_by_handle(h)
    local slot, gen = read_handle(h)
    if not slot then return nil end
    local m = S.monsters[slot]
    if not m or m.generation ~= gen then return nil end
    return m
  end
  -- fake:spawn_monster{native_model_id, hp, max_hp, position, defense, exp, money, drop_item, revealed, scale, statuses}
  function fake:spawn_monster(d)
    d = d or {}
    local slot = S.next_slot; S.next_slot = S.next_slot + 1
    S.gen = S.gen + 1
    local m = {slot = slot, generation = S.gen, native_model_id = d.native_model_id or 1, hp = d.hp or d.max_hp or 50, max_hp = d.max_hp or d.hp or 50,
               defense = d.defense or 0, exp = d.exp or 10, money = d.money or 5, drop_item = d.drop_item, revealed = d.revealed ~= false,
               position = d.position or {x = 0, y = 0, z = 0}, scale = d.scale or 1.0, statuses = d.statuses or {}, damage_scale = 1.0, kind = d.kind}
    S.monsters[slot] = m
    return m
  end
  function fake:handle(m) return handle_of(m) end
  function fake:distance(m, from)
    from = from or S.player_pos
    local dx, dz = m.position.x - from.x, m.position.z - from.z
    return math.sqrt(dx * dx + dz * dz)
  end
  function fake:kill_monster(m) m.hp = 0; self:emit("game.enemy_defeated", {entity = handle_of(m), native_model_id = m.native_model_id}) end
  function fake:clear_monsters() S.monsters = {} end
  define("entities.query", function(a)
    if a ~= nil then
      if type(a) ~= "table" then return invalid("expected no arguments or {type = 'monster'}") end
      for k in pairs(a) do if k ~= "type" and k ~= "all" then return invalid("unsupported entity query filter") end end
      if a.type ~= nil and a.type ~= "monster" then return invalid("Chronicle currently supports entities.query only for type 'monster'") end
    end
    if S.context ~= "dungeon" then return failed("no active dungeon entity state") end
    local list, slots = {}, {}
    for slot in pairs(S.monsters) do slots[#slots + 1] = slot end
    table.sort(slots)
    for _, slot in ipairs(slots) do
      local m = S.monsters[slot]
      -- default: awake and alive (state 2, hp > 0); all = true: every slot with a monster in it (dead and dormant too; empty slots skipped)
      if (a and a.all == true and m.max_hp > 0) or (m.hp > 0 and not m.dormant) then list[#list + 1] = monster_json(m) end
    end
    return {type = "monster", supported_types = {"monster"}, count = #list, entities = list}
  end)
  define("entities.get", function(a)
    local h = type(a) == "table" and a.id or a
    local slot, gen = read_handle(h)
    if not slot then return invalid("entity handle must be a Chronicle monster handle") end
    local r = {id = h, type = "monster", slot = slot, generation = gen}
    local m = S.monsters[slot]
    if S.context ~= "dungeon" or not m or m.generation ~= gen then r.status = "expired"; return r end
    if m.hp <= 0 then r.status = "dead"; return r end
    local j = monster_json(m)
    r.status, r.position, r.health, r.combat, r.mod_owned = "alive", j.position, j.health, j.combat, false
    r.definition = {kind = m.kind or 0, family = 0, name_id = 0, native_model_id = m.native_model_id}
    return r
  end)
  define("entities.set_stats", function(a)
    if type(a) ~= "table" or a.entity == nil then
      return invalid("expected {entity = generation_checked_handle, hp?, max_hp?, defense?, reward_exp?, reward_money?, drop_item?, damage_scale?, hit_reach?, hit_share?, vulnerable?}")
    end
    local allowed = {entity = true, hp = true, max_hp = true, defense = true, reward_exp = true, reward_money = true, drop_item = true,
                     damage_scale = true, hit_reach = true, hit_share = true, vulnerable = true}
    if not only_fields(a, allowed, "entities.set_stats") then return invalid("entities.set_stats contains an unsupported field") end
    local n = 0; for _ in pairs(a) do n = n + 1 end
    if n < 2 then return invalid("entities.set_stats requires at least one stat to change") end
    if not read_handle(a.entity) then return invalid("entity must be a generation-checked Chronicle monster handle") end
    if S.context ~= "dungeon" then return failed("entities.set_stats requires an active Chronicle dungeon") end
    local m = monster_by_handle(a.entity)
    if not m then return failed("the entity handle is stale because its monster slot was reused") end
    if m.hp <= 0 or not m.revealed then return failed("stats can only be changed on a live, revealed Chronicle enemy") end
    local function bounded(v, lo, hi) return is_int(v) and v >= lo and v <= hi end
    if a.max_hp ~= nil and not bounded(a.max_hp, 1, 1000000) then return invalid("max_hp must be 1..1000000") end
    if a.hp ~= nil and not bounded(a.hp, 1, 1000000) then return invalid("hp must be 1..1000000") end
    if a.defense ~= nil and not bounded(a.defense, 0, 32767) then return invalid("defense must be 0..32767") end
    if a.reward_exp ~= nil and not bounded(a.reward_exp, 0, 32767) then return invalid("reward_exp must be 0..32767") end
    if a.reward_money ~= nil and not bounded(a.reward_money, 0, 2147483647) then return invalid("reward_money must be 0..2147483647") end
    if a.damage_scale ~= nil and (type(a.damage_scale) ~= "number" or a.damage_scale < 0 or a.damage_scale > 100) then return invalid("damage_scale must be 0..100") end
    if a.max_hp ~= nil then
      -- "If only max_hp changes, current HP keeps the same fraction" (combat.md:88)
      if a.hp == nil then m.hp = math.max(1, math.floor(m.hp * a.max_hp / m.max_hp + 0.5)) end
      m.max_hp = a.max_hp
    end
    if a.hp ~= nil then
      if a.hp > m.max_hp then return invalid("hp cannot exceed the resulting max_hp") end
      m.hp = a.hp
    end
    if a.defense ~= nil then m.defense = a.defense end
    if a.reward_exp ~= nil then m.exp = a.reward_exp end
    if a.reward_money ~= nil then m.money = a.reward_money end
    if a.drop_item ~= nil then m.drop_item = a.drop_item end
    if a.damage_scale ~= nil then m.damage_scale = a.damage_scale end
    return {entity = a.entity, changed = true}                -- INFERRED shape
  end)
  define("entities.scale_set", function(a)
    if type(a) ~= "table" or a.entity == nil or a.scale == nil then
      return invalid("expected {entity = generation_checked_handle, scale = multiplier from 0.05 to 3.0}")
    end
    if not only_fields(a, {entity = true, scale = true}, "entities.scale_set") then return invalid("entities.scale_set accepts only entity and scale") end
    if not read_handle(a.entity) then return invalid("entity must be a generation-checked Chronicle monster handle") end
    if type(a.scale) ~= "number" or a.scale ~= a.scale or a.scale < 0.05 or a.scale > 3.0 then return invalid("scale must be a finite multiplier from 0.05 to 3.0") end
    if S.context ~= "dungeon" then return failed("entities.scale_set requires an active Chronicle dungeon") end
    local m = monster_by_handle(a.entity)
    if not m then return failed("the entity handle is stale because its monster slot was reused") end
    if m.hp <= 0 or not m.revealed then return failed("scale can only be changed on a live, revealed Chronicle enemy") end
    local prev = m.scale; m.scale = a.scale
    return {entity = a.entity, changed = prev ~= a.scale, previous_factor = prev, scale = a.scale, owner = manifest.id}
  end)

  -- input ------------------------------------------------------------------------------------------------------------------
  local function local_id(v) return type(v) == "string" and v:match("^[%w_%-]+$") ~= nil and #v <= 64 end
  define("input.bind", function(a)
    if type(a) ~= "table" then return invalid("expected {id = local_action_id, keys = {physical_input, ...}, context = optional local_context_id}") end
    if not only_fields(a, {id = true, keys = true, context = true}, "input.bind") then return invalid("input.bind received an unsupported field") end
    if not local_id(a.id) or type(a.keys) ~= "table" or #a.keys < 1 or #a.keys > 8 then
      return invalid("id must be a local identifier and keys must contain 1-8 physical inputs")
    end
    for _, k in ipairs(a.keys) do
      if type(k) ~= "string" or #k == 0 or #k > 64 then return invalid("input names must be non-empty strings of at most 64 bytes") end
      if k == "Escape" then return invalid("keys must name supported keyboard, mouse-button, or gamepad-button inputs; Escape is reserved") end
    end
    S.bindings[a.id] = {keys = deepcopy(a.keys), context = a.context or "default"}
    return {id = manifest.id .. ":" .. a.id, keys = deepcopy(a.keys), context = a.context and (manifest.id .. ":" .. a.context) or "default"}
  end)
  define("input.unbind", function(a)
    if type(a) ~= "table" or not local_id(a.id) then return invalid("expected {id = local_action_id}") end
    local had = S.bindings[a.id] ~= nil; S.bindings[a.id] = nil
    return {id = manifest.id .. ":" .. a.id, removed = had}
  end)
  define("input.state", function(a)
    if type(a) ~= "table" or not local_id(a.id) then return invalid("expected a local action id") end
    local b = S.bindings[a.id]
    if not b then return invalid("input action is not registered by this mod") end
    local down = false
    for _, k in ipairs(b.keys) do if S.held[k] then down = true end end
    return {id = manifest.id .. ":" .. a.id, context = b.context, active = true, down = down}
  end)
  define("input.consume", function(a)
    if type(a) ~= "table" or not local_id(a.id) then return invalid("expected a local action id") end
    local b = S.bindings[a.id]
    if not b then return invalid("input action is not registered by this mod") end
    local pressed = false
    for _, k in ipairs(b.keys) do if S.edge[k] then pressed = true; S.edge[k] = nil end end
    return {id = manifest.id .. ":" .. a.id, context = b.context, active = true, pressed = pressed}
  end)

  -- text -------------------------------------------------------------------------------------------------------------------
  for k, v in pairs(opts.texts or {}) do S.texts[k] = v end
  local function text_key(a, allowed, op)
    if type(a) ~= "table" or not only_fields(a, allowed, op) then return nil, op .. " received unsupported arguments" end
    if type(a.key) ~= "string" or not a.key:match("^[%w_]+%.[%w_%.%-]+$") then
      return nil, "key must be a message file key, a dot and a message id (see lang-export)"
    end
    return a.key
  end
  define("text.get", function(a)
    local key, why = text_key(a, {key = true}, "text.get"); if not key then return invalid(why) end
    local owner, t = S.text_owner[key], S.texts[key]
    return {key = key, text = t, source = owner and ("mod:" .. owner) or (t and "language file" or "disc")}
  end)
  define("text.set", function(a)
    local key, why = text_key(a, {key = true, text = true}, "text.set"); if not key then return invalid(why) end
    if type(a.text) ~= "string" or #a.text > 4096 then return invalid("text.set requires text of at most 4096 bytes") end
    if S.text_owner[key] and S.text_owner[key] ~= manifest.id then return failed("another mod (" .. S.text_owner[key] .. ") already sets this message") end
    S.text_owner[key] = manifest.id; S.texts[key] = a.text
    S.text_sets = (S.text_sets or 0) + 1
    return {key = key, applies = "when the message file next loads"}
  end)
  define("text.clear", function(a)
    local key, why = text_key(a, {key = true}, "text.clear"); if not key then return invalid(why) end
    if S.text_owner[key] ~= manifest.id then return invalid("this mod does not set that message") end
    S.text_owner[key] = nil; S.texts[key] = nil
    return {key = key, applies = "when the message file next loads"}
  end)

  -- the globals ------------------------------------------------------------------------------------------------------------
  local mm = {}
  mm.log = function(level, msg)
    -- Like lua_runtime.cpp:3481-3486: any level but debug|info|warning|error logs nothing and returns nil, message.
    if level ~= "debug" and level ~= "info" and level ~= "warning" and level ~= "error" then
      S.refused_logs = (S.refused_logs or 0) + 1
      return nil, "log level must be debug, info, warning, or error"
    end
    S.logs[#S.logs + 1] = {level = level, message = msg}
  end
  mm.on = function(name, fn)
    assert(type(name) == "string" and type(fn) == "function", "moonmod.on(event, callback)")
    S.callbacks[name] = S.callbacks[name] or {}
    table.insert(S.callbacks[name], fn)
  end
  mm.settings = {get = function(id)
    if not declared[id] then fake.undeclared_reads[id] = true end
    return deepcopy(values[id])
  end}
  mm.storage = {
    get = function(k) return deepcopy(S.storage[k]) end,
    set = function(k, v) S.storage[k] = deepcopy(v); return true end,
    delete = function(k) S.storage[k] = nil; return true end,
  }
  mm.api = {supports = function(path)
    if type(path) ~= "string" then error("moonmod.api.supports(path)") end
    if unsupported[path] then return false, "unsupported in this harness" end
    -- Like DC_Web api.cpp:491, supports() searches only operations; events are listed by game.events.list().
    if is_event(path) and not impl[path] then return false, path .. " is an event, not an operation" end
    if impl[path] or supported[path] then return true end
    return false, "this engine does not bind " .. path
  end}
  game.events = game.events or {}
  game.events.list = function()
    local list = {}
    for name in pairs(known_events) do list[#list + 1] = {name = name} end
    for name in pairs(supported) do if is_event(name) and not known_events[name] then list[#list + 1] = {name = name} end end
    table.sort(list, function(a, b) return a.name < b.name end)
    return {game = "chronicle", events = list}
  end
  S.game, S.moonmod = game, mm
  fake.game, fake.moonmod = game, mm

  -- helpers ----------------------------------------------------------------------------------------------------------------
  function fake:install() _G.moonmod = mm; _G.game = game; return self end

  function fake:emit(name, payload)
    local list = S.callbacks[name]
    if not list then return 0 end
    local copy = {table.unpack(list)}
    for _, cb in ipairs(copy) do cb(payload) end      -- an error in a raw handler propagates, as a bug in the mod should
    return #copy
  end
  function fake:tick(n)
    for _ = 1, n or 1 do
      S.frame = S.frame + 1
      self:emit("game.tick", {frame = S.frame})
      for k, left in pairs(S.press_left) do
        if left <= 1 then S.press_left[k] = nil; S.held[k] = nil; S.edge[k] = nil else S.press_left[k] = left - 1 end
      end
    end
  end
  -- press(button, frames): down with a fresh press edge for `frames` ticks (default 1); hold keeps it down; release ends it.
  function fake:press(button, frames) S.held[button] = true; S.edge[button] = true; S.press_left[button] = frames or 1 end
  function fake:hold(button) S.held[button] = true; S.edge[button] = true; S.press_left[button] = nil end
  function fake:release(button) S.held[button] = nil; S.edge[button] = nil; S.press_left[button] = nil end

  -- scene helpers (each emits game.scene.entered, runtime.md:296-299)
  local function entered(scene) fake:emit("game.scene.entered", {scene_id = scene, native_mode = scene, frame = S.frame}) end
  function fake:enter_dungeon(dungeon_id, floor, back)
    S.context, S.dungeon_id, S.floor, S.back_floor = "dungeon", dungeon_id or 0, floor or 0, back or false
    S.area_id = S.dungeon_id                  -- cur_georama: the dungeon last entered (dun/gameloop.cpp:1356)
    S.monsters = {}; S.next_slot = 0
    entered("dungeon")
  end
  function fake:enter_town() S.context, S.dungeon_id, S.floor, S.back_floor = "town", nil, nil, false; S.monsters = {}; entered("town") end
  function fake:to_title() S.context = "title"; entered("title") end

  -- save helpers: the game saving / loading a slot. The save events exist only when opts.supports lists them.
  -- fake:save(slot_id, generation): optionally to another slot (the config's last file becomes that slot).
  function fake:save(slot_id, generation)
    if slot_id ~= nil then S.slot = {slot_id = slot_id, slot_generation = generation or 1} end
    S.saves = (S.saves or 0) + 1
    if supported["game.save.written"] then
      self:emit("game.save.written", {slot_id = S.slot and S.slot.slot_id, slot_generation = S.slot and S.slot.slot_generation})
    end
  end
  function fake:load_save(slot_id, generation)
    S.slot = slot_id and {slot_id = slot_id, slot_generation = generation or 1} or nil
    if S.context == "title" then S.context = "town" end
    if supported["game.save.loaded"] then self:emit("game.save.loaded", {slot_id = slot_id, slot_generation = generation}) end
  end

  -- new game from the title: the config keeps the last slot, and no load event is sent.
  function fake:new_game() S.context = "town" end
  -- sandbox / co-op visit sessions (title modes). game.session.started / ended are sent only when opts.supports lists
  -- them (opt-in, like the save events); save.slot_id answers nil while a session runs.
  function fake:start_session(kind)
    S.session = kind or "sandbox"
    if S.context == "title" then S.context = "dungeon" end
    if supported["game.session.started"] then self:emit("game.session.started", {kind = S.session, owner = "test.mod", mode = "test", frame = S.frame}) end
  end
  function fake:end_session(reason)
    local kind = S.session; S.session = nil
    if supported["game.session.ended"] then self:emit("game.session.ended", {kind = kind, owner = "test.mod", mode = "test", reason = reason or "ended", frame = S.frame}) end
  end

  -- state inspectors and setters
  function fake:hp(id) return S.chars[id or S.active].hp end
  function fake:gilda() return S.gilda end
  function fake:bag() local t = {}; for _, st in ipairs(S.bag) do t[#t + 1] = st.item_no end; return t end
  function fake:count(item_no) return count_of(item_no) end
  function fake:set_quick(slot, item_no, count) S.quick[slot] = {item_no = item_no, count = count or 1} end
  function fake:define_item(no, name) S.item_defs[no] = name or ("Item " .. no) end
  function fake:give_bag(item_no, n) for _ = 1, n or 1 do S.bag[#S.bag + 1] = {item_no = item_no, count = 1} end end
  function fake:notices() local t = {}; for _, n in ipairs(S.notices) do t[#t + 1] = n.message end; return t end
  function fake:last_notice() return S.notices[#S.notices] and S.notices[#S.notices].message end
  function fake:boxes() return S.message_boxes end
  function fake:text(key) return S.texts[key] end
  function fake:slot_data(key) return deepcopy(S.save[key]) end
  function fake:calls_of(path) local t = {}; for _, c in ipairs(S.call_log) do if c.path == path then t[#t + 1] = c.args end end; return t end
  function fake:call_count(path) return S.calls[path] or 0 end
  function fake:logs_matching(pat) local t = {}; for _, l in ipairs(S.logs) do if l.message:find(pat) then t[#t + 1] = l end end; return t end
  function fake:error_logs() local t = {}; for _, l in ipairs(S.logs) do if l.level == "error" then t[#t + 1] = l end end; return t end
  function fake:shop(n) return S.shops[n] end
  function fake:price(no) return price_of(no) end
  function fake:weapons_of(c) return S.weapons[c] end
  function fake:set_context(ctx) S.context = ctx end
  function fake:set_hp(id, hp) S.chars[id].hp = hp end
  function fake:set_char(id, fields) for k, v in pairs(fields) do S.chars[id][k] = v end end   -- test setup: defense, max_water, max_hp ...

  require("engine_stubs").attach(fake, {price_max = opts.price_max or 65535})
  if opts.install ~= false then fake:install() end
  return fake
end

return F
