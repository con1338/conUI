# Quality of Life

Small helpers that save clicks and windows that tell you more.

[Back to the overview](../overview.md)

## Quality of Life

One page with five tabs. **Interface**: Wowhead links for what the tooltip shows (`/eui wowhead`), XP bar text, +/- Combat text, Blizzard's durability figure on a mover and thin screen edge panels. **Social**: clear prompts for summons and resurrections (you still click Accept), social blocks and chat filters. **Quests**: a quest tracker toggle (`/eui tracker`), zone tracking in the quest log, quest helpers that accept and turn in for you (off until you turn them on, never pick a reward) and sell values on quest rewards. **Travel**: a flight timer that shows the route, stops and arrival time. **Sound and misc**: a volume panel (`/eui volume`), sound and graphics comforts, camera and screenshot settings, shortcuts to game settings such as self-cast and the spell queue window, and a browser of every game setting (`/eui cvars`). `/eui gamesettings` lists the game settings it can change and whether this client has them. This page was two modules before, Quality of Life and Tweaks; `/eui tweaks` still opens it.

Under **Sound and misc**, the targeting, camera, and display sections offer extra game settings where available. Choose **Game setting** to restore your own value for an individual setting.

## Training

What your class trainer can teach you now and later, with costs, totals, an ignore list, weapon skills and pet training. It has its own window (`/eui training` or `/wt`), a spellbook tab and an info bar block.

Hunters also get a Pet abilities tab beside it: every pet ability rank with its pet level and training points, what the pet you have out can learn right now, and where to learn the rest, from the pet trainer or by taming a beast that knows it (with the beasts' levels and zones, and a map pin on the nearest one).

## Talent Planner

Plan your own class's talents in a window with three tabs: the trees, a level-by-level guide and your saved plans (one per talent group). Your plan shows on Blizzard's talent page. When you have a free point, a reminder offers "Learn next", and conUI learns only when you click. Plans share as `!EUT1!` strings or chat links. `/eui talents` or a key binding opens the planner. Copy my talents gives you the game’s loadout string for the talent group shown in the planner.

Paste a supported WoW: Forever calculator link in Import build to preview its ranks and save a plan. Use the current Forever calculator for your class and copy its share link after choosing your talents. You can also paste a game loadout string or a conUI plan shared by another player.

## Legacy Planner

Plan your Legacy points without touching them (`/eui legacy`). Copy your current build into a draft, add or remove ranks, and see every change in color next to what you have, with a cost line that warns when the draft needs more points than you own or goes over the season cap. Save drafts as named profiles that all your characters can load, and share them as a string. The Challenges page lists every challenge with progress bars, status chips, a category menu and a search. With the Blizzard UI switch for the Legacy window on Improve, the planner docks beside Blizzard's Legacy window. A Legacy column shows each character's points in Characters. conUI never spends, refunds or commits a point.

## Waypoints

Type `/way 45 63 Goldshire` or `/way Elwynn Forest 41 65`, or Ctrl+right-click on the world map, to set a waypoint. An arrow in conUI's look points the way and shows the distance and arrival time, and pins show on the world map and minimap. Waypoints are kept per character, and the game's own map pin follows the arrow. In dungeons, where the game hides your position, the arrow says so. After you release your spirit, the arrow points to your corpse. `/way paste` takes many /way lines at once, for example from a guide. `/way list` opens the Waypoints window: every waypoint by zone with its distance, a click to point the arrow at one, and an export of them all as /way lines to copy.

## conStar

See the [conStar guide](../../wiki/eldostar.md) for the guide list, step controls, provider choices and window settings.

conUI's own leveling guide, with over 200 community guides for WoW: Forever: leveling routes for every race and faction, class quests, professions, reputation, exploration and collectibles. The guide window sits on your layout's guide spot and shows the step, its tip and its goals. Goals tick by themselves from your quest log, bags, level, reputation and professions; what the game cannot tell you tick with a click. Next, Skip and Undo move through the guide, goals for the way show under each stop, and one waypoint points to the next goal. The Journal's My Adventure has a Guides page to find and start a guide for your character; at the level cap, conStar shows nothing until you start one. Pick Automatic, conStar, RestedXP, Guidelime or Off for the guide spot in setup or on conStar's page. Automatic uses RestedXP when it is installed and on, else conStar; Guidelime is an explicit choice. Only the selected guide uses this spot. Setup explains when a guide needs a reload to take its saved position, and switching guides preserves manual placements. conUI never turns the other guide addon off, and conStar never accepts, turns in or buys anything for you. `/eui eldostar`.

## Bar Snapshots

Saves what is on every action slot, which action bars are on, your macros and your key bindings, and puts them back with one click (`/eui snapshot`). Snapshots are taken at login and logout when something changed. If the game comes up with empty bars or turned your action bars off, conUI offers to restore them. Snapshots can be exported as a string for another character.

## Camp Helper

Makes WoW: Forever camps easy to read (`/eui camp`). Hovering a campfire shows its tier, its slots and the features you have seen around it; hovering a feature shows what its buff gives, whether you have it and for how long, and which class buff blocks it (camp buffs never stack with their class version, such as the Incense Candle and Arcane Intellect). A small camp panel (move it in move mode) lists your camp buffs with timers, the shared one-hour feature cooldown and the tent lockout, and shows only near a fire or while a camp buff is on you. A note comes before Camp Benefits ends. The panel's Announce button posts one line about the camp to /say or /party when you click it. The game has no list of a camp's objects, so the counter shows the features you have hovered.

## Quest Marks

Marks quests that are new in WoW: Forever. A new quest gets a small "New in Forever" tag and a tinted title in the quest window, and is tinted in the quest log and in a quest giver's list. A quest counts as new when its ID is one the original game never used (and, with the Loot Data folder loaded, when that list doesn't have it). Pick the color and tag text, or a style: Teal, Gold "New", Tag only or Subtle. `/eui newquest 12345` tells you about any quest ID.

