# overrides/

Die handgepflegten Eingaben der Loot-Daten-Generatoren (`tools/lootdata/gen/`), als JSON. Jede Datei wird gegen
ein kleines Schema geprüft (`gen/overrides.py`: erlaubte Schlüssel, Typen); ein Tippfehler oder ein falscher Typ
bricht `generate.py` mit Exit-Code 2 ab und nennt die Datei und die Stelle.

| Datei | Inhalt |
|---|---|
| `notes.json` | `itemNotes` (→ `LD.itemNotes`) und `roleNotes` (später `Events.lua`), wörtlich aus EldoUIs `Items.lua`/`Events.lua` (`extract.py`) |
| `creatures.json` | benannte Ausnahmen: `spawnCount` je Kreatur mit `count` (was geschrieben wird), `snapshotCount` (was classic-db sagte, als die Ausnahme entstand) und `why` |
| `version.json` | `LD.version`, `attuneVersion` und der classic-db-Commit, für den sie gelten (BAUPLAN, Entscheidungen 6) |

**Lizenz:** Diese JSON-Dateien sind Daten und Teil der „corresponding source“ von `EldoUI_LootData/`. Sie stehen
unter **GPL-3.0-or-later** wie die Daten selbst (Text: [`EldoUI_LootData/LICENSE`](../../../EldoUI_LootData/LICENSE));
`notes.json` ist zudem wörtlich aus EldoUIs GPL-Dateien übernommen. Der Code daneben (`extract.py`) und in
`tools/lootdata/` ist Apache-2.0.
