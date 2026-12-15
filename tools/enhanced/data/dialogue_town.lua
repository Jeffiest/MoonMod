-- dialogue_town.lua
-- Town dialogue, talk-menu and side-quest text for the MoonMod port.
-- Transcribed from DarkCloud-Enhanced (Dark Cloud Improved Version) by routine-worker.
-- Notation: ^ -> \n, ¤ -> {page}, Ť/Ӿ/Ʊ/Ʀ/Ų/Ō -> {name1}..{name6}, Ȟ -> {heart}, ´ -> '.
-- {%name%} placeholders are filled at runtime; the C# expression is shown in the comment under each.
-- {%fish_list%} (Dialogues.cs:2100-2125, Mint) = names of the fish not yet caught, in allfish order (index 8 'null' skipped);
--   separator is \n, except {page} after the 4th, 8th and 12th name. Console.WriteLine text is not dialogue and is excluded.
-- talk_options = SetDialogueOptions (Dialogues.cs 1409-1626); sideQuestDialogueOption[0..1] (Dialogues.cs 2249-2250) repeat the Norune and Matataki outside strings and are not copied.
-- Source paths are relative to the DarkCloud-Enhanced source root; line numbers are 1-based.

E.data = E.data or {}

-- TQ-05: "It's finished!" post-event lines, keep NPC order (Dialogues.cs 3143-3204)
E.data.finished_dialogue = {
  norune = {
    { npc = "macho", text = "Fighting is what a person lives for,\nsometimes we forget this and lose\nour way. The most important thing is\nthat we pick ourselves up\nand continue the fight.{page}Never lose your smile my friend.", src = "Dialogues.cs:3143" }, -- [0]
    { npc = "gaffer", text = "Being a merchant as long as I have,\nyou see some pretty amazing things.\nNever would have thought I would\nsee a gem like {name1}'s.", src = "Dialogues.cs:3144" }, -- [1]
    { npc = "gina", text = "Gina had a dream that the Dark Genie\ncame to the village to say sorry,\nwe all had food and played.\nIt was so much fun.", src = "Dialogues.cs:3145" }, -- [2]
    { npc = "laura", text = "Maybe with the Dark Genie out, it\nwill give the Mayor second thoughts\nabout being noisy!{page}For all we know the Genie could\nhave targeted us because of that\nawful commotion caused by the mayor!", src = "Dialogues.cs:3146" }, -- [3]
    { npc = "alnet", text = "Thank you for helping the village\neveryone, make sure {name1} doesn't\nfall for anyone else on his travels or\nelse it would break poor Paige's heart.", src = "Dialogues.cs:3147" }, -- [4]
    { npc = "pike", text = "You know, once this is all said and\ndone, I'll have to reward you all with\na fishing trip as long as you make\nsure everyone behaves.", src = "Dialogues.cs:3148" }, -- [5]
    { npc = "komacho", text = "It's hard to believe that in an instant\nthe Genie was able to destroy our\nvillage, everything we hold dear.{page}You all brought it back,\nwe're in your debt.", src = "Dialogues.cs:3149" }, -- [6]
    { npc = "carl", text = "Don't tell my older sister but I'm\nsecretly planning on joining your\nadventure, I don't tell Alnet or\nshe will get angry!", src = "Dialogues.cs:3150" }, -- [7]
    { npc = "paige", text = "It's hard to believe that Norune Village's\n{name1} is leading a band of warriors\nthat are going to stop the Dark Genie.{page}You're all special in your own way\nbut {name1} is special to me...\nTake care of him.", src = "Dialogues.cs:3151" }, -- [8]
    { npc = "renee", text = "Even after the Genie destroyed our\nvillage, the morning sun continued\nto rise each day, this never changed.{page}I can't imagine losing my son or our\nloved ones like that again. Thank you\nfor helping restore the world.", src = "Dialogues.cs:3152" }, -- [9]
    { npc = "claude", text = "Do you think if we gave the Dark Genie\na box full of candies he would leave\nus all alone? I mean, that works\nfor me all the time.", src = "Dialogues.cs:3153" }, -- [10]
    { npc = "hag", text = "I've been gifted by the Spirits with\nthe ability to foresee the future,\nhowever for the first time I'm\nafraid to use this gift.{page}I'm afraid of what I will see.\nThis Genie is a fearsome opponent\nindeed, be sure to take caution.", src = "Dialogues.cs:3154" }, -- [11]
    { npc = "mayor", text = "Nothing here.", src = "Dialogues.cs:3155" }, -- [12]
  },
  matataki = {
    { npc = "ro", text = "I lived long enough to know that\nit's not easy for people to put aside\ntheir differences to solve a problem,\nbut here we are.{page}The people of Matataki are\nforever in your debt.", src = "Dialogues.cs:3161" }, -- [0]
    { npc = "annie", text = "It brings a tear to my eye seeing\nyoung people band together for a single\ncause, to help save the world\nfrom this cataclysm.{page}Thank you for fixing our\nhome and our lives.", src = "Dialogues.cs:3162" }, -- [1]
    { npc = "momo", text = "Thanks for finishing our home,\ndo you think you can build\na few more stores?{page}Mr.Mustache's shop can be a little\nexpensive and I only have so much\nGilda in my wallet!", src = "Dialogues.cs:3163" }, -- [2]
    { npc = "pao", text = "This village is full of the strongest\nhunters, but you are by far the\nbest builders here.", src = "Dialogues.cs:3164" }, -- [3]
    { npc = "gob", text = "I bet you would have finished\nrebuilding my home if you had\na better diet.{page}Haha, I'm only kidding.\nAny time you feel hungry,\nmy cooking services are yours!", src = "Dialogues.cs:3165" }, -- [4]
    { npc = "kye", text = "Just you wait, in the future we'll\nbe building houses with giant flying\nrobots with huge eyes and hands, it'll\neven be piloted by dwarves!{page}You'll see, you'll all see!", src = "Dialogues.cs:3166" }, -- [5]
    { npc = "baron", text = "Congratulations young warriors,\nyou've made the hunters of Matataki\nvery proud.", src = "Dialogues.cs:3167" }, -- [6]
    { npc = "cacao", text = "My home is whole once again and\nI'm able to write music again.{page}Perhaps I'll write a song about the\nyoung hunter {name3}, son of Fudoh.", src = "Dialogues.cs:3168" }, -- [7]
    { npc = "kululu", text = "You helped me when I was scared...\nthank you very much.", src = "Dialogues.cs:3169" }, -- [8]
    { npc = "bunbuku", text = "Wow, my house is better then it's\never been. Maybe being attacked by\nthe Genie was a blessing!{page}Don't tell the others I said that!", src = "Dialogues.cs:3170" }, -- [9]
    { npc = "couscous", text = "Thank you so much friend, I wish\nI could give you a hug but I don't\nwant to hurt you!", src = "Dialogues.cs:3171" }, -- [10]
    { npc = "mr_mustache", text = "Don't think that I owe you anything\nfor rebuilding my shop, you were\ndoing your civic duty for the\npeople of Matataki.", src = "Dialogues.cs:3172" }, -- [11]
  },
  queens = {
    { npc = "king", text = "The people of Queens owe your group\na great debt of gratitude, but\nremember I owe you nothing now.{page}I could have stopped the Genie myself\nbut the people of Queens needed me.", src = "Dialogues.cs:3177" }, -- [0]
    { npc = "sam", text = "We may not be defeating the Dark\nGenie, but we'll keep Queens and her\npeople safe from criminals like King.", src = "Dialogues.cs:3178" }, -- [1]
    { npc = "ruty", text = "I spent so much time fishing to earn\na living that I forgot to take it\neasy and live life slow.{page}This is the lesson I want to take\nfrom this. Gilda isn't everything, it\ndoesn't hurt to enjoy life every\nnow and then.", src = "Dialogues.cs:3179" }, -- [2]
    { npc = "suzy", text = "You know, I'm not as strong as you all\nbut I do want to be stronger.{page}I guess what I'm trying to say is\nthat where we are today isn't where\nwe will be tomorrow.", src = "Dialogues.cs:3180" }, -- [3]
    { npc = "lana", text = "Thank you for all your help, it's\nscary to think that the Dark Genie\nmade everything on Terra disappear\nin the blink of an eye.{page}Where would we be without your help?", src = "Dialogues.cs:3181" }, -- [4]
    { npc = "basker", text = "Thanks to you I can get back to\nbusiness, I hope King doesn't decide\nto raise taxes again.", src = "Dialogues.cs:3182" }, -- [5]
    { npc = "stew", text = "King is getting ready to run for mayor.\nDefeating the Dark Genie is\nour #1 campaign goal.", src = "Dialogues.cs:3183" }, -- [6]
    { npc = "joker", text = "Who knows, maybe when the Dark Genie\nobliterates the world, more rare\ngems will resurface.{page}However, destroying the world would\nbe bad for business...\nYou all need to stop him.", src = "Dialogues.cs:3184" }, -- [7]
    { npc = "phil", text = "What happened in Queens with La Saia\nis nothing short of tragic, but\ntoday we stand before many brave\nwarriors who are taking a stand\nto save all of Terra.{page}May you find peace in your journey.", src = "Dialogues.cs:3185" }, -- [8]
    { npc = "jake", text = "Being King's assistant is a big job,\nmuch more challenging than fighting\nthat Dark Genie wimp.", src = "Dialogues.cs:3186" }, -- [9]
    { npc = "wilder", text = "I'm not surprised that you all\nfixed up the police station.{page}You're led by {name1} from Norune\nand he learned everything he knows\nfrom my family in Norune haha!", src = "Dialogues.cs:3187" }, -- [10]
    { npc = "yaya", text = "I heard from the other villagers\nthat you were all complaining about\nmy Pumpkin Panty Fortune Telling.{page}You know as much as me that if it\nwasn't for my services, your quest\nwould not have moved forward!", src = "Dialogues.cs:3188" }, -- [11]
    { npc = "jack", text = "Jack's shop is back in business,\nif you ever need weapons or powders\nI'm your guy! Just don't let\nSheriff Wilder know.", src = "Dialogues.cs:3189" }, -- [12]
  },
  muska = {
    { npc = "jibubu", text = "To think that someone of your beauty\nstandards actually rebuilt my house\ndown to the last elegant detail.", src = "Dialogues.cs:3194" }, -- [0]
    { npc = "chief_bonka", text = "In the blink of an eye everything\ndisappeared: villagers, animals,\nall life in the desert.{page}The Genie is always going to be a\nthreat to the world. The last thing\nwe should do is continue these\nage old tribal conflicts.{page}Thank you for your help.", src = "Dialogues.cs:3195" }, -- [1]
    { npc = "zabo", text = "Hey thanks for fixing up the place!\nI was really worried, I thought that\nI may have to find somewhere\nelse to live!{page}Home is where the heart is and\nI'm forever greatful.", src = "Dialogues.cs:3196" }, -- [2]
    { npc = "mikara", text = "Words cannot express the gratitude that\nall the villagers have for you.{page}Thank you for all the hard work.", src = "Dialogues.cs:3197" }, -- [3]
    { npc = "nagita", text = "Hmph... I guess you did a good job\nputting our house back together.", src = "Dialogues.cs:3198" }, -- [4]
    { npc = "devia", text = "Thank you so much for fixing our home,\nI can't believe that the Dark Genie\nactually had us trapped in those\nweird bubbles.", src = "Dialogues.cs:3199" }, -- [5]
    { npc = "enga", text = "Never in all my years would I have\nthought that everything in Muska Racka\nwould disappear the way that it did.{page}I'm very pleased with my house,\nthank you.", src = "Dialogues.cs:3200" }, -- [6]
    { npc = "brooke", text = "Many warriors have come and gone,\nyour group is special.{page}Keep fighting the darkness and\nnever give up. Things won't be easy\nmoving forward. I am in your debt.", src = "Dialogues.cs:3201" }, -- [7]
    { npc = "gron", text = "You must be real proud of yourself\nrebuilding this jail cell, would it\nhave killed you to not include\nthe locked gate?", src = "Dialogues.cs:3202" }, -- [8]
    { npc = "toto", text = "When I get older I want to join you\non your adventures. Old Enga has\neven been teaching me how to fight!", src = "Dialogues.cs:3203" }, -- [9]
    { npc = "gosuke", text = "Wait, how are you reading this?", src = "Dialogues.cs:3204" }, -- [10]
  },
}

