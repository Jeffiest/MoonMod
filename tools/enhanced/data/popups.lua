-- popups.lua
-- Every Dayuppy.DisplayMessage(text, lines, width, ms) call in the DarkCloud-Enhanced source (in-dungeon popups).
-- Text is kept as written in C# (\n and colour escapes ^W ^Y ^B ^G ^O ^R unchanged).
-- lines = height, width = chars, ms = display time. Source paths are relative to the DarkCloud-Enhanced source root.
-- Dynamic values are listed in width_expr / ms_expr. Where a C# default applies, see note.

E.data = E.data or {}

E.data.popups = {
  -- CheatCodes.cs:192 : Dayuppy.DisplayMessage("^BCheater!!\n God Mode activated!^W", 2, 30, 3000);
  cheat_godmode_on = { text = "^BCheater!!\n God Mode activated!^W", lines = 2, width = 30, ms = 3000, src = "CheatCodes.cs:192" },
  -- CheatCodes.cs:198 : Dayuppy.DisplayMessage("^RCheat de-activated - God Mode^W", 1, 30, 3000);
  cheat_godmode_off = { text = "^RCheat de-activated - God Mode^W", lines = 1, width = 30, ms = 3000, src = "CheatCodes.cs:198" },
  -- CheatCodes.cs:206 : Dayuppy.DisplayMessage("^BCheater!!\n Broken Dagger acquired!^W", 2, 30, 3000);
  cheat_broken_dagger = { text = "^BCheater!!\n Broken Dagger acquired!^W", lines = 2, width = 30, ms = 3000, src = "CheatCodes.cs:206" },
  -- CheatCodes.cs:213 : Dayuppy.DisplayMessage("^BCheater!!\n Acquired 10 Powerup Powders!!^W", 2, 30, 3000);
  cheat_powerup_powders_10 = { text = "^BCheater!!\n Acquired 10 Powerup Powders!!^W", lines = 2, width = 30, ms = 3000, src = "CheatCodes.cs:213" },
  -- CheatCodes.cs:223 : Dayuppy.DisplayMessage("^BCheater!!\n Acquired Max Gilda!^W", 2, 30, 3000);
  cheat_max_gilda = { text = "^BCheater!!\n Acquired Max Gilda!^W", lines = 2, width = 30, ms = 3000, src = "CheatCodes.cs:223" },
  -- CheatCodes.cs:230 : Dayuppy.DisplayMessage("^BWhat are you doing?^W", 1, 20, 2500);
  cheat_what_are_you_doing = { text = "^BWhat are you doing?^W", lines = 1, width = 20, ms = 2500, src = "CheatCodes.cs:230" },
  -- CheatCodes.cs:237 : Dayuppy.DisplayMessage("^BCheater!!\n Debug Menus Unlocked!\n Have fun and be careful not to crash the game!^W", 3, 50, 5500);
  cheat_debug_menus_unlocked = { text = "^BCheater!!\n Debug Menus Unlocked!\n Have fun and be careful not to crash the game!^W", lines = 3, width = 50, ms = 5500, src = "CheatCodes.cs:237" },
  -- CheatCodes.cs:271 : Dayuppy.DisplayMessage("^BCheater!!\n Unlocked all floors in this dungeon!^W", 2, 40, 3500);
  cheat_unlock_all_floors = { text = "^BCheater!!\n Unlocked all floors in this dungeon!^W", lines = 2, width = 40, ms = 3500, src = "CheatCodes.cs:271" },
  -- Dungeon.cs:279 : Dayuppy.DisplayMessage("DUMMY", 0, 0, 4000, true);
  floor_clear_trigger = { text = "DUMMY", lines = 0, width = 0, ms = 4000, src = "Dungeon.cs:279" },
  -- Dungeon.cs:501 : Dayuppy.DisplayMessage("You completed Macho's quest!\nWell done!", 2, 30, 4000);
  quest_macho_done = { text = "You completed Macho's quest!\nWell done!", lines = 2, width = 30, ms = 4000, src = "Dungeon.cs:501" },
  -- Dungeon.cs:521 : Dayuppy.DisplayMessage("You completed Gob's quest!\nWell done!", 2, 30, 4000);
  quest_gob_done = { text = "You completed Gob's quest!\nWell done!", lines = 2, width = 30, ms = 4000, src = "Dungeon.cs:521" },
  -- Dungeon.cs:541 : Dayuppy.DisplayMessage("You completed Jake's quest!\nWell done!", 2, 30, 4000);
  quest_jake_done = { text = "You completed Jake's quest!\nWell done!", lines = 2, width = 30, ms = 4000, src = "Dungeon.cs:541" },
  -- Dungeon.cs:561 : Dayuppy.DisplayMessage("You completed Chief Bonka´s quest!\nWell done!", 2, 35, 4000);
  quest_bonka_done = { text = "You completed Chief Bonka´s quest!\nWell done!", lines = 2, width = 35, ms = 4000, src = "Dungeon.cs:561" },
  -- Dungeon.cs:693 : Dayuppy.DisplayMessage("A mysterious enemy lurks\naround. Be careful!", 2, 24, 4000);
  mysterious_enemy_warning = { text = "A mysterious enemy lurks\naround. Be careful!", lines = 2, width = 24, ms = 4000, src = "Dungeon.cs:693" },
  -- Dungeon.cs:931 : Dayuppy.DisplayMessage("Samba's quest started!\nClear all enemies using only Dagger!\nUsing a throwable also\ncancels the mission.", 4, 40, 8000);
  samba_quest_started = { text = "Samba's quest started!\nClear all enemies using only Dagger!\nUsing a throwable also\ncancels the mission.", lines = 4, width = 40, ms = 8000, src = "Dungeon.cs:931" },
  -- Dungeon.cs:941 : Dayuppy.DisplayMessage("Samba's quest did not start.\nRe-enter with Dagger equipped.", 2, 30, 4000);
  samba_quest_not_started = { text = "Samba's quest did not start.\nRe-enter with Dagger equipped.", lines = 2, width = 30, ms = 4000, src = "Dungeon.cs:941" },
  -- Dungeon.cs:958 : Dayuppy.DisplayMessage("Samba's quest has been cancelled.\nRe-enter in order to activate it.", 2, 40, 4000);
  samba_quest_cancelled = { text = "Samba's quest has been cancelled.\nRe-enter in order to activate it.", lines = 2, width = 40, ms = 4000, src = "Dungeon.cs:958" },
  -- Dungeon.cs:979 : Dayuppy.DisplayMessage("Samba's quest completed!\nWell done!", 2, 28, 4000);
  samba_quest_completed = { text = "Samba's quest completed!\nWell done!", lines = 2, width = 28, ms = 4000, src = "Dungeon.cs:979" },
  -- Dungeon.cs:995 : Dayuppy.DisplayMessage("Mayor's quest started!\nClear all enemies.\nCannot change character.\nThrowables are not allowed.", 4, 26, 5000);
  mayor_quest_started = { text = "Mayor's quest started!\nClear all enemies.\nCannot change character.\nThrowables are not allowed.", lines = 4, width = 26, ms = 5000, src = "Dungeon.cs:995" },
  -- Dungeon.cs:1006 : Dayuppy.DisplayMessage("Mayor's quest did not start.\nRe-enter with correct ally.", 2, 30, 4000);
  mayor_quest_not_started = { text = "Mayor's quest did not start.\nRe-enter with correct ally.", lines = 2, width = 30, ms = 4000, src = "Dungeon.cs:1006" },
  -- Dungeon.cs:1023 : Dayuppy.DisplayMessage("Mayor's quest has been cancelled.\nRe-enter in order to re-attempt it.", 2, 40, 4000);
  mayor_quest_cancelled = { text = "Mayor's quest has been cancelled.\nRe-enter in order to re-attempt it.", lines = 2, width = 40, ms = 4000, src = "Dungeon.cs:1023" },
  -- Dungeon.cs:1045 : Dayuppy.DisplayMessage("Mayor's quest completed!\nWell done!", 2, 28, 4000);
  mayor_quest_completed = { text = "Mayor's quest completed!\nWell done!", lines = 2, width = 28, ms = 4000, src = "Dungeon.cs:1045" },
  -- Dungeon.cs:1090 : Dayuppy.DisplayMessage("^RAre you sure you want to leave?\n^WPress square to use Escape Powder.", 2, 36, 3000);
  escape_powder_leave_prompt = { text = "^RAre you sure you want to leave?\n^WPress square to use Escape Powder.", lines = 2, width = 36, ms = 3000, src = "Dungeon.cs:1090" },
  -- Dungeon.cs:1160 : Dayuppy.DisplayMessage("Used Repair Powder!", 1, 20, 2000);
  repair_powder_used = { text = "Used Repair Powder!", lines = 1, width = 20, ms = 2000, src = "Dungeon.cs:1160" },
  -- CustomEffects.cs:60 : Dayuppy.DisplayMessage("You can hear an ominous voice\nlaughing 'Rattle me bones!'", 2, 29, 4000);
  ominous_voice_rattle_me_bones = { text = "You can hear an ominous voice\nlaughing 'Rattle me bones!'", lines = 2, width = 29, ms = 4000, src = "CustomEffects.cs:60" },
  -- CustomEffects.cs:175 : Dayuppy.DisplayMessage("The 7th Heaven has blessed\nyou with a gift!", 2, 27, 3500);
  seventh_heaven_gift = { text = "The 7th Heaven has blessed\nyou with a gift!", lines = 2, width = 27, ms = 3500, src = "CustomEffects.cs:175" },
  -- CustomEffects.cs:183 : Dayuppy.DisplayMessage("The 7th Heaven has blessed\nyou with a gift!", 2, 27, 3500);
  seventh_heaven_gift_alt = { text = "The 7th Heaven has blessed\nyou with a gift!", lines = 2, width = 27, ms = 3500, src = "CustomEffects.cs:183" },
  -- CustomEffects.cs:1036 : Dayuppy.DisplayMessage("The Star Breaker sent\nyou a shooting star!", 2, 21);
  star_breaker_shooting_star = { text = "The Star Breaker sent\nyou a shooting star!", lines = 2, width = 21, ms = 8000, src = "CustomEffects.cs:1036" },
  -- note: ms default 8000 (DisplayMessage signature)
  -- Dayuppy.cs:747
  element_changed = { text = "Changed current attribute to {%element%}", lines = 1, width = nil, width_by_element = { [0] = 33, [1] = 32, [2] = 36, [3] = 33, [4] = 33, [5] = 33 }, ms = 1000, src = "Dayuppy.cs:747" },
  -- note: dynamic: element name from elementName[] (Dayuppy.cs:506-512); width_by_element below
  -- CustomEffects.cs:639
  ruby_charge_damage = { text = "Total damage {%damage%}", lines = 1, width_expr = "len(message)", ms_expr = "sleep + 500", src = "CustomEffects.cs:639" },
  -- note: dynamic: width = message.Length, ms = sleep + 500; text is the else-branch of message (CustomEffects.cs:628-635)
  -- CustomEffects.cs:639
  ruby_charge_over_9000 = { text = "Total damage is over 9000", lines = 1, width = 25, ms_expr = "sleep + 500", src = "CustomEffects.cs:639" },
  -- note: dynamic ms = sleep + 500; width = message.Length (=25); if-branch of message (CustomEffects.cs:625-627)
}
