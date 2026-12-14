-- Tests of features/shops_prices.lua and features/shops_stock.lua (RS-58, RS-59, RS-60, RS-61, TQ-26 price).
return function(T)
  local eq, check = T.eq, T.check

  local function new(opts)
    opts = opts or {}
    opts.no_load = true
    local items = {}
    for n = 0, 400 do items[n] = "Item " .. n end
    opts.items = items
    local g = T.new_game(opts)
    return g
  end
  local function seed_shops(g)
    local s = g.fake.s.shops
    s[0].items = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20}   -- full
    s[1].items = {1, 2, 3}
    s[8].items = {1}; s[12].items = {1}; s[9].items = {1}; s[10].items = {1}
    s[11].items = {1, 2}
    s[17].items = {1, 2, 3, 4, 5}
    s[2].items = {186, 187}   -- baits sold here
    s[3].items = {188, 189, 190, 193, 197, 199}
    g.fake.s.prices[186] = {buy = 80, sell = 40}
    g.fake.s.prices[187] = {buy = 102, sell = 51}
    g.fake.s.prices[188] = {buy = 99, sell = 40}
    g.fake.s.prices[189] = {buy = 3, sell = 1}
    g.fake.s.prices[190] = {buy = 120, sell = 1}
    g.fake.s.prices[193] = {buy = 200, sell = 1}
    g.fake.s.prices[197] = {buy = 401, sell = 1}
    g.fake.s.prices[199] = {buy = 1000, sell = 1}
  end

  -- RS-58 prices ----------------------------------------------------------------------------------------------------
  do
    local g = new()
    seed_shops(g)
    g.mod.on_load()
    local E = g.E
    for _, p in ipairs(E.data.shops.price_overrides) do
      local pr = g.fake:price(p.item)
      check(pr.buy == p.buy and pr.sell == p.sell, "price override for item " .. p.item .. " (" .. p.name .. ")")
    end
    eq(g.fake:price(181).buy, 400, "Treasure Chest Key 400 (Shop.cs:11)")
    eq(g.fake:price(181).sell, 200, "Treasure Chest Key sells 200")
    eq(g.fake:price(186).sell, 20, "bait sell = buy / 4 (80 -> 20)")
    eq(g.fake:price(187).sell, 25, "integer division (102 -> 25)")
    eq(g.fake:price(188).sell, 24, "99 -> 24")
    eq(g.fake:price(189).sell, 0, "3 -> 0")
    eq(g.fake:price(199).sell, 250, "Prickly 1000 -> 250")
    eq(g.fake:price(186).buy, 80, "a bait's buy price is not changed")
    eq(g.fake:price(172).buy, 1, "Hardening Powder costs 1 G (TownCharacter.cs:118)")
    eq(#g.fake:error_logs(), 0, "no error logged")
    local n = g.fake:call_count("shops.set_price")
    g:emit("game.scene.entered", {scene_id = "town"})
    eq(g.fake:call_count("shops.set_price"), n, "prices are applied once (second scene entry does nothing)")
  end

  do -- a bait no shop lists: warned, others still set
    local g = new()
    seed_shops(g)
    g.fake.s.shops[2].items = {187}
    g.mod.on_load()
    check(#g.fake:logs_matching("no shop lists Carrot") == 1, "an unlisted bait is logged")
    eq(g.fake:price(187).sell, 25, "listed baits still computed")
  end

  do -- shops.list failing: retried on the next scene
    local g = new({fail_ops = {["shops.list"] = true}})
    seed_shops(g)
    g.mod.on_load()
    eq(g.fake:price(172).buy, 1, "fixed prices apply even when the list is unreadable")
  end

  do -- the feature is off when the engine lacks shops.set_price
    local g = new({unsupported = {"shops.set_price"}})
    seed_shops(g)
    g.mod.on_load()
    check(#g.fake:logs_matching("shops_prices is off") == 1, "feature switched off with its missing op named")
  end

  -- RS-59 base stock + RS-60 daily ------------------------------------------------------------------------------------
  local function stock_game(day)
    local g = new({day = day or 1})
    seed_shops(g)
    g.mod.on_load()
    g:tick(60)       -- the once-a-second check
    return g
  end

  do
    local g = stock_game(1)
    local E = g.E
    local ids = E.flag("shop_daily")
    check(type(ids) == "table", "a first roll is saved in the flags")
    -- day 1: index 1
    local pools = E.data.shops.daily_rotation.slots
    local function in_pool(key, id, idx)
      for _, v in ipairs(pools[key].pools[idx]) do if v == id then return true end end
      return false
    end
    for key in pairs(pools) do check(in_pool(key, ids[key], 1), key .. " rolled from pool index 1 (day % 5)") end
    local N = E.shops.numbers
    local list = g.fake:shop(N.wiseowl).items
    eq(list[#list], ids.wiseowl, "Wise Owl's daily item is appended")
    eq(#list, 4, "three base goods + the daily one")
    eq(g.fake:shop(N.fairyking).items[3], ids.fairyking, "Fairy King daily item")
    eq(#g.fake:shop(N.fairyking).items, 3, "no Crystal Eyeball before the Mayor unlock")
    -- base stock: Gaffer's last seven replaced (full list keeps 20; the daily replaces the last)
    local gaf = g.fake:shop(N.gaffer).items
    eq(#gaf, 20, "Gaffer's list stays at 20 goods")
    eq(gaf[14], 81, "Gaffer base slot 14 (last seven) = item 81 (Enhanced writes 81..85, 111, 192)")
    eq(gaf[19], 111, "slot 19 = 111 (Dragon Slayer)")
    eq(gaf[20], ids.gaffer, "the full list's last slot takes the daily item (deviation: no 21st slot)")
    local att = g.fake:shop(N.fairyking_attach).items
    eq(att[4], 118, "attachment shop's second-to-last = 118 (Metal Breaker)")
    eq(att[5], 119, "attachment shop's last = 119")
    eq(#g.fake:error_logs(), 0, "no error logged")
  end

  do -- reroll when the day rises: index = OLD day % 5, ids saved
    local g = stock_game(3)
    local E = g.E
    local before = E.flag("shop_daily")
    g.fake.s.day = 4
    g:tick(60)
    local after = E.flag("shop_daily")
    local pools = E.data.shops.daily_rotation.slots
    local function in_pool(key, id, idx)
      for _, v in ipairs(pools[key].pools[idx]) do if v == id then return true end end
      return false
    end
    for key in pairs(pools) do check(in_pool(key, after[key], 3), key .. " reroll uses old day 3 -> index 3") end
    check(before ~= after, "a new table of ids was saved")
    local rerolls = #g.fake:logs_matching("rerolled")
    g:tick(120)
    eq(#g.fake:logs_matching("rerolled"), rerolls, "no further reroll while the day stays")
    g.fake.s.day = 9
    g:tick(60)
    for key in pairs(pools) do check(in_pool(key, E.flag("shop_daily")[key], 4), key .. " next reroll uses old day 4") end
  end

  do -- rotation index wraps: day 7 -> 2; jack's pool is the same list for every index
    local g = stock_game(7)
    local E = g.E
    local ids = E.flag("shop_daily")
    local found = false
    for _, v in ipairs(E.data.shops.daily_rotation.slots.gaffer.pools[2]) do if v == ids.gaffer then found = true end end
    check(found, "day 7 % 5 = 2 uses gafferDay3")
  end

  do -- no reroll in a dungeon; the day seen is updated on the next town check
    local g = stock_game(2)
    local E = g.E
    local ids = E.flag("shop_daily")
    g.fake:enter_dungeon(0, 1)
    g.fake.s.day = 3
    g:tick(120)
    T.deep_eq(E.flag("shop_daily"), ids, "no reroll while in a dungeon")
    g.fake:enter_town()
    g:tick(60)
    check(E.flag("shop_daily") ~= ids, "reroll happens once back in town")
  end

  do -- reapply on load: saved ids are written again into the shops
    local g = stock_game(1)
    local E = g.E
    local N = E.shops.numbers
    local ids = E.flag("shop_daily")
    g.fake.s.shops[N.joker].items = {1}           -- the game gave the list back unchanged
    g.fake:load_save(1, 7)
    g:emit("game.save.loaded", {slot_id = 1, slot_generation = 7})
    local list = g.fake:shop(N.joker).items
    eq(list[#list], ids.joker, "the saved daily id is reapplied after a load")
  end

  -- RS-61 ----------------------------------------------------------------------------------------------------------
  do
    local g = stock_game(1)
    local E = g.E
    local N = E.shops.numbers
    g.E.set_flag("mayor_phase", 2)
    g:tick(60)
    local list = g.fake:shop(N.fairyking).items
    eq(list[#list], 231, "Crystal Eyeball appended after the Mayor unlock")
    eq(g.fake:price(231).buy, 5000, "it costs 5000")
    eq(#list, 4, "base 2 + daily + eyeball")
    eq(list[3], E.flag("shop_daily").fairyking, "daily slot still before it")
  end

  do -- unsupported ops switch the feature off
    local g = new({unsupported = {"shops.set_items"}})
    seed_shops(g)
    g.mod.on_load()
    check(#g.fake:logs_matching("shops_stock is off") == 1, "shops_stock off without shops.set_items")
  end
end