-- TQ-06: talk-menu option text written at addr (SetDialogueOptions). Lines are menu strings, ^ -> \n.
E.data.talk_options = {
  norune = {
    outside = { addr = 0x206492F6, text = "Hello.\n  How should I rebuild Norune?\n  It's finished!\n  Do you have any sidequests?", src = "Dialogues.cs:1417" },
    storage_hag = { addr = 0x20649364, text = "   Can I check in some items?\n  Hello.\n  How should I rebuild Norune?\n  It's finished!", src = "Dialogues.cs:1425" },
    storage_int_minus1 = { addr = 0x206492F6, text = "Hello.\n  Do you have any sidequests?", src = "Dialogues.cs:1432" },
    storage_other = { addr = 0x206492F6, text = "Hello.\n  How should I rebuild Norune?\n  It's finished!\n  Do you have any sidequests?", src = "Dialogues.cs:1438" },
  },
  matataki = {
    outside = { addr = 0x20649306, text = "Hello.\n  How should I rebuild Matataki Village?\n  It's finished!\n  Do you have any sidequests?", src = "Dialogues.cs:1449" },
    storage_couscous = { addr = 0x2064938A, text = "  Can I check in some items?\n  Hello.\n  How should I rebuild Matataki Village?\n  It's finished!", src = "Dialogues.cs:1457" },
    storage_other = { addr = 0x20649306, text = "Hello.\n  How should I rebuild Matataki Village?\n  It's finished!\n  Do you have any sidequests?", src = "Dialogues.cs:1464" },
  },
  queens = {
    outside = { addr = 0x206492DA, text = "Hi.\n  Any requests for rebuilding Queens?\n  It's finished!\n  Do you have any sidequests?", src = "Dialogues.cs:1475" },
    storage_basker = { addr = 0x20649354, text = "  Can I check in some items?\n  Hello.\n  Any requests for rebuilding Queens?\n  It's finished!", src = "Dialogues.cs:1483" },
    storage_other = { addr = 0x206492DA, text = "Hi.\n  Any requests for rebuilding Queens?\n  It's finished!\n  Do you have any sidequests?", src = "Dialogues.cs:1490" },
  },
  muska = {
    outside = { addr = 0x20649288, text = "Hello.\n  Any requests for building Muska Racka?\n  It's finished!\n  Do you have any sidequests?", src = "Dialogues.cs:1501" },
    storage_enga = { addr = 0x2064930C, text = "  Can I check in some items?\n  Hello.\n  Any requests for building Muska Racka?\n  It's finished!", src = "Dialogues.cs:1509" },
    storage_other = { addr = 0x20649288, text = "Hi.\n  Any requests for building Muska Racka?\n  It's finished!\n  Do you have any sidequests?", src = "Dialogues.cs:1516" },
  },
  yellow_drops = {
    shop = { addr = 0x20649004, text = "Can I shop here?\n  Hello.\n  Do you have any sidequests?", src = "Dialogues.cs:1529" },
    storage = { addr = 0x20649004, text = "Can I check in some items?\n  Hello.\n  Do you have any sidequests?", src = "Dialogues.cs:1536" },
  },
}

