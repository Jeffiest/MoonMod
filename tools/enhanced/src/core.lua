-- Dark Cloud Enhanced for MoonFactory: core. Shared by every feature module.
-- A port of Gundorada Workshop's DarkCloud-Enhanced v1.0.1 (BSD-2, see LICENSE-DarkCloud-Enhanced.txt).
-- Source layout: tools/enhanced/src (core), data (tables transcribed from the C#), features (one file per feature);
-- tools/enhanced/build.py joins them into mods/gundorada.enhanced/main.lua. Edit the sources, not main.lua.
--
-- Comments of the form "Enhanced: File.cs:123" name the original code each rule is ported from.
--
-- Core API (for feature modules):
--   E.has(path)                 op or event supported here (and, for ops, permitted by mod.json; see E.permissions)
--   E.call(path, ...)           pcall'd game.<path>(...): result, or nil plus {code, message}
--   E.log(level, text)          level debug|info|warning|error ("warn" is accepted and sent as "warning")
--   E.setting(id, fallback)     a mod.json setting
--   E.rng.next(n) / next(a, b)  C# System.Random.Next semantics (next(0) and next(a, a) return 0 / a)
--   E.popup(text, ms)           the game's message box (E25) or a notification
--   E.on(event, fn)             one engine subscription per event, every handler pcall'd
--   E.after(frames, fn) / E.every(frames, fn) / E.cancel(t) / E.ms(ms) / E.frame   tick timers
--   E.world() / E.player()      world.get() / player.get() results cached for the current tick (read-only tables)
--   E.uncache()                 drop that cache (after a write that changes what world.get/player.get report)
--   E.flag(name, default) / E.set_flag(name, value)   per-save flags (see "Per-save state")
--   E.on_state_loaded(fn)       fn(info) runs when the flags for a game are ready (see "Per-save state")
--   E.feature(id, needs, setup) / E.start()            feature registry

local E = {features = {}, data = {}, state = nil, state_key = nil, frame = 0}

-- Calls ------------------------------------------------------------------------------------------------------------
-- Every game call goes through E.call("domain.op", args). An op the running engine does not bind (an older DC_Web,
-- or one of the Enhanced engine additions missing) returns nil plus an error, and E.has() lets a feature switch itself
-- off up front instead of failing each frame.
-- moonmod.api.supports searches only the operation catalogue (DC_Web api.cpp:491), so event names are checked against
-- game.events.list() instead. Runtime events (runtime.*, game.tick) are always there.
-- supports() looks at capabilities only, not at the manifest's permissions (lua_runtime.cpp:2601-2608 refuses the call
-- later with permission_denied). E.permissions is the mod.json "permissions" list (the test suite checks the two match):
-- an op whose catalogue permission (moonmod.api.list) is not in it counts as unsupported. A call refused with
-- permission_denied also turns the op off for the rest of the session and is logged once.
E.permissions = {"storage.read", "storage.write", "game.read", "game.write", "content.register", "scripts.override"}

local supported = {}
local events = nil
local function event_set()
  if events then return events end
  events = {["game.tick"] = true, ["runtime.loaded"] = true, ["runtime.unloaded"] = true}
  local ok, r = pcall(function() return game.events.list() end)
  if ok and type(r) == "table" and type(r.events) == "table" then
    for _, ev in ipairs(r.events) do if type(ev) == "table" and ev.name then events[ev.name] = true end end
  end
  return events
end
local op_permission = nil
local function permitted(path)
  if op_permission == nil then
    op_permission = {}
    local ok, list = pcall(function() return moonmod.api.list() end)
    if ok and type(list) == "table" then
      for _, o in ipairs(list) do
        if type(o) == "table" and type(o.path) == "string" then op_permission[o.path] = o.permission end
      end
    end
  end
  local need = op_permission[path]
  if type(need) ~= "string" or need == "" then return true end
  for _, p in ipairs(E.permissions) do if p == need then return true end end
  return false
end
function E.has(path)
  if supported[path] == nil then
    local ok, yes = pcall(function() return moonmod.api.supports(path) end)
    if ok and yes then supported[path] = permitted(path)
    else supported[path] = event_set()[path] and true or false end
  end
  return supported[path]
