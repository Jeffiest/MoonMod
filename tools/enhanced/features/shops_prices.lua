-- Shop prices. Ports RS-58 (non-weapon prices; weapon prices belong to the weapons module) and the TQ-26 Hardening
-- Powder price. Data: E.data.shops (transcribed from Shop.cs / TownCharacter.cs).
--
-- Enhanced: Shop.cs:9-58 (UpdateShopPrices, run once when the mod starts, MainMenuThread.cs:26): fixed buy/sell for the
--   Treasure Chest Key, two amulets and the back-floor keys, and each bait's SELL price = its live BUY price / 4
--   (ushort integer division, Shop.cs:23-33). The bait rule reads the buy price the game holds, so it is computed from
--   the engine's own price, not from a number in this file. Chronicle has no item-price read, but shops.set_price echoes
--   the item's current buy_price and sell_price (CA:13114), and no retail shop lists Carrot, Minon or Battan (CS:49-66),
--   so each bait is read by one echo call (sell_price 0) and then set to buy // 4 (review finding 4).
-- Enhanced: TownCharacter.cs:116 (Memory.WriteByte(0x20291CEE, 1)): Hardening Powder SELLS for 1 Gilda (the sell field).
-- Not here: Matador fishing cost 2000 (TownCharacter.cs:122, ushort at 0x20292A3E) has no engine op (report: needs a
--   fishing-cost field, the fishing group E21); the item-flag edits of TownCharacter.cs:112-126 are the dungeon module's.
--
-- Engine: shops.set_price (item_id, buy_price?, sell_price?; returns the item's buy_price and sell_price).

E.feature("shops_prices", {"shops.set_price"}, function(E)
  local data = E.data.shops
  local applied = false
  local attempts = 0
  local MAX_ATTEMPTS = 5       -- a failing pass (no save yet) is retried on later scenes, a few times, never forever

  local function set(item, buy, sell)
    local res, err = E.call("shops.set_price", {item_id = item, buy_price = buy, sell_price = sell})
    if not res then E.log("warn", ("shops_prices: item %d price not set: %s"):format(item, err and err.message or "?")) end
    return res
  end

  -- The buy price the game holds for an item: set_price needs one field, so it is sent the sell price 0 and echoes
  -- the buy price; the real sell price follows in the second call of the same pass.
  local function read_buy(item)
    local res = E.call("shops.set_price", {item_id = item, sell_price = 0})
    if type(res) == "table" and type(res.buy_price) == "number" then return res.buy_price end
    return nil
  end

  -- Run once per start (Shop.cs runs once when the mod starts). Every value is absolute, and the bait rule always
  -- divides the buy price, which this feature never changes for baits.
  local function apply()
    if applied then return end
    attempts = attempts + 1
    local all = true
    -- Shop.cs:11-21 and 37-58: explicit buy and sell prices.
    for _, p in ipairs(data.price_overrides) do all = (set(p.item, p.buy, p.sell) ~= nil) and all end
    -- Shop.cs:23-33: bait sell = buy / 4 (integer division), buy read live.
    local rule = data.bait_sell_rule
    for _, bait in ipairs(rule.baits) do
      local b = read_buy(bait.item)
      if b then
        all = (set(bait.item, nil, b // rule.divisor) ~= nil) and all
      else
        all = false
        E.log("warn", "shops_prices: could not read the buy price of " .. bait.name .. " (item " .. bait.item .. ")")
      end
    end
    -- TownCharacter.cs:116 (Memory.WriteByte(0x20291CEE, 1)): the price table is 0x20291A3C + 4 * item, so 0x20291CEE is
    -- item 172's SELL field (+2), not its buy price (cf. Shop.cs:12: item 181 -> 0x20291D10 buy, 0x20291D12 sell).
    all = (set(data.hardening_powder.item, nil, data.hardening_powder.price) ~= nil) and all
    applied = all or attempts >= MAX_ATTEMPTS
  end

  apply()
  -- A price call can fail while no save is loaded; try again on a scene entry until a full pass worked.
  E.on("game.scene.entered", function() apply() end)
end)
