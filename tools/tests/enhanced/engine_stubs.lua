-- Shared strict stand-ins for the engine additions the Enhanced mod uses (review N-11). Every check below is copied from the
-- engine adapters, field for field: the field whitelists, types, ranges, refusals and error texts. A stub that accepted any
-- argument let N-2, N-3, N-4, N-5 and the N-8 cases pass; these refuse what the engine refuses.
--
-- SOURCES (refreshed 2026-12-14 from the merged engine; refresh by re-reading the named function in the tree and diffing it against the check here):
--   fixes    src/DC_Web-combat         claude/engine-fixes 0a56654 (review fixes M1-M8 on top of engine-merged 167b5a7): ui.message_box_close {} -> {closed},
--                                      dungeons.fountain_heal_set {enabled, thirst?}, items.remove quick_slot/selected takes that slot only, typed constant ops vs
--                                      game.constants_set ordered by load, queued chests_set/circles_set dropped on another floor / title / load (tagged with the floor),
--                                      ChronicleSessionReset (message box, weapon runtime, queued edits cleared on title return and save load).
--   merged   src/DC_Web-combat         claude/engine-merged 167b5a7   port/src/moonmod/{chronicle_adapter,engine_ops_moonmod,lua_runtime,audio_api}.cpp,
--                                                                  include/moonmod/combat_formula.hpp, game/memorycardaccess.cpp (save events)
--   It holds the three earlier branches, whose checks this file was first copied from (and whose numbers stay valid):
--     shipped  src/DC_Web                c9b0306
--     combat   (DC_Web-combat 7dfb235)  QueryEntities, SetEntityStats, SetEntityScale, AddMonsterStatus, DamageCombatEnemy, TintMonster, DamageNumber,
--                                        SetOrbDamage, SetChests, SetCircles, GetCircles, SetClownRewards, GetChests, LimitZone, LeaveDungeon,
--                                        ReturnToTitle, SetDeepestFloor, SetFountainHeal, SetBoneDoorRule, SetBattleBgmRule, GetPadWord,
--                                        OpenMessageBox, GetPlayerState, ReadFloorEditHead, game.* events
--     items    (DC_Web-items a5f2fb0)    engine_ops_moonmod.cpp (fov, se_mute, caps, constants, definition_set, attachments, storage, element_set,
--                                        weapon_runtime), SetShopPrice 0..65535, SetEntityScale 0.05, weapons.stats_set level, definition_set hole,
--                                        best_elem / active_element, player_distance, game.save.* events (MoonModNoteSave: "auto" for the autosave)
--     town     (DC_Web-town 5289a43)     TalkOverrideSet, TalkOptionAdd, TownMenuRuleSet, TownAllyRulesSet, ClockAreasSet, FishingPointsAdd,
--                                        FishingWeightsSet (also fishing.points_multiplier_set), FishingVisibleSet, FishingBiteDistanceSet,
--                                        TownBgmSilentEndSet, game.npc.* events, world.get game_cleared
-- Changed by the merged branch (found when this file was regenerated): entities.set_stats refuses a bad item_resist / gold_drop_chance / anger_frames
-- / poison on its own (reported in `refused`, the rest of the call applies) and anger_frames is the raw word 0..2147483647; the floor edits
-- (chests_set, circles_set) refuse an empty list and take up to 160 chests; xiao_fp_height, town_bgm_start_hour and fishing_bite_radius are one
-- storage whether set with game.constants_set or with party.town_ally_rules_set / world.town_bgm_silent_end_set / fishing.bite_distance_set;
-- trap_money_multiplier wins over funds_circle_multiplier; dungeons.battle_bgm_rule_set exists; entities.query{all=true} skips empty slots.
-- The numbers below are the engine's. If an engine branch changes a range, change it here and let the tests tell what breaks.
--
-- How the Lua reaches the engine matters and is modelled (lua_runtime.cpp ReadApiJson): the arguments arrive as an array; a
-- Lua integer is a JSON integer, a Lua float (79.0, 0.5 * 2) is a JSON float and fails every "integer" check; an EMPTY table
-- arrives as an empty OBJECT, so `ids = {}` is "not a list"; a table with integer keys is a list.
--
-- Use:
--   Stubs.attach(fake)               done by Fake.new: every fake:define_op(path, fn) whose path has a check below runs that check first
--                                    and returns nil, {code, message} like the engine, so a test's own behaviour can never accept
--                                    what the engine refuses.
--   fake:engine_ops(paths, hooks)    installs the default stub of each op (paths = list, or "all"); a path already defined is left
--                                    alone. hooks[path] = function(args, result): runs after the check, may return another result.
--   fake.engine                      the state the defaults keep (talk overrides, option rules, caps, constants, ...).
--   fake.engine.talk(area, npc, ...) and fake:emit("game.npc.talk" / "game.npc.option") run the engine's talk model (sticky
--                                    overrides, once, the talk's own override from a handler, one option rule per area and label).

local Stubs = {}

Stubs.sources = {
  merged = "claude/engine-fixes 0a56654",
  earlier = "claude/engine-merged 167b5a7",
  shipped = "c9b0306",
}

