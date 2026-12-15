-- RS-37 monster-kill quests, RS-38 Samba's challenge, RS-39 Mayor's challenge.
require("test_dungeon_support")
local S = package.loaded.enh_dev_support
return function(T)
  local check, eq = T.check, T.eq

  local function game(dungeon, floor, setup)
    local g = S.new_game(T, {context = "town", supports = {"ui.message_box"}, unsupported = {"dungeons.chests_set", "dungeons.clown_rewards_set"}})
    if setup then setup(g) end
    g.fake:enter_dungeon(dungeon, floor)
    return g
  end
  local function build(g, d, f) g:emit("game.dungeon.generated", {dungeon_id = d, floor_id = f, back_floor = false}); g:tick(1) end
  local function box_texts(g) local t = {}; for _, b in ipairs(g.fake:boxes()) do t[#t + 1] = b.text end; return t end
  local function has_box(g, start)
    for _, b in ipairs(g.fake:boxes()) do if b.text:find(start, 1, true) == 1 then return true end end
    return false
  end

  do -- RS-37: counting kills
    local g = game(0, 2, function(g) local E = g.E
      E.set_flag("mq_macho_progress", 1); E.set_flag("mq_macho_enemy", 1); E.set_flag("mq_macho_left", 2); E.set_flag("mq_macho_dungeon", 0) end)
    local a, b, c = g.fake:spawn_monster({native_model_id = 1}), g.fake:spawn_monster({native_model_id = 6}), g.fake:spawn_monster({native_model_id = 1})
    build(g, 0, 2)
    g.fake:kill_monster(b)
    eq(g.E.flag("mq_macho_left"), 2, "another enemy does not count")
    g.fake:kill_monster(a)
    eq(g.E.flag("mq_macho_left"), 1, "the quest's enemy counts down")
    eq(g.E.flag("mq_macho_progress"), 1, "quest still on")
    g.fake:kill_monster(c)
    eq(g.E.flag("mq_macho_left"), 0, "0 left")
    eq(g.E.flag("mq_macho_progress"), 2, "progress 2: done (Dungeon.cs:497-503)")
    check(has_box(g, "You completed Macho's quest!\nWell done!"), "popup text")
    local d = g.fake:spawn_monster({native_model_id = 1}); g.fake:kill_monster(d)
    eq(g.E.flag("mq_macho_left"), 0, "no counting after completion")
  end

  do -- the four quests, their popups
    local want = {macho = "You completed Macho's quest!", gob = "You completed Gob's quest!", jake = "You completed Jake's quest!",
                  bonka = "You completed Chief Bonka's quest!"}
    for npc, text in pairs(want) do
      local g = game(1, 2, function(g) g.E.set_flag("mq_" .. npc .. "_progress", 1); g.E.set_flag("mq_" .. npc .. "_enemy", 8); g.E.set_flag("mq_" .. npc .. "_left", 1) end)
      local m = g.fake:spawn_monster({native_model_id = 8})
      build(g, 1, 2)
      g.fake:kill_monster(m)
      check(has_box(g, text), npc .. ": " .. text)
      eq(g.E.flag("mq_" .. npc .. "_progress"), 2, npc .. " done")
    end
  end

  do -- a quest taken during the floor counts from the next floor; Demon Shaft never counts
    local g = game(0, 2)
    local m = g.fake:spawn_monster({native_model_id = 1}); local n = g.fake:spawn_monster({native_model_id = 1})
    build(g, 0, 2)
    g.E.set_flag("mq_gob_progress", 1); g.E.set_flag("mq_gob_enemy", 1); g.E.set_flag("mq_gob_left", 3)
    g.fake:kill_monster(m)
    eq(g.E.flag("mq_gob_left"), 3, "active quests are read when the floor starts (SideQuestManager.cs:842)")
    build(g, 0, 4)
    g.fake:kill_monster(n)
    eq(g.E.flag("mq_gob_left"), 2, "next floor: it counts")
    local ds = game(6, 2, function(g) g.E.set_flag("mq_gob_progress", 1); g.E.set_flag("mq_gob_enemy", 1); g.E.set_flag("mq_gob_left", 3) end)
    local x = ds.fake:spawn_monster({native_model_id = 1}); build(ds, 6, 2); ds.fake:kill_monster(x)
    eq(ds.E.flag("mq_gob_left"), 3, "Demon Shaft: no counting (Dungeon.cs:693)")
  end

  do -- RS-37: two quests with the same enemy both count
    local g = game(0, 2, function(g)
      for _, n in ipairs({"macho", "jake"}) do g.E.set_flag("mq_" .. n .. "_progress", 1); g.E.set_flag("mq_" .. n .. "_enemy", 6); g.E.set_flag("mq_" .. n .. "_left", 5) end end)
    local m = g.fake:spawn_monster({native_model_id = 6}); build(g, 0, 2); g.fake:kill_monster(m)
    eq(g.E.flag("mq_macho_left"), 4, "macho counts"); eq(g.E.flag("mq_jake_left"), 4, "jake counts")
  end

  local function samba_game()
    local g = game(4, 6, function(g) g.E.set_flag("samba_progress", 1) end)
    g.st.weapon = {id = "chronicle:weapon:257", item_no = 257, slot = 0, durability = 10, durability_max = 10}
    return g
  end

  do -- RS-38 Samba: start, fountain off, kills, done
    local g = samba_game()
    local a, b = g.fake:spawn_monster({native_model_id = 1}), g.fake:spawn_monster({native_model_id = 1})
    build(g, 4, 6)
    g:tick(8)
    check(has_box(g, "Samba's quest started!\nClear all enemies using only Dagger!\nUsing a throwable also\ncancels the mission."), "start popup")
    eq(g.fake:boxes()[1].ms, 8000, "8000 ms")
    eq(g.st.fountain, false, "fountain healing off (RS-76)")
    T.deep_eq(g.st.fountain_args, {enabled = false, thirst = false}, "...and the water too: thirst = false (healingSpeed pinned, PNACH RS-76)")
    g.fake:kill_monster(a); g:tick(8)
    eq(g.E.flag("samba_done"), nil, "one enemy left: not done")
    g.fake:kill_monster(b); g:tick(8)
    check(has_box(g, "Samba's quest completed!\nWell done!"), "completed popup")
    eq(g.E.flag("samba_done"), 1, "samba_done = 1 (0x21CE4462)")
    local n = #g.fake:boxes(); g:tick(30)
    eq(#g.fake:boxes(), n, "completed once")
    g:emit("game.dungeon.generated", {dungeon_id = 4, floor_id = 7, back_floor = false})
    eq(g.st.fountain, true, "a new floor gives the fountain back")
  end

  do -- Samba: wrong weapon, not on the floor, flag off, throw cancels, dagger swap cancels
    local g = samba_game()
    g.st.weapon.item_no = 300
    g.fake:spawn_monster({native_model_id = 1})
    build(g, 4, 6); g:tick(8)
    check(has_box(g, "Samba's quest did not start.\nRe-enter with Dagger equipped."), "no dagger: did not start")
    check(g.st.fountain ~= false, "fountain untouched")
    local g2 = samba_game()
    g2.fake:spawn_monster({native_model_id = 1})
    build(g2, 4, 5); g2:tick(8)
    eq(#g2.fake:boxes(), 0, "another floor: nothing")
    local g3 = game(4, 6)
    g3.st.weapon = {item_no = 257, slot = 0, durability = 1, durability_max = 1}
    build(g3, 4, 6); g3:tick(8)
    eq(#g3.fake:boxes(), 0, "quest flag off: nothing")
    local g4 = samba_game()
    g4.fake:spawn_monster({native_model_id = 1})
    build(g4, 4, 6); g4:tick(8)
    g4.st.motion = 26; g4:tick(8)
    g4:tick(40)
    check(has_box(g4, "Samba's quest has been cancelled.\nRe-enter in order to activate it."), "throw cancels")
    local c = 0; for _, t in ipairs(box_texts(g4)) do if t:find("cancelled", 1, true) then c = c + 1 end end
    eq(c, 1, "cancel message once")
    local g5 = samba_game()
    local m = g5.fake:spawn_monster({native_model_id = 1})
    build(g5, 4, 6); g5:tick(8)
    g5.st.weapon.item_no = 300; g5:tick(8); g5:tick(40)
    check(has_box(g5, "Samba's quest has been cancelled."), "changing weapon away from the dagger cancels")
    g5.fake:kill_monster(m); g5:tick(8)
    eq(g5.E.flag("samba_done"), nil, "a cancelled quest is not completed")
  end

  do -- Samba: only slots 0..7 matter
    local g = samba_game()
    local list = {}
    for i = 1, 9 do list[i] = g.fake:spawn_monster({native_model_id = 1}) end
    build(g, 4, 6); g:tick(8)
    for i = 1, 8 do g.fake:kill_monster(list[i]) end
    g:tick(8)
    eq(g.E.flag("samba_done"), 1, "slot 8 alive: still complete (Dungeon.cs:962-973 counts slots 0-7)")
  end

  local function mayor_game(ally)
    local g = game(6, 10, function(g) g.E.set_flag("mayor_sub", 1); g.E.set_flag("mayor_floor", 11); g.E.set_flag("mayor_ally", ally or 2) end)
    g.fake.s.active = "goro"
    return g
  end

  do -- RS-39 Mayor
    local g = mayor_game()
    local m = g.fake:spawn_monster({native_model_id = 311})
    build(g, 6, 10); g:tick(8)
    check(has_box(g, "Mayor's quest started!\nClear all enemies.\nCannot change character.\nThrowables are not allowed."), "start popup")
    eq(g.fake:boxes()[1].ms, 5000, "5000 ms")
    eq(g.st.fountain, false, "fountain off")
    g.fake:kill_monster(m); g:tick(8)
    check(has_box(g, "Mayor's quest completed!\nWell done!"), "completed")
    eq(g.E.flag("mayor_sub"), 2, "mayor_sub = 2 (0x21CE4468)")
  end

  do -- Mayor: floor is mayor_floor - 1, wrong ally, throw
    local g = mayor_game()
    g.fake:spawn_monster({native_model_id = 311})
    build(g, 6, 11); g:tick(8)
    eq(#g.fake:boxes(), 0, "mayor_floor - 1 only")
    local g2 = mayor_game(0)
    g2.fake:spawn_monster({native_model_id = 311})
    build(g2, 6, 10); g2:tick(8)
    check(has_box(g2, "Mayor's quest did not start.\nRe-enter with correct ally."), "wrong ally")
    local g3 = mayor_game()
    g3.fake:spawn_monster({native_model_id = 311})
    build(g3, 6, 10); g3:tick(8)
    g3.st.motion = 27; g3:tick(8); g3:tick(40)
    check(has_box(g3, "Mayor's quest has been cancelled.\nRe-enter in order to re-attempt it."), "throw cancels")
    eq(g3.E.flag("mayor_sub"), 1, "still on offer")
    local g4 = game(5, 10, function(g) g.E.set_flag("mayor_sub", 1); g.E.set_flag("mayor_floor", 11); g.E.set_flag("mayor_ally", 2) end)
    build(g4, 5, 10); g4:tick(8)
    eq(#g4.fake:boxes(), 0, "other dungeon: nothing")
  end

  do -- missing ops: challenges off, kills still counted
    local g = S.new_game(T, {unsupported = {"player.state"}})
    eq(#g.fake:logs_matching("challenges is off"), 1, "challenges off without player.state")
    eq(#g.fake:logs_matching("monster_quests is off"), 0, "monster quests have no needs")
  end
end
