# overrides/

Die handgepflegten Eingaben der Loot-Daten-Generatoren (`tools/lootdata/gen/`), als JSON. Jede Datei wird gegen
ein kleines Schema geprüft (`gen/overrides.py`: erlaubte Schlüssel, Typen, Listen, `true`/`false`); ein Tippfehler,
ein falscher Typ oder ein Widerspruch in der Datei selbst bricht `generate.py` mit Exit-Code 2 ab und nennt die Datei
und die Stelle. Passt ein Eintrag nicht mehr zur Momentaufnahme, gibt es eine `WARNING` (Exit-Code 1).

| Datei | Inhalt |
|---|---|
| `notes.json` | `itemNotes` (→ `LD.itemNotes`) und `roleNotes` (→ `LD.roleNotes` in `Events.lua`), wörtlich aus EldoUIs `Items.lua`/`Events.lua` (`extract.py`) |
| `instances.json` | was `gen/instances.py` nicht ableiten kann (`extract.py`, danach eingegrenzt): je Instanz `name`, `map`, `kind`, `min`, `max`, `size`, `status`, `aliases`, `area`, `parent`, `phase`, die Bosse in ihrer Reihenfolge (`npc`, `also`, `object`, `rare`; ohne Loot) und `quests` (nur die Quests, die die Zonenregel nicht dorthin stellt: 229); `instanceOrder`; `groups` (`name`, `aliases`, `wings`, `quests`); `trashWing` (benannte Ausnahme der Flügelregel des Trashs, mit `instance` und `why`). Widersprüche (Reihenfolge, Flügel und `parent`, doppelte Aliase oder Quests, ein Gebiet zweier Instanzen ohne gemeinsame Gruppe) sind Exit-Code 2; eine Karte, ein Boss, ein Objekt, eine Quest, die fehlt, ein Hand-Eintrag, den die Regel schon gibt, ein Boss mit Loot, den keine Instanz nennt, eine `WARNING` |
| `attunements.json` | die Zugangsziele `attunes` (je `kind`, `group`, `side`, `instance`, `minLevel`, `maxLevel`, optional `goalQuests`, `goalItems`, `reputation` {`faction`, `standing`}, `links`, `flags`; `doorQuest` leitet `gen/attunements.py` ab), `attuneOrder`, `attuneForever` (aus `Attunements.lua` gezogen) und `notClassChain` (benannte Ausnahmen der Kettenregel, je erste Quest mit `why`, von Hand). `attuneOrder` passt nicht zu `attunes` oder ein `links`-Ziel fehlt: Exit-Code 2; Zielquest, -item, Instanz oder Fraktion fehlt, `notClassChain` nicht mehr nötig: `WARNING` |
| `phases.json` | `phases` (Nummer → `name`, `note`), `phaseByFaction`, `phaseHonor`, `eventPhase` (Event → Phase), aus `Events.lua` gezogen. Eine Phase, die `phases` nicht hat: Exit-Code 2; ein Event, das `LD.events` nicht führt, eine Fraktion, die classic-db nicht nennt: `WARNING` |
| `events.json` | benannte Ausnahmen von `gen/events.py`: `name` je Event mit `name` (was geschrieben wird), `snapshotName` (der Name nach der Regel, als die Ausnahme entstand) und `why`; eine `WARNING` bei einem anderen Namen nach der Regel oder wenn das Event nicht mehr in `LD.events` steht |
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
