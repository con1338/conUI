# Changelog

All notable changes to EldoUI, newest first. Each version starts with its highlights, then lists its changes by the part of EldoUI they touch, with what is new, what was improved and what was fixed in each part. Changes for one class sit under Classes with the class name. Versions are listed as `[version] - date`. From 0.7.5 on the versions are conUI's own; 0.7.4003-p1 lists conUI's changes on top of EldoUI 0.7.4003, and the versions up to 0.7.4003 are EldoUI's releases, which conUI is built on.

The in-game **What's New** page (`/eui whatsnew`) shows the highlights of each version.

## [Unreleased]

### General

#### Improved

- Ready for WoW: Forever 1.60.2, going by the test client's interface code; on 1.60.1 nothing changes. That client rebuilds four of the game's windows conUI adds to, and conUI now knows both versions: the group finder's rows are still dimmed by your filters and keep their age, lockout and Player Notes marks, the taxi window still shows the flight times you learned and keeps its map and title in the EldoUI look, Blizzard's bank window keeps the EldoUI look with its new paged slots, and error messages the game hides on its own stay hidden after you turn conUI's error filter off. The minimap's map keeps its gap around the picture, the event button on it its size and place, the Legacy page its level, and the class of the dead in hardcore death messages is read again.

#### Fixed

- A conUI window you open again while it still closes stays open: the windows of the modules and tools, the Loot Guide, the bag and bank windows, the minimap's button bin and the AFK screen. Before, a second press of the key in that moment or the next vendor right after the last let it vanish. A window you closed just before a fight no longer comes back after it.
- What your group shares finds its sender when names have a surname, as on Forever: party members' quest progress and requests in Party Quests, durability and resistances in the Ready Check Report, other shamans' totems, ankhs and cooldowns, and blessing plans from other paladins. A sender the game names with the surname was not recognized before. Of two members with the same first name each keeps their own in Party Quests and the Ready Check Report. The leader's note that instances were reset finds its sender too, and a chat line with your own surname counts as yours.
- Finder: "Turn off" for a module asks for the reload it needs, as /eui <module> off does.
- Friend requests from the whisper window and from Recently grouped go the way the game's own Add Friend window takes: a friend request on WoW: Forever, the old friends list elsewhere. conUI says what it asked the game for; before, it named a player your friend who was not.
- Characters on another ruleset are named by it ("Hardcore") in the bag window, in item tooltips and in the gold tooltip, not by the code WoW: Forever gives its realms.
- Cooldowns of your characters' items and your Hearthstone show the right time when your computer has been on for weeks; they could come out 49 days too long.
- Quests: one that flags you for PvP is no longer accepted by itself. Its window stays open, and the game's Accept button asks.
- Macros: a line with a "%" in a spell's name no longer breaks the check in the macro window.
- Fishing: the best lure also knows Camper's Lure and "Secret" Bait. Louder splash turns on the sound effects too, also while the game is in the background, and puts your own settings back after; a game you muted stays silent.
- The XP food reminder stays quiet under three more XP bonuses (Winds of Inspiration, Well-Rested, Adventure Awaits), and the XP bar names them.
- Trivia: answers that are wrong in WoW: Forever are corrected or gone, such as the profession that makes healing potions.
- Farming bar: gold, items and XP no longer end in "..."; what does not fit goes on another row and the bar grows with it. Its box shows in move mode's Combat mode. A session paused because you were away goes on when you log in or reload and are back.

### Action bars

#### Fixed

- An icon that is gray for its cooldown gets its color back when the cooldown runs out, on the action bars and in the cooldown rows; before, it could stay gray until something else happened.
- The bag bar keeps its place when you open a vendor or hold an item on the cursor, which makes Blizzard's bar open and close.
- Icons fill their buttons again in the flat look. The game's round mask, its place for the cooldown and for the highlights came back each time a button showed another action.
- The micro menu's box in move mode is as large as the menu, also with another menu size in Edit Mode.

### Unit frames

#### Fixed

- Buffs and debuffs: "Yours first" can be turned off for real, and the row then follows the sort order alone. It is off on most rows to begin with, where your own still came first. There the order can change, and in a full row that shows everyone's auras your own can drop out; turn "Yours first" on to keep them at the front. With it on, a plain row (one filter, not reversed, not sorted by importance) leaves the order to the game: a buff whose caster the game doesn't know no longer shows twice, and your pet's auras stand among the others.
- A name set to Left or Right stands at that end of the health bar; short names stood closer to the middle.
- The pet's happiness icon sits on the pet's health bar and no longer covers the frames beside it. In the Classic style, whose bar is too thin for it, it stays beside the frame.
- Classic style and Vanilla Original layout: the target's buffs and debuffs are under the frame, as on the game's original one. In that layout they went past the top of the screen with every style; choosing it puts both rows there, and the next layout puts them above the frame again. In a saved profile they move once: a row you placed yourself stays, with the Classic style also one you resized, and in the layout both stay if you moved the target frame.
- A hunter who feigns death is no longer shown as dead on unit and group frames.
- Searching the options no longer changes the effects preset of the unit you edit.
- Aura filters: the flag "Cast by you or your pet" is now called "Cast by a player", for the game means every player's auras by it.

### Group frames

#### Fixed

- When someone leaves and the next member moves up, the frame shows the new member's buffs and debuffs at once. The mark for a missing buff no longer shows on members who are out of sight.

### Nameplates

#### Fixed

- Style rules by "Your role" follow your talents when you have no group role, rules by "Your talent group" compare the one in use, and rules by name also reach a unit whose name arrives a moment late. With "Enemy plates only in combat" the plates stay when you reload during a fight.

### Click casting

#### Fixed

- A binding with a lower spell rank keeps that rank, typed or dragged; it was saved as the highest one. Target and Open menu work on a click with a modifier key and on the middle and side mouse buttons.

### Bags and loot

#### Fixed

- Vendors: a repair from the guild bank says what the bank paid and what came from your own gold. Your daily limit and what the bank holds count; what it does not pay is repaired with your own gold.
- Vendors: a bag you set to "Ignore for selling junk" in the game's bag menu keeps its gray items when conUI sells them, and they carry no junk mark.
- Items the game never lets you disenchant have no disenchant value any more, in tooltips, in the auction window and in gold farming. The list follows the game's own tables (1619 items, 42 more than before, such as the Gilded Blademaster's set and the Premier rank seals).
- Loot rolls: with the roll spot low on the screen every bar is shown; the list moves up by what is missing (down when it grows upward) instead of cutting bars off. When the same item drops from two corpses, each bar takes the winner of the roll that started with it; before, it could show the other one's.
- Mail, Open all with full bags: letters whose items don't fit stay, gold and items that go on a stack you carry still come out, and the last line says that your bags are full. With more letters than the mailbox shows at once it waits for the next ones and goes on by itself.

### Map and minimap

#### Fixed

- Guides (Eldostar): the arrow points at the right spot in Mulgore, the Eastern Plaguelands, the Redridge Mountains and Stormwind City. WoW: Forever shows a larger piece of the world on these four maps, which put it up to about 430 yards off.
- Gathering: a mailbox, herb or chest you pointed at before fishing is no longer saved as a fishing pool.
- The minimap's button bin leaves a button alone that another addon has gathered in its own bin, also when that addon takes it later.
- Map Notes: the button on the world map steps clear of all buttons other addons place in that corner, also of wide ones.

### Info Bar

#### Fixed

- A bar or panel you hide takes its click areas along. They stayed where the blocks had been and caught clicks there.
- Blocks are up to date at once when a friend or a group member comes online, when you reach a new level, and when you pick other currencies to watch. The Played block's session goes on after a reload, as the gold and XP rates do, and a new level starts its time at zero.
- The Quests tooltip marks finished quests and says how many more there are past 20; the Zone tooltip gives the PvP status in the game's words, and free-for-all areas and PvP zones have the hostile color; the Profession block shows your second profession when the first place is empty; the Reputation block shows the faction's whole name; each tooltip has its title once.
- Today's calendar events, open invites and the next guild event show without opening the calendar first.

### Chat

#### Fixed

- A web address that ends in a bracket ("wiki/Mage_(class)") is a link as a whole. The right chat window's box leaves move mode when you turn that window off.

### Setup and profiles

#### Fixed

- The Modules step starts with what your role and class switched on, and those modules stay on when you go on. "Keep my layout" and Back also bring back the skin. The Layout step's map shows both orbs, and pages no longer lie on top of each other.
- A style you keep while you take another layout gets the sizes and colors it has in that layout; what you changed yourself stays. Before, it kept those of the old one.
- The reminder to finish the setup waits until the other conUI windows are closed.
- UI amount: every module now belongs to a level or to those no level switches, and Moderate is what a new profile has. Essential now also turns off Upgrades, Cast Tooltips and Mob Abilities, Quest Marks, World Buffs, Zone Info, Zone Quests, Map Notes and Transport Maps. If you picked Essential before, the page says "Custom" until you pick it again.
- Fanfare: picking a style no longer empties the built-in moments, and moments that had lost their names and sounds get them back.
- Click casting: a spell is suggested for one click only; a low level character got its only heal twice.

### Windows and skins

#### Fixed

- A window that closes while you drag or resize it lets go of the cursor; before, it stuck to it the next time it opened.
- The vendor, mail, auction and trade windows keep their place when you change their size with the mouse wheel or the screen is too small for them.
- Long menus end at a whole row and open at the entry that is picked.
- Large text: tabs, input boxes and cards grow with it, and so do the setup steps, the restock list, the mail log, the consumables picker, the blessing plan, the raid loot window, click casting, Quickdraw and the auction window's lists. So do the rare card and the summon prompt, which also makes room for a long name.
- Options: page descriptions have up to three lines, the version line wraps, and the previews of the dashboard, the flight view and the encounter timeline show everything. Looking at the flight view's preview no longer keeps the options window open in combat.

### Layouts and move mode

#### Fixed

- Close Combat layout: action bar 7 stays clear of the consumables bar above it at every UI scale. With the pixel-perfect scale the two touched at 1920x1200 and overlapped at 1920x1080. A bar you moved yourself stays where it is.
- In eleven layouts frames that lay over the target's debuffs or over each other have a spot of their own: target of target, totem bar, cooldown rows, class resource, pet, Feed Pet button, counters, focus, focus target and boss frames, and, where the layout has room, the threat meter, the combat timer and the consumables bar. Frames you never moved take the new spots at once, frames you placed stay.
- Move mode: no boxes for the power orb, the combat timer, the threat meter, the swing bars and the bag bar while they are not in use. The names of boxes that sit close together no longer cover each other.

### Loot Guide

#### New

- Gold farming has a third view, **Mining** (Mobs | Fishing | Mining): loops through the veins you can mine, ranked by gold per hour at your auction prices and with your live mining skill, also across into the neighbouring zone when the veins are there. The veins come from GatherMate2's mining database (its own finds and what you imported, such as GatherMate2_Data: /gathermate, Import, Mining, Merge) and from your own ore finds; conUI only reads them and writes nothing into GatherMate2. Without GatherMate2 only your own finds count, and the page says how to get the rest. GatherMate2 keeps a point for each kind of vein found at a place, so points within 10 yards are one place, which holds one vein at a time; how often a place holds one, and which kind, comes from classic-db's pools around it (0.17 of the places at once in the Eastern Kingdoms, 0.33 in Kalimdor). GatherMate2 keeps no Silver, Gold, Truesilver or Dark Iron next to the veins they share their places with, so a place gets them back where classic-db has them around. Veins in dungeons and raids are left out. A vein is worth its ore, stone and gems per open times the opens the server gives it with your skill (a vein can be mined several times until it is used up); veins above your skill or worth less than a tenth of your best are left out. You pick your speed (on foot, 60 % or 100 % mount) and the lap (short 3–5, medium 6–10 or long 10–16 minutes of riding); a lap shorter than the 5 minutes a vein needs to come back counts the veins of one respawn. *Start* puts the Waypoints arrow on the nearest stop and moves on as you get there (*Skip* for a stop you pass by, *Stop* to end), the loop shows on the world map and the minimap, and *Map* shows a loop there without following it. The tooltip has the sums: veins per lap by kind, riding and mining time, the place's fill, gold and veins per hour, the zones by gold. Plans are worked out a few milliseconds per frame and never in combat; a skill-up plans again only when it reaches the next vein's need, and new veins that GatherMate2 records count once 20 have come in, or when you open the page or change a filter. The loop planner is taken from GatherRoutes by noobskies (MIT). The loot data is version con-8 for it: what one open of each kind of vein brings and how full the vein places of each 200-yard cell are kept by their pools.

#### Fixed

- Best in Slot: the list for a slot leaves out test items and others nothing gives, unless you have one or saw it drop or on sale.
- Crafting: healing potions are under First Aid, as in WoW: Forever, and six mail recipes (Wildthorn Mail, Storm Gauntlets, Helm of the Great Chief, Invulnerable Mail, Heavy Timbermaw Belt and Boots) under Leatherworking, with the reagents and skill they need there. Twelve recipes nobody can learn in WoW: Forever are gone from the lists, the item sources and "Reagent for". The six Stormcloth recipes name WoW: Forever's own patterns and the Tailoring skill those ask for.
- Dungeon levels are those of the game's own group finder, in the Journal, in Zone Info and on the Group Board: among them Wailing Caverns (from 15), Shadowfang Keep (from 20), the four wings of Scarlet Monastery, Dire Maul, Upper Blackrock Spire (from 59) and seven of WoW: Forever's own dungeons.
- PvP: the battleground rewards of the other side no longer show among yours.
- Attunements: the class quests of Zul'Gurub, which is not in WoW: Forever, show only with all content on.
- Collections no longer list two legendary items that are not in the game.
- Your professions count while their group is closed in the game's skill list.
- My Adventure: "New standing" is written only when you rise to a new standing with a faction; before, it also came with the first reputation after every login. Opening a closed group in the game's skill list no longer writes its skills down as new. Entries already in your journal stay. The sound for a new zone is in the sound menu ("Quest log"), so you can pick it again.
- Gold farming with disenchanting now counts the current character's own Enchanting skill: it was read with a call that keeps only the first of the game's answers, so only your saved characters' skills counted.

#### Improved

- The loot data is version con-9, from classic-db c68b2b7 (2026-12-26) instead of 9f8848e (2026-12-15). The three commits in between change only classic-db's installer and its release scripts, so no record of theirs changes; the guild sync of attunements stays con-2-be949c5.
- WoW: Forever's own data is from build 1.60.1.71619 (it was 1.60.1.71427). Since build 1.60.1.71542, 26 Alchemy recipes ask for fewer reagents in the reagent-for tooltip and the profession planner: the four flasks take 20 instead of 30 of their herb and 6 instead of 10 of their second reagent (Flask of the Titans 20 Gromsblood and 6 Stonescale Oil), Major Mana Potion, Superior Mana Potion, Greater Arcane Elixir, Mighty Rage Potion, Elixir of Shadow Power and 17 of Forever's own elixirs and potions take one or two fewer of a reagent, and five of those (Elixir of the Owl, Elixir of Sages, Major Spellblasting Potion, Major Frenzy Potion and Major Mender's Potion) take a Crystal Vial instead of an Imbued Vial. The epic Premier rank rewards are item level 68 instead of 65 (their chest, leg and robe pieces 70), and The Watchers' four Warden's Signets item level 70 instead of 65. The gear simulator plays Mortal Strike with the 150 % weapon damage it has since then (it counted 100 %), and the 150 % counts for its bonus damage too (rank 4: 1.5 × (weapon damage + 160)); it reads the bonus after the percent in the spell's description. Build 1.60.1.71619 changes nothing else in this data; the higher damage it gives Mage spells (Fireball, Fire Blast, Scorch, Pyroblast, Arcane Missiles, Arcane Blast and Arcane Wrath) reaches the gear simulator through the game's spell descriptions.

### Talents and spells

#### Fixed

- Item scores, the suggested role and the spec named in the Info Bar and the character window follow your talents: the tree with the most points counts. WoW: Forever gives each class one specialization of its own name, so every warrior was Arms before and everyone a damage dealer.
- Channel ticks on your cast bar: the right number for the first ranks of Arcane Missiles, and ticks for Mend Pet, Starshards, Wrack, Penance, Rapid Regeneration and bandages. Cast effects use the game's own spell schools, such as arcane for Starfire, Moonfire and Volley.
- "Show my interrupt" knows Silence and the druid's Feral Charge, which also shows in the mobility row. Prayer of Mending's button lights up while it is on the target.
- Training: the pin for the nearest class trainer no longer leads to a trainer of the other side, such as Grom'gol for Alliance hunters. Riding shows as free for Paladins and Warlocks, whose class mounts bring it.
- Talent Planner: Iron Will has 3 ranks on WoW: Forever since build 1.60.1.71542 (it had 5), so a calculator link that takes Iron Will is read again instead of being turned down as a link for a different talent tree.

### Classes

#### Fixed

- Druid: the class setup has Claw from its first rank, cat spells only for melee and Moonfire for Balance.
- Paladin: the reminders start with Blessing of Wisdom and Concentration Aura for healers and with Seal of Fury for tanks, until you cast or pick another.
- Rogue: the poison reminder and the class setup know Deadly Poison V.
- Shaman: on the cooldown bar the off hand follows the main hand's pick, and without a pick the icons cast the shield and the imbue you cast last, else those for your role. The class setup finds Lightning Shield, the weapon imbues and Healing Wave at every rank, with Windfury for melee and tanks and Flametongue for casters and healers.

### Other addons

#### New

- ForeverLFG's whispers are worded differently each time and go out in the language of the player they are for. ForeverLFG's button for writing to a group leader or to a player who looks for a group still opens the whisper with the dungeons and roles filled in, now with one of 6 to 12 texts for the occasion and never the same twice in a row; you read it and send it yourself. conUI writes in German or English: German for players who came up in a search for German only or who write German in the public chat channels or whisper it to you, English for the others. Shift-click the button to take the other language, which conUI keeps for that player (a text you already changed stays); the button's tooltip names the language and why. For players it knows nothing of it writes in English, or in German if you set that. ForeverLFG's files and settings stay as they are, also when it updates, and a text you wrote in ForeverLFG yourself is left alone. Everything is under Integrations > ForeverLFG, and each part can be switched off.

#### Fixed

- Repairs are left to RepairBroker and selling gray items to LootPro while those addons run, so nothing is done twice; the Other addons page still lets you pick conUI.
- Details!: the box in move mode takes the size of a style you pick right away.
- Combat text: "Numbers over targets too" no longer asks for a reload, which changed nothing; the game reads that font when you log in.

## [0.7.5] - 2026-12-17

### General

#### Improved

- conUI has its own version numbers from 0.7.5 on; before, it carried EldoUI's version with an ending (0.7.4003-p1). It is still built on EldoUI 0.7.4003. The version check (Plugins > Notices) now compares with conUI players only: EldoUI players in your guild or group no longer bring a "newer version" line, conUI sends them nothing, and the line names conUI. Players still on conUI 0.7.4003-p1 don't learn of 0.7.5 or later from it. Plugins that name the EldoUI version they need are checked against EldoUI 0.7.4003, so 0.7.5 does not count as too old for them, and a plugin that needs a newer EldoUI says so with EldoUI's number ("needs EldoUI 0.7.4004 or newer, but this conUI is built on EldoUI 0.7.4003"). The Ready Check Report's version column compares conUI versions only: conUI 0.7.4003-p1 shows orange as older, an EldoUI player's version grey. Diagnostics, bug reports, the journal data block, the Loot Guide's footer and the move mode line say conUI 0.7.5; diagnostics, bug reports and the journal block add the EldoUI release it is built on.

### Loot Guide

#### New

- The Journal lists the boss loot of WoW: Forever's nine own dungeons (The Hall of Thanes, Ruins of Lordaeron, Excavation Site, City of Dalaran, The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold and The Shaper's Terrace) before you have run them. The items come from community guides (Method, wowtbc.gg and timesaver.gg, never Wowhead or another addon's data) and show as unconfirmed, with the sites that list them and without a drop chance; 184 items on 55 of 58 bosses, each checked against Forever's item table of build 1.60.1.71346 (Mana Wraith in Dalaran and King Op on The Shaper's Terrace have no loot in any guide yet). Rares, trash and Bossman Toof are left out, because only a boss fight can confirm a drop. The Lordaeron Captain's two items on one site are left out too: they are the Classic loot of the Shadowfang Keep rare Deathsworn Captain. What you see a boss drop confirms the guide's row: it keeps your "seen 1/2" and the Forever tag on that row, and your other characters' counts show there too; a drop no guide lists still gets its own row. The dungeon's header says "Drops per guides, unconfirmed", and its known drops, upgrades and wishes count the guide items. The dungeon map's boss panel shows the same rows as the Journal, for Classic bosses too (drops you saw that the data does not list, "Only while on the quest"). The item tooltip names the boss and dungeon with "per guides, unconfirmed" after the Classic data's drops (also with Drop chances on Classic only or Off, which hide your seen counts; Mob and Loot Info's own drops still show), the item page has a new section, In Forever dungeons, whose line opens the boss in the Journal, a click on such an item leads there, and the Wishlist groups it under its dungeon. The list is in EldoUI/Data/ForeverDungeonLoot.lua, kept by hand.

#### Improved

- The loot data is version con-7, from classic-db 9f8848e (2026-12-15) instead of 0be6987 (2026-12-05). Stratholme's undead packs now hold a random mix of Ravaged and Mangled Cadavers, Skeletal Guardians and Skeletal Berserkers, and its supply crates stand on 60 of 78 spots; Verog the Dervish, whom a script calls, has a spawn point in the Barrens; Nightbane Tainted One, Sharptooth Frenzy, Rot Hide Bruiser, Feegly the Exiled, the Heavy War Golems of the Slag Pit and Akubar the Seer stand where they belong; Andonisus, Reaper of Souls deals 177–329 damage; and the quest Junkboxes Needed is open to every class. Dungeon packs and gold farming now count the creatures a spawn group places the way the server picks them: the Dungeons window keeps all of Stratholme's packs and gets packs that were missing before (the 16 prisoners in the Stockade, 20 packs in the Sunken Temple, four in Wailing Caverns with Lady Anacondra's, Revelosh in Uldaman and Odo the Blindwatcher's pack in Shadowfang Keep), and gold farming counts such a creature by how many of a pack it makes up (a Stratholme pack of seven has two to three Skeletal Guardians, not a 4 % share). Gold farming no longer lists creatures that only a script or an event spawns: Verog, the Hive'Ashi Drones in Silithus, the Defias patrols a script calls in the Deadmines (the other Defias Overseers, Evokers, Taskmasters and Wizards stay) and the captains of General Rajaxx's waves in the Ruins of Ahn'Qiraj. The guild sync of attunements stays con-2-be949c5.
- WoW: Forever's own data is from build 1.60.1.71427 (it was 1.60.1.71346). 179 of its recipes ask for fewer reagents in the reagent-for tooltip and the profession planner (100 Tailoring, 35 Leatherworking, 32 Blacksmithing, 10 Enchanting and 2 Engineering recipes; Officer's Sabatons take 12 Thorium Bars instead of 20, Enchant Necklace - Agility takes 2 instead of 8 and 2 instead of 4 of two of its five reagents), 30 Tailoring recipes (the Circlets, Gowns and Leggings, the Nether Cuffs and Shoulders) no longer take a Greater Astral Essence or Greater Nether Essence, and Unsanctified Grenade takes 1 Thorium Bar instead of 2 Enchanted Thorium Bars. Singed Letter is a quest item, Pattern: Stormshroud Pants and Schematic: Gyrofreeze Ice Reflector bind on pickup, and the six Letters of Recommendation (Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking, Tailoring) start their quests. Forever's Life Tap text now names the health it converts without Improved Life Tap; the gear simulator reads that number and adds the talent once. The Talent Planner's talents and the simulator's other values are unchanged in this build.

### Auction House

#### New

