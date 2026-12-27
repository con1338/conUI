# Interface

The frames around the edges of your screen, Blizzard's windows in the conUI look, and the messages the game shows you. Every module here has its own page in `/eui` and can be switched off with `/eui <module> off`.

[Back to the overview](../overview.md)

## Info Bar

Full-width bars at the top or bottom of the screen and your own datatext panels anywhere you like. Datatexts show the clock, gold, durability, latency and FPS, your stats, currencies, your hearthstone and more; addons that publish LibDataBroker feeds show up as datatexts too. A second bar and free panels let you split them up, and a battleground swap shows battleground info while you are in one. Session blocks show your gold per hour, XP per hour and the time to your next level, over a reload too, and the Mail block warns before a letter on any of your characters runs out. A Rolls block keeps track of /roll in your group and marks the winner.

The optional Weapon skill block shows an equipped weapon's current rank, cap, and points left. Its tooltip lists your other learned weapon skills and Defense. Click to open the game's Skills tab.

## Minimap

A square or round minimap with zone text, coordinates and a clock, rebuilt behind Blizzard's minimap. You decide where the minimap buttons sit, and an addon button bin gathers other addons' buttons in one place. The minimap buttons and the queue button have their own Blizzard switches. With the Vanilla Original skin, a round minimap wears the game's own classic border, scaled with the map.

## Tooltip

Clean tooltips in the game's own style with quality and class-colored borders, a tidy info area and a movable anchor (or a Smart position that keeps out of your way). Extra lines show what the game gives addons: gathering skill, mount source and who is targeting a unit. Other modules add their own sections, such as the Loot Guide's drop lines.

Use the tracking menu or a key binding to show a large, see-through minimap in the center. Its usual pins follow it. Click the world through it and use the mouse wheel to zoom. Choose its size, opacity and optional compass or range circle on the Minimap page.

## Maps

The world map, quest log, flight map, battlefield map and UI widgets with a conUI skin, your own position and scale, coordinates and fading while you move. The world map can show the level range of the zone under the cursor. Show unexplored areas dims undiscovered parts on both the world map and the battlefield map when conUI is allowed to improve the world map and change the battlefield map. Inside a dungeon, Live puts the game's own minimap on the dungeon map, large, with your arrow, your group and the rooms; WoW: Forever's own dungeons open in Live with their boss list, checked off as you kill them. `/eui map reset` puts them back where Blizzard places them.

## Quest Tracker

Blizzard's quest and objective tracker in the conUI look, on its own mover, with your height and font. It can fade or fold up in combat, shows a button and a key for the tracked quest's item, and works with Questie's tracker.

With the Objective / quest tracker integration on, Questie's tracker takes over while it is visible. To switch back to the game's tracker, turn off Questie's tracker in Questie's options and let it reload the interface.

## XP and Reputation Bars

Experience with rested XP, reputation, honor and pet experience bars in one movable stack. Ticks, upright bars, hiding in combat, click panels and automatic tracking of the reputation you just gained are all options.

## Micro Menu and Bag Bar

Move, resize and restyle Blizzard's micro menu and bag bar, or fold them into the Info Bar and the bag window. Gaps close on their own when buttons show or hide.

## Alerts and Banners

Toasts, banners and the talking head, raid warnings, the red error text, zone text, ready checks, queue pop-ups and cutscenes, each in the conUI look and placed by your layout. conUI's alert lane shows its own messages in one place, and pings get a short feed. Its level-up toast lists the spells and new ranks your class trainer has for you at the new level; a click opens them in the Training window. `/eui notify test` previews them.

## Loot

The loot window, group roll bars, loot history and loot toasts in the conUI look. Rolls stay fully manual: conUI never rolls for you. A loot feed mode turns the toasts into a running list. The Loot filter tab can open the clams you fish up (or every container) from your bags by themselves, and Never loot leaves the items you list, or every gray item, in the loot so they never reach your bags. Both are off by default.

## Character Panel

The character window, its slots and side panels in the conUI look, with item level, a classic or modern stats layout and stat sections you can fold. Gear set buttons equip a set on a click.

## Friends and Social

The friends, guild, calendar, group finder and PvP windows in the conUI look, with class colors, a friends search and movable windows.

## NPC Windows

Quest, gossip and other NPC dialogs, the pet stable and the barber shop in the conUI look.

## Window Skins

The spellbook, talents, professions, trainer, collections, socketing, dressing room and inspect windows in the conUI look, plus the option windows of other addons built with Ace3. With Professions Improve on, the selected recipe shows known WoW: Forever skill-up thresholds where available, crafting costs, sale values, and how many crafts your materials allow. An estimate is marked when the recipe has no known thresholds. Its shopping list has its own craft quantity. A crowded recipe can open the same summary in a resizable window.

## System Windows

The game menu, Settings, the AddOn list, key bindings, macros and pop-ups in the conUI look, with a few safe extras.

## Edit Mode

conUI's frames inside Blizzard's Edit Mode, positions saved per Edit Mode layout, and a warning when conUI and Edit Mode both try to place the same frame. `/eui editmode conflicts` lists them.

## Integrations

Layouts also place Details!, RestedXP guides, BigWigs bars and Questie's tracker, with a conUI look where the addon allows it. ForeverLFG's whispers to groups and players get another wording each time, in German or English.

## Buff and Consumable Reminders

A large icon when a class buff, gathering tracking or a consumable you chose is missing or running out. Rules can follow the content you are in, and a click casts the missing buff where the game allows it. It reads auras only out of combat.

## Counters

Watch items, currencies and gold as small movable counters, with a goal and what you gained this session.

## AFK Screen

A calm screen with your character, zone, time away and the whispers you got while you are marked Away. Off by default; `/eui afk test` shows it for a moment.

## Fanfare

Sounds, big text, screen flashes and icons for moments in the game: level up, epic loot, whispers, queue pops, ready checks, boss kills, rares and more. Every trigger can be changed or switched off, and the media library lets you pick any sound, including SharedMedia ones. Off by default; `/eui fx test <trigger>` plays one.

## Deadly Boss Mods

Deadly Boss Mods with a conUI touch: its own DBM profile per layout, timers and warnings placed by the layout, the conUI look and quiet chat. Your DBM profile, sounds and boss settings stay yours. Only active while Deadly Boss Mods is installed.

## Macro Editor

A wider editor next to Blizzard's macro window (`/eui macros`, or "Edit in conUI"). It checks the macro as you type, has a condition builder that inserts at the cursor, finds icons by spell or item name and duplicates macros. Saving happens out of combat, and the editor never runs a macro.
