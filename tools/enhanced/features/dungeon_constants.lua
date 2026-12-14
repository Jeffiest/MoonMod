-- RS-30 Fog Gate shorter, RS-31 Ungaga's item throw faster, RS-81 mystery-circle Funds 1.5x.
-- Op: game.constants_set (E6/E14). Several modules may want constants, so E.set_constants(tbl) merges into one table and
-- sends the whole table (a module that sets constants itself would replace this one's: use E.set_constants).
--   fog_gate_frames = 50, fog_gate_step = 30   Enhanced: Dungeon.cs:723-761 FixUngagaDoors (floats 150 -> 50, bytes 30), dungeons 3, 4, 5
--   ungaga_throw_rate = 44                      Enhanced: Dungeon.cs:776-822 CheckUngagaSwap and PNACH 251-252 (cfg text "22" -> "44")
--   funds_circle_multiplier = 1.5               Enhanced: PNACH 272-273 (2.2 -> 1.5)
--   trap_money_multiplier = 0.5                 RS-81: the trap circle's Run_TrapCircle 1.2f -> 0.5f (gain = money*0.5 + 10)
--   town_bgm_start_hour = 9.0, fishing_bite_radius = 2.0   RS-85 (TQ-24/RS-78 town clock, fishing bite distance)
E.constants = E.constants or {}
function E.set_constants(tbl)
  for k, v in pairs(tbl) do E.constants[k] = v end
  local r, err = E.call("game.constants_set", E.constants)
  if r == nil then
    E.log("warn", "game.constants_set refused: " .. tostring(err and err.message))
  elseif type(r.ignored) == "table" and #r.ignored > 0 and not E.constants_ignored_logged then
    -- keys the engine does not bind (fog_gate_frames, fog_gate_step, ungaga_throw_rate in the items branch): RS-30 / RS-31 do nothing
    E.constants_ignored_logged = true
    E.log("info", "game.constants_set ignored: " .. table.concat(r.ignored, ", "))
  end
  return r, err
end

E.feature("game_constants", {"game.constants_set"}, function()
  local function apply()
    E.set_constants({fog_gate_frames = 50, fog_gate_step = 30, ungaga_throw_rate = 44, funds_circle_multiplier = 1.5,
                    trap_money_multiplier = 0.5, town_bgm_start_hour = 9.0, fishing_bite_radius = 2.0})
  end
  apply()
  E.on("game.scene.entered", function(ev) if ev.scene_id == "dungeon" then apply() end end)   -- FixUngagaDoors runs per floor
end)
