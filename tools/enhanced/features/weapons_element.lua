-- TQ-D2: D-pad element swap in dungeons. Enhanced: Dayuppy.cs:504-828 (ElementSwapping, CheckElements).
-- Up / Down (alone or with R1) cycles the equipped weapon's element Fire(0) Ice(1) Thunder(2) Wind(3) Holy(4) None(5);
-- only elements the weapon holds (> 0) are eligible, None always (Ruby skips None). Up goes back, Down forward.
-- Engine: weapons.element_set (E12; also refreshes visuals incl. Ruby's orbs, replacing CheckElements/0x21F10018),
-- input.bind/consume, world.get, player.state (motion gate), weapons.get. Popup text: E.data.popups.element_changed.
-- Deviations: the HUD element byte (WEAPON_HAVE.best_elem) is read when the engine reports it (inst.best_elem /
-- inst.active_element or player.weapon.*); until then the current element is tracked per weapon (starting from the
-- strongest element, none if it has none). The tracker is kept across floors and cleared on a save load or the title
-- only. Osmond's byte 0x21DC4520 (Dayuppy.cs:586) has no op, so Osmond may pick None.

local W = E.wx
local NAMES = {[0] = "Fire", [1] = "Ice", [2] = "Thunder", [3] = "Wind", [4] = "Holy", [5] = "None"}
local KEYS = {"fire", "ice", "thunder", "wind", "holy", "none"}
local cur = {}

function W.element_of(char, slot) return cur[char .. ":" .. slot] end
function W.set_element(char, slot, name) cur[char .. ":" .. slot] = name end

-- Dayuppy.cs:565-640 (Up) and 641-700 (Down), verbatim. amt[0..4] = element stock, skip = Ruby-style (no None).
-- The C# loops forever when nothing is eligible; here six steps without a hit return nil.
function W.next_element(e, dir, amt, skip)
  for _ = 1, 8 do
    if dir == "up" then
      if e == 0 then e = skip and 4 or 5 else e = e - 1 end
      if e > 4 and skip then return nil end
      if not (amt[e] == 0 and e < 5) then return e end
    else
      if e > 3 then
        if e > 4 then e = 0 elseif skip then e = 0 else e = 5 end
      else e = e + 1 end
      if e > 4 and skip then return nil end
      if e == 5 or amt[e] ~= 0 then return e end
    end
  end
  return nil
end

local FREE = {[0] = true, [1] = true, [2] = true, [8] = true, [9] = true, [10] = true, [18] = true, [19] = true,
              [20] = true, [21] = true, [22] = true, [33] = true}

E.feature("weapons_element", {"weapons.element_set", "input.bind", "input.consume"}, function(E)
  E.call("input.bind", {id = "elem_up", keys = {"Gamepad:dpup"}})
  E.call("input.bind", {id = "elem_down", keys = {"Gamepad:dpdown"}})
  local lock_until = 0
  local function try(dir)
    if E.frame < lock_until or not W.walking() then return end
    if E.has("player.state") then
      local st = E.call("player.state")
      if type(st) == "table" and st.active and st.motion ~= nil and not FREE[st.motion] then return end
    end
    local p = E.call("player.get")
    if type(p) ~= "table" or not p.weapon then return end
    local d = W.defn(p.weapon.item_no or p.weapon.id)
    local inst
    for _, i in ipairs(d and d.instances or {}) do
      if i.character == p.character and i.slot == p.weapon.slot then inst = i end
    end
    if not inst then return end
    local key = inst.character .. ":" .. inst.slot
    local real = W.best_elem_name(inst) or W.best_elem_name(p.weapon)
    if real then cur[key] = real end
    if not cur[key] then
      local best, bv = 6, 0
      for i, v in ipairs(inst.elements or {}) do if v > bv then best, bv = i, v end end
      cur[key] = KEYS[best]
    end
    local e
    for i, n in ipairs(KEYS) do if n == cur[key] then e = i - 1 end end
    local amt = {}
    for i = 0, 4 do amt[i] = inst.elements and inst.elements[i + 1] or 0 end
    local n = W.next_element(e, dir, amt, p.character == "ruby")
    if not n then return end
    if not E.call("weapons.element_set", {element = KEYS[n + 1]}) then return end
    cur[key] = KEYS[n + 1]
    local pop = E.data.popups.element_changed
    E.popup(pop.text:gsub("{%%element%%}", NAMES[n]), pop.ms)
    lock_until = E.frame + E.ms(1100)   -- Dayuppy.cs Thread.Sleep(1100)
  end
  E.on("game.tick", function()
    if E.scene == "title" or E.scene == "town" then return end            -- no element swap there: no two consume calls per tick
    local u = E.call("input.consume", {id = "elem_up"})
    local d = E.call("input.consume", {id = "elem_down"})
    if u and u.pressed then try("up") elseif d and d.pressed then try("down") end
  end)
  W.on_state_loaded(function() cur = {} end)
end)
