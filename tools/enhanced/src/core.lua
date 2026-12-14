-- Dark Cloud Enhanced for MoonFactory: core. Shared by every feature module.
-- A port of Gundorada Workshop's DarkCloud-Enhanced v1.0.1 (BSD-2, see LICENSE-DarkCloud-Enhanced.txt).
-- Source layout: tools/enhanced/src (core), data (tables transcribed from the C#), features (one file per feature);
-- tools/enhanced/build.py joins them into mods/gundorada.enhanced/main.lua. Edit the sources, not main.lua.
--
-- Comments of the form "Enhanced: File.cs:123" name the original code each rule is ported from.

local E = {features = {}, data = {}, state = nil, frame = 0}

-- Calls ------------------------------------------------------------------------------------------------------------
-- Every game call goes through E.call("domain.op", args). An op the running engine does not bind (an older DC_Web,
-- or one of the Enhanced engine additions missing) returns nil plus an error, and E.has() lets a feature switch itself
-- off up front instead of failing each frame.
local supported = {}
function E.has(path)
  if supported[path] == nil then
    local ok, yes = pcall(function() return moonmod.api.supports(path) end)
    supported[path] = (ok and yes) and true or false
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

function E.call(path, ...)
  local fn = resolve(path)
  if not fn then return nil, {code = "unsupported", message = path .. " is not in this engine"} end
  local ok, a, b = pcall(fn, ...)
  if not ok then return nil, {code = "failed", message = tostring(a)} end
  return a, b
end

function E.log(level, text) pcall(moonmod.log, level, "[enhanced] " .. tostring(text)) end

function E.setting(id, fallback)
  local v = moonmod.settings.get(id)
  if v == nil then return fallback end
  return v
end

-- Random numbers with C#'s System.Random.Next semantics: next(n) is 0..n-1, next(a, b) is a..b-1.
E.rng = {}
function E.rng.next(a, b)
  if b == nil then return math.random(0, a - 1) end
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
local timers = {}
function E.ms(ms) return math.max(1, math.floor(ms * 60 / 1000 + 0.5)) end
function E.after(frames, fn)
  local t = {at = E.frame + math.max(1, frames), fn = fn}
  table.insert(timers, t)
  return t
end
function E.every(frames, fn)
  frames = math.max(1, frames)
  local t = {every = frames, at = E.frame + frames, fn = fn}
  table.insert(timers, t)
  return t
end

E.on("game.tick", function(ev)
  E.frame = ev.frame or (E.frame + 1)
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
function E.cancel(t) if t then t.cancelled = true; t.every = nil end end

-- Per-save state ---------------------------------------------------------------------------------------------------
-- Enhanced keeps its flags in unused bytes of the game's save (Resources/enhancedmodflagaddresses.txt), so they go
-- back to the saved values when a save is reloaded. Here E.state is the live copy for the loaded slot. With the save
-- events (engine addition E24) it is written to the mod's save data only when the game itself saves, and read back
-- when a save is loaded; without them it is written through at once.
local function slot_key()
  local s = E.call("save.slot_id")
  if not s or not s.slot_id then return nil end
  return "slot:" .. tostring(s.slot_id) .. ":" .. tostring(s.slot_generation)
end

local function fresh_state() return {flags = {}, v = 1} end

function E.load_state()
  local key = slot_key() or "slot:none"
  local stored = E.call("save.get", key)
  E.state = type(stored) == "table" and stored or fresh_state()
  E.state_key = key
end

function E.commit_state()
  if not E.state then return end
  -- A live copy that belongs to another slot is dropped, never written under this slot's key.
  if (slot_key() or "slot:none") ~= E.state_key then E.load_state(); return end
  E.call("save.set", E.state_key, E.state)
end

-- The live copy always belongs to the slot now loaded: a load that skips the title (or any slot change) reloads it.
local function current()
  if not E.state or (slot_key() or "slot:none") ~= E.state_key then E.load_state() end
end
local write_through = not E.has("game.save.written")
function E.flag(name, default)
  current()
  local v = E.state.flags[name]
  if v == nil then return default end
  return v
end
function E.set_flag(name, value)
  current()
  E.state.flags[name] = value
  if write_through then E.commit_state() end
end

E.on("game.save.written", function() E.commit_state() end)
E.on("game.save.loaded", function() E.load_state() end)
E.on("game.scene.entered", function(ev)
  if ev.scene_id == "title" then E.state = nil end
end)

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
      E.log("warn", f.id .. " is off: this engine lacks " .. table.concat(missing, ", "))
    else
      local ok, err = pcall(f.setup, E)
      if not ok then E.log("error", f.id .. " failed to start: " .. tostring(err)) end
    end
  end
end