-- Argument helpers (the engine's JSON view of Lua values) -----------------------------------------------------------------------
local function is_obj(t)
  if type(t) ~= "table" then return false end
  return next(t) == nil or t[1] == nil
end
local function is_arr(t) return type(t) == "table" and t[1] ~= nil end
local function is_int(v) return math.type(v) == "integer" end
local function is_num(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function int_in(v, lo, hi) return is_int(v) and v >= lo and v <= hi end
local function num_in(v, lo, hi) return is_num(v) and v >= lo and v <= hi end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end
local function invalid(msg) return "invalid_argument", msg end
local function failed(msg) return "failed", msg end

-- first field of a that is not in allowed (a set), or nil
local function unknown_field(a, allowed)
  local bad
  for k in pairs(a) do
    if not allowed[k] and (bad == nil or tostring(k) < tostring(bad)) then bad = k end
  end
  return bad
end
local function set_of(...) local s = {}; for _, k in ipairs({...}) do s[k] = true end; return s end

-- the argument shapes of the engine: one object (ReadObject / args.size() == 1 && args[0].is_object())
local function one_object(nargs, a, allowed, usage)
  if nargs ~= 1 or not is_obj(a) then return invalid(usage or "expected one object argument") end
  if allowed then
    local bad = unknown_field(a, allowed)
    if bad then return invalid("unsupported field: " .. tostring(bad)) end
  end
end
-- NoArguments(): none, or one empty object
local function no_arguments(path) return function(nargs, a)
  if not (nargs == 0 or (nargs == 1 and is_obj(a) and next(a) == nil)) then return invalid(path .. " takes no arguments") end
end end
-- "!args.empty()": none at all (an empty table is one argument)
local function none_at_all(path) return function(nargs)
  if nargs ~= 0 then return invalid(path .. " takes no arguments") end
end end

-- a chronicle item / weapon / dungeon id read as a number
local function item_number(v, lo, hi)
  if is_int(v) then return v >= lo and v <= hi and v or nil end
  if type(v) == "string" then
    local n = v:match("^chronicle:item:(%d+)$")
    if n and #n <= 4 then n = tonumber(n); return n >= lo and n <= hi and n or nil end
  end
  return nil
end
local function weapon_number(v)
  if is_int(v) then return v end
  if type(v) == "string" then local n = v:match("^chronicle:weapon:(%d+)$"); return n and tonumber(n) end
  if type(v) == "table" then return weapon_number(v.id) end
end

-- Monster handle: "chronicle:monster:<slot>:<generation>" (ReadMonsterHandle). A bad one is Invalid in set_stats / scale_set /
-- status_add / damage, Failed in tint / damage_number (LiveMonster).
local function monster_handle(v)
  if type(v) ~= "string" then return nil end
  local s, g = v:match("^chronicle:monster:(%d+):(%d+)$")
  if s then return tonumber(s), tonumber(g) end
  s = v:match("^chronicle:monster%-slot:(%d+)$")
  if s then return tonumber(s), nil end
end

local ITEM_ATTACH_START, ITEM_DUNGEON_START, ITEM_WEAPON_START, ITEM_WEAPON_END = 81, 132, 257, 377
local DNG_BOX_MAX = 160          -- dungeonmap.hpp (PORT build: the chests of a floor)

-- The checks -------------------------------------------------------------------------------------------------------------------
-- C[path](nargs, a, ...) -> nil when the engine accepts, else code, message.
local C = {}
Stubs.checks = C

-- ITEMS engine_ops_moonmod.cpp ---------------------------------------------------------------------------------------------
C["render.fov_scale_set"] = function(n, a)
  local c, m = one_object(n, a, set_of("scale"), "expected one object argument (expected {scale = 0.5..2})")
  if c then return c, m end
  if not num_in(a.scale, 0.5, 2.0) then return invalid("scale must be a number from 0.5 to 2") end
end
C["render.fov_scale_clear"] = none_at_all("render.fov_scale_clear")      -- ClearFovScale: !args.empty() is refused: no `{}`

local SE_GROUPS = set_of("low_weapon_hp_beep", "attack_voices", "battle_bgm")
C["audio.se_mute_set"] = function(n, a)
  local c, m = one_object(n, a, set_of("ids", "group", "groups"),
    "expected one object argument (expected {ids = {se ids}?, group = name?, groups = {names}?}; groups: low_weapon_hp_beep, attack_voices, battle_bgm)")
  if c then return c, m end
  local names = 0
  if a.ids ~= nil then
    if not is_arr(a.ids) or #a.ids > 512 then return invalid("ids must be a list of at most 512 sound-effect numbers") end
    for _, id in ipairs(a.ids) do
      if not int_in(id, 0, 4095) then return invalid("each id must be a sound-effect number from 0 to 4095") end
    end
  end
  if a.group ~= nil then
    if type(a.group) ~= "string" then return invalid("group must be a name") end
    names = names + 1
    if not SE_GROUPS[a.group] then return invalid("unknown group '" .. a.group .. "' (low_weapon_hp_beep, attack_voices, battle_bgm)") end
  end
  if a.groups ~= nil then
    if not is_arr(a.groups) then return invalid("groups must be a list of names") end
    for _, g in ipairs(a.groups) do
      if type(g) ~= "string" then return invalid("groups must be a list of names") end
      names = names + 1
      if not SE_GROUPS[g] then return invalid("unknown group '" .. g .. "' (low_weapon_hp_beep, attack_voices, battle_bgm)") end
    end
  end
  local has_ids = a.ids ~= nil and #a.ids > 0
  if not has_ids and names == 0 then return invalid("give ids, a group or groups") end
end
C["audio.se_mute_clear"] = no_arguments("audio.se_mute_clear")

C["player.caps_set"] = function(n, a)
  local c, m = one_object(n, a, set_of("max_hp_cap", "thirst_cap", "defense_cap"),
    "expected one object argument (expected {max_hp_cap = 1..999, thirst_cap = 90..500, defense_cap = 1..999})")
  if c then return c, m end
  if a.max_hp_cap ~= nil and not int_in(a.max_hp_cap, 1, 999) then return invalid("max_hp_cap must be an integer from 1 to 999") end
  if a.thirst_cap ~= nil and not num_in(a.thirst_cap, 90, 500) then return invalid("thirst_cap must be a number from 90 to 500") end
  if a.defense_cap ~= nil and not int_in(a.defense_cap, 1, 999) then return invalid("defense_cap must be an integer from 1 to 999") end
  if a.max_hp_cap == nil and a.thirst_cap == nil and a.defense_cap == nil then return invalid("give at least one cap") end
end
C["player.caps_clear"] = none_at_all("player.caps_clear")                -- ClearCaps: no `{}` either

-- game.constants_set: the keys the engine binds, with their ranges. Others are ignored (listed in the result), not refused.
local CONSTANT_RANGES = {
  lamb_wolf_threshold = {0, 1}, lamb_human_threshold = {0, 1}, funds_circle_multiplier = {1, 10}, trap_money_multiplier = {0, 10},
  town_bgm_start_hour = {4, 23}, fishing_bite_radius = {0.1, 20}, xiao_fp_height = {0, 40},
}
Stubs.constant_ranges = CONSTANT_RANGES
C["game.constants_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) then return invalid("expected one object of constants") end
  for k, v in pairs(a) do
    local r = CONSTANT_RANGES[k]
    if r and not num_in(v, r[1], r[2]) then return invalid(k .. " must be a number from " .. r[1] .. " to " .. r[2]) end
  end
  if next(a) == nil then return invalid("give at least one constant") end
end
C["game.constants_clear"] = no_arguments("game.constants_clear")

C["items.definition_set"] = function(n, a)
  local c, m = one_object(n, a, set_of("id", "equippable", "stackable", "active_slot", "discardable", "sort"),
    "expected one object argument (expected {id, equippable?, stackable?, active_slot?, discardable?, sort? = 0..8})")
  if c then return c, m end
  if a.id == nil or not item_number(a.id, ITEM_ATTACH_START, ITEM_WEAPON_START) then
    return invalid("id must be a built-in item number or chronicle:item:<number>")
  end
  for _, k in ipairs({"equippable", "stackable", "active_slot", "discardable"}) do
    if a[k] ~= nil and type(a[k]) ~= "boolean" then return invalid(k .. " must be a boolean") end
  end
  if a.sort ~= nil and not int_in(a.sort, 0, 8) then return invalid("sort must be an integer from 0 to 8") end
  if a.sort ~= nil and a.active_slot ~= nil then return invalid("give sort or active_slot, not both") end
end

local ATTACH_STATS = set_of("attack", "endurance", "speed", "magic")
local ATTACH_ELEMS = set_of("fire", "ice", "thunder", "wind", "holy")
local ATTACH_SLAYERS = set_of("dino", "undead", "sea", "stone", "plant", "beast", "sky", "metal", "mimic", "mage")
C["items.attachment_give"] = function(n, a)
  local c, m = one_object(n, a, set_of("id", "stats", "bytes", "sphere_weapon_no", "sphere_flags", "sphere_level"),
    "expected one object argument (expected {id = 81..131, stats = {...} or bytes = {32 record bytes}})")
  if c then return c, m end
  local no = a.id ~= nil and item_number(a.id, ITEM_ATTACH_START, ITEM_WEAPON_START)
  if not no or no >= ITEM_DUNGEON_START then return invalid("id must be an attachment item number from 81 to 131") end
  if (a.stats ~= nil) == (a.bytes ~= nil) then return invalid("give stats or bytes") end
  if a.bytes ~= nil then
    if not is_arr(a.bytes) or #a.bytes ~= 32 or count(a.bytes) ~= 32 then return invalid("bytes must be a list of 32 integers from 0 to 255") end
    for i = 1, 32 do
      if not int_in(a.bytes[i], 0, 255) then return invalid("bytes must be a list of 32 integers from 0 to 255") end
    end
  else
    if not is_obj(a.stats) then return invalid("stats must be an object") end
    for k, v in pairs(a.stats) do
      if k == "slayers" then
        if not is_arr(v) or #v > 16 then return invalid("slayers must be a list of up to 16 integers") end
        for _, x in ipairs(v) do
          if not int_in(x, -128, 127) then return invalid("slayers values must be integers from -128 to 127") end
        end
      elseif k == "abs" then
        if not is_int(v) then return invalid("abs must be an integer") end
      else
        if not is_int(v) then return invalid(tostring(k) .. " must be an integer") end
        if ATTACH_STATS[k] then
          if v < -999 or v > 999 then return invalid(k .. " must be from -999 to 999") end
        elseif ATTACH_ELEMS[k] or ATTACH_SLAYERS[k] then
          if v < -128 or v > 127 then return invalid(k .. " must be from -128 to 127") end
        else
          return invalid("unknown attachment stat: " .. tostring(k))
        end
      end
    end
  end
  if a.sphere_weapon_no ~= nil and not int_in(a.sphere_weapon_no, -1, 32767) then return invalid("sphere_weapon_no must be an integer") end
  if a.sphere_flags ~= nil and not int_in(a.sphere_flags, 0, 65535) then return invalid("sphere_flags must be an integer from 0 to 65535") end
  if a.sphere_level ~= nil and not int_in(a.sphere_level, 0, 99) then return invalid("sphere_level must be an integer from 0 to 99") end
end
C["items.attachments_bag"] = none_at_all("items.attachments_bag")
C["items.storage"] = none_at_all("items.storage")

local ELEMENTS = set_of("fire", "ice", "thunder", "wind", "holy", "none")
C["weapons.element_set"] = function(n, a)
  local c, m = one_object(n, a, set_of("element"), "expected one object argument (expected {element = fire|ice|thunder|wind|holy|none})")
  if c then return c, m end
  if type(a.element) ~= "string" or not ELEMENTS[a.element] then return invalid("element must be fire, ice, thunder, wind, holy or none") end
end

C["player.weapon_runtime_set"] = function(n, a)
  local c, m = one_object(n, a, set_of("attack"), "expected one object argument (expected {attack = 0..32767})")
  if c then return c, m end
  if not int_in(a.attack, 0, 32767) then return invalid("attack must be an integer from 0 to 32767") end
end
C["player.weapon_runtime_clear"] = none_at_all("player.weapon_runtime_clear")
C["player.weapon_runtime_get"] = none_at_all("player.weapon_runtime_get")

-- ITEMS chronicle_adapter.cpp: shops.set_price takes 0..65535 (the shipped engine 0..32767: the fake's own check follows S.price_max)
-- weapons.stats_set: `level` (1..99) is a field in ITEMS; the shipped engine refuses it. weapons.definition_set: shipped + `hole`.
local DEF_SCALARS = {"attack", "endurance", "speed", "magic", "durability", "exp_base", "exp_per_level", "flags", "attack_max", "magic_max", "chain_pos"}
local DEF_FIELDS = set_of("id", "attack", "endurance", "speed", "magic", "durability", "owner", "hole", "hole_num", "elem", "vs_monster",
  "exp_base", "exp_per_level", "flags", "buildup_mask0", "buildup_mask1", "attack_max", "magic_max", "chain_pos")
C["weapons.definition_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) or a.id == nil then
    return invalid("expected {id = native_weapon_id, attack?, endurance?, speed?, magic?, durability?, owner?, hole?, hole_num?, elem?, vs_monster?, exp_base?, exp_per_level?, flags?, buildup_mask0?, buildup_mask1?, attack_max?, magic_max?, chain_pos?}")
  end
  local no = weapon_number(a.id)
  if not no or no < ITEM_WEAPON_START or no >= ITEM_WEAPON_START + 120 then return invalid("id must identify one of Chronicle's 120 built-in weapons") end
  local bad = unknown_field(a, DEF_FIELDS)
  if bad then return invalid("unsupported native weapon definition field '" .. tostring(bad) .. "'") end
  if count(a) < 2 then return invalid("at least one native weapon definition field must be supplied") end
  for _, k in ipairs(DEF_SCALARS) do
    if a[k] ~= nil and not int_in(a[k], 0, 32767) then return invalid(k .. " must be an integer from 0 to 32767") end
  end
  if a.hole_num ~= nil and not int_in(a.hole_num, 0, 6) then return invalid("hole_num must be an integer from 0 to 6") end
  if a.owner ~= nil and not int_in(a.owner, 0, 5) then return invalid("owner must be a playable character index from 0 to 5") end
  local function list(k, len, max, text)
    if a[k] == nil then return end
    if not is_arr(a[k]) or #a[k] ~= len or count(a[k]) ~= len then return invalid(text) end
    for i = 1, len do if not int_in(a[k][i], 0, max) then return invalid(text) end end
  end
  local c, m = list("hole", 6, 127, "hole must contain six integer socket values from 0 to 127")
  if c then return c, m end
  c, m = list("elem", 5, 32767, "elem must contain five integers from 0 to 32767")
  if c then return c, m end
  c, m = list("vs_monster", 10, 32767, "vs_monster must contain ten integers from 0 to 32767")
  if c then return c, m end
  for _, k in ipairs({"buildup_mask0", "buildup_mask1"}) do
    if a[k] ~= nil then
      if not is_int(a[k]) or a[k] < 0 then return invalid(k .. " must be an unsigned 32-bit integer") end
      if a[k] > 0xFFFFFFFF then return invalid(k .. " exceeds the unsigned 32-bit range") end
    end
  end
end
C["weapons.attachments_get"] = function(n, a)
  if n ~= 1 or not is_obj(a) then return invalid("expected {id = weapon_id, character = optional character_id, slot = optional 0-10}") end
end
-- weapons.stats_set (SetWeaponStats): the selector is id / character / slot; at least one stat; `level` (1..99) is the items branch's.
local STATS_FIELDS = set_of("id", "character", "slot", "attack", "endurance", "speed", "magic", "durability", "elem", "vs_monster", "flags", "level")
local STATS_STATS = {"attack", "endurance", "speed", "magic", "durability", "elem", "vs_monster", "flags", "level"}
C["weapons.stats_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) then
    return invalid("expected {id = weapon_id, character = optional character_id, slot = optional 0-10, attack?, endurance?, speed?, magic?, durability?, elem?, vs_monster?, flags?}")
  end
  local bad = unknown_field(a, STATS_FIELDS)
  if bad then return invalid("unsupported weapon stat field '" .. tostring(bad) .. "'") end
  local any = false
  for _, k in ipairs(STATS_STATS) do if a[k] ~= nil then any = true end end
  if not any then return invalid("at least one weapon stat must be supplied") end
  if a.slot ~= nil and not int_in(a.slot, 0, 10) then return invalid("slot must be an integer from 0 to 10") end   -- FindOwnedChronicleWeapon, before the stats
  for _, k in ipairs({"attack", "endurance", "speed", "magic", "durability"}) do
    if a[k] ~= nil and not int_in(a[k], 0, 32767) then return invalid(k .. " must be an integer from 0 to 32767") end
  end
  local function bytes(k, len, text)
    if a[k] == nil then return end
    if not is_arr(a[k]) or #a[k] ~= len or count(a[k]) ~= len then return invalid(text) end
    for i = 1, len do if not int_in(a[k][i], 0, 127) then return invalid(text) end end
  end
  local c, m = bytes("elem", 5, "elem must be an array of five integers from 0 to 127")
  if c then return c, m end
  c, m = bytes("vs_monster", 10, "vs_monster must be an array of ten integers from 0 to 127")
  if c then return c, m end
  if a.flags ~= nil and not int_in(a.flags, 0, 65535) then return invalid("flags must be an integer from 0 to 65535") end
  if a.level ~= nil and not int_in(a.level, 1, 99) then return invalid("level must be an integer from 1 to 99") end
end
C["shops.set_price"] = function(n, a, ctx)
  local max = ctx and ctx.price_max or 65535
  if n ~= 1 or not is_obj(a) or a.item_id == nil or (a.buy_price == nil and a.sell_price == nil) then
    return invalid("expected {item_id, buy_price = optional 0..65535, sell_price = optional 0..65535}")
  end
  for _, k in ipairs({"buy_price", "sell_price"}) do
    if a[k] ~= nil and not int_in(a[k], 0, max) then return invalid(k .. " must be an integer from 0 to 32767") end
  end
end

-- COMBAT chronicle_adapter.cpp ----------------------------------------------------------------------------------------------
local MONSTER_FIELDS = set_of("entity", "hp", "max_hp", "defense", "reward_exp", "reward_money", "drop_item", "damage_scale", "hit_reach",
  "hit_share", "vulnerable", "item_resist", "gold_drop_chance", "anger_frames", "poison")
-- SetEntityStats: a bad item_resist / gold_drop_chance / anger_frames / poison is NOT an error: it is left out, named in `refused`, and the
-- other fields of the call still apply. A check returns (nil, nil, refused) for that; wrap_check strips those fields from the arguments the
-- handler gets and adds `refused` (an object, empty when nothing was refused) to a table result.
local function refused_stats(a)
  local refused = {}
  if a.item_resist ~= nil and not int_in(a.item_resist, 0, 100) then refused.item_resist = "must be 0..100" end
  if a.gold_drop_chance ~= nil and not int_in(a.gold_drop_chance, 0, 100) then refused.gold_drop_chance = "must be 0..100" end
  if a.anger_frames ~= nil and not int_in(a.anger_frames, 0, 2147483647) then
    refused.anger_frames = "must be an integer 0..2147483647 (the raw anger word)"
  end
  if a.poison ~= nil and type(a.poison) ~= "boolean" then refused.poison = "must be true or false" end
  return refused
end
C["entities.set_stats"] = function(n, a)
  if n ~= 1 or not is_obj(a) or a.entity == nil then
    return invalid("expected {entity = generation_checked_handle, hp?, max_hp?, defense?, reward_exp?, reward_money?, drop_item?, damage_scale?, hit_reach?, hit_share?, vulnerable?, item_resist?, gold_drop_chance?, anger_frames?, poison?}")
  end
  if unknown_field(a, MONSTER_FIELDS) then return invalid("entities.set_stats contains an unsupported field") end
  if count(a) < 2 then return invalid("entities.set_stats requires at least one stat to change") end
  if not monster_handle(a.entity) then return invalid("entity must be a generation-checked Chronicle monster handle") end
  if a.damage_scale ~= nil and not num_in(a.damage_scale, 0, 100) then return invalid("damage_scale must be a multiplier from 0 to 100") end
  if a.hit_reach ~= nil and not num_in(a.hit_reach, 0, 200) then return invalid("hit_reach must be from 0 to 200 game units") end
  if a.hit_share ~= nil and type(a.hit_share) ~= "boolean" then return invalid("hit_share must be true or false") end
  if a.vulnerable ~= nil and type(a.vulnerable) ~= "boolean" then return invalid("vulnerable must be true or false") end
  if (a.hp ~= nil and not int_in(a.hp, 1, 1000000)) or (a.max_hp ~= nil and not int_in(a.max_hp, 1, 1000000))
     or (a.defense ~= nil and not int_in(a.defense, 0, 32767)) or (a.reward_exp ~= nil and not int_in(a.reward_exp, 0, 32767))
     or (a.reward_money ~= nil and not int_in(a.reward_money, 0, 2147483647))
     or (a.drop_item ~= nil and not int_in(a.drop_item, -1, ITEM_WEAPON_END - 1)) then
    return invalid("hp/max_hp must be within 1..1000000, defense 0..32767, reward_exp 0..32767, reward_money 0..INT_MAX, and drop_item -1 or a native item number")
  end
  if a.drop_item ~= nil and a.drop_item ~= -1 and a.drop_item < ITEM_ATTACH_START then
    return invalid("drop_item must be -1 or a valid built-in attachment, key, consumable, or weapon number")
  end
  return nil, nil, refused_stats(a)
end
C["entities.scale_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) or a.entity == nil or a.scale == nil then
    return invalid("expected {entity = generation_checked_handle, scale = multiplier from 0.05 to 3.0}")
  end
  if unknown_field(a, set_of("entity", "scale")) then return invalid("entities.scale_set accepts only entity and scale") end
  if not monster_handle(a.entity) then return invalid("entity must be a generation-checked Chronicle monster handle") end
  if not num_in(a.scale, 0.05, 3.0) then return invalid("scale must be a finite multiplier from 0.05 to 3.0") end
end
C["entities.query"] = function(n, a)
  if n > 1 or (n == 1 and not is_obj(a)) then return invalid("expected no arguments or {type = 'monster', all = false}") end
  if n == 1 then
    if unknown_field(a, set_of("type", "all")) then return invalid("unsupported entity query filter") end
    if a.all ~= nil and type(a.all) ~= "boolean" then return invalid("all must be true or false") end
    if a.type ~= nil and a.type ~= "monster" then return invalid("Chronicle currently supports entities.query only for type 'monster'") end
  end
end
C["entities.tint"] = function(n, a)
  if n ~= 1 or not is_obj(a) then return invalid("expected {entity, color = {r, g, b}, frames = 1..3600}") end
  if a.entity == nil or not monster_handle(a.entity) then return failed("entity must be a Chronicle monster handle") end
  local col = a.color
  if not is_obj(col) or count(col) ~= 3 or not int_in(col.r, 0, 255) or not int_in(col.g, 0, 255) or not int_in(col.b, 0, 255) then
    return invalid("color is {r, g, b}, each 0..255")
  end
  if not int_in(a.frames, 0, 3600) then return invalid("frames is 0..3600 (0 takes the tint off)") end
end
C["combat.damage"] = function(n, a)
  if n ~= 1 or not is_obj(a) or a.entity == nil or a.amount == nil then return invalid("expected {entity = generation_checked_handle, amount = hit_points}") end
  if unknown_field(a, set_of("entity", "amount")) then return invalid("unsupported combat.damage field") end
  if not monster_handle(a.entity) or not int_in(a.amount, 1, 1000000) then
    return invalid("entity must be a Chronicle monster handle and amount must be 1-1000000")
  end
end
C["combat.status_add"] = function(n, a)
  if n ~= 1 or not is_obj(a) or count(a) ~= 3 or a.entity == nil or a.status == nil or a.duration_frames == nil or type(a.status) ~= "string" then
    return invalid("expected {entity = generation_checked_handle, status = slow|stop, duration_frames = 1..32767}")
  end
  if not monster_handle(a.entity) or not int_in(a.duration_frames, 1, 32767) then
    return invalid("entity must be a Chronicle monster handle and duration_frames must be 1..32767")
  end
  if a.status ~= "slow" and a.status ~= "stop" and a.status ~= "haste" then return invalid("Chronicle enemy status must be 'slow', 'stop' or 'haste'") end
end
C["effects.damage_number"] = function(n, a)
  if n ~= 1 or not is_obj(a) or count(a) ~= 2 or a.entity == nil or a.amount == nil then return invalid("expected {entity, amount = 0..99999}") end
  if not int_in(a.amount, 0, 99999) then return invalid("amount must be an integer from 0 to 99999") end
  if not monster_handle(a.entity) then return failed("entity must be a Chronicle monster handle") end
end
C["combat.orb_damage_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) or count(a) ~= 1 or a.damage == nil then return invalid("expected {damage = 0..65535}") end
  if not int_in(a.damage, 0, 65535) then return invalid("damage must be an integer from 0 to 65535") end
end

-- CombatDamageFormulaRegistry::Register (include/moonmod/combat_formula.hpp)
local FORMULA_FIELDS = set_of("id", "operation", "value", "priority", "chance", "min_value", "max_value", "rate_per_second",
  "reset_after_frames", "target_hp_below_percent", "weapon_id", "native_model_id", "character_id", "charged")
local function formula_check(n, a)
  if n ~= 1 or not is_obj(a) then return invalid("expected one formula object owned by the calling mod") end
  if unknown_field(a, FORMULA_FIELDS) then return invalid("formula contains an unsupported field") end
  if type(a.id) ~= "string" or type(a.operation) ~= "string" or not is_num(a.value) or (a.priority ~= nil and not is_int(a.priority)) then
    return invalid("expected {id, operation = add|multiply|set, value, priority = optional integer}")
  end
  if #a.id < 1 or #a.id > 64 or a.id:find("[^%w%._%-]") then
    return invalid("formula id must be a local identifier of 1-64 ASCII letters, digits, '.', '_' or '-'")
  end
  if a.priority ~= nil and (a.priority < -1000 or a.priority > 1000) then return invalid("priority must be in [-1000, 1000]") end
  local op = a.operation
  if op == "chance_multiply" then
    if not is_num(a.chance) then return invalid("chance_multiply requires chance = 0..100") end
    if a.chance < 0 or a.chance > 100 or a.value < 0 or a.value > 100 then return invalid("chance_multiply requires chance = 0..100 and value = 0..100") end
  elseif a.chance ~= nil then return invalid("chance is only valid with operation = 'chance_multiply'") end
  if op == "random_multiply" then
    if not is_num(a.min_value) or not is_num(a.max_value) then return invalid("random_multiply requires min_value and max_value") end
    if a.min_value < 0 or a.max_value > 100 or a.min_value > a.max_value then return invalid("random_multiply bounds must satisfy 0 <= min_value <= max_value <= 100") end
  elseif a.min_value ~= nil or a.max_value ~= nil then return invalid("min_value and max_value are only valid with operation = 'random_multiply'") end
  if op == "ramp_multiply" then
    if not is_num(a.rate_per_second) or not is_int(a.reset_after_frames) then return invalid("ramp_multiply requires rate_per_second and reset_after_frames") end
    if a.rate_per_second < 0 or a.rate_per_second > 10 or a.reset_after_frames < 1 or a.reset_after_frames > 36000 or a.value < 1 then
      return invalid("ramp_multiply requires rate 0..10, reset 1..36000, and a multiplier of at least 1")
    end
  elseif a.rate_per_second ~= nil or a.reset_after_frames ~= nil then
    return invalid("rate_per_second and reset_after_frames are only valid with operation = 'ramp_multiply'")
  end
  if a.target_hp_below_percent ~= nil and not num_in(a.target_hp_below_percent, 0, 100) then return invalid("target_hp_below_percent must be a number from 0 to 100") end
  for _, k in ipairs({"weapon_id", "native_model_id", "character_id"}) do
    if a[k] ~= nil and not int_in(a[k], 0, 1000000) then return invalid(k .. " must be an integer from 0 to 1000000") end
  end
  if a.charged ~= nil and type(a.charged) ~= "boolean" then return invalid("charged must be a boolean") end
  if op == "add" then
    if a.value < -1000000 or a.value > 1000000 then return invalid("add value must be in [-1000000, 1000000]") end
  elseif op == "multiply" then
    if a.value < 0 or a.value > 100 then return invalid("multiply value must be in [0, 100]") end
  elseif op == "set" then
    if a.value < 0 or a.value > 1000000 then return invalid("set value must be in [0, 1000000]") end
  elseif op == "random_multiply" or op == "ramp_multiply" then
    if a.value < 0 or a.value > 100 then return invalid("random and ramp multiplier values must be in [0, 100]") end
  elseif op ~= "chance_multiply" then
    return invalid("operation must be add, multiply, set, chance_multiply, random_multiply, or ramp_multiply")
  end
end
C["combat.register_formula"] = formula_check
C["combat.register_player_formula"] = formula_check

local TUNING_RANGES = {run_speed = {0.25, 4}, attack_anim_speed = {0.25, 4}, recoil_scale = {0.25, 4}, gauge_refill = {0.25, 4},
  thirst_drain = {0.25, 4}, durability_wear = {0.25, 4}, status_duration = {0.25, 4}, reach_scale = {0.25, 4}, swap_delay = {0, 4}}
local TUNING_BOOLS = set_of("map_reveal", "monster_reveal", "map_hidden", "map_window", "first_person", "shots_pierce", "dodge_hop", "lightness",
  "lock_flick", "lock_sight", "lock_camera")
local TUNING_OTHER = set_of("invincible_bonus_frames", "dodge_power", "dodge_run", "dodge_gauge", "dodge_invincible_frames", "stamina", "extra_shots",
  "item_heal_lock", "soft_lock", "input_buffer", "chain_cancel", "status_immune")
C["player.tuning_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) then return invalid("expected a tuning object") end
  for k, v in pairs(a) do
    local r = TUNING_RANGES[k]
    if r then
      if not num_in(v, r[1], r[2]) then return invalid(k .. " must be a number from " .. r[1] .. " to " .. r[2]) end
    elseif TUNING_BOOLS[k] then
      if type(v) ~= "boolean" then return invalid(k .. " must be a boolean") end
    elseif k == "invincible_bonus_frames" then
      if not is_num(v) or v ~= math.floor(v) or v < 0 or v > 120 then return invalid("invincible_bonus_frames must be an integer from 0 to 120") end
    elseif not TUNING_OTHER[k] then
      return invalid("player.tuning_set received an unsupported field: " .. tostring(k))
    end
  end
end

-- dungeons.*  (COMBAT)
C["dungeons.chests_get"] = function(n, a)
  if n > 1 or (n == 1 and (not is_obj(a) or count(a) > 1 or (count(a) == 1 and a.back_floor == nil))) then
    return invalid("expected no arguments or {back_floor = true or false}")
  end
  if n == 1 and a.back_floor ~= nil and type(a.back_floor) ~= "boolean" then return invalid("back_floor must be true or false") end
end
local function floor_edit_head(n, a, list_key)
  local usage = "expected {back_floor = false, now = false, " .. list_key .. " = {...}}"
  if n ~= 1 or not is_obj(a) then return invalid(usage) end
  if unknown_field(a, set_of("back_floor", "now", list_key)) then return invalid(usage) end
  if not is_arr(a[list_key]) or #a[list_key] > DNG_BOX_MAX then return invalid(usage) end    -- empty (an object in JSON) is refused too
  if a.back_floor ~= nil and type(a.back_floor) ~= "boolean" then return invalid(usage) end
  if a.now ~= nil and type(a.now) ~= "boolean" then return invalid(usage) end
end
C["dungeons.chests_set"] = function(n, a)
  local c, m = floor_edit_head(n, a, "chests")
  if c then return c, m end
  local seen = {}
  for _, e in ipairs(a.chests) do
    if not is_obj(e) then return invalid("each chest is {index, item?, large?, trap?}") end
    if unknown_field(e, set_of("index", "item", "large", "trap")) then return invalid("a chest takes index, item, large and trap") end
    if not int_in(e.index, 0, DNG_BOX_MAX - 1) or seen[e.index] then return invalid("index must be a chest number (dungeons.chests_get), each once") end
    seen[e.index] = true
    if e.item ~= nil and (not int_in(e.item, 0, ITEM_WEAPON_END - 1) or e.item < ITEM_ATTACH_START) then
      return invalid("item must be a native attachment, consumable, key or weapon number")
    end
    if e.large ~= nil and type(e.large) ~= "boolean" then return invalid("large must be true or false") end
    if e.trap ~= nil and not int_in(e.trap, 0, 5) then return invalid("trap must be 0 (none) to 5 (the clown)") end
  end
end
C["dungeons.circles_set"] = function(n, a)
  local c, m = floor_edit_head(n, a, "circles")
  if c then return c, m end
  local seen = {}
  for _, e in ipairs(a.circles) do
    if not is_obj(e) or count(e) ~= 2 then return invalid("each circle is {index, effect}") end
    if not int_in(e.index, 0, 2) or seen[e.index] or not int_in(e.effect, 0, 9) then return invalid("index is 0-2 (each once) and effect 0-9") end
    seen[e.index] = true
  end
end
C["dungeons.circles_get"] = no_arguments("dungeons.circles_get")
local function clown_ids(v)
  if is_int(v) then return v >= ITEM_ATTACH_START and v < ITEM_WEAPON_END end
  if not is_arr(v) or #v > 64 then return false end
  for _, id in ipairs(v) do if not is_int(id) or id < ITEM_ATTACH_START or id >= ITEM_WEAPON_END then return false end end
  return true
end
C["dungeons.clown_rewards_set"] = function(n, a)
  local usage = "expected {big = item or {items}, small = item or {items}} (native item numbers), or {}"
  if n ~= 1 or not is_obj(a) then return invalid(usage) end
  if unknown_field(a, set_of("big", "small")) then return invalid(usage) end
  if (a.big ~= nil and not clown_ids(a.big)) or (a.small ~= nil and not clown_ids(a.small)) then return invalid(usage) end
end
C["dungeons.deepest_floor_set"] = function(n, a, ctx)
  local usage = "expected {dungeon = 0-6, floor = floor_id from -1 (never entered) to the dungeon's last floor}"
  if n ~= 1 or not is_obj(a) or count(a) ~= 2 or a.dungeon == nil or a.floor == nil then return invalid(usage) end
  if not int_in(a.dungeon, 0, 6) then return invalid(usage) end
  local last = ({[0] = 14, 16, 17, 17, 14, 24, 99})[a.dungeon]           -- maxFloorTbl__3 - 1 (the table's last floor ids)
  if not int_in(a.floor, -1, last) then return invalid(usage) end
end
C["dungeons.fountain_heal_set"] = function(n, a)
  local usage = "expected {enabled = true or false, thirst = true or false (default true)}"
  if n ~= 1 or not is_obj(a) or type(a.enabled) ~= "boolean" or unknown_field(a, set_of("enabled", "thirst")) then return invalid(usage) end
  if a.thirst ~= nil and type(a.thirst) ~= "boolean" then return invalid(usage) end
end
C["dungeons.bone_door_rule_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) or count(a) ~= 1 or type(a.open_with) ~= "string" then return invalid("expected {open_with = \"square\" or \"default\"}") end
  if a.open_with ~= "square" and a.open_with ~= "default" then return invalid("open_with is \"square\" or \"default\"") end
end
C["dungeons.battle_bgm_rule_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) or count(a) ~= 1 or type(a.crossfade) ~= "string" then return invalid("expected {crossfade = \"last_floor_only\" or \"default\"}") end
  if a.crossfade ~= "last_floor_only" and a.crossfade ~= "default" then return invalid("crossfade is \"last_floor_only\" or \"default\"") end
end
C["dungeons.leave"] = no_arguments("dungeons.leave")
C["game.return_to_title"] = no_arguments("game.return_to_title")
C["input.pad_get"] = no_arguments("input.pad_get")
C["dungeons.limit_zone_set"] = function(n, a)
  local usage = "expected {dungeon = 0-5, floor = 0-24, zone = -1 (or 255), 0-5, 10 or 11}"
  if n ~= 1 or not is_obj(a) or count(a) ~= 3 then return invalid(usage) end
  if not int_in(a.dungeon, 0, 5) or not int_in(a.floor, 0, 24) or not int_in(a.zone, -1, 255) then return invalid(usage) end
  local z = a.zone == 255 and -1 or a.zone
  if z ~= -1 and not (z >= 0 and z <= 5) and z ~= 10 and z ~= 11 then return invalid(usage) end
end
C["dungeons.limit_zone_get"] = function(n, a)
  local usage = "expected {dungeon = 0-5, floor = 0-24}"
  if n ~= 1 or not is_obj(a) or count(a) ~= 2 or not int_in(a.dungeon, 0, 5) or not int_in(a.floor, 0, 24) then return invalid(usage) end
end
C["dungeons.list"] = none_at_all("dungeons.list")
C["player.state"] = none_at_all("player.state")
C["ui.message_box"] = function(n, a)
  local usage = "expected {text (1-400 bytes), ms = 100..60000}"
  if n ~= 1 or not is_obj(a) or type(a.text) ~= "string" then return invalid(usage) end
  if unknown_field(a, set_of("text", "ms")) then return invalid(usage) end
  if a.ms ~= nil and not int_in(a.ms, 100, 60000) then return invalid(usage) end
  if #a.text == 0 or #a.text > 400 or a.text:find("[^\n\32-\126]") then return invalid(usage) end   -- ASCII only, no control characters but a newline
end

C["ui.message_box_close"] = no_arguments("ui.message_box_close")

-- world / story (shipped chronicle_adapter.cpp GetStoryValue / SetStoryValue / SetMapFlag)
C["world.story_value_get"] = function(n, a)
  if n ~= 1 or not is_obj(a) or count(a) ~= 1 or a.id == nil then return invalid("expected {id = story_value_id from 0 to 31}") end
  if not int_in(a.id, 0, 31) then return invalid("story value id must be an integer from 0 to 31") end
end
C["world.story_value_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) or count(a) ~= 2 or a.id == nil or a.value == nil then return invalid("expected {id = story_value_id from 0 to 31, value = signed 32-bit integer}") end
  if not int_in(a.id, 0, 31) or not int_in(a.value, -2147483648, 2147483647) then return invalid("story value id must be 0-31 and value must fit a signed 32-bit integer") end
end
C["world.map_flag_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) or count(a) ~= 3 or a.map_id == nil or a.flag_id == nil or type(a.value) ~= "boolean" then
    return invalid("expected {map_id = 0-79, flag_id = 0-511, value = boolean}")
  end
  if not int_in(a.map_id, 0, 79) or not int_in(a.flag_id, 0, 511) then return invalid("map_id must be 0-79 and flag_id must be 0-511") end
end
C["scripts.override"] = function(n, a, ctx, fn)
  -- lua_runtime.cpp RegisterScriptOverride: {id = native hook id} and the callback. Hook ids: lua_runtime.cpp:2677
  if n ~= 2 or not is_obj(a) or type(a.id) ~= "string" then return invalid("scripts.override requires {id = hook id} and a callback") end
end

-- TOWN chronicle_adapter.cpp ------------------------------------------------------------------------------------------------
local function int_list(v, lo, hi)
  if not is_arr(v) or #v > 64 or count(v) ~= #v then return false end
  for _, x in ipairs(v) do if not int_in(x, lo, hi) then return false end end
  return true
end
C["characters.talk_override"] = function(n, a)
  if n ~= 1 or not is_obj(a) or unknown_field(a, set_of("area", "npc", "text", "once")) then
    return invalid("characters.talk_override expects {area, npc, text, once?}")
  end
  if not int_in(a.area, 0, 99) then return invalid("area must be a map number from 0 through 99") end
  if not (is_int(a.npc) or (type(a.npc) == "string" and #a.npc >= 1 and #a.npc <= 31)) then
    return invalid("npc must be the resident's id (a whole number) or their model stem")
  end
  if type(a.text) ~= "string" or #a.text > 2048 then return invalid("text must be a string of at most 2048 bytes (an empty one clears)") end
  if a.once ~= nil and type(a.once) ~= "boolean" then return invalid("once must be a boolean") end
end
local MENU_KINDS = set_of("outside", "interior", "plain", "shop", "storage")
C["characters.talk_option_add"] = function(n, a)
  if n ~= 1 or not is_obj(a) or unknown_field(a, set_of("area", "label", "npcs", "except_npcs", "prompts", "except_prompts", "only_while_toan", "menus", "except_menus")) then
    return invalid("characters.talk_option_add expects {area, label, npcs?, except_npcs?, prompts?, except_prompts?, only_while_toan?}")
  end
  if not int_in(a.area, 0, 99) then return invalid("area must be a map number from 0 through 99") end
  if type(a.label) ~= "string" or #a.label < 1 or #a.label > 60 then return invalid("label must be a string of 1-60 bytes") end
  for _, k in ipairs({"npcs", "except_npcs"}) do
    if a[k] ~= nil and not int_list(a[k], 0, 65535) then return invalid(k .. " must be a list of up to 64 whole numbers") end
  end
  for _, k in ipairs({"prompts", "except_prompts"}) do
    if a[k] ~= nil and not int_list(a[k], -1, 8) then return invalid(k .. " must be a list of up to 64 whole numbers") end
  end
  for _, k in ipairs({"menus", "except_menus"}) do
    if a[k] ~= nil then
      if not is_arr(a[k]) or #a[k] > 8 then return invalid(k .. " must be a list of menu kinds") end
      for _, kind in ipairs(a[k]) do
        if type(kind) ~= "string" or not MENU_KINDS[kind] then return invalid(k .. " names are outside, interior, plain, shop and storage") end
      end
    end
  end
  if a.only_while_toan ~= nil and type(a.only_while_toan) ~= "boolean" then return invalid("only_while_toan must be a boolean") end
end
C["party.town_menu_rule_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) or unknown_field(a, set_of("allow", "block_areas", "reset_on_map_change")) then
    return invalid("party.town_menu_rule_set expects {allow, block_areas?, reset_on_map_change?}")
  end
  if type(a.allow) ~= "boolean" then return invalid("allow must be a boolean") end
  if a.reset_on_map_change ~= nil and type(a.reset_on_map_change) ~= "boolean" then return invalid("reset_on_map_change must be a boolean") end
  if a.block_areas ~= nil and not int_list(a.block_areas, 0, 99) then return invalid("block_areas must be a list of up to 64 map numbers from 0 through 99") end
end
local DOORS = set_of("open", "complete", "complete_or_parts", "blocked")
C["party.town_ally_rules_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) or unknown_field(a, set_of("stairs", "event_points", "fishing", "house_doors", "xiao_fp_height", "fade_events", "skip_event_init_maps", "event_blocks")) then
    return invalid("party.town_ally_rules_set expects {stairs?, event_points?, fishing?, house_doors?, xiao_fp_height?, fade_events?, skip_event_init_maps?, event_blocks?}")
  end
  if a.fade_events ~= nil and type(a.fade_events) ~= "boolean" then return invalid("fade_events must be a boolean") end
  if a.skip_event_init_maps ~= nil and not int_list(a.skip_event_init_maps, 0, 99) then
    return invalid("skip_event_init_maps must be a list of up to 64 map numbers from 0 through 99")
  end
  if a.event_blocks ~= nil then
    if not is_arr(a.event_blocks) or #a.event_blocks > 64 then return invalid("event_blocks must be a list of up to 64 blocks") end
    for _, e in ipairs(a.event_blocks) do
      if not is_obj(e) or unknown_field(e, set_of("map", "interior", "outside", "program", "flag", "flag_value")) then
        return invalid("an event block is {map, interior?, outside?, program?, flag?, flag_value?}")
      end
      if not int_in(e.map, 0, 99) then return invalid("an event block's map must be a map number from 0 through 99") end
      if e.interior ~= nil and (type(e.interior) ~= "string" or #e.interior > 31) then return invalid("interior must be an interior map name") end
      if e.outside ~= nil and type(e.outside) ~= "boolean" then return invalid("outside must be a boolean") end
      if e.program ~= nil and not int_in(e.program, 1, 0xFFFF) then return invalid("program must be an event program number") end
      if e.flag ~= nil and not int_in(e.flag, 0, 8191) then return invalid("flag must be a story flag id from 0 through 8191") end
      if e.flag_value ~= nil and type(e.flag_value) ~= "boolean" then return invalid("flag_value must be a boolean") end
    end
  end
  for _, k in ipairs({"stairs", "event_points", "fishing"}) do
    if a[k] ~= nil and type(a[k]) ~= "boolean" then return invalid(k .. " must be a boolean") end
  end
  if a.house_doors ~= nil and (type(a.house_doors) ~= "string" or not DOORS[a.house_doors]) then
    return invalid("house_doors must be open, complete, complete_or_parts or blocked")
  end
  if a.xiao_fp_height ~= nil then
    if not is_num(a.xiao_fp_height) then return invalid("xiao_fp_height must be a number") end
    if a.xiao_fp_height < 1 or a.xiao_fp_height > 100 then return invalid("xiao_fp_height must be from 1 through 100") end
  end
end
C["world.clock_areas_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) or unknown_field(a, set_of("areas", "fixed_lighting", "light_time", "full_bgm")) or a.areas == nil then
    return invalid("world.clock_areas_set expects {areas = {MapNo values}, fixed_lighting?, light_time?, full_bgm?}")
  end
  if not int_list(a.areas, 0, 99) then return invalid("areas must be a list of up to 64 map numbers (MapNo) from 0 through 99") end
  for _, k in ipairs({"fixed_lighting", "full_bgm"}) do
    if a[k] ~= nil and type(a[k]) ~= "boolean" then return invalid(k .. " must be a boolean") end
  end
  if a.light_time ~= nil and (not is_num(a.light_time) or a.light_time < 0 or a.light_time >= 12) then return invalid("light_time must be a number from 0 up to 12") end
end
C["fishing.points_add"] = function(n, a)
  if n ~= 1 or not is_obj(a) or unknown_field(a, set_of("amount")) then return invalid("fishing.points_add expects {amount}") end
  if not int_in(a.amount, -9999, 9999) then return invalid("amount must be a whole number from -9999 through 9999") end
end
local function weights_check(path) return function(n, a)
  if n ~= 1 or not is_obj(a) or unknown_field(a, set_of("multiplier", "except")) then return invalid(path .. " expects {multiplier, except?}") end
  if not is_num(a.multiplier) then return invalid("multiplier must be a number") end
  if a.multiplier < 0 or a.multiplier > 100 then return invalid("multiplier must be from 0 through 100") end
  if a.except ~= nil and not int_list(a.except, 0, 63) then return invalid("except must be a list of fish kinds from 0 through 63") end
end end
C["fishing.weights_set"] = weights_check("fishing.weights_set")
C["fishing.points_multiplier_set"] = weights_check("fishing.points_multiplier_set")   -- the same handler (FishingWeightsSet)
C["fishing.bite_distance_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) or unknown_field(a, set_of("distance")) or a.distance == nil or type(a.distance) ~= "number" then
    return invalid("fishing.bite_distance_set expects {distance}")
  end
  if not num_in(a.distance, 0.25, 8.0) then return invalid("distance must be from 0.25 through 8") end
end
C["world.town_bgm_silent_end_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) or unknown_field(a, set_of("hour")) or a.hour == nil or type(a.hour) ~= "number" then
    return invalid("world.town_bgm_silent_end_set expects {hour}")
  end
  if not num_in(a.hour, 4.0, 12.0) then return invalid("hour must be from 4 through 12") end
end
C["fishing.visible_set"] = function(n, a)
  if n ~= 1 or not is_obj(a) or unknown_field(a, set_of("area", "visible")) then return invalid("fishing.visible_set expects {area, visible}") end
  if not int_in(a.area, 0, 99) then return invalid("area must be a map number from 0 through 99") end
  if type(a.visible) ~= "boolean" then return invalid("visible must be a boolean") end
end

-- Events: the field names the engine publishes (a payload with another field is a typo in a test). Missing fields are allowed:
-- tests send what the code under test reads. COMBAT / ITEMS / TOWN chronicle_adapter.cpp and engine_ops_moonmod.cpp.
Stubs.events = {
  ["game.npc.talk"] = set_of("area", "npc", "name", "npc_id", "talker", "native", "frame", "id", "town_id", "source_mod"),
  ["game.npc.option"] = set_of("area", "npc", "option", "name", "talker", "frame"),
  ["game.fish.caught"] = set_of("fish_id", "size", "area"),
  ["game.fishing.refused"] = set_of("area", "character"),
  ["game.fishing.started"] = set_of("area", "character", "weapon_id"),
  ["game.party.town_menu_select"] = set_of("character", "previous", "area"),
  ["game.enemy_hit"] = set_of("entity", "slot", "attacker", "weapon_id", "native_weapon_id", "damage", "element", "frame", "charged", "native_model_id"),
  ["game.player.charge"] = set_of("character", "level", "flash", "released", "orb_ids", "frame"),
  ["game.dungeon.generated"] = set_of("dungeon_id", "floor_id", "back_floor", "floor_seed", "room_count", "prebuild"),
  ["game.dungeon.resumed"] = set_of("dungeon_id", "floor_id"),
  ["game.dungeon.clown"] = set_of("back_floor", "large", "frame"),
  ["game.dungeon.door_opened"] = set_of("key", "kind", "x", "y", "frame"),
  ["game.save.written"] = set_of("slot_id", "slot_generation", "autosave"),
  ["game.save.loaded"] = set_of("slot_id", "slot_generation", "autosave"),
}
-- a save event's slot_id is a slot number, or "auto" for the engine's autosave (slot_generation null then)
Stubs.event_checks = {
  ["game.save.written"] = function(p) if p.slot_id ~= nil and not is_int(p.slot_id) and p.slot_id ~= "auto" then return "slot_id is a number or \"auto\"" end end,
  ["game.save.loaded"] = function(p) if p.slot_id ~= nil and not is_int(p.slot_id) and p.slot_id ~= "auto" then return "slot_id is a number or \"auto\"" end end,
}

-- Defaults ---------------------------------------------------------------------------------------------------------------------
-- D[path](X, a, ...) -> result (a value) or nil, {code, message}. X is fake.engine.
local D = {}
Stubs.defaults = D

local function changed_result(t) t.changed = true; return t end

D["render.fov_scale_set"] = function(X, a) X.fov = a.scale; return {scale = a.scale, effective = a.scale} end
D["render.fov_scale_clear"] = function(X) local had = X.fov ~= nil; X.fov = nil; return {cleared = had, effective = 1.0} end
D["audio.se_mute_set"] = function(X, a)
  X.mute = {ids = a.ids, groups = a.groups, group = a.group}
  return {muted = a.ids and #a.ids or 0, battle_bgm = false}
end
D["audio.se_mute_clear"] = function(X) local had = X.mute ~= nil; X.mute = nil; return {cleared = had, muted = 0} end
D["audio.bgm_stop"] = function(X) X.bgm_stops = (X.bgm_stops or 0) + 1; return {stopped = true} end
D["player.caps_set"] = function(X, a) X.caps = {max_hp_cap = a.max_hp_cap, thirst_cap = a.thirst_cap, defense_cap = a.defense_cap}; return X.caps end
D["player.caps_clear"] = function(X) local had = X.caps ~= nil; X.caps = nil; X.caps_cleared = (X.caps_cleared or 0) + 1; return {cleared = had} end
D["game.constants_set"] = function(X, a)
  X.constants = X.constants or {}
  local ignored = {}
  for k, v in pairs(a) do
    if CONSTANT_RANGES[k] then X.constants[k] = v else ignored[#ignored + 1] = k end
  end
  table.sort(ignored)
  local out = {}
  for k, v in pairs(X.constants) do out[k] = v end
  out.ignored = ignored
  return out
end
D["game.constants_clear"] = function(X) X.constants = nil; return {} end
D["items.definition_set"] = function(X, a)
  X.item_defs = X.item_defs or {}
  local no = item_number(a.id, ITEM_ATTACH_START, ITEM_WEAPON_START)
  X.item_defs[no] = a
  return {id = "chronicle:item:" .. no, item_no = no, changed = true}
end
D["items.attachment_give"] = function(X, a)
  X.attachments = X.attachments or {}
  X.attachments[#X.attachments + 1] = a
  return {slot = #X.attachments - 1, item_no = item_number(a.id, ITEM_ATTACH_START, ITEM_WEAPON_START), given = true}
end
D["items.attachments_bag"] = function(X)
  local out = {}
  for i, a in ipairs(X.attachments or {}) do
    local no = item_number(a.id, ITEM_ATTACH_START, ITEM_WEAPON_START)
    out[i] = {slot = i - 1, item_no = no, id = "chronicle:item:" .. no, stats = a.stats or {}, bytes = a.bytes}
  end
  return {capacity = 40, count = #out, attachments = out}
end
D["items.storage"] = function(X) X.stored = X.stored or {items = {}, weapons = {}, attachments = {}}; return X.stored end
D["weapons.element_set"] = function(X, a) local prev = X.element; X.element = a.element; return {element = a.element, previous = prev, changed = prev ~= a.element} end
D["player.weapon_runtime_set"] = function(X, a) X.runtime_attack = a.attack; return {attack = a.attack, base_attack = 0} end
D["player.weapon_runtime_clear"] = function(X) local had = X.runtime_attack ~= nil; X.runtime_attack = nil; return {cleared = had} end
D["player.weapon_runtime_get"] = function(X) return {attack = X.runtime_attack or 0, overridden = X.runtime_attack ~= nil} end
D["combat.orb_damage_set"] = function(X, a) X.orb_damage = a.damage; return {orbs = 0, damage = a.damage} end
D["effects.damage_number"] = function(X, a) X.numbers = X.numbers or {}; X.numbers[#X.numbers + 1] = a; return {amount = a.amount} end
D["entities.tint"] = function(X, a) X.tints = X.tints or {}; X.tints[#X.tints + 1] = a; return {frames = a.frames} end
D["combat.damage"] = function(X, a) X.damage = X.damage or {}; X.damage[#X.damage + 1] = a; return {entity = a.entity, damage = a.amount} end
D["combat.status_add"] = function(X, a)
  X.statuses = X.statuses or {}; X.statuses[#X.statuses + 1] = a
  return {entity = a.entity, status = a.status, duration_frames = a.duration_frames, changed = true}
end
D["combat.register_formula"] = function(X, a) X.formulas = X.formulas or {}; X.formulas[a.id] = a; return {id = "test.mod:" .. a.id, operation = a.operation} end
D["combat.register_player_formula"] = function(X, a) X.player_formulas = X.player_formulas or {}; X.player_formulas[a.id] = a; return {id = "test.mod:" .. a.id, operation = a.operation} end
D["player.tuning_set"] = function(X, a) X.tuning = a; return {owner = "test.mod", status = "set", tuning = a} end
D["dungeons.chests_set"] = function(X, a)
  X.chest_sets = X.chest_sets or {}
  X.chest_sets[#X.chest_sets + 1] = a
  return {queued = true}
end
D["dungeons.circles_set"] = function(X, a) X.circle_sets = X.circle_sets or {}; X.circle_sets[#X.circle_sets + 1] = a; return {queued = true} end
D["dungeons.clown_rewards_set"] = function(X, a) X.clown = a; return {big = type(a.big) == "table" and #a.big or 1, small = type(a.small) == "table" and #a.small or 1} end
D["dungeons.deepest_floor_set"] = function(X, a) X.deepest = X.deepest or {}; X.deepest[a.dungeon] = a.floor; return {dungeon = a.dungeon, floor = a.floor, changed = true} end
D["dungeons.fountain_heal_set"] = function(X, a)
  X.fountain = a.enabled
  X.fountain_thirst = a.enabled and true or a.thirst ~= false
  return {enabled = a.enabled, thirst = X.fountain_thirst}
end
D["ui.message_box_close"] = function(X) return {closed = false} end
D["dungeons.bone_door_rule_set"] = function(X, a) X.bone_door = a.open_with; return {open_with = a.open_with} end
D["dungeons.leave"] = function(X) X.left = (X.left or 0) + 1; return {queued = true, from = "floor"} end
D["game.return_to_title"] = function(X) X.title = (X.title or 0) + 1; return {queued = true} end
D["dungeons.limit_zone_set"] = function(X, a)
  X.zones = X.zones or {}
  local z = a.zone == 255 and -1 or a.zone
  X.zones[#X.zones + 1] = {dungeon = a.dungeon, floor = a.floor, zone = z}
  return {dungeon = a.dungeon, floor = a.floor, zone = z, previous = -1}
end
D["input.pad_get"] = function(X) return {buttons = X.pad_word or 0, on = X.pad_word or 0, down = 0} end
D["world.story_value_get"] = function(X, a) X.story = X.story or {}; return {id = a.id, value = X.story[a.id] or 0} end
D["world.story_value_set"] = function(X, a) X.story = X.story or {}; local p = X.story[a.id] or 0; X.story[a.id] = a.value; return {id = a.id, previous = p, value = a.value, changed = p ~= a.value} end
D["world.map_flag_set"] = function(X, a)
  X.map_flags = X.map_flags or {}
  local k = a.map_id .. ":" .. a.flag_id
  local p = X.map_flags[k] or false; X.map_flags[k] = a.value
  return {map_id = a.map_id, flag_id = a.flag_id, previous = p, value = a.value, changed = p ~= a.value}
end
D["scripts.override"] = function(X, a, fn) X.overrides = X.overrides or {}; X.overrides[a.id] = fn; return {id = a.id, installed = true} end
D["world.clock_areas_set"] = function(X, a) X.clock = a; return {areas = a.areas} end
D["party.town_menu_rule_set"] = function(X, a) X.menu_rule = a.allow and a or nil; return {allow = a.allow, block_areas = a.block_areas or {}} end
-- the engine keeps xiao_fp_height, town_bgm_start_hour and fishing_bite_radius in the one constants storage, whichever op writes them
local function constant_write(X, name, value)
  X.constants = X.constants or {}
  X.constants[name] = value
  if next(X.constants) == nil then X.constants = nil end
end
D["party.town_ally_rules_set"] = function(X, a)
  constant_write(X, "xiao_fp_height", nil)             -- the previous rules' value goes, the new ones' (if any) is written below
  X.ally_rules = next(a) and a or nil
  if next(a) and a.xiao_fp_height then constant_write(X, "xiao_fp_height", a.xiao_fp_height) end
  return {set = next(a) ~= nil}
end
D["world.town_bgm_silent_end_set"] = function(X, a)
  X.bgm_hour = a.hour
  constant_write(X, "town_bgm_start_hour", a.hour ~= 11 and a.hour or nil)      -- 11 is retail: it gives the hour back
  return {hour = a.hour}
end
D["fishing.bite_distance_set"] = function(X, a)
  X.bite_distance = a.distance
  constant_write(X, "fishing_bite_radius", a.distance ~= 1 and a.distance or nil)
  return {distance = a.distance}
end
D["dungeons.battle_bgm_rule_set"] = function(X, a) X.battle_bgm_rule = a.crossfade; return {crossfade = a.crossfade} end
D["fishing.points_add"] = function(X, a) X.fishing_points = (X.fishing_points or 0) + a.amount; return {points = X.fishing_points} end
local function weights(X, a) X.multiplier = a; return {multiplier = a.multiplier, except = a.except or {}} end
D["fishing.weights_set"] = weights
D["fishing.points_multiplier_set"] = weights
D["fishing.visible_set"] = function(X, a) X.visible = X.visible or {}; X.visible[a.area] = a.visible or nil; return {area = a.area, visible = a.visible} end

-- The talk model (TOWN TalkOverrideSet, ChronicleVillagerTalkShown, TalkOptionAdd). Overrides are sticky until replaced or cleared;
-- once = true drops it after one talk. One option rule per (area, label).
local function new_talk_state(X)
  X.talk_overrides = {}         -- ["area:key"] = {text, once}
  X.talk_options = {}           -- list of rules, one per (area, label)
  X.talk_now = nil
  X.pending = nil
  X.shown = nil
end
local function override_key(area, key) return tostring(area) .. ":" .. tostring(key) end

D["characters.talk_override"] = function(X, a)
  if not X.talk_overrides then new_talk_state(X) end
  local k = override_key(a.area, a.npc)
  if a.text == "" then
    X.talk_overrides[k] = nil
    X.pending = nil
    return {area = a.area, npc = a.npc, cleared = true}
  end
  X.talk_overrides[k] = {text = a.text, once = a.once == true}
  local now = X.talk_now
  if now and now.area == a.area and (tostring(a.npc) == tostring(now.npc) or a.npc == now.name) then
    X.pending = {text = a.text}
    if a.once then X.talk_overrides[k] = nil end
  end
  return {area = a.area, npc = a.npc, cleared = false}
end
D["characters.talk_option_add"] = function(X, a)
  if not X.talk_overrides then new_talk_state(X) end
  local added = true
  local rule = {area = a.area, label = a.label, npcs = a.npcs, except_npcs = a.except_npcs, prompts = a.prompts, except_prompts = a.except_prompts,
                only_while_toan = a.only_while_toan == true, menus = a.menus, except_menus = a.except_menus}
  for i, r in ipairs(X.talk_options) do
    if r.area == a.area and r.label == a.label then X.talk_options[i] = rule; added = false; break end
  end
  if added then X.talk_options[#X.talk_options + 1] = rule end
  return {area = a.area, label = a.label, added = added}
end

local function listed(list, v)
  for _, x in ipairs(list or {}) do if x == v then return true end end
  return false
end
-- The rules that would put their option on this talk's menu. kinds = the menu kinds of the talk: "outside" or "interior", and one of
-- "plain" / "shop" / "storage"; prompt = EdEventInfo.talk_select_prompt (-1 plain, 1 and 4 shops, 2 storage); ally = an ally walks.
function Stubs.options_for(X, area, npc, kinds, prompt, ally)
  local out = {}
  for _, r in ipairs(X.talk_options or {}) do
    local ok = r.area == area
    if ok and r.npcs and #r.npcs > 0 and not listed(r.npcs, npc) then ok = false end
    if ok and listed(r.except_npcs, npc) then ok = false end
    if ok and r.prompts and #r.prompts > 0 and not listed(r.prompts, prompt or -1) then ok = false end
    if ok and listed(r.except_prompts, prompt or -1) then ok = false end
    if ok and r.only_while_toan and ally then ok = false end
    if ok and r.menus and #r.menus > 0 then
      local any = false
      for _, m in ipairs(r.menus) do if listed(kinds, m) then any = true end end
      ok = any
    end
    if ok and r.except_menus then
      for _, m in ipairs(r.except_menus) do if listed(kinds, m) then ok = false end end
    end
    if ok then out[#out + 1] = r.label end
  end
  return out
end

-- install ------------------------------------------------------------------------------------------------------------------------
local function wrap_check(path, fn, ctx)
  local check = C[path]
  if not check then return fn end
  return function(...)
    local n = select("#", ...)
    local code, msg, refused = check(n, (...), ctx, select(2, ...))
    if code then return nil, {code = code, message = msg} end
    if type(refused) ~= "table" then return fn(...) end
    -- fields the engine refuses on their own (entities.set_stats): the handler never sees them, the result names them
    local a = {}
    for k, v in pairs((...)) do if refused[k] == nil then a[k] = v end end
    local r, err = fn(a, select(2, ...))
    if type(r) == "table" and r.refused == nil then r.refused = refused end
    return r, err
  end
end

-- Stubs.attach(fake, ctx): ctx.price_max (shops.set_price limit, default 65535: ITEMS; the shipped engine says 32767).
function Stubs.attach(fake, ctx)
  ctx = ctx or {}
  local X = {}
  fake.engine = X
  local raw_define = fake.define_op
  function fake:define_op(path, fn) return raw_define(self, path, wrap_check(path, fn, ctx)) end

  function fake:engine_ops(paths, hooks)
    hooks = hooks or {}
    if paths == "all" then
      paths = {}
      for p in pairs(D) do paths[#paths + 1] = p end
      table.sort(paths)
    end
    for _, path in ipairs(paths) do
      assert(D[path], "engine_stubs has no default for " .. path)
      local default, hook = D[path], hooks[path]
      raw_define(self, path, wrap_check(path, function(...)
        local r, err = default(X, ...)
        if r == nil then return nil, err end
        if hook then
          local replaced = hook((...), r)
          if replaced ~= nil then return replaced end
        end
        return r
      end, ctx))
    end
  end

  -- the talk model needs the emit wrapper: a game.npc.talk / game.npc.option emit plays the engine's talk
  local raw_emit = fake.emit
  function fake:emit(name, payload)
    local want = Stubs.events[name]
    if want and type(payload) == "table" then
      for k in pairs(payload) do
        if not want[k] then error("engine_stubs: the engine's " .. name .. " has no field '" .. tostring(k) .. "'", 2) end
      end
      local chk = Stubs.event_checks[name]
      local bad = chk and chk(payload)
      if bad then error("engine_stubs: " .. name .. ": " .. bad, 2) end
    end
    if (name == "game.npc.talk" or name == "game.npc.option") and X.talk_overrides then
      local area, npc = payload.area, payload.npc
      local pname = payload.name
      if name == "game.npc.talk" then
        X.pending = nil
        X.talk_now = {area = area, npc = npc, name = pname}
        local n = raw_emit(self, name, payload)
        X.talk_now = nil
        for _, key in ipairs({tostring(npc), pname}) do
          local k = override_key(area, key)
          local found = X.talk_overrides[k]
          if found then
            X.pending = {text = found.text}
            if found.once then X.talk_overrides[k] = nil end
            break
          end
        end
        X.shown = X.pending and X.pending.text or nil     -- what the villager says now (nil: the game's own greeting)
        X.pending = nil
        return n
      end
      -- option: the resident's own words are put aside; only what the handler sets answers
      local aside = {}
      for _, key in ipairs({tostring(npc), pname}) do
        local k = override_key(area, key)
        if X.talk_overrides[k] then aside[k] = X.talk_overrides[k]; X.talk_overrides[k] = nil end
      end
      X.pending = nil
      X.talk_now = {area = area, npc = npc, name = pname}
      local n = raw_emit(self, name, payload)
      X.talk_now = nil
      X.shown = X.pending and X.pending.text or nil
      X.pending = nil
      for k, v in pairs(aside) do
        if not X.talk_overrides[k] and not v.once then X.talk_overrides[k] = v end
      end
      return n
    end
    return raw_emit(self, name, payload)
  end
  return X
end

return Stubs
