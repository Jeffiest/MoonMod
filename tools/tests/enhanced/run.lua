-- Test runner for mods/gundorada.enhanced. Run from the repository root with any Lua 5.4 or newer:
--   lua tools/tests/enhanced/run.lua [name-filter]
-- Builds nothing: run `python3 -I tools/enhanced/build.py` first. Every tools/tests/enhanced/test_*.lua returns a
-- function(T). T.new_game(opts) loads a fresh fake world (tools/tests/enhanced/fake_game.lua, opts as Fake.new takes them
-- plus the ones below) and a fresh copy of the mod, so tests never share state.
--   opts.core_only = true  loads only tools/enhanced/src/core.lua (E, no features, no on_load): for tests of core itself.
--   opts.no_load   = true  loads the mod but does not call mod.on_load().
-- It returns G = {fake, mod, E, game, moonmod}: `E` is the mod's shared helper table (main.lua keeps it local, so the
-- loader appends `mod.E = E` before the file's final `return mod`; the mod text itself is unchanged), and G:tick(n) /
-- G:emit(name, payload) forward to the fake. T.check(cond, label), T.eq(got, want, label), T.deep_eq, T.raises(fn, label), T.known(cond, label).
-- Exit code is 1 when any check fails or a test errors.

local script = debug.getinfo(1, "S").source:gsub("^@", "")
local here = script:match("^(.*)[/\\][^/\\]+$") or "."
local root = here:match("^(.*)[/\\]tools[/\\]tests[/\\]enhanced$") or "."
package.path = here .. "/?.lua;" .. package.path
local Fake = require("fake_game")

local MAIN = root .. "/mods/gundorada.enhanced/main.lua"
local CORE = root .. "/tools/enhanced/src/core.lua"

local passed, failed, errors, known = 0, 0, 0, 0
local current = "?"
local failures = {}

local T = {}
function T.check(cond, label)
  if cond then passed = passed + 1
  else failed = failed + 1; failures[#failures + 1] = current .. ": " .. tostring(label); print("  FAIL  " .. tostring(label)) end
  return cond and true or false
end
local function show(v)
  if type(v) == "table" then
    local parts = {}
    for k, x in pairs(v) do parts[#parts + 1] = tostring(k) .. "=" .. show(x) end
    table.sort(parts)
    return "{" .. table.concat(parts, ",") .. "}"
  end
  return tostring(v)
end
function T.eq(got, want, label)
  local ok = got == want
  if not ok then label = tostring(label) .. " (got " .. show(got) .. ", want " .. show(want) .. ")" end
  return T.check(ok, label)
end
local function deep_equal(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k, v in pairs(a) do if not deep_equal(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
function T.deep_eq(got, want, label)
  local ok = deep_equal(got, want)
  if not ok then label = tostring(label) .. " (got " .. show(got) .. ", want " .. show(want) .. ")" end
  return T.check(ok, label)
end
-- T.known(cond, label): a check for a defect reported against core.lua but not yet fixed. It passes when the code is
-- right; while the defect stands it prints KNOWN ISSUE and is counted apart, without failing the run.
function T.known(cond, label)
  if cond then passed = passed + 1
  else known = known + 1; print("  KNOWN ISSUE  " .. tostring(label)) end
  return cond and true or false
end
function T.raises(fn, label) return T.check(not pcall(fn), label) end
T.Fake, T.root = Fake, root

local function read(path)
  local f = assert(io.open(path, "rb"), "cannot open " .. path .. " (build the mod first: python3 -I tools/enhanced/build.py)")
  local s = f:read("a"); f:close(); return s
end

function T.new_game(opts)
  opts = opts or {}
  local fake = Fake.new(opts)               -- installs `moonmod` and `game` as globals
  local G = {fake = fake, game = fake.game, moonmod = fake.moonmod}
  function G.tick(_, n) fake:tick(n) end
  function G.emit(_, name, payload) return fake:emit(name, payload) end
  if opts.core_only then
    local chunk = assert(load(read(CORE) .. "\nreturn E\n", "@" .. CORE, "t"))
    G.E = chunk()
    return G
  end
  local text = read(MAIN)
  local patched, n = text:gsub("\nreturn mod%s*$", "\nmod.E = E\nreturn mod\n")
  if n ~= 1 then
    patched = text
    print("  note: main.lua does not end in `return mod`; G.E is unavailable")
  end
  local chunk = assert(load(patched, "@" .. MAIN, "t"))
  G.mod = chunk()
  G.E = G.mod.E
  if not opts.no_load and G.mod.on_load then G.mod.on_load() end
  return G
end

-- Tests -----------------------------------------------------------------------------------------------------------------
local filter = arg and arg[1]
local files = {}
do
  local cmd = package.config:sub(1, 1) == "\\" and ('dir /b "' .. here .. '\\test_*.lua"') or ('ls "' .. here .. '"/test_*.lua')
  local p = io.popen(cmd)
  for line in p:lines() do files[#files + 1] = line:match("[^/\\]+$") end
  p:close()
  table.sort(files)
end

local function run(name, fn)
  current = name
  local before_fail = failed
  local ok, err = xpcall(fn, debug.traceback)
  if not ok then
    errors = errors + 1; failures[#failures + 1] = name .. ": ERROR " .. tostring(err)
    print("  ERROR " .. name .. ": " .. tostring(err))
  end
  return ok and failed == before_fail
end

-- Smoke test: the built mod loads against the fake with its default settings and ticks without logging an error.
if not filter or ("smoke"):find(filter, 1, true) then
  print("smoke")
  run("smoke", function()
    local g = T.new_game({})
    g:tick(5)
    T.check(g.mod and type(g.mod.on_load) == "function", "main.lua returns a mod with on_load")
    T.check(g.E ~= nil and type(g.E.call) == "function", "the loader exposes the core table as G.E")
    local errs = g.fake:error_logs()
    T.check(#errs == 0, "no error logged while loading and ticking" .. (errs[1] and (": " .. errs[1].message) or ""))
    local undeclared = {}
    for id in pairs(g.fake.undeclared_reads) do undeclared[#undeclared + 1] = id end
    table.sort(undeclared)
    T.check(#undeclared == 0, "every setting the mod reads is declared in mod.json (" .. table.concat(undeclared, ", ") .. ")")
  end)
end

local ran = 0
for _, file in ipairs(files) do
  if not filter or file:find(filter, 1, true) then
    print(file)
    local chunk, cerr = loadfile(here .. "/" .. file)
    if not chunk then
      errors = errors + 1; failures[#failures + 1] = file .. ": " .. tostring(cerr); print("  ERROR " .. tostring(cerr))
    else
      local ok, fn = pcall(chunk)
      if not ok or type(fn) ~= "function" then
        errors = errors + 1
        failures[#failures + 1] = file .. ": must return function(T) (" .. tostring(fn) .. ")"
        print("  ERROR " .. file .. " must return function(T)")
      else
        ran = ran + 1
        run(file, function() fn(T) end)
      end
    end
  end
end

print(string.format("\n%d test file(s): %d checks passed, %d failed, %d errors, %d known issues", ran, passed, failed, errors, known))
if failed > 0 or errors > 0 then
  for _, f in ipairs(failures) do print("  - " .. f) end
  os.exit(1)
end
os.exit(0)