E.data.town_text = {
  -- TQ-09: fishing disabled while an ally is active (Dialogues.cs 1696-1774)
  fishing_disabled = {
    norune = "Only {name1} is able to fish here.", -- Dialogues.cs:1698
  },
  -- TQ-10: Fairy King fix in Renee's house (Dialogues.cs 1776-1838)
  fairy_king_renee_house = "You can call your allies everywhere\nin the world, but however...", -- Dialogues.cs:1778
  -- TQ-11: new-game intro text, written at 0x20370A4E (Dialogues.cs 1840-1902)
  intro_norune_new_game = "Wait...{page}Have you already done\nthis before?{page}Hmm... well,\nwhatever the case is...{page}Prepare for a great journey,\nor should I say...{page}An Enhanced journey!!", -- Dialogues.cs:1842
  -- Default reply when the side-quest option is used on an NPC with no quest (also
  -- Dialogues.cs 551, 584, 589, 641, 672, 732, 771, 819, 846 with the same text)
  default_sidequest_reply = "Sorry, I don't have any quests currently.", -- Dialogues.cs:546
  -- TQ-23: flavour replies for NPCs without a quest, per NPC id
  sidequest_flavour = {
    -- Norune (area 0). Condition: none, inside the sidequest branch.
    { id = 12849, npc = "claude", area = 0, text = "I needed your help earlier,\nbut I'm okay now.{page}You see, I slipped on this\npink thing which made me all\nslow and slimey.{page}Well, I survived from that disaster.", src = "Dialogues.cs:536" },
    -- Norune (area 0). Condition: active character is Toan (ReadInt(0x2029AA0E) == 1680945251).
    { id = 14640, npc = "paige", area = 0, text = "Did you buy bombs from Gaffer's shop?\nPlease be careful {name1},\nI just want you to come home safely.", src = "Dialogues.cs:542" },
    -- Matataki (area 1). Condition: none.
    { id = 14386, npc = "cacao", area = 1, text = "I wish you happened to be there.{page}One day I accidentally ventured\ntoo deep into the forest and\nwas surronded by monsters.{page}Luckily, I had this red pouch which\nallowed me to get back to safety.", src = "Dialogues.cs:633" },
    -- Matataki (area 1). Condition: none.
    { id = 13106, npc = "momo", area = 1, text = "Unless I was made of Gilda, I wouldn't\nbuy fish bait from Mr. Mustache.\nWith the right weapon, you can find\nplenty of bait in the forest.", src = "Dialogues.cs:637" },
    -- Queens (area 2). Condition: CheckItemQuestReward(241, true, false) is true (Magical Lamp in bag).
    { id = 13107, npc = "king", area = 2, text = "What do you want?{page}Wait... that lamp...{page}...that cursed lamp...{page}NO! Get it away from me!", src = "Dialogues.cs:719" },
    -- Queens (area 2). Condition: Magical Lamp NOT in bag.
    { id = 13107, npc = "king", area = 2, text = "I don't need you to do sidequests,\nthose are for my henchmen.", src = "Dialogues.cs:723" },
    -- Queens (area 2). Condition: none. NPC name per inv-town-quests TQ-23 is 'lana', but queensCharacters index 10 is 'wilder' (see report).
    { id = 13364, npc = "lana_or_wilder", area = 2, text = "There was a large fight a while ago.{page}I almost wanted to call you for help.\nThere was this thief who suddenly\ntook a sip of something and\nbecame more powerful.{page}Thanks to the strength of Macho\nBrothers's bloodline, I was able\nto deal with him myself.", src = "Dialogues.cs:728" },
    -- Muska Racka (area 3). Condition: none (NPC in cell).
    { id = 13877, npc = "gron", area = 3, text = "How about you get me out of here?{page}I wish I had something to\nblow up this darn door.{page}Oh wait, I probably shouldn't\nbe in the cell then.", src = "Dialogues.cs:815" },
  },
}