end

local function resolve(path)
  local fn = game
  for part in path:gmatch("[^.]+") do
    if type(fn) ~= "table" then return nil end
    fn = fn[part]
  end
  return type(fn) == "function" and fn or nil
end

local LEVELS = {debug = true, info = true, warning = true, error = true}
-- moonmod.log refuses any other level and logs nothing (lua_runtime.cpp:3481-3486).
function E.log(level, text)
  if level == "warn" then level = "warning" elseif not LEVELS[level] then level = "info" end
  pcall(moonmod.log, level, "[enhanced] " .. tostring(text))
end

local denied_logged = {}
function E.call(path, ...)
  local fn = resolve(path)
  if not fn then return nil, {code = "unsupported", message = path .. " is not in this engine"} end
  local ok, a, b = pcall(fn, ...)
  if not ok then return nil, {code = "failed", message = tostring(a)} end
  if a == nil and type(b) == "table" and b.code == "permission_denied" then
    supported[path] = false
    if not denied_logged[path] then
      denied_logged[path] = true
      E.log("warning", path .. " is off: " .. tostring(b.message or "permission denied") .. " (add it to mod.json)")
    end
  end
  return a, b
end

function E.setting(id, fallback)
  local v = moonmod.settings.get(id)
  if v == nil then return fallback end
  return v
end

-- Random numbers with C#'s System.Random.Next semantics: next(n) is 0..n-1 (next(0) is 0), next(a, b) is a..b-1.
E.rng = {}
function E.rng.next(a, b)
  if b == nil then
    if a <= 1 then return 0 end
    return math.random(0, a - 1)
  end
  if b <= a then return a end
  return math.random(a, b - 1)
end

-- Messages ---------------------------------------------------------------------------------------------------------
-- Enhanced shows its dungeon popups in the game's own message box (Dayuppy.cs:833, colour escapes ^W ^Y ^B ^G ^O ^R).
-- The text is kept with those escapes in the data; E.popup sends it through the engine's message box when the
-- engine has it (dungeon message op, decision D5) and otherwise as a notification with the escapes stripped.
local function plain(text) return (text:gsub("%^[WYBGOR]", "")) end
function E.popup(text, ms)
  if E.has("ui.message_box") then
    local ok = E.call("ui.message_box", {text = text, ms = ms or 3000})
    if ok then return end
  end
  local msg = plain(text):gsub("[%c]", " "):gsub("  +", " ")
  if #msg > 200 then msg = msg:sub(1, 197) .. "..." end
  E.call("ui.notify", {message = msg})
end

-- Takes this mod's message box down now (the dungeon's own message comes back); a no-op on an engine without the op.
function E.popup_close()
  if E.has("ui.message_box_close") then return E.call("ui.message_box_close") end
end

-- Events and timers ------------------------------------------------------------------------------------------------
local handlers = {}
function E.on(name, fn)
  if not handlers[name] then
    handlers[name] = {}
    moonmod.on(name, function(ev)
      for _, h in ipairs(handlers[name]) do
        local ok, err = pcall(h, ev or {})
        if not ok then E.log("error", name .. ": " .. tostring(err)) end
      end
    end)
  end
  table.insert(handlers[name], fn)
end

-- Timers count game ticks (60 per second); Enhanced's millisecond sleeps are converted with E.ms().
-- E.frame is 0 until the first game.tick, which carries the runtime's frame number (a large number after a mid-session
-- enable or a hot reload). A timer created before that tick is placed when it arrives, counting its delay from the
-- frame before it, so setup's timers do not all come due at once on the first tick.
-- E.every spreads its timers: the n-th E.every first runs (n mod interval) frames before its interval is up (never
-- later than one interval), so polls with the same interval made at the same time fall on different ticks. Later runs
-- keep the interval.
local timers = {}
local synced = false
local every_count = 0
function E.ms(ms) return math.max(1, math.floor(ms * 60 / 1000 + 0.5)) end
local function place(t, base) t.at = base + t.delay; t.delay = nil end
function E.after(frames, fn)
  local t = {delay = math.max(1, frames), fn = fn}
  if synced then place(t, E.frame) end
  table.insert(timers, t)
  return t
