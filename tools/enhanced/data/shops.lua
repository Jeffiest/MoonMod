-- Shop data transcribed from Shop.cs, DailyShopItem.cs, TownCharacter.cs (C# authoritative).
-- Addresses are the C# Memory.Write* targets; values are copied exactly.
E.data.shops = {
  -- Shop.cs:11-58 explicit non-weapon price writes. Each entry: item id, buy address/value, sell address/value.
  price_overrides = {
    { item = 181, name = "Treasure Chest Key (reduced to half)", buy_addr = 0x20291D10, buy = 400, sell_addr = 0x20291D12, sell = 200 },  -- Shop.cs:11-13
    { item = 133, name = "Anti-Curse Amulet (round to 400)", buy_addr = 0x20291C50, buy = 400, sell_addr = 0x20291C52, sell = 200 },  -- Shop.cs:15-17
    { item = 134, name = "Anti-Goo Amulet (round to 400)", buy_addr = 0x20291C54, buy = 400, sell_addr = 0x20291C56, sell = 200 },  -- Shop.cs:19-21
    { item = 224, name = "Tram Oil", buy_addr = 0x20291DBC, buy = 600, sell_addr = 0x20291DBE, sell = 300 },  -- Shop.cs:37-38
    { item = 225, name = "Sundew", buy_addr = 0x20291DC0, buy = 750, sell_addr = 0x20291DC2, sell = 375 },  -- Shop.cs:41-42
    { item = 226, name = "Flapping Fish (fresh)", buy_addr = 0x20291DC4, buy = 300, sell_addr = 0x20291DC6, sell = 150 },  -- Shop.cs:45-46
    { item = 228, name = "Secret Path Key", buy_addr = 0x20291DCC, buy = 900, sell_addr = 0x20291DCE, sell = 450 },  -- Shop.cs:49-50
    { item = 229, name = "Bravery Launch", buy_addr = 0x20291DD0, buy = 1200, sell_addr = 0x20291DD2, sell = 600 },  -- Shop.cs:53-54
    { item = 230, name = "Flapping Duster", buy_addr = 0x20291DD4, buy = 1500, sell_addr = 0x20291DD6, sell = 750 },  -- Shop.cs:57-58
  },
  -- Shop.cs:23-33 bait rule: sell = buy / 4 (ushort integer division). Read buy_addr, write sell_addr.
  -- Shop.cs:60-64 Crystal Eyeball base price block is commented out in C#; not applied here.
  bait_sell_rule = {
    divisor = 4,
    baits = {
      { item = 186, name = "Carrot", buy_addr = 0x20291D24, sell_addr = 0x20291D26 },       -- Shop.cs:26
      { item = 187, name = "Potato Cake", buy_addr = 0x20291D28, sell_addr = 0x20291D2A },  -- Shop.cs:27
      { item = 188, name = "Minon", buy_addr = 0x20291D2C, sell_addr = 0x20291D2E },         -- Shop.cs:28
      { item = 189, name = "Battan", buy_addr = 0x20291D30, sell_addr = 0x20291D32 },       -- Shop.cs:29
      { item = 190, name = "Petite Fish", buy_addr = 0x20291D34, sell_addr = 0x20291D36 },  -- Shop.cs:30
      { item = 193, name = "Evy", buy_addr = 0x20291D40, sell_addr = 0x20291D42 },           -- Shop.cs:31
      { item = 197, name = "Mimi", buy_addr = 0x20291D50, sell_addr = 0x20291D52 },         -- Shop.cs:32
      { item = 199, name = "Prickly", buy_addr = 0x20291D58, sell_addr = 0x20291D5A },   -- Shop.cs:33
    },
  },

  -- DailyShopItem.cs:59-73 BaseShopChanges (run once at mod start). These are the C# slot writes, kept as the record.
  -- Chronicle's retail lists (quest/custom_shop.cpp kRetailGoods, a 0x28-byte stride from 0x20292020, so shop = (addr -
  -- 0x20292020) / 0x28) make the effect: Gaffer (shop 0, 20 goods) slots 12..18 are rewritten, which only removes the
  -- retail slot 12 (item 92, Attachment Endurance) and shifts the rest up (Fire..Holy 81..85, Dinoslayer 111, Gold
  -- Bullion 192 end at slot 18); slot 19 is the daily slot. The attachment shop (17, 12 goods) gets slots 12, 13 = an
  -- append of Metal Breaker 118 and Mimic Breaker 119. See features/shops_stock.lua.
  base_stock = {
    { shop = "Gaffer", addr = 0x20292038, item = 81 },
    { shop = "Gaffer", addr = 0x2029203A, item = 82 },
    { shop = "Gaffer", addr = 0x2029203C, item = 83 },
    { shop = "Gaffer", addr = 0x2029203E, item = 84 },
    { shop = "Gaffer", addr = 0x20292040, item = 85 },
    { shop = "Gaffer", addr = 0x20292042, item = 111 },
    { shop = "Gaffer", addr = 0x20292044, item = 192 },
    { shop = "Fairy King attachment shop", addr = 0x202922E0, item = 118 },
    { shop = "Fairy King attachment shop", addr = 0x202922E2, item = 119 },
  },
  -- The same edit as list operations on the retail lists (what the slot writes amount to, DailyShopItem.cs:62-72).
  base_stock_edits = {
    gaffer_remove = 92,                    -- Attachment Endurance (retail slot 12) is overwritten and not moved
    gaffer_daily_slot = 19,                -- DailyShopItem.cs:97 write 0x20292046 = slot 19 (0-based): the 20th good
    attach_append = { 118, 119 },          -- Metal Breaker, Mimic Breaker after the 12 retail goods
  },

  -- DailyShopItem.cs:1-15 shared lists
  daily_lists = {
    gems = { 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106 },
    usefulItems = { 132, 133, 134, 135, 150, 154 },
  },

  -- DailyShopItem.cs:79-114 RerollDailyRotation: index = currentInGameDay % 5; each slot picks
  -- rnd.Next(0, pool.Length) from pools[index] and writes it to read_addr (DS:83-109).
  -- DailyShopItem.cs:119-127 SetDailyItemsToShop copies read_addr -> write_addr.
  daily_rotation = {
    period = 5,
    index = "currentInGameDay % 5",
    slots = {
    gaffer = { write_addr = 0x20292046, read_addr = 0x21CE447C,  -- DailyShopItem.cs:97
      pools = {
    [0] = { 181, 181, 224 },  -- gafferDay1
    [1] = { 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106 },  -- gafferDay2
    [2] = { 197, 199 },  -- gafferDay3
    [3] = { 132, 133, 134, 135, 150, 154 },  -- gafferDay4
    [4] = { 259, 260, 262, 270, 290, 301, 304 },  -- gafferDay5
      },
    },
    wiseowl = { write_addr = 0x20292068, read_addr = 0x21CE447E,  -- DailyShopItem.cs:98
      pools = {
    [0] = { 186, 188, 189 },  -- wiseowlDay1
    [1] = { 132, 133, 134, 135, 150, 154 },  -- wiseowlDay2
    [2] = { 264, 270, 283, 284, 286, 291, 301, 303, 304, 316, 321, 328 },  -- wiseowlDay3
    [3] = { 181, 181, 225 },  -- wiseowlDay4
    [4] = { 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106 },  -- wiseowlDay5
      },
    },
    jack = { write_addr = 0x20292178, read_addr = 0x21CE4480,  -- DailyShopItem.cs:99
      pools = {
    [0] = { 261, 265, 282, 284, 286, 302, 305, 319, 327, 328, 333, 335, 343 },  -- jackDay1
    [1] = { 261, 265, 282, 284, 286, 302, 305, 319, 327, 328, 333, 335, 343 },  -- jackDay1
    [2] = { 261, 265, 282, 284, 286, 302, 305, 319, 327, 328, 333, 335, 343 },  -- jackDay1
    [3] = { 261, 265, 282, 284, 286, 302, 305, 319, 327, 328, 333, 335, 343 },  -- jackDay1
    [4] = { 261, 265, 282, 284, 286, 302, 305, 319, 327, 328, 333, 335, 343 },  -- jackDay1
      },
    },
    joker = { write_addr = 0x2029221A, read_addr = 0x21CE4482,  -- DailyShopItem.cs:100
      pools = {
    [0] = { 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106 },  -- jokerDay1
    [1] = { 186, 188, 189, 197, 199 },  -- jokerDay2
    [2] = { 132, 133, 134, 135, 150, 154 },  -- jokerDay3
    [3] = { 111, 112, 113, 114, 115, 116, 117, 118, 119, 120 },  -- jokerDay4
    [4] = { 181 },  -- jokerDay5
      },
    },
    brooke = { write_addr = 0x202921A8, read_addr = 0x21CE4484,  -- DailyShopItem.cs:101
      pools = {
    [0] = { 132, 133, 134, 135, 150 },  -- brookeDay1
    [1] = { 263, 272, 282, 288, 293, 306, 318, 334, 337, 344, 349, 350, 359 },  -- brookeDay2
    [2] = { 181, 181, 228 },  -- brookeDay3
    [3] = { 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106 },  -- brookeDay4
    [4] = { 169, 186, 188, 189, 193, 197, 199 },  -- brookeDay5
      },
    },
    ledan = { write_addr = 0x202921CE, read_addr = 0x21CE4486,  -- DailyShopItem.cs:102
      pools = {
    [0] = { 181, 181, 229 },  -- ledanDay1
    [1] = { 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106 },  -- ledanDay2
    [2] = { 118, 119 },  -- ledanDay3
    [3] = { 132, 133, 134, 135, 150, 154 },  -- ledanDay4
    [4] = { 272, 288, 281, 307, 322, 334, 344, 351, 352, 353 },  -- ledanDay5
      },
    },
    fairyking = { write_addr = 0x202921EC, read_addr = 0x21CE4488,  -- DailyShopItem.cs:103
      pools = {
    [0] = { 274, 281, 285, 292, 294, 308, 322, 336, 338, 339, 354, 360, 368, 375 },  -- fairykingDay1
    [1] = { 181, 181, 230 },  -- fairykingDay2
    [2] = { 169, 186, 187, 188, 189, 193, 197, 199 },  -- fairykingDay3
    [3] = { 132, 133, 134, 135, 150, 154 },  -- fairykingDay4
    [4] = { 181, 181, 230 },  -- fairykingDay2
      },
    },
    },
  },

  -- DailyShopItem.cs:129-133 Fairy King Crystal Eyeball rule (applies when ReadByte(0x21CE4464) != 0)
  fairy_king_crystal_eyeball = {
    condition_addr = 0x21CE4464, condition = "!= 0",
    item_addr = 0x202921EE, item = 231,
    price_addr = 0x20291DD8, price = 5000,
  },

  -- TownCharacter.cs:112 Hardening Powder price (Hardening Powder item id 172)
  hardening_powder = { item = 172, addr = 0x20291CEE, price = 1 },
  -- TownCharacter.cs:118 Matador fishing cost
  matador_fishing_cost = { addr = 0x20292A3E, cost = 2000 },
}
