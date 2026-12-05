# EldoUI_LootData

Loot tables, drop chances, creatures, spawn camps, instances and quests for
conUI's Loot Guide, as a separate load-on-demand addon folder.

**Licence: GPL-3.0-or-later** (see `LICENSE`). This folder is derived from
[CMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0). The
pet abilities of tameable beasts (`LD.tameSpells`) come from the client
table CreatureSpellData of World of Warcraft Classic Era (Blizzard's data,
build 1.15.9.70576, read from wago.tools), not from classic-db. The rest of
conUI is Apache-2.0 and does not include this data; a release zip that
ships both folders side by side is an aggregate (GPLv3 section 5).

- Source: cmangos/classic-db, commit `ec4f596146be6467ea93c57397858e329e2db852` (2026-09-22)
- Generator: `tools/lootdata/generate.py` in the conUI repository
  (<https://github.com/con1338/conUI>). The corresponding source of this
  data is the folder `tools/lootdata/` together with `tools/forever/wago.py`
  (it fetches the client table) and that table itself: the code (Python and
  shell) is Apache-2.0, our own code; the hand-kept inputs in
  `tools/lootdata/overrides/*.json` are GPL-3.0-or-later like this folder.
  Regenerate in two steps, from a clean classic-db checkout at the commit
  above (tool: MariaDB 10.11, built and checked with 10.11.14 from Ubuntu
  24.04; `tools/lootdata/README.md` has the details). The first step needs
  the network to wago.tools for CreatureSpellData, or the table as a CSV
  file with `LOOTDATA_CLIENT_CSV=<folder>`:

  ```sh
  tools/lootdata/build_db.sh <classic-db checkout> <snapshot folder>
  python3 tools/lootdata/generate.py --db <snapshot folder>
  ```

- The original data and its generator are by Eldodeldo (EldoUI); conUI
  rebuilt the generator so that it writes the same files byte for byte,
  except the first line of each file, which names the generator.
- Values are Classic-era emulator values. **WoW: Forever may differ.**
- Blizzard owns World of Warcraft and its names; classic-db's own copyright
  note (`COPYRIGHT.md` in that repository) applies to the game content.

## Contents

| File | What |
|---|---|
| `Core.lua` | the global table, version, commit and counts |
| `Items.lua` | item records (name, quality, slot, levels, class/race limits, stats, weapon damage, set) |
| `Creatures.lua` | creatures (name, levels, rank, instance, model), their own drops, quest objects and chests |
| `Instances.lua` | dungeons and raids: bosses in order with loot, trash drops, quests; wing groups |
| `World.lua` | world drops with level bands, open-world rares and named mobs |
| `Quests.lua` | dungeon quests and item-reward quests with chains, objectives, starters, enders and rewards |
| `Journey.lua` | every other quest a player can pick up: level, side, class, zone, giver, ender, chain, and recorded item requirements |
| `Spawns.lua` | spawn camps in world coordinates (zone resolved in game) |
| `Sources.lua` | per item: where it drops (best chances first), quest rewards, world drop, vendor, craft and token flags |
| `Vendors.lua` | vendors of kept items (reputation and honor gear, recipes) and vendor prices |
| `Recipes.lua` | craft spells (result, reagents, skill, recipe items) and the trainers that teach them |
| `Events.lua` | world events (Classic schedule) with their vendors, quests and mobs; content phases and role notes |
| `Attunements.lua` | attunements and keys: goals, every quest each needs in stage order, class quest chains |
| `Services.lua` | city services: trainers, weapon masters, bankers, auctioneers, flight masters, innkeepers, repair vendors and stable masters with their spawns (Map Notes) |
| `Routes.lua` | dungeon packs (grouped spawns, patrol paths, bosses) and one suggested route per dungeon |
| `Locale/deDE.lua` | German item, creature, object and quest names and quest objective texts (loaded only on a German client) |
| `Locale/zhCN.lua` | Simplified Chinese item, creature and object names (loaded only on a Simplified Chinese client) |

Quest texts by language: English and German have quest names and objective
texts. There are no Simplified Chinese quest names or texts yet: the source
has them, but its Chinese quest file does not load (a known load error,
`KNOWN_LOCALE_ERRORS` in `tools/lootdata/build_db.sh`); they come in a later
update. So on a Simplified Chinese client a quest shows the game's own title
once the game knows that quest, and the English name and objectives
otherwise. Every other language uses the game's own titles and the English
data.

All files fill one global table, `EldoUI_LootData` (`version`, `format`,
`commit`, `build`). The record formats are documented in
`tools/lootdata/README.md`. The folder is loaded on demand by the Loot Guide
(out of combat, a few seconds after login or on first use); nothing in it
runs code beyond filling tables, and it has no saved variables.
