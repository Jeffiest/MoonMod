-- RS-06..RS-10 Options, read from mod.json settings and re-applied when they change (settings.changed).
--   fov              RS-06  Enhanced: PNACH 310-313 (projection 1.0 -> 0.875)           render.fov_scale_set / _clear (E1)
--   no_beep          RS-07  Enhanced: PNACH 300-303 (low weapon HP beep)                audio.se_mute_set group (E2)
--   no_battle_music  RS-08  Enhanced: PNACH 305-308 (battle BGM switch off)             dungeons.battle_bgm_rule_set{crossfade = "last_floor_only"}
--                                                                                       (the proximity crossfade and floor ambience off on every floor but the
--                                                                                       last; music already playing keeps playing). An engine without it:
--                                                                                       audio.se_mute_set group "battle_bgm" (E2, an approximation)
--   no_attack_voices RS-09  Enhanced: ModWindow.cs:30-31, 359-374 (14 SE ids)           audio.se_mute_set ids (E2)
--   mute_music       RS-10  Enhanced: ModWindow.cs:348-357, 539-557 (also forces no_battle_music)  audio.bgm_stop
-- Contract used for E2 (ENGINE_OPS.md E2): se_mute_set{ids = {...}, groups = {...}} replaces this mod's whole mute set (either key
-- optional); se_mute_clear{} removes it. Groups: "low_weapon_hp_beep", "attack_voices", "battle_bgm". The beep stays a group, the
-- voices the 14 ids (both exist in every engine that has E2).
-- "Mute all music" only takes effect from the next area, as in Enhanced ("only updates after changing area": it zeroes the format string
-- the next area's music is loaded with, it never stops the current track): audio.bgm_stop runs on each scene / location change, not
-- when the option is switched.
local VOICES = {68, 69, 70, 71, 83, 84, 98, 99, 113, 115, 128, 129, 130, 156}     -- ModWindow.cs:30-31 original values
E.attack_voice_ids = VOICES

E.feature("options", function()
  local function opt(id) return E.setting(id, false) and true or false end

  local function apply()
    local fov = opt("fov")
    if E.has("render.fov_scale_set") then
      if fov then E.call("render.fov_scale_set", {scale = 0.875}) else E.call("render.fov_scale_clear") end
    end
    local no_battle = opt("no_battle_music") or opt("mute_music")      -- mute forces battle music off
    local rule = E.has("dungeons.battle_bgm_rule_set")
    if rule then
      E.call("dungeons.battle_bgm_rule_set", {crossfade = no_battle and "last_floor_only" or "default"})
    end
    if E.has("audio.se_mute_set") then
      local groups = {}
      if opt("no_beep") then groups[#groups + 1] = "low_weapon_hp_beep" end
      if no_battle and not rule then groups[#groups + 1] = "battle_bgm" end
      local ids = opt("no_attack_voices") and VOICES or nil
      if #groups == 0 and not ids then
        E.call("audio.se_mute_clear", {})
      else
        local a = {}
        if ids then a.ids = ids end
        if #groups > 0 then a.groups = groups end
        E.call("audio.se_mute_set", a)
      end
    end
  end

  apply()
  E.on("settings.changed", function() apply() end)
  E.on("game.scene.entered", function() if opt("mute_music") and E.has("audio.bgm_stop") then E.call("audio.bgm_stop") end end)
  E.on("game.world.location_changed", function() if opt("mute_music") and E.has("audio.bgm_stop") then E.call("audio.bgm_stop") end end)
end)