- Pattern hints from the price server: when it has looked back at its scans for patterns (a weekday or hour when an item is cheaper, a house where it sells for more, a dip that came back, the hours with the most sales), the ones it rates strong or medium show as **Pattern** rows in the item's tooltip, for the auction house you are at, for 14 days. Hints only: nothing is bought, sold or posted by them. On by default under Prices from the server (*Pattern hints in the tooltip*); a file without hints changes nothing.
- AH Comparison: a buy list no longer needs *Check now*. From saved prices (yours and the price server's) you pick the rows the Sniper should buy and click *Make buy list*: each goes with the units last seen listed (at most your most units per item; all of them when the saved data doesn't know), at most the price that still meets your thresholds (a row under the margin at most its saved price). The Sniper searches each item before it buys and never pays more. What it bought from this tab counts against most units per item for at most Oldest check results (60 minutes) after the purchase, so a pick isn't blocked days later. A doubt about the selling side (old price, no usual price, weapon or armor) shows in the Note before *not checked*. Without a pick the tab says to click rows or Check now; *Check now* is still there when the tab itself should mark what pays and how many units there are.
- AH Comparison shows every item with a profit at the saved prices (after the other house's cut), not only the 40 most promising: with the price server's data that can be a few thousand rows, counted over a few frames so the game doesn't stall. *Items per check* (40) now only says how many of them *Check now* searches. *Buy there, sell here* shows all of its direction too.
- Sniper: a buy list order whose search finds nothing at or under its price reads *too dear* or *not listed* in orange on the Sniper tab (the tooltip has the cheapest price seen and when), and a line in chat says so once, again only when that changes. A search that finds it in reach clears it.

#### Improved

- A full scan that gets no answer within 2 minutes says so ("The full scan got no answer from the game server"), and its button shows when you can try again.

### Bags and loot

#### New

- Loot > Loot filter > Open containers opens the clams you fish up (Small Barnacled, Thick-shelled, Big-mouth and Soft-shelled Clam) from your bags by themselves, one at a time, or with Every container also bags, boxes and other items you can open; locked boxes and the items on Keep closed stay shut. It waits while you fight, cast or fish, loot, are dead, hold something on the cursor or have a vendor, bank, mailbox, trade, guild bank or auction house open (where using an item would sell, store or attach it), and it needs a free bag slot. Between two fishing casts the next clam opens right after the bobber's loot, and a stack of containers opens one after another. A container whose contents don't fit waits for one more free slot, and one that shows no loot gets one more try 20 seconds later. If the game blocks it on WoW: Forever, it says so once and tries again after the next game update. Off by default; also on the Conveniences page.
- Loot > Loot filter > Never loot leaves the items on its list in the loot, from any corpse, bobber or chest, so they never reach your bags: add them by name, link or item ID, or pick them from your recent loot, and Gray items too leaves every Poor item behind. While it is on, EldoUI does the auto loot instead of the game (the game's Auto Loot shows off meanwhile and comes back when you turn it off), closes the loot when only listed items are left and can say in chat what stayed behind. Money, currencies and a container's contents are always taken, a roll's item, the master looter's items and a slot that can't be read stay untouched, and Shift takes everything; looting by hand isn't possible meanwhile. It needs the game's Auto Loot on; turned on later, Never loot starts right away, and turned on again while conUI was off (the setting is account-wide), it is held off again at the next login. A corpse you leave items on can't be skinned, and if you remove conUI while it is on, turn the game's Auto Loot back on yourself. Off by default; also on the Conveniences page.

## [0.7.4003-p1] - 2026-12-11

conUI's own changes on top of EldoUI 0.7.4003, gathered since the fork; earlier conUI releases (such as 0.7.4001-p1) brought some of them already.

### General

#### New

- Fishing's Only the splash turns every other sound off while fishing: music, ambience, dialog, emote, pet and ping sounds. The sound effects with the splash stay on, and your own settings come back when fishing mode ends.

#### Improved

- conUI shows its texts in English or German. The Danish pack (EldoUI_Locale_daDK) and the Loot Guide's translations other than German (French, Spanish, Brazilian Portuguese, Russian, Korean and Chinese) are removed; on those clients conUI shows English. If you had picked Dansk, conUI starts in English, even while the old EldoUI_Locale_daDK folder is still in Interface\AddOns; delete that folder to tidy up.
- The remaining rules for other languages are gone from the code: the language list, flags and plural rules know English and German only, and an old language pack of another language left in Interface\AddOns is no longer offered. Dates, fonts and the keyboard guess stay as they were on German and English clients; a French client now gets the US keyboard guess (the French layout can still be picked under Key sets), and clients without Latin letters get conUI's own fonts. Daily Word and Word Hunt lose their Danish modes, Wowhead links offer Game language, English and Deutsch (a language picked earlier, such as French, now opens the English page), and the weapon masters' names for other clients are removed (they were English on a German client before as well). The Loot Guide search starts from three letters on every client (a Chinese, Japanese or Korean character no longer counts as three), the folder name EldoUI is recognized in English and German texts only, and positions saved before 0.7.1000 under a preset's name move over for the English and German preset names.

### Unit frames

#### New

- Unit Frames > General has Crisp edges: black lines round the health and power bars, the portrait box, the info panel and the cast bar, with one line between health and power, 1 to 3 screen pixels thick (Automatic: 2 on 4K and other screens taller than 1600 pixels). The bars move in by the line, so the frames keep their size.
- Light bar edges draw a light line along the top of the health, power and cast bar fill and a fainter one along its bottom. They are drawn in whole screen pixels, so they stay sharp on every bar height.
- The Clean bar texture (General > Textures): a soft gradient with no grain, bands or lines.
- Dark bars (Unit Frames > General): one look for every class and unit. Every health bar is one dark color, the lost health a lighter one, and the name shows the class or reaction color while the health value goes from green to red. Both colors can be changed.

### Tooltips

#### New

- Loot Guide: reagent for. A crafting material's tooltip names the professions whose recipes use it and how many, yours first. Hold Shift for up to eight recipes with the amount they need, the skill they need in its color and whether you know them. The recipes come from EldoUI_LootData, WoW: Forever's own craft facts and the recipes your profession window showed, whose reagents count over the loot data's. Rogue poisons show for rogues only. While it shows, the Alts module's own "Reagent for" steps aside, so there is one such block. Tooltip page: Always by default.

#### Improved

- The tooltip can be moved: move mode shows its box right away, in the Combat view it opens in, and Tooltip > Position has Move. The tooltip grows away from the screen edge you put it near, and Smart keeps it there while the bags are open unless they cover its spot.

### Loot Guide

#### New

- Gold farming, a new Loot Guide tab after World (`/eui gold`): which creatures bring the most gold per hour now. The filters at the top are your level (4 below to 3 above, or all levels), the open world or instances, elites (off by default) and the disenchant value (on), and they are kept for each character. The line beside them says where the prices come from ("Prices: full scan 2 days ago (Horde)"); before your first auction scan a hint says the values are vendor prices, and without a character with Enchanting on the realm and faction a line says the disenchant value changes nothing. The list groups the creatures into Top spots (up to 15 % below the best) and Good spots (up to 35 %) instead of places, then the next 40 with Show more. Each line has the creature, its zone and level, gold per kill, about gold per hour in whole gold, its three most valuable parts (items by name and icon from the game, world drops as "green world drops", coins), how old the prices are and notes: how many items have no auction price, unsure prices, a kill that hangs on one item. Hover a line for the sums: coins, each item with amount × value and where the price comes from, world drops with vendor value × the factor from your scan, kills per hour from fight, rest, looting, walking, the camp and its respawn, which of them is the limit, and the Classic note. Map pins the camp the sums use first, then the others; a click opens the creature page, which shows the same values per kill as the line (labeled as values, not chances), also for the creatures only the gold data knows, and its Back returns to the list where you left it. The list is worked out a part per frame while the page is open, never in combat, and again when new prices come in or an enchanter comes or goes; meanwhile the old list stays where it was, with a note at the top.

- Gold farming puts your own farming next to the estimate. A line beside the prices says your pace: "Pace: × 0.82 from your 4 sessions", or the model and how many sessions it still needs; its tooltip explains the sums and lists the sessions. From three Farming bar sessions of this character with at least 10 corpses looted (saved since this version, so they know your level, and with at most a fifth of the corpses from creatures the guide does not know), the kills per hour of every line are multiplied by your pace: for each session, how long the model would have taken for its corpses divided by how long you took, the median of the last ten, held between 0.3 and 2. It changes the pace, never the respawn limit, and the list is worked out again only when the factor moves by 2 % or more. The new switch Your pace (on, kept per character) turns it off. Where you farmed the zone before, the line says "measured here 11 g/h" and its tooltip has Your sessions in the zone, with gold per hour and corpses looted per hour, labeled as the Farming bar's own numbers (its item value, before the auction house cut). With Mob and Loot Info, the tooltip also shows what you saw: corpses looted, the mean coins against the data's, and loot that clearly differs from the Classic data (an item seen in "4 % instead of 21 %" of the corpses), from 50 corpses, at least twice or half as often, and only when chance alone would explain it less than once in a hundred; the line then says "loot differs" and the creature page shows the same. New corpses in Mob and Loot Info update the lines at once. Every drop a creature names on its own can be compared (the loot data now knows the chance of at least one copy per kill), and both count only corpses with loot: the expected rates are divided by the creature's chance of having any loot. When nothing can be compared yet, the tooltip says so. The hint changes no sums.
- Gold farming has a switch at the top, Mobs | Fishing (kept per character); the mob view stays as it was. Fishing ranks the fishing areas of the open world by gold per hour: what a catch brings at your own auction prices (the same price rules as for the creatures, every catch on its own, so even the rarest trophy fish counts with WoW: Forever's vendor price, which is far higher than Classic's; the seasonal Winter Squid and Summer Bass count for their share of the year), times the chance a cast catches with your skill, times your casts per hour. The chance is the server's rule (Classic core): your skill with its bonus (pole, lure, gear) minus the skill the area needs plus 5, out of 100, so 5 % at the area's skill, every cast from 95 above it, and nothing below it; areas under your skill do not rank and stand in their own section with what they need, and so do the spots where you catch only quest fish. Without Fishing learned nothing ranks. Your casts per hour are the median of your own Fishing sessions with at least 30 casts, from two of them; until then the list uses 300 an hour and says so. The head shows the prices, your casts per hour and your skill; each line the area and its zone, the skill it needs ("any skill" for the easy waters), the chance, gold per catch and per hour, the three most valuable catches, the age of the prices and notes, and Map shows the zone on the world map where the Loot Guide knows it. Hover for the sums: the catches with their values, the chance with the formula, where the casts come from, your catch rate as information, how many catches your catch log has there, and the Classic note. Without fish schools. The loot data is version con-5 for this (the fishing areas in Gold.lua).

#### Improved

- The loot data (EldoUI_LootData) is version con-1 in record format 2, our own: it leaves out what nothing read (the item spell list, the creature spawn count and type, the object type and object loot table, three quest fields, the rare flags, the event schedule, content phases and role notes, the instances' areas and phases, the licence line and two counts), and the Simplified Chinese names are gone (English and German stay). The Loot Guide reads format 2 only; an older loot data folder shows as needing an update. The guild sync of attunements compares the loot data's own version, so it no longer matches EldoUI players.
- The loot data is version con-2, from classic-db be949c5 (2026-12-04) instead of ec4f596 (2026-09-22): new spawn camps for about 150 creatures, most of them in Ashenvale, Stonetalon Mountains, Winterspring, Azshara, Durotar and Teldrassil, the Blood Red Key drops at 10 % instead of 4 %, and the druid Aquatic Form chains lead night elves and tauren to their own Trial of the Lake. Creatures a player places with an Engineering device (target dummies, the Compact Harvest Reaper) no longer count as farming spots, also those that now have loot, so the Advanced Target Dummy is gone from the creature list. The guild sync of attunements compares con-2-be949c5.
- The loot data is version con-3: it adds Gold.lua, the data of a gold farm guide that is coming (no page shows it yet). It holds the creatures you can farm: normal and elite ones that the Horde or the Alliance can attack, without rares, bosses of the highest rank, creatures with a service (vendors, quest givers), critters, guards of either side and creatures that only show up during an event or a quest. For each it keeps the coins, the largest camp with how many of the creature live there in the mean (a spawn point shared with other creatures counts only its share), their respawn time and how far apart they stand, whether each side sees it as hostile, neutral or friendly, and every drop with how many copies a kill gives, the world drops summed up by quality, armor or weapon, binding and item level. The sums behind the guide are done too: gold per kill from the prices of your own auction scans only (the median of the last 14 days' lows, less the auction house's cut, never below the vendor price; with one or two days of prices marked unsure and held to half a kill's worth; vendor prices and a hint before your first scan), world drops valued with a careful factor from your scan, the disenchanting value when one of your characters on the realm and faction can disenchant (its materials only with at least 3 days of prices; a twink counts once it has logged in with the Characters module on), kills per hour from fight, rest, looting, walking and the respawn, and the level, elite and side filters. WoW: Forever's own sell prices, bindings, qualities and disenchanting rules are taken where they differ. The other loot data files, the guild sync of attunements (con-2-be949c5) and every page stay as they were.
- The loot data is version con-4, same classic-db commit: Gold.lua adds, for every drop a creature or its reference tables name on their own, the chance of at least one copy per kill where it differs from the expected number of copies (an item that comes 1 to 2 at a time, one in two groups, a reference table rolled twice), and the chance that a corpse has any loot at all (for the 843 creatures where it is below 1), both by the server's loot rules as a player without the quest sees them. Gold.lua grows from 966 to 1014 KB; older readers skip the new parts. The other loot data files and the guild sync of attunements stay as they were.
- The loot data is version con-6, from classic-db 0be6987 (2026-12-05) instead of be949c5 (2026-12-04). Its two new updates change a quest's scripts and a creature's text, none of which the loot data holds, so no record changes; the guild sync of attunements stays con-2-be949c5.
- WoW: Forever's own item data is from build 1.60.1.71309 (it was 1.60.1.71139): Don Julio's Band and Don Rodrigo's Band are one limit group now (Band of Don), so Best in Slot picks at most one of them (Forever also lets every class wear Don Rodrigo's Band now; the Loot Guide still filters items by their Classic classes); Unforged Rune Covered Breastplate is a quest item; Blinding Powder and Encrypted Twilight Text are no longer bound, so the gold farm guide values Encrypted Twilight Text at its auction price instead of as bound; and item 275985 starts quest 97267. Two cooking recipes have this build's reagents in the reagent-for tooltip and the profession planner: Skywall Souffle takes 1 instead of 2 of its first reagent, and it and Pincer Bites take item 2678 instead of 10284. The Talent Planner's druid tree was already on this build (Improved Starfire 2 ranks, Dreamstate where Moonfury was), and so was the combat simulation (Starlight Wrath, Eclipse, Moonkin Form); it finds Starlight Wrath by its spell ID only and no longer by its old name Improved Wrath.
- WoW: Forever's own data is from build 1.60.1.71346 (it was 1.60.1.71309): the boss order knows the four new dungeon set 2 bosses, so the Loot Guide lists Mor Grayhoof after Lord Valthalak in Upper Blackrock Spire and shows Jarien and Sothos under that name in their place in Stratholme (it was Jarien, after the other bosses); Isalien stays last in Dire Maul East. The gear simulator follows the build's values: Hemorrhage deals 145 % weapon damage, 210 % with a dagger (it counted 100 %), Lone Wolf gives 15 % instead of 20 %, and Call of Thunder adds 5 % crit to Lightning Bolt and Chain Lightning, as the one-rank talent does on Forever (it counted 1 %); the talent's new mana cost reduction is in the costs the simulator reads from the game. The Talent Planner's 467 talents are unchanged in this build.

#### Fixed

- An item the server does not have, or never answers for, is no longer asked for again on every redraw of a Loot Guide page (each answer redrew the page, which asked again); it is asked again after five minutes.
- The item page no longer says that the sources it does not list have small chances when they do not. The loot data names the best eight drops of an item; Robo-mechanical Guts hid four creatures in Gnomeregan that drop it at 80 %, as often as the listed ones. Hidden drops as good as the weakest listed one are now listed too, from 1 % and up to eight (those in the open world first), and the line under the list says how many are left and the best chance any of them can have, rounded up ("3 more sources with a chance of at most 5% each are not listed."), or that they all have the same chance ("44 more sources with the same chance (25%) are not listed."). The source label at the top and where a click on the item leads count the added drops too, so an item that also drops in the open world opens its page instead of the Journal. Drop chances in German use a decimal comma ("1,5%").
- Six German names from the loot data are correct now: Arkaner Nullifizierer X-21 (it read "Arkaner 'ifizierer X-21"), the quest Atiesh, der korrumpierte Hohestab and the four quests Atiesh, Hohestab des Wächters (they showed the English title in brackets). The loot data's German names come from classic-db, where these are broken.

### Auction House

#### New

- Prices from the server: a program on your PC can write the latest prices of every auction house from your price website into the new folder EldoUI_MarketData, and conUI reads them at login or after /reload (an addon can't read files or the internet while the game runs). Usual prices, the tooltip, Quick Sell, Crafting Profit, AH Comparison, disenchant values, the gold farm guide and the Sniper use them. A price you saw yourself after the server's scan wins, each day's low is the lower of both, and nothing of the server's is saved. The tooltip says *(server, 2 h ago)*, the Sniper tab shows how old the data are, both in orange after 3 hours. Auction House > Prices from the server turns it off. The file format is on the wiki page Prices from the server.
- Sniper with server prices: items the server lists at or under their limit are searched first, the others one search in four. **Server bargains** next to Hits lists items the server shows at or under 70 % of their usual price (with 5 days of prices and a usual price of at least 2 gold, all adjustable); a click puts one on the Sniper and searches it once. Buying stays one click or key press of yours after that search.
- The AH Comparison tab (short *Compare*, after Crafting Profit) puts the saved prices of your faction's auction house and the neutral one (Gadgetzan, Booty Bay, Everlook) side by side. Its overview shows both houses: items with a price, the newest price, the last full scan and what is missing ("Scan once there"), with the time until the next full scan is allowed. The ranking *Buy here, sell there* lists what is cheaper here than it sells for there: units to buy, price here, what a unit brings there after that house's cut (5 % faction, 15 % neutral), the profit per unit and in all, the margin and the competition there (units listed by others); a row that does not pay says why. The sale is counted carefully (the lower of the undercut last lowest price and the usual price there); the deposit there is shown as the risk of a round without a sale. *Check now* searches the most promising items once each (at most one every 2 seconds, only while the auction house is open, stops on close), or a full scan of the visit serves as the listings. *Make buy list* hands the rows that pay (or the picked ones) to the Sniper as "AH Comparison", each at most the highest price that still meets both thresholds, within the most gold per list, with the Sniper's limit hint and Raise limit. No buy list from saved prices, from listings older than *Oldest check results* (60 minutes), while a check runs or while the ranking is counted again; rows not searched in the check, with prices there older than 24 hours, without a usual price there or for weapons and armor (one price for every suffix) go on a buy list only when you pick them. *Buy there, sell here* shows the other direction from saved prices. *Sell here* keeps what the Sniper bought for the other house and, at that house, opens it in Quick Sell (posting stays your click; what Quick Sell posts there leaves the list). New options under AH Comparison: least margin (20 %), least profit per unit (20 silver), most units per item (20), most gold per buy list (100), oldest prices of the other house (24 h), oldest check results (60 min), also without a sure sale price (off), items per check (40), check interval (2 s). The wiki page *AH Comparison* has the sums and a worked example.
- The Sniper tab has the Full scan button too (top right, next to Reset limits), the same as on the Shopping List and AH Comparison tabs: one click is one full scan. Its label shows the minutes left of the 15-minute lock (*Full scan (12 min)*), its tooltip says it is not the Sniper's own scan of the watched items, and it does not start while a Sniper purchase step is open (a price to confirm, a purchase waiting for its answer). While a full scan is asked for or read, the Sniper and the profit checks wait with their searches. On the Sniper tab the status line says when the usual prices, and the Sniper's percent limits, include the scan. In German the button is now *Vollscan* everywhere (it was *Komplettscan* in the auction window and *Vollscan* in the Loot Guide).
- AH Comparison, from the review: the buy list holds only at the auction house and in the visit it was made in; it ends when the window closes (a line in chat says how much was bought), and the Sniper never searches or buys it elsewhere. A ranking counted with other options (options page, another profile) makes no buy list and is counted again; Crafting Profit does the same for most crafts and the own-materials switches set on the options page. What was bought from the same listings counts against most units per item. Each item takes the newer of its check search and this visit's full scan. Closing the window while the ranking is counted no longer causes an error. A purchase that fails after all takes its own cost off the Sell here list, so the average stays right. The Sell here list is kept per character. The neutral house unpacked for a scan or the Sell here list is packed again when the window closes.
- AH Comparison keeps its last check: each auction house's last *Check now* is saved, so closing the auction window or a reload no longer throws it away and the next visit ranks with it at once. Its listings count for a buy list for 60 minutes from the check's start (*Oldest check results*, 5 to 1440 minutes, also on the Thresholds panel); a full scan's listings count as long while the game runs. The state line says when the listings were read (*4 of 40 pay (check of 14:32)*) or that the check is too old. What the Sniper bought from those listings still counts against most units per item, until a check searches the item again or a full scan runs at that house. A saved check keeps each item's cheapest listings up to 1000 units.
- AH Comparison: rows that don't pay can be picked for the buy list too. A row whose data is not sure (not checked, old or unsure prices there, weapons and armor) goes with its units up to the highest price that meets your thresholds; a row under the least margin or least profit only with the units at its own cheapest price, so the Sniper never pays more than the row shows. A row at a loss, with nothing to buy or without a sale price can't be picked, and a click says why. A picked row that doesn't pay reads *picked* in orange, its Qty and Profit show what the buy list takes, and its tooltip the price it pays at most. Picks stay when the auction house closes and opens again, not at the other house or once the check is too old.
- The auction house throttle keeps every waiting request in the order of the clicks instead of only the newest: a full scan clicked before a Quick Sell click or a Shopping List search is no longer lost, which kept the scan buttons grey and the Sniper waiting for the rest of the visit. A full scan ends 2 minutes after the click without an answer. While it waits for its answer, the Sniper key starts no new purchase. Load more results sends nothing when a new search started while it waited, so the pages of two searches never mix, and a second Refresh of your auctions while the first one waits asks only once.
- Full scans and item searches also save how many units other sellers list with the lowest price (the AH Comparison's competition column). A full scan of 50,000 listings adds about 157 KB to the plain price list and about 17 KB to a packed one.

- Save full scans for a website (Auction House options, under Crafting; off by default): each whole full scan is kept in the saved file as one JSON text per auction house, in its own saved variable `EldoUIAuctionExport`, with every item's ID, name, quality, lowest unit price, units and listings (yours count too). An addon can't send anything or write a file, so a program on your PC sends the text on to a website of your own once the game wrote the file; after each kept scan a question offers the reload that writes it at once (*Reload the UI?*, one click on the secure Reload button; *Later* waits for your next logout). A scan stopped half way is not kept. The game names a scanned item only when it has seen it before; the others get their name from the game's item cache or from conUI's loot data (German names on a German client), and the rest is asked from the game and written at the reload, so the website shows a name instead of a number. About 300 KB per house; switched off, the text leaves the file at the next logout. The wiki page *Auction website* describes the format.

#### Fixed

- The neutral auction house (Booty Bay, Gadgetzan, Everlook) is recognized again. Its goblin auctioneers belong to no faction, and the game answers nothing for them instead of "Neutral"; the visit counted as an unknown house, so the full scan said "The full scan isn't available right now." and no price was saved there.
- Sniper tab: its state (Stopped, Running, Searching ...) and the session's spending ("Spent ... of ...") sit on the Hits line now. In the top line they did not fit next to the German labels of Full scan and Reset limits and lay over the item box and over each other. The spending moves left of Clear buy list while that shows.
- The status line at the foot of the window ends at your gold: a long message (such as the full scan's on the Sniper tab) is cut with "..." instead of running out of the window over the gold, and pointing at it shows all of it.
- AH Comparison: the *Thresholds* button did nothing (the options window opens only from /eui and its other doors, not from a plain click). It now opens a panel on the tab: least margin, least profit per unit, most units per item for the Sniper (how many units *Make buy list* hands it), most gold per buy list, oldest prices of the other house and *Also without a sure sale price*. Save (or Enter) keeps them and the ranking is counted again; a buy list made before keeps its units until you make it again. Ctrl-click still opens the options page, and the button's tooltip lists the current values.
- AH Comparison: the sums in the ranking no longer run into each other or get cut off ("499g 99...", "38g 24|..."). Each is rounded to two coins (7g 83s, 39s 13c; from 100 gold on to the gold) and is exact in the row's tooltip; thin lines part the columns, which grow with the list text size, and the column headers explain themselves on hover. The selling side's column is now *Competition* (units others list there); how old the price there is and on how many days it had one stay in the row's tooltip. Rows show the item's name as soon as the game knows the item, instead of "Item 12345". The view buttons are as wide as their labels, and the line of thresholds next to *Thresholds* gets shorter when it does not fit. In German *Verkauf netto* is now *Erlös je*.

### Chat

#### Improved

- The Trade Board reads German chat on any client: "VK", "Verkaufe", "Verkaufen", "Verkauf", "Biete" and "Kaufe" start an offer ("Suche" already did, with a craft or an item link), and the crafts are known by their short forms and other spellings (VZ, VZler, Verzauberung, Schlossknacker, Schneider, Lederverarbeiter, Schmied, Alchimist, Alchi, Ingenieur, Ingi). On a German client the game's own craft names and Silber and Kupfer counted before; now they count on an English client too. Kupfer inside a word (Kupferbarren) is no price, and "5k" stays no price. "Biete" before a role ("Biete Heiler für Strat") or a price ("Biete 20g für Arkanitbarren") is no sale. English, Danish, French and Spanish lines are read as before. The German name of Alchemy is now Alchimie, as in the game.
- The Group Board reads German group posts: "suche Gruppe" is a player looking for a group; "Suche Tank für BRD", "Suchen noch einen Tank für Strat", "2x DD gesucht für Scholo" and "Heiler sucht Gruppe für BRT" are read when they name a place (or quests), so "Suche Tank Schild" and guild adverts stay out. After LFM it finds the roles behind brauche, brauchen, braucht, benötigt, suche, suchen, sucht, fehlt and fehlen, with Heiler, DD and Schaden as roles and small words and counts between them ("LFM BFD brauchen noch nen Heiler und 2 DD"), and it knows the German short forms of the places (BRT, HdW, Kloster, TSG, ...). English posts with a count or "dd" before the role now get that role too ("LFM RFC need 1 tank", "LFM Scholo need dd"); other English and Danish posts are read as before.

### Combat

#### Fixed

- Your damage numbers over enemies show again in a party or raid. The hit numbers on plates skip groups unless In groups too is on; there Blizzard's own damage numbers, which are only your hits, now show instead of staying off.

### Bags and loot

#### New

- The auction house has a Sniper tab next to Shopping List, Quick Sell and Cancel Undercut. Drop an item on it (or use an item of the Shopping List's watch list) and give it a price limit: a fixed price or a percentage of its usual price (80 % to start, Starting limit on the options page), with the most units and the most gold to buy of it if you like. Start sniper searches the items with Snipe on, one after another, every 5 seconds (Sniper search interval, at least 2) and only when the game's auction house throttle is ready and no search of your own waits; it stops when you click Stop or the auction house closes. Listings under the limit show as hits with a sound, a flash of the taskbar and the Buy button, and the watch list's alert in chat or as a toast. One key does it all: Sniper: confirm, buy or scan (Key Bindings > AddOns), or the large button at the bottom of the tab, which always says what the next press does. Each press does exactly one thing: confirm a commodity whose price came back, else buy the best hit, else search the next item when the throttle allows. An item is bought at its buyout; a commodity such as Mageweave Cloth is first priced by the auction house, and the next press confirms it only if the price is not above what the search showed, the limit and your limits; otherwise the purchase is canceled. A new or changed hit can only be bought after a short lock (Lock for new hits, 0.5 seconds to start, 0 = off), so a press meant as a search never buys it by accident. A row's Buy button buys that hit. Nothing buys, confirms or posts by itself. The Sniper never spends more than Sniper gold per session (100 gold to start) until you click Reset limits or reload. After a purchase it offers to post the item again, just under the cheapest listing left or at the usual price, with Quick Sell's duration, only while that pays after the house's cut and the deposit; one click posts it once. The watch list keeps its target prices; an item's Sniper settings are saved with it. Other parts of conUI can hand the Sniper buy lists (item, units, highest unit price) that the same key works off.
- The auction house has a Crafting Profit tab: it ranks the recipes your character knows (open each profession window once, for example Blacksmithing and Mining) by what they earn at the auction house now. Check profit searches every product and material once, one after another (every 2 seconds, Profit check interval), only while the auction house is open, and can be canceled. Materials cost the listings row by row from the cheapest, your own bags and bank count at their market value (or free, if you tick Count your own materials as free), vendor materials such as flux and coal at the vendor price, and ore plus your smelting recipe when that is cheaper than bars. The product sells at the lower of the undercut lowest listing and the usual price, less the house's cut and the deposit. A recipe pays when it reaches Least margin (20 %) and Least gold per item (1 gold) and still makes a profit at the highest prices on its buy list; it is planned for up to Most crafts per recipe (5), fewer when listings run out or get dearer. Soulbound products and products without a price are shown as such, and the number of listings of the product shows the competition, since the profit is an estimate. Make buy list hands the materials to the Sniper's buy list with the highest unit price the plan counted with; the Sniper key buys them, one press per step. When the Sniper's session gold is too small, the tab says so and Raise limit raises it just enough. Pin in the planner pins the recipe in the Profession Planner. Nothing on the tab buys, posts or cancels by itself.
- Crafting Profit: the least profit per item is set in silver (20 silver to start, steps of 1 silver); a value saved in gold moves over (0 stays 0). A recipe that does not pay names why in the Crafts column (under 20s each, margin under 20 %, no profit, loss at top prices, materials missing, soulbound, no price). A recipe that misses a threshold but makes a profit, also at the buy list's highest prices, has Make buy list anyway and Pin in the planner for the largest number of crafts that still does. Right-click a material for Buy at a vendor: a marked item is never bought at the auction house, costs the vendor's price (or the auction price as an estimate) and leaves the crafting buy list at once.
- Sniper: right-click a watched item to take it out of the Sniper, edit its limit or delete it from the watch list; a buy list order has an x and a menu to remove it or buy it at a vendor, and Clear buy list takes every order off. An open price check of what is removed is canceled; a purchase already sent is counted.
- Crafting Profit: pick the number of crafts (1 to start) with – and +; pays up to 5 says how far it pays, and the materials, sums, steps and buy list follow the pick (Make buy list for 1 craft). Each material says what is in your bags, what to get from the bank, what to buy and what to smelt or make first (buy 10 Heavy Stone, make 4 Heavy Grinding Stone), and a line under the list gives the steps in order. The known recipes show as soon as the tab opens, from the last check or the saved prices, marked as not current until you check again.
- Sniper: an order bought in full leaves the buy list by itself with a line in chat, and a bought list says what comes next. The Drop an item, Reset limits and Clear buy list buttons are as wide as their label, and the Snipe column shows Buy list in full.
- Crafting Profit: the deposit of an item is counted at 60 % of its vendor price for 24 hours (5 % and 20 % for 2 and 8 hours), as measured on WoW: Forever, and at the real share once Quick Sell or Blizzard's sell screen has shown one. Since the deposit comes back with a sale, the profit no longer takes it off; it shows as the deposit at risk per item, with a warning when one round without a sale eats half the profit. 2 h / 8 h / 24 h buttons pick the duration (Quick Sell's for the visit too). Use your own materials (on to start) can be turned off to plan as if you had nothing. Reset vendor marks on the options page. The tab's short name is Make (Herstellen).
- Sniper: type an item's name in the box next to Start sniper and pick it from suggestions (from 3 letters; names that start with the text first, upper and lower case and umlauts alike); dropping an item on the box still works. Nothing is asked of the auction house while typing.

#### Improved

- Sniper (review fixes): a purchase counts against your limits as soon as it is sent, so stopping the Sniper, closing the auction house or switching the module off while it is on its way can no longer let the same units or gold be bought twice; only a clear failure gives the gold back, and only an error about the bid ends an item purchase. A price is taken only when it fits the Sniper's own price check, not just after another check ended or while another purchase checks a price, and a second price before the confirming press is checked again. A caged pet's search takes only its own species. A press that would buy something else than the hit shows buys nothing and shows the new hit behind a new lock. Item auctions of more than one item are no longer bought, and posting an item again gives the price per item. A new buy list never reuses an old order's ID.
- Crafting Profit (review fixes): a ranking from saved prices or an earlier visit can no longer be bought or pinned, also not right after a click on Check profit, while the check runs or while the ranking is counted again (after a vendor mark with many recipes); the summary says why. A product whose search failed or was skipped is shown as Price not checked, without a buy list, and the end of the check counts such products; a material whose search failed says Search failed. A material marked for a vendor without any price no longer costs nothing: the plan names Vendor price unknown and is neither good nor bought anyway. Own stock without any price says it is counted at 0. A recipe that makes 1 to 2 is counted with 1 (the tooltip shows 1–2; recipes saved before count their whole average). Other sellers' units in a listing that also holds yours now count (listings, the lowest price of others, the Sniper's price to post again); an item auction's price to post again is per item. Units the Sniper bought and the mailbox still holds count as your stock, so a new buy list does not buy them again. A guild member's profession window no longer saves its recipes as yours, opening another profession while recipes are read starts over, and a profession you unlearned drops its recipes (only one the game listed for the character before and no longer lists, so a name that never matches removes nothing). The deposit's learned share is kept per auction house and taken from the posted item's own vendor price.
- Crafting Profit and Sniper (follow-up): an item auction of several units (a stack), which the Sniper never buys, no longer counts as a material to buy, so a plan can't count on it; its price per item still counts as competition for the product. Auction house errors about a bid are now read by name from the game (with the known numbers only where the game has no such list), and Self-found counts as one. A purchase that got no answer in 30 seconds stays first in line for two more minutes: a late failure gives its gold back instead of being taken for the next purchase, a late success changes nothing.
- Auction house: the bottom tabs no longer run into each other in German. The size a tab's label is measured at is now the size it is drawn at, also after a hover, and in a narrow row the tabs take short names (Einkauf, Unterboten, Handwerk) with the full name in their tooltip. The Crafting Profit tab's Listed column and its note under the materials are no longer cut off.
- The Farming bar counts corpses you loot in combat too, between two mobs: before, the corpses count skipped every loot window opened in combat (hidden values are still skipped, as they were). Skinning, mining or herb gathering a corpse, and pick pocketing, no longer count as a looted corpse, also for an empty corpse you only skin; Mob and Loot Info no longer records them either (no corpse, and the leather is no drop of the creature; what it recorded before stays). A saved session now also keeps your level at its start and how many corpses of each creature you looted (the 20 most looted), for the Loot Guide's Gold farming; both survive a reload during the session, and older sessions show in the history and the journal as before.
- Fishing saves your fishing sessions for each character (the last 20): casts, catches, fishing time and zone. A session is the fishing bar's count, which goes on across pauses and pole swaps as before; it is saved when you log out or reload and before /eui fish reset. A gap of more than 2 minutes between two casts is a pause and does not count as fishing time; shorter ones do. The Loot Guide's Gold farming takes your casts per hour from them; the catch log is unchanged.

#### Fixed

- Every item up for roll gets its EldoUI roll bar again. From the second drop after a reload the roll area stayed one bar high, so with several items only one could be rolled on until the next /reload. The game reads a bar's place back with a tiny rounding error, and EldoUI took that for someone else moving the bar and stopped laying the bars out. The Test bars button and the roll bars among move mode's test frames show their three bars again too: a new bar could not be placed at all, and a failed preview also stopped the real roll bars until the next /reload.
- Right-clicking items in EldoUI's bag window works every time again. The search box made the window redraw itself in every frame (about 40 times a second with a folded section such as the keyring), and a click that fell between two redraws was lost. The guild bank's search box no longer repaints in every frame either.
- The bag window can be moved with /eui move right away: its box shows in the Combat view move mode opens in, with its name at the top and under the other boxes, so the chat and Details! boxes it covers stay draggable. Bags > Windows has Move the bags and Move the bank.
- Right-clicking an item in EldoUI's bag window to use it (hearthstone, keys, recipes, or to put it into the trade window) is no longer blocked until a reload after a visit to the bank. EldoUI's bag window no longer runs the game's own bag code: bags opened from the Info Bar, with /eui find or with another window stay open until you close them.
- Picking Bags in the Finder no longer blocks right-click use from the bags after a visit to the bank: it opens and closes EldoUI's bag window the same way the Info Bar does.
- The mailbox's Open all takes every letter in one go again, also with a lot of mail. It waited a fixed moment between letters instead of for the server's answer, so when the answer was slow it asked for the same gold or item twice, the game reported a mail error, and Open all stopped until you clicked it again. It now waits for each answer, as the game's own Open All does. Gold or an item the game refuses, such as a unique item you already carry, stays in the mailbox while Open all carries on with the rest and says so at the end; auction sales that look the same are still taken. Letters that come into the inbox while it runs, beyond the first 50, are opened too, and Return waits for each answer as well.
- Open (n) on the mail toolbar empties only the letters you ticked. When a ticked letter without text was emptied, the game took it away and the next letter moved into its place, so that one was emptied too. Open (n) and Return now also stop when new letters come in, since the ticks could then point at other letters.
- Picking one of your characters under Alts in the Send Mail address book fills in the first name and the surname, so the letter goes out instead of failing, and it shows in that character's mailbox at once. Recent keeps a name only once the letter went out, and a character's first name left there becomes the full name.
- The Alts window's guild crafters: the recipe lists you share name your characters with their surname, so Whisper on the Crafters tab reaches them, and crafters show as online when they are. A first name alone from an older list gets the full name of the one guild member online who has it, and crafter names follow your name format.

### Leveling and quests

#### New

- The Party Quests panel steps aside in combat: it goes away when a fight starts and comes back when it ends, if it showed before (Party Quests > Hide in combat, on by default; a visibility rule that shows the panel in combat wins). A Party Quests button in the minimap's addon button bin shows or hides the panel, like /eui party; its icon is gray while the panel is off. Turn the button off under Party Quests > Minimap button.

### Map and minimap

#### Fixed

- The coordinate box and the waypoint arrow can be dragged as soon as move mode opens: they now show in Combat mode, the view it starts in. The coordinate box's right-click menu has Move, and a switched-off arrow leaves no box in move mode.
- The quest log from the Info Bar's Menu block, and a map pin, world quest or event link clicked in EldoUI's message windows, open the map through the game's own request now, like the Info Bar's map blocks. Before, they ran the game's map code from EldoUI's code and left the map tainted until a reload, and pressing L, M or Escape then logged "Blocked: EldoUI tried to call the protected function SetPassThroughButtons()" over and over. The Menu block's quest log opens the map the way you last left it (with or without the quest log) and no longer closes an open map. A map pin link sets the waypoint as before, without the game's ping on it. (The Finder's quest log is EldoUI 0.7.4003's own fix.)

### Other addons

#### New

- RestedXP's list of every guide step folds away and back with one click: a RestedXP step list button in the minimap's addon button bin, or a key (Key Bindings > AddOns > EldoUI). The current step card and the arrow stay. EldoUI uses RestedXP's own Show step list switch and gives the list back at the height you had, where RestedXP would open it at its default height. Turn the button off under Integrations > RestedXP.
- Integrations > RestedXP has Sizes to fit EldoUI: RestedXP's guide text and arrow text take the size of EldoUI's own text (Large text counts), and its arrow, active items and targets grow by as much. A window scale you set goes back to 100 %, since the larger text does the job. EldoUI asks first, names the RestedXP profile, and Undo puts every value back. The guide text changes after a reload.
- While EldoUI places RestedXP's guide, layouts also place RestedXP's arrow right under the layout's waypoint arrow spot (EldoUI's own arrow keeps the spot), and its active items and targets beside the guide, where move mode moves them too. Dragging them in RestedXP moves their spot; a click alone does not. With the guide kept in RestedXP, or TomTom on the arrow spot, they go back where RestedXP had them. A window you had placed yourself stays there until you pick Put it on the layout spot on the Other addons page, where Place RestedXP arrow and windows switches all three off.
- Other addons that the layout places: a frame that loses its spot (to another addon, or because its spot is not for it now) goes back where it was, a click on a frame no longer counts as a drag, and the Other addons page names only the spots an addon really has.

## [0.7.4003] - 2026-12-02

### Setup and profiles

#### Improved

- First-time setup suggests a layout for the game's Classic or Enhanced experience, and Overview shows the active setting.

### Unit frames

#### Fixed

- Fixed errors in custom text for units whose identity the game restricts.

### Group frames

#### New

- Show a green mark on party and raid frames while your Renew is active.

#### Improved

- Ready Check Report recognizes more raid consumables and can show selected protection potions and shared resistances.
- Raid rows and columns show their actual group numbers when sorted by group.
- Group member tooltips explain phasing, and the phase icon is tinted for players on another layer.

### Action bars

#### Improved

- Color-blind safe colors cover the default range and low-power tints, with your custom colors taking priority.

### Talents and spells

#### Improved

- Spell tooltips can show the next trainable rank, its level, and its price.

### Auras and cooldowns

#### New

- Aura Groups can track your current WoW: Forever world buffs and their remaining time.

#### Fixed

- Bloodrage and Blood Fury keep separate cooldown icons and keybinds when their names match.
- Auras on target and focus frames fade with the frame when a group member moves out of range.

### Info Bar

#### New

- Weapon skill shows the rank and cap of your equipped weapon.
- Reputation tooltips show your session change, hourly pace, and time to the next standing.

### Chat

#### Improved

- Web links in ordinary channel messages are faster to display when using the game's channel names and timestamps.

#### Fixed

- Fixed errors when using the chat box, the emoji picker, and emoji suggestions in restricted content.

### Tooltips

#### New

- See which recipes use a reagent and which of your characters know how to make a crafted item.
- Creature and quest tooltips can show known item drop sources and your progress on active collection quests, including tracked quests in a group.
- Rare, elite, and boss tooltips can show known drops from your wishlist, Best in Slot plan, and upgrades for your character.

#### Improved

- An optional item section and the Journal's Database filter show items changed in WoW: Forever.
- More items show which quest they start, including quests already in the Journal.
- Item tooltips show when the game confirms there is no vendor sell price.

#### Fixed

- Fixed errors when styling or positioning tooltips while the game restricts their layout.
- Disenchant estimates skip epic weapons and armor below item level 40 on WoW: Forever.

### Bags and loot

#### New

- Creature tooltips and nameplates can mark WoW: Forever quest starters you recorded from that creature.

#### Improved

- Seen vendor sources stay in the Journal after a game update while prices refresh on your next visit.
- Gear comparisons show the set bonuses an item would complete or break and include known stat changes in the upgrade score.
- Hold Shift on a gear comparison to read the game's description of a known set effect.
- Crafting remembers recipe offers and prices from merchants you visit.
- With safe colors and shape marks enabled, EldoUI's bags and personal bank use a circle for Uncommon, a square for Rare, and a triangle for Epic when a slot has room.

#### Fixed

- Crafting lists 806 more WoW: Forever recipes with reagent amounts, learning paths, and known station and tool requirements.
- Crafting shows learned enchantments that apply directly to gear.
- Rogue poison binding and vendor values use current WoW: Forever data while item details load.
- Crafting verifies material lists and amounts when it remembers recipes from your profession window.
- Vendor and Auction House controls stay in sync when you close and reopen them quickly.

### Journal

#### New

- Quest details can open the game's current objective or turn-in location on the map.
- Browse and search your fishing catches and the places you recorded them.
- The Access tab shows entry levels, known keys, attunement progress, and available Group Finder and lockout details.
- Item sources show rewards and choices you have seen on quest panels.
- Filter each profession by verified camp recipes.
- In Zones, open more quests to see the items they require according to Classic data.

#### Improved

- WoW: Forever dungeon loot shows drops seen by your other characters alongside your own observations.
- WoW: Forever dungeon maps list known bosses and mark those you defeated on the current run, even when the map has no boss positions.
- Dungeon and raid summaries can show the loot you received and wishlist items from bosses without a recorded kill.
- Dungeon and raid runs show defeated bosses, their times, recorded attempts, and your deaths.
- The Journal has roomier navigation and familiar WoW icons for its pages.
- Dungeon headers show game artwork, with clearer level bands, quest details, and recipe pages.
- Dungeon loot filters stay clear of the boss preview in a narrow window or with large text.
- Dungeons and raids keep their icons when Group Finder artwork is missing.
- Find dungeons by level, zone or boss and see your quest progress before opening one.
- Attunements track more dungeon keys, including the Dalaran Sewer Key for both factions, and count keys kept on the keyring.
- Classic dungeon and raid bosses follow the game's encounter order wherever the source matches, with grouped fights together and rare spawns below.
- Open profession guides from the Journal, find recipes by ingredient, and see which crafts can raise your skill.
- See the bosses of WoW: Forever's nine new dungeons before your first kill, in the order listed by the game.

#### Fixed

- Dungeon wings that share a map keep their own level ranges and Group Finder details.
- Quest details can show the title and objectives from your quest log even when the quest has no catalog entry.

### Leveling and quests

#### New

- My Adventure suggests nearby zones when you outgrow an area or have few quests for your level. The experience tooltip can show where to go next.
- The Guides page lists unfinished class quests for your race and opens their steps in the Journal.
- Camp tooltips show the profession and which of your characters know the recipe for supported camp features.

#### Improved

- Eldostar can check an item's own cooldown when you have it on an action button.
- The Talent Planner previews supported WoW: Forever builds from current calculator links.
- My Adventure compares your recorded dungeon XP with your recent XP outside instances and shows a typical run in the trip plan.
- Eldostar supports countdowns in guides and keeps item removal and quest abandonment checked off once completed.

#### Fixed

- Finder opens the quest log through the game's own button while out of combat.
- The companion quest tracker keeps its own fade and position when you show it again.

### Map and minimap

#### New

- Hover the coordinate line on a zone map to see local flight masters and your fishing catches.
- Gathering can remember approximate locations of nodes you point at on the minimap.
- City services adds repair and stable master pins on the world map and minimap.
- Use /way nearest flight or the waypoint menu to mark the closest flight master for your faction.

#### Improved

- Pick a map detail preset and adjust any pin group from the Map Notes settings or the map button.
- Gathering can show only the herbs and ore for your learned professions.
- City services shows flight masters from the game when available, and the tooltip names the source.
- City services uses the game's faction affiliations when filtering service pins.

#### Fixed

- The standard fishing bobber no longer appears as a fishing pool on the map.
- Dungeon entrance pins and Zone Info stay usable when the game withholds an entrance.
- Clearing a waypoint or Loot Guide mark keeps the map pin you placed yourself.
- Normal map clicks remain available when the game cannot set up the right-click shortcut.

### Windows and skins

#### Improved

- The Gold tab and Info Bar show character balances by faction and by realm or Forever ruleset.

#### Fixed

- Skinned windows avoid unnecessary restyling when you open and close them quickly.

### Other addons

#### Fixed

- EldoUI can leave player, target, and focus cast bars to Quartz while keeping its other unit frames.

### Options

#### Improved

- Quality of Life adds more game controls for targeting, threat, auto loot, tracking, camera behavior, and display.

### General

#### New

- Raid Tools can show group members in other known locations, highlight summon requests, and display your Soul Shard count.
- Raid Tools lets the group leader or an assist share a short note for the group to read.
- Browse public chat group listings by activity, level and role, with Player Notes filtering and an optional cue for new matches.

#### Improved

- Group Finder shows listing age and matching personal instance lockouts, with optional filters for both.
- Hover the Consumable Bar, the fishing cast button, or the nearby rare control to bind a key in Keybind mode.
- Filter Group Finder listings by activity, class, and leader level.

#### Fixed

- Group Finder keeps the game's icon for new players clear of listing details at larger text sizes.
- The fishing log remembers catches made with the game's own controls while fishing mode is paused and records readable item quantities.
- A single audio device change no longer triggers repeated sound restarts.
- Copied error reports leave out private profile text and better redact quoted details.

### Classes

#### New

- **Hunter:** Beast tooltips show pet families and abilities learned by taming, with your pet's ranks on Shift.

#### Improved

- **Mage:** Alts shows a mage's recorded Comprehension rank and current cap alongside their professions.

#### Fixed

- **Druid:** Skyborne druids can see their Cure Poison and Aquatic Form quests in Training and the Journal.
- **Druid:** Balance gear comparisons account for Starlight Wrath, Eclipse, and Moonkin Form.
- **Druid:** Balance comparisons recognize Starlight Wrath when your client uses its previous name.

## [0.7.4002] - 2026-11-26

### Setup and profiles

#### Improved

- The Profiles page saves a named copy in one click and shows who shares a profile.

#### Fixed

- Renaming a profile keeps its recovery copies and updates the name of its imported layout.

## [0.7.4001] - 2026-11-26

### Setup and profiles

#### Fixed

- Creating or renaming a profile rejects a name that differs from another profile only by capitalization.

### Journal

#### Fixed

- Item tooltips name the WoW: Forever dungeon bosses you saw drop the item and show how often it dropped.

## [0.7.4000] - 2026-11-25

### Highlights

- The Minimap no longer offers layer hopping in WoW: Forever.
- EldoUI shows one quest list while the supported quest addon's tracker and integration are enabled.
- EldoUI keeps your saved profile and character data when it can identify your character without a realm name.
- The Profession Planner uses WoW: Forever skill-up thresholds where available.

### Unit frames

#### Fixed

- Sample auras no longer overlap live auras when entering test mode or re-enabling the frames.

### Group frames

#### Fixed

- The instance counter now estimates five entries per hour by default and keeps saved custom limits.
- Use Same run as last in the instance log to combine entries for the same dungeon run.

### Nameplates

#### Fixed

- Quest progress matches your full character name when another player shares your first name.

### Action bars

#### Fixed

- Action Bar 1 shows the correct abilities during priest overrides, possession, and vehicle use.
- Spell menus show the highest known ranks and refresh after combat.
- Range colors update correctly when a button's action changes.

### Tooltips

#### Fixed

- Tooltips for characters whose identity the game restricts stay stable when you press Shift or change tooltip options.

### Bags and loot

#### Fixed

- Saved auction prices and history stay with their market when realm information is unavailable.
- Crafting shows WoW: Forever skill-up thresholds where available, and the Profession Planner uses them for its leveling plans.
- The Loot Guide shows updated binding for Bronze Mace and item levels for the four Darkmoon Cards.

### Leveling and quests

#### Fixed

- EldoUI shows one quest list while the supported quest addon's tracker and integration are enabled.
- Party Quests makes Share available again after combat.
- The quest tracker stays hidden during boss fights when the boss addon's hide option is enabled.

### Map and minimap

#### Fixed

- The Minimap no longer offers layer hopping in WoW: Forever.

### Other addons

#### Improved

- EldoUI recognizes more experience bars, shaman totem bars, quest highlighting, and account-wide interface settings.

### Saved settings

#### Fixed

- EldoUI keeps your saved profile and character data when it can identify your character without a realm name.
- Mail keeps recent recipients and sent history separate between Forever rulesets when realm names are unavailable.

### General

#### Fixed

- Player Notes keeps characters with the same first name separate when realm information is unavailable.

## [0.7.3100] - 2026-11-21

### Setup and profiles

#### Fixed

- A character that moves to another ruleset is recognized at login: EldoUI asks once whether to bring over its settings, profile, Journal, bags and history, start fresh, or ask again later.

### Layouts and move mode

#### Fixed

- A full Consumable Bar no longer covers action bars, the stance bar or other boxes in any built-in layout, and in Compact HUD the incoming combat text no longer overlaps the reminders.

### Group frames

#### Fixed

- The instance counter uses WoW: Forever's limit of 10 new instances per hour, and raids for up to 20 players count toward it while 40-player raids do not. A limit you set yourself stays; the old default of 5 moves to 10 once.

### Action bars

#### Improved

- The key map gives your race's active abilities, such as Stoneform or Berserking, a key on buttons your class leaves free, and the keybind setup can place them. Classes with no free button keep them in the spellbook.

### Combat

#### Fixed

- In Warsong Gulch the Flag back bar runs 12 seconds after a capture, the time both flags take to return on WoW: Forever.

### Info Bar

#### New

- A new PvP rank block, and an optional PvP rank bar with the Status Bars, show your season rank and the Rank Points to the next one, or that you reached this week's cap. The tooltip adds the season total, the cap's rise, the season's end, the next rank reward and your kills.

### Bags and loot

#### New

- The Consumable Bar can show a button each for your cure against disease, bleeding and poison, picking the one that fits your level, and each can get a key. The Melee style turns them on.

#### Improved

- Item scores and upgrade arrows count the percent bonuses on WoW: Forever gear (hit, critical strike, haste, expertise, dodge, parry and block) in every client language, and the Loot Guide counts them for items the game has not loaded yet.

#### Fixed

- With the EldoUI skin on the game's combined bag, each slot keeps the game's art that shows which bag it comes from.

### Journal

#### New

- The Reputation page lists WoW: Forever's own factions, such as the Nightclaw Druids, Kirin Tor and The Watchers, with what each sells at every standing and the reputation still to go. Earthen Ring shows the standing where its reputation stops.

#### Improved

- Dungeon levels, "fits your level" and My Adventure's dungeon cards follow the levels the dungeon finder recommends whenever the game gives them, and the dungeon's tooltip says so.
- Rares and elites outside dungeons that the Loot Guide does not know yet, such as WoW: Forever's new ones, are now noted, and Report new content includes them so they can join the guide in a later version.
- The Attunements tab lists Barrow Deeps and Hyjal Summit with the day they open and what you can already get ready: level 60, the Brooch of the Wardens and each related reputation with its next reward. Their Journal pages say no attunement has been announced.
- The Onyxia's Lair attunement says that every raid member needs their own amulet.

#### Fixed

- When a help bubble is showing the first time you open the Loot Guide, its tour starts as soon as you close the bubble instead of on the next open.

### Leveling and quests

#### Fixed

- Eldostar's home, arrival and zone checks work on game clients in every language, so "make this inn your home" goals tick by themselves and steps meant for another zone show only where they should.

### Map and minimap

#### Improved

- Zone Info knows WoW: Forever's new zones (Riverglades, Shen'dralas, Mount Hyjal and Zephras Isle) and shows their level range and territory when the game gives none.
- Gathering knows WoW: Forever's Heavy Thorium vein in Mount Hyjal once you mine it: its pins and tooltip show the Mining 300 requirement, and the skill filter treats it like every other vein.
- Zone Info lists Krol'dok Stronghold as a dungeon of Riverglades, with its level range.

### Other addons

#### Improved

- More WoW: Forever addons are recognized. With a flight timer addon kept, EldoUI's flight bar stands back, and a resource bar addon takes over Class Resources' bars. Party and raid frame, loot browser, Hardcore and convenience addons get their own row on the Other addons page.

#### Fixed

- When the boss mod addon hides the quest tracker during a boss fight, EldoUI's Quest Tracker no longer shows it again mid-fight, and after the fight it follows your own visibility setting.

### Classes

#### New

- **Hunter:** The Training window's Pet abilities tab shows your pet's happiness with the damage it gives, whether loyalty is rising, its next loyalty rank, its experience and what its family eats. Beasts you could tame show what they eat in their tooltip.

## [0.7.3006] - 2026-11-19

### Info Bar

#### Fixed

- The Hit and Spell hit blocks count the hit rating on your gear, so they match the character sheet.

### Bags and loot

#### Fixed

- Every loot roll gets its roll bar at once, also while the item's details are still loading, so no roll is missed or shown in the game's own window instead.
- The game's own roll windows no longer reappear over the action bars after a loading screen while EldoUI's roll bars replace them.
- With the game's roll windows moved, each one opens directly on the roll spot and stays where it opened while other rolls start and end.
- Roll bars stay in the order their rolls started, so a new roll joins at the end instead of pushing the others down.
- The loot window closes with Escape, closing it ends the loot, an empty corpse or chest no longer leaves the loot open, and a leftover loot confirmation closes with the loot.
- Every item in the loot window shows, also one whose details the game keeps hidden, and a row from the last loot no longer disappears under a new item.
- EldoUI's bank window offers more bank space again: a button on its side bar buys the next bank tab, with its price and the game's own confirmation, also when the bag bar is off.

## [0.7.3005] - 2026-11-18

### Setup and profiles

#### Fixed

- Pointing at the Apply button under Preset packs in the setup shows its tooltip again instead of an error.

### Chat

#### Fixed

- At the start of a battleground, "players have joined the battle" no longer repeats in chat with an error flood and lag; later joins and leaves show one line each.

### Tooltips

#### Fixed

- Pointing at a player in a battleground no longer shows an error when a part of EldoUI that adds tooltip lines turns on or off.

### Bags and loot

#### Fixed

- Turning off the loot window's Move switch gives the game's loot window its own scale back without upsetting Edit Mode.

### Leveling and quests

#### Fixed

- The quest tracker no longer reports aura errors in battlegrounds, and the objective counts and quest title colors appear one frame after the game lays the tracker out.

### Map and minimap

#### Fixed

- Opening the world map with its key in a battleground no longer reports a blocked action, after the Info Bar, the flight view or the experience bar opened the map earlier.

### Windows and skins

#### Fixed

- The battleground results window opens without a stutter at the end of a large match, and the score table styling no longer logs time limit errors.

### General

#### Fixed

- Entering a battleground no longer shows an error from the character overview's calendar check.

## [0.7.3004] - 2026-11-17

### Journal

#### Fixed

- A long attunement or key chain in the Flowchart view has a scroll bar that reaches the last step, and Shift+mouse wheel scrolls a wide chain sideways, so you no longer need to make the window taller to see the end.

### General

#### Fixed

- In Gnome Dash you steer an animated gnome and, after a mushroom, a dwarf that runs, jumps and faces the way it moves, instead of a portrait picture.

## [0.7.3003] - 2026-11-16

### General

#### Fixed

- Names in Cyrillic, Korean and Chinese show their letters on nameplates, unit frames and every other place EldoUI shows a name, where they were empty boxes before.
- In Gnome Dash, the gnome and the dwarf wear their own clothes and colors instead of showing plain white.
- Gnome Dash has calm scenery on every course, and coins and opponents show as round pictures without boxes, so it is easy to see what you can stand on.

## [0.7.3002] - 2026-11-16

### Nameplates

#### Fixed

- Changing your target with an ability or key no longer shows an error from the target's nameplate.

### Map and minimap

#### New

- Layer hop has two new options, Leave the group by itself and Invite without a card, both off until you turn them on.

#### Improved

- Layer hop asks the players in your zone directly and also works with players who use the most common layer addon, so many more players can invite you to another layer.
- The layer chip reads your layer the way the live realms keep it, so it shows the same layer as other players near you.

#### Fixed

- The minimap starts without an error again after you log in. Minimap ping names are not available on the current game client, so their setting is hidden.

### General

#### Fixed

- In Gnome Dash, the gnome and the dwarf face the way they run instead of running backwards.

## [0.7.3001] - 2026-11-16

### Bags and loot

#### Fixed

- Right-clicking a potion, food or other usable item in the bag window uses it again.

### Map and minimap

#### Fixed

- Logging in no longer shows a blocked-action error from the minimap, and the minimap now shows the name of the player who pings it.

## [0.7.3000] - 2026-11-16

### Highlights

- Flight Games is on by default and the Games box appears on your next flight path.
- Auto UI scale keeps the full layout width on 16:10 screens.
- Move mode can undo your last change and keeps locked frames in place when you reset.
- Profile resets, copies, deletions, and imports keep a backup you can undo from the alert.
- Choose group quests and dungeon routes separately for each character in the leveling guide.
- Bag and bank windows share the same look and stay sharp at any window scale.
- Dungeon bosses in the Journal learn their drops from group and solo loot.
- The Alerts tab keeps its lines between sessions and follows your EldoUI language.

### Setup and profiles

#### Improved

- The setup step that imports EldoUI profiles into your other addons is now Addon profiles, so Other addons names only the options page.
- The Styles, Keys and spells, and All set steps open with two short sentences each, and every button and description calls it the setup, as in "Run the setup again".
- Resetting, copying over, deleting or importing into a profile keeps a copy first, and an alert offers Undo or Keep. The copy also stays on the Saved data page.
- The questions before a reset, copy or delete name the other characters that use the profile, say what happens to them, and say when the setup opens again.
- The one-click pack names the other addons it turns off before you press Apply.
- /eui setup opens the EldoUI setup like /eui install, and the new /eui addonsetup names the addons it writes profiles into and waits for your Yes.

#### Fixed

- Undoing the last setup in combat says it runs when combat ends, and typing /eui install several times in combat opens the setup once afterwards.
- Undoing a profile deletion restores the Otherwise use choice and the profile you return to after leaving a group, while keeping choices you changed afterwards.
- Undo setup works on the profile under its new name after a rename, and never brings back a profile you renamed or deleted.
- On a new or reset profile, Group frames set to Blizzard frames, untouched and Nameplates set to General colors keep that choice after a reload.
- Copying or importing General settings keeps your layout. A new Layout choice brings the other profile's layout, with its frame sizes.
- When the Keys step can't set your keys (a spell on the cursor, or keys changed since the preview), the setup stays on that step with the warning and no longer says the keys were applied.
- The Welcome page now explains how to set up another profile instead: switch to it on the Profiles page, and the setup starts over there.
- Undo the setup turns the addons the setup turned off back on, and its question names them.
- With profile rules on, a profile you pick yourself stays until your content or talent group changes, leaving a group goes back to the profile you were using, and a new Otherwise use choice covers everything no rule fits.
- Importing a string from a newer or an unreadable EldoUI, or one that needs a layout you don't have, now says so instead of calling the string damaged, and an export that can't be made names the part and the reason.
- All frame positions, as a share string or copied from another profile, now also brings the places and sizes of the game windows you dragged. Strings made before keep your windows where they are.
- Undo setup on a profile the setup made finishes again: you are back on your earlier profile and get the prompt to reload.

### Layouts and move mode

#### New

- Undo last takes back your last change in move mode, one step at a time: a drag, a nudge, a typed position, an attach or a reset. Ctrl+Z does the same.
- A key binding opens and closes move mode (Key Bindings, AddOns, EldoUI).

#### Improved

- The move panel names the point a position is measured from in words, X, Y, Grid and the arrows explain themselves, and a box without a number shows its value again.
- A frame dragged against the edge of the screen now sits flush on it.
- Reset all in the move panel asks first, and frames you locked keep their place. Shift-right-click no longer resets a locked frame.
- Dragging stays smooth with many boxes on screen, and the grid follows a new UI scale or window size while move mode is open.
- On a 16:10 screen the Auto UI scale keeps the full width every layout was made for, so the frames sit as they do on 16:9 with a little more room between the top, the middle and the bottom of the screen.

#### Fixed

- Raid Tools has room beside the enemy spotter and counters in the built-in layouts.
- A fight that starts during a drag ends the drag where the frame is and keeps that place, instead of leaving the box stuck to the cursor.
- Combat now says why move mode closed and opens it again after the fight, with Undo changes still able to put everything back.

### Unit frames

#### New

- Optionally show your interrupt's icon and cooldown while your target or focus casts.
- Quest icons on your target and focus show mobs needed for your unfinished objectives.

#### Improved

- The player's PvP badge can show when your PvP flag expires, with the same countdown in its tooltip.
- Test frames show sample buffs and debuffs in each block's size, rows and direction, and every boss frame shows its sample cast bar, so spacing can be judged without a target.
- Health and power texts have their own size and can be nudged on each frame, so the health number can be larger than the name or moved off an edge. The defaults look as before.
- The layering setting in the gear is now Stacking order, and its description says when to change it.
- Cast times on the unit frames count in tenths of a second, like the nameplates, and the spark and channel ticks stay crisp at every scale.

#### Fixed

- Cast bars under the unit frames line up with the frame's edge to the pixel, and the spell icon shares one border line with the bar.
- A centered name no longer runs under the health text, and a name beside the bar uses the whole bar when health text is off.
- Test frames show what the real frames would: hidden texts stay hidden, texts follow their format, the player frame carries your name and class color, and the sample cast follows the time format and cast color.

### Group frames

#### New

- An optional healer mana list shows class-colored names, mana bars, and your chosen raid or party healers.
- A Loot button on the Raid Tools bar shows the loot method, the master looter and the threshold. The group leader clicks it to pick the method, the master looter or the threshold; everyone else sees what the leader set, and a line in your own chat can tell you when it changes.

#### Improved

- The ready check report shows when a group member is eating or drinking and leaves them out of the missing-food count.
- The member who hands out the loot under master loot gets the game's master looter mark next to the leader crown. It moves when the leader picks someone else and can be turned off under Indicators.
- The Ready Check Report shows a thin bar with the time left to answer, and after the check one line in your chat says who is ready, who said not ready, who never answered and who is offline. By default only a leader or assistant sees it, and Post to group sends it on a click.
- The role icon can leave out damage dealers so only tanks and healers stand out, and sorting by role can put healers before tanks.
- The world marker buttons on the Raid Tools bar light up while their marker is on the ground and dim when it is not, and the tooltip says Placed or Not placed.
- Party and raid frames light up under the mouse in the same soft white as the player and target frames, so frames side by side look alike.

#### Fixed

- Where the game lets EldoUI read a debuff, the dispel highlight and glow stay off for debuffs on the Never show list, following the debuff row's Use the Never show list switch.

### Nameplates

#### Improved

- The health text can sit left, center or right in the bar and has its own size per plate type. By default it gets smaller on a thin bar so it stays inside.
- Stack and countdown numbers on plate auras grow with the icon, so they no longer cover a small icon or get lost on a large one, and the Auras tab can set both sizes.
- The three mode buttons say what you see after a click, the Overlay and Pulse glow highlights explain themselves in the list, and the color order says which color wins.
- Name-only plates show your target with a line under the name in the target color, and a lighter line on the plate under the mouse.
- The slim styles Twilight slim and Whisper use smaller raid marker, crowd control, elite and quest icons that fit their thin bars.

#### Fixed

- Buffs beside the bar and the target arrows sit next to an ordinary mob's bar, with room kept only for the elite, quest and pet icons the unit has, and both arrows the same distance out.
- Your target's plate keeps sharp one-pixel borders at its larger size.

### Action bars

#### New

- Choose whether right-clicked actions on EldoUI bars use their normal target or your character.
- An Active look setting picks how a button shows an active stance, Auto Attack or a toggled spell.

#### Improved

- Macro names have a position setting on the Text tab and in each bar's own text settings. If the count shares the macro name's row, it moves clear of the name and the keybind.
- The Auto Attack and Auto Shot pulse, the glow on a newly placed spell and the spellbook hover highlight follow the button's shape.
- Pet and stance buttons use the bars' cooldown numbers and Icon zoom, and the preview and move-mode stand-in show each bar's button shape, growth and fill order.
- Your other characters (Ask me, Automatic, Off) can now be changed on the Keybinds page, and the New spells choice uses the same words.

#### Fixed

- The hidden vehicle seat picker no longer catches mouse clicks.
- Keybind mode keeps keys character-specific until you confirm sharing them across your account, including when combat starts or the window closes.
- /eui kb classic opens Classic movement, a key set's name works after /eui kb, and /eui keybind, keybinds and bind open keybind mode. The key notice says "One thing" when only one thing is in the way, and the preview says how to use a key set while you manage your own keys.
- Button borders stay one sharp pixel on a bar scaled above or below 100 %.
- Lock action bars no longer jumps back to an old value after you change it in the game's options.
- A bar at 0 % opacity takes no clicks and shows no tooltips.
- The pet and stance bars follow the Text tab at once, without a reload, and small buttons get a keybind that fits.
- Show the keys on bars 1 to 3, from the setup or the key set alert, can now be turned off again on the Keybinds page, and Show keybind says when it applies.
- Undo last key set leaves keys you changed by hand since alone, asks first on the Keybinds page, and has one name everywhere.
- Key set confirms say when your keys are shared by your account, keybind mode asks before saving one character's keys for the whole account, and a bound key names the action it was taken from.
- Spell cues light Judgement and its own button for Seal of Fury, and Aspect of the Beast glows on its button while it is up.

### Talents and spells

#### Fixed

- The level-up card no longer lists ranks of talents you don't have, and its training cost is right.

### Auras and cooldowns

#### New

- Buff and debuff tooltips say who cast them: you, a group member, your pet or theirs. The line stays away when the game keeps the caster hidden.
- Pick the spell and rank each class buff reminder asks for: the imbue per hand, your armor, aspect, aura, seal or blessing. Right-click the icon or use the Class buffs page; by default it follows what you cast last, at your highest rank.

#### Improved

- Buff and debuff tooltips open toward the free side of the screen, and the weapon enchant icons follow each style preset with the debuffs.
- The buff and debuff preview follows every stack and time setting: stack size and place, time place, the time bar and grayed buffs from others.
- The Debuffs tab no longer offers Yours first and Gray out others', which grayed out nearly every debuff from enemies.

#### Fixed

- The time text under a buff no longer sits on top of the time bar.
- On the Blizzard tab, Scale and Time left under Blizzard's buffs are grayed out while their Move or Improve switch is off.
- Blink when expiring blinks visibly with Swipe with numbers, which now shows one countdown per icon, and Color by time left is only offered where it applies.

### Combat

#### New

- Hold Shift before releasing your spirit in a dungeon or raid with an optional safeguard.
- Instances can automatically start combat logging in raids or in raids and dungeons.
- Nemesis keeps a history of opposing players, lets you rank them on a personal priority list, and can alert you outdoors after three confirmed kills in either direction.
- In battlegrounds, a Next resurrection bar at the top of Battleground Timers counts down to the spirit healer's next wave while you wait, in your faction's color, and goes when you are back.

#### Fixed

- Open Nemesis history updates as soon as the game confirms who killed you.
- The Class Bar offers WoW: Forever's new cooldown abilities and counts teleport runes and Light Feathers once their spells are learned.
- Right-click a cooldown on the Class Bar to choose its spell rank for each character, or let it follow the highest rank you know.
- A full Class Bar starts a second row after 10 icons, so a paladin's or mage's bar no longer hangs over the player and target frames; Icons per row sets where it wraps.
- A combat text event's sound plays when its line appears, and a burst of lines with the same sound plays it once.
- A new custom combat text area always starts at its default place, also after deleting a dragged one with Gamepad Mode UI on.

### Info Bar

#### New

- Shift-click the Zone or Coordinates block to put your location into the chat line you have open.
- The Time and Date tooltips list waiting calendar invites, today's events, the next guild event and the reset countdowns, and both blocks show a dot while an invite waits. The Guild tooltip names the next guild event.
- A Group block shows the group size, how many tanks, healers and damage dealers it has and who is offline. Its tooltip shows the leader, assistants, loot method and master looter and lists the raid by group. Click opens the raid panel and right-click opens Raid Tools options.
- A Lua errors block counts the new entries in EldoUI's error log, lists the newest in its tooltip and opens the log on a click. It takes no room while nothing is new.

#### Improved

- Every block you can click lights up under the mouse with the same soft hover as other controls, the » button too, and the Currencies, Item level, Custom currency, Reputation and Played tooltips say what a click does.

#### Fixed

- The Durability tooltip includes repair costs for damaged items in your bags.
- The gold, hearthstone and rate tooltips show their gains, losses and cooldowns in the color-blind safe colors when those are on.
- The hearthstone panel no longer shows an error when the game keeps the item count hidden.

### Chat

#### New

- The optional Trade board keeps recent public chat offers in one searchable window and opens a whisper draft when you click an offer.
- An optional setting invites players who whisper your exact keyword when you are out of combat. It is listed with the other conveniences in the setup and on the Conveniences page.
- An optional setting adds Guild invite and Who to player right-click menus.
- Hide system messages about learned and unlearned spells with an optional chat filter.
- Right-click a channel name to leave it from the menu, when the channel allows leaving.

#### Improved

- Chat filters preserve friends and group members, can include whispers from strangers, and recognize disguised repeats and blocked phrases.
- Instant Messages can forget old conversations after a number of days you choose.
- An optional setting shows the equipment slot and armor or weapon type inside gear links.

#### Fixed

- The Alerts tab keeps the same window and saved history when you switch languages.
- The "1/3" part counter and the length counter sit just above the chat input, so they no longer cover the emoji button or the last letters you typed.
- A chat bubble the game draws a moment late gets the EldoUI style right away instead of keeping the parchment until the next line.
- Lines in the Alerts tab have one timestamp, the clickable one, when EldoUI timestamps are on.
- The Alerts tab and its source labels follow EldoUI's language, so a Danish tab is named Advarsler.
- Item icons on chat links keep coming during a long session, instead of stopping after the first hundred items the game had to load.
- Save whispers off now keeps every whisper out of the saved history, also its copy in the right panel and whispers restored from an earlier session, and deletes the whispers saved so far.
- The Alerts tab keeps its lines between sessions like every other tab.
- A line the chat hides (blocked phrases, channel mutes, repeated lines, a muted guild) no longer plays a channel, whisper or keyword sound or flashes the taskbar, and a channel no chat tab shows stays quiet.
- Setting timestamps or class-colored names back to Keep game setting, or turning EldoUI timestamps off, brings back the game's own setting.
- The whisper sound of Instant Messages follows No alert sounds in combat and plays at most once every 2 seconds.
- The Invite and Add friend buttons in a whisper window leave confirmation to the game, so a refused request does not show a success notice.
- The rest of a long whisper to a player with a surname goes to that player, not to the first word of the name.

### Tooltips

#### New

- Trainers, weapon masters, vendors and flight masters say what they have for you: the spells your class trainer can teach you now and their cost (or the level where the next one opens), the weapon skills you lack, the recipes you can learn, and a flight path you have not learned.
- An item a quest in your log asks for now shows that quest with how many you have and how many it needs, and turns green once you have them all. The Loot Guide's "Needed for" row no longer repeats a quest named there.
- Herb and ore tooltips show how much of the gathered item you carry and how much your characters have together.
- Opposing players' tooltips show how many times the game identified them as the player who killed your character. The count carries over between logins.
- Player tooltips mark your friends, members of your own guild and players you ignore, out of combat.

#### Improved

- Tooltips can show compact item stat lines, including the items compared beside them.
- Auction prices show the usual price from your saved searches and say when a vendor pays more. Hold Shift to see the last seven days.
- Auction prices in the shared tooltip row show the total value of a stack alongside the price per item.
- One Show IDs choice covers item, spell, aura, NPC, quest, currency and object IDs, and friendly NPCs show their ID too. Your earlier Item ID and Spell ID choices carry over; when they differed, the stricter one is kept. With Shift, stackable items show their stack size.
- Options that need the Skin or Move switch for Blizzard's tooltips are grayed while it is off and say which switch to turn on, and Scale now sits with the other look settings.

#### Fixed

- The safe-to-sell line on gray items stays out of the way when the game withholds an item's quality or sell price.
- An item whose Value row holds an auction price says "Value" instead of the game's "Sell Price", and every price in a tooltip uses the same money style; the auction window's "Prices as" setting now applies to the window only.
- A guild name with the word "Level" in it keeps its own color, and the player's real level line gets the level color.
- With Hide in combat on, a tooltip for an item link you clicked stays open, and so does the comparison beside a tooltip you choose to show.
- The Hold to show in combat key brings a hidden tooltip back at once, even while you keep pointing at the same thing.

### Bags and loot

#### New

- Raid Loot can record who attends each boss and raid night, keep a bench list, and copy attendance as text or CSV.
- The selected profession recipe shows estimated skill-up steps, crafting costs, sale values, and available crafts, with a button to list missing reagents.
- Bag and bank tooltips show their value, and nearly full bags mark a low-value stack that the loot window names when you run out of room.
- Mark junk in your bags and bank, then sell up to twelve stacks with one vendor button click.
- Find auction deals in your searches and full scans, set watch prices, and see a warning before listing an item far below its usual price.
- Bound loot that you can still trade shows the minutes remaining in its bag slot.
- Search bags and saved items by tooltip text, required level, recipes and collectibles you know, or gear upgrades.
- An optional solo-loot setting confirms Bind on Pickup items while you loot alone.
- Choose whether new loot goes into your first or last bag, or keep the game setting.
- Choose to close open bags when combat starts, while keeping bags you open during combat available.
- Merchant can limit automatic junk selling to one batch of up to 12 stacks per visit.

#### Improved

- Bag and bank footers show free slots, warn when space runs low, and show each bag's capacity on hover.
- Bag cooldowns refresh together during bursts, and Shaman totem coverage ignores unrelated units.
- The character window's item level setting also shows item levels in the ring, trinket, and Alt-hover equipment menus.
- Junk coins and dimmed icons in your bags follow Merchant's sell and keep rules, including protected items.
- The bag and bank windows use the same title, edge, accent line and text styles as every other EldoUI window, and stay sharp at any window scale.
- Junk coins, lock marks and set marks grow with the slot size.
- The sort button dims in combat and its tooltip says why, and settings that only work in the Categories view say so when another view is picked.

#### Fixed

- Skill-up notices recognize both of the game's message formats.
- Bag space totals and Info Bar warnings count general slots. Quivers and other special bags keep their own counts.
- Loot Guide includes one-handed axes when showing gear rogues can use.
- The auction window's Ledger style writes prices as letters as it promises, and Standard follows your general money style.
- The upgrade arrow no longer covers the item level, and gear you can't use gets one red mark in the bags, set by the bag window's own switch.
- Loot rolls appear when their item details arrive, including rolls with a missing icon, and canceled rolls stay closed.
- The crafting guide shows the updated cloth-bag capacities and material counts, and the Holy Power recipe's current name.
- The Loot Guide shows racial vendor mounts with the current bind-on-pickup rule.
- Learning a spell updates the usable marks in the bags and the green tint on known items at once.
- Glow on new items shows on every item again, also gray and white ones and with quality borders off.
- Fishing catches and made items whose loot line has no item link show in the loot feed with their icon and color, and Farming counts them.
- All characters search results stay on screen: a long list scrolls, the panel opens on the side of the bags with room, and Shift-click on a row links the item.
- The guild bank window follows the bag window's slot size, spacing, window size and Money style, shows No matches, and clears its search on close when that option is on.
- Every open group loot roll shows at once, with no limit of four. A roll that starts in a burst or right after a boss gets its own bar even if another roll's item details are still missing.
- The gear comparison only uses talents your class has on WoW: Forever, and counts Shredding Attacks for druids.

### Journal

#### Improved

- Boss rows show a check when you defeated that boss in your current lockout or run.
- WoW: Forever dungeon bosses learn their drops from the group's loot history and from the boss's loot window too, so group and solo kills fill in their pages. Each item counts once per kill.

#### Fixed

- A new kill no longer counts older loot rolls again when you defeat the same dungeon boss.
- Pasting a journal backup accepts the new compact codes. A code with only recent changes is merged into your journal.
- Importing an installed journal again keeps new moments recorded in the same second as the last imported moment.
- A level or new-place card shown on its own takes in its brief without sliding in a second time.
- "Clear this character's journal" now gives an empty journal. An older copy of the journal no longer comes back in its place, and the same goes for undoing an import.
- When a character takes its journal back from older copies, their notes, goals and moments come along too, not only places and dungeons.
- Two characters that once shared a name each keep their own journal backups. A backup of another character's journal can't be restored into yours, and a renamed character keeps its journal and backups.
- On game clients in other languages, each WoW: Forever dungeon shows once in the Journal and learns its bosses when you defeat them.

### Leveling and quests

#### New

- My Adventure's level cap milestone shows the XP left to the cap and about how long it takes at your pace, and milestone times weigh the XP each level needs. Rested XP and finished quests count as a head start.
- The XP bar tooltip shows the XP and time left to the level cap (option "XP to the level cap", on by default).
- Two key bindings cycle forward and backward through your tracked quests. The quest item button follows the selected quest when set to Super-tracked first.
- Copy the talents you have in either talent group as a loadout string from Talent Planner.
- Level difficulty colors have their own row on the Colors page, and the color-blind safe palette gives them a gray to vermilion ramp. With shape marks on, tooltips and the Training window add the level gap, such as +3.
- The Training window lists Apprentice Riding at 40 and Journeyman Riding at 60 with their cost, and the level-up list names the rank when it opens. Once you open a riding trainer, the cost it asks replaces the estimate.
- The XP bar tooltip lists each running XP bonus, such as XP food or an event, with its bonus and time left. An optional line on the bar shows while one runs, and an optional reminder says when no XP bonus is running while you level.
- Choose group quests and dungeon routes per character, with optional deathskips that stay off in Hardcore.

#### Improved

- Training skips unnecessary list updates when you change forms or enter a new area, and still updates when you learn a spell.
- Hold the game's comparison key (Shift by default) over a new rank in Training to see the rank you know beside it.
- Party Quests updates after quest progress and shows current cards as soon as you join a group.
- Community guides include the latest route corrections and new class and reputation guides.
- The quest tracker's Questie tab shows its settings only while Questie is loaded, and says so when it is not.
- The guide follows conditional route jumps and background objectives, with route choices preserved through Undo and reloads.
- Undo in the guide also takes back goals the game ticked for you, such as an arrival or a landing.
- The quest tracker's new-quest color and the color-blind difficulty word are drawn over the tracker's titles and leave the game's own titles alone, and a long title is shortened once instead of on every tracker update.

#### Fixed

- The quest tracker keeps your character's folded or open choice when you turn the Quest Tracker module off or on. EldoUI's fold button stays at the tracker's corner while it is folded.
- Quest tracker titles with difficulty words fit again when you change the font or text size.
- Once an "along the way" stretch of the guide ends, only its goals with work still open stay listed; finished lines and the accept line drop off.
- Completed money and arrival goals stay complete after spending or moving away, and Undo restores their earlier progress.
- The guide ticks "Get the flight path" only at the flight master the step names, and one flight ticks one "Fly to" goal, where it landed.
- On a turn-in whose open objectives have no known place, the guide's arrow keeps pointing at where you hand the quest in.
- A guide step you went back to stays after a reload, a search loop keeps its place, and a flight that was under way still counts when it lands.
- XP and reputation bars set to the full screen width follow a new resolution or UI scale right away.
- The XP bar tooltip shows rested and finished-quest XP in the colors you picked for the bar, and it opens below a bar at the top of the screen and beside an upright bar instead of off the screen.
- Folding the quest tracker with the per-character button or /eui tracker no longer leaves the game's tracker and Edit Mode reporting that they cannot read auras in combat. The folded tracker is set aside, and the button stays where it was.

### Map and minimap

#### New

- Open a see-through minimap in the center, keep your pins, and click through to the world.
- The flat tracking button shows the icon of the tracking you have on, such as Find Herbs or Find Minerals, names it in its tooltip, and dims while nothing is tracked.

#### Improved

- Show unexplored areas also works on the battlefield map when you let EldoUI change it.
- Map pins share their movement updates and stay still while you stand still or hide the minimap.
- The waypoint arrow keeps steady text while you stand still and smooths its arrival estimate while you move.
- Minimap pings briefly show the sender's name in their class color.
- The section for the map notes addon shows only when that addon is installed.
- The layer chip sits on the same readable plate as the zone, coordinates and clock, and the clock and the chip light up under the mouse.
- EldoUI's map pins draw in one fixed order on the world map and the minimap: gathering nodes lowest, then rares, services and entrances, quest givers, your notes and waypoints on top, all under the game's quest objectives and group members.

#### Fixed

- Closing the world map with Escape no longer blocks the game's quest pins or fills the chat with "Interface action failed" lines. EldoUI's waypoint, note, gathering, transport and unexplored-area layers now follow the map without joining the game's own pin list.
- The minimap steps back when another addon has its enhanced minimap enabled, keeping one owner for its position, shape and buttons.
- The minimap button drawer finds buttons from addons loaded later and collects them after combat.
- Zone tooltips list WoW: Forever's new dungeons with their level ranges, including entrances in Ironforge and Undercity.
- Repeated layer-hop requests from one player wait before another offer, and a burst of requests keeps the pending list bounded.
- Layer hop waits for the game's invitation popup and tries another helper when an invitation is refused.
- The minimap border and the XP bar ticks stay one sharp pixel after a UI scale or resolution change, and the high contrast art style gives the minimap its 2 pixel border.
- With the zone name on mouseover, it stays while the cursor is on the clock, the layer chip or a corner button, and above the map it fits the map's width.
- With the Maps module off, the world map no longer draws or saves unexplored areas.
- Note, gathering and waypoint pins on the minimap come back as soon as the indoor minimap or a hidden pin group gives way, without having to move.
- Clicking Add note several times in combat opens the note editor once after the fight, and the minimap settles once after combat instead of once per change.
- With Help others hop on, a hop request another player answers with someone else's help is forgotten after a minute, so a long session in a busy city no longer piles them up.

### Windows and skins

#### New

- The Guild window opens a local history and a filterable roster with last-online times, with optional main links in guild chat.
- Choose to show the remaining time on weapon oils, stones and poisons in the character window.

#### Improved

- The Alts window's Professions grid marks a skill at its cap only while a next rank exists, so 300/300 no longer reads as a warning.
- The class bar, totem, consumable bar, mage travel, pet feeding and fishing buttons share one hover and pressed look, so buttons side by side match.
- While the windows are locked, the drag, scale and reset keys on the Move windows page are grayed and say why.

#### Fixed

- The character window no longer marks librams, idols, totems or thrown weapons as missing an enchant, since they take none.
- Window skins keep the original artwork when the game protects it and restore it correctly when you turn a skin off.
- Quest and gossip windows, the group finder and other Blizzard windows no longer raise an error in instances when the game hides a frame's mouse state or icon from addons.

### Notifications

#### New

- The Hardcore death log has filtered zone, level and cause statistics, with optional notices about recorded deaths near your level.
- Fanfare can celebrate a completed quest objective or a quest that is ready to turn in, with effects you choose.
- When a profession reaches the top of its rank, such as First Aid at 75/75, one chat line names the rank to train so no skill points go to waste. An optional early line comes five points before.

#### Improved

- Danger Alerts can pulse your gamepad, and their alarm sounds stop after three seconds.
- The text size sliders for zone names, error lines and the talking head say what they size and show "Game size" at 0.
- The game's box that counts down to moving you to another layer now appears with the Battle.net toasts, above an open toast, instead of where the default chat used to be.

#### Fixed

- Rare alerts can place waypoints on the parent map when a marker has no position on the current map.
- At the level cap, the level-up sample in the alerts test shows your level instead of one past the cap.
- The title, text and sub line of an alert toast never overlap: the toast grows to fit its text at any icon and text size, the Minimal style included.
- Hovering an alert toast whose name is cut off shows the whole name.
- The reminder sound plays when a reminder first appears, not again after every fight, death, flight path or reload.
- A buff reminder set back to Automatic no longer keeps casting a lower rank you picked earlier.
- Shaman shield and weapon imbue alerts no longer pop while you are dead, on a flight path, or where reminders are set not to show.
- Leveling up inside a dungeon shows the level-up card with your new spells again, and a long spell list fits the card and stays up longer.
- Danger alarms for auras go quiet with Mute EldoUI sounds, and a debuff that lands again every tick sounds at most once every two seconds.
- The dungeon ready sound and taskbar flash no longer depend on the timer bar, a battleground pop sounds once instead of at every update, and the switch is now called Play a pop-up sound.
- Skip cutscenes you've seen now skips only the same cutscene. Another one in the same town, at another spot or right after a new quest step, plays.

### Other addons

#### Fixed

- Choosing EldoUI for another addon's jobs turns that addon off only when a part EldoUI would replace is switched on in it.
- The bags addon's bag and bank windows follow your layout when you change its skin or switch views.
- Turning another addon off or back on for this character now uses the same character the game's addon list does, so it no longer misses characters that share a first name.

### Options

#### New

- Use Tab and the arrow keys to move through options and setup, change settings, and pick from lists with the keyboard.
- On screens under 1440 pixels tall, the UI scale and Accessibility pages name the smallest text size and offer one button that turns on Large text at the size that brings it to 9 pixels. Undo puts back what you had.

#### Improved

- Color-blind safe colors now follow the game's color-blind mode by default, so turning it on in the game's settings is enough. The Default, High contrast and Large text presets keep following it.
- The /eui help window has a filter box, groups the key and spell commands under Keys and spells and the test commands under Troubleshooting, and shows every command the same way, also in Danish.
- The options window has one name everywhere, and the Keybinds page now sits under Layout and style.
- Reset to defaults on a module page now keeps your window places and your own lists, such as restock items, totem loadouts, reminder spells and your own Fanfare triggers; the built-in Fanfare triggers go back to how they ship.
- A module reset shows up in Recent changes as one step you can undo, and a setting it changes that needs a reload is counted on the Reload UI button.
- Search features waits until you stop typing and keeps the sidebar steady while the same pages match, so typing no longer stutters.
- Option help texts say what a setting does in plain words, without notes about game rules, and a few rows that could never be used are gone.
- Texts across the options and chat messages say "during boss fights" and "version of the game" in place of technical terms.
- Danish tooltips name a setting's default once, and the stripes in search results and Recent changes follow the chosen art style.
- Option names speak to you the same way everywhere ("Alert on your name", "Only your faction"), and the helpers that act for you no longer end every line with where to change them.
- Settings that do nothing until another switch is on are grayed out with the reason, on the Counters, Alerts, Chat input, Mail and Farming pages.
- The same setting has the same name on every page, and help texts no longer show the game's internal setting names.
- The line under the sidebar shows how much time EldoUI takes per frame, read from the game's addon profiler, without turning on script profiling.
- Size, spacing and offset sliders show their unit (px, %), help texts say what a row changes instead of repeating its name, and the Effects styles explain each choice in the dropdown.

#### Fixed

- Undoing a module reset updates which settings still need a reload.
- Undoing a Fanfare reset brings back your previous built-in trigger settings and keeps later trigger edits.
- Mark height on the class resource bar shows a percentage of the bar height.
- Settings that keep their value outside the page, such as the keyboard layout on the Keybinds page, show the saved value and can be undone from Recent changes.

### Performance

#### Improved

- Moving glows use less processing on high-refresh screens while keeping their speed, color and reduced-motion behavior.
- Changing gear with My Adventure open works out the where-next list once instead of twice.
- The gathering pins rest while the world map is closed, and the threat display and combo points on nameplates only listen to the units they show.
- The enemy list, chat bubbles, reputation bar, Edit Mode dimming and Streamer mode skip work that changes nothing on screen.
- The weapon enchant timer updates once a second until its last minute, and not at all when the game's own enchant icons draw the time. The crosshair's range tint pauses while the crosshair is hidden.
- The ready check report follows group auras only while it is open, and guild crafters, chat and Appearances do less work on busy events.
- Nameplates coming into view in busy places reuse their aura icons without checking every aura setting again, and health-colored texts no longer make new data on every health change.
- Zooming the world map keeps the travel, map note and gathering pins in place without building them again, so zooming a continent no longer stutters.

#### Fixed

- Cooldown rows, tracking bars, aura groups, the class bar and the shaman cooldowns reuse their aura frames when they rebuild, so memory no longer grows with each level-up, gear swap or setting change.

### Saved settings

#### Improved

- Player Notes keeps the 300 newest players you only grouped with, so the saved file no longer grows with every group. Players with a note or a mark are always kept.

#### Fixed

- Forget on a character now also removes its run history (after keeping one backup of it), its setup backup, bar snapshots, reminded quests, gather counts, quest tracker state and its bank marks and groups in every profile.
- Journals kept for another character no longer pile up in your saved file: each is stored packed, only the newest ten stay, and the Saved data page can remove one or give an older copy of your own journal back to this character.

### Localization

#### Improved

- The Danish setup, Other addons and action bar texts read as natural Danish, with one word for each idea, and Danish chat lines after selling, buying or saving read the same way throughout.
- With EldoUI in Danish, short numbers and slider values use a decimal comma, such as 1,2k and 0,40.

#### Fixed

- The fishing and farming bars, the ping feed, the waypoint arrow and coordinates and the camp panel show their names in Danish in move mode.
- Dialog buttons and other words the game also uses (Yes, Cancel, OK, Bank, Dead) now follow EldoUI's language, so a Danish dialog has Danish buttons.
- The bag search help, the guide window's check-off tips and the Journal river's marker names show in Danish.

### General

#### New

- Dungeon entry notices in Scholomance and Stratholme link your Argent Dawn trinket when you carry it, have none equipped and are below Exalted.
- Flight Games adds Gnome Dash, with ten courses, coins, checkpoints, and a gnome who grows into a dwarf.
- Open or close Flight Games with /eui fg.

#### Improved

- Disable screen effects also suppresses drunken haze, with a separate choice to keep the game's glow setting.
- Error details show saved local variables below the stack when they are available.
- Snake has a WoW snake and a connected body that grows with every meal.
- Flight Games describes its game types, pace and flight countdown more clearly, with improved Danish game names.
- Fill in DELETE automatically is off until you turn it on, picking a look no longer turns it on, and it is listed with the other helpers that act for you.
- Flight Games is on for everyone: the Games box shows on your next flight path. If you switched it off, it stays off, and the Modules page turns it on or off at any time.

#### Fixed

- The AFK screen waits while an NPC interaction, cinematic, movie, or barber shop is open.
- Your name updates immediately when you change My Secondary Name in the game's settings.
- Player names in loot windows, raid loot lists, reminders and combat notices use a font that can show more alphabets.
- In the error log, an entry from an earlier day shows its date instead of only a time, and the copied details use EldoUI's date format.
- The error log keeps older dates readable when you change language or text size.
- Quickdraw spell entries use the highest rank you know and update when you learn a new rank.
- Board games use your faction's names, banners and colors.
- The character in Candle Mine faces the direction it runs.
- Fishing's Louder splash never turns your master or effects volume down, and Quieter music never turns up music you keep silent.
- In the error log, an error that repeats every frame no longer crowds out new errors, its count is exact, and the open log window stays readable and selectable while it repeats.
- Bringing an older profile up to date no longer stops with an error when its durability reminder was left at the default.

### Classes

#### New

- **Druid:** Druids can give Prowl its own action-bar page while keeping their normal cat-form page.
- **Hunter:** Hunters can mark the food their current pet can eat in their bags.

#### Improved

- **Mage:** How to play lists Teleport: Dalaran in the travel menu with the other teleports.

#### Fixed

- **Paladin:** Gear comparisons use ranged hit for Judgement.
- **Priest:** The Class Bar offers Shadow Word: Death and your race's priest cooldowns, with a separate switch for each spell.
- **Rogue:** The class bar shows the off-hand poison icon again while you wield an off-hand weapon.
- **Shaman:** Gear comparisons use Stormstrike's eight-second cooldown.

## [0.7.2001] - 2026-11-11

### Highlights

- Play 47 Flight Games with your mouse or keyboard and resume an unfinished round on your next flight.
- Use the new buttons in a whisper window to invite, look up, add, or ignore the contact, or open your saved conversation.
- Automatic spell rank upgrades now cover every action bar you use and keep lower ranks you place by hand.
- Nameplates show spell, interrupt, and quest text in more alphabets.

### Nameplates

#### Fixed

- The spell being cast, the "Interrupted by" line and the quest line show letters of every alphabet instead of empty boxes, as the names on the plates already did.

### Action bars

#### Improved

- "Upgrade spell ranks automatically" now covers every bar you use: bar 1 with its stance and form pages, every other bar you have turned on, and the gamepad bars. A bar you turn on later gets its new ranks right away. Which bars can narrow it to bars 1 to 3 again.
- A lower rank you drag onto a button yourself stays there; the automatic upgrade leaves that button at its rank.

#### Fixed

- The offer to upgrade spell ranks asks once at login again, not after every loading screen.

### Chat

#### New

- A whisper window has buttons for the contact in its title bar: invite, add friend, who is this, ignore (after you confirm) and your saved conversation with them. Contact buttons on the Instant Messages page turns them off.

### Notifications

#### Fixed

- The ready check window shows the name of the player who started it in every alphabet.

### General

#### New

- Flight Games, off by default: while you fly a flight path a small Games box shows the time left and your last six games, and a click opens 47 games in four groups to play with the keys or the mouse. A game you leave waits for your next flight and comes back paused.
- Flight Games arcade: Snake, Murloc Crossing, Candle Mine, Air Hockey, Rune Stack, Gryphon Raid, Whack-a-Gnoll, Fishing Reflex, Don't Stand in the Fire, Defend the Flight Master (towers beside the road over fifteen waves), Gryphon Glide and Brick Breaker.
- More Flight Games arcade: Kodo Run (jump and duck across the Barrens), Elemental Storm, Loot Catch and Mana Bubbles.
- More Flight Games puzzles: Ley Lines (join the runes and fill the grid), Caravan Jam (free the kodo cart, with the fewest moves shown), Peg Runes on the cross and the triangle, and Word Hunt in English and Danish.
- Flight Games puzzles: Crest Match, Coin Merge, Mines, Rune Memory, Light the Braziers, Sliding Map (with the zone maps), Rune Sudoku, Picture Logic, Pairs, Icon Mahjong and Dwarven Crates, with boards that always have an answer.
- Flight Games cards, dice and board: Solitaire, Dice Duel and Five Dice (the Scandinavian score card), plus Chess on four levels and Four in a Row, Reversi, Checkers, Sea Battle, Five Stones, Stone Pits, Mill and Fence the Pens on three, all against the Horde.
- WoW Trivia in Flight Games asks from more than 1,300 questions about the original game, each with four answers: zones, dungeons, bosses, classes, races, professions and lore. Play 10 or 25 questions, sudden death, or a daily round that is the same for everyone, once a day.
- Flight Games words and quiz also has Daily Word in English and Danish (the same word for everyone on a date, plus free play), Which Spell? (class spell icons) and Where Is It? (find zones and cities on the continent maps).
- Flight Games lay each game on its own table (felt, wood, stone or a night sky) and show the round's time and your games, wins and best streak over the board.
- The Flight Games box opens one of your last games with a click, and "Don't show on flights" turns it off for good.
- Flight Games give Solitaire, Chess, Dwarven Crates, Caravan Jam, Peg Runes and Icon Mahjong buttons for undo, hints and starting over, and Solitaire has larger cards with their own back.
- Flight Games keep your best score in each game and level for the whole account, pause and close when combat starts or you land, and use the game's own icons, maps and creature models with bursts and sparks; open them any time with /eui games.

## [0.7.2000] - 2026-11-10

### Highlights

- The dungeon map shows the game's minimap large in Live, and WoW: Forever's own dungeons open it with their boss list.
- All nine WoW: Forever dungeons have their own Journal pages, and quests say where they sit in their chain.
- A class bar for every class but the shaman keeps your buffs, auras and key cooldowns in view.
- Spell cues flash the buttons of a spell the game lights up, with an optional sound.
- A layer chip on the minimap shows your layer and hops you to another with a click.
- New class reminders for warlocks, rogues, priests, warriors and druids, and a Pet abilities tab for hunters.
- Player nameplates wear their class color, so players stand out from friendly NPCs.
- Modern Center, Portrait Staggered, Nameplate Focus and Twin Orbs have new versions in the setup.

### Setup and profiles

#### Fixed

- A new character that shares its first name with one of your older characters now starts with its own setup and the class default profile, instead of taking the older character's profile and options. Settings you forget for a character no longer come back at its next login.

### Layouts and move mode

#### Improved

- Window moving has its own Move windows page with a check box per window, Lock windows and a key to drag (Ctrl, Shift, Alt or two keys), so a slipped click on a quest's Accept button never moves the window. Move mode needs no key.
- Modern Center, Portrait Staggered and Nameplate Focus have new versions in the setup: the zone toast gets a clear spot under the ready check and Party Quests opens clear of the quest tracker. Profiles on the earlier versions keep their positions.
- Twin Orbs has a new version in the setup with the bag bar a little lower, clear of the statue beside the power orb. Profiles on the earlier version keep their positions.

#### Fixed

- In EldoUI Center, Compact HUD, Widescreen Edges, Open Center, Close Combat and Twin Orbs the Enemy Spotter list grows upward from just above the raid frames, so a long list no longer covers them.
- On 16:10 screens, Blizzard Bottom Block puts the micro menu and the bags in a row in the bottom-right corner, so they no longer sit on action bar 4 or the stance bar. With large action bar buttons the Battle.net toasts move above the chat there.
- In Vanilla Original the loot roll bars no longer reach under the talking head, and in the new Modern Center the talking head stays clear of the loot rolls and the waypoint arrow, also with a large minimap.
- In Twin Orbs the shopping list sits below the boss mod's info box, as in the other layouts, instead of reaching under it.
- The Feed Pet button keeps clear of the pet, player and focus frames in every layout: with a unit frame style that makes them larger (or larger action bar buttons in Open Center), it moves to a free spot next to them.
- In Modern Center the right chat panel sits a little lower, clear of the target of target and the quest timer.
- On 16:10 screens the boss mod's info box no longer covers the ping feed in Blizzard Bottom Block and Portrait Staggered, and in Portrait Staggered the right chat panel keeps clear of the target of target.
- On 16:10 screens Portrait Staggered's extra ability button keeps clear of action bar 4 and the bag bar, and its boss mod info box clear of the swing timers.
- On 16:10 screens Twin Orbs' boss mod info box keeps clear of the encounter bar, and Modern Center's boss frames and popup dialogs of the raid warnings and the talking head.
- In Vanilla Original, unit frame styles with a wider target frame put the popup dialogs below the talking head instead of under it.

### Unit frames

#### New

- The execute shade can take its range from your own spell: with "Use my execute spell" on, it follows Execute or Hammer of Wrath once you know it, on nameplates, unit and group frames alike.

#### Fixed

- Class resources and the player cast bar set above or below the cooldown manager keep working and keep their place when the cooldown rows cannot be measured.
- In test mode the target of target frame shows a short label when its full title does not fit.
- After a layout or setup is applied, a frame placed above a unit frame with its name on top, such as the pet above the player, keeps its gap above the name.

### Group frames

#### Fixed

- The Ready Check Report counts Nightfin Soup and the stat foods, such as Grilled Squid and Runn Tum Tuber Surprise, as food. Nightfin Soup no longer reads as Mageblood, and a Shadow Protection Potion no longer reads as the priest buff.
- Raid Tools' Ready and Roles dim when the game would ignore you, and a click says that only the leader (or an assist in a raid) can start them.
- The Ready Check Report counts WoW: Forever's Natural flasks and its new elixirs, such as Greater Cleric's Elixir and Greater Mageblood Elixir, instead of reporting a missing flask or elixir.
- With click casting's hover keys on, a party or raid frame that disappears under your mouse (a player leaves, the frames hide) lets go of those keys, so your own key bindings work again instead of casting on that player.
- A click anywhere on a party or raid member's frame targets them, also on the name, the bars, the aura icons and the portrait.
- With click casting on, nameplates that come into view no longer fill the error log with a Lua error each time.
- With the light skin on Blizzard's party and raid frames, a frame whose name the game keeps hidden no longer raises a Lua error; it is left unskinned.

### Nameplates

#### New

- Players stand out in a crowd: their plates wear a border in their class color, and friendly players' bars take their class color too, so they no longer look like friendly NPCs. Pets and minions get a slightly smaller plate. Both are in the Colors and General tabs.

#### Improved

- Quest mobs are light blue and elite mobs aqua, so a hostile quest mob no longer wears a green close to friendly NPCs.

#### Fixed

- Tanks in Defensive Stance, Bear Form or with Righteous Fury get tank threat colors without a group role, and plates and the target frame warn while someone catches up on threat.
- EldoUI plates show the game's soft-target icon again, above the name of the unit you'll interact with, when the game's icon setting for it is on. A new Target option, "Highlight your soft target" (off by default), gives that enemy the mouse-over look.
- In a group, quest progress on a plate shows your own objective, never a party member's.
- A fishing bobber, herb or ore node that gets a plate for its interact icon keeps the game's icon instead of an empty health bar.

### Action bars

#### New

- Spell cues, off until you turn them on: when the game lights up a spell, its buttons flash once, with an optional sound. Your buffs glow on the spells they change, such as Maelstrom Weapon with its stacks on Lightning Bolt, and your own effects on their button while they last.

#### Fixed

- Cast on now shows when your spells cast and gives you the chat command to switch, since the game does not let an addon change that setting.
- Hidden action bars no longer wait on top of an orb's statue when you drag the power orb toward the lower-right corner.
- A bar set to show on mouse-over stays visible while your mouse is on a flyout you opened from one of its buttons, in combat too, and fades as usual once the flyout closes.

### Talents and spells

#### Fixed

- The level-up card and the Journal's class quest list show the class quest for your own race, with the map pin on the start nearest you, and now include WoW: Forever's own class quests, such as Cat Form, Summon Incubus and the quests for the new race and class pairs.
- The Trainer pin on the level-up card finds WoW: Forever's own class trainers, such as the Ironforge shaman trainer, once you have opened them, and points mages to a portal trainer for their portal ranks. Trainers in Exodar and Silvermoon are gone from the weapon trainer list.
- The trainer list and the level-up card no longer offer spells the game removed: Frost Blast, Binding Heal, Lava Burst and the last Primal Bite rank. Mutilate's ranks follow the talent, and Primal Bite's ranks show at 50 and 60.

### Auras and cooldowns

#### New

- New ready-made aura groups: Sunder Armor, Rend and Demoralizing Shout for warriors, your seal for paladins, and Flame Shock for shamans.

#### Fixed

- The private aura slots next to your debuffs come back on their own after a layout that could not be measured, without a reload.

### Combat

#### New

- A class bar for every class but the shaman, off until you turn it on: the buffs, auras, armors, aspects or poisons you keep up (live in combat, faded while missing), your key cooldowns and the reagents or ammo you carry. Each icon has its own switch.

#### Improved

- Combat Text has its own move mode. Move areas unlocks only the scroll areas, plays sample lines in each one's own look, marks the edge where new lines start, and lets you resize a box from its corner.
- In that move mode, areas that are off show dimmed so you can place them first, and right-click turns one on or off. Move this area unlocks just the area you are editing, and Reset every area puts them all back on your layout.

#### Fixed

- The Consumable Bar puts conjured food and water first on every game language, not only English.
- Showing Blizzard's damage meter or loss of control alert again gives back your own game setting once, and a later change in the game's options stays.
- The Consumable Bar keeps WoW: Forever's buff foods and Nutritious drinks out of the automatic pick, and battleground and Darkspear Islands rations show on both the Food and Drink buttons.
- The Minimal and Blizzard-like combat text styles no longer move the Incoming text to the bottom of its area, below where your layout puts it. A profile that already used one of them gets its Incoming text back at the top of the area.
- The "Attacked while AFK" alarm also sounds when the game briefly hides whether you are away, using the last state it showed, and aura alarms set up during a fight or a boss encounter (after a reload) start once it ends instead of staying off.
- After a group fight the combat timer you keep on screen switches to the fight's full length as soon as the game shows it, so it matches the Info Bar's combat time instead of stopping at your own.
- A damage meter row that first appears during combat no longer causes a secret-value error; its border shows once combat ends.

### Info Bar

#### New

- Arcane, Fire, Frost, Nature and Shadow resistance can each go on the bar, with what your gear adds and your average reduction against your level and a boss three levels higher.

#### Fixed

- In dungeons and raids, where the game hides /roll results from addons, the roll window and the Rolls block say so instead of staying empty.
- Clicking the Honor bar or the Honor block opens the PvP tab of the character window, and the Honor bar fills with your honor points toward the most you can hold.
- Hovering the Guild block during a boss fight, a key or a PvP match no longer causes an "Interface action failed" error. The guild message of the day is left out of the tooltip until chat opens again.
- Warriors and rogues with a bow, gun or crossbow see their ammo count in the Ammo block and on the quiver too, and ammo that doesn't fit the weapon shows in the warning color. The low ammo warning can be turned on for them as well.
- Clicking a block that opens the character window (Durability, Item level, stats and the like) no longer raises a Lua error in combat; in a fight the block says it waits until combat ends, like the other blocks that do.

### Chat

#### Improved

- A new whisper opens its messenger window straight away when you are out of combat, so it is no longer missed in the dock. A whisper that arrives in a fight waits in the dock and its window opens when the fight ends. "Show in the dock" and the Quiet style keep the old way.

#### Fixed

- For characters with a surname, player notes match the same player's chat lines, chat levels and guild mutes find the sender, and Streamer Mode hides your own name in your chat lines.
- Saved chat and message history no longer show a Battle.net friend's name as stray codes or a wrong name after you log in again; conversations are kept under the friend's BattleTag.

### Tooltips

#### Improved

- Item tooltips show the auction price for everything you have seen at the auction house, also from searches in the game's own Buy tab and its buy screen, with how many days ago it was seen. The Shopping List tab's Full scan button fills in the whole auction house in one go.

#### Fixed

- Holding or releasing Shift over a nameplate, another unit the game keeps hidden, or a tooltip with hidden text colors no longer raises a Lua error in the game's tooltip.

### Bags and loot

#### New

- Humar the Pridelord, Swiftmane and Takk the Leaper in The Barrens list the WoW: Forever set Blessing of Kalimdor first on the World page, with how many pieces you have.
- Catalog > PvP lists what WoW: Forever's rank vendors sell: the Premier armor and weapons, the Emboldened seals, the new tabards and insignia, for your side.
- Item scores can weight Fire, Nature, Frost, Shadow and Arcane resistance, so resistance gear shows its gain on a scale made for a raid that needs it. Scale strings keep these weights.

#### Improved

- The Loot Guide's World events follow the game's calendar in every client language, show when each event next starts, list the fishing contest's coin and prizes, and leave out the events WoW: Forever does not run.
- The Loot Guide knows the short forms for WoW: Forever's dungeons and raids (hot, rol, bd, hs and more), "ruins" opens Ruins of Lordaeron, and a short form two instances share, such as st or dm, lists both.
- On an account without an authenticator, the bag window's footer shows the backpack's 4 locked slots; hover it to see how to unlock them.
- The Account bank option and the guild bank choices (window, bag tooltip count, opening bags with the guild bank, repairing from it) show only when the game has that bank, so no option sits there doing nothing.

#### Fixed

- The bank's buy-a-tab button waits for the end of a fight before it moves, and then follows the bank bar.
- A bank window that closes as the bank sends its last update no longer keeps its bank-only buttons.
- Prices from a neutral auction house (Booty Bay, Gadgetzan, Everlook) are kept apart from your faction's, so a visit there no longer changes your prices at home. Quick Sell shows what you receive after the house's cut, and warns when that is below the vendor price.
- The Loot Guide shows WoW: Forever's own quality, item level, required level, bind, set, slot and weapon speed for over 900 items that changed since Classic, and leaves out six items the game does not have.
- An item whose stats changed on WoW: Forever is rated on its real stats once the game has loaded it, never on its old ones.
- Weapon and defense skill-ups gained in dungeons and raids now show their toast and combat text line too.
- Catalog > PvP has a Darkspear Islands group with the Darkspear Raiders and Theramore Expeditionary Force rewards for your side and the standing each needs, and the wallet counts Darkspear Islands Marks of Honor.
- Free bag slots set back to Game setting gives back your own choice, and a later change in the game's options stays.
- The gear simulator plays Enchant Weapon - Lifestealing: its Shadow damage counts toward the result, so a Lifestealing weapon no longer scores as if it were bare.
- The Loot Guide's map buttons open the world map the way the game does, so quest pins and their Share button keep working afterwards, and while the game holds the map back they ask you to open it with M.
- Catalog > PvP reads your rank from the season track, so rewards you have reached no longer show in red, and the rank each reward needs is the one the game reports.
- The Loot Guide's gear simulator follows WoW: Forever's combat rules: damage over time and channeled spells can crit, expertise lowers the target's dodge, spell hit reaches 100 %, druid forms use the Feral Combat skill, and spells count spell power as the game's own data says.
- Best in Slot plans and upgrade arrows respect the rings and trinkets the game lets you wear only one of at a time, such as the Watchers' signets and the engineering combat trinkets.
- The Loot Guide marks Molten Core, Blackwing Lair, Zul'Gurub, both Ahn'Qiraj raids, Naxxramas and the world bosses as not in WoW: Forever yet, and stops suggesting them or planning Best in Slot with their loot.
- The Loot Guide lists Barrow Deeps and Hyjal Summit as announced raids.
- The Alts window's First Aid column shows each character's skill, and the Info Bar's profession tooltip and the loot feed's skill-up icons no longer miss a profession that follows an empty slot.
- Every empty slot in the bag window has the same dark look again; the game's own brown empty-slot picture no longer shows on some of them.
- The first bag open of a session in combat, or of a bigger bag you just equipped, shows every slot at once instead of an empty window until the fight ends.
- Every group roll gets its bar, also when several items go up at once or an item takes a while to load; the bar shows as soon as the item is there, with the time that is left.
- Faster auto loot and the loot window's Loot all button take one item at a time in quick succession instead of a whole pile at once, never loot the same corpse twice, and stand back while the group uses master loot.
- Right-clicking an item in the EldoUI bank window now takes it out to your bags.

### Journal

#### New

- All nine WoW: Forever dungeons are in the Journal's overview with their level range and zone, each with its own page. A boss is added there the first time you defeat it, with the items you see it drop.

#### Fixed

- A Skyborne character sees its own side's quests and items as meant for it, instead of almost every quest marked as not for you.
- A WoW: Forever class quest whose spell the game has not named yet shows as Class quest in its list, never as an internal code.
- The Loot Guide follows WoW: Forever's own schedule instead of Classic phases: Onyxia's Lair, Barrow Deeps and Hyjal Summit show the day they open, their loot is marked until then, and Best in Slot can plan with or without the December raids.
- Kormok in Scholomance, Jarien and Sothos in Stratholme and Mor Grayhoof in Upper Blackrock Spire now have their boss cards and drop lists, like the other summoned Dungeon Set 2 bosses.
- The Shaper's Terrace names its zone, Un'Goro Crater, and Krol'dok Stronghold names Riverglades in your game language.
- Dungeon, raid and battleground runs show again in My Adventure and in your alts' run lists and counts, for characters with a surname too, and forgetting a character removes its runs.
- Places you have been to are no longer a "First visit" again. Characters that share a first name set each other's journal aside in earlier versions; each character now gets its own journal back, with every place it has visited.
- The Fellowship list opens without an error when someone you know only from your player notes has no known level.

### Leveling and quests

#### New

- WoW: Forever's own quest chains that the game lists, such as Toxic Soil in Westfall, show every step in order in the Journal.
- The quest window, the quest log and the dialog view say where a quest sits in its chain, such as "Part 2 of 5, next: The Defias Brotherhood (level 18)". Hover it for the whole chain, click it to open the quest in your journal.

#### Improved

- Eldostar checks off flight, vendor, class trainer and talk goals by itself when you land, open the merchant, close your class trainer or talk to the right NPC, so a town no longer needs a click per goal.
- An Eldostar goal to complete a quest lists the quest's objectives with their counts under it while the quest is in your log, the finished ones dimmed, and the compact view shows the first one still open.

#### Fixed

- Eldostar's accept and turn-in steps point at the quest giver or ender for every quest the Journal knows, and at the place you met them yourself when you have.
- The XP bar tooltip, the Info Bar's rate blocks and My Adventure now show the same XP per hour and time to level, counted from one session that goes on over a reload and with the Info Bar off. The tooltips say whether the rate reads the last hour or this session.
- Rested XP estimates follow the Legacy talent Well Rested. Each character learns its rested rate and cap from what the game gives it while away, so the overview, Full in and the rested planner stop calling a bar full too early.
- The mount guides list WoW: Forever's new mount colors and say which riding each racial mount needs, so you no longer buy a mount your race cannot ride yet.
- The Onyxia guide step names the Drakefire Amulet as the attunement for both factions, and says each raider needs their own.
- The Agenda shows each holiday once, not once a day and once per character, and reminds you of it only once.
- Before you hand in a quest whose work is not done, Eldostar says its objectives are still open, lists them and points you to the work instead of the quest giver; its goals along the way stay listed until the work is done.
- Eldostar's waypoint goes to the nearest camp or quest giver on the step's zone instead of the largest camp anywhere, and with several kill or collect goals it points at the nearest one without jumping around in a fight.
- The quest addon's tracker no longer causes a blocked-action error when it turns up during combat; it moves onto the Quest Tracker spot when combat ends.
- A guide step no longer waits forever to hand in a quest the guide only picks up when you happen to get it, such as one that starts from a rare drop; the goal stays visible, dimmed, in case you have it.
- The NPC dialog view shows quest levels in their difficulty colors and marks quests new in WoW: Forever, like the game's quest giver window. Reward choices show their sell value when "Sell value on quest rewards" is on, with the most valuable one highlighted, on its own line below the item name.
- Turning in quests automatically never pays for a quest that costs gold, and leaves repeatable quests such as reputation hand-ins to you, so a whole stack is never handed in at once. "Leave repeatable quests to me" turns the second part off.
- The Salt Shaker's three-day cooldown is now saved like the recipe cooldowns, so it shows in the Agenda, the Overview's cooldown column, the cooldown reminders and the Profession Planner.

### Map and minimap

#### New

- Live on the dungeon map shows the game's minimap large, with your arrow, your group and the rooms; on a wide map it sits beside the painted floor.
- WoW: Forever's own dungeons open the dungeon map in Live with their boss list, checked off as you kill them.
- A layer chip on the minimap shows which layer you are on. Click it to hop to another layer through players who offer help, in your guild or in the layer network that the layer addon's players share too. Every invite, accept and leave is your own click.

#### Improved

- Inside a dungeon, the world map now shows the game's painted map of the floor, with the bosses as skulls and a boss list beside it that checks off the ones killed in your lockout.
- Packs, patrols and routes no longer cover the dungeon map. Turn on Packs and route to see them there; the Dungeons window always shows them.
- On a dungeon's painted map, packs, bosses and route marks sit where they stand in the dungeon on every floor, and each floor is named in the floor list.

#### Fixed

- Transport Maps show WoW: Forever's own routes: the Stormwind Harbor ship to Auberdine, the goblin ship from Steamwheedle Port to Powderfuse Port, the Feathermoon ferry and the Zephras Isle skyboats. The Menethil ship now runs its loop through Southshore.
- The world map shows the level range of the zone you look at again, and the map, Zone Info and My Adventure always give the same range.
- The Deeprun Tram pins sit on the tram entrances in Stormwind and Ironforge.
- Layer hop waits for the game's own layer-move countdown and shows it on the layer chip, shows "L ?" until the new layer is read, and says when the game limits how often you can change layer.
- Minimap Rotate set back to Game setting gives back your own choice, and a later change in the game's options stays.
- Opening the world map with unexplored areas shown, or with dungeon entrances drawn, no longer raises a Lua error.
- Flight times count the Frequent Flier talent: each route shows its time at your own flight speed, and a flight with the talent no longer throws off the time kept for that route.
- Zul'Farrak, Zul'Gurub and the Ruins of Ahn'Qiraj have their painted dungeon map, and Uldaman shows all three of its floors.
- The flight timer remembers each route's time again: a route you have flown before shows the time left instead of "learning".
- Your world map coordinates no longer show twice when the game's own coordinate setting is on: each position EldoUI shows hides the game's matching one, and the game's come back when you turn EldoUI's off. The gamepad crosshair position still shows.
- Ctrl+right-click (waypoint) and Alt+right-click (map note) on the world map no longer zoom the map out, so the new pin stays in view.
- Opening the world map or the quest log no longer logs "EldoUI tried to call the protected function" for map pins or the Share button. The Info Bar's map and quest blocks and the flight view's map button let the game open these windows, in combat too.

### Windows and skins

#### Fixed

- Changing the style, skin or palette no longer stops with an error part way, leaving some boxes in the old colors.
- A window you drag by one of its side panels stops following the mouse when you let go, even if that panel closed during the drag.

### Notifications

#### New

- The level-up toast lists the spells and new ranks your class trainer teaches from your new level; a click opens the spells to train. The Journal's chapter card shows them too when it takes the level-up. Turn it off with "New spells on level up" in the alert lane settings.
- Rare Alerts treat a set piece you don't have yet like a missing mount, pet or toy: the card shows it and plays the notable sound.

#### Fixed

- The Battle.net toast goes back to its own spot each time a GM ticket box closes, not only the first time.
- Aura alarms that wait for a boss fight or a match to end no longer switch on as the next one starts, so they are not lost for the session.
- Rare Alerts no longer raise a world boss card when you target or pass a friendly city leader such as Thrall or Bolvar Fordragon.
- Fanfare's big text and icon stay off the screen during a boss encounter, where they covered the boss mod's info box, and a pull clears them. The sound and the screen flash still play.

### Other addons

#### Fixed

- Switching an addon's layout spot off and on again in one fight leaves its frame placed after combat.
- A leveling guide placed near the top of the screen opens downward: its current step card sits under the guide instead of above it. A new setting on the guide's integration tab turns this off.
- The meter reset command says so when your damage meter addon cleared every fight it stored as well, since that addon clears its own history along with the game's meter.
- Damage meter windows snapped into a group stay together: moving or resizing the group moves every window's spot with it, also when you do it in combat, and a reload keeps them where you left them.

### Options

#### Improved

- New Reduce motion switch on the Accessibility page, shared with Animations on the General page. It now also holds glows, the lit dungeon map pin, the bag item flash and combat text shakes still; highlights stay as steady borders.
- A slider follows the mouse without lag while you drag it, and its live preview redraws at most once per frame.
- The Style presets page lists the parts of the UI, and each opens to its styles with a click; the Move windows page folds each group of windows.
- Option texts, tooltips and the setup use the same US English words everywhere: check boxes are checked and unchecked.

#### Fixed

- The camera options leave protected game settings alone instead of trying to change them after combat, which the game refuses.
- The sidebar scrolls to a whole row when it follows the page you open, so a group heading at its top is never cut in half.

### Performance

#### Improved

- Nameplates stay light in crowds: each plate updates only the parts you show, another player's threat change no longer recolors every plate, and Blizzard's own plate underneath stops working in the background. Leaving a kind of plate to Blizzard asks for a reload.
- Unit frames, group frames and their texts no longer update for other players' changes, and a raid forming or a battleground filling refreshes them once, so big raids stay smoother.
- Party and raid frames follow the game's own range updates for the out-of-range fade and skip the mana, portrait and threat updates of parts you have turned off.
- Class resources, the character window, the away screen, Hardcore and spell cues react only to your own character, so they stay quiet while a raid changes around you.
- Loading screens are lighter on the action bars: only a login or reload rebuilds every bar, bars 6 to 8 are made only once you turn them on, and the cooldown viewer skin keeps up with buff icons in combat.
- Bags stay quick: looting, selling or moving an item no longer rates every item again for the upgrade arrows or redraws the whole window, a search only fades the slots, and only the bags that changed are read again.
- Info Bar blocks redraw only when their text changes, without shifting their neighbors; the DPS and HPS blocks read the damage meter only when it has new numbers, and item tooltips draw faster.
- Busy chat stays light: whisper windows are reused, the chat filters do less per line, and a repeated line in a busy channel stays hidden. Boss timers, battleground scores and timer bars that change together redraw once.
- Minimap pins for gathering nodes, map notes and waypoints do no work while you stand still.
- Logging in and reloading is quicker: saved auction prices for other realms are kept packed until needed, the Loot Guide's translations load only on a client in their language, and the saved layout undo history takes a quarter of its old room.
- Sliders follow the mouse without lag, the dialog view no longer reloads the NPC model when the page changes for the same NPC, and an error that repeats nonstop no longer slows the game.

### Saved settings

#### Fixed

- Put back on the Saved data page is refused during combat, like Undo restore and Restore backup, so nothing reloads mid-fight.
- When the game lacks the memory to load EldoUI's saved settings, EldoUI says so in chat and keeps the setup closed instead of starting over like a new install.
- After the update, each character keeps its bar snapshots, reminded quests, gather counts, farming sessions, its groups and bank mark in the Characters window, and stays hidden there if you hid it. Before, these were left behind under the character's old name.
- Two characters with the same first name on one realm no longer share EldoUI data such as their level, gold, bags and dungeon log. Each keeps its own under its full name, and the data saved so far stays with the character it belongs to.
- The gold your other characters see for a character no longer drops to 0 after a logout or a loading screen.

### General

#### Improved

- A burst of blocked actions on a row of numbered frames, such as the twelve buttons of one action bar, is one entry in the error log instead of one per button, which keeps your saved settings smaller.
- An error that comes back after an update shows where it happens now in the error log and in a copied report, with the version and place of its latest session.

#### Fixed

- Fishing's Same key loots the bobber tells you when the game's soft interact is off for mouse and keyboard, and gives you the chat command to turn it on.
- A word that many settings share no longer fills the whole Finder list, so the item, mount or toy with that name still shows.
- A copied error report shows the local variables of the function that raised the error, and a blocked action no longer lists unrelated ones.

### Classes

#### New

- **Druid:** With the tank role, a reminder to shift into Bear Form, or Dire Bear Form once you know it.
- **Hunter:** A Pet abilities tab beside the Training tab lists every pet ability rank with its pet level and training points and what your pet can learn now. For the rest it names the pet trainer or the beasts to tame, with a map pin on the nearest one.
- **Hunter:** The Pet abilities tab shows how often your pet attacks, since a tamed beast keeps its own attack speed.
- **Priest:** Optional reminders for Fear Ward, Shadowguard and Touch of Weakness, shown once you know the spell.
- **Rogue:** Right-click a poison reminder to pick a poison for that weapon; a click then puts the highest rank you carry on it. With none in your bags the icon dims and says which poison is missing.
- **Warlock:** Reminders to make your Healthstone, Soulstone and the Spellstone or Firestone you pick, one click each, with your Soul Shard count. In dungeons and raids a Soulstone reminder names your group's healer and a click puts the stone on them.
- **Warrior:** With the tank role, reminders for Defensive Stance (a click takes it) and for a missing shield.

#### Improved

- **Warrior:** Battle Shout counts as a group buff: the reminder counts party members without it, and the group frames can mark them.

#### Fixed

- **Druid:** The key map's Bear Form movement key holds WoW: Forever's Feral Charge talent instead of the old one.
- **Druid:** The trainer list and the level-up card show Ferocious Bite's new first rank at 24, Lacerate's second rank at 34 and Poised at 32.
- **Druid:** The resurrection entry in Quickdraw uses Revive, so Rebirth keeps its long cooldown for combat.
- **Hunter:** The key map treats Aimed Shot as the trainer spell it is now, not as a talent.
- **Hunter:** The trainer list and the level-up card show Enchanted Flare at 32.
- **Hunter:** The gear simulator follows WoW: Forever's Aimed Shot, Multi-Shot and Barrage, and counts Lone Wolf, Careful Aim, Rapid Killing and Focused Fire.
- **Hunter:** The Trueshot Aura reminder works from the first rank at level 32, and the higher ranks of Aspect of the Beast count for the rank check.
- **Mage:** The trainer list, the level-up card and Mage Travel show Teleport: Dalaran at 50.
- **Paladin:** The trainer list and the level-up card show Hammer of the Righteous at 40.
- **Paladin:** The Blessing Plan, reminders, ready report and trainer list no longer offer Blessing of Light and Blessing of Salvation, which are gone from the game. Holy Shield's ranks show at 40, 50 and 60, including the new fourth rank.
- **Paladin:** A blessing plan from the group changes the other paladins' rows only when it comes from the group's leader or a raid assistant; any other paladin can set only their own row.
- **Paladin:** Seal of Fury and the first rank of Seal of Righteousness count as seals for the seal reminder.
- **Priest:** The key map treats Divine Spirit as the trainer spell it is now, and leaves the healer key Lightwell had free for your own pick, since Lightwell can no longer be learned.
- **Priest:** The key map now places every race's priest spell: Divine Grace, Contingency Plan and Dark Sacrifice share the movement key with Desperate Prayer, and Chastise and Confounding Flash come before Devouring Plague on the Second stop key.
- **Rogue:** The trainer list and the level-up card show Shank at 24 and 44, the higher Death Mark ranks at 48, 56 and 60, and Poised at 18.
- **Rogue:** The Ambush cue for Cutthroat is gone: the game no longer gives that buff.
- **Shaman:** The Lava Burst ready icon and its spell cue are gone with the spell, and the Elemental capstone is called Lightning Mastery.
- **Shaman:** Clicking the weapon imbue reminder casts the highest rank you know instead of the first one.
- **Warlock:** The demon reminder counts the Incubus as your demon and has its own Incubus setting. Texts use the game's names Bane of Agony and Bane of Doom.
- **Warrior:** The key map places Victory Rush on the self heal key, Tactical Mastery among the passives and Heroic Strike's top rank from its manual, and shows Charge in Defensive Stance once you have Vanguard.

## [0.7.1001] - 2026-11-06

### Layouts and move mode

#### Fixed

- The zone toast sits under the ready check, clear of the alerts beside it, also with Notifications off. The ready check moves up a little and the countdowns move above the spell alerts. Modern Center, Portrait Staggered and Nameplate Focus stay as they are.
- On 16:10 screens, bigger action bar buttons, a larger minimap, wider unit, party and raid frames and a wider micro menu no longer push frames on top of their neighbors.
- On 16:10 screens, the boss info box, the raid warning, the loot toasts and, in Close Combat and Nameplate Focus, the ping feed get their own spots where they touched a neighbor.
- On 16:10 screens, Portrait Staggered's extra ability button sits a little lower and Vanilla Original's target of target a little higher, clear of their neighbors, also with bigger bar buttons.
- On 16:10 screens, the Battle.net toasts stay clear of bigger action bar buttons in Close Combat, Compact HUD, Open Center and Modern Center, of wider player frames in Widescreen Edges and of wider party frames in Nameplate Focus.
- On 16:10 screens, the death recap in Twin Orbs stays clear of the boss frames.
- In Vanilla Original, popup dialogs open below the top notices with the Clean, Healer, Perl or Portrait unit frames, so they no longer cover the target or the target of target.
- The Blizzard-like layout no longer offers the large action bar buttons: on 16:10 screens they pushed bar 4 over the game's micro menu row.
- Leaving Twin Orbs no longer leaves your health and power orbs stacked in a corner. The orbs stay with Twin Orbs and your player frame takes the new layout's own style, also when you keep your look. The layout question says so first.

### Gamepad

#### Improved

- The Classic movement key set puts bars 1 to 3 on 1-5 R F G V X Z C, with Shift for bar 2 and Ctrl for bar 3, so T is free and V is used. The Consumable Bar keys move to Ctrl + X, Z and C. Take the set again to get the new keys.

#### Fixed

- Check my keyboard in the key set window highlights the key to press without a Lua error.
- Show the changes on the spell rank prompt opens the key set window without a Lua error.
- Apply and Undo last Apply in the key set window no longer freeze the game or stop half way while the window is open.

### Unit frames

#### Fixed

- Player names in Cyrillic, Korean or Chinese show their letters on the target frame and every other unit frame instead of empty boxes, also on the game's own frames when EldoUI styles them.
- Resource bars and a detached player cast bar set above or below the cooldowns keep their spot and keep updating while the cooldowns can't be measured, and sit on their own mover when there is no cooldown row.
- A detached player cast bar set above or below the cooldowns takes its place on the cooldown stack again, past the resource bar, the item row and the tracking bars.
- With the name above the bars, as in Blizzard-like frames, the target of target and the pet frame sit above the target's and your own name with a clear gap instead of covering it. A frame you dragged stays where you put it.
- The target of target never rises over the game's totem bar when you move that bar.

### Group frames

#### Fixed

- Names and health values on light class colors, such as a priest's white, a mage's light blue or a paladin's pink bar, get a thick dark outline and shadow, so they read on the bar and on its empty part, whatever your font outline setting.
- Pet frames, and any group frames with their auras turned off, no longer set aside aura icons they never show, so they use less memory. Turning their auras on adds the icons as before.

### Nameplates

#### New

- The Game settings tab of the nameplate options has a Plate distance slider. It shows how far plates reach now and gives you the chat command for the distance you pick, ready to copy, since the game lets only you change this setting.

### Action bars

#### Fixed

- A click on a Consumable Bar button uses its item again when the game casts on key press, and its keys work on the press. Pet feeding, fishing, raid tool, travel, bag action and quick menu buttons act on a click the same way.
- Picking up or placing a spell during combat no longer shows "Interface action failed because of an AddOn" when EldoUI's bars replace the game's extra bars.

### Auras and cooldowns

#### Fixed

- The Healthstone reminder shows only when you or a warlock in your group can make one, so a warlock who has not learned Create Healthstone yet is no longer asked for one.
- The boss-mechanic aura slots next to your debuffs follow your settings again after a layout that couldn't finish, without a reload.

### Combat

#### Fixed

- The damage meter skin no longer causes a Lua error at login while the meter still shows rows from a fight.

### Info Bar

#### Fixed

- The Gold readout counts from your first coin. With less than one gold it shows your silver and copper instead of 0, in the Gold only and short formats too.

### Chat

#### Improved

- The chat setup keeps everything in your main chat window, also with the Whispers, Loot and Channels tabs: experience, honor, reputation, currency, tradeskills, pet and target icon lines, channels and whispers show there too. Run the chat setup again to add them.
- A whisper window shows the contact's name in their class color and their race and class under it, also for players outside your friends list and guild. Their level shows once the game has seen it (group, target, mouse-over, nameplates) and stays for the session.

#### Fixed

- Whisper windows, their history and the chat message line show names and messages in Cyrillic, Korean or Chinese with their letters.
- Shift-clicking an item, spell or quest while you type in a whisper window puts its link in the window's message line at the cursor, like the game's chat box.
- Player notes, chat levels, guild mutes and Streamer Mode recognize players who have a surname, and a note saved under the surname moves to the right player.

### Bags and loot

#### Fixed

- The bank's buy-a-tab button no longer changes during combat; it updates as soon as the fight ends.
- The merchant's All items grid opens and refreshes again when a price or stock text has a fractional width.

### Leveling and quests

#### Fixed

- The Party Quests panel moves when you drag its title and keeps the new spot.
- The Party Quests panel opens in the top left, clear of the quest tracker, so the two lists no longer show through each other. Modern Center, Portrait Staggered and Nameplate Focus keep the spot they had.
- In the healer setup of Blizzard-like, Hunter and Sanctum, the Party Quests panel opens a little higher, so it no longer covers action bar 8.
- The quest tracker's +/- button sits on the tracker's own top row, next to its fold arrow, so it no longer covers the word "Total" on the Split Timer under the minimap.

### Map and minimap

#### Fixed

- Continent and world maps show only Transport, instance entrances and your own notes, so they are readable again. Zone and city maps show everything. Map Notes has an Also on continent maps tick for each group; City services stay on zone and city maps.
- Turning the minimap off during combat keeps it off after the fight, instead of EldoUI's minimap coming back.

### Windows and skins

#### Fixed

- The friends, guild, who and group finder lists, the damage meter and the death recap show names in Cyrillic, Korean or Chinese with their letters.
- The side tabs in the character window show their own icons whole and at the same size, inside an even border. The Titles and Equipment Manager tabs no longer show cut-up pieces of other art.

### Notifications

#### Fixed

- The ready check, its countdown and the dungeon-ready timer show at the game's own spot with no Lua error when their EldoUI position can't be read.

### Other addons

#### Fixed

- Turning an addon's layout spot off and on again during combat keeps your last choice after the fight, instead of sending the addon back to its own spot.

### Options

#### Fixed

- The frame preview on the Unit frames page always fits inside its strip, shrunk with its shape kept when the frame is large, so it no longer covers the settings below it. A power bar or orb on its own position is no longer drawn under the frame in the preview.

### Saved settings

#### Fixed

- Put back on the Saved data page waits until you are out of combat, like Restore backup and Undo restore.

### Localization

#### Fixed

- The Text tags tab on the Lists and tags page shows in Danish too.

### Classes

#### Improved

- **Shaman:** Right-click the shield or a weapon imbue icon on the Shaman Cooldowns bar to pick which one it casts, such as Rockbiter, Flametongue or Windfury. The menu lists the ones you know and works out of combat.

#### Fixed

- **Shaman:** Picking an Earth or Fire totem on the Shaman Totems bar sets it in Call of the Elements again. Before, the game refused it with "Only Fire Totem spells can go in that slot", because the two slots were swapped.
- **Shaman:** The tooltip of the Shaman Totems bar opens beside the bar, so it no longer covers the totem lists that open above the buttons.

## [0.7.1000] - 2026-11-04

### Highlights

- Twin Orbs adds an eleventh layout, with health and power orbs, a shared action-bar tray and the Infernal Stone skin.
- Gamepad Mode UI offers a controller layout, with your usual frame positions kept for switching back to mouse and keyboard.
- Undo for layout, pack and setup changes keeps the last three changes of each profile across reloads.
- Supported addons can follow your layout's reserved spots, with per-addon opt-outs and Undo.
- Loot rolls show group choices and results, and loot toasts can wait until combat ends.
- Rare Alerts adds a session history, sharing and quiet-zone controls for rare, treasure and event cards.
- The Info Bar adds session gold and XP rates, a group roll tracker and mail information across your characters.
- Encounter Timeline keeps the next-event icon with its bar and separates nearby timer icons.

### Setup and profiles

#### New

- Version 0.7.1000 starts with a fresh EldoUI profile while keeping your Journal and account progress.

#### Fixed

- Choosing the layout already in use during setup keeps your customized frame sizes and styles.
- Your latest setup changes stay available to undo after a reload or a new login.
- The import preview follows profile changes while its window is open.
- Accessibility choices that wait for combat to end stay with the profile where you picked them.
- Paused setup choices now stay intact when saved progress cannot be resumed safely.
- Profile backups preserve your previous setup when a backup cannot finish.
- Undoing setup restores the active profile correctly and preserves later profile choices.
- Shared profiles and preset packs keep imported layouts and their inherited settings together.
- Imported layouts now apply to the selected profile, with Undo restoring the previous layout.
- Imported layouts keep the positions they use on narrower screens and with larger frames.
- Revised layouts use new versions, so existing profiles keep their selected layout and dragged frames.
- Imported layouts can preserve supported frame-to-frame corner links while keeping the rest of your native setup.
- Undo for layout, pack and setup changes works after a reload or a new login: EldoUI keeps the last three changes of each profile, and each one holds only what it changed, so memory and the saved file stay small.

### Layouts and move mode

#### New

- A new layout, Twin Orbs: your health and power as two liquid orbs at the ends of the action bars, with your target centered above them and both action bar rows in one stone tray. It comes with the Infernal Stone skin and the Garnet accent.

#### Improved

- In move mode and Edit Mode, windows that open on one spot share one box with all their names; right-click picks the one to drag. A name too long for its box sits on a tab outside it, and Edit Mode's own windows stay above EldoUI's boxes.

#### Fixed

- Typing a layout's name after /eui layout now applies the same version of that layout as the layout picker.
- Cooldown placement updates with the consumable bar and returns to normal when the consumable bar is turned off.
- Layout updates safely handle unavailable private-aura settings and frame anchors.
- Resource-bar mover previews update correctly when a bar returns to the main stack.
- On 16:10 screens, wider party-frame styles stay clear of incoming combat text.
- Fanfare's glow stays within its frame, with a lower spot on narrow Portrait Staggered layouts.
- Only your selected leveling guide uses the layout's guide spot; switching guides preserves manual positions and explains when a reload is needed.
- Optional aura columns have separate positions from nearby panels in narrow-screen layouts.
- Every layout now has room for the whole bag bar with all its slots: the micro menu, the extra action button or a side bar next to it moved a little where they touched it, and the Large micro menu style is grayed out in the layouts where it doesn't fit.
- In move mode the shopping list no longer covers the boss mod info box or the target frame. In Modern Center the two boxes still share a spot, since the shopping list shows at a vendor and the boss info box in a boss fight.
- In Compact HUD the focus frame no longer touches a wide group pets grid.
- On a 16:10 screen the waypoint arrow and its coordinates sit below the talking head, and in Portrait Staggered the Battle.net toasts and the ready check get spots clear of the bars and the combat text.
- With a larger minimap or larger action bars, the durability figure, the waypoint arrow and the Battle.net toasts move aside instead of sitting under them, and the Large action bars style is grayed out where it doesn't fit.
- In Widescreen Edges the loot toasts sit beside the loot feed instead of over its newest lines.
- The death recap sits a little to the left, clear of the boss info box and the incoming combat text, and in Modern Center the boss warnings and the red error text no longer touch.
- In Blizzard Bottom Block a shaman's totem bar sits a little higher, so a taller target frame style no longer pushes the target of target onto it.
- The second info bar on its own mover takes the free stretch of the top edge instead of the whole width, clear of the minimap, the buffs, the farming bar and the mirror timers, and in Modern Center it sits under the first bar. A width you set yourself stays.
- Nameplate Focus puts its timer-bar debuffs beside your buffs, so they no longer cover the boss frames, the quest tracker or the camp panel. In Blizzard Bottom Block the totem bar clears target of target.
- Loot toast cards stack in one shared column at the right of the screen in every layout, with room for four cards at once.
- A wide micro menu style (one strip, mouse-over, minimal or large) now goes to the right edge just above the damage meter instead of over it. With large action bars, Eldo-Dark puts its bag bar there too.
- In Vanilla Original the two-row micro menu style is marked as too large, as it would cover the damage meter.
- With the large minimap style the quest timer moves down together with the quest list, so the list no longer covers it.
- In Nameplate Focus the swing timers sit a little lower, so the player cast bar of the Blizzard-like unit frames no longer touches them.

### Gamepad

#### New

- Gamepad Mode UI: when you start playing with a controller, EldoUI asks once whether to place its frames for controller play. Nothing changes until you choose, Not now asks again next session, and Don't ask again stops the question on that character.
- With Gamepad Mode UI on, your player and target frames, cast bar, resource bar and cooldowns sit in one column above the game's gamepad bar, clear of its radial menu, with the swing timers above. Your layout and dragged frames come back when you turn the gamepad interface off.
- When you turn the game's gamepad interface off, Gamepad Mode UI offers Restore now to put Edit Mode back on the layout you used before, instead of the game's Modern layout. Nothing switches until you choose, and in combat it waits for the fight to end.
- Gamepad Mode UI has its own section on the Layouts page (turn it on or off, the question, the game's Controller settings, Restore now and the controller spells), and the setup gets a Controller step when you have a controller.

#### Fixed

- The controller layout description is shorter, with a separate explanation for your controller addon.
- Reset position and Reset dragged frames in Gamepad Mode UI return inherited frame positions to the layout while keeping your mouse-and-keyboard positions for when you switch back.
- With "Positions per Edit Mode layout" on, EldoUI's frame positions for the Modern, Classic and Gamepad layouts stay with their layout when you change the game's language, and the positions you saved before carry over.

### Unit frames

#### New

- The player frame can be two orbs: your health and power as liquid orbs held in your skin's ring, with the values in the middle and liquid that swirls slowly (or stands still if you like). The new Orbs style sets it up with a long target bar to match.
- With the Infernal Stone skin, a winged demon statue kneels on a carved column beside each orb. You can turn the statues off in the Orbs options.

#### Fixed

- Turning the module off keeps unit frames hidden after combat.
- Choosing another addon's player frame also releases EldoUI's detached cast and power bars, while keeping your target, focus, group frames and saved positions.
- Cast bars keep the full spell-name space when the game reports no spell target.
- In the Classic frames style, the target of target and pet frames show the name a size smaller, so a name fits under their short bars instead of ending in "...". Every frame also has its own Name size on its Text tab.

### Group frames

#### New

- With a supported group frame addon, its group frame sits on the layout's party spot and moves to the raid spot when your group becomes a raid. Save the spot keeps it there without EldoUI too, with an Undo.

#### Fixed

- Turning the module off keeps group frames hidden after combat, even when the group changes size or you switch profiles first.
- Party and raid frames keep their rows and columns aligned when you change styles in a group.
- Saving or undoing a supported group-frame addon's position refreshes its first panel correctly.
- A saved bottom-center healer preference keeps the normal side-grid size on layouts that only support the side position.
- Long Ready Report summaries scroll inside the window and refresh without cutting off the last lines.
- Ready Report stays closed during a pull countdown when a new ready check starts; opening it manually remains available.

### Action bars

#### New

- A new option puts one panel of your skin behind bars 1 and 2, so both rows sit in a single tray.
- After a talent reset, a talent spell you had on a button of your own choosing goes back to that button when you learn it again. It follows your choice for new spells, on empty buttons only and with an Undo.
- The Key sets window has a Controller view: your class spells go on the game's controller bars in the same order as your keys, with Apply and Take back spells. Stance and form spells go on the game's stance bar of the stance or form you are in.

#### Improved

- Central proc alerts and action-button glows have separate choices when another addon provides them.
- When you import another UI's profile, the spot of its extra action button goes to the Zone Ability box, and the import preview says so in plain words.
- When you change a key binding, EldoUI's bars take the new key a moment later and set only the keys that changed.

#### Fixed

- Turning off the action bars keeps them hidden when combat ends or you switch between mouse and controller.
- Resource-bar changes update attached cooldown and consumable rows without repeatedly moving them.
- Turning off proc-alert placement restores its previous position and appearance while preserving later manual changes to the alerts and their settings.
- Choosing another addon's action-button proc glows removes EldoUI's duplicate glow while preserving your central alerts and other bar settings.
- Taking controller spells back leaves anything on your cursor untouched and asks you to put it down first. Apply and Take back confirm inside the Key sets window.
- A spell you keep on the controller bars is now also placed on its keyboard button when you apply a key set with class spells.
- With the game's gamepad interface on, the Cooldown Manager's icons no longer show keyboard keys.

### Talents and spells

#### Fixed

- The talent planner refreshes changed talent trees without requiring a talent-group switch.

### Auras and cooldowns

#### New

- Each aura group has its own visibility rules, such as only in combat, only in a group or only in one talent group, and can show only in one of your stances or forms. Every group still shows as before until you change it, and move mode always shows them.
- Each aura group can play a sound when one of its auras starts and another when it ends, also in combat. The game plays the sounds itself; both are off until you pick one.
- With a supported aura icon addon, its first six icon groups sit on the layout's aura icon spots that EldoUI's own aura groups leave empty, and follow a layout pick. Save the spot keeps a group there without EldoUI too, with an Undo.

#### Fixed

- Cooldown Pulse combines repeated spell updates and cancels pending refreshes when they are no longer needed.

### Combat

#### New

- With a supported swing timer addon, its swing bars sit on the layout's swing timer spots, and EldoUI's own swing timer steps aside while it is on. Where the addon keeps its own spot, Save the spot keeps the bars there without EldoUI too, with an Undo.

#### Improved

- The Encounter Timeline is one frame: the big icon of the next event sits at the bar's now end, both move together as one box in move mode, and an event in the big icon leaves the bar so it shows only once.
- If you moved the Encounter Timeline's big icon on its own before, it now sits with the bar again and its old place is let go. A bar you moved stays where you put it.
- Encounter Timeline icons never cover each other, even in a busy fight: close timers share two separate lanes, a timer with no room moves on a little and shows its seconds, waiting events each get their own spot, and the tick numbers sit under the bar instead of between the icons.

#### Fixed

- Turning your own swing bars off and back on no longer leaves an expired swing frozen on screen.
- When you show EldoUI's battleground bars next to your boss mod's own battleground timers, they move to the boss frames' spot, so they no longer sit under the boss mod's timer bars, in every layout.
- After the Combat only style of the combat HUD, picking another combat HUD style shows the damage meter out of combat again.

### Info Bar

#### New

- With a supported data bar addon, its bottom bar takes the layout's data bar edge. When its bar sits on the top edge, Save the spot moves it to the bottom, with an Undo.
- Three new Info Bar blocks, Gold per hour, XP per hour and Time to level, share one session that goes on over a reload. Their tooltips show what you earned and spent, your best hour and your rested XP, and a right-click starts a new session.
- A new Rolls block on the Info Bar keeps track of /roll in your group: its window lists each roll highest first and marks the winner, a tie, a second roll and a roll outside the usual range, with buttons to roll, to pass and, for the leader, to announce the winner.

#### Improved

- Info Bar blocks no longer run into each other on a narrow bar: the blocks nearest the middle step aside behind a » button, whose tooltip shows them and whose menu still opens them, and they come back once there is room.
- The Info Bar's Mail block now covers all your characters: its tooltip lists each one with mail waiting and the time until its first letter runs out, the block turns yellow, then red, before a letter runs out, and a chat line at log-in says which characters to visit.

#### Fixed

- The Info Bar's coordinates and item level blocks show their full names in the options and in the » tooltip, in Danish too.

### Chat

#### Fixed

- The errors tab shows the indented lines of an error's details as plain spaces.
- In the chat list editors, the feedback line ends before the buttons at the bottom of the window.
- A group, guild or message window post made while the game doesn't allow chat messages now says so, is no longer marked as posted, and can be sent again; a refused typed line stays in its box.
- The errors tab in the chat window opens again when the error log holds an older entry without a type, and lists that entry as an error.

### Bags and loot

#### New

- With a supported loot addon, its roll bars and loot feed sit on the layout's loot spots, and its loot window too while it does not follow the cursor. Save the spot writes them into the addon's own settings, with an Undo.
- With a supported bag addon, the bag and bank windows open in the layout's bag and bank corners at a size that fits them. Where the addon keeps its own spot, Save the spot keeps them there without EldoUI too, with an Undo.
- EldoUI's roll bars show how many in your group picked Need, Transmog, Greed or Pass so far; point at the counts for the names and who has not chosen yet.
- Loot toasts show four cards at once by default (Toasts at once), and more loot waits its turn instead of piling up. A card stays while the mouse is over it, an optional sound plays once per burst (with its own pick for legendary items), and legendary items read "Legendary!".
- Loot toast cards for what you loot in a fight wait and show, in order, when the fight ends, so they stay off your combat screen. The loot feed still lists loot as it drops.
- The loot feed and toasts can show what group members loot (with its own lowest quality and time on screen), experience added up in one row, and honor, each with its own switch.
- Loot feed rows mark a currency at its cap and can show the item's total in your bags; items you make have their own switch, and a right-click closes a row.
- EldoUI's roll bars stay after you roll: the bar shows your choice, then who won with their roll, or Everyone passed. Each bar also shows the item level, a green border for an upgrade and a red timer when time runs short.
- EldoUI's loot window has a Link button: one click posts the items' links to your group, raid or instance chat (or Say), highest quality first, from the quality you pick. Long loot lists stay within the chat's line length.
- EldoUI's loot window can mark each item: BoP, BoE or BoU on the icon, the upgrade arrow, New look for an appearance you have not collected and Starts a quest, plus a slot and type line and the stack's vendor price if you want them. Each mark has its own switch.
- Make your own bag categories, each with a name, color, search and priority, and order every section of the Categories view. Drop an item on a section title to file it there, or share your categories with a string. Old category searches carry over.
- Group stacks, on the Categories tab, shows the stacks of one item as one slot with the total count in the Categories view, and every stack apart again while a vendor, the mailbox, the bank or a trade is open.
- A Searches button on the bag and bank windows keeps your favorite searches for one-click use, and its Search help lists every search word with an example you can click to try.
- New slot marks: a red icon on items your character can't use yet, a mark on equipment set items, a fade on what an open vendor, mailbox, auction house or socket window can't take, and Alt-click on an item flashes every slot that holds it.
- At the bank, the bank window sells the next bank tab from a plus on its bag bar, with the game's own confirm and the cost in the tooltip. A Deposit button puts everything that fits into the bank, and right-clicking a bank tab renames it or picks the items it takes.
- The guild bank can open in EldoUI's own window (Bags page, Guild bank: EldoUI window), with tabs, search, the item and gold logs, tab info and the game's own gold and tab dialogs. Every click works as in the game's window.

#### Fixed

- Help waits for the current opening, so closing and reopening the window does not show it early.
- The merchant grid keeps item names, complete prices and stock counts in separate space when text grows.
- Item comparison details stay below their action buttons when text size or the window changes.
- Confirming a merchant purchase safely stops if the item's details disappear before you accept.
- A short bag section keeps the lines on both sides of its name clear of the fold arrow.
- The bag and bank window titles sit on the same line as the character button and the close button.
- Long loot-roll lists scroll within the screen, keeping every item and manual choice reachable without changing your saved position.
- Turning off appearance markers now frees their cached item data.
- Supported bag windows keep their layout spot when bank contents finish loading, without changing saved positions.
- The shared bank and its pages are named Account bank throughout the bag and bank windows.
- A temporarily missing vendor item no longer interrupts restocking or a purchase question.
- The loot roll bar shows the item name above the "binds when picked up" line, and the Loot Guide box beside a roll shows its two lines one above the other.
- On EldoUI's roll bars, the Binds when picked up line no longer covers the item's name.
- Master looting works with EldoUI's loot window: clicking an item opens a give menu with everyone who can take it, by class in a raid, your Banker and Disenchanter first, soft reserves after the names, and Request roll. Epic items ask before they are given.
- In the bag window's Categories view, an item you sold or moved no longer leaves its picture behind on the window.

### Journal

#### Fixed

- A damaged backup no longer clears your choice to keep a restored journal unchanged.
- Twin Orbs now applies its matching Book look when the journal follows the layout.
- Imported companions keep hyphenated last names, and older spellings merge their history without losing time or quest partners.
- Dungeon route sharing clearly says when the game is holding addon messages back.
- Chapter statistics in the Book keep their full text on narrow pages and flow onto more pages when needed.
- The Loot Guide's dungeon list is complete the first time you open it in a session, also when the loot data loads as the window opens.
- In the Database tables the name column takes the room the other columns leave, so most names show in full, and the last columns and their titles no longer run past the table's edge into the detail pane.
- The Loot Guide's PvP rewards list always shows its rewards, or a line that says why, instead of an empty column, and it builds only the rewards you scroll to, so typing in its search box stays smooth.
- The guide list, the page header line, the "Kept since" line, the character panel on For you and the welcome card's intro sit at the top of their place instead of drifting to the middle.

### Leveling and quests

#### Fixed

- Eldostar restarts a guide's search loop correctly when you switch guides or reset its progress.
- Eldostar keeps accented letters and symbols intact when shortening guide text.
- Eldostar shows a long guide title in full in its header: the title gets a slightly smaller font before it would be cut short.

### Map and minimap

#### New

- /way list opens a new Waypoints window with every waypoint by zone, nearest first: click one to point the arrow there, right-click to remove it, or export them all as /way lines to paste later. /way print still lists them in chat.
- With a supported minimap button addon, its button sits in the corner of the minimap where EldoUI's own button bin would be.
- With a supported waypoint addon, its arrow sits on the layout's arrow spot at a size that fits it. Save the spot keeps it there without EldoUI too, with an Undo.
- The addon button bin can sit on its own mover anywhere on the screen, fill in any of eight directions, gather an addon button you add by its name, and keep the click drawer open across a reload when you pick Remember the drawer.
- EldoUI has its own minimap button. It leads the addon button bin, or sits on the map's edge where you drag it while the bin is off; a click opens Move frames and a right-click keybind mode.

#### Improved

- The addon button drawer is now the minimap's own default in every layout, so Reset to defaults on the Minimap page gathers the addon buttons too. A profile that keeps them on the map keeps them there.

#### Fixed

- Waypoint titles follow the next guide goal at the same place, and renamed destinations update the arrow and stay renamed after a reload.
- Battlefield maps and widgets return to their original size when you turn off their placement.

### Windows and skins

#### New

- A new skin, Infernal Stone: charred basalt, rusted iron bands, pointed iron corner brackets and blood-red gems, with window titles in a gothic letter. It brings the new Garnet accent, which you can also pick on its own.

#### Improved

- Buttons and check boxes have a clear edge in every art style. EldoUI's windows (options, setup, Journal) are always solid, so a window opened over another no longer shows it through. Panel opacity now sets the panels on the screen, such as chat and meters.
- With the game's gamepad interface on, EldoUI's buttons in the mail, merchant, auction house and character windows step aside, so the controller cursor moves only over the game's own buttons. They come back when you switch to mouse and keyboard.

#### Fixed

- The Legacy planner places its pages before drawing their rows.
- Unavailable window artwork falls back to the game's standard look.
- Saved death recap positions and sizes work together correctly without overwriting later changes from other window controls.
- In the drawn skins, such as Vanilla Original, a frame's border no longer stretches into a striped strip past its edge after the frame changes size, as it could behind the side bars until a reload.
- In move mode's Combat view, an open mail, trade, auction house or merchant window no longer shows a box that then disappears when you hide and show the boxes. Its box shows in All frames, like every other window, and a window you don't let EldoUI move has no box in any view.
- EldoUI's questions grow to fit their buttons, so a long button label no longer runs past the window's edge with large text or in Danish.
- Rows, notes and labels in EldoUI's windows keep their own line: the Loot Guide, the installer, the options, dungeon routes, the trainer and the trade window no longer squeeze a line to nothing, draw it in the middle of a taller box or stretch a button across the window.

### Notifications

#### New

- Rare Alerts can give your gamepad a short pulse for each alert, and a longer one for a rare with a mount, pet or toy you don't own yet. It is off by default and never pulses for a quiet sighting.
- Shift-click on a Rare Alerts card opens the chat box on your group's channel (or the one you pick) with the name, the place and a map pin link. You press Enter to send it.
- A Rare Alerts card says Already done when the game tells that your character already killed or looted that rare or treasure, and Keep rares you already did quiet leaves such cards out.
- A new Rare History window lists this session's rares, treasures and events beside the rare cards: click a line for a waypoint, Shift-click to share it, right-click to remove it. It is off by default and hides in combat.
- Rare Alerts can stay quiet in zones you pick and for whole kinds (rares, rare elites, world bosses, treasures, events): a quiet sighting shows its card without sound, or nothing at all. A name you watch for is never quiet because of its kind. Pick zones on the Quiet tab.
- Rare Alerts also tells you when the game marks a treasure, a chest or an event on the minimap: a card in its own look with its own sound, and a click on it sets a waypoint. Treasures and events each have their own switch.
- With a supported rare addon, its rare popups or its rare button sit on the layout's rare card at a size that fits it. Save the spot keeps them there without EldoUI too, with an Undo.

#### Improved

- The Rare Scanner is now called Rare Alerts. Your settings, ignored rares and quiet zones stay as they are.

#### Fixed

- Zone notices leave room for compact ready checks and queue popups while keeping your saved positions.
- Ready-check button labels return to their original positions when you switch profiles or turn notifications off.
- Ready-check countdowns stop when you close the dialog or turn notifications off.
- Zone toasts keep their text spacing when Large text is enabled.
- The help-tip setting stays hidden on clients that do not support it.
- Ping feed rows keep their spacing with Large text, and narrow layouts leave room for conversations and group tools.
- Alert toasts show their title, main text and small bottom line on three separate lines again, instead of drawing the title and the bottom line over the main text.

### Other addons

#### New

- Your layout gives the frames of other addons a spot of their own at a size that fits it, and moves them along when you pick another layout, out of combat. Each addon can stay where its own settings put it, from the Other addons page or with /eui addons fit.

#### Fixed

- Choosing another resource display hides only the matching mana, rage or energy bars. Other resources remain available, and a druid's mana strip keeps a place when its main bar steps aside.
- Choosing another combo-point display hides only EldoUI's combo rows and nameplate points, leaving your other resources and saved positions in place.
- Choosing another five-second timer hides only EldoUI's spark, leaving your power bar, other resources and saved settings in place.
- Choosing another addon for the threat meter hides only EldoUI's threat display and keeps it hidden through pending updates, leaving your other combat displays and saved settings in place.
- The Other addons page recognizes more minimap, window skin, chat and healing-frame addons, while manual profile importers can run alongside your saved setups.
- A second damage meter window now lines up with the right edge of the first one, so a wider second window stays on screen.

### Options

#### Improved

- On a module's Presets tab and on the Style presets page, the style you applied last is marked, so you can see which one is in use.

#### Fixed

- The move-frame menu shows the correct Options label.
- Long sound choices use the available space, settings buttons grow with their labels, and cooldown rows use clear position names.

### Performance

#### Improved

- Action bars use less temporary memory when their layout refreshes.

#### Fixed

- Trying layouts and style presets one after another no longer makes EldoUI's memory grow until you reload: the buff, debuff and weapon enchant rows reuse their frames.
- Selling, buying or stacking items with the bag window open redraws only the bag that changed, so selling junk at a vendor no longer stutters.
- With the Loot Guide's Best in Slot page open, putting on a new item only scores the items again instead of going through the whole item list, so changing gear no longer causes a lag spike.
- Closing the auction house late in a full scan no longer freezes the game for a moment, and the prices read so far are still saved.
- The Loot Guide's gear simulator keeps to the time per frame you pick for it, Turbo included, instead of running a little past it.

### Saved settings

#### Fixed

- After going back to an older EldoUI, the settings a newer version saved are written back exactly as they were when you log out, so the newer version finds them unchanged.

### Localization

#### New

- With EldoUI in Danish, item tooltips can show a small box with the Danish word for what the item is, such as Le on a scythe, while the English name stays as it is. It is off until you tick Danish word help on the Tooltip page.

#### Improved

- The spell switches on the Buff and Consumable Reminders and Shaman Totems pages show each spell's name the way your game client writes it, in every game language.

#### Fixed

- Names and messages in Cyrillic, Korean and Chinese keep their letters on unit frames, group frames, the threat list and the other name texts, and in the chat, the message windows and chat bubbles, as they already did on nameplates.
- On a game client in another language, the Loot Guide's item lists follow the game's newest item name even after a long browse, without a reload.
- With EldoUI in Danish, the Combat Text setting that counts joined lines shows its "×3" example correctly instead of a broken letter.
- With EldoUI in Danish, the Appearance line on item tooltips says in Danish whether you have collected the look, instead of in English.

### General

#### New

- A Thanks page names the people who helped build EldoUI with code, research and testing, and the people who stand behind it. Open it from the Thanks link at the foot of the options sidebar or with /eui thanks.

#### Fixed

- Command help and text tag descriptions show choice separators as readable text.
- The chat color preview shows each sample line on its own row again, and the move mode sample titles, the trainer's "to learn now" line, the soft-reserve line on loot rolls and the boss mod status text stay at their edge.

### Classes

#### New

- **Hunter:** The Journal's Database marks the beasts you can tame with a paw and their pet family, and its Mobs table can show only tameable beasts, or one family, together with the level and place filters.

#### Fixed

- **Shaman:** The Tremor Totem hint safely stays off when loss-of-control information is unreadable.

## [0.7.0003] - 2026-10-28

### Highlights

- Your key set now belongs to your profile and knows US, UK, Nordic, German and French keyboards, and new spells land on their own key on bars 1 to 3.
- Tour helps explain new parts of EldoUI the first time you meet them, and a new character on an account you already set up gets one short page instead of the whole setup.
- Eldostar, EldoUI's own leveling guide, brings over 200 community guides for WoW: Forever in a window on your layout, with a waypoint to the next goal.
- My Adventure has a Guides page where you start, follow and search the leveling guides.
- The Journal can group a boss's loot by kind and shows a branching dungeon quest chain as a flowchart.
- On a 16:10 screen the layouts give the boss frames, the boss mod windows, the party pets and many more frames a spot of their own.
- The UI scale choice shows which scales the layouts are made for, with Auto recommended.
- Switching style presets keeps your layout tidy, and a damaged saved settings file no longer stops EldoUI from loading.

### Setup and profiles

#### New

- A new character on an account you already set up gets one short page instead of the whole setup: it uses one of your profiles as it is, with its own chat tabs, game settings, click-casting and class spells.
- The alt page lists your class's profile first, can copy a profile set up for another role, and Undo puts everything back. Open it any time with /eui attach or from the Profiles page.
- A layout whose bars show on mouse-over says so once, with a button to show them all the time, and after the setup a short help shows where to change your UI later.
- The setup's Convenience step lists every helper that acts for you, from repairs to the quest helpers, and "Recommended for me" ticks the ones that suit your class and level. The same list is the new Conveniences page under Modules.
- The Keys and spells step asks how you play: a key set or "I manage my own keys", what happens with spells you learn later and on your other characters, and whether bars 1 to 3 show their keys. Each pack fills in its answers, and nothing changes until you press Apply.

#### Improved

- The Classic and Vanilla packs start the Keys and spells step on the Number row keys, the way the game sets bar 1.

#### Fixed

- In the setup's UI scale step, a scale card with a long description no longer runs into the screen line above it or the custom scale below it, also with large text.
- An interrupted first setup resumes unfinished changes, and a setup waiting for combat to end uses your latest layout choice.
- Finishing or skipping the first setup during combat now gives you your layout as soon as combat ends.
- EllesmereUI imports keep your chosen EldoUI layout's settings and responsive placement for frames the imported layout does not move.
- A new character that starts on its class's profile keeps that profile when you run the full setup, instead of being moved to the shared EldoUI profile.

### Layouts and move mode

#### New

- When a layout keeps an action bar out of sight, a tour help draws the bar where it sits and tells you its keys still work, naming the long cooldowns on it. Keep it hidden keeps it out of sight on mouse-over too.

#### Improved

- The Vanilla Original layout now offers the Large action bar style too; your bags open on top of the bars.
- Switching between style presets keeps your layout tidy: going back to a style puts every frame back exactly as that style placed it, and a style no longer keeps settings left over from the one picked before it.
- The Blizzard-like group frames can now be picked in the Portrait Staggered and Nameplate Focus layouts, and the Healer group frames in Nameplate Focus.
- On a 16:10 screen the boss frames, boss mod windows, party pets and targets, vehicle seat, pet and bag bars, Battle.net toasts, red error text and combat text get spots of their own, clear of the chat, the bars and the damage meter.
- Style presets and the setup now say what a style does to your layout: a style that makes a frame bigger moves its neighbors to make room, and one that doesn't fit is grayed out.
- In the EldoUI Center and Nameplate Focus layouts the experience bar is now as long as action bar 1, so it no longer reaches past the side bars when they are empty or hidden. A bar length you picked yourself stays as it is.
- In move mode with test frames, an empty action bar, buff or debuff row, quest tracker, cooldown row or swing timer shows a sample in your own sizes, colors and text, starting on the side it grows from, so you see the frame the way it will look.

#### Fixed

- In Edit Mode, the EldoUI side panel stays on screen when the list of what EldoUI places is open and long; the list scrolls instead.
- The durability figure moves aside with your buffs and debuffs when the minimap is larger or round, and on 16:10 screens, instead of sitting on top of them.

### Unit frames

#### Fixed

- 3D portraits stay inside the round portrait of the original frames and the portrait rings, with the face framed a little wider, and no dark square or box shows around the portrait or beside the target any more.
- The original frame art keeps its true shape on the Classic frames style, so its portrait ring sits exactly on the portrait, also on the target of target and the pet.
- Names stay inside their name bar or health bar in every unit frame style, and Classic frames show the level by the portrait instead of above the frame, where it could cover the target of target. A level badge on your own frame always shows your level.
- With the original frame art, the small circle under the player and target portraits shows the level, as on the classic frames: the rest icon while you rest, the attack icon in combat, and on the target a skull for a corpse or a level too high to tell.

### Group frames

#### New

- With the Healer role, the Role page can put your group frames at the bottom center, above your bars: the party as one row and a raid of up to ten as two rows. A larger raid moves beside the center on its own.

#### Fixed

- In the Close Combat layout with the Healer role, the party frames no longer touch the top of your player frame.
- The group pets and the main tanks no longer sit on top of each other next to a tall raid: the one you have turned on keeps the spot and the other goes beside it.

### Action bars

#### New

- New spells land on their key: a spell you learn has its own button on bars 1 to 3, the same on every character of your class. EldoUI offers to put it there, or does it for you when you pick Automatically, on empty buttons only and with an Undo.
- Upgrade spell ranks automatically, an option you turn on yourself: new ranks move onto bars 1 to 3 and the gamepad bars out of combat, with a chat line and an Undo. Macros, spells on your keep list and buttons kept at a low rank never change.
- Fill bars 4 and 5, an option you turn on yourself: out-of-combat spells such as teleports, tracking, poisons and pet care go on the empty buttons of bars 4 and 5. Your own buttons stay, a spell you learn later joins them, and Undo takes them off.
- Two new key sets: Side-button mouse puts bar 1 on a mouse with 12 side buttons, and Shifted hand rests your hand one key to the right for more keys around it.
- The key sets know US, UK, Nordic, German and French keyboards and use the keys in the same places on each. Check my keyboard finds yours from three key presses.
- A game shortcut a key set takes gets the same new key in every set, such as Alt-R for reply, and the game keys list (`/eui keys`) shows where bags, map and the rest are. Bar 3's last three keys use the Consumable Bar: potion, healthstone, and mana potion or bandage.
- A new visibility rule, "Mouse over, out of combat", hides a bar in combat and shows it when you point at it outside a fight. Each bar from 3 up has a Show on screen switch that hides it this way, keys still working; turn off Show on mouse over to keep it out of sight altogether.
- Your key set belongs to your profile now, so it stays the same on every layout, pack and style preset. Your other characters on the profile get one offer to use the same keys, or get them by themselves when you choose Automatic, and keys you set yourself are never written over.
- After a role change, EldoUI offers to put the class spells of your new role on your bars, only on empty buttons and on buttons where it placed a spell of your old role, with Undo.

#### Improved

- Bar 3 now shows nine buttons, in a shorter row or a 3x3 block, and keeps the actions and your own keys on its last three. Widescreen Edges and Open Center keep all twelve, so bars 2 and 3 stay an even pair beside bar 1.
- The offer to move your buttons to a new spell rank is now on for everyone and also checks once at login. It only asks, and nothing changes until you apply. It steps aside while another addon moves your spell ranks.
- The spell rank check also covers the gamepad bars and finds a lower rank even where the game does not mark it, and it never suggests a rank you have not learned.
- The Cooldown Manager's Key text shows the key on every icon, only for spells on buttons you can't see, or not at all. The default is only hidden buttons: a bar you turned off or shortened, or one shown only on mouse over or out of combat.
- Every spell of every class and role now has one fixed button in the key layout. The spells you press in a fight are on the easy keys of your first two bars, and bar 3 holds what you use between pulls, such as buffs, resurrection and travel spells.
- When a bar pages on Shift or Ctrl, or your text style hides the keys on bars 1 to 3, EldoUI tells you after you apply a key set and fixes it in one click.

#### Fixed

- The keys of a bar that a layout hides keep working, also past a shortened bar's end. The hidden bar shows when you point at it out of combat, in a small box next to your bags (bars 4 to 8 at the right edge); a bar a layout switched off before comes back this way.

### Talents and spells

#### New

- A macro that names a lower spell rank, such as Frostbolt(Rank 3) after you learn Rank 4, is marked in the macro editor and the rank check. One click on Update to Rank 4 changes only the rank number, out of combat, and Undo puts it back.

### Chat

#### Fixed

- While you type in the main chat window with the input box over the tabs, a chat window you dragged out of the dock keeps its tab name, whisper icon and flash.

### Journal

#### New

- My Adventure has a Guides page where you start a leveling guide for your character, see the one you are on and the one up next, and search every guide. At the level cap, Eldostar shows nothing until you start a guide there.
- A boss's loot can be grouped by kind: quest items, weapons, armor, accessories and everything else, each with the most likely drop first. The Journal remembers whether you sort by chance or by kind.
- A dungeon quest chain that splits into several paths shows as a flowchart in the quest details: every quest is a box with your progress, joined by lines to the quests that follow it. Switch to the step list at any time, and the Journal keeps your choice.

#### Improved

- The Journal's tours follow the Tour helps switch, and Show tour helps again on the General options page brings them back too.

#### Fixed

- Opening an attunement or a class quest from a link, a waypoint or a slash command scrolls the Attunements list to it, so its row is always in view.

### Leveling and quests

#### New

- Eldostar is EldoUI's own leveling guide: over 200 community guides for WoW: Forever, step by step in a window on your layout's guide spot. Goals tick from your quest log, bags, level, reputation and professions, and a waypoint points to the next goal.
- The setup's Other addons step and Eldostar's options let you pick the one leveling guide that takes the guide spot: Automatic, Eldostar, RestedXP or Off. EldoUI never turns the other guide addon off.

### Map and minimap

#### Improved

- The minimap styles say when they can't show yet: while the game's own minimap is in use, Style presets and the setup tell you how to turn on EldoUI's minimap.
- With a larger minimap style, the buff and debuff rows move out with the map and keep their distance to it, and on a round map the Split Timer and the quest list keep clear of the map's ring.

### Notifications

#### Fixed

- On a Hardcore character with the card title color set to Plain, as in the Quiet style, death and PvP cards show their title in plain white instead of the accent color.

### Other addons

#### Improved

- EldoUI recognizes many more addons that do one of its jobs. Nameplate, buff, loot window, tooltip, chat, waypoint and world map addons now make EldoUI's own version stand back, so the two never draw the same thing twice, and you pick who handles each job on the Other addons page.

### Options

#### New

- The Other addons page has a new list, Also done by EldoUI: addons that run fine next to EldoUI but do a job EldoUI already does, in full or in part. For an addon whose whole job EldoUI does, one click turns it off for this character.

#### Fixed

- Every line of a wrapped dialog checkbox label can be clicked without covering the buttons below it.
- Long page names in the options list and long page descriptions wrap onto a second line instead of being cut off, and a few choices with long names have shorter ones, in English and Danish.

### Performance

#### Fixed

- The rare scanner reads the rare markers once for each burst of map updates instead of on every single update.

### Saved settings

#### Fixed

- EldoUI loads even when part of its saved settings file is damaged: a broken profile list or profile starts over as a new profile, and the damaged part is kept aside instead of being deleted.
- Import refuses a string that unpacks to more than the import size limit or carries damaged frame positions, with a clear message, before it changes any setting.

### General

#### New

- Tour helps explain something new the first time you meet it: move mode, the Layouts and Blizzard UI pages, your keys after you apply a key set and the chat tabs the setup made. Each one shows once, and the Tour helps switch on the General options page turns them all off.
- More parts explain themselves once with a tour help: the bag window, the vendor list, Open all in the mailbox, the auction house tabs, healer click-casting, fishing mode, the minimap button rail, styles, keybind mode, profile rules, the guide window and Edit Mode.

#### Improved

- The UI scale choice in the options and in the setup shows which scales the layouts are made for: Auto is recommended, and every other value is marked as supported or not recommended, with a short reason.

#### Fixed

- The update note's title, buttons and checkbox follow your selected language when you open it again.
- EldoUI keeps recognizing WoW: Forever if the game renames its client type at launch, so your characters' saved data and your look stay as they are.
- /eui commands still work when you type a period, comma or other punctuation right after them, such as /eui errors.

### Classes

#### Fixed

- **Paladin:** Training lists Righteous Fury at level 10 and Retribution Aura at its current trainer cost.
- **Shaman:** Training shows the current trainer costs and the level 50 rank for talented shamans, so the rank after it can show as well.

## [0.7.0002] - 2026-10-23

### Setup and profiles

#### Fixed

- The Modern pack shows keybinds and macro names on the action buttons.
- The setup's first click shows your layout's action bars right away, instead of a half-finished screen until you finish the setup.

### Layouts and move mode

#### Fixed

- Vanilla Original's two right-edge columns and Modern Center's right-edge column hide their empty buttons, and Vanilla Original suggests Class Power pips without a second power bar, since its player frame already shows your power.
- In move mode, the arrow keys nudge the selected frame, as its tip says: 1 unit, or 10 with Shift.
- In Modern Center, the cooldown Buff Bars sit clear of the pet and pet target frames.
- Nameplate Focus turns the target of target frame off along with the target frame, so no lone frame is left on screen; another layout brings both back.
- In EldoUI Center and Modern Center, the bag bar, the micro menu and the zone ability button stack in one column at the bottom right, clear of a damage meter docked in the corner.
- EldoUI Center's second and third action bars hide their empty slots, so a new character's first screen no longer shows rows of empty boxes.

### Unit frames

#### Fixed

- With the Classic frames style, the player and target portraits show the face at its true shape inside the Vanilla ring and the original portrait circle, and a new style or look updates the picture at once.
- On Boxed unit frames, the race and class text and the name keep clear of the class badge and the PvP and elite marks on the frame's corner.
- An extra resource bar that shows its value as a percent no longer raises an error while the game keeps your power values hidden.

### Group frames

#### Fixed

- With the raid manager side panel skinned, the ready check, role poll, countdown and option buttons show their icons again.

### Action bars

#### Fixed

- In Vanilla Original, the vehicle exit and zone ability buttons sit clear of the gryphons. The setup grays out the Large action bar style for this layout, since its bigger gryphons leave no room beside the bags.
- Blizzard Bottom Block's two side grids hide their empty buttons, and show them while you drag a spell.

### Info Bar

#### Fixed

- The Info Bar's Two bars style keeps zone, coordinates, experience and reputation on its second bar, so nothing overlaps when that bar sits in the chat window.
- The Info Bar's memory block and its tooltip show the same total, and the open tooltip no longer adds work every few seconds.

### Chat

#### Fixed

- While you type in the chat box over the tabs, the tab names, whisper icons and new-message flashes no longer show through it.

### Bags and loot

#### Fixed

- The auction house tabs EldoUI adds are named Shopping List, Quick Sell and Cancel Undercut, so they no longer read like copies of Blizzard's Buy, Sell and Auctions tabs, and they stay inside the window with large text.

### Journal

#### Improved

- The printable journal page uses the book fonts on your computer and no longer asks a web font site for its fonts when you open it.
- The copy box of a journal or runs backup code names the button to paste it into once, and the run count's tip says plainly that the Instances module records the runs.

#### Fixed

- The Loot Guide's PvP rewards list says why it is empty: the filters, with a button to clear them, or the loot data still loading, switched off or not installed. When the data arrives, every reward shows at once.
- The guild attunement list's "Seen" column is named "Sent", since it shows how long ago each member sent their data.
- The Loot Guide's dungeon list keeps the wing names of Dire Maul, Blackrock Spire, Scarlet Monastery and Stratholme, and the wishlist alert names the wing you entered.
- Looting and moving items no longer makes the game hitch while the journal is open, and accepting or finishing quests no longer reworks the where-next list each time.

### Map and minimap

#### Fixed

- Buttons on the minimap's side rail keep the rail's order, whichever one you put there first.
- With the Large minimap style, the Split Timer and the quest list move down with the bigger map instead of sitting under it, in every current layout.
- On the world map, boat, zeppelin, Deeprun Tram and portal pins show a ship, an airship, a tram car and a swirl in their own colors, instead of plain colored blocks.
- With the minimap buttons skinned, the calendar button shows its calendar icon again.

### Windows and skins

#### Fixed

- With the Modern (flat) look, every EldoUI window has an edge you can see against the world, and the options window steps aside while the setup is open and comes back after it.
- The EldoUI button in the game menu is there from a new character's first login, before the setup is finished.

### Options

#### Improved

- The Version check option says that it sends your version as a hidden addon message to guild and group members who run EldoUI, never in chat.

#### Fixed

- Picking another style brings back the bars and buttons an earlier style hid or faded, such as the XP bar after Mouse-over only or the right chat panel after Split.

### Localization

#### Fixed

- In Danish, the Alts window's last-online column reads "Sidst set", the Journal's next trip reads "for level", and Reset size, the Macro Editor's subtitle and the Loot Guide's Dungeons caption are no longer cut off.
- With EldoUI in Danish, the options page subtitles, the Glows and Screen area tabs, the Safety page, the Blizzard UI switch notes, the search boxes, the Journal's place phrases and every date read Danish, with the day first.

### General

#### Improved

- The install guide and the release notes name the WoW: Forever game folder, _forever_; the guide tells beta players to install EldoUI there again.
- The note after an update has a "Never show again, even after updates" tick box; the switch on the What's new page turns the note back on.

#### Fixed

- The bug report form and the support pages name the error window's Report button, as the game shows it.
- After the micro menu's Mouse-over style, any other style shows the micro menu and the bag bar again, and the Mouse-over style's description says so.

## [0.7.0001] - 2026-10-21

### General

#### Fixed

- Every EldoUI version can be downloaded as a zip from its release page.

## [0.7.0000] - 2026-10-21

### Highlights

- Ten built-in layouts with clearer names, and EldoUI Center as the new default for new profiles.
- Four roles in the setup and on the Role page: Melee, Ranged, Healer and Tank.
- A new Keys and spells step shows your keys, class spells and macros first and changes nothing on your bars until you press Apply.
- With the Vanilla Original skin, the unit frames, the action bar tray, the minimap border and the micro menu wear the game's own classic art.
- Every layout or pack change can be undone, from the alert after the change or with /eui layout undo.
- Your settings, layout, dragged frames and journal carry over to this version, and a copy is kept first that the new Saved data page can put back.
- EldoUI's own texts are now available in Danish, under General > EldoUI language.
- Nameplates, bags, cooldown displays and many other parts do much less work, and background work pauses in combat.

### Setup and profiles

#### New

- Four roles in the setup and on the Role page: Melee, Ranged, Healer and Tank. Ranged also shows the five-second rule on your mana bar.
- Every layout or pack change can be undone: press Undo on the alert after the change, or type /eui layout undo. Settings you changed yourself since stay as you set them.
- A new Keys and spells step, also on Express, shows your key preset, class spells, macros and rank upgrades before anything changes. Your bars change only when you press Apply, your own actions, macros, items and kept ranks stay, and one Undo puts it all back.

#### Improved

- Saved profiles and dragged positions carry over after the update, with a copy of your screen kept under your own layouts.
- A profile that used the older Damage role moves to your class's Melee or Ranged role by itself, and every frame stays where it was.
- The setup waits while the game asks whether to skip the intro cinematic, and while Details! or Questie show their own first-start windows, and opens once you have answered.

#### Fixed

- A profile that names a layout that is not installed now says so once and keeps your saved layout choice.
- A pack applied from the Overview or a pack string now also sets its role, and choosing the Healer pack after another pack no longer leaves raid frames covering your own frame.

### Layouts and move mode

#### New

- Ten built-in layouts, each with its own shape on screen: Vanilla Original, EldoUI Center, Modern Center, Blizzard Bottom Block, Portrait Staggered, Compact HUD, Widescreen Edges, Close Combat, Open Center and Nameplate Focus.
- EldoUI Center is the new default for new profiles: player and target sit level with the cooldown row, and the action bars form one block at the bottom with a narrow wing on each side. Profiles from earlier versions keep the layout they used.
- In move mode, the pet and stance bars can be laid out Horizontal, Vertical or as a Grid, and the action bars, pet and stance bars, micro menu and bag bar have Size and Spacing menus.
- Move mode's frames menu has Find a frame: pick any frame to show, select and flash its box, and bring a frame that ended up off the screen back to the nearest edge.

#### Improved

- Picking a layout gives the same result from the Layouts page, /eui layout, the Overview, a pack and the setup: the layout's skin, Blizzard windows and suggested styles, nameplates included.
- Frames you dragged stay where you put them when you change layouts, unless you tick "Put frames I dragged back in the layout's spots". Applying the layout and look you already use changes nothing.
- If you picked a skin yourself, choosing a layout asks once whether to use the layout's look; "Keep my look" is the default.
- The Layouts page, the Overview and the move panel share one picker for built-in and saved layouts. The Overview and move mode show your layout, role, skin and Blizzard windows.

#### Fixed

- A micro menu or bag bar you moved in an older version stays where you put it, and the bar and macro check boxes on the class setup page remember your choice.

### Unit frames

#### New

- A new Classic frames style gives the player, target, target of target and pet frames the shape of the original frames, with a round portrait.
- With the Vanilla Original skin, frames sized like the originals wear the game's own classic frame art, with the elite and rare dragons on the target. The Vanilla Original layout shows them as soon as you pick it.

#### Improved

- A unit frame graphics choice that does not fit your layout is grayed out, with the reason in its tooltip.
- The unit and party frame style with the boxed 3D portrait and name bar is now called Boxed.

#### Fixed

- Cast bars no longer show an error when an enemy casts something whose details the game keeps hidden, and keep the EldoUI look.
- Turning Unit Frames off brings Blizzard's own unit frames back at once, without a reload, unless they were set to be replaced.

### Group frames

#### Improved

- Party and raid frames keep the empty part of the health bar dark and clearly apart from the frame art in every skin, and the Minimal party style shows a slim mana bar on healers.

#### Fixed

- With the Healer role, raids that use the Mid or Large raid settings keep the larger healer frames too.

### Nameplates

#### Improved

- Nameplates do much less work in big groups and cities: each plate listens only to its own unit, cast bars and hover update only while there is something to show, and quest progress and NPC titles are read once per change.
- EldoUI's nameplates wear your skin's frame edge, the same thin edge as small unit frames, and follow your unit frame graphics choice. Target, focus and style rule border colors still come first.

#### Fixed

- Turning off EldoUI's plate size after changing Blizzard's nameplate scale gives back the size the game uses now.

### Action bars

#### New

- With the Vanilla Original skin, a one-row bar 1 sits on the classic stone tray with a gryphon at each end, the stance bar gets its classic stone, and the micro menu and bag slots wear their classic buttons.

#### Improved

- The class setup puts each key spell on the button of its keybind category, now including Shield Wall, Hammer of Justice, Freezing Trap, Frost Nova and Ice Block.
- Cooldown rows show the key of another rank of a spell when that rank is on your bars, and spell buttons on the Consumable Bar, mounts included, show their cooldown without a global cooldown swipe.

#### Fixed

- The zone ability's options, its box in move mode and its Blizzard UI switch name only the zone ability, and keybind mode no longer offers a key for an extra action button, which WoW: Forever does not have.

### Talents and spells

#### Improved

- The Planner row on Blizzard's talent window stays inside the window on small screens, and the Talent Planner tells you when Improve for Spellbook and talents is off.

#### Fixed

- The Talent Planner, the Training tab and the spellbook skin go on and off together, whatever order you turn them on in.
- With the game's gamepad interface on, EldoUI's buttons on the talent window, the spellbook and the trainer window step aside, and they come back when you switch to mouse and keyboard.

### Info Bar

#### Fixed

- The Durability info text shows its repair icon again.

### Tooltips

#### Improved

- On the Tooltip page, a row whose module or switch is off is grayed and says why.

#### Fixed

- Hovering an aura on an enemy nameplate in combat no longer causes an error with the smart tooltip position.

### Journal

#### New

- My Adventure keeps every dungeon and raid run with who was in it (name, class, level and role) and its loot rolls: who won which item and everyone's roll. Battlegrounds and arenas record nothing.
- Delete one run or one name from My Adventure with Undo. EldoUI never drops runs or companions on its own, and companion pages show what each companion won while grouped with you.

#### Improved

- Long run lists open one page of 100 runs at a time, and a journal with years of runs opens as fast as a new one. Runs and the people you ran with take about half the saved space, with nothing lost.

#### Fixed

- Forgetting a character in the Alts window backs up its journal first and says so, and the newest backup of your runs from before an update is no longer pushed out by later restores or imports.
- The Attunements tab no longer lists WoW: Forever dungeons without a quest chain as empty pages; such a dungeon shows up once you have taken one of its quests.
- On a German client, quest objectives in the Loot Guide show in German.

### Map and minimap

#### New

- The Vanilla Original skin puts the game's own classic border around a round minimap, scaled with the map.

#### Improved

- Show unexplored areas works from your first login: the parts of every zone you have not explored yet show dimmed, even where none of your characters has been.

#### Fixed

- Corner buttons on a small minimap no longer overlap.

### Windows and skins

#### Improved

- Turning a window skin or the Mail module off puts Blizzard's look back at once, without a reload: spellbook, professions, quest and gossip dialogs, mailbox, friends, guild, calendar, PvP, the game menu and addon option windows.
- Option gear panels, the Recent changes list, the setup's questions and help, the dungeon map and the journal's quick note share the look of EldoUI's other windows, and Escape closes the front one first.
- Text sizes, tooltip titles and tooltip text match the rest of the interface in every window.

#### Fixed

- Switching profiles or themes shows the new colors and skin right away, without a reload.

### Notifications

#### Improved

- Alerts, the zone toast, rare cards and the low-mana note on a ready check share one queue: they no longer pile up, a repeated alert shows once, and alerts that waited out a long fight drop away.

### Other addons

#### Improved

- The Other addons step in the setup lists only the addons EldoUI has a profile ready for, for your layout or specialization.
- Changes EldoUI makes to Questie, RestedXP or Guidelime settings ask first, name the profile and the characters that share it, and can be undone. RestedXP's new guide window is placed on the layout's guide spot with its step list.

### Options

#### Improved

- Turning a module off or switching profiles asks for a reload only when a module really needs one, naming only the Blizzard parts that do. Switching a module on and off during a fight switches it once, after the fight.

#### Fixed

- While the quest tracker is hidden by its Hide switch or its box, its visibility settings are grayed out and say why.

### Performance

#### Improved

- Bags, the vendor, the auction house, loot rolls, the Encounter Timeline, the Farming bar, Enemy Spotter, gathering pins and map coordinates redraw only what changed, and their timers run only while something is on screen.
- Cooldown rows, tracking bars, the cooldown pulse, the cursor ring, the Consumable Bar and the global cooldown bar share one cooldown reader, so a burst of cooldown changes redraws them once.
- Countdown bars, the ping feed, buff reminders, weapon enchant timers, minimap note pins, the quest tracker, waypoints, the Split Timer, Quickdraw and ActionCam work only while they show or are in use. Background work pauses in combat.
- The Loot Guide and waypoint arrows work out map positions with much less memory churn, Loot Guide search and the PvP page open faster, and the Loot Guide's side list waits until you open the window.
- Backups of a long journal and of years of runs are written a little at a time, so logging in after an update stays smooth.

### Saved settings

#### New

- Every update first keeps a copy of your settings and journal. The new Saved data page (or /eui data) puts a copy back, lists what a restore replaced so one click undoes it, and keeps any saved value EldoUI could not read aside instead of deleting it.

#### Improved

- EldoUI records which version saved your settings. After an update every profile is brought forward without removing anything, settings you never changed keep the value you saw, and one chat line tells you.

### Localization

#### New

- EldoUI's own texts are available in Danish: pick Dansk under General > EldoUI language and reload. Game words players say in English, such as quest, loot and raid, stay English.
- The setup's first step lets you pick EldoUI's language, with the same flags as General > EldoUI language, and offers the reload right away.

#### Improved

- General > EldoUI language shows each language's flag. The Danish texts come in a folder of their own that loads only when you pick Dansk, so playing in English uses no extra memory for them.
- With Dansk picked, menus, lists and window titles that still showed English now show Danish too, and so do the What's New page and the update note.
- A name font you pick no longer replaces the font of Cyrillic, Korean or Chinese names, and name fonts stay in place when you change the theme font.
- The newest Loot Guide texts, such as run backups and loot rolls, are translated into German, French, Spanish, Portuguese, Russian, Korean and both kinds of Chinese.

### General

#### New

- Mage Travel, the Party Quests panel, the Split Timer and the waypoint arrow can be set to show only in combat, out of combat, on mouse over or in a group, like the other HUD pieces.
- /eui probe textures lists which original interface textures your game client ships, ready to copy into a bug report.

#### Fixed

- Game windows, tooltips, nameplates, chat bubbles, the Training window and the Cooldown Manager no longer cause an error when the game hides a frame's layer or state from addons.
- Frames that fade out no longer cause an error when the game hides one of their parts from addons.
- Camp Helper recognizes every camp feature, the Anarchist's Workbench, Cookie's Feast and Iron Oven in any game language the first time you see them.
- The camera no longer swings back and forth when you close one NPC window and open the next.

### Classes

#### New

- **Mage:** Mage Travel has five style presets: Standard, Small, Large, Quiet and Out of combat.

#### Improved

- **Shaman:** Totem timers kept with the totem bar move under or beside it when the cooldown rows fill the space above it, and tick only while a totem is out or an imbue runs.

#### Fixed

- **Paladin:** The blessing reminder, the Blessing Plan and the ready check report count only the blessings that share the blessing slot on WoW: Forever, so Salvation no longer counts as one, and Blessing of Sanctuary and Sanctity Aura are gone.
- **Shaman:** Water Shield and Rage of the Farseer work on the cooldown bar, the shield reminder and the class setup, Fire Nova has a ready icon, and Windfury and Flametongue Totem show on the party squares.
- **Shaman:** The totems and Earth Shield that WoW: Forever removed are gone from the pickers, and a saved pick of one goes back to the first one you know.

## [0.6.6005] - 2026-10-18

The versions from 0.5.0 to 0.6.6005 in short: what they brought that is still in EldoUI.

### Setup and profiles

- A step-by-step setup with Express, a class setup for every class, a last page with "Revert this" for each change, and a once-per-login reminder for an unfinished setup.
- Preset packs (Modern, Classic, Vanilla, Healer and Minimal), UI amount (Essential, Moderate or Full), the Overview page with complete looks, and look strings to share.
- Imports of EllesmereUI, ElvUI and Edit Mode strings, and an ultrawide safe area.

### Layouts and move mode

- Move any frame with /eui move, hide a box with a right-click (a "Lock right-click" switch and a Hidden boxes page bring it back), and set keys with /eui kb.

### Unit frames

- Unit frames with Blizzard element switches, heal prediction, text tags and cast bar effects, unit-frame graphics (Vanilla rings, Portrait Bars or the flat look), and a class resource bar with the five-second rule.

### Group frames

- Party and raid frames with main tanks, group pets, raid sizes and click casting.

### Action bars

- Eight action bars plus pet and stance bars, with fade and visibility rules, Fill order, proc glow and Masque, and keybind presets with a preview before any key changes.

### Talents and spells

- The Talent Planner with Import build, pick order and a level-up checklist, Training with what your trainer teaches now and soon, and lower spell ranks lit on your bars, with Check ranks on the spellbook and /eui rankcheck.

### Info Bar

- The Info Bar with datatexts and a Dashboard, the error log (/eui errors) with a Report button that leaves out your character's name, realm, guild and chat text, Rare Scanner, the Encounter Timeline, Raid Tools with /eui pull, Combat Text and the Cooldown Manager.

### Chat

- Saved history, search, keyword alerts, a spam filter, per-channel colors, and guild roster lines folded into one.

### Tooltips

- Spell tooltips can show damage or healing per second and per mana, and the target or focus cast bar shows the spell's tooltip.

### Bags and loot

- Bags and bank with your other characters' items and sections you can fold, merchant restock lists, the Loot Guide with best-in-slot sets and a wishlist, Raid Loot, Appearances and Farming history.

### Journal

- My Adventure, a journal of your road from 1 to 60 told as a story, with backups and exports, and Attunements with raid keys, dungeon chains and class quests.

### Map and minimap

- Dungeon Routes, Map Notes with the rares you met, Transport Maps, addon minimap buttons gathered behind one button, and a slim button rail.

### Windows and skins

- Eight skins for the whole UI (Minimal Modern, Vanilla Original, Vanilla Refined, Warcraft Parchment, Forged Metal, Portrait Classic, Faction Heritage and Arcane), the Appearance page, panel tint, and skins for Blizzard's own windows.

### Notifications

- Alert toasts with your choice of sound, the level-up card, the Ready Check Report and class reminders.

### Options

- The Blizzard UI page with one switch per part of Blizzard's UI, the Visibility page with HUD presets, Recent changes with Undo, profiles that follow your character, talent group or content, and Large text, a High contrast skin, color-blind safe colors and sound cues.

### Localization

- The Loot Guide in German, French, Spanish, Brazilian Portuguese, Russian, Korean and Chinese, and player names in Cyrillic, Korean and Chinese show their letters.

### General

- The Profession Planner, Finder, Macro Editor, Fishing, Streamer Mode, the Split Timer and Hardcore death alerts.

### Classes

- **Mage:** Mage Travel lists the teleports and portals you know, and a mana gem button joins the Consumable Bar.
- **Paladin:** The Blessing Plan (/eui blessings) plans which blessing each paladin keeps up on each class.
- **Shaman:** Shaman Totems: a totem bar, a cooldown bar with your shield, weapon imbues, Reincarnation and Ankhs, up to eight totem loadouts, and a group plan for Mana Tide Totem and the resistance totems.

[Unreleased]: https://github.com/con1338/conUI/compare/conUI0.7.5...HEAD
[0.7.5]: https://github.com/con1338/conUI/releases/tag/conUI0.7.5
[0.7.4003-p1]: https://github.com/con1338/conUI/releases/tag/v0.7.4003-p1
[0.7.4003]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.4003
[0.7.4002]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.4002
[0.7.4001]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.4001
[0.7.4000]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.4000
[0.7.3100]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.3100
[0.7.3006]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.3006
[0.7.3005]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.3005
[0.7.3004]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.3004
[0.7.3003]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.3003
[0.7.3002]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.3002
[0.7.3001]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.3001
[0.7.3000]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.3000
[0.7.2001]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.2001
[0.7.2000]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.2000
[0.7.1001]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.1001
[0.7.1000]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.1000
[0.7.0003]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.0003
[0.7.0002]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.0002
[0.7.0001]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.0001
[0.7.0000]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.0000
[0.6.6005]: https://github.com/Eldodeldo/EldoUI/releases/tag/v0.6.6005