-- TQ-13..TQ-22 quest and side-quest text. Templates use {%name%}; see the C# comment under each.
E.data.quest_text = {
  pickle = {
    intro = "Hey there, wanderer! Would you like\nto know your collection progress?\nWhenever you talk to me, I'll check\nyour obtained items and weapons.{page}You need to be either carrying them\nor have them in your storage.{page}Can you make it to the 100% collection?\nIt won't be easy, but if you commit\nto it, you can achieve anything!\nGood luck!", -- Dialogues.cs:2253
    data_template_unused = "You have collected:\nX / Y obtainable items\nX / Y obtainable weapons", -- Dialogues.cs:2254
    cheat_suffix = "{page}I hope you didn't\nuse any cheats!... right?", -- Dialogues.cs:892
    complete_reward = "WOW! Congratulations,\nyou've actually done it!\nYou collected everything!{page}As a present, have this old key.\nYou should totally try\nif you can use it somewhere!{%cheat_suffix%}", -- Dialogues.cs:895
       -- C#: "WOW! Congratulations,^you´ve actually done it!^You collected everything!¤As a present, have this old key.^You should totally try^if you can use it somewhere!" + cheatdialogue
    incomplete = "Hmm, seems like you don't have\n100% collection yet. Don't worry,\nit's a massive achievement to reach!{page}Keep in mind that all quest items and\ncharacter stat-boosting items are not\npart of the collection.\nGood luck!", -- Dialogues.cs:905
    collected_template = "You have collected:\n{%obtained%} / {%total%} obtainable items and attachments\n{%ult%} / {%ult_total%} obtainable ultimate weapons\n{%secret%} / {%secret_total%} secret items{page}{%extra%}", -- Dialogues.cs:908
       -- C#: "You have collected:^" + obtainedItems + " / " + allitems + " obtainable items and attachments^" + obtainedUltWeapons + " / " + obtainableUltWeapons.Length +" obtainable ultimate weapons^" + obtainedSecretItems + " / " + obtainableSecretItems.Length +" secret items¤" + brownbooPickleExtraDialogue
  },
  mint = {
    talk_first = "Do you like fishing?\nI have a great challenge for you.{page}Catch all 17 different types of fish,\nand I will reward you with a rare item!{page}You can talk to me again\nto know your current progress.", -- Dialogues.cs:922
    already_has_reward = "I already gave you my reward,\nbut if you somehow lose it you\ncan ask for another!", -- Dialogues.cs:932
    complete_reward = "So you have completed my challenge?{page}Cool, you truly are a Master of Fishing!\nHere, have this rare book that\nI found the other day.{page}I don't know what it does, but\nmaybe some people collect them.", -- Dialogues.cs:938
    lost_reward_reclaim = "What? You lost the reward??{page}Well, I have another one here,\ndon't lose it again!", -- Dialogues.cs:942
    incomplete_template = "You still have to\nfind the following fish:{page}{%fish_list%}{page}Come back when you have caught them!\nGood luck!", -- Dialogues.cs:948
       -- C#: "You still have to^find the following fish:¤" + fishToFind + "¤Come back when you have caught them!^Good luck!"
  },
  cool = {
    legend_demon_shaft_locked = "Have you heard about this?{page}There is a legend that somewhere at\nnorth-east of the Matataki Village,\nyou can find an very long evil tower.{page}If you happen to find it, come back\nto me. I might have more to tell.", -- Dialogues.cs:958
    artifact_demon_shaft_unlocked = "According to a legend, there is a\nrare artifact hidden somewhere in\nthe darkness of the Demon Shaft.{page}I heard it's so valuable that\nnot even money can buy it.", -- Dialogues.cs:962
    lamp_in_inventory = "What's that?\nYou found the rare artifact?{page}Magical lamp... hmmm....{page}If you don't know what to do with it,\nyou should try speaking to someone\nin Queens, there's plenty of\nartifact merchandise.", -- Dialogues.cs:970
    lamp_not_found = "Have you found the Demon Shaft's\nlegendary artifact yet? Try searching\nbehind every stone and WALL.", -- Dialogues.cs:974
    default_non_ally = "Hello.", -- Dialogues.cs:996
  },
  ledan = {
    boss_not_found = "Have you seen our Boss anywhere?{page}Go search for him first.\nCome back to me if you find him.", -- Dialogues.cs:1027
    intro_progress0 = "I have an extremely valuable crystal.{page}I know you are strong,\nbut if you want my crystal, you need\nto prove that you are smart as well!{page}I have a puzzle for you.\nTalk to me again if you\nwish to know more.", -- Dialogues.cs:1031
    puzzle_hint = "I want you to show me certain\nfour items in a correct order. Place\nthose items in the first four slots\nof your inventory.{page}What are the items?\nI'm not straight up telling them!\nHowever...{page}In the Blue Terra, your homeworld,\nyou might have met some people\nwho needed something.{page}Perhaps they are the\nclue to the right answer?", -- Dialogues.cs:1046
    solved = "That's correct, well done!\nYou solved the puzzle!{page}As a reward, have this\nultra-rare Magical Crystal.{page}While this is in your inventory,\nit works similar to the\nMagical Crystal you find in the\ndungeons, but it is always activated!{page}Also, the Magical Crystal you\nfind in dungeons gets replaced\nwith extra loot. Worth it, right?", -- Dialogues.cs:1041
    already_rewarded = "I already gave you my reward,\nyou don't need a second crystal!", -- Dialogues.cs:1051
  },
  samba_storage = {
    boss_not_found = "Have you seen our Boss anywhere?{page}Go search for him first.\nCome back to me if you find him.", -- Dialogues.cs:1064
    challenge_first = "I have a challenge to test\nyour true strength.{page}If you can conquer Moon Sea Floor 7's\nbackside only with {name1} and\nonly using Dagger, you can have\nmy reward.{page}The healing fountains are also\ndisabled there, so be sure to stock up.", -- Dialogues.cs:1069
    challenge_repeat = "If you can conquer Moon Sea Floor 7's\nbackside only with {name1} and\nonly using Dagger, you can have\nmy reward.{page}The healing fountains are also\ndisabled there, so be sure to stock up.", -- Dialogues.cs:1076
    reward = "You completed the challenge? Extraordinary!{page}Here, you can have this special Map.{page}While this is in your inventory,\nit works similar to the Map you find\nin the dungeons, but it is\nalways activated!{page}Also, the Map you find in dungeons\ngets replaced with extra loot.\nPretty cool, huh?", -- Dialogues.cs:1080
    already_rewarded = "I already gave you my reward,\nyou don't need a second map!", -- Dialogues.cs:1086
  },
  monster = {
    macho = {
      assign_template = "Your quest is to defeat at least\n{%count%} {%enemy%} in {%dungeon%}.\nGood luck!", -- SideQuestManager.cs:107
         -- C#: "Your quest is to defeat at least^" + generatedEnemyKillsNeeded + " " + generatedEnemyName + " in " + generatedMonsterQuestDungeon + ".^Good luck!"
      still_on_quest_template = "You're still on the quest to defeat\n{%enemy%} in {%dungeon%},\njust {%count%} left!", -- SideQuestManager.cs:113
         -- C#: "You´re still on the quest to defeat^" + generatedEnemyName + " in " + generatedMonsterQuestDungeon + ",^just " + generatedEnemyKillsNeeded + " left!"
      completed = "Well done, you completed it!\nHere's your reward: a Powerup Powder!", -- SideQuestManager.cs:117
      intro = "Prove me your true strength!\nI can assign you some\nMonster Slaying quests.{page}The Monster Slayer quests are\ntasks to kill a random amount\nof random enemies in any dungeon\nyou have unlocked.{page}Talk to me again to get your first quest!", -- SideQuestManager.cs:122
    },
    gob = {
      assign_template = "Your quest is to defeat at least\n{%count%} {%enemy%} in {%dungeon%}.\nGood luck!", -- SideQuestManager.cs:134
         -- C#: "Your quest is to defeat at least^" + generatedEnemyKillsNeeded + " " + generatedEnemyName + " in " + generatedMonsterQuestDungeon + ".^Good luck!"
      still_on_quest_template = "You're still on the quest to defeat\n{%enemy%} in {%dungeon%},\njust {%count%} left!", -- SideQuestManager.cs:140
         -- C#: "You´re still on the quest to defeat^" + generatedEnemyName + " in " + generatedMonsterQuestDungeon + ",^just " + generatedEnemyKillsNeeded + " left!"
      completed = "Well done, you completed it!\nHere's your reward: a Powerup Powder!", -- SideQuestManager.cs:144
      intro = "I might be a cook, but I'm also\na hunter, and I respect those\nwho can fight.{page}That being said, I can assign you\nsome Monster Slaying quests.", -- SideQuestManager.cs:149
    },
    jake = {
      assign_template = "Your quest is to defeat at least\n{%count%} {%enemy%} in {%dungeon%}.\nGood luck!", -- SideQuestManager.cs:161
         -- C#: "Your quest is to defeat at least^" + generatedEnemyKillsNeeded + " " + generatedEnemyName + " in " + generatedMonsterQuestDungeon + ".^Good luck!"
      still_on_quest_template = "You're still on the quest to defeat\n{%enemy%} in {%dungeon%},\njust {%count%} left!", -- SideQuestManager.cs:167
         -- C#: "You´re still on the quest to defeat^" + generatedEnemyName + " in " + generatedMonsterQuestDungeon + ",^just " + generatedEnemyKillsNeeded + " left!"
      completed = "Well done, you completed it!\nHere's your reward: a Powerup Powder!", -- SideQuestManager.cs:171
      intro = "A message from King:\nTo gain more reputation for the\nelections, we need to show that we\ncan be strong.{page}How about you kill some evil monsters\nand let us take the credit?{page}I can assign you Monster Slaying quests.", -- SideQuestManager.cs:176
    },
    bonka = {
      assign_template = "Your quest is to defeat at least\n{%count%} {%enemy%} in {%dungeon%}.\nGood luck!", -- SideQuestManager.cs:188
         -- C#: "Your quest is to defeat at least^" + generatedEnemyKillsNeeded + " " + generatedEnemyName + " in " + generatedMonsterQuestDungeon + ".^Good luck!"
      still_on_quest_template = "You're still on the quest to defeat\n{%enemy%} in {%dungeon%},\njust {%count%} left!", -- SideQuestManager.cs:194
         -- C#: "You´re still on the quest to defeat^" + generatedEnemyName + " in " + generatedMonsterQuestDungeon + ",^just " + generatedEnemyKillsNeeded + " left!"
      completed = "Well done, you completed it!\nHere's your reward: a Powerup Powder!", -- SideQuestManager.cs:198
      intro = "To survive against the fearful\nenemies in your travels, you can\nalways use some training.{page}I can assign you some Monster Slaying\nquests.", -- SideQuestManager.cs:203
    },
  },
  fishing = {
    pike = {
      assign_catch_template = "Your quest is to catch\n{%count%} {%fish%} at the Norune Pond.\nGood luck!", -- SideQuestManager.cs:220
         -- C#: "Your quest is to catch^" + generatedNeededFishCount + " " + generatedFishName + " at the Norune Pond.^Good luck!"
      assign_size_template = "Your quest is to catch any fish\nof a size from {%min%} cm to {%max%} cm\nat the Norune Pond.\nGood luck!", -- SideQuestManager.cs:226
         -- C#: "Your quest is to catch any fish^of a size from " + generatedMinFishSize + " cm to " + generatedMaxFishSize + " cm^at the Norune Pond.^Good luck!"
      still_catch_template = "You're still on the quest to catch\n{%fish%} at the Norune Pond,\njust {%count%} left!", -- SideQuestManager.cs:234
         -- C#: "You´re still on the quest to catch^" + generatedFishName + " at the Norune Pond,^just " + generatedNeededFishCount + " left!"
      still_size_template = "You're still on the quest to catch any\nfish of a size from {%min%} cm to {%max%} cm\nat the Norune Pond.\nGood luck!", -- SideQuestManager.cs:239
         -- C#: "You´re still on the quest to catch any^fish of a size from " + generatedMinFishSize + " cm to " + generatedMaxFishSize + " cm^at the Norune Pond.^Good luck!"
      complete = "Nicely done!\nHere's your reward: {%points%} Fishing Points!", -- SideQuestManager.cs:252
         -- C#: "Nicely done!^Here´s your reward: " + fishingPoints + " Fishing Points!"
      intro = "Oh, I bet you can already guess what\nI have in store for you.{page}That's right, Fishing Quests!{page}There are 2 types of fishing quests,\nand whenever you talk to me,\nI can assign you one of them.{page}I hope you like fishing!", -- SideQuestManager.cs:257
    },
    pao = {
      assign_catch_pond_template = "Your quest is to catch\n{%count%} {%fish%} at the\nMatataki Pond. Good luck!", -- SideQuestManager.cs:277
         -- C#: "Your quest is to catch^" + generatedNeededFishCount + " " + generatedFishName + " at the^Matataki Pond. Good luck!"
      assign_catch_waterfall_template = "Your quest is to catch\n{%count%} {%fish%} at the\nMatataki Waterfall. Good luck!", -- SideQuestManager.cs:281
         -- C#: "Your quest is to catch^" + generatedNeededFishCount + " " + generatedFishName + " at the^Matataki Waterfall. Good luck!"
      assign_catch_anywhere_template = "Your quest is to catch\n{%count%} {%fish%} anywhere in\nMatataki Village. Good luck!", -- SideQuestManager.cs:285
         -- C#: "Your quest is to catch^" + generatedNeededFishCount + " " + generatedFishName + " anywhere in^Matataki Village. Good luck!"
      assign_size_template = "Your quest is to catch any fish\nof a size from {%min%} cm to {%max%} cm\nanywhere in Matataki Village.\nGood luck!", -- SideQuestManager.cs:292
         -- C#: "Your quest is to catch any fish^of a size from " + generatedMinFishSize + " cm to " + generatedMaxFishSize + " cm^anywhere in Matataki Village.^Good luck!"
      still_catch_pond_template = "You're still on the quest to catch\n{%fish%} at the Matataki Pond,\njust {%count%} left!", -- SideQuestManager.cs:303
         -- C#: "You´re still on the quest to catch^" + generatedFishName + " at the Matataki Pond,^just " + generatedNeededFishCount + " left!"
      still_catch_waterfall_template = "You're still on the quest to catch\n{%fish%} at the Matataki\nWaterfall, just {%count%} left!", -- SideQuestManager.cs:307
         -- C#: "You´re still on the quest to catch^" + generatedFishName + " at the Matataki^Waterfall, just " + generatedNeededFishCount + " left!"
      still_catch_anywhere_template = "You're still on the quest to catch\n{%fish%} anywhere in Matataki\nVillage, just {%count%} left!", -- SideQuestManager.cs:311
         -- C#: "You´re still on the quest to catch^" + generatedFishName + " anywhere in Matataki^Village, just " + generatedNeededFishCount + " left!"
      still_size_template = "You're still on the quest to catch any\nfish of a size from {%min%} cm to {%max%} cm\nanywhere in Matataki Village.\nGood luck!", -- SideQuestManager.cs:317
         -- C#: "You´re still on the quest to catch any^fish of a size from " + generatedMinFishSize + " cm to " + generatedMaxFishSize + " cm^anywhere in Matataki Village.^Good luck!"
      complete = "Nicely done!\nHere's your reward: {%points%} Fishing Points!", -- SideQuestManager.cs:331
         -- C#: "Nicely done!^Here´s your reward: " + fishingPoints + " Fishing Points!"
      intro = "Show me your hunting skills!{page}Wait, you don't hunt anything?{page}Well, I guess fishing could count\nas hunting. I can give you some\nFishing Quests.{page}Keep in mind that there are two\nfishing locations here!", -- SideQuestManager.cs:336
    },
    sam = {
      assign_catch_hint_template = "Your quest is to catch\n{%count%} {%fish%} at the Queens Sea.{page}Additionally, if you can complete\n{%left%} more quests for me, I'll give\nyou a special reward!", -- SideQuestManager.cs:358
         -- C#: "Your quest is to catch^" + generatedNeededFishCount + " " + generatedFishName + " at the Queens Sea.¤Additionally, if you can complete^" + questsLeft + " more quests for me, I´ll give^you a special reward!"
      assign_catch_template = "Your quest is to catch\n{%count%} {%fish%} at the Queens Sea.\nGood luck!", -- SideQuestManager.cs:362
         -- C#: "Your quest is to catch^" + generatedNeededFishCount + " " + generatedFishName + " at the Queens Sea.^Good luck!"
      assign_size_hint_template = "Your quest is to catch any fish\nof a size from {%min%} cm to {%max%} cm\nat the Queens Sea.{page}Additionally, if you can complete\n{%left%} more quests for me, I'll give\nyou a special reward!", -- SideQuestManager.cs:372
         -- C#: "Your quest is to catch any fish^of a size from " + generatedMinFishSize + " cm to " + generatedMaxFishSize + " cm^at the Queens Sea.¤Additionally, if you can complete^" + questsLeft + " more quests for me, I´ll give^you a special reward!"
      assign_size_template = "Your quest is to catch any fish\nof a size from {%min%} cm to {%max%} cm\nat the Queens Sea.\nGood luck!", -- SideQuestManager.cs:376
         -- C#: "Your quest is to catch any fish^of a size from " + generatedMinFishSize + " cm to " + generatedMaxFishSize + " cm^at the Queens Sea.^Good luck!"
      still_catch_hint_template = "You're still on the quest to catch\n{%fish%} at the Queens Sea,\njust {%count%} left!{page}Additionally, if you can complete\n{%left%} more quests for me, I'll give\nyou a special reward!", -- SideQuestManager.cs:388
         -- C#: "You´re still on the quest to catch^" + generatedFishName + " at the Queens Sea,^just " + generatedNeededFishCount + " left!¤Additionally, if you can complete^" + questsLeft + " more quests for me, I´ll give^you a special reward!"
      still_catch_template = "You're still on the quest to catch\n{%fish%} at the Queens Sea,\njust {%count%} left!", -- SideQuestManager.cs:392
         -- C#: "You´re still on the quest to catch^" + generatedFishName + " at the Queens Sea,^just " + generatedNeededFishCount + " left!"
      still_size_hint_template = "You're still on the quest to catch any\nfish of a size from {%min%} cm to {%max%} cm\nat the Queens Sea.{page}Additionally, if you can complete\n{%left%} more quests for me, I'll give\nyou a special reward!", -- SideQuestManager.cs:401
         -- C#: "You´re still on the quest to catch any^fish of a size from " + generatedMinFishSize + " cm to " + generatedMaxFishSize + " cm^at the Queens Sea.¤Additionally, if you can complete^" + questsLeft + " more quests for me, I´ll give^you a special reward!"
      still_size_template = "You're still on the quest to catch any\nfish of a size from {%min%} cm to {%max%} cm\nat the Queens Sea.\nGood luck!", -- SideQuestManager.cs:405
         -- C#: "You´re still on the quest to catch any^fish of a size from " + generatedMinFishSize + " cm to " + generatedMaxFishSize + " cm^at the Queens Sea.^Good luck!"
      three_quests_done = "Awesome,\nyou completed 3 quests for me!{page}As a special reward, you can now\nsee the fish at the Queens Sea!\nCool, right?{page}I'll also give the regular quest\nreward: here's {%points%} fishing points!", -- SideQuestManager.cs:422
         -- C#: "Awesome,^you completed 3 quests for me!¤As a special reward, you can now^see the fish at the Queens Sea!^Cool, right?¤I´ll also give the regular quest^reward: here´s " + fishingPoints + " fishing points!"
      complete_hint_template = "Nicely done!\nHere's your reward: {%points%} Fishing Points!{page}If you can complete {%left%} more quests for\nme, I'll give you a special reward!", -- SideQuestManager.cs:428
         -- C#: "Nicely done!^Here´s your reward: " + fishingPoints + " Fishing Points!¤If you can complete " + questsLeft + " more quests for^me, I´ll give you a special reward!"
      complete = "Nicely done!\nHere's your reward: {%points%} Fishing Points!", -- SideQuestManager.cs:432
         -- C#: "Nicely done!^Here´s your reward: " + fishingPoints + " Fishing Points!"
      intro = "Fighting monsters in the dungeons\nmust be exhausting.{page}Why don't you relax with\nsome Fishing Quests?{page}Talk to me for Fishing Quests...\noh by the way, I also have\na special reward!", -- SideQuestManager.cs:438
    },
    devia = {
      assign_catch_template = "Your quest is to catch\n{%count%} {%fish%} at the Oasis.\nGood luck!", -- SideQuestManager.cs:455
         -- C#: "Your quest is to catch^" + generatedNeededFishCount + " " + generatedFishName + " at the Oasis.^Good luck!"
      assign_size_template = "Your quest is to catch any fish\nof a size from {%min%} cm to {%max%} cm\nat the Oasis.\nGood luck!", -- SideQuestManager.cs:461
         -- C#: "Your quest is to catch any fish^of a size from " + generatedMinFishSize + " cm to " + generatedMaxFishSize + " cm^at the Oasis.^Good luck!"
      still_catch_template = "You're still on the quest to catch\n{%fish%} at the Oasis,\njust {%count%} left!", -- SideQuestManager.cs:469
         -- C#: "You´re still on the quest to catch^" + generatedFishName + " at the Oasis,^just " + generatedNeededFishCount + " left!"
      still_size_template = "You're still on the quest to catch any\nfish of a size from {%min%} cm to {%max%} cm\nat the Oasis.\nGood luck!", -- SideQuestManager.cs:474
         -- C#: "You´re still on the quest to catch any^fish of a size from " + generatedMinFishSize + " cm to " + generatedMaxFishSize + " cm^at the Oasis.^Good luck!"
      complete = "Nicely done!\nHere's your reward: {%points%} Fishing Points!", -- SideQuestManager.cs:487
         -- C#: "Nicely done!^Here´s your reward: " + fishingPoints + " Fishing Points!"
      intro = "I heard some tourists like to fish at\nthe Oasis, since you can apparently\nfind rare fish in there.{page}And speaking of fishing... would you\nlike some Fishing Quests?", -- SideQuestManager.cs:492
    },
  },
  rumour = {
    laura = {
      intro = "I heard some whispers that if\nyou venture to the backfloors in the\nDivine Beast Cave, you might\ncome across a rare item.{page}Apparently it's a some\nkind of powder.", -- SideQuestManager.cs:501
      item_found = "Oh, you found it? Great!\nIt's a medusa powder?{page}You ask me how to use it?\nSorry, I don't know what it is.", -- SideQuestManager.cs:508
      item_not_found = "Did you find that rare item yet?\nApparently it can be found somewhere in\nthe backfloors of Divine Beast Cave.", -- SideQuestManager.cs:512
    },
    ro = {
      intro = "One of the Wise Owl Forest's owls\ntold me that somewhere deep at the\nbacksides of the Forest, you can\nfind some mysterious item.{page}It's said to be an ancient item, and\nof which purpose had never been\nable to be fulfilled.", -- SideQuestManager.cs:522
      item_found = "You have acquired the ancient item?\nYou say it's a warp powder?{page}Hmmm, something like that sounds too\npowerful, maybe that's why it hasn't\nbeen able to show its potential.", -- SideQuestManager.cs:529
      item_not_found = "Have you found the ancient item yet?\nIt's said to be somewhere at the\nbackfloors of Wise Owl Forest.", -- SideQuestManager.cs:533
    },
    phil = {
      intro = "There are some more details I\ndidn't tell you about the Queen.{page}It's rumoured that when she sank\nto the bottom of the Shipwreck,\nher wedding ring got lost.{page}The ring might still be somewhere\ndeep in the Shipwreck. Do you\nthink you can find it?", -- SideQuestManager.cs:543
      item_found = "You found the Queen's wedding ring?\nI see, so the rumours were true!\nInteresting.{page}You can keep the ring, who knows\nwhere you might need it\nin your adventure.", -- SideQuestManager.cs:550
      item_not_found = "The Queen's wedding ring could\nbe hiding somewhere at the backside\nof Shipwreck. Good luck searching!", -- SideQuestManager.cs:554
    },
    zabo = {
      intro = "A long time ago, there used to be\nthis rare and mysterious yellow\npowder, and no, I'm not talking\nabout repair powder.{page}The true details of this powder are\nunknown, but the ancients might have\nleft one at the dark side of\nthe Sun & Moon Temple.", -- SideQuestManager.cs:564
      item_found = "I see that you have found the\nmysterious powder. I believe the\nancients used to call it\na Hardening Powder.{page}I wish we knew more about it.", -- SideQuestManager.cs:571
      item_not_found = "Did you find the powder yet?\nThere might still be one somewhere at\nthe dark side of Sun & Moon Temple.", -- SideQuestManager.cs:575
    },
  },
  mayor = {
    phase0 = {
      bonus_unlock_talk = "Woah, you truly are something!{page}You know what?\nSince you proved your determination\nto collect everything, how about\ndoing some bonus sidequests?{page}You already got so far, so why not\nkeep going, right?", -- SideQuestManager.cs:588
      chronicle2_owned = "You conquered the Demon Shaft?\nWell done!{page}Unfortunately you're still not\nready for my quests.{page}Come back when you've obtained\neverything in this world.{page}Perhaps someone at the Brownboo\nVillage can give more details?", -- SideQuestManager.cs:592
      genie_beaten = "I knew you could do it!\nNow that the Dark Genie has been\ndefeated, we can live in peace!{page}What's that?\nYou want to do more sidequests?{page}Hmm... don't you have one more\ndungeon to complete?", -- SideQuestManager.cs:596
      journey_progress = "I see that your journey brings you\nmany travels around the world.{page}While you are at it, I'm working\non something else that might\nhelp you later.{page}Return to me when you are\nnear the end of your journey.", -- SideQuestManager.cs:600
      default = "I might have some quests for you later.{page}But for now, come back when\nyou're more experienced.", -- SideQuestManager.cs:604
    },
    phase1 = {
      stat_boost_intro = "After you left Norune, I happened\nto collect a bunch of Fruit of Edens,\nGourds and Defence items.{page}I'll assign you some slightly\nchallenging Dungeon quests, and for\nthe reward you'll get one of the\nrandom boost items, as long as\nyou're not maxed on them.{page}All your party members's maximum\nhealth has increased to 250,\nmaximum thirst to 12 and\nmaximum defence to 99.{page}Do you have what it takes\nto max your abilities?", -- SideQuestManager.cs:615
    },
    no_more_quests = "I have no more quests to give.\nPerhaps you've finally\nachieved everything?", -- SideQuestManager.cs:634
    task_set_template = "Clear the backside of the floor {%floor%}\nin Demon Shaft, using only {%ally%}.{page}You can buy backfloor keys from Fairy King.", -- SideQuestManager.cs:1261
       -- C#: "Clear the backside of the floor " + demonshaftfloor + "^in Demon Shaft, using only " + alliesChar[demonshaftally] + ".¤You can buy backfloor keys from Fairy King."
    task_get_template = "Clear the backside of the floor {%floor%}\nin Demon Shaft, using only {%ally%}.{page}You can buy backfloor keys from Fairy King.", -- SideQuestManager.cs:1273
       -- C#: "Clear the backside of the floor " + demonshaftfloor + "^in Demon Shaft, using only " + alliesChar[demonshaftally] + ".¤You can buy backfloor keys from Fairy King."
    all_stats_maxed = "I can't believe it!{page}You actually went and\nmaxed all the stats!{page}Thank you for completing all\nmy quests, and also...{page}Thank you for playing the Enhanced Mod!", -- SideQuestManager.cs:1307
    reward_name = {
      fruit_of_eden = "Fruit of Eden", -- SideQuestManager.cs:1380
      gourd = "Gourd", -- SideQuestManager.cs:1385
      ally_def = {
        toan_fluffy_doughnut = "Fluffy Doughnut", -- SideQuestManager.cs:1419
        xiao_fish_candy = "Fish Candy", -- SideQuestManager.cs:1425
        goro_grass_cake = "Grass Cake", -- SideQuestManager.cs:1431
        ruby_witch_parfait = "Witch Parfait", -- SideQuestManager.cs:1437
        ungaga_scorpion_jerky = "Scorpion Jerky", -- SideQuestManager.cs:1443
        osmond_carrot_cookie = "Carrot Cookie", -- SideQuestManager.cs:1449
      },
      none = "Nothing!", -- SideQuestManager.cs:1456
    },
    reward_template = "Nicely done!\nHere's your reward: {%item%}.", -- SideQuestManager.cs:1461
       -- C#: "Nicely done!^Here´s your reward: " + rewardItem + "."
  },
}

