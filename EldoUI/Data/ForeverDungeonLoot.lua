-- WoW: Forever's own dungeons: the loot community guides list for each boss.
-- Kept by hand, not generated. Licensed Apache-2.0: our own list of which
-- guide names which item for which boss, no classic-db data and no data of
-- Wowhead or another addon. Unconfirmed: what the guides say, with the
-- sites that say it and without a drop chance. The Loot Guide shows each item
-- as "per guides, unconfirmed"; what you see a boss drop yourself
-- (Modules/LootGuide/Forever.lua) is what confirms it.
--
-- Rules for this file:
--   * Only community guide sites, each named in `sources`, with the day the
--     lists were read. Never Wowhead and never another addon's data (the same
--     rule as the Journal's data reports, docs/wiki/journal-data-reports.md).
--     Method and timesaver.gg link their items to Wowhead's tooltips, so
--     their lists may come from there; Wowhead itself was never read, and
--     every item ID was checked again against Forever's own client data
--     (below).
--   * No chances: the sites give none we could use, and a list is not a chance.
--   * Every item ID is checked against WoW: Forever's ItemSparse of build
--     1.60.1.71346, with the same English name: the table in the client files
--     or, for most of the dungeon gear, the rows the server sends with that
--     build (wago.tools' hotfix list). An item that is not there, or has
--     another name there, stays out.
--   * Bosses only: the bosses of Data/ForeverDungeons.lua (DungeonEncounter),
--     by encounter ID. Rare elites, trash and a boss the client has no
--     encounter for (Bossman Toof in Krol'dok Stronghold) stay out: the game
--     confirms only encounters (ENCOUNTER_END).
--   * No Classic loot a site carried over: wowtbc.gg lists Haunting Blade and
--     Phantom Armor for a "Deathsworn Captain" in Ruins of Lordaeron. That is
--     classic-db's loot of the Classic Shadowfang Keep rare Deathsworn
--     Captain (60 % and 40 %), above the dungeon's item levels, on one site
--     only, and its match to the Lordaeron Captain was by elimination, so
--     the Lordaeron Captain has no guide loot here.
--
-- Where a guide names a boss differently from the client's encounter list,
-- the comment after the boss says so. How each was matched:
--   Infurnus = Magmatus (Hall of Thanes): the one encounter the guides do
--     not name, second in both lists; a fire boss ("Fang of Magmatus").
--   The Butcher = The Baron (Ruins of Lordaeron): the one encounter left; its
--     loot is the abomination's (Meathook Slicer, Abomination Bones).
--   Mana Elemental = Arcanic Enigma (City of Dalaran): an arcane elemental
--     with two Mana Phantoms; mmonster.co's guide says the game's encounter
--     list calls it the Mana Elemental. No guide lists the Mana Wraith.
--   Deathless Guardians = Deathless Marrow (The Drowned City): the boss that
--     keeps calling Deathless Guardians.
--   Handler Ashka = War Handler Ashka, Overseer Mugg = Overlord Mugg
--     (Krol'dok Stronghold): the same names with another title.
--   Blazeroar = "Zarla Ober / Blazeroar" (Alcaz Prison), Blackmaw Behemoth =
--     "Clawbert + Blackmaw Behemoth" (Blackmaw Hold): fights of two.
--   Ravasaur Hunters = Izha'Rel and Tor'Rel (The Shaper's Terrace): two
--     raptors that are pulled together; the client's other unnamed encounter,
--     King Op, is a gorilla. The least sure match in this file.
--
--   sources    the sites, by the letter each item names them with:
--              site, url (%s: the dungeon's page on that site), retrieved
--   dungeons   by the instance's map ID (Data/ForeverDungeons.lua):
--              pages    the dungeon's page on each site
--              bosses   by DungeonEncounter ID: { itemID, "letters" }, the
--                       letters of the sites that list the item for that boss
local _, E = ...

E.ForeverDungeonLoot = {
	sources = {
		m = { site = "Method", url = "https://www.method.gg/wow-forever/dungeons/%s", retrieved = "2026-12-14" },
		w = { site = "wowtbc.gg", url = "https://wowtbc.gg/warcraftforever/loot-tables/dungeons/%s/", retrieved = "2026-12-14" },
		t = { site = "timesaver.gg", url = "https://timesaver.gg/tools/wow-forever/dungeon-loot/%s", retrieved = "2026-12-14" },
	},
	dungeons = {
		[3065] = { -- The Hall of Thanes
			pages = { m = "hall-of-thanes", w = "hall-of-thanes", t = "the-hall-of-thanes" },
			bosses = {
				[3493] = { -- Faldrim Anvilmar
					{ 270227, "mwt" }, -- Ephemeral Choker
					{ 271096, "mwt" }, -- Aetherwisp Bracers
					{ 271097, "mwt" }, -- Spiritwraith Drape
				},
				[3495] = { -- Infurnus (the guides: Magmatus)
					{ 270230, "mwt" }, -- Kindlegem Girdle
					{ 270231, "mwt" }, -- Flamefist Grips
					{ 271095, "mwt" }, -- Fang of Magmatus
				},
				[3494] = { -- Plunder
					{ 270228, "mwt" }, -- Golemheart Stave
					{ 270229, "mwt" }, -- Treads of the Protector Golem
					{ 271098, "mwt" }, -- Golemguard Chest
				},
				[3496] = { -- Durgen Dirgehammer
					{ 270256, "mwt" }, -- Durgen's Crescent Axe
					{ 270260, "mwt" }, -- Direhammer Leggings
					{ 270261, "mwt" }, -- Robes of the Disgraced Thane
				},
			},
		},
		[2999] = { -- Ruins of Lordaeron
			pages = { m = "ruins-of-lordaeron", w = "ruins-of-lordaeron", t = "ruins-of-lordaeron" },
			bosses = {
				[3353] = { -- Witherfang
					{ 271201, "mwt" }, -- Atrophic Girdle
					{ 271202, "mwt" }, -- Witherbite Bracers
					{ 271203, "mwt" }, -- Segmented Spider Leg
				},
				[3357] = { -- The Abandoned
					{ 271207, "mwt" }, -- Rotmender's Leggings
					{ 271208, "mwt" }, -- Grip of Fear
					{ 271216, "mwt" }, -- Scepter of the Abandoned
				},
				[3355] = { -- The Butcher (the guides: The Baron)
					{ 271204, "mwt" }, -- Meathook Slicer
					{ 271205, "mwt" }, -- Abomination Bones
					{ 271206, "mwt" }, -- Leftover Abomination Skin
				},
				-- [3408] Lordaeron Captain: no guide loot (wowtbc.gg's two Classic items stay out, see the head)
				[3411] = { -- Viktor the Vile
					{ 271211, "mwt" }, -- Vilewalkers
					{ 271212, "mwt" }, -- Bloodied Chestwraps
					{ 271218, "mwt" }, -- Vileblood Scimitar
				},
				[3412] = { -- Bjork
					{ 271209, "mwt" }, -- Bonerust Leggings
					{ 271210, "mwt" }, -- Tuskwrap Belt
					{ 271217, "mwt" }, -- Corpse Chopper
				},
				[3354] = { -- Rath'mael
					{ 271213, "mwt" }, -- Mirror of Rath'mael
					{ 271214, "mwt" }, -- Rotmender's Treads
					{ 271215, "mwt" }, -- Coldspire Staff
				},
			},
		},
		[2998] = { -- Excavation Site
			pages = { m = "excavation-site-wetlands", w = "excavation-site-wetlands", t = "excavation-site-wetlands" },
			bosses = {
				[3480] = { -- Saltspine
					{ 273022, "mwt" }, -- Supple Bellyskin Leggings
					{ 273023, "mwt" }, -- Saltscale Girdle
					{ 273024, "mwt" }, -- Glinteye Slippers
				},
				[3481] = { -- Shadetooth
					{ 273025, "mwt" }, -- Raptorclaw Greaves
					{ 273026, "mwt" }, -- Garb of Florid Feathers
					{ 273027, "mwt" }, -- Raptor's Gaze
				},
				[3644] = { -- Highland Horror
					{ 270180, "m" }, -- Horrible Rootcore
				},
				[3482] = { -- Relic Guardian
					{ 270865, "m" }, -- Titan Relic
					{ 273028, "mwt" }, -- Reliquary Mantle
					{ 273029, "mwt" }, -- Golemsight Long Gun
					{ 273030, "mwt" }, -- Ring of Power Regulation
				},
			},
		},
		[2959] = { -- City of Dalaran
			pages = { m = "city-of-dalaran", w = "city-of-dalaran" },
			bosses = {
				[3298] = { -- Arcane Anomaly
					{ 273031, "mw" }, -- Runemender's Seal
					{ 273034, "mw" }, -- Ephemeral Grips
					{ 273035, "mw" }, -- Mana-Warped Chain Shirt
				},
				[3299] = { -- Fel Ancient
					{ 273037, "mw" }, -- Felbough Arm
					{ 273038, "mw" }, -- Garb of Fallen Felbark
					{ 273039, "mw" }, -- Blightleaf Rope
				},
				[3300] = { -- Mana Devourer
					{ 273040, "mw" }, -- Spine of the Devourer
					{ 273041, "mw" }, -- Slitherwrap Girdle
					{ 273042, "mw" }, -- Manascale Treads
				},
				[3301] = { -- Mana Elemental (the guides: Arcanic Enigma)
					{ 273043, "mw" }, -- Wand of Mana Concentration
					{ 273044, "mw" }, -- Violet Sorcerer's Robes
					{ 273045, "mw" }, -- Drape of Shifting Energy
				},
				[3302] = { -- Unstable Sentinel
					{ 273046, "mw" }, -- Guardian's Dualblade
					{ 273047, "mw" }, -- Unstable Crystalline Shoulderpads
					{ 273048, "mw" }, -- Refractory Scaleguards
					{ 273099, "m" }, -- Blueprint: Spinning Wheel
				},
				[3310] = { -- Lyn the Ignored
					{ 273053, "mw" }, -- Tendonscraper Dagger
					{ 273054, "mw" }, -- Cartilage Shapers
					{ 273055, "mw" }, -- Bonepile Gaze
				},
				[3311] = { -- Atrexis the Grave Knight
					{ 273032, "mw" }, -- Bonebinder's Signet
					{ 273033, "mw" }, -- Gravespike Repeater
					{ 273036, "mw" }, -- Graveweave Bindings
				},
				-- [3312] Mana Wraith: no guide lists its loot
				[3303] = { -- Shade of the Archmage
					{ 251961, "m" }, -- Arcane Mote
					{ 273049, "mw" }, -- Archmagister's Faceted Pendant
					{ 273051, "mw" }, -- Violet Sorcerer's Mantle
					{ 273052, "mw" }, -- Ponderous Orb
					{ 273103, "m" }, -- Blueprint: Arcane Salvager
				},
			},
		},
		[2970] = { -- The Drowned City
			pages = { m = "the-drowned-city", w = "the-drowned-city", t = "the-drowned-city" },
			bosses = {
				[3474] = { -- Zul'Alai
					{ 274598, "mwt" }, -- Bloodslash Axe
					{ 274599, "mwt" }, -- Oathbound Bracers
					{ 274600, "mwt" }, -- Berserker Shackles
				},
				[3475] = { -- Var'Taka
					{ 274601, "mwt" }, -- Harpoon of Command
					{ 274602, "mwt" }, -- Brinebelly Leggings
					{ 274613, "mwt" }, -- Priestess Cloak
				},
				[3476] = { -- Captain Dreadrise
					{ 274603, "mwt" }, -- Dreadfrost Saber
					{ 274604, "mwt" }, -- Frosty Blunderbuss
					{ 274605, "mwt" }, -- Briny Sash
				},
				[3478] = { -- Deathless Guardians (the guides: Deathless Marrow)
					{ 274606, "mwt" }, -- Bloodspine Staff
					{ 274607, "mwt" }, -- Viscera Spaulders
					{ 274614, "mwt" }, -- Knucklebone Ring
				},
				[3511] = { -- Primeval Elemental
					{ 274611, "mwt" }, -- Robe of the Drowned
					{ 274612, "mwt" }, -- Waterlogged Burial Shroud
					{ 274615, "mwt" }, -- Heart of the Primeval
				},
				[3479] = { -- Min'loth the Serpent
					{ 271718, "w" }, -- Linken's Boots of Iron
					{ 274608, "mwt" }, -- Maw of Min'loth
					{ 274609, "mwt" }, -- Serpentbane Crown
					{ 274610, "mwt" }, -- Ritual-Binder's Gloves
				},
			},
		},
		[3039] = { -- Krol'dok Stronghold
			pages = { m = "kroldok-stronghold", w = "krol-dok-stronghold", t = "kroldok-stronghold" },
			bosses = {
				[3450] = { -- Slavecrusher Grox
					{ 273101, "m" }, -- Blueprint: Expert Campfire
					{ 274995, "mwt" }, -- Slavecrusher Scepter
					{ 274996, "mwt" }, -- Resistance Breaker Spaulder
					{ 274997, "mwt" }, -- Chain of Binding
				},
				[3452] = { -- Twilight Commander Zarmok
					{ 274998, "mwt" }, -- Shadowlight Athame
					{ 274999, "mwt" }, -- Shadecaster's Leggings
					{ 275000, "mwt" }, -- Zarmok's Plated Signet
				},
				[3453] = { -- Handler Ashka (the guides: War Handler Ashka)
					{ 275001, "mwt" }, -- Bloodied Gutslicer
					{ 275002, "mwt" }, -- War Handler's Gaze
					{ 275003, "mwt" }, -- Worgbinder's Treads
				},
				[3449] = { -- Nar'gurk
					{ 267104, "m" }, -- Tome of Twilight
					{ 275004, "mwt" }, -- Chain of the Corruptor
					{ 275005, "mwt" }, -- Krol'dok Warplate Chest
					{ 275006, "mwt" }, -- Krol'dok Warplate Helmet
				},
				[3451] = { -- Overseer Mugg (the guides: Overlord Mugg)
					{ 267086, "m" }, -- Eye of Mugg
					{ 271721, "m" }, -- Krol'dok Ogre Key
					{ 275007, "mwt" }, -- Mugg's Jabber
					{ 275008, "mwt" }, -- Mugg's Crosser
					{ 275009, "mwt" }, -- Emblem of Slamming
					{ 275010, "mwt" }, -- Strongly Scented Hood
				},
			},
		},
		[2994] = { -- Alcaz Prison
			pages = { m = "alcaz-prison", w = "alcaz-prison", t = "alcaz-prison" },
			bosses = {
				[3403] = { -- Overseer Wrex
					{ 263992, "m" }, -- Overseer's Keyring
					{ 276732, "mwt" }, -- Alcaz Willcrusher
					{ 276733, "mwt" }, -- Grips of Control
					{ 276734, "mwt" }, -- Wrex's Pinky Ring
				},
				[3410] = { -- Tidemistress Ca'zass
					{ 273883, "m" }, -- Ca'zass's Head
					{ 276735, "mwt" }, -- Tidesong Wand
					{ 276736, "mwt" }, -- Seascale Bracers
					{ 276737, "mwt" }, -- Cloak of the Tidemistress
				},
				[3418] = { -- Katerina the Cleaner
					{ 276738, "mwt" }, -- Katerina's Shanker
					{ 276739, "mwt" }, -- Cutthroat Chestguard
					{ 276740, "mwt" }, -- Sentimental Locket
				},
				[3415] = { -- The Questioner
					{ 274029, "m" }, -- Ornate Shackle Key
					{ 276741, "mwt" }, -- Defias Enforcer's Shoulderpads
					{ 276742, "mwt" }, -- Girdle of Extracted Answers
					{ 276743, "mwt" }, -- Fingerbreaker Stamp
				},
				[3409] = { -- Blazeroar (the guides: Zarla Ober / Blazeroar)
					{ 276744, "mwt" }, -- Zarla's Snack Pouch
					{ 276745, "mwt" }, -- Beastbond Robe
					{ 276746, "mwt" }, -- Defias Enforcer's Legguards
					{ 276890, "m" }, -- Zarla's Journal
				},
			},
		},
		[2974] = { -- Blackmaw Hold
			pages = { m = "blackmaw-hold", w = "blackmaw-hold", t = "blackmaw-hold" },
			bosses = {
				[3315] = { -- Withermaw
					{ 249697, "m" }, -- Claws of the Great Bear
					{ 273050, "m" }, -- Blackmaw Pouch
					{ 280062, "mwt" }, -- Cloak of the Fleshborer
					{ 280063, "mwt" }, -- Bloodfur Bulwark
					{ 280064, "mwt" }, -- Withering Grips
				},
				[3316] = { -- Impaan the Imprisoner
					{ 249698, "m" }, -- Feathered Charm Necklace
					{ 273050, "m" }, -- Blackmaw Pouch
					{ 280056, "mwt" }, -- Flameslash Crescent
					{ 280057, "mwt" }, -- Robes of Dark Summons
					{ 280058, "mwt" }, -- Impish Chain Hood
				},
				[3327] = { -- Elder Shaman Bloodmane
					{ 273050, "m" }, -- Blackmaw Pouch
					{ 276893, "m" }, -- Blackmaw Ritual Totem
					{ 280068, "mwt" }, -- Bloody Claws of Attack
					{ 280069, "mwt" }, -- Shamanic Wristguards
					{ 280070, "mwt" }, -- Veilpiercer Girdle
					{ 286415, "m" }, -- Reliquary of Tyr
				},
				[3322] = { -- Bonesnout the Unbroken
					{ 249696, "m" }, -- Tusks of the Unbroken
					{ 273050, "m" }, -- Blackmaw Pouch
					{ 280059, "mwt" }, -- Tuskblade Halberd
					{ 280060, "mwt" }, -- Lucky Shovelnose Tuft
					{ 280061, "mwt" }, -- Spike Crested Bracers
				},
				[3334] = { -- Varrox Bleakhoof
					{ 249692, "m" }, -- Head of Varrox Bleakhoof
					{ 249698, "m" }, -- Feathered Charm Necklace
					{ 272027, "m" }, -- Mark of Xavius
					{ 273050, "m" }, -- Blackmaw Pouch
					{ 280074, "mwt" }, -- Scalding Flamehoof
					{ 280075, "mwt" }, -- Bleak Eye Shoulderplates
					{ 280076, "mwt" }, -- Horns of Varrox
				},
				[3323] = { -- Blackmaw Behemoth (the guides: Clawbert + Blackmaw Behemoth)
					{ 273050, "m" }, -- Blackmaw Pouch
					{ 280065, "mw" }, -- Behemoth Bones
					{ 280066, "mw" }, -- Trousers of the Ebon Giant
					{ 280067, "mw" }, -- Blackmaw Chain Belt
				},
				[3336] = { -- Unbound Spirit
					{ 273050, "m" }, -- Blackmaw Pouch
					{ 280071, "mwt" }, -- Flamebreak Talisman
					{ 280072, "mwt" }, -- Cowl of Dark Ambition
					{ 280073, "mwt" }, -- Burnished Pridescales
				},
			},
		},
		[3001] = { -- The Shaper's Terrace
			pages = { m = "shapers-terrace", w = "shaper-s-terrace", t = "the-shapers-terrace" },
			bosses = {
				[3498] = { -- Titanosaur
					{ 280009, "mwt" }, -- Titanosaur Scale Pendant
					{ 280010, "mwt" }, -- Gargantuan Wristguards
					{ 280011, "mwt" }, -- Deeproar Cord
				},
				[3499] = { -- Ravasaur Hunters (the guides: Izha'Rel and Tor'Rel / Tor'Rel)
					{ 280012, "mwt" }, -- Talon of Tor'Rel
					{ 280013, "mwt" }, -- Frostfang Mail Vest
					{ 280014, "mwt" }, -- Raptorscale Bulwark
				},
				[3500] = { -- Thunderhoof
					{ 280018, "mwt" }, -- Hammer of Thundering Hooves
					{ 280019, "mwt" }, -- Dinofrill Casque
					{ 280020, "mwt" }, -- Deep Jungle Rifle
				},
				[3501] = { -- Venomridge
					{ 280015, "mwt" }, -- Venomvessel Ring
					{ 280016, "mwt" }, -- Spiderchitin Wrap
					{ 280017, "mwt" }, -- Octoclaw Chain Boots
				},
				[3507] = { -- Direhorn Matriarch
					{ 280021, "mwt" }, -- Tooth of the Matriarch
					{ 280022, "mwt" }, -- Scaleguard Scimitar
					{ 280045, "mwt" }, -- Regal Direhorn Drape
					{ 285951, "m" }, -- Direhorn Matriarch's Heart
				},
				[3503] = { -- Cinder
					{ 280028, "mwt" }, -- Heartflame Gauntlets
					{ 280029, "mwt" }, -- Cinderedge Crescent
				},
				-- [3504] King Op: no guide lists its loot
				[3597] = { -- Snowtalon
					{ 280026, "mw" }, -- Albinofur Grips
					{ 280027, "mw" }, -- Crownroar Chestplate
				},
				[3505] = { -- Bolt
					{ 280031, "mwt" }, -- Sparklance Wand
					{ 280032, "mw" }, -- Bolt's Charged Eyeball
				},
				[3600] = { -- Vitrix
					{ 280026, "mwt" }, -- Albinofur Grips
					{ 280027, "mwt" }, -- Crownroar Chestplate
					{ 280028, "mw" }, -- Heartflame Gauntlets
					{ 280029, "m" }, -- Cinderedge Crescent
					{ 280031, "mw" }, -- Sparklance Wand
					{ 280032, "mwt" }, -- Bolt's Charged Eyeball
				},
				[3502] = { -- Nanaya
					{ 272028, "m" }, -- Freya's Sigil
					{ 273116, "m" }, -- Blueprint: Arcane Forge
					{ 273128, "m" }, -- Maker's Spark
					{ 280023, "mwt" }, -- Nanaya's Control Spire
					{ 280024, "mwt" }, -- Legplates of Reinforced Crystal
					{ 280025, "mwt" }, -- Leggings of Curation
					{ 285952, "m" }, -- Stone Heart of the Watcher
				},
			},
		},
	},
}
