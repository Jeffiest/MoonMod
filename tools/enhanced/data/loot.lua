-- Loot tables transcribed from CustomChests.cs (C# is authoritative).
-- Values are copied exactly; duplicate ids are weights and are kept.
-- Generated values: CC:<line> cites the C# line of the array declaration.
-- Dungeon ids: 0 DBC, 1 Wise Owl, 2 Shipwreck, 3 Sun & Moon, 4 Moon Sea, 5 Gallery of Time, 6 Demon Shaft.
-- Global static state note: clownCommonSmallTable and demonshaftItems are mutated at runtime
-- by ChestRandomizer; the values here are the declared initial values.
E.data.chest_items = {
  -- CC:12 dbcFirstHalfItems: dungeon 0 (DBC) floor <= 8 (CC:147-149)
  dbcFirstHalfItems = {
      145, 146, 147, 148, 148, 155, 149, 159, 181, 178, 150, 151, 151, 224, 199, 197, 186, 187, 188, 189,
      190, 152, 153, 177, 177, 177, 174, 224, 155, 175, 177, 175, 174, 91, 92, 93, 94, 81, 82, 83,
      84, 85, 112, 117, 114, 224, 135, 161, 162, 163, 164, 165, 166, 167, 168, 169, 170,
    },
  -- CC:13 dbcSecondfHalfItems: dungeon 0 (DBC) floor > 8 (CC:158-160)
  dbcSecondfHalfItems = {
      145, 146, 147, 148, 148, 155, 149, 159, 181, 178, 150, 151, 151, 224, 199, 197, 186, 187, 188, 189,
      190, 152, 153, 177, 177, 224, 174, 176, 155, 175, 91, 92, 93, 94, 81, 82, 83, 84, 85, 111,
      119, 120, 224, 135, 161, 162, 163, 164, 165, 166, 167, 168, 169, 170,
    },
  -- CC:14 wiseowlFirstHalfItems: dungeon 1 (Wise Owl) floor <= 9 (CC:178-181)
  wiseowlFirstHalfItems = {
      177, 177, 175, 176, 174, 181, 178, 148, 155, 149, 145, 146, 147, 159, 199, 197, 186, 187, 188, 189,
      190, 161, 162, 163, 164, 165, 91, 92, 93, 94, 81, 82, 83, 84, 85, 160, 160, 225, 225, 150,
      178, 225, 225, 225, 225, 150, 151, 151, 152, 153, 154, 132, 133, 134, 135, 235, 166, 167, 168, 169,
      170, 148,
    },
  -- CC:15 wiseowlSecondHalfItems: dungeon 1 (Wise Owl) floor > 9 (CC:190-193)
  wiseowlSecondHalfItems = {
      177, 177, 175, 176, 174, 181, 178, 148, 155, 149, 145, 146, 147, 159, 199, 197, 186, 187, 188, 189,
      190, 161, 162, 163, 164, 165, 91, 92, 93, 94, 81, 82, 83, 84, 85, 150, 178, 225, 225, 225,
      225, 150, 151, 151, 152, 153, 154, 132, 133, 134, 135, 235, 166, 167, 168, 169, 170, 148,
    },
  -- CC:16 shipwreckFirstHalfItems: dungeon 2 (Shipwreck) floor <= 9 (CC:210-213)
  shipwreckFirstHalfItems = {
      177, 177, 175, 176, 174, 178, 181, 235, 148, 155, 149, 145, 146, 147, 159, 150, 151, 151, 152, 153,
      166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91,
      92, 93, 94, 81, 82, 83, 84, 85, 226, 226, 245, 132, 133, 134, 135, 148,
    },
  -- CC:17 shipwreckSecondHalfItems: dungeon 2 (Shipwreck) floor > 9 (CC:222-225)
  shipwreckSecondHalfItems = {
      177, 177, 175, 176, 174, 178, 181, 235, 148, 155, 149, 145, 146, 147, 159, 150, 151, 151, 152, 153,
      166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91,
      92, 93, 94, 81, 82, 83, 84, 85, 226, 226, 245, 132, 133, 134, 135, 148,
    },
  -- CC:18 sunmoonFirstHalfItems: dungeon 3 (Sun & Moon) floor <= 9 (CC:242-245)
  sunmoonFirstHalfItems = {
      177, 177, 175, 176, 174, 181, 178, 235, 228, 155, 149, 145, 146, 147, 159, 150, 151, 228, 152, 153,
      166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91,
      92, 93, 94, 81, 82, 83, 84, 85, 228, 132, 133, 134, 135,
    },
  -- CC:19 sunmoonSecondHalfItems: dungeon 3 (Sun & Moon) floor > 9 (CC:254-257)
  sunmoonSecondHalfItems = {
      177, 177, 175, 176, 174, 181, 178, 235, 228, 155, 149, 145, 146, 147, 159, 150, 151, 228, 152, 153,
      166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91,
      92, 93, 94, 81, 82, 83, 84, 85, 228, 132, 133, 134, 135,
    },
  -- CC:20 moonseaFirstHalfItems: dungeon 4 (Moon Sea) floor <= 8 (CC:274-277)
  moonseaFirstHalfItems = {
      177, 177, 175, 176, 174, 181, 178, 235, 229, 155, 149, 145, 146, 147, 159, 150, 151, 229, 152, 153,
      166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91,
      92, 93, 94, 81, 82, 83, 84, 85, 229, 132, 133, 134, 135,
    },
  -- CC:21 moonseaSecondHalfItems: dungeon 4 (Moon Sea) floor > 8 (CC:286-289)
  moonseaSecondHalfItems = {
      177, 177, 175, 176, 174, 181, 178, 235, 229, 155, 149, 145, 146, 147, 159, 150, 151, 229, 152, 153,
      166, 167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91,
      92, 93, 94, 81, 82, 83, 84, 85, 229, 132, 133, 134, 135,
    },
  -- CC:22 galleryItems: dungeon 5 (Gallery of Time), all floors (CC:302)
  galleryItems = {
      177, 177, 175, 176, 174, 181, 178, 235, 155, 149, 145, 146, 147, 159, 150, 151, 230, 152, 153, 166,
      167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 91, 92,
      93, 94, 81, 82, 83, 84, 85, 230, 132, 133, 134, 135, 230,
    },
  -- CC:23 demonshaftItems: dungeon 6 (Demon Shaft), all floors (CC:332, 344); index 5 rewritten per floor, see chest_rules
  demonshaftItems = {
      177, 177, 175, 176, 174, 231, 178, 235, 155, 149, 145, 146, 147, 159, 150, 231, 151, 152, 153, 166,
      167, 168, 169, 170, 154, 199, 197, 193, 186, 187, 188, 189, 190, 161, 162, 163, 164, 165, 231, 231,
      231, 94, 81, 82, 83, 84, 85, 91, 132, 133, 134, 135,
    },
}

E.data.chest_weapons = {
  -- CC:25 dbcFirstHalfWeapons: dungeon 0 floor <= 8 (GetDungeonWeaponsTable CC:112; ChestRandomizer CC:150)
  dbcFirstHalfWeapons = { 259, 260, 262, 290 },
  -- CC:26 dbcSecondHalfWeapons: dungeon 0 floor > 8 (GetDungeonWeaponsTable CC:112; ChestRandomizer CC:161)
  dbcSecondHalfWeapons = { 259, 260, 262, 270, 290, 301, 304 },
  -- CC:27 wiseowlFirstHalfWeapons: dungeon 1 floor <= 9 (GetDungeonWeaponsTable CC:115; ChestRandomizer CC:181)
  wiseowlFirstHalfWeapons = { 264, 270, 283, 284, 286, 291, 301, 303, 304 },
  -- CC:28 wiseowlSecondHalfWeapons: dungeon 1 floor > 9 (GetDungeonWeaponsTable CC:115; ChestRandomizer CC:193)
  wiseowlSecondHalfWeapons = { 264, 270, 283, 284, 286, 291, 301, 303, 304, 316, 321, 328 },
  -- CC:29 shipwreckFirstHalfWeapons: dungeon 2 floor <= 9 (GetDungeonWeaponsTable CC:118; ChestRandomizer CC:213)
  shipwreckFirstHalfWeapons = { 261, 265, 282, 284, 286, 302, 305, 316, 319, 327, 328 },
  -- CC:30 shipwreckSecondHalfWeapons: dungeon 2 floor > 9 (GetDungeonWeaponsTable CC:118; ChestRandomizer CC:225)
  shipwreckSecondHalfWeapons = { 261, 265, 282, 284, 286, 302, 305, 319, 327, 328, 333, 335, 343 },
  -- CC:31 sunmoonFirstHalfWeapons: dungeon 3 floor <= 9 (GetDungeonWeaponsTable CC:121; ChestRandomizer CC:245)
  sunmoonFirstHalfWeapons = { 263, 272, 282, 288, 293, 306, 318, 334, 337, 344 },
  -- CC:32 sunmoonSecondHalfWeapons: dungeon 3 floor > 9 (GetDungeonWeaponsTable CC:121; ChestRandomizer CC:257)
  sunmoonSecondHalfWeapons = { 263, 272, 282, 288, 293, 306, 318, 334, 337, 344, 349, 350, 359 },
  -- CC:33 moonseaFirstHalfWeapons: dungeon 4 floor <= 8 (GetDungeonWeaponsTable CC:124; ChestRandomizer CC:277)
  moonseaFirstHalfWeapons = { 272, 288, 281, 307, 322, 334, 344, 351, 352, 353 },
  -- CC:34 moonseaSecondHalfWeapons: dungeon 4 floor > 8 (GetDungeonWeaponsTable CC:124; ChestRandomizer CC:289)
  moonseaSecondHalfWeapons = { 272, 288, 281, 307, 322, 334, 344, 351, 352, 353, 365, 374 },
  -- CC:35 galleryWeapons: dungeon 5 all floors (GetDungeonWeaponsTable CC:127; ChestRandomizer CC:303)
  galleryWeapons = { 274, 281, 285, 292, 294, 308, 322, 336, 338, 339, 354, 360, 368, 375 },
  -- CC:36 demonshaftWeapons: dungeon 6 all floors (GetDungeonWeaponsTable CC:130; ChestRandomizer CC:333, 345)
  demonshaftWeapons = { 276, 273, 275, 281, 285, 309, 311, 323, 325, 340, 338, 355, 359, 370, 371 },
}

-- CC:39 BackfloorItems (same list for every dungeon, CC:102-104).
E.data.backfloor_items = {
      91, 92, 93, 94, 81, 82, 83, 84, 85, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105,
      106, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 161, 162, 163, 164, 165, 150, 151, 152, 153,
      154, 132, 133, 134, 135, 235, 166, 167, 168, 169, 170, 178,
    }

-- CC:41-74 clown tables (common + per dungeon/half big and small).
E.data.clown = {
  -- CC:41 clownCommonBigTable: common big-box table, all dungeons/halves (CC:607, 669)
  clownCommonBigTable = { 148, 155, 149, 146, 147, 132, 133, 134, 135 },
  -- CC:42 clownCommonSmallTable: common small-box table; used by dungeon 0 floor <= 8 (CC:152); index 23 rewritten per dungeon, see clown.small_index23_by_dungeon
  clownCommonSmallTable = {
      91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 186, 187, 188, 189,
      190, 197, 199, 224,
    },
  -- CC:52 dbcFirstHalfClownBigWeapons: dungeon 0 floor <= 8, big box (CC:151)
  dbcFirstHalfClownBigWeapons = { 264, 270, 283, 291 },
  -- CC:53 dbcSecondHalfClownBigWeapons: dungeon 0 floor > 8, big box (CC:162)
  dbcSecondHalfClownBigWeapons = { 264, 283, 291 },
  -- CC:54 dbcSecondHalfClownSmallWeapons: dungeon 0 floor > 8, small box (CC:163)
  dbcSecondHalfClownSmallWeapons = { 303, 303 },
  -- CC:55 wiseowlFirstHalfClownBigWeapons: dungeon 1 floor <= 9, big box (CC:182)
  wiseowlFirstHalfClownBigWeapons = { 261, 265, 286 },
  -- CC:56 wiseowlFirstHalfClownSmallWeapons: dungeon 1 floor <= 9, small box (CC:183)
  wiseowlFirstHalfClownSmallWeapons = { 302, 305 },
  -- CC:57 wiseowlSecondHalfClownBigWeapons: dungeon 1 floor > 9, big box (CC:194)
  wiseowlSecondHalfClownBigWeapons = { 261, 265, 286, 319, 320, 327 },
  -- CC:58 wiseowlSecondHalfClownSmallWeapons: dungeon 1 floor > 9, small box (CC:195)
  wiseowlSecondHalfClownSmallWeapons = { 302, 305 },
  -- CC:59 shipwreckFirstHalfClownBigWeapons: dungeon 2 floor <= 9, big box (CC:214)
  shipwreckFirstHalfClownBigWeapons = { 263, 288, 293, 318, 327 },
  -- CC:60 shipwreckFirstHalfClownSmallWeapons: dungeon 2 floor <= 9, small box (CC:215)
  shipwreckFirstHalfClownSmallWeapons = { 302, 306 },
  -- CC:61 shipwreckSecondHalfClownBigWeapons: dungeon 2 floor > 9, big box (CC:226)
  shipwreckSecondHalfClownBigWeapons = { 263, 288, 293, 318, 327 },
  -- CC:62 shipwreckSecondHalfClownSmallWeapons: dungeon 2 floor > 9, small box (CC:227)
  shipwreckSecondHalfClownSmallWeapons = { 302, 306, 334, 337, 344 },
  -- CC:63 sunmoonFirstHalfClownBigWeapons: dungeon 3 floor <= 9, big box (CC:246)
  sunmoonFirstHalfClownBigWeapons = { 272, 288, 322 },
  -- CC:64 sunmoonFirstHalfClownSmallWeapons: dungeon 3 floor <= 9, small box (CC:247)
  sunmoonFirstHalfClownSmallWeapons = { 307, 334, 344 },
  -- CC:65 sunmoonSecondHalfClownBigWeapons: dungeon 3 floor > 9, big box (CC:258)
  sunmoonSecondHalfClownBigWeapons = { 272, 288, 322, 351, 352, 353 },
  -- CC:66 sunmoonSecondHalfClownSmallWeapons: dungeon 3 floor > 9, small box (CC:259)
  sunmoonSecondHalfClownSmallWeapons = { 307, 334, 344 },
  -- CC:67 moonseaFirstHalfClownBigWeapons: dungeon 4 floor <= 8, big box (CC:278)
  moonseaFirstHalfClownBigWeapons = { 274, 285, 292, 294, 323, 354, 360 },
  -- CC:68 moonseaFirstHalfClownSmallWeapons: dungeon 4 floor <= 8, small box (CC:279)
  moonseaFirstHalfClownSmallWeapons = { 308, 312, 336, 338, 339 },
  -- CC:69 moonseaSecondHalfClownBigWeapons: dungeon 4 floor > 8, big box (CC:290)
  moonseaSecondHalfClownBigWeapons = { 274, 285, 292, 294, 323, 354, 360 },
  -- CC:70 moonseaSecondHalfClownSmallWeapons: dungeon 4 floor > 8, small box (CC:291)
  moonseaSecondHalfClownSmallWeapons = { 308, 312, 336, 338, 339, 368, 375 },
  -- CC:71 galleryClownBigWeapons: dungeon 5, big box (CC:304)
  galleryClownBigWeapons = { 276, 273, 294, 285, 323, 355 },
  -- CC:72 galleryClownSmallWeapons: dungeon 5, small box (CC:305)
  galleryClownSmallWeapons = { 312, 336, 338, 339, 369, 370, 371 },
  -- CC:73 demonshaftClownBigWeapons: dungeon 6, big box (CC:334, 346)
  demonshaftClownBigWeapons = { 295, 296, 297, 324, 356, 357 },
  -- CC:74 demonshaftClownSmallWeapons: dungeon 6, small box (CC:335, 347)
  demonshaftClownSmallWeapons = { 309, 340, 341, 372, 373 },
  -- CC:143-362 and CC:579-712. Which big/small table each dungeon/half uses.
  -- Keyed by dungeon id, then half (first = floor <= max_first_floor, second = above).
  -- A nil small/big entry means the C# uses a shared table named in the comment.
  table_map = {
    [0] = { first = { big = "dbcFirstHalfClownBigWeapons", small = "clownCommonSmallTable" },
            second = { big = "dbcSecondHalfClownBigWeapons", small = "dbcSecondHalfClownSmallWeapons" } },
    [1] = { first = { big = "wiseowlFirstHalfClownBigWeapons", small = "wiseowlFirstHalfClownSmallWeapons" },
            second = { big = "wiseowlSecondHalfClownBigWeapons", small = "wiseowlSecondHalfClownSmallWeapons" } },
    [2] = { first = { big = "shipwreckFirstHalfClownBigWeapons", small = "shipwreckFirstHalfClownSmallWeapons" },
            second = { big = "shipwreckSecondHalfClownBigWeapons", small = "shipwreckSecondHalfClownSmallWeapons" } },
    [3] = { first = { big = "sunmoonFirstHalfClownBigWeapons", small = "sunmoonFirstHalfClownSmallWeapons" },
            second = { big = "sunmoonSecondHalfClownBigWeapons", small = "sunmoonSecondHalfClownSmallWeapons" } },
    [4] = { first = { big = "moonseaFirstHalfClownBigWeapons", small = "moonseaFirstHalfClownSmallWeapons" },
            second = { big = "moonseaSecondHalfClownBigWeapons", small = "moonseaSecondHalfClownSmallWeapons" } },
    [5] = { all = { big = "galleryClownBigWeapons", small = "galleryClownSmallWeapons" } },
    [6] = { all = { big = "demonshaftClownBigWeapons", small = "demonshaftClownSmallWeapons" } },
  },
  -- Clown small-table index 23 (last slot of clownCommonSmallTable, initial 224) is
  -- overwritten on each chest/floor load (CC:188, 200, 220, 232, 252, 264, 284, 296, 323).
  -- Back-floor key substitution rule: value written = that dungeon's back-floor key id.
  small_index23_by_dungeon = {
    [0] = nil,        -- not written by C# for DBC (keeps last written value; initial 224)
    [1] = 225,        -- Sundew (CC:188, 200; back-floor key of dungeon 1)
    [2] = 226,        -- Flapping Fish (CC:220, 232)
    [3] = 228,        -- Secret Path Key (CC:252, 264)
    [4] = 229,        -- Bravery Launch (CC:284, 296)
    [5] = 230,        -- Flapping Duster (CC:323)
    [6] = nil,        -- not written by C# for Demon Shaft (keeps last written value)
  },
  small_index23_initial = 224,  -- C# initial value (Tram Oil back-floor key, CC:42)
  -- Common table used when lucky roll fails (CC:605-647 front, 667-709 back floor).
  common_big_table = "clownCommonBigTable",
  common_small_table = "clownCommonSmallTable",
}

E.data.quest_chest_items = {
  -- CC:79-81 flags (itemQuestSpawn, itemQuestSpawned, itemQuestitemID) are runtime state, not data.
  -- Entries: quest item id, dungeon whose RollItemQuest call uses it, and the save byte checked.
  -- Source: CustomChests.cs:171-172 (Laura, dungeon 0), 173 (RO, dungeon 1), 243 (Phil, dungeon 2),
  -- 172 (Zabo, dungeon 3), 241 (Demon Shaft, dungeon 6).
  { item = 171, dungeon = 0, flag_addr = 0x21CE4451, call = "RollItemQuest(171)", threshold = 66, cc = "CC:170-173" },
  { item = 173, dungeon = 1, flag_addr = 0x21CE4452, call = "RollItemQuest(173)", threshold = 66, cc = "CC:202-205" },
  { item = 243, dungeon = 2, flag_addr = 0x21CE4453, call = "RollItemQuest(243)", threshold = 66, cc = "CC:234-237" },
  { item = 172, dungeon = 3, flag_addr = 0x21CE4454, call = "RollItemQuest(172)", threshold = 66, cc = "CC:266-269" },
  { item = 241, dungeon = 6, flag_addr = 0x21CE4455, call = "RollItemQuest(241, 85)", threshold = 85, cc = "CC:355-358" },
  -- RollItemQuest(id, currentItemChance = 66) (CC:714-731): roll = rnd.Next(0, 100);
  -- if roll > threshold and the save does not already contain the item, the item is
  -- armed for the next back-floor chest (itemQuestSpawn). Default threshold 66; the
  -- Demon Shaft call passes 85 as the threshold (its second argument), not as an item id.
  -- In the back-floor loop, an armed item replaces the first chest that takes the ITEM branch
  -- (not the weapon branch) (CC:522-529); it is then used up for the floor.
  default_threshold = 66,
  roll_range = 100,
  compare = ">",
}

-- chest_rules: CC:137-577 ChestRandomizer constants and rules.
E.data.chest_rules = {
  -- CC:143-362 dungeon/half selection. Floor thresholds for the first half (inclusive).
  first_half_max_floor = { [0] = 8, [1] = 9, [2] = 9, [3] = 9, [4] = 8, [5] = 11, [6] = 49 },
  -- Gallery (5): one item table for all floors; floor 11 only splits the chest addresses (CC:307).
  -- Demon Shaft (6): one item table; index 5 swap below (CC:329-352).
  item_table_by_dungeon = {
    [0] = { first = "dbcFirstHalfItems", second = "dbcSecondfHalfItems" },
    [1] = { first = "wiseowlFirstHalfItems", second = "wiseowlSecondHalfItems" },
    [2] = { first = "shipwreckFirstHalfItems", second = "shipwreckSecondHalfItems" },
    [3] = { first = "sunmoonFirstHalfItems", second = "sunmoonSecondHalfItems" },
    [4] = { first = "moonseaFirstHalfItems", second = "moonseaSecondHalfItems" },
    [5] = { all = "galleryItems" },
    [6] = { all = "demonshaftItems" },
  },
  weapon_table_by_dungeon = {  -- CC:107-135 GetDungeonWeaponsTable
    [0] = { first = "dbcFirstHalfWeapons", second = "dbcSecondHalfWeapons" },
    [1] = { first = "wiseowlFirstHalfWeapons", second = "wiseowlSecondHalfWeapons" },
    [2] = { first = "shipwreckFirstHalfWeapons", second = "shipwreckSecondHalfWeapons" },
    [3] = { first = "sunmoonFirstHalfWeapons", second = "sunmoonSecondHalfWeapons" },
    [4] = { first = "moonseaFirstHalfWeapons", second = "moonseaSecondHalfWeapons" },
    [5] = { all = "galleryWeapons" },
    [6] = { all = "demonshaftWeapons" },
  },
  -- CC:364-366: bigChestChance = 880 + 15 * dungeon   (chance out of 1000)
  big_chest_base = 880,
  big_chest_per_dungeon = 15,
  -- CC:368-372 Chronicle 2: b = b - (1000 - b), i.e. b = 2*b - 1000 (760 for dungeon 0, 940 for dungeon 6).
  chronicle2_big_chest = { op = "2*b - 1000", range = 1000 },
  chest_size_roll_range = 1000,  -- CC:440, 501: rnd.Next(1000); chestSize < bigChestChance -> item, else weapon
  trap_roll_range = 6,           -- CC:476, 550: rnd.Next(6) written to the chest
  -- Mimic skip (CC:436-438, 503-505): a chest whose stored id (ReadShort) is <= 40 is treated as a mimic and skipped.
  mimic_id_skip = { op = "<=", value = 40 },
  -- Powerup reroll (CC:447-455 front chests): item 178 is rerolled once when rnd.Next(100) < 80, only when NOT chronicle2.
  powerup_item = 178,
  powerup_reroll = { success_roll_range = 100, op = "<", value = 80, requires_not_chronicle2 = true, loop = "front chests" },
  -- Back-floor loop (CC:512-519) applies the same 178 reroll but WITHOUT the chronicle2 check.
  backfloor_powerup_reroll = { success_roll_range = 100, op = "<", value = 80, applies_regardless_of_chronicle2 = true, loop = "back-floor" },
  -- Demon Shaft index 5 of demonshaftItems (CC:331, 343): floor <= 49 -> 231 (Crystal Eyeball); else 181 (Treasure Chest Key).
  demonshaft_index5 = { index = 5, floor_max = 49, value_at_or_below = 231, value_above = 181 },
  -- Back-floor item quest substitution (CC:522-529): first back-floor chest that passes big-chest roll gets the armed item.
  -- Clown lucky roll (CC:579-586): luckyTableChance = 0 if chronicle2 else 50.
  -- Clown roll (CC:590-592): luckRoll = rnd.Next(100); luckRoll >= luckyTableChance -> lucky (big weapon table); else common table.
  clown_lucky_chance = { chronicle2 = 0, normal = 50, roll_range = 100, op = ">=" },
  -- Clown back-floor selection (CC:588): Memory.ReadByte(0x202A34B4) == 0 -> front-floor tables, else back-floor tables.
}

