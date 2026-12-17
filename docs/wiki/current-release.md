# Current release

<!-- eldoui:release-docs 0.7.4003 -->

EldoUI **0.7.4003**, 2026-12-02: the EldoUI release conUI is built on. conUI's own changes since then
(0.7.4003-p1 and 0.7.5, which has conUI's own version numbers) are in the [CHANGELOG](../../CHANGELOG.md).

[Download this version](https://github.com/con1338/conUI/releases) · [All changes](https://github.com/Eldodeldo/EldoUI/blob/v0.7.4003/CHANGELOG.md) · [Updating](updating.md)

These notes describe this version. Migration guides keep the version numbers of the updates they explain.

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
- With safe colors and shape marks enabled, conUI's bags and personal bank use a circle for Uncommon, a square for Rare, and a triangle for Epic when a slot has room.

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

- conStar can check an item's own cooldown when you have it on an action button.
- The Talent Planner previews supported WoW: Forever builds from current calculator links.
- My Adventure compares your recorded dungeon XP with your recent XP outside instances and shows a typical run in the trip plan.
- conStar supports countdowns in guides and keeps item removal and quest abandonment checked off once completed.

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

- conUI can leave player, target, and focus cast bars to Quartz while keeping its other unit frames.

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
