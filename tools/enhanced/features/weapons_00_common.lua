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

-- Dungeon, playing on the floor (not loading, not in a menu or paused), the active character `char` with weapon `no`.
function W.equipped(char, no)
  local w = E.call("world.get")
  if type(w) ~= "table" or w.context ~= "dungeon" or w.walking ~= true then return false end
  local p = E.call("player.get")
  if type(p) ~= "table" or p.character ~= char then return false end
  return p.weapon ~= nil and (p.weapon.item_no or p.weapon.id) == no
end

function W.walking()
  local w = E.call("world.get")
  return type(w) == "table" and w.context == "dungeon" and w.walking == true
end

