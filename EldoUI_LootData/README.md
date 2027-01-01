# EldoUI_LootData

Loot tables, drop chances, creatures, spawn camps, instances, quests and the
gold farm data for conUI's Loot Guide, as a separate load-on-demand addon
folder.

**Licence: GPL-3.0-or-later** (see `LICENSE`). This folder is derived from
[CMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0). The
pet abilities of tameable beasts (`LD.tameSpells`) come from the client
table CreatureSpellData, and how each side sees a creature in `Gold.lua`
(`LD.goldMobs`) from the client table FactionTemplate and the zone of a
fishing area (`LD.goldFish`) from the client table AreaTable, all of World of
Warcraft Classic Era (Blizzard's data, build 1.15.9.70576, read from
wago.tools), not from classic-db. Only values derived from them are in this
folder, not the tables. The rest of
conUI is Apache-2.0 and does not include this data; a release zip that
ships both folders side by side is an aggregate (GPLv3 section 5).

- Source: cmangos/classic-db, commit `c68b2b7a3a97381fc28310549fcd1949fffc32a9` (2026-12-26),
  data version `con-9`
- Generator: `tools/lootdata/generate.py` in the conUI repository
  (<https://github.com/con1338/conUI>). The corresponding source of this
  data is the folder `tools/lootdata/` together with `tools/forever/wago.py`
  (it fetches the client tables) and those tables themselves: the code (Python and
  shell) is Apache-2.0, our own code; the hand-kept inputs in
  `tools/lootdata/overrides/*.json` are GPL-3.0-or-later like this folder.
  Regenerate in two steps, from a clean classic-db checkout at the commit
  above (tool: MariaDB 10.11, built and checked with 10.11.14 from Ubuntu
  24.04; `tools/lootdata/README.md` has the details). The first step needs
  the network to wago.tools for CreatureSpellData, FactionTemplate and AreaTable, or
  the tables as CSV files with `LOOTDATA_CLIENT_CSV=<folder>`:

  ```sh
  tools/lootdata/build_db.sh <classic-db checkout> <snapshot folder>
  python3 tools/lootdata/generate.py --db <snapshot folder>
  ```

- The original data and its generator are by Eldodeldo (EldoUI); conUI
  rebuilt the generator so that it wrote the same files byte for byte,
  except the first line of each file, which names the generator. Since
  record format 2 (`LD.format = 2`, version `con-1`) the files leave out
  the fields and tables nothing read and the Simplified Chinese names;
  `tools/lootdata/README.md` lists what went. Since `con-2` they come from
  a newer classic-db commit (be949c5 instead of ec4f596, the commit
  EldoUI's files named), and Engineering devices no longer count as
  farming spots. `con-3` adds `Gold.lua` at the same commit and changes no
  other file but `Core.lua` (the count), `Locale/deDE.lua` (the names of
  its new creatures) and the `.toc`; `con-4` adds the chances of each drop
  and of any loot to `Gold.lua`, `con-5` the fishing areas (`LD.goldFish`),
  both changing no other file but `Core.lua` and the `.toc`; `con-6` comes
  from classic-db 0be6987, whose two new updates (quest scripts, a creature
  text) change no record, so no file changes but the first line of each
  file, `Core.lua` (`LD.version`, `LD.commit`, `LD.build`) and the `.toc`;
  `attuneVersion` stays `con-2-be949c5`, the attunement
  data is the same. `con-7` comes from classic-db 9f8848e (Stratholme's
  undead packs as spawn groups, new and moved spawns, one item, one
  quest); since then the route packs and the gold farm data count the
  spawns that spawn groups fill by the core's rules (MinCount, MaxCount),
  which also adds packs EldoUI's file lacked (Stockade, Sunken
  Temple, three bosses), and the gold farm data leaves out spawns only a
  script or an event calls (`spawnMask` 0, a world state expression);
  `attuneVersion` still `con-2-be949c5`. `con-8` adds to `Gold.lua` what
  one open of each kind of vein brings (`LD.goldMine`) and how often the
  vein places of each 200-yard cell hold a vein by their pools, in all
  and by kind (`LD.goldMineFill`, `LD.goldMineKinds`), for the mining
  routes, same commit, changing no other file but `Core.lua` and the
  `.toc`. `con-9` comes from classic-db c68b2b7, three commits that change
  only its installer and its release scripts: no record changes, as with
  `con-6`. Its dungeon levels in `Instances.lua` are those of WoW:
  Forever's own group finder (`tools/lootdata/overrides/instances.json`).
- Values are Classic-era emulator values. **WoW: Forever may differ.**
- Blizzard owns World of Warcraft and its names; classic-db's own copyright
  note (`COPYRIGHT.md` in that repository) applies to the game content.

## Contents

| File | What |
|---|---|
| `Core.lua` | the global table, version, record format, commit and counts |
| `Items.lua` | item records (name, quality, slot, levels, class/race limits, stats, weapon damage, set, flags, quest, reputation, honor rank, craft taught) |
| `Creatures.lua` | creatures (name, levels, rank, instance, model, pet family), their own drops, the pet abilities of tameable beasts, quest objects and chests (names) |
| `Instances.lua` | dungeons and raids: bosses in order with loot, trash drops, quests; wing groups |
| `World.lua` | world drops with level bands, open-world rares and named mobs |
| `Quests.lua` | dungeon quests and item-reward quests with chains, objectives, starters, enders and rewards |
| `Journey.lua` | every other quest a player can pick up: level, side, class, zone, giver, ender, chain, and recorded item requirements |
| `Spawns.lua` | spawn camps in world coordinates (zone resolved in game) |
| `Sources.lua` | per item: where it drops (best chances first), quest rewards, world drop, vendor, craft and token flags |
| `Vendors.lua` | vendors of kept items (reputation and honor gear, recipes) and vendor prices |
| `Recipes.lua` | craft spells (result, reagents, skill, recipe items) and the trainers that teach them |
| `Events.lua` | world events with their vendors, quests and mobs |
| `Attunements.lua` | attunements and keys: goals, every quest each needs in stage order, class quest chains |
| `Services.lua` | city services: trainers, weapon masters, bankers, auctioneers, flight masters, innkeepers, repair vendors and stable masters with their spawns (Map Notes) |
| `Routes.lua` | dungeon packs (grouped spawns, patrol paths, bosses) and one suggested route per dungeon |
| `Gold.lua` | the gold farm guide (`LD.goldFormat = 1`): for 2 843 creatures one side or the other can attack (no rares, bosses of rank 3, creatures with NPC flags, critters or guards; nothing that only lives during an event), coins, the largest camp (copies expected there, respawn, walk), how Horde and Alliance see them and every drop as expected copies per kill, world drops lumped by quality, armor or weapon, binding and disenchant band; sell price, quality, item level, kind and binding of 5 155 items; names and spawns of the 896 creatures `Creatures.lua` lacks; the chance of each drop and of any loot (since `con-4`); what one catch brings in each of 129 fishing areas of the open world, with the fishing skill the area needs, and the 79 items only fishing gives (since `con-5`); what one open of each of 21 kinds of vein brings, with the opens the core gives a vein, the 12 items only veins give and how often the 3 182 vein places of the open world hold a vein by their pools, in 1 380 cells of 200 yards, in all and by kind (since `con-8`). 1 062 KB. The guide (`EldoUI/Modules/LootGuide/Gold.lua`) prices them with your own auction scans only |
| `Locale/deDE.lua` | German item, creature (also those of `Gold.lua`), object and quest names and quest objective texts (loaded only on a German client) |

Languages: English (the data) and German (`Locale/deDE.lua`: item,
creature, object and quest names and quest objective texts). Every other
client language shows the English names of the data, and a quest the
game's own title once the game knows that quest.

All files fill one global table, `EldoUI_LootData` (`version`, `format`,
`commit`, `build`). The record formats are documented in
`tools/lootdata/README.md`; the Loot Guide reads format 2 only (an older
folder shows as "needs an update"), and the gold farm guide reads
`goldFormat` 1 only. The 17 files take 4.8 MB on disk. Gold.lua alone
loads in about 7-8 ms into 1.7 MB of Lua memory; the whole folder went from
48 to 61-74 ms and from 9.1 to 10.9 MB (Lua 5.1 in a container, best of
three; the times depend on the machine, the ratio counts). The folder is loaded on demand by the Loot Guide
(out of combat, a few seconds after login or on first use); nothing in it
runs code beyond filling tables, and it has no saved variables.