## Gathering

Remembers every herb, ore vein and chest you gather and shows the nodes as pins on the world map and minimap (`/eui gather`). Finds of the same node close together count as one node, with how often you gathered it and when you last did. Pins can be profession icons or small colored dots; filter by herbs, ore and treasure, keep far nodes on the minimap's edge, and right-click a pin to set a waypoint there or forget the node. Only your own finds are shown.

## Map Notes

A small button at the top right of the world map shows or hides every conUI pin at once: your own notes, rares, waypoints, gathering nodes and instance entrances, and HandyNotes with its plugins when it is installed (`/eui mapnote`, or a key binding). Click it for one tick per group, with how many pins each has on the map you're looking at; Shift-click flips everything. The same ticks sit in the map's own filter menu. Zone and city maps show every group, while continent and world maps keep to transport, instance entrances and your own notes so they stay readable; an Also on continent maps tick per group brings others back there, and city services always stay on zone and city maps. City services adds repair vendors and stable masters to the map and minimap. It uses in-game flight master positions when the game provides them and labels Classic fallback locations in the pin tooltip. Transport Maps handles flight masters when its flight master option is on. Rares from the Loot Guide's data show their level and drops, with Collected marks for mounts, pets, toys and appearances, and hide themselves once you have everything they drop. Alt+right-click on the map adds your own note with a title, a note, an icon and an option to show it on the continent map. Right-click any pin to set a waypoint, put a map link in the chat box, or hide that point. Seven style presets (Standard, Game icons, Quiet dots, Loot icons, Large, Treasure hunter, World map only).

## Rare Alerts

