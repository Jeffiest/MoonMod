-- Shop stock. Ports RS-59 (base stock), RS-60 (daily rotating slot in 7 shops) and RS-61 (Fairy King's Crystal Eyeball).
-- Data: E.data.shops.base_stock / daily_rotation / fairy_king_crystal_eyeball (DailyShopItem.cs, TownCharacter.cs).
--
-- Enhanced: DailyShopItem.cs:59-73 BaseShopChanges: slots 12..18 of Gaffer's 20-slot list and slots 12, 13 of the
--   attachment shop (17, 12 goods) are rewritten once at start (TownCharacter.cs:135). On Chronicle's retail lists
--   (quest/custom_shop.cpp kRetailGoods, shop = (addr - 0x20292020) / 0x28) that is: Gaffer loses Attachment Endurance
--   (92) and the rest moves up (Fire..Holy, Dinoslayer, Gold Bullion), and the attachment shop gets Metal Breaker 118
--   and Mimic Breaker 119 appended (review town_shops findings 1-3).
-- Enhanced: DailyShopItem.cs:79-114 RerollDailyRotation(day): index = day % 5, and each of the 7 shops gets
--   pool[index][rnd.Next(0, pool.Length)] in one reserved slot; the 7 ids are kept in the save (0x21CE447C-0x21CE4488)
--   and SetDailyItemsToShop (DailyShopItem.cs:119-134) copies them into the shops at start and whenever the Mayor
--   unlock changes (TownCharacter.cs:1328).
-- Enhanced: TownCharacter.cs:984-989: while in town, when the in-game day counter has grown past the day seen at start,
--   RerollDailyRotation is called with the OLD day (so the rotation index is oldDay % 5), then the seen day is updated.
-- Enhanced: DailyShopItem.cs:129-133: when the Mayor phase byte (0x21CE4464) ~= 0, Fairy King also sells Item 231
--   (Crystal Eyeball) at 5000 Gilda. Here the Mayor phase is E.flag("mayor_phase") (set by the Mayor quest module).
--
-- Engine: shops.list (base lists), shops.set_items (replaces a whole list, max 20), shops.set_price, world.get (day only).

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
  -- Proven against kRetailGoods: all seven daily slots sit on their list's -1 terminator (DailyShopItem.cs:97-103).
  local ORDER = {"gaffer", "wiseowl", "jack", "joker", "brooke", "ledan", "fairyking"}
  local MAX_GOODS = 20          -- shops.set_items limit
  local EYEBALL = data.fairy_king_crystal_eyeball
  local EDITS = data.base_stock_edits

  local base            -- [shop_no] = list of item numbers as the engine listed them before this mod changed anything
  local seen_day        -- the day counter value last seen while in town (Enhanced: currentInGameDay)
  local eyeball_on = false
  local applied_once = false   -- the stored/first stock has been written for the loaded save
  local warned_set = false
  local in_game = nil          -- nil: no scene seen yet (a mid-session enable: in game). false at the title and at the start-up screens (scene "other" before a game)

  local function contains(list, item)
    for _, v in ipairs(list) do if v == item then return true end end
    return false
  end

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
    -- RS-59 (DailyShopItem.cs:62-68): Gaffer's slot 12 (Endurance) is overwritten by the shifted goods, so it is removed.
    local g = base[SHOP_NO.gaffer]
    if g then
      for i, v in ipairs(g) do if v == EDITS.gaffer_remove then table.remove(g, i); break end end
    end
    -- RS-59 (DailyShopItem.cs:71-72): slots 12, 13 of the 12-good attachment shop = an append.
    local att = base[SHOP_NO.fairyking_attach]
    if att then
      for _, item in ipairs(EDITS.attach_append) do
        if not contains(att, item) and #att < MAX_GOODS then att[#att + 1] = item end
      end
    end
    return true
  end

  -- Put `item` in the shop's daily slot. Enhanced writes a fixed PS2 slot that is the list's terminator, so it is an
  -- append (DailyShopItem.cs:97-103); only Gaffer's slot 19 is overwritten when the list is still full (:97, finding 1).
  local function put(list, item, slot0)
    local i = slot0 and (slot0 + 1) or (#list + 1)
    if i > #list + 1 then i = #list + 1 end
    if i > MAX_GOODS then i = MAX_GOODS end
    list[i] = item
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
    local touched = {"fairyking_attach"}
    for _, key in ipairs(ORDER) do touched[#touched + 1] = key end
    for _, key in ipairs(touched) do
      local n = SHOP_NO[key]
      local src = base[n]
      if src then
        local list = {table.unpack(src)}
        if ids[key] then                                              -- DailyShopItem.cs:121-127
          put(list, ids[key], key == "gaffer" and EDITS.gaffer_daily_slot or nil)
        end
        if key == "fairyking" and eyeball_on then                     -- DailyShopItem.cs:129-133
          put(list, EYEBALL.item)
          E.call("shops.set_price", {item_id = EYEBALL.item, buy_price = EYEBALL.price})
        end
        local ok, err = E.call("shops.set_items", {shop_no = n, items = list})
        if not ok and not warned_set then
          -- e.g. another mod (moonmod.dungeon-plus rotates the same shops) already owns the list
          warned_set = true
          E.log("warn", ("shops_stock: shop %d (%s) not updated: %s"):format(n, key, err and err.message or "?"))
        end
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
    return apply()
  end

  -- First write for the loaded save: the base stock and the stored (or a first) roll. It needs no world.get: a new game
  -- has cur_georama -1 until the first dungeon, so world.get fails (CA:2806-2809) while Enhanced already shows its
  -- stock at the town thread's start (TownCharacter.cs:135-137). `day` is nil then; a save that never rolled gets
  -- index 0 (a D1 "fresh state" choice: Enhanced would show item 0 until the first day change).
  local function first_apply(day)
    local ok
    if E.flag("shop_daily") == nil then ok = reroll(day or 0) else ok = apply() end
    if ok then applied_once = true end
  end

  local function check()
    if in_game == false then return end                     -- at the title nothing is stocked (a new game has no slot id yet)
    local w = E.call("world.get")
    local have_day = type(w) == "table" and type(w.day) == "number"
    local day = have_day and math.floor(w.day) or nil
    if not applied_once then first_apply(day) end
    if not have_day or w.context == "dungeon" then
      -- no day check in a dungeon (Enhanced checks in town mode only) or while world.get fails
      if applied_once and (E.flag("mayor_phase", 0) ~= 0) ~= eyeball_on then apply() end
      return
    end
    if seen_day == nil then
      seen_day = day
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
  local function forget() seen_day = nil; applied_once = false end
  if E.on_state_loaded then
    E.on_state_loaded(function() forget(); check() end)     -- core: the live state now belongs to another save
  else
    E.on("game.save.loaded", function() forget(); check() end)
  end
  E.on("game.scene.entered", function(ev)
    if ev.scene_id == "title" then in_game = false; forget()
    elseif ev.scene_id == "other" then
      if not (E.in_game and E.in_game()) then in_game = false end
    else in_game = true; check() end
  end)

  E.shops = {numbers = SHOP_NO, reroll = reroll, apply = apply}
end)
