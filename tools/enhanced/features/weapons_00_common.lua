-- Shared helpers of the weapons_* features (E.wx).
local W = {}
E.wx = W

W.CHARS = {"toan", "xiao", "goro", "ruby", "ungaga", "osmond"}
W.BASE = {Toan = 258, Xiao = 300, Goro = 315, Ruby = 332, Ungaga = 348, Osmond = 364}

local function defn(id)
  local d = E.call("weapons.get", id)
  if type(d) ~= "table" then return nil end
  return d
end
W.defn = defn

-- Per-tick caches from core.lua (E.world / E.player) when the core has them, else the plain calls.
function W.world() if E.world then return E.world() end return (E.call("world.get")) end
function W.player() if E.player then return E.player() end return (E.call("player.get")) end

-- Runs fn when a save is loaded or the title screen is entered (state that must not survive another save).
function W.on_state_loaded(fn)
  if E.on_state_loaded then E.on_state_loaded(fn); return end
  E.on("game.save.loaded", fn)
  E.on("game.scene.entered", function(ev) if ev.scene_id == "title" then fn() end end)
end

-- Active (HUD) element of a weapon instance as a name: WEAPON_HAVE.best_elem when the engine reports it
-- (inst.best_elem / inst.active_element: 0..4 = fire..holy, anything else none), else nil (the tracker in weapons_element).
local KEYS = {"fire", "ice", "thunder", "wind", "holy"}
function W.best_elem_name(inst)
  local v = inst and (inst.active_element or inst.best_elem)
  if v == nil then return nil end
  if type(v) == "string" then return v end
  return KEYS[v + 1] or "none"
end

-- Dungeon, playing on the floor (not loading, not in a menu or paused), the active character `char` with weapon `no`.
function W.equipped(char, no)
  local w = W.world()
  if type(w) ~= "table" or w.context ~= "dungeon" or w.walking ~= true then return false end
  local p = W.player()
  if type(p) ~= "table" or p.character ~= char then return false end
  return p.weapon ~= nil and (p.weapon.item_no or p.weapon.id) == no
end

function W.walking()
  local w = W.world()
  return type(w) == "table" and w.context == "dungeon" and w.walking == true
end