end
function E.every(frames, fn)
  frames = math.max(1, math.floor(frames))
  local t = {every = frames, delay = frames - every_count % frames, fn = fn}
  every_count = every_count + 1
  if synced then place(t, E.frame) end
  table.insert(timers, t)
  return t
end
function E.cancel(t) if t then t.cancelled = true; t.every = nil end end

-- Per-tick cache of world.get / player.get (several polls ask for them on the same tick).
local tick_cache = {}
local function cached(path)
  local c = tick_cache[path]
  if not c then c = {E.call(path)}; tick_cache[path] = c end
  return c[1], c[2]
end
function E.world() return cached("world.get") end
function E.player() return cached("player.get") end
function E.uncache() tick_cache = {} end

local on_first_tick   -- set by the per-save state section

E.on("game.tick", function(ev)
  tick_cache = {}
  if not synced then
    synced = true
    local now = ev.frame or (E.frame + 1)
    for _, t in ipairs(timers) do if t.delay then place(t, now - 1) end end
  end
  E.frame = ev.frame or (E.frame + 1)
  if on_first_tick then local f = on_first_tick; on_first_tick = nil; f() end
  local i = 1
  while i <= #timers do
    local t = timers[i]
    if t.cancelled then
      table.remove(timers, i)
    elseif E.frame >= t.at then
      local ok, err = pcall(t.fn)
      if not ok then E.log("error", "timer: " .. tostring(err)) end
      if t.every and not t.cancelled then t.at = E.frame + t.every; i = i + 1
      else table.remove(timers, i) end
    else
      i = i + 1
    end
  end
end)

