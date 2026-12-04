# overrides/

Die handgepflegten Eingaben der Loot-Daten-Generatoren (`tools/lootdata/gen/`), als JSON. Jede Datei wird gegen
ein kleines Schema geprüft (`gen/overrides.py`: erlaubte Schlüssel, Typen); ein Tippfehler oder ein falscher Typ
bricht `generate.py` mit Exit-Code 2 ab und nennt die Datei und die Stelle.

| Datei | Inhalt |
|---|---|
| `notes.json` | `itemNotes` (→ `LD.itemNotes`) und `roleNotes` (später `Events.lua`), wörtlich aus EldoUIs `Items.lua`/`Events.lua` (`extract.py`) |
| `creatures.json` | benannte Ausnahmen: `spawnCount` je Kreatur mit `count` (was geschrieben wird), `snapshotCount` (was classic-db sagte, als die Ausnahme entstand) und `why` |
| `quests.json` | benannte Ausnahmen von `gen/quests.py`: `toQuests` und `toJourney` (Quests, die gegen die Regel in `LD.quests` bzw. `LD.journey` stehen) und `notQuestByItem` (Items, die `LD.questByItem` gegen die Regel nicht führt), je mit `why`; eine Ausnahme, die die Regel nicht mehr braucht, ist eine `WARNING` |
| `world.json` | benannte Ausnahmen von `gen/world.py`: `notWorldDrop` (Items, die die Regel zu Weltdrops macht, EldoUI aber nicht in `LD.worldDrops` führt), je mit `why`; eine Ausnahme, die die Regel nicht mehr braucht, ist eine `WARNING` |
| `spawns.json` | benannte Ausnahme von `gen/spawns.py`: `spawnsOf` je Kreatur ohne eigenen Spawn mit `npc` (die Kreatur, deren Spawns sie bekommt) und `why`; eine `WARNING`, sobald sie eigene Spawns hat, nicht mehr in `LD.mobs` steht oder die andere keinen Spawn mehr hat |
| `services.json` | benannte Ausnahme von `gen/services.py`: `name` je Kreatur mit `name` (was geschrieben wird), `snapshotName` (der Name in classic-db, als die Ausnahme entstand) und `why`; eine `WARNING` bei einem anderen Namen in der Momentaufnahme oder wenn die Kreatur in keiner der beiden Tabellen mehr steht |
| `version.json` | `LD.version`, `attuneVersion` und der classic-db-Commit, für den sie gelten (BAUPLAN, Entscheidungen 6) |

**Lizenz:** Diese JSON-Dateien sind Daten und Teil der „corresponding source“ von `EldoUI_LootData/`. Sie stehen
unter **GPL-3.0-or-later** wie die Daten selbst (Text: [`EldoUI_LootData/LICENSE`](../../../EldoUI_LootData/LICENSE));
`notes.json` ist zudem wörtlich aus EldoUIs GPL-Dateien übernommen. Der Code daneben (`extract.py`) und in
`tools/lootdata/` ist Apache-2.0.
