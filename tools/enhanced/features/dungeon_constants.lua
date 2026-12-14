-- RS-30 Fog Gate shorter, RS-31 Ungaga's item throw faster, RS-81 mystery-circle Funds 1.5x, RS-85 town music / fish bite.
-- Op: game.constants_set (E6/E14). Several modules may want constants, so E.set_constants(tbl) merges into one table and
-- sends the whole table (a module that sets constants itself would replace this one's: use E.set_constants).
--   fog_gate_frames = 50, fog_gate_step = 30   Enhanced: Dungeon.cs:723-761 FixUngagaDoors (floats 150 -> 50, bytes 30), dungeons 3, 4, 5
--   ungaga_throw_rate = 44                      Enhanced: Dungeon.cs:776-822 CheckUngagaSwap and PNACH 251-252 (cfg text "22" -> "44")
--   trap_money_multiplier = 0.5                 RS-81: PNACH 272-273, the money circle's gain = money*0.5 + 10 (retail 1.2; "Funds Increased"
--                                               2.2x -> 1.5x is the same number: total = 1 + coefficient). ONE path: the engine reads
--                                               trap_money_multiplier before funds_circle_multiplier, so the mod no longer sends the latter.
--   town_bgm_start_hour = 9.0, fishing_bite_radius = 2.0   RS-85 (retail 11 / 1.0). The same stores as world.town_bgm_silent_end_set and
--                                               fishing.bite_distance_set; game.constants_set exists on every engine that has either.
-- The engine binds neither fog_gate_* nor ungaga_throw_rate (the values live in loaded event / animation data, not in code): it skips
-- them and lists them in `ignored`; RS-30 and RS-31 do nothing until it does (plan/GAPS.md). They are still sent so a later engine
-- that binds them needs no change here, and the skip is logged once. Xiao's first-person height (RS-84) goes with the ally rules.
E.constants = E.constants or {}
function E.set_constants(tbl)
  for k, v in pairs(tbl) do E.constants[k] = v end
  local r, err = E.call("game.constants_set", E.constants)
  if r == nil then
    E.log("warn", "game.constants_set refused: " .. tostring(err and err.message))
  elseif type(r.ignored) == "table" and #r.ignored > 0 and not E.constants_ignored_logged then
    -- keys the engine does not bind (fog_gate_frames, fog_gate_step, ungaga_throw_rate): RS-30 / RS-31 do nothing
    E.constants_ignored_logged = true
    E.log("info", "game.constants_set ignored: " .. table.concat(r.ignored, ", ") .. " (the engine does not bind them: Fog Gate and Ungaga's throw stay retail)")
  end
  return r, err
end

E.feature("game_constants", {"game.constants_set"}, function()
  local function apply()
    E.set_constants({fog_gate_frames = 50, fog_gate_step = 30, ungaga_throw_rate = 44,
                    trap_money_multiplier = 0.5, town_bgm_start_hour = 9.0, fishing_bite_radius = 2.0})
  end
  apply()
  E.on("game.scene.entered", function(ev) if ev.scene_id == "dungeon" then apply() end end)   -- FixUngagaDoors runs per floor
end)
