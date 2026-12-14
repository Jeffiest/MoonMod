-- Champion (mini boss) rules transcribed from MiniBoss.cs, Dungeon.cs and Enemies.cs.
-- Values copied exactly from C#; C# is authoritative.
E.data.champion = {
  -- MiniBoss.cs:12-25 constants
  scale_offset = 0x3510,            -- MiniBoss.cs:15 scaleOffset (per-enemy stride for the size floats)
  scale_size = 1.5,                 -- MiniBoss.cs:19 scaleSize (width, height, depth)
  var_offset = 0x190,               -- MiniBoss.cs:18 varOffset (per-enemy stride)
  hp_mult = 3,                      -- MiniBoss.cs:20 enemyHPMult (HP and MaxHP = base * 3)
  abs_mult = 3,                     -- MiniBoss.cs:21 enemyABSMult (ABS = base * 3)
  item_resist_percent = 10,         -- MiniBoss.cs:22 enemyItemResistMulti, written as 10 (%)
  gold_mult = 3,                    -- MiniBoss.cs:23 enemyGoldMult (minGoldDrop = base * 3)
  drop_chance = 100,                -- MiniBoss.cs:24 enemyDropChance (0-100)
  stamina_timer = 79,               -- MiniBoss.cs:25 staminaTimer (byte written at stamina base + var_offset*n + 0x2)
  anger_frames_max = 36000,         -- the engine's entities.set_stats anger_frames limit (frames); stands in for 79 * 65536 ("angry for good")
  stamina_write_offset = 0x2,       -- MiniBoss.cs:106
  -- Dungeon.cs:1243-1257 CheckMiniBossStamina
  stamina_floor = { if_below = 60, set_to = 60000 },  -- Dungeon.cs:1247-1249 (int read at base + 0x190*n)
  backfloor_clears_roll = true,     -- Dungeon.cs:1253-1256 (backfloor flag != 0 -> miniBossRolled = false)

  -- Spawn gate: MiniBoss.cs:45-48, rnd.Next(100) <= 30 (31 of 100). skipFirstRoll bypasses it (used on retries).
  spawn_roll = { range = 100, op = "<=", value = 30 },
  -- Dungeon.cs:614-617 DoMinibossSpawn is started only when numNormalEnemies > 3 (normal ids counted per floor).
  min_normal_enemies = { op = ">", value = 3 },
  -- Re-roll rules (MiniBoss.cs:59-82, 150, 153): enemy id 0 -> retry; flying (flying set below) -> retry.
  retry_on_id_zero = true,
  retry_on_flying = true,
  -- Key relocation (MiniBoss.cs:69-89): if the chosen enemy holds the dungeon gate key
  -- (Dungeon.GetDungeonGateKey), the key is moved to a new random enemy; the re-roll loop
  -- (MiniBoss.cs:80-82) is written as a do/while, copied literally from C#.
  -- Enemy stat changes (MiniBoss.cs:92-105) use the base values read from the chosen enemy.

  -- Item roll for the champion (MiniBoss.cs:113-143). Each branch draws a fresh rnd.Next(100).
  item_roll = {
    -- MiniBoss.cs:114 : backfloor key (Dungeon.GetDungeonBackFloorKey(dungeon)) when roll < 35
    backfloor_key = { range = 100, op = "<", value = 35 },
    -- MiniBoss.cs:124 : else weapon from CustomChests.GetDungeonWeaponsTable(dungeon, floor) when roll < 15
    weapon = { range = 100, op = "<", value = 15 },
    -- MiniBoss.cs:131 : else attachment when roll < 50
    attachment = { range = 100, op = "<", value = 50, lucky = { range = 100, op = "<", value = 30 } },
    -- MiniBoss.cs:138-143 : else item (default branch)
    item = { lucky = { range = 100, op = "<", value = 30 } },
  },
  -- MiniBoss.cs:35-36 item lists (lucky / unlucky), duplicates kept
  attachments_lucky = { 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106 },   -- MiniBoss.cs:31 Gems
  attachments_unlucky = { 81, 82, 83, 84, 85, 91, 92, 93, 94, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120 },  -- MiniBoss.cs:32-34 Elements, Stats, Anti-Stats
  items_lucky = { 150, 178, 235 },       -- MiniBoss.cs:35 Stam Pot + Feather + PP
  items_unlucky = { 132, 133, 134, 135 }, -- MiniBoss.cs:36 Amulets

  -- Enemies.cs:194-283 enemiesNormal (id -> name). Keys are the normal-enemy id set.
  normal_enemy_ids = {
    [1] = "Master Jacket",
    [3] = "Skeleton Soldier",
    [5] = "Statue",
    [6] = "Dasher",
    [7] = "Werewolf",
    [8] = "Fli Fli",
    [10] = "Halloween",
    [11] = "Cannibal Plant",
    [12] = "Earth Digger",
    [14] = "Sunday",
    [15] = "Monday",
    [16] = "Tuesday",
    [17] = "Wednesday",
    [18] = "Thursday",
    [19] = "Friday",
    [20] = "Saturday",
    [23] = "Gunny",
    [24] = "Gyon",
    [25] = "Pirate's Chariot",
    [26] = "Auntie Medu",
    [27] = "Captain",
    [28] = "Corcea",
    [30] = "Golem",
    [31] = "Mr. Blare",
    [32] = "Dune",
    [33] = "Titan",
    [34] = "King Mimic (Divine Beast Cave)",
    [35] = "Mimic (Divine Beast Cave)",
    [36] = "King Mimic (Sun & Moon Temple)",
    [37] = "Mimic (Sun & Moon Temple)",
    [38] = "King Mimic (Moon Sea)",
    [39] = "Mimic (Moon Sea)",
    [40] = "Arthur",
    [43] = "Alexander",
    [44] = "Heart",
    [45] = "Club",
    [46] = "Diamond",
    [47] = "Spade",
    [48] = "Joker",
    [49] = "Bomber Head",
    [50] = "Mummy",
    [52] = "Curse Dancer",
    [54] = "Killer Snake",
    [55] = "Living Armor",
    [56] = "White Fang",
    [57] = "Moon Bug",
    [59] = "Dragon",
    [62] = "Hell Pockle",
    [63] = "Rash Dasher",
    [64] = "Steel Giant",
    [65] = "Blizzard",
    [66] = "Moon Digger",
    [67] = "Dark Flower",
    [68] = "Cursed Rose",
    [69] = "Billy",
    [70] = "Vulcan",
    [71] = "Crabby Hermit",
    [72] = "Space Gyon",
    [73] = "Blue Dragon",
    [74] = "Black Dragon",
    [75] = "Mask of Prajna",
    [76] = "Crescent Baron",
    [77] = "Rockanoff",
    [78] = "King Mimic (Wise Owl)",
    [79] = "Mimic (Wise Owl)",
    [80] = "King Mimic (Shipwreck)",
    [81] = "Mimic (Shipwreck)",
    [82] = "King Mimic (Gallery of Time)",
    [83] = "Mimic (Gallery of Time)",
    [85] = "Sam",
    [301] = "Yammich",
    [303] = "Statue Dog",
    [304] = "Opar",
    [305] = "Haley Holey",
    [306] = "King Prickly",
    [308] = "Nikapous",
    [309] = "Mimic (Demon Shaft)",
    [310] = "King Mimic (Demon Shaft)",
    [311] = "Gemron (Fire)",
    [312] = "Gemron (Ice)",
    [313] = "Gemron (Thunder)",
    [314] = "Gemron (Wind)",
    [315] = "Gemron (Holy)",
    [316] = "Bishop Q",
    [317] = "Gacious",
    [318] = "Silver Gear",
    [319] = "Horn Head",
  },
  -- Enemies.cs:285-297 enemiesFlying. Exclusion set for champion selection (MiniBoss.cs:28, 63).
  flying_enemy_ids = {
    [9] = "Hornet",
    [21] = "Witch Hellza",
    [22] = "Witch Illza",
    [42] = "Ghost",
    [51] = "Lich",
    [58] = "Phantom",
    [60] = "Cave Bat",
    [61] = "Evil Bat",
    [90] = "Gol",
    [91] = "Sil",
  },
  -- Enemies.cs:320-333 enemiesBoss (id -> name). Boss id set.
  boss_enemy_ids = {
    [84] = "Ice Arrow",
    [112] = "Dran",
    [113] = "Ice Queen",
    [114] = "Master Utan",
    [115] = "King's Curse",
    [116] = "Minotaur Joe",
    [117] = "Dark Genie",
    [119] = "Right Hand",
    [120] = "Left Hand",
    [121] = "Wine Keg",
    [221] = "Black Knight",
  },
}
