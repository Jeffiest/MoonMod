-- Dungeon data transcribed from SideQuestManager.cs, Dungeon.cs, CheatCodes.cs (C# authoritative).
-- Dungeon ids: 0 Divine Beast Cave, 1 Wise Owl, 2 Shipwreck, 3 Sun & Moon, 4 Moon Sea, 5 Gallery of Time, 6 Demon Shaft.
E.data.dungeons = {
  -- SideQuestManager.cs:7 dungeonNames
  names = { [0] = "Divine Beast Cave", [1] = "Wise Owl Forest", [2] = "Shipwreck", [3] = "Sun & Moon Temple", [4] = "Moon Sea", [5] = "Gallery of Time", [6] = "Demon Shaft" },
  -- Dungeon.cs:379-386 summary comments (differ from SideQuestManager.cs:7 for ids 1 and 3-5; both kept)
  names_dungeon_cs = { [0] = "Divine Beast Cave", [1] = "Wise Owl", [2] = "Shipwreck", [3] = "Sun&Moon", [4] = "Moon Sea", [5] = "Gallery", [6] = "Demon Shaft" },

  -- Dungeon.cs:451-482 GetDungeonEventFloors
  event_floors = {
    [0] = { 3, 7, 14 }, [1] = { 8, 16 }, [2] = { 8, 17 }, [3] = { 8, 17 },
    [4] = { 7, 14 }, [5] = { 24 }, [6] = { 99 },
  },

  -- Dungeon.cs:388-419 GetDungeonGateKey (item ids from Items.cs)
  gate_keys = {
    [0] = { 195 },                                   -- Items.dranscrest
    [1] = { 196, 198, 205 },  -- shinystone, redberry, pointychestnut
    [2] = { 201 },
    [3] = { 202 },
    [4] = { 203 },
    [5] = { 204 },
    [6] = { 206 },
  },

  -- Dungeon.cs:421-449 GetDungeonBackFloorKey. Default (other dungeon) = byte.MaxValue = 255.
  backfloor_keys = {
    [0] = 224, [1] = 225, [2] = 226,
    [3] = 228, [4] = 229, [5] = 230,
    [6] = 231,
  },
  backfloor_key_default = 255,

  -- CheatCodes.cs:243-272 UnlockFloors: save-byte address and the floor value written
  unlock_floors = {
    [0] = { addr = 0x21CDD80B, floor = 14 }, [1] = { addr = 0x21CDD80C, floor = 16 },
    [2] = { addr = 0x21CDD80D, floor = 17 }, [3] = { addr = 0x21CDD80E, floor = 17 },
    [4] = { addr = 0x21CDD80F, floor = 14 }, [5] = { addr = 0x21CDD810, floor = 24 },
    [6] = { addr = 0x21CDD811, floor = 99 },
  },

  -- SideQuestManager.cs:8-31 monster-quest enemy names and enemy ids, plus fish tables (fish id key at SideQuestManager.cs:19).
  DBCEnemies = { "Master Jackets", "Dashers", "Mimics", "Dragons" },  -- SideQuestManager.cs:8
  WOFEnemies = { "Fliflis", "Earth Diggers", "Mimics", "Werewolves" },  -- SideQuestManager.cs:9
  ShipwreckEnemies = { "Gunnys", "Gyons", "Mimics", "Pirate´s Chariots" },  -- SideQuestManager.cs:10
  SMEnemies = { "Golems", "Dunes", "Mimics", "Blue Dragons" },  -- SideQuestManager.cs:11
  MoonSeaEnemies = { "Moon Diggers", "Space Gyons", "Mimics", "Crescent Barons" },  -- SideQuestManager.cs:12
  GOFEnemies = { "Rash Dashers", "Jokers", "Mimics", "Alexanders" },  -- SideQuestManager.cs:13
  NorunePondFish = { "Nilers", "Gummies", "Nonkies", "Gobblers" },  -- SideQuestManager.cs:14
  MatatakiPondFish = { "Baku Bakus", "Gobblers", "Tartons", "Umadakaras" },  -- SideQuestManager.cs:15
  MatatakiWaterfallFish = { "Baku Bakus", "Nonkies", "Gummies", "Mardan Garayan", "Baron Garayan" },  -- SideQuestManager.cs:16
  QueensSeaFish = { "Bobos", "Kajis", "Piccolys", "Bons", "Hamahamas" },  -- SideQuestManager.cs:17
  MuskaOasisFish = { "Negies", "Dens", "Heelas", "Mardan Garayans", "Baron Garayan" },  -- SideQuestManager.cs:18
  alliesChar = { "Ť", "Ӿ", "Ʊ", "Ʀ", "Ų", "Ō" },  -- SideQuestManager.cs:20
  DBCEnemyIDs = { 1, 6, 35, 59 },  -- SideQuestManager.cs:21
  WOFEnemyIDs = { 8, 12, 79, 7 },  -- SideQuestManager.cs:22
  ShipwreckEnemyIDs = { 23, 24, 81, 25 },  -- SideQuestManager.cs:23
  SMEnemyIDs = { 30, 32, 37, 73 },  -- SideQuestManager.cs:24
  MoonSeaEnemyIDs = { 66, 72, 39, 76 },  -- SideQuestManager.cs:25
  GOFEnemyIDs = { 63, 48, 83, 43 },  -- SideQuestManager.cs:26
  NorunePondFishIDs = { 7, 6, 2, 1 },  -- SideQuestManager.cs:27
  MatatakiPondFishIDs = { 4, 1, 10, 9 },  -- SideQuestManager.cs:28
  MatatakiWaterfallFishIDs = { 4, 2, 6, 5, 17 },  -- SideQuestManager.cs:29
  QueensSeaFishIDs = { 0, 3, 11, 12, 13 },  -- SideQuestManager.cs:30
  MuskaOasisFishIDs = { 14, 15, 16, 5, 17 },  -- SideQuestManager.cs:31
}
