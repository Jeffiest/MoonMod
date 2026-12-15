-- Town clock (TQ-24). Enhanced: TownCharacter.cs:1371-1385 CheckClockAdvancement, called once a few frames into an area
-- (TownCharacter.cs:595-615): in areas 23 (Yellow Drops), 40 and 38 (Dark Heaven) the clock is switched on
-- (0x203A3920 = 0) and given the current time (0x21CD4310 -> 0x202A28F4). Engine E17 world.clock_areas_set runs the
-- town clock in those areas for as long as the mod is loaded, with the PNACH's fixed lighting and full-volume music there. (Area 40 is in the C#: PLAN_REVIEW row 7.)
-- These numbers are MapNos (world.get().map_no), not world.get().area_id, which is the last dungeon (review finding 20).
-- The shop day check of TQ-24 is in shops_stock.lua.

E.feature("town_clock", {"world.clock_areas_set"}, function(E)
  local AREAS = {23, 38, 40}
  -- RS-78 (PNACH 0x17DF08, 0x17B898, 0x171518): with the flag set the lighting and sky there read a constant instead of the clock
  -- and the BGM plays at full volume all day: fixed_lighting (light_time left out: the PNACH's float is about 0) and full_bgm.
  local ok, err = E.call("world.clock_areas_set", {areas = AREAS, fixed_lighting = true, full_bgm = true})
  if not ok then
    -- an engine from before the fixed-lighting / full-BGM fields refuses the unknown ones: the clock alone still runs
    ok, err = E.call("world.clock_areas_set", {areas = AREAS})
    if not ok then E.log("warn", "town_clock: clock areas not set: " .. tostring(err and err.message)) end
  end
end)
