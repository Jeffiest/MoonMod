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
  -- Chronicle's retail item shops (DC_Web port/src/quest/custom_shop.cpp kRetailGoods, item numbers from itemdata.hpp).
  local RETAIL = {
    [0] = {148, 145, 177, 183, 175, 174, 176, 151, 153, 159, 235, 91, 92, 81, 82, 83, 84, 85, 111, 192},
    [1] = {148, 155, 146, 176, 177, 183, 174, 175, 115, 151, 153, 235, 192, 261, 197, 199},
    [2] = {226, 226, 226, 193, 193, 190, 190, 245, 245, 245, 145, 146, 147, 174},
    [3] = {145, 146, 147, 150, 151, 152},
    [8] = {265, 260, 304, 320, 335, 177, 183, 174, 176, 175, 235, 192},
    [9] = {147, 155, 149, 154, 159, 177, 183, 174, 176, 175, 84, 114, 117, 235, 192, 187},
    [10] = {145, 146, 147, 149, 159, 116, 174, 176, 175, 177, 183, 235, 365, 374, 192},
    [11] = {147, 149, 154, 174, 176, 175, 177, 183, 235, 192},
    [12] = {161, 162, 163, 164, 165, 81, 82, 83, 84, 85, 113, 120, 192},
    [17] = {91, 92, 93, 94, 111, 112, 113, 114, 115, 116, 117, 120},
  }
  local function seed_shops(g)
    local s = g.fake.s.shops
    for n, list in pairs(RETAIL) do s[n].items = {table.unpack(list)} end
    -- No retail list sells Carrot (186), Minon (188) or Battan (189): only the price table knows them.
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
    local c = g.fake:call_count("shops.set_price")
    g:emit("game.scene.entered", {scene_id = "town"})
    g:emit("game.scene.entered", {scene_id = "dungeon"})
    eq(g.fake:call_count("shops.set_price"), c, "prices are not re-sent on later scenes")
    eq(g.fake:price(187).sell, 25, "integer division (102 -> 25)")
    eq(g.fake:price(188).sell, 24, "99 -> 24")
    eq(g.fake:price(189).sell, 0, "3 -> 0")
    eq(g.fake:price(199).sell, 250, "Prickly 1000 -> 250")
    eq(g.fake:price(186).buy, 80, "a bait's buy price is not changed")
    eq(g.fake:price(172).sell, 1, "Hardening Powder sells for 1 G (TownCharacter.cs:116 writes the sell field 0x20291CEE)")
    eq(g.fake:price(172).buy, 100, "its buy price is not touched")
    eq(g.fake:price(186).sell, 20, "Carrot (in no shop) gets its sell price from the set_price echo (Shop.cs:26)")
    eq(g.fake:price(188).sell, 24, "Minon (in no shop) too")
    eq(g.fake:price(189).sell, 0, "Battan (in no shop) too")
    eq(#g.fake:error_logs(), 0, "no error logged")
    local n = g.fake:call_count("shops.set_price")
    g:emit("game.scene.entered", {scene_id = "town"})
    eq(g.fake:call_count("shops.set_price"), n, "prices are applied once (second scene entry does nothing)")
  end

  do -- no shop list is needed for prices
    local g = new({fail_ops = {["shops.list"] = true}})
    seed_shops(g)
    g.mod.on_load()
    eq(g.fake:price(172).sell, 1, "prices apply even when the shop list is unreadable")
    eq(g.fake:price(199).sell, 250, "baits too")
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
    eq(#list, 17, "16 retail goods + the daily one (slot 16 is the terminator, DailyShopItem.cs:98)")
    eq(g.fake:shop(N.fairyking).items[11], ids.fairyking, "Fairy King daily item sits at slot 10 (0-based)")
    eq(#g.fake:shop(N.fairyking).items, 11, "no Crystal Eyeball before the Mayor unlock")
    for _, key in ipairs({"jack", "joker", "brooke", "ledan"}) do
      local l, r = g.fake:shop(N[key]).items, RETAIL[N[key]]
      eq(#l, #r + 1, key .. ": retail goods + the daily item")
      eq(l[#l], ids[key], key .. ": daily item on the terminator slot")
      for i = 1, #r do if l[i] ~= r[i] then check(false, key .. ": retail good " .. i .. " kept") end end
    end
    -- Gaffer (DailyShopItem.cs:62-68, 97): slots 12..18 become Fire..Holy, Dinoslayer, Gold Bullion = retail without
    -- Endurance (92); slot 19 is the daily item.
    local gaf = g.fake:shop(N.gaffer).items
    eq(#gaf, 20, "Gaffer's list holds 20 goods")
    local has92 = false
    for _, v in ipairs(gaf) do if v == 92 then has92 = true end end
    check(not has92, "Endurance (92) is gone from Gaffer")
    for i = 1, 12 do eq(gaf[i], RETAIL[0][i], "Gaffer retail slot " .. i .. " kept") end
    T.deep_eq({table.unpack(gaf, 13, 19)}, {81, 82, 83, 84, 85, 111, 192}, "Gaffer slots 12..18 = Fire..Holy, Dinoslayer, Gold Bullion")
    eq(gaf[20], ids.gaffer, "the daily item is Gaffer's slot 19 (the 20th good)")
    -- the attachment shop (17) keeps its 12 goods and gets two more (DailyShopItem.cs:71-72)
    local att = g.fake:shop(N.fairyking_attach).items
    eq(#att, 14, "attachment shop: 12 retail goods + 2")
    for i = 1, 12 do eq(att[i], RETAIL[17][i], "attachment shop keeps retail good " .. i) end
    eq(att[13], 118, "Metal Breaker appended")
    eq(att[14], 119, "Mimic Breaker appended")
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
    g.fake.s.shops[N.joker].items = {table.unpack(RETAIL[12])}   -- the game gave the list back unchanged
    g.fake:load_save(1, 7)
    g:emit("game.save.loaded", {slot_id = 1, slot_generation = 7})
    local list = g.fake:shop(N.joker).items
    eq(list[#list], ids.joker, "the saved daily id is reapplied after a load")
    eq(#list, #RETAIL[12] + 1, "and only once")
  end

  do -- a new game before the first dungeon: world.get fails, the stock is still applied (review finding 5)
    local g = new({day = 1})
    seed_shops(g)
    g.fake.s.world_fail = "the saved world area id is out of range"
    g.mod.on_load()
    g:tick(60)
    local N = g.E.shops.numbers
    local gaf = g.fake:shop(N.gaffer).items
    eq(#gaf, 20, "Gaffer rewritten with world.get failing")
    eq(g.fake:shop(N.fairyking_attach).items[14], 119, "attachment shop edited with world.get failing")
    check(type(g.E.flag("shop_daily")) == "table", "a first roll is stored (index 0: the day is unknown)")
    eq(#g.fake:error_logs(), 0, "no error logged")
    g.fake.s.world_fail = nil
    g.fake.s.day = 2
    g:tick(60)
    g.fake.s.day = 3
    local before = g.E.flag("shop_daily")
    g:tick(60)
    check(g.E.flag("shop_daily") ~= before, "the day check starts once world.get works")
  end

  do -- no save loaded (title): nothing stocked
    local g = new()
    seed_shops(g)
    g.mod.on_load()
    g:emit("game.scene.entered", {scene_id = "title"})
    g:tick(120)
    eq(#g.fake:shop(g.E.shops.numbers.gaffer).items, 20, "list untouched")
    eq(g.fake:shop(g.E.shops.numbers.gaffer).items[13], 92, "Endurance still there at the title")
  end

  do -- a set_items refusal (another mod owns the list) is logged once, not on every apply
    local g = new()
    seed_shops(g)
    g.fake:define_op("shops.set_items", function(a) return nil, {code = "failed", message = "already owned by another mod"} end)
    g.mod.on_load()
    g:tick(60)
    g.fake.s.day = 3
    g:tick(60)
    check(#g.fake:logs_matching("not updated") == 1, "one warning")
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
    eq(#list, 12, "10 retail + daily + eyeball")
    eq(list[11], E.flag("shop_daily").fairyking, "daily slot still before it")
  end

  do -- unsupported ops switch the feature off
    local g = new({unsupported = {"shops.set_items"}})
    seed_shops(g)
    g.mod.on_load()
    check(#g.fake:logs_matching("shops_stock is off") == 1, "shops_stock off without shops.set_items")
  end
end
