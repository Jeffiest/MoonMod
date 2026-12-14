-- Tests of tools/enhanced/src/core.lua: timers, E.has / E.call, the feature registry, per-slot state, popups.
-- Loads core.lua alone (core_only), so no feature interferes.
return function(T)
  local check, eq = T.check, T.eq

  -- E.ms ---------------------------------------------------------------------------------------------------------------
  do
    local g = T.new_game({core_only = true})
    local E = g.E
    eq(E.ms(1000), 60, "E.ms: a second is 60 ticks")
    eq(E.ms(500), 30, "E.ms: half a second is 30 ticks")
    eq(E.ms(1), 1, "E.ms never goes below one tick")
  end

  -- Timers -------------------------------------------------------------------------------------------------------------
  do
    local g = T.new_game({core_only = true})
    local E = g.E
    local fired = {}
    E.after(3, function() fired[#fired + 1] = "after3@" .. E.frame end)
    E.every(5, function() fired[#fired + 1] = "every5@" .. E.frame end)
    g:tick(2)
    eq(#fired, 0, "no timer fires before it is due")
    g:tick(1)
    eq(fired[1], "after3@3", "E.after fires on its frame")
    g:tick(20)
    local after_count, every = 0, {}
    for _, f in ipairs(fired) do
      if f:find("^after3") then after_count = after_count + 1 else every[#every + 1] = f end
    end
    eq(after_count, 1, "E.after fires once")
    T.deep_eq(every, {"every5@5", "every5@10", "every5@15", "every5@20"}, "E.every repeats every 5 frames")
  end

  do -- E.every can be cancelled, E.after chains, game.tick's frame number drives the clock
    local g = T.new_game({core_only = true})
    local E = g.E
    local n = 0
    local t = E.every(2, function() n = n + 1 end)
    g:tick(6)
    eq(n, 3, "an every-2 timer ran three times in six frames")
    E.cancel(t)
    g:tick(10)
    T.known(n == 3, "a cancelled E.every timer does not run again (core.lua runs it once more: E.cancel must stop t.fn, not only the repeat)")

    local order = {}
    E.after(1, function() order[#order + 1] = "a"; E.after(2, function() order[#order + 1] = "b" end) end)
    g:tick(1)
    T.deep_eq(order, {"a"}, "a chained E.after waits its own delay")
    g:tick(1)
    T.deep_eq(order, {"a"}, "...one frame is not enough")
    g:tick(1)
    T.deep_eq(order, {"a", "b"}, "...two frames are")
  end

  do
    local g = T.new_game({core_only = true})
    local E = g.E
    local hit, early = false, false
    E.after(10, function() early = true end)
    g:emit("game.tick", {frame = 100})
    eq(E.frame, 100, "E.frame follows the frame number game.tick carries")
    check(not early, "a timer made before the first tick counts its delay from that tick (mid-session enable: not due at once)")
    E.after(10, function() hit = true end)
    g:emit("game.tick", {frame = 200})
    check(hit, "a timer made after the first tick fires when the clock jumps past it")
    check(early, "...and so does the earlier one")
    g:emit("game.tick", {})
    eq(E.frame, 201, "a game.tick with no frame counts on by one")
  end

  do -- one timer failing does not stop the others, and is logged
    local g = T.new_game({core_only = true})
    local E = g.E
    local ran = false
    E.after(1, function() error("boom") end)
    E.after(1, function() ran = true end)
    g:tick(1)
    check(ran, "a timer after a failing timer still runs")
    check(#g.fake:logs_matching("timer: .*boom") == 1, "the failing timer is logged as an error once")
    eq(g.fake:error_logs()[1].level, "error", "logged at error level")
    check(g.fake:error_logs()[1].message:find("^%[enhanced%]") ~= nil, "log lines carry the [enhanced] prefix")
    g:tick(5)
    eq(#g.fake:error_logs(), 1, "a one-shot timer is dropped after it fails (no repeat)")
  end

  do -- E.after returns the timer so a caller can cancel it
    local g = T.new_game({core_only = true})
    local E = g.E
    local t = E.after(5, function() end)
    T.known(t ~= nil, "E.after returns its timer (so one-shot timers can be cancelled; core.lua returns nothing)")
  end

  -- Event handlers -----------------------------------------------------------------------------------------------------
  do
    local g = T.new_game({core_only = true})
    local E = g.E
    local seen = {}
    E.on("game.scene.entered", function(ev) seen[#seen + 1] = "one:" .. ev.scene_id end)
    E.on("game.scene.entered", function() error("bad handler") end)
    E.on("game.scene.entered", function(ev) seen[#seen + 1] = "three:" .. ev.scene_id end)
    g.fake:enter_dungeon(1, 2)
    T.deep_eq(seen, {"one:dungeon", "three:dungeon"}, "every handler of an event runs, in order, past one that errors")
    check(#g.fake:logs_matching("game.scene.entered: .*bad handler") == 1, "a failing handler is logged with its event name")
    eq(#g.fake.s.callbacks["game.scene.entered"], 1, "E.on subscribes to the engine once per event name")
    local got
    E.on("custom.event", function(ev) got = ev end)
    g:emit("custom.event", nil)
    T.deep_eq(got, {}, "a nil payload reaches handlers as an empty table")
  end

  -- E.has / E.call -----------------------------------------------------------------------------------------------------
  do
    local g = T.new_game({core_only = true, supports = {"ui.message_box"}})
    local E = g.E
    check(E.has("economy.get"), "E.has: an op the fake implements is supported")
    check(not E.has("georama.river_set"), "E.has: an op the engine does not bind is not")
    check(E.has("ui.message_box"), "E.has: an op listed in opts.supports is supported")
    check(not E.has("ui.message_box.nope"), "E.has: an unknown path is not")

    local a, err = E.call("georama.river_set", {})
    check(a == nil and err.code == "unsupported", "E.call of a missing op returns nil, {code = 'unsupported'}")
    a, err = E.call("economy.add", {amount = 5})
    eq(a and a.amount, 1005, "E.call passes arguments and returns the op's result")
    a, err = E.call("economy.add", {amount = 0})
    check(a == nil and err.code == "invalid_argument", "E.call returns the op's own refusal")
    a, err = E.call("economy.add", {amount = 1, bogus = true})
    check(a == nil and err.code == "invalid_argument", "the fake (like the engine) refuses an unknown field")
    a, err = E.call("save.set", "k", {1, 2})
    check(a == true, "E.call passes several positional arguments (save.set(key, value))")

    g.fake:define_op("test.explode", function() error("kaput") end)
    a, err = E.call("test.explode")
    check(a == nil and err.code == "failed" and err.message:find("kaput"), "an op that raises becomes nil, {code = 'failed'}")
    a, err = E.call("economy")
    check(a == nil and err.code == "unsupported", "a path that names a domain, not an op, is unsupported")
  end

  do -- E.has caches per path
    local g = T.new_game({core_only = true})
    local E = g.E
    check(not E.has("late.op"), "late.op is not there yet")
    g.fake:define_op("late.op", function() return true end)
    check(not E.has("late.op"), "E.has remembers its first answer for a path")
  end

  do -- the fake itself: opts.unsupported / fail_ops
    local g = T.new_game({core_only = true, unsupported = {"economy.get"}, fail_ops = {["economy.add"] = true}})
    local E = g.E
    check(not E.has("economy.get"), "opts.unsupported turns an op off for supports()")
    local a, err = E.call("economy.get")
    check(a == nil and err.code == "unsupported", "...and for calls")
    a, err = E.call("economy.add", {amount = 1})
    check(a == nil and err.code == "failed", "opts.fail_ops makes an op fail while it stays supported")
  end

  -- Settings, rng, log -------------------------------------------------------------------------------------------------
  do
    local g = T.new_game({core_only = true, settings = {pace = 7, on = false}, allow_undeclared = true})
    local E = g.E
    eq(E.setting("pace", 1), 7, "E.setting reads a setting")
    eq(E.setting("on", true), false, "E.setting keeps a false value (does not fall back)")
    eq(E.setting("missing", "dflt"), "dflt", "E.setting falls back for a setting nobody declared")
    T.raises(function() T.new_game({core_only = true, settings = {not_in_mod_json = 1}}) end, "the fake refuses an override of a setting mod.json does not declare")

    for _ = 1, 200 do
      local v = E.rng.next(5)
      if v < 0 or v > 4 then check(false, "rng.next(5) stays in 0..4: " .. v) end
      local w = E.rng.next(3, 6)
      if w < 3 or w > 5 then check(false, "rng.next(3, 6) stays in 3..5: " .. w) end
    end
    eq(E.rng.next(4, 4), 4, "rng.next(a, a) returns a")
    eq(E.rng.next(9, 2), 9, "rng.next(a, b) with b <= a returns a")
  end

  -- Feature registry ---------------------------------------------------------------------------------------------------
  do
    local g = T.new_game({core_only = true})
    local E = g.E
    local ran = {}
    E.feature("plain", function() ran.plain = true end)
    E.feature("needs_ok", {"economy.get", "party.list"}, function() ran.needs_ok = true end)
    E.feature("needs_missing", {"economy.get", "georama.river_set", "dungeons.nonesuch"}, function() ran.needs_missing = true end)
    E.feature("setup_error", function() error("cannot start") end)
    E.feature("after_error", function() ran.after_error = true end)
    E.start()
    check(ran.plain, "a feature with no needs starts (two-argument E.feature)")
    check(ran.needs_ok, "a feature whose needs are all supported starts")
    check(not ran.needs_missing, "a feature with a missing op in `needs` is skipped")
    local warn = g.fake:logs_matching("needs_missing is off")
    eq(#warn, 1, "the skipped feature is logged once")
    eq(warn[1] and warn[1].level, "warning", "...at warning level (the engine has no 'warn')")
    check(warn[1] and warn[1].message:find("georama.river_set", 1, true) and warn[1].message:find("dungeons.nonesuch", 1, true)
          and not warn[1].message:find("economy.get", 1, true), "the log names exactly the missing ops")
    check(#g.fake:logs_matching("setup_error failed to start: .*cannot start") == 1, "a feature whose setup raises is logged as an error")
    check(ran.after_error, "features after a failing one still start")
    eq(#E.features, 5, "all five features are registered")
  end

  do -- E.start hands the feature the E table
    local g = T.new_game({core_only = true})
    local E = g.E
    local arg1
    E.feature("x", function(e) arg1 = e end)
    E.start()
    check(arg1 == E, "setup(E) receives the core table")
  end

  -- Per-save state: write through when game.save.written is not supported ---------------------------------------------
  local SAVE_EVENTS = {"game.save.written", "game.save.loaded"}
  local function recorder(E)
    local runs = {}
    E.on_state_loaded(function(info) runs[#runs + 1] = info.reason end)
    return runs
  end

  do
    local g = T.new_game({core_only = true})
    local E = g.E
    local fake = g.fake
    check(not E.has("game.save.written"), "without the save events E.has('game.save.written') is false")
    eq(E.save_mode, "write_through", "...and the state is written through")
    eq(E.flag("quest", "none"), "none", "E.flag returns the default for an unset flag")
    E.set_flag("quest", "started")
    T.deep_eq(fake:slot_data("slot:1:7"), {flags = {quest = "started"}, v = 1}, "set_flag writes the slot's state through at once, under slot:<id>:<generation>")
    eq(E.flag("quest"), "started", "E.flag reads it back")
    E.set_flag("done", false)
    eq(E.flag("done", true), false, "a false flag is kept, not replaced by the default")
    local w = fake.s.save_writes
    E.set_flag("done", false)
    eq(fake.s.save_writes, w, "setting a flag to the value it has writes nothing")
    E.set_flag("deep", {n = 1})
    E.state.flags.deep.n = 2
    eq(fake:slot_data("slot:1:7").flags.deep.n, 1, "the committed copy is not aliased to the live state (the engine stores by value)")

    local g2 = T.new_game({core_only = true})
    g2.fake.s.save = fake.s.save
    eq(g2.E.flag("quest"), "started", "a new run of the mod reads the slot's saved flags")

    fake:to_title()
    eq(E.state, nil, "entering the title scene drops the live state")
  end

  do -- E.flag is cheap: the slot key is read on scene / save / session events only
    local g = T.new_game({core_only = true})
    local E, fake = g.E, g.fake
    E.flag("a"); fake:enter_town()
    local n = fake:call_count("save.slot_id")
    local reads = fake:call_count("save.get")
    for i = 1, 50 do E.flag("a"); E.set_flag("b", i) end
    eq(fake:call_count("save.slot_id"), n, "50 flag reads and writes call save.slot_id 0 times")
    eq(fake:call_count("save.get"), reads, "...and do not read the mod save again")
  end

  do -- fallback: loads go through the title; each slot has its own record
    local g = T.new_game({core_only = true})
    local E, fake = g.E, g.fake
    local runs = recorder(E)
    E.set_flag("a", 1)
    fake:to_title(); fake:load_save(2, 9); fake:enter_town()
    eq(E.flag("a", "unset"), "unset", "slot 2 starts with fresh flags")
    E.set_flag("b", 2)
    check(fake:slot_data("slot:2:9") ~= nil and fake:slot_data("slot:2:9").flags.a == nil, "slot 2's record holds only its own flags")
    eq(fake:slot_data("slot:1:7").flags.b, nil, "slot 1's record is untouched")
    fake:to_title(); fake:load_save(1, 7); fake:enter_town()
    eq(E.flag("a"), 1, "going back to slot 1 restores its flags")
    fake:to_title(); fake:load_save(1, 8); fake:enter_town()
    eq(E.flag("a", "unset"), "unset", "the same slot number with a new generation (deleted and reused) is a different record")
    T.deep_eq(runs, {"enter", "enter", "enter"}, "on_state_loaded ran on the first scene after each title")
    fake:enter_dungeon(1, 0); fake:enter_town()
    eq(#runs, 3, "...and not on ordinary scene changes")
  end

  do -- fallback: load slot 1, save to slot 2: the live progress goes with it
    local g = T.new_game({core_only = true})
    local E, fake = g.E, g.fake
    fake.s.save["slot:2:3"] = {flags = {old = "slot 2's old playthrough"}, v = 1}
    local runs = recorder(E)
    fake:enter_town()
    E.set_flag("progress", 5)
    fake:save(2, 3)                            -- no event without E24: seen at the next scene entry
    eq(E.flag("progress"), 5, "the live flags stay after saving to another slot")
    fake:enter_dungeon(1, 0)
    eq(E.state_key, "slot:2:3", "the next scene sees the new key and moves the state to it")
    eq(E.flag("progress"), 5, "the live progress is kept (not swapped for slot 2's old flags)")
    eq(E.flag("old", "none"), "none", "slot 2's old record is not read")
    eq(fake:slot_data("slot:2:3").flags.progress, 5, "slot 2's record now holds the live state")
    eq(fake:slot_data("slot:1:7").flags.progress, 5, "slot 1 keeps what was written through before")
    E.set_flag("later", 1)
    eq(fake:slot_data("slot:1:7").flags.later, nil, "later flags go to slot 2 only")
    T.deep_eq(runs, {"enter"}, "a save does not run on_state_loaded")
  end

  do -- fallback: a nil slot (first game on an install) is stored nowhere until the first save
    local g = T.new_game({core_only = true})
    local E, fake = g.E, g.fake
    fake:to_title(); fake:load_save(nil); fake:enter_town()
    E.set_flag("x", 1)
    eq(fake:slot_data("slot:none"), nil, "nothing is stored under slot:none")
    eq(fake.s.save_writes, nil, "nothing is written at all")
    fake:save(1, 4); fake:enter_dungeon(1, 0)
    eq(fake:slot_data("slot:1:4") and fake:slot_data("slot:1:4").flags.x, 1, "the first save carries the live flags to the new slot")
  end

  -- Per-save state: commit on save when the save events are supported -------------------------------------------------
  do
    local g = T.new_game({core_only = true, supports = SAVE_EVENTS})
    local E, fake = g.E, g.fake
    check(E.has("game.save.written"), "with the save events E.has says so")
    eq(E.save_mode, "commit_on_save", "...and the state is committed on save")
    E.set_flag("seen_intro", true)
    eq(fake:slot_data("slot:1:7"), nil, "set_flag does not write to the save data before the game saves")
    eq(E.flag("seen_intro"), true, "...but the live state has it")
    fake:save()
    eq(fake:slot_data("slot:1:7").flags.seen_intro, true, "the game's save commits the live state")
    E.set_flag("seen_intro", false); E.set_flag("later", 1)
    fake:load_save(1, 7)                       -- reload the same slot without saving: back to what was saved
    eq(E.flag("seen_intro"), true, "loading a save puts the flags back to the saved values")
    eq(E.flag("later", "unset"), "unset", "...and drops what was not saved")
    fake:to_title(); fake:load_save(2, 3); fake:enter_town()
    eq(E.flag("seen_intro", "unset"), "unset", "loading another slot reads that slot's record")
    E.set_flag("two", true); fake:save()
    check(fake:slot_data("slot:2:3") ~= nil and fake:slot_data("slot:2:3").flags.two == true, "a save in slot 2 commits to slot 2's key")
    eq(fake:slot_data("slot:1:7").flags.two, nil, "...and not to slot 1's")
    eq(fake.s.save_writes, 2, "only the two saves wrote to the save data")
  end

  do -- a save before any flag was used writes nothing
    local g = T.new_game({core_only = true, supports = SAVE_EVENTS})
    g.fake:save()
    eq(g.fake.s.save_writes, nil, "saving with no live state writes nothing")
  end

  do -- E.popup_close: ui.message_box_close when the engine has it, a no-op otherwise
    local closed = 0
    local g = T.new_game({core_only = true, supports = {"ui.message_box_close"}})
    g.fake:engine_ops({"ui.message_box_close"}, {["ui.message_box_close"] = function() closed = closed + 1; return {closed = true} end})
    g.E.popup_close()
    eq(closed, 1, "popup_close calls ui.message_box_close")
    local g2 = T.new_game({core_only = true})
    g2.E.popup_close()
    eq(#g2.fake:error_logs(), 0, "an engine without the op: nothing happens")
  end

  do -- autosave: slot_id "auto" is its own store and never moves the numbered slot
    local g = T.new_game({core_only = true, supports = SAVE_EVENTS})
    local E, fake = g.E, g.fake
    local runs = recorder(E)
    fake.s.save["slot:1:7"] = {flags = {p = 1}, v = 1}
    fake:to_title(); fake:load_save(1, 7); fake:enter_town()
    eq(E.flag("p"), 1, "the numbered slot is loaded")
    E.set_flag("p", 2)
    fake:emit("game.save.written", {slot_id = "auto", slot_generation = nil, autosave = true})
    eq(fake:slot_data("slot:auto") and fake:slot_data("slot:auto").flags.p, 2, "an autosave write stores the live state under slot:auto")
    eq(fake:slot_data("slot:1:7").flags.p, 1, "...and leaves the numbered slot alone")
    eq(E.state_key, "slot:1:7", "...and the current slot key does not change")
    fake:enter_dungeon(1, 0)
    eq(E.state_key, "slot:1:7", "the next scene entry does not carry the state anywhere else")
    eq(fake:slot_data("slot:1:7").flags.p, 1, "...nor commit it to the numbered slot before the game saves")
    E.set_flag("p", 3)
    fake:emit("game.save.loaded", {slot_id = "auto", slot_generation = nil, autosave = true})
    eq(E.flag("p"), 2, "loading the autosave restores the autosaved flags")
    eq(E.state_key, "slot:1:7", "...and later saves still belong to the numbered slot")
    eq(runs[#runs], "load", "on_state_loaded runs for the autosave load")
    fake:save()
    eq(fake:slot_data("slot:1:7").flags.p, 2, "a normal save after an autosave load commits to the numbered slot")
  end

  do -- E24: load slot 1, save to slot 2
    local g = T.new_game({core_only = true, supports = SAVE_EVENTS})
    local E, fake = g.E, g.fake
    fake.s.save["slot:1:7"] = {flags = {p = 1}, v = 1}
    fake.s.save["slot:2:3"] = {flags = {old = true}, v = 1}
    local runs = recorder(E)
    fake:to_title(); fake:load_save(1, 7)
    eq(#runs, 0, "a load at the title waits for the world")
    fake:enter_town()
    T.deep_eq(runs, {"load"}, "...and runs on_state_loaded at the first scene, once")
    E.set_flag("p", 2)
    fake:save(2, 3)
    eq(E.flag("p"), 2, "saving to slot 2 keeps the live progress")
    eq(E.flag("old", "none"), "none", "...and does not read slot 2's old record")
    T.deep_eq(fake:slot_data("slot:2:3"), {flags = {p = 2}, v = 1}, "slot 2 gets the live state")
    eq(fake:slot_data("slot:1:7").flags.p, 1, "slot 1 keeps what it saved")
    eq(#runs, 1, "a save does not run on_state_loaded")
  end

  do -- E24: a new game starts fresh and is stored nowhere until its first save, which carries it
    local g = T.new_game({core_only = true, supports = SAVE_EVENTS})
    local E, fake = g.E, g.fake
    fake.s.save["slot:1:7"] = {flags = {old_game = true}, v = 1}
    local runs = recorder(E)
    fake:to_title()
    eq(E.flag("old_game", false), true, "a read at the title (feature setup) sees the last slot")
    fake:new_game(); fake:enter_town()
    eq(E.flag("old_game", false), false, "a new game (no load event since the title) starts fresh")
    eq(E.state_key, nil, "...belonging to no save")
    T.deep_eq(runs, {"new_game"}, "on_state_loaded ran with reason new_game")
    E.set_flag("n", 1); fake:enter_dungeon(1, 0); fake:enter_town()
    eq(fake:slot_data("slot:1:7").flags.n, nil, "the last-used slot's record is not touched by the new game")
    fake:save(1, 8)
    eq(fake:slot_data("slot:1:8") and fake:slot_data("slot:1:8").flags.n, 1, "the first save stores the new game's flags under its own key")
    eq(fake:slot_data("slot:1:7").flags.old_game, true, "...and the old record stays as it was")
  end

  do -- sandbox / visit sessions: fresh, never stored, dropped at the end
    local g = T.new_game({core_only = true, supports = {"game.session.started", "game.session.ended"}})
    local E, fake = g.E, g.fake
    local runs = recorder(E)
    fake:enter_town(); E.set_flag("main", 1)
    local writes = fake.s.save_writes
    fake:start_session("sandbox")
    eq(E.flag("main", "none"), "none", "a sandbox session starts with fresh flags")
    fake:enter_dungeon(1, 0)
    T.deep_eq(runs, {"enter", "session"}, "on_state_loaded runs for the session at its first scene")
    E.set_flag("s", 1)
    eq(fake.s.save_writes, writes, "nothing is written during the session")
    fake:enter_dungeon(1, 1)
    eq(E.flag("s"), 1, "the session state lasts across its scenes")
    fake:end_session("ended"); fake:to_title(); fake:load_save(1, 7); fake:enter_town()
    eq(E.flag("main"), 1, "after the session the save's flags are back")
    eq(E.flag("s", "none"), "none", "...and the session's are gone")
  end

  do -- mid-session enable: on_state_loaded runs on the first tick
    local g = T.new_game({core_only = true})
    local runs = recorder(g.E)
    g:tick(1)
    T.deep_eq(runs, {"enable"}, "enabled in the town: on_state_loaded runs on the first tick")
    g:tick(5)
    eq(#runs, 1, "...once")
  end

  do -- normal start at the title: nothing runs until the game is entered
    local g = T.new_game({core_only = true, context = "title"})
    local runs = recorder(g.E)
    g:tick(3)
    eq(#runs, 0, "at the title no on_state_loaded run")
    g.fake:load_save(1, 7); g.fake:enter_town()
    T.deep_eq(runs, {"enter"}, "...the first scene runs it")
  end

  do -- raw game.save.loaded in game runs it at once
    local g = T.new_game({core_only = true})
    local runs = recorder(g.E)
    g:emit("game.save.loaded", {})
    T.deep_eq(runs, {"load"}, "game.save.loaded in the world runs on_state_loaded")
  end

  -- Logging, rng, per-tick cache, staggering, permissions -------------------------------------------------------------
  do
    local g = T.new_game({core_only = true})
    local E, fake = g.E, g.fake
    E.log("warn", "w"); E.log("bogus", "b")
    eq(#fake:logs_matching("%] w$"), 1, "E.log('warn') is logged")
    eq(fake:logs_matching("%] w$")[1].level, "warning", "...as warning")
    eq(fake:logs_matching("%] b$")[1].level, "info", "an unknown level is logged as info")
    eq(fake.s.refused_logs, nil, "no log line was refused")
    local r, err = g.moonmod.log("warn", "x")
    check(r == nil and err ~= nil and fake.s.refused_logs == 1, "the fake, like the engine, refuses level 'warn'")
    eq(E.rng.next(0), 0, "rng.next(0) is 0 (C# Random.Next(0)), not an error")
    eq(E.rng.next(1), 0, "rng.next(1) is 0")
  end

  do
    local g = T.new_game({core_only = true})
    local E, fake = g.E, g.fake
    local a = E.world(); local b = E.world(); E.player(); E.player()
    check(a ~= nil and a == b, "E.world() returns the same result within a tick")
    eq(fake:call_count("world.get"), 1, "world.get called once for two E.world()")
    eq(fake:call_count("player.get"), 1, "player.get called once for two E.player()")
    g:tick(1)
    local before = fake:call_count("world.get")
    E.world()
    eq(fake:call_count("world.get"), before + 1, "a new tick reads again")
    E.uncache(); E.world()
    eq(fake:call_count("world.get"), before + 2, "E.uncache drops the cache")
  end

  do -- E.every staggers polls of the same interval
    local g = T.new_game({core_only = true})
    local E = g.E
    local first = {}
    for i = 1, 4 do
      E.every(15, function() if not first[i] then first[i] = E.frame end end)
    end
    g:tick(30)
    T.deep_eq(first, {15, 14, 13, 12}, "four 15-tick polls made together first run on four different ticks, none later than 15")
  end

  do -- permissions: E.has follows mod.json; a permission refusal turns the op off
    local g = T.new_game({core_only = true})
    local E, fake = g.E, g.fake
    local want = {}
    for _, p in ipairs(fake.manifest.permissions or {}) do want[p] = true end
    local have = {}
    for _, p in ipairs(E.permissions) do have[p] = true end
    T.deep_eq(have, want, "E.permissions matches mod.json's permissions")
    g.moonmod.api.list = function()
      return {{path = "economy.get", permission = "game.read"}, {path = "test.secret", permission = "not.granted"}}
    end
    fake:define_op("test.secret", function() return {} end)
    check(E.has("economy.get"), "an op whose permission mod.json lists is supported")
    check(not E.has("test.secret"), "an op whose permission mod.json lacks is not")
    fake:define_op("test.locked", function() return nil, {code = "permission_denied", message = "manifest permission is required: x"} end)
    check(E.has("test.locked"), "test.locked looks supported at first")
    E.call("test.locked"); E.call("test.locked")
    check(not E.has("test.locked"), "after a permission_denied it is off")
    eq(#fake:logs_matching("test.locked is off"), 1, "...logged once")
    eq(fake:logs_matching("test.locked is off")[1].level, "warning", "...at warning level")
  end

  -- Popups -------------------------------------------------------------------------------------------------------------
  do -- no message box in the engine: a notice with the colour escapes stripped
    local g = T.new_game({core_only = true})
    local E, fake = g.E, g.fake
    check(not E.has("ui.message_box"), "this engine has no ui.message_box")
    E.popup("^WYou found ^Y3 Gilda^W!\nNice ^Rwork^O.")
    eq(fake:last_notice(), "You found 3 Gilda! Nice work.", "popup falls back to a notice: ^W-style escapes stripped, newline made a space")
    eq(#fake:notices(), 1, "exactly one notice")
    E.popup("^B^G^O^R^Y^Wplain")
    eq(fake:last_notice(), "plain", "all six escapes (W Y B G O R) are stripped")
    E.popup("^Xkeep unknown ^escape")
    eq(fake:last_notice(), "^Xkeep unknown ^escape", "an escape outside the six is left as it is")
    eq(fake.s.notices[#fake.s.notices].duration_frames, 240, "the notice uses the engine's default duration")
  end

  do -- a message box in the engine: used instead of the notice
    local g = T.new_game({core_only = true, supports = {"ui.message_box"}})
    local E, fake = g.E, g.fake
    E.popup("^YHello^W there")
    eq(#fake:boxes(), 1, "popup uses ui.message_box when the engine has it")
    eq(fake:boxes()[1].text, "^YHello^W there", "...with the colour escapes kept for the game's own window")
    eq(fake:boxes()[1].ms, 3000, "...for three seconds by default")
    eq(#fake:notices(), 0, "...and shows no notice")
    E.popup("quick", 1500)
    eq(fake:boxes()[2].ms, 1500, "an explicit duration is passed on")
  end

  do -- the message box refuses: fall back to the notice
    local g = T.new_game({core_only = true, supports = {"ui.message_box"}, fail_ops = {["ui.message_box"] = true}})
    g.E.popup("^RFallback^W text")
    eq(g.fake:last_notice(), "Fallback text", "a failing ui.message_box falls back to a notice")
  end

  do -- long popup text against ui.notify's 200-byte limit
    local g = T.new_game({core_only = true})
    g.E.popup(string.rep("word ", 60))
    T.known(g.fake:last_notice() ~= nil, "a popup longer than ui.notify's 200 bytes still shows something (core.lua passes it whole, the engine refuses, nothing is shown; truncate to 200 bytes in the fallback)")
  end
end