Tells you when a rare creature, a treasure or an event shows up, from what the game itself shows: a marker on the minimap, a nameplate, your target, the creature under your mouse, a party member's target or a yell from a rare you know of. You get one card left of the top center and one sound (a second sound for a rare that drops a mount, pet or toy you don't own yet, and its own sound for treasures and events). Click a rare's card to target it, or a treasure's card to set a waypoint; Shift-click opens the chat box on your group's channel with the name, the place and a map pin link for you to send; Alt-click shows it on the map; right-click or x closes it. A card says Already done when the game tells that your character already did that rare or treasure. Quiet zones and quiet kinds keep Rare Alerts calm where you don't hunt. In combat a short note says the card opens after combat. A tooltip line marks rares and when you saw them this session, the "Rares" data text lists this session's sightings, and the optional Rare History window keeps them beside the card. Optional: a chat line, raid marking on your own click, and a targeting key you press yourself. Nothing is kept after you log out except your settings, the rares you chose to ignore and your quiet zones. Six style presets (Standard, Compact, Minimal, Showcase, Rare hunter, Quiet). `/eui rares`, `/eui rares test`.

## Zone Info

Hover a zone on the world map to see its level range, the Herbalism, Mining, Skinning and Fishing ranges colored by your own skill, its dungeons (with the ones new in Forever marked) and whose territory it is. Hold Shift to list the node types you have found there with Gathering. An optional zone toast shows the same facts when you enter a new zone, in six styles.

## Farming

A farming session bar (`/eui farm`, and a Farming info bar text). It starts on your first loot, or with a click, and counts the time, the gold you loot, the items you loot and their worth (vendor price, your saved auction prices, or the higher of both) and the XP you gain, each also per hour. Money from merchants, mail, trades, the auction house, the bank and quest rewards is not counted. The timer pauses while you are away. Stopping saves the session under the zone, and the tooltip shows your best gold per hour there and the most valuable items of the session. An optional gold goal gives a note and a sound.

## Camera Situations

The camera zooms to your own distance for each situation: talking to an NPC, in combat, mounted or on a flight, indoors, in a city or inn, and out in the world. The first situation that applies wins, in that order; when none applies, the camera goes back to the distance you had. Only the camera distance changes. Five style presets (Standard, Cinematic, Overview, Indoors only, Talk). Off by default; turn it on under Quality of Life. `/eui cam` shows the situation and distance right now.

## Finder

One search box (`/eui go`, or a key you choose) for game panels, conUI settings, mounts, toys, bag items, macros, places and conUI commands, with pins and recent results. Using a mount, toy, item or macro is always your own click or Enter, and never in combat.

## Fishing

Turn on fishing mode and the key you choose casts Fishing, then loots the bobber while it is out. Each press performs one action. A small bar has Cast, Lure (your best lure) and Swap (pole or weapons back). An optional louder splash makes the bite easy to hear, and the game's sound settings come back afterwards. The Catch log keeps readable catches by zone and spot and Fishing skill-ups, including when you fish through the game's own controls with fishing mode paused. Fishing mode tracks catches per hour for its own session and saves your last 20 sessions per character when you log out, reload or reset the count (pauses over 2 minutes left out), which the Loot Guide's Gold farming uses for your casts per hour. Clams open by themselves with the Loot module's Open containers, and fish you don't want stays in the bobber with Never loot. `/eui fish`.

## Hardcore

On Hardcore characters only: a log of the deaths the game announces, death alert cards, and after your own death a card with a one-click "Tell the guild". It warns before you attack or help a PvP-flagged target and when you get flagged, and Self-Found characters get reminders at the mailbox, auction house and trade window. `/eui deaths`.

The Death Log also summarizes zones, ten-level bands and causes with the same filters as the list. Near my level keeps deaths within three levels of your character. An optional zone notice summarizes matching deaths already in your log.

## Split Timer

A small leveling timer shows your time on this level and the difference to your best: your best per level, your personal best or a character you pick. Each level-up shows that level's time against the best, and the Characters window gets a Splits tab to compare characters. It uses only your level log and /played.

## Flight Games

