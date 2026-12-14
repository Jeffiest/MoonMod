-- RS-30 Fog Gate shorter, RS-31 Ungaga's item throw faster, RS-81 mystery-circle Funds 1.5x.
-- Op: game.constants_set (E6/E14). Several modules may want constants, so E.set_constants(tbl) merges into one table and
-- sends the whole table (a module that sets constants itself would replace this one's: use E.set_constants).
--   fog_gate_frames = 50, fog_gate_step = 30   Enhanced: Dungeon.cs:723-761 FixUngagaDoors (floats 150 -> 50, bytes 30), dungeons 3, 4, 5
--   ungaga_throw_rate = 44                      Enhanced: Dungeon.cs:776-822 CheckUngagaSwap and PNACH 251-252 (cfg text "22" -> "44")
--   funds_circle_multiplier = 1.5               Enhanced: PNACH 272-273 (2.2 -> 1.5)
E.constants = E.constants or {}
function E.set_constants(tbl)
  for k, v in pairs(tbl) do E.constants[k] = v end
  return E.call("game.constants_set", E.constants)
end

E.feature("game_constants", {"game.constants_set"}, function()
  local function apply()
    E.set_constants({fog_gate_frames = 50, fog_gate_step = 30, ungaga_throw_rate = 44, funds_circle_multiplier = 1.5})
  end
  apply()
  E.on("game.scene.entered", function(ev) if ev.scene_id == "dungeon" then apply() end end)   -- FixUngagaDoors runs per floor
end)