-- Per-save state ---------------------------------------------------------------------------------------------------
-- Enhanced keeps its flags in unused bytes of the game's save (Resources/enhancedmodflagaddresses.txt), so they go
-- back to the saved values when a save is reloaded. Here E.state = {flags = {...}, v = 1} is the live copy for the game
-- being played, and E.state_key the mod save key it belongs to ("slot:<id>:<generation>"), or nil when it belongs to
-- no save yet (a new game before its first save, a sandbox or co-op visit session).
--
-- save.slot_id is the config's "last saved/loaded file", not "the save in memory" (memorycardaccess.cpp:98-104), and
-- each call stats the slot file and parses state.json. So the key is read only on game.scene.entered, the save events
-- and the session events, and cached; E.flag is a table read.
--
-- What is a load, a save, a new game:
--  * Title scene: the live state is dropped. The first non-title scene after it "enters the game": with the save
--    events (E24) a game.save.loaded seen at the title means that save's state is already loaded; no load event means a
--    new game, which starts fresh and is stored nowhere until its first save. Without E24 the state stored under the
--    current slot key is read (so a new game reads the last-used slot's flags until it saves: a known limit).
--  * game.save.loaded (E24): the state stored under that save's key replaces the live one.
--  * game.save.written (E24): the live state is written under the save's key. A new key (first save, or "load slot 1,
--    save to slot 2") carries the live state over; it never reloads.
--  * A key change seen on a later scene entry (no title in between) is a save the mod did not hear about: carried too.
--    Dark Cloud loads saves only from the title, so a mid-game load cannot look like this.
--  * game.session.started (sandbox, co-op visit; slot_id is nil there): a fresh state that is never stored.
--    game.session.ended drops it.
--  * A mid-session enable or hot reload (first tick, no scene seen, world.get answers): the current slot's state.
--
-- Saving: with game.save.written (E.save_mode == "commit_on_save") the state is written only when the game saves, so
-- it reloads with the save like Enhanced's in-save bytes. Without it (E.save_mode == "write_through") each flag change
-- is written at once (only when the value changes): progress is kept, but a reload without saving keeps the flags while
-- the game rolls back (a reward flag can outlive the reward item). That is the fallback until E24 is in the engine.
--
-- E.on_state_loaded(fn): fn(info) runs, pcall'd, each time the flags for a game are ready, with the world loaded:
--   on the first town / dungeon / menu scene (scene "other" does not count before a game is entered) of a game (info.reason "enter", or "new_game"), after a save is loaded (info.reason
--   "load"; at the next non-title scene if the load happened at the title), at a sandbox/visit session start
--   ("session"), and on the first tick of a mid-session enable or hot reload ("enable"). info.key is E.state_key.
-- Features put their "re-apply saved state" code here (stat caps, sea visibility, zones, item flags, shop day, Zeus
-- attack, ...) instead of in setup (which runs at the title, before any save is loaded) or on raw game.save.loaded.
-- It does not run on a save (the state does not change) or on ordinary scene changes.
local SAVE_WRITTEN, SAVE_LOADED = "game.save.written", "game.save.loaded"
local commit_on_save = E.has(SAVE_WRITTEN)
local has_loaded_event = E.has(SAVE_LOADED)
E.save_mode = commit_on_save and "commit_on_save" or "write_through"

local st = {
  key = nil,            -- the slot key last read (cache of save.slot_id)
  at_title = false,     -- the last scene entered was the title
  in_game = false,      -- a non-title scene was entered (or the enable probe found a loaded game)
  origin = nil,         -- how E.state was made: lazy | enter | new_game | load | session | enable
  dirty = false,        -- set_flag since the state was made
  pending = nil,        -- reason of an on_state_loaded run waiting for the next non-title scene
  session = false,      -- a sandbox / visit session is running
}
local loaded_fns = {}
function E.on_state_loaded(fn) table.insert(loaded_fns, fn) end

local function slot_key()
  local s = E.call("save.slot_id")
  if type(s) ~= "table" or s.slot_id == nil then return nil end
  return "slot:" .. tostring(s.slot_id) .. ":" .. tostring(s.slot_generation)
end
local function read_key() st.key = slot_key(); return st.key end
-- The autosave event carries slot_id "auto" (generation null, autosave true). It is its own store ("slot:auto"); the numbered
-- slot stays the current one (the engine's save.slot_id does not move on an autosave write or load).
local AUTO_KEY = "slot:auto"
local function is_auto(ev) return type(ev) == "table" and (ev.autosave == true or ev.slot_id == "auto") end
local function key_of(ev)
  if type(ev) == "table" and ev.slot_id ~= nil then
    st.key = "slot:" .. tostring(ev.slot_id) .. ":" .. tostring(ev.slot_generation)
    return st.key
  end
  return read_key()
end

-- E.in_game(): a town or dungeon scene (or a mid-session enable that found a loaded game) has been entered since the title.
-- The window between a load at the title and the first scene is NOT in game: the save data is already replaced there.
function E.in_game() return st.in_game and not st.at_title end

local function fresh_state() return {flags = {}, v = 1} end
local function use(state, key, origin)
  E.state, E.state_key, st.origin, st.dirty = state, key, origin, false
end
local function load_from(key, origin)
  local stored = key and E.call("save.get", key)
  use(type(stored) == "table" and type(stored.flags) == "table" and stored or fresh_state(), key, origin)
end

local function commit()
  if E.state and E.state_key and not st.session then E.call("save.set", E.state_key, E.state) end
end
function E.commit_state() commit() end
function E.load_state() load_from(read_key(), "load") end

local function fire(reason)
  st.pending = nil
  local info = {reason = reason, key = E.state_key}
  for _, fn in ipairs(loaded_fns) do
    local ok, err = pcall(fn, info)
    if not ok then E.log("error", "on_state_loaded: " .. tostring(err)) end
  end
end

-- A flag read before the game is entered (setup at the title, or a feature at load) reads the current slot; the
-- first non-title scene decides again.
local function ensure()
  if E.state then return end
  if st.session then use(fresh_state(), nil, "session")
  else load_from(read_key(), st.in_game and "enter" or "lazy") end
end

function E.flag(name, default)
  ensure()
  local v = E.state.flags[name]
  if v == nil then return default end
  return v
end
function E.set_flag(name, value)
  ensure()
  local old = E.state.flags[name]
  E.state.flags[name] = value
  st.dirty = true
  if not commit_on_save and (old ~= value or type(value) == "table") then commit() end
end

local function carry(key)
  E.state_key = key
  commit()
end

local function enter_game(from_title)
  if st.origin == "load" then
    -- game.save.loaded already put that save's state in place
  elseif has_loaded_event and from_title then
    read_key()
    use(fresh_state(), nil, "new_game")
  else
    load_from(read_key(), "enter")
  end
  st.in_game = true
  fire(st.origin == "new_game" and "new_game" or (st.pending or "enter"))
end

E.scene = nil     -- id of the last scene entered (title / town / dungeon / menu / other); nil before the first
E.on("game.scene.entered", function(ev)
  tick_cache = {}
  E.scene = ev.scene_id
  if ev.scene_id == "title" then
    if st.session then return end
    E.state, E.state_key, st.origin, st.pending = nil, nil, nil, nil
    st.at_title, st.in_game = true, false
    return
  end
  -- Scene "other" is the start-up screens (opening movie, language select), the dungeon loader and the ending save screen
  -- (gameloop.cpp:1043-1058): no world exists yet, so it does not enter a game that has not been entered.
  if ev.scene_id == "other" and not st.in_game then return end
  local from_title = st.at_title
  st.at_title = false
  if st.session then
    ensure()
    st.in_game = true
    if st.pending then fire(st.pending) end
    return
  end
  if not E.state or from_title or not st.in_game or st.origin == "lazy" then
    enter_game(from_title)
    return
  end
  local key = slot_key()
  if key ~= st.key then
    st.key = key
    if st.origin == "enable" and not st.dirty then
      -- enabled mid-session (perhaps at the title after a game) and nothing changed since: read it as a load
      load_from(key, "enable")
      fire("load")
    elseif key then
      carry(key)
    end
  end
  if st.pending then fire(st.pending) end
end)

E.on(SAVE_LOADED, function(ev)
  st.session = false
  if is_auto(ev) then
    load_from(AUTO_KEY, "load")
    E.state_key = read_key()      -- later saves belong to the numbered slot that is still current
  else
    load_from(key_of(ev), "load")
  end
  if st.at_title or not st.in_game and not E.call("world.get") then st.pending = "load"
  else st.in_game = true; fire("load") end
end)

E.on(SAVE_WRITTEN, function(ev)
  if st.session then return end
  if is_auto(ev) then
    if E.state then E.call("save.set", AUTO_KEY, E.state) end
    return
  end
  local key = key_of(ev)
  if not key or not E.state then return end
  carry(key)
end)

E.on("game.session.started", function()
  st.session = true
  use(fresh_state(), nil, "session")
  st.pending = "session"
end)
E.on("game.session.ended", function()
  if not st.session then return end
  st.session, st.in_game = false, false
  if st.origin == "session" then E.state, E.state_key, st.origin = nil, nil, nil end
  st.pending = nil
end)

-- Mid-session enable / hot reload: no scene event has been seen, and the game answers world.get.
on_first_tick = function()
  if st.in_game or st.at_title or st.session then return end
  if not E.call("world.get") then return end
  if not E.state or st.origin == "lazy" then load_from(read_key(), "enable") end
  st.in_game = true
  fire(st.origin == "load" and "load" or "enable")
end

-- Feature registry -------------------------------------------------------------------------------------------------
-- E.feature(id, setup): setup(E) runs once at load. A feature that needs engine ops lists them in `needs`; if any is
-- missing the feature is skipped and logged once, so the rest of the mod still runs on an older engine.
function E.feature(id, needs, setup)
  if setup == nil then setup, needs = needs, {} end
  table.insert(E.features, {id = id, needs = needs, setup = setup})
end

function E.start()
  for _, f in ipairs(E.features) do
    local missing = {}
    for _, op in ipairs(f.needs) do if not E.has(op) then table.insert(missing, op) end end
    if #missing > 0 then
      E.log("warning", f.id .. " is off: this engine lacks " .. table.concat(missing, ", "))
    else
      local ok, err = pcall(f.setup, E)
      if not ok then E.log("error", f.id .. " failed to start: " .. tostring(err)) end
    end
  end
end
