-- Shop prices. Ports RS-58 (non-weapon prices; weapon prices belong to the weapons module) and the TQ-26 Hardening
-- Powder price. Data: E.data.shops (transcribed from Shop.cs / TownCharacter.cs).
--
-- Enhanced: Shop.cs:9-58 (UpdateShopPrices, run once when the mod starts, MainMenuThread.cs:26): fixed buy/sell for the
--   Treasure Chest Key, two amulets and the back-floor keys, and each bait's SELL price = its live BUY price / 4
--   (ushort integer division, Shop.cs:23-33). The bait rule reads the buy price the game holds, so it is computed from
--   the engine's own price, not from a number in this file.
-- Enhanced: TownCharacter.cs:118 (Memory.WriteByte(0x20291CEE, 1)): Hardening Powder costs 1 Gilda (buy price only).
-- Not here: Matador fishing cost 2000 (TownCharacter.cs:122, ushort at 0x20292A3E) has no engine op (report: needs a
--   fishing-cost field, the fishing group E21); the item-flag edits of TownCharacter.cs:112-126 are the dungeon module's.
--
-- Engine: shops.list (read every shop's goods with their buy price: the only way to read an item's price),
-- shops.set_price (item_id, buy_price?, sell_price?).

E.feature("shops_prices", {"shops.list", "shops.set_price"}, function(E)
  local data = E.data.shops
  local applied = false

  -- Buy prices the game currently shows, by item number, from every shop's goods.
  local function live_buy_prices()
    local list = E.call("shops.list")
    if type(list) ~= "table" or type(list.shops) ~= "table" then return nil end
    local prices = {}
    for _, shop in ipairs(list.shops) do
      for _, it in ipairs(shop.items or {}) do
        if prices[it.item_no] == nil and it.buy_price ~= nil then prices[it.item_no] = it.buy_price end
      end
    end
    return prices
  end

  local function set(item, buy, sell)
    local ok, err = E.call("shops.set_price", {item_id = item, buy_price = buy, sell_price = sell})
    if not ok then E.log("warn", ("shops_prices: item %d price not set: %s"):format(item, err and err.message or "?")) end
    return ok ~= nil
  end

  -- Run once per start (Shop.cs runs once when the mod starts). Idempotent: every value is absolute, and the bait rule
  -- always divides the buy price, which this feature never changes for baits.
  local function apply()
    if applied then return end
    local all = true
    -- Shop.cs:11-21 and 37-58: explicit buy and sell prices.
    for _, p in ipairs(data.price_overrides) do all = set(p.item, p.buy, p.sell) and all end
    -- Shop.cs:23-33: bait sell = buy / 4 (integer division), buy read live.
    local rule = data.bait_sell_rule
    local buy = live_buy_prices()
    if buy then
      for _, bait in ipairs(rule.baits) do
        local b = buy[bait.item]
        if b then
          all = set(bait.item, nil, b // rule.divisor) and all
        else
          -- "verify in game": a bait that no shop lists has no readable price (needs an item-price read op).
          E.log("warn", "shops_prices: no shop lists " .. bait.name .. " (item " .. bait.item .. "); its sell price is not set")
        end
      end
    else
      all = false
    end
    -- TownCharacter.cs:118: Hardening Powder 1 G (buy price).
    all = set(data.hardening_powder.item, data.hardening_powder.price, nil) and all
    applied = all
  end

  apply()
  -- A price call can fail while no save is loaded; try again on each scene until one full pass worked.
  E.on("game.scene.entered", function() apply() end)
end)
