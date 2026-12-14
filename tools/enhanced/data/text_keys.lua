-- Chronicle language-file keys ("<message file key>.<id>") of the messages the Enhanced port rewrites.
-- Generated from lang-export of the PAL game data (dc1tk lang-export; key names checked against DC_Web docs/LOCALIZATION.md).
-- Evidence (English text of each key) is in plan/text-keys.md. Shape follows E.town.TEXT_KEYS (features/town_text.lua):
-- set E.town.TEXT_KEYS = E.data.text_keys (or copy the fields) to switch the town_text feature on.
E.data = E.data or {}
E.data.text_keys = {
  intro = "opdat.optext.101",                       -- TQ-11: "Hi there...{page}Can you hear me...{page}Open your eyes.{page}Wake up!{page}Hey!!" (5 pages, as the replacement)
  fairy_king_renee = "gedit.e01.in.i01h01.i01h01.209", -- TQ-10: whole Fairy King message; the replaced sentence is its page "The only place you can call for your allies is inside a dungeon."
  fishing_disabled = {  -- TQ-09, per area id (message 21 of the town file; area 19 = East Harbor = s09)
    [0] = "gedit.e01.e01.21",
    [1] = "gedit.e02.e02.21",
    [19] = "gedit.s09.s09.21",
    [3] = "gedit.e04.e04.21",
  },
  -- TQ-05: finished[area][npc] = that NPC's own "It's finished!" answer (talk block start + 5; block = 20 * PEOPLE2 index + 20, see plan/text-keys.md).
  -- Enhanced instead rewrites ONE random-pool line per area (finished_enhanced_target) and repoints the menu option to it.
  finished = {
    norune = {
      macho = "gedit.e01.e01talk.85",
      gaffer = "gedit.e01.e01talk.245",
      gina = "gedit.e01.e01talk.205",
      laura = "gedit.e01.e01talk.225",
      alnet = "gedit.e01.e01talk.185",
      pike = "gedit.e01.e01talk.125",
      komacho = "gedit.e01.e01talk.65",
      carl = "gedit.e01.e01talk.165",
      paige = "gedit.e01.e01talk.145",
      renee = "gedit.e01.e01talk.265",
      claude = "gedit.e01.e01talk.45",
      hag = "gedit.e01.e01talk.105",
      mayor = "gedit.e01.e01talk.285",
    },
    matataki = {
      ro = "gedit.e02.e02talk.225",
      annie = "gedit.e02.e02talk.245",
      momo = "gedit.e02.e02talk.205",
      pao = "gedit.e02.e02talk.165",
      gob = "gedit.e02.e02talk.125",
      kye = "gedit.e02.e02talk.185",
      baron = "gedit.e02.e02talk.25",
      cacao = "gedit.e02.e02talk.85",
      kululu = "gedit.e02.e02talk.65",
      bunbuku = "gedit.e02.e02talk.45",
      couscous = "gedit.e02.e02talk.105",
      mr_mustache = "gedit.e02.e02talk.145",
    },
    queens = {
      king = "gedit.e03.e03talk.145",
      sam = "gedit.e03.e03talk.245",
      ruty = "gedit.e03.e03talk.45",
      suzy = "gedit.e03.e03talk.85",
      lana = "gedit.e03.e03talk.65",
      basker = "gedit.e03.e03talk.125",
      stew = "gedit.e03.e03talk.165",
      joker = "gedit.e03.e03talk.105",
      phil = "gedit.e03.e03talk.265",
      jake = "gedit.e03.e03talk.185",
      wilder = "gedit.e03.e03talk.225",
      yaya = "gedit.e03.e03talk.205",
      jack = "gedit.e03.e03talk.25",
    },
    muska = {
      jibubu = "gedit.e04.e04talk.45",
      chief_bonka = "gedit.e04.e04talk.25",
      zabo = "gedit.e04.e04talk.65",
      mikara = "gedit.e04.e04talk.85",
      nagita = "gedit.e04.e04talk.105",
      devia = "gedit.e04.e04talk.125",
      enga = "gedit.e04.e04talk.145",
      brooke = "gedit.e04.e04talk.165",
      gron = "gedit.e04.e04talk.185",
      toto = "gedit.e04.e04talk.205",
      gosuke = "gedit.e04.e04talk.225",
    },
  },
  finished_enhanced_target = {
    norune = "gedit.e01.e01talk.267",
    matataki = "gedit.e02.e02talk.187",
    queens = "gedit.e03.e03talk.167",
    muska = "gedit.e04.e04talk.167",
  },
  -- TQ-06: talk-menu messages (4 lines: Hello / rebuild / ...). outside = id 10, built = id 11, storage keeper = id 12, shop keeper = id 13.
  talk_menu = {
    norune = { outside = "gedit.e01.e01talk.10", built = "gedit.e01.e01talk.11", storage = "gedit.e01.e01talk.12", shop = "gedit.e01.e01talk.13" },
    matataki = { outside = "gedit.e02.e02talk.10", built = "gedit.e02.e02talk.11", storage = "gedit.e02.e02talk.12", shop = "gedit.e02.e02talk.13" },
    queens = { outside = "gedit.e03.e03talk.10", built = "gedit.e03.e03talk.11", storage = "gedit.e03.e03talk.12", shop = "gedit.e03.e03talk.13" },
    muska = { outside = "gedit.e04.e04talk.10", built = "gedit.e04.e04talk.11", storage = "gedit.e04.e04talk.12", shop = "gedit.e04.e04talk.13" },
    yellow_drops = { outside = "gedit.s13.s13talk.10", storage = "gedit.s13.s13talk.12", shop = "gedit.s13.s13talk.13" },
    brownboo = { outside = "gedit.s04.s04talk.10", storage = "gedit.s04.s04talk.12", shop = "gedit.s04.s04talk.13" },
  },
  -- RS-74 / TownCharacter.cs:27 townDialogueIDs: [area] = { toan-side id key (near NPC), other id key }
  first_hello = {
    [0] = { main = "gedit.e01.e01talk.247", other = "gedit.e01.e01talk.21" },
    [1] = { main = "gedit.e02.e02talk.167", other = "gedit.e02.e02talk.27" },
    [2] = { main = "gedit.e03.e03talk.87", other = "gedit.e03.e03talk.27" },
    [3] = { main = "gedit.e04.e04talk.27", other = "gedit.e04.e04talk.287" },
    [14] = { main = "gedit.s04.s04talk.200", other = "gedit.s04.s04talk.10" },
    [23] = { main = "gedit.s13.s13talk.240", other = "gedit.s13.s13talk.10" },
    [38] = { main = "gedit.s28.s28talk.101", other = "gedit.s28.s28talk.100" },
    [42] = { main = "gedit.s32.s32talk.12", other = "gedit.s32.s32talk.10" },
  },
  dungeon = {
    no_monsters = "dun.message.ww_mes.dunmsd00.10",   -- RS-22 text, already the game's own message 10 (also Enhanced's popup slot #10)
    last_enemy_name = "dun.message.ww_mes.dunmsd00.3319", -- RS-22 slot Enhanced overwrites; original text "HornHead"
  },
  talk_file = { [0]="gedit.e01.e01talk", [1]="gedit.e02.e02talk", [2]="gedit.e03.e03talk", [3]="gedit.e04.e04talk", [14]="gedit.s04.s04talk", [23]="gedit.s13.s13talk", [38]="gedit.s28.s28talk", [42]="gedit.s32.s32talk" },
}