While you fly a flight path, a small Games box shows how long the flight has left and your last six games; a click opens 48 games in four groups, played with the keys or the mouse. "Don't show on flights" on the box turns it off.

- **Arcade:** Gnome Dash (ten scrolling courses, with a gnome who grows into a dwarf after a mushroom), Snake, Murloc Crossing (hop a murloc over the road and the river), Candle Mine (pick up candles while bats hunt you), Air Hockey, Rune Stack (falling shapes that fill rows), Gryphon Raid, Whack-a-Gnoll, Fishing Reflex, Don't Stand in the Fire, Defend the Flight Master (build archers, bombardiers and frost casters beside the road and hold out for fifteen waves), Gryphon Glide, Kodo Run (jump and duck across the Barrens), Elemental Storm (break drifting elementals with your ship), Loot Catch (catch the loot by quality, let the bombs fall), Mana Bubbles (shoot and pop bubbles of one color) and Brick Breaker.
- **Puzzles:** Crest Match (swap class crests into lines of three), Coin Merge, Mines, Rune Memory, Light the Braziers, Sliding Map (the pieces of a zone map), Rune Sudoku, Picture Logic, Pairs, Icon Mahjong, Dwarven Crates, Ley Lines (join each pair of runes and fill every cell), Caravan Jam (slide the carts until the kodo cart can leave, with the fewest moves shown), Peg Runes (the cross and the triangle) and Word Hunt (words of the game's world in English). Every board has an answer.
- **Cards, dice and board:** Solitaire, Dice Duel, Five Dice (the Scandinavian score card), and Chess, Four in a Row, Reversi, Checkers, Sea Battle, Five Stones, Stone Pits, Mill and Fence the Pens against the other faction on several levels. Your pieces and banners use your faction's colors.
- **Words and quiz:** WoW Trivia asks from more than 1,300 questions about the world of the original game, in rounds of 10 or 25, as sudden death or as a daily round that is the same for everyone on a date. Daily Word hides a five-letter word in English. Which Spell? shows a class spell's icon, and Where Is It? asks you to find a zone or a city on the continent map.

Each game lies on its own table (green felt for cards and board games, wood for quizzes, stone for puzzles, a night sky for arcade games). Over the board you see the round's time and your games, wins and best streak in that game; Solitaire, Chess, Dwarven Crates, Caravan Jam, Peg Runes and Icon Mahjong have footer buttons for undo, hints and starting over. A game you leave waits for your next flight and comes back paused. The window lets every key it does not use go on to the game. Each game and level keeps your best score for the whole account. Combat pauses and closes the games, and landing closes them unless you turn that off. The art is the game's own icons, maps and creature models with bursts and sparks, and your character dances at a new best. The Games box appears on flights by default. A saved choice to turn it off stays off. /eui games or /eui fg opens the games any time.

## Transport Maps

`/way nearest flight` places a waypoint at the closest flight master for your faction or a neutral flight master on the current continent.

The world map shows flight masters, boats, zeppelins, the tram and fixed portals for your side, each kind with its own shape and color. Flight masters and their "not found yet" state come from the game; where each one flies is learned when you open its flight map, and learned flight times show in the tooltip. Right-click a stop to set a waypoint. The Routes tab lists the stops of a zone, where each goes and what arrives there. Taking a flight is always your own click at the flight master.

## Mage Travel

For mages, one button opens a list of the teleports and portals you know, with how many runes of each kind are in your bags. Click a row to cast that spell; the list closes after the cast if you like and hides in combat. Five style presets (Standard, Small, Large, Quiet and Out of combat) set its look, and it can show only in combat, out of combat, on mouse over or in a group. It is off until you turn it on.

## NPC Dialog

Quest and gossip NPCs talk in a large, readable view: keys 1 to 9 pick a choice, Space shows the whole text and then goes on, R shows rewards and Esc leaves. It never accepts, completes or picks anything for you; a page with several rewards waits for your pick. In combat and for special frames the game's own window is used.
