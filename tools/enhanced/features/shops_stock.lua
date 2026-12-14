-- Shop stock. Ports RS-59 (base stock), RS-60 (daily rotating slot in 7 shops) and RS-61 (Fairy King's Crystal Eyeball).
-- Data: E.data.shops.base_stock / daily_rotation / fairy_king_crystal_eyeball (DailyShopItem.cs, TownCharacter.cs).
--
-- Enhanced: DailyShopItem.cs:59-73 BaseShopChanges: Gaffer's last seven goods and the Fairy King attachment shop's last
--   two goods are rewritten once at start (TownCharacter.cs:135).
-- Enhanced: DailyShopItem.cs:79-114 RerollDailyRotation(day): index = day % 5, and each of the 7 shops gets
--   pool[index][rnd.Next(0, pool.Length)] in one reserved slot; the 7 ids are kept in the save (0x21CE447C-0x21CE4488)
--   and SetDailyItemsToShop (DailyShopItem.cs:119-134) copies them into the shops at start and whenever the Mayor
--   unlock changes (TownCharacter.cs:1328).
-- Enhanced: TownCharacter.cs:984-989: while in town, when the in-game day counter has grown past the day seen at start,
--   RerollDailyRotation is called with the OLD day (so the rotation index is oldDay % 5), then the seen day is updated.
-- Enhanced: DailyShopItem.cs:129-133: when the Mayor phase byte (0x21CE4464) ~= 0, Fairy King also sells Item 231
--   (Crystal Eyeball) at 5000 Gilda. Here the Mayor phase is E.flag("mayor_phase") (set by the Mayor quest module).
--
-- Engine: shops.list (base lists), shops.set_items (replaces a whole list, max 20), shops.set_price, world.get (day).

E.feature("shops_stock", {"shops.list", "shops.set_items", "shops.set_price", "world.get"}, function(E)
  local data = E.data.shops

  -- Enhanced shop name -> MoonFactory shop number (0..17). verify in game. Basis: the same numbers drive the port's
  -- own item-shop table (DC_Web port/src/quest/custom_shop.cpp kRetailGoods) and moonmod.dungeon-plus' daily rotation
  -- of the same seven pools (mods/moonmod.dungeon-plus/main.lua SHOP_ROTATION: 0, 1, 8, 12, 9, 10, 11). The attachment
  -- shop number 17 is inferred from its goods (Sky Hunter, Mage Slayer last: the two slots Enhanced rewrites).
  local SHOP_NO = {
    gaffer = 0, wiseowl = 1, jack = 8, joker = 12, brooke = 9, ledan = 10, fairyking = 11,
    fairyking_attach = 17,
  }
  local SHOP_OF_BASE_STOCK = {["Gaffer"] = "gaffer", ["Fairy King attachment shop"] = "fairyking_attach"}
  local ORDER = {"gaffer", "wiseowl", "jack", "joker", "brooke", "ledan", "fairyking"}
  local MAX_GOODS = 20          -- shops.set_items limit (a PS2 slot past the 20th does not exist in Chronicle)
  local EYEBALL = data.fairy_king_crystal_eyeball

  local base            -- [shop_no] = list of item numbers as the engine listed them before this mod changed anything
  local seen_day        -- the day counter value last seen while in town (Enhanced: currentInGameDay)
  local eyeball_on = false

  local function load_base()
    if base then return true end
    local res = E.call("shops.list")
    if type(res) ~= "table" or type(res.shops) ~= "table" then return false end
    base = {}
    for _, shop in ipairs(res.shops) do
      local items = {}
      for _, it in ipairs(shop.items or {}) do items[#items + 1] = it.item_no end
      base[shop.shop_no] = items
    end
    -- RS-59: the base stock rewrites a shop's last N goods (DailyShopItem.cs:61-72). Chronicle's lists have no fixed
    -- PS2 addresses, so the group replaces the last N entries (appended when the shop is shorter).
    local groups = {}
    for _, row in ipairs(data.base_stock) do
      local key = SHOP_OF_BASE_STOCK[row.shop]
      groups[key] = groups[key] or {}
      table.insert(groups[key], row.item)
    end
    for key, group in pairs(groups) do
      local list = base[SHOP_NO[key]]
      if list then
        local first = math.max(1, #list - #group + 1)
        for i, item in ipairs(group) do list[first + i - 1] = item end
      end
    end
    return true
  end

  local function with_room(list, item)
    if #list < MAX_GOODS then list[#list + 1] = item else list[MAX_GOODS] = item end
  end

  local function daily_ids()
    local ids = E.flag("shop_daily")
    return type(ids) == "table" and ids or {}
  end

  -- SetDailyItemsToShop: write base + daily + (Fairy King after the Mayor unlock) into every shop.
  local function apply()
    if not load_base() then return false end
    local ids = daily_ids()
    eyeball_on = E.flag("mayor_phase", 0) ~= 0
    local touched = {}
    for _, key in ipairs(ORDER) do touched[key] = true end
    touched.fairyking_attach = true
    for key in pairs(touched) do
      local n = SHOP_NO[key]
      local src = base[n]
      if src then
        local list = {table.unpack(src)}
        if ids[key] then with_room(list, ids[key]) end                -- DailyShopItem.cs:121-127
        if key == "fairyking" and eyeball_on then                     -- DailyShopItem.cs:129-133
          with_room(list, EYEBALL.item)
          E.call("shops.set_price", {item_id = EYEBALL.item, buy_price = EYEBALL.price})
        end
        local ok, err = E.call("shops.set_items", {shop_no = n, items = list})
        if not ok then E.log("warn", ("shops_stock: shop %d (%s) not updated: %s"):format(n, key, err and err.message or "?")) end
      end
    end
    return true
  end

  -- RerollDailyRotation(day): index = day % 5, one random pick per shop (rnd.Next(0, Length)).
  local function reroll(day)
    local index = day % data.daily_rotation.period
    local ids = {}
    for _, key in ipairs(ORDER) do
      local pool = data.daily_rotation.slots[key].pools[index]
      ids[key] = pool[E.rng.next(#pool) + 1]
    end
    E.set_flag("shop_daily", ids)
    E.log("info", "shops_stock: daily shop items rerolled (day " .. day .. ", index " .. index .. ")")
    apply()
  end

  local function check()
    local w = E.call("world.get")
    if type(w) ~= "table" or w.context == "dungeon" or type(w.day) ~= "number" then return end
    local day = math.floor(w.day)
    if seen_day == nil then
      seen_day = day
      -- A save that never rolled (first run of the mod on it) gets its first roll now. Enhanced would show item 0.
      if E.flag("shop_daily") == nil then reroll(day) else apply() end
      return
    end
    if day > seen_day then                                            -- TownCharacter.cs:984-989
      reroll(seen_day)
      seen_day = day
    elseif (E.flag("mayor_phase", 0) ~= 0) ~= eyeball_on then         -- TownCharacter.cs:1328
      apply()
    end
  end

  E.every(E.ms(1000), check)
  -- A load or a return to the title forgets the day seen (Enhanced reads it again when its town loop starts).
  E.on("game.save.loaded", function() seen_day = nil; check() end)
  E.on("game.scene.entered", function(ev)
    if ev.scene_id == "title" then seen_day = nil else check() end
  end)

  E.shops = {numbers = SHOP_NO, reroll = reroll, apply = apply}
end)
