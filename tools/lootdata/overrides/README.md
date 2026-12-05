# overrides/

Die handgepflegten Eingaben der Loot-Daten-Generatoren (`tools/lootdata/gen/`), als JSON. Jede Datei wird gegen
ein kleines Schema geprüft (`gen/overrides.py`: erlaubte Schlüssel, Typen, Listen, `true`/`false`, bei Feldern mit
festem Wertebereich die erlaubten Werte: `instances.json` `kind` und `status`, `attunements.json` `kind`, `group`,
`side`, `flags`); ein Tippfehler,
ein falscher Typ oder ein Widerspruch in der Datei selbst bricht `generate.py` mit Exit-Code 2 ab und nennt die Datei
und die Stelle. Passt ein Eintrag nicht mehr zur Momentaufnahme, gibt es eine `WARNING` (Exit-Code 1).

| Datei | Inhalt |
|---|---|
| `notes.json` | `itemNotes` (→ `LD.itemNotes`), wörtlich aus EldoUIs `Items.lua` (`extract.py`; die `roleNotes` für `Events.lua` fielen mit format 2 weg, niemand las sie) |
| `instances.json` | was `gen/instances.py` nicht ableiten kann (`extract.py`, danach eingegrenzt): je Instanz `name`, `map`, `kind`, `min`, `max`, `size`, `status`, `aliases`, `area` (nur für die Zonenregel der Quests; seit format 2 nicht mehr in `Instances.lua`), `parent`, die Bosse in ihrer Reihenfolge (`npc`, `also`, `object`, `rare`; ohne Loot) und `quests` (nur die Quests, die die Zonenregel nicht dorthin stellt: 229); `instanceOrder`; `groups` (`name`, `aliases`, `wings`, `quests`). Widersprüche (Reihenfolge, Flügel und `parent`, doppelte Aliase oder Quests, ein Gebiet zweier Instanzen ohne gemeinsame Gruppe) sind Exit-Code 2; eine Karte, ein Boss, ein Objekt, eine Quest, die fehlt, ein Hand-Eintrag, den die Regel schon gibt, ein Boss mit Loot, den keine Instanz nennt, eine `WARNING` |
| `attunements.json` | die Zugangsziele `attunes` (je `kind`, `group`, `side`, `instance`, `minLevel`, `maxLevel`, optional `goalQuests`, `goalItems`, `reputation` {`faction`, `standing`}, `links`, `flags`; `doorQuest` leitet `gen/attunements.py` ab), `attuneOrder`, `attuneForever` (aus `Attunements.lua` gezogen) und `notClassChain` (benannte Ausnahmen der Kettenregel, je erste Quest mit `why`, von Hand). `attuneOrder` passt nicht zu `attunes` oder ein `links`-Ziel fehlt: Exit-Code 2; Zielquest, -item, Instanz oder Fraktion fehlt, `notClassChain` nicht mehr nötig: `WARNING` |
| `quests.json` | benannte Ausnahmen von `gen/quests.py`: `toQuests` und `toJourney` (Quests, die gegen die Regel in `LD.quests` bzw. `LD.journey` stehen) und `notQuestByItem` (Items, die `LD.questByItem` gegen die Regel nicht führt), je mit `why`; eine Ausnahme, die die Regel nicht mehr braucht, ist eine `WARNING` |
| `world.json` | benannte Ausnahmen von `gen/world.py`: `notWorldDrop` (Items, die die Regel zu Weltdrops macht, EldoUI aber nicht in `LD.worldDrops` führt), je mit `why`; eine Ausnahme, die die Regel nicht mehr braucht, ist eine `WARNING` |
| `spawns.json` | benannte Ausnahme von `gen/spawns.py`: `spawnsOf` je Kreatur ohne eigenen Spawn mit `npc` (die Kreatur, deren Spawns sie bekommt) und `why`; eine `WARNING`, sobald sie eigene Spawns hat, nicht mehr in `LD.mobs` steht oder die andere keinen Spawn mehr hat |
| `services.json` | benannte Ausnahme von `gen/services.py`: `name` je Kreatur mit `name` (was geschrieben wird), `snapshotName` (der Name in classic-db, als die Ausnahme entstand) und `why`; eine `WARNING` bei einem anderen Namen in der Momentaufnahme oder wenn die Kreatur in keiner der beiden Tabellen mehr steht |
| `names_de.json` | benannte Korrekturen von `gen/locale.py`: je Block (`items`, `mobs`, `objects`, `quests`) `{id: {name, classicdb, why}}`, der deutsche Name statt des kaputten Textes aus classic-db; `classicdb` ist der Text in classic-db, als die Korrektur entstand. Eine `WARNING`, wenn classic-db etwas anderes hat oder die englischen Dateien die ID nicht mehr führen |
| `version.json` | `LD.version` („con-<n>“), `attuneVersion` („con-<n>-<commit>“) und der classic-db-Commit, für den sie gelten (BAUPLAN, Entscheidungen 6) |

Mit format 2 fielen weg: `phases.json` (Inhaltsphasen, `phaseByFaction`, `phaseHonor`, die Phase je Event und Instanz)
und `creatures.json` (spawnCount von Balnazzar): Sie fütterten nur Felder, die kein Leser nutzte.

**Lizenz:** Diese JSON-Dateien sind Daten und Teil der „corresponding source“ von `EldoUI_LootData/`. Sie stehen
unter **GPL-3.0-or-later** wie die Daten selbst (Text: [`EldoUI_LootData/LICENSE`](../../../EldoUI_LootData/LICENSE));
`notes.json` ist zudem wörtlich aus EldoUIs GPL-Dateien übernommen. Der Code daneben (`extract.py`) und in
`tools/lootdata/` ist Apache-2.0.
