-- RS-06..10 options from mod.json settings.
require("test_dungeon_support")
local S = package.loaded.enh_dev_support
return function(T)
  local check, eq = T.check, T.eq
  local VOICES = {68, 69, 70, 71, 83, 84, 98, 99, 113, 115, 128, 129, 130, 156}

  do -- mod.json declares the five settings, all off
    local g = S.new_game(T, {})
    for _, id in ipairs({"fov", "no_beep", "no_battle_music", "no_attack_voices", "mute_music"}) do
      local found
      for _, s in ipairs(g.fake.manifest.settings) do if s.id == id then found = s end end
      check(found and found.default == false and found.type == "boolean", id .. " is a boolean setting, default off")
    end
    eq(g.st.fov, nil, "nothing applied with every option off")
    eq(g.st.mute, nil, "no mute set")
    eq(#g.fake:error_logs(), 0, "no errors")
  end

  do -- FOV 0.875, and back
    local g = S.new_game(T, {settings = {fov = true}})
    eq(g.st.fov, 0.875, "fov on at load: scale 0.875 (PNACH 0x12DF78)")
    g.fake.settings.fov = false
    g:emit("settings.changed", {})
    eq(g.st.fov, nil, "turned off: scale cleared")
    g.fake.settings.fov = true
    g:emit("settings.changed", {})
    eq(g.st.fov, 0.875, "and on again")
  end

  do -- beep, voices, battle music
    local g = S.new_game(T, {settings = {no_beep = true}})
    T.deep_eq(g.st.mute, {groups = {"low_weapon_hp_beep"}}, "beep: the low weapon HP group")
    g.fake.settings.no_attack_voices = true
    g:emit("settings.changed", {})
    T.deep_eq(g.st.mute, {ids = VOICES, groups = {"low_weapon_hp_beep"}}, "voices: the 14 sound-effect ids (ModWindow.cs:30-31) in the same set")
    eq(#g.st.mute.ids, 14, "fourteen ids")
    g.fake.settings.no_beep = false
    g.fake.settings.no_battle_music = true
    g:emit("settings.changed", {})
    T.deep_eq(g.st.mute, {ids = VOICES, groups = {"battle_bgm"}}, "battle music group")
    g.fake.settings.no_attack_voices = false; g.fake.settings.no_battle_music = false
    g:emit("settings.changed", {})
    eq(g.st.mute, nil, "all off: the mute set is cleared")
  end

  do -- the merged engine: battle music is a rule (crossfade last_floor_only), not a mute group
    local g = S.new_game(T, {settings = {no_battle_music = true, no_beep = true}, battle_bgm_rule = true})
    T.deep_eq(g.st.bgm_rule, {crossfade = "last_floor_only"}, "no_battle_music: dungeons.battle_bgm_rule_set{crossfade = last_floor_only}")
    T.deep_eq(g.st.mute, {groups = {"low_weapon_hp_beep"}}, "...the beep group stays in the mute set, without battle_bgm")
    g.fake.settings.no_battle_music = false
    g:emit("settings.changed", {})
    T.deep_eq(g.st.bgm_rule, {crossfade = "default"}, "turned off: the rule goes back to default")
    eq(#g.fake:error_logs(), 0, "no errors")
  end

  do -- mute music forces battle music off and stops the music at each area change
    local g = S.new_game(T, {settings = {mute_music = true}})
    T.deep_eq(g.st.mute, {groups = {"battle_bgm"}}, "mute forces no_battle_music (ModWindow.cs:352)")
    eq(g.st.bgm_stops, nil, "the current track is not stopped: mute only affects the next area (ModWindow.cs: 'only updates after changing area')")
    g.fake:enter_dungeon(0, 1)
    check((g.st.bgm_stops or 0) >= 1, "stopped on the next scene")
    local n = g.st.bgm_stops
    g:emit("game.world.location_changed", {})
    eq(g.st.bgm_stops, n + 1, "...and on a location change")
    g.fake.settings.mute_music = false
    g:emit("settings.changed", {})
    eq(g.st.mute, nil, "unmuted: battle music comes back (the setting is not 'sticky')")
    g.fake:enter_town()
    eq(g.st.bgm_stops, n + 1, "no more stops once unmuted")
  end

  do -- an engine without the ops: nothing fails
    local g = S.new_game(T, {settings = {fov = true, no_beep = true, mute_music = true},
                             unsupported = {"render.fov_scale_set", "audio.se_mute_set", "audio.bgm_stop"}})
    eq(#g.fake:error_logs(), 0, "no errors")
    eq(g.st.fov, nil, "fov not applied"); eq(g.st.mute, nil, "mute not applied")
    g:emit("settings.changed", {})
    eq(#g.fake:error_logs(), 0, "still no errors on a change")
  end
end
