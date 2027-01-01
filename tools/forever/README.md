# Forever-Wächter

Was ändert ein neuer WoW: Forever-Build, und betrifft es conUI? Der Versionswächter (`tools/ci/watch_versions.py`)
meldet nur eine neue Interface-Nummer. Die meisten Builds behalten sie aber: Von 1.60.1.70245 bis 1.60.1.71139 waren
es 18 Builds, alle mit Interface 16001. Trotzdem ändern sie Items, Quests, Zauber und Blizzards eigenen
Interface-Code. Bisher kamen die Anpassungen daran mit der nächsten EldoUI-Version. Dieser Wächter ist der erste
Schritt, das selbst zu sehen (Stufe 1 auf dem Weg, unabhängig von EldoUI zu werden).

```sh
python3 tools/forever/watch_forever.py                                    # neuester Build gegen den davor
python3 tools/forever/watch_forever.py --from 1.60.1.70938 --to 1.60.1.71139
python3 tools/forever/watch_forever.py --cache /tmp/wago                  # Downloads für den nächsten Lauf behalten
python3 tools/forever/test_watch_forever.py                               # Tests, ohne Netz
```

Läuft täglich mit dem Versionswächter (`.github/workflows/watch.yml`) und legt für jeden neuen Build ein Issue mit
dem Label **Forever-Build** an. Vor dem ersten Issue gelten Builds bis zu dem, aus dem conUIs Daten stammen
(`Client tables of WoW: Forever 1.60.1.71346` in den Dateiköpfen), als bekannt; danach zählt nur noch das zuletzt
gemeldete Build, auch wenn die Daten später aus einem neueren Build kommen. Pro Lauf höchstens drei Builds, der
älteste zuerst. Liefert wago.tools eine Tabelle oder Datei nicht, bricht der Lauf ab (rot), bevor er das Issue
anlegt, und es folgt kein späterer Build: Keiner bleibt ohne Issue oder mit Lücken. Eine Datei, die sich nicht
lesen lässt, steht im Issue unter „Nicht vollständig gelesen“; ihre Einträge zählen dann weder als neu noch als weg.

## Woher die Daten kommen

[wago.tools](https://wago.tools) hält jeden Build des Produkts `wowf` mit allen Dateien, ohne Konto und ohne
Schlüssel (`wago.py`):

| Was | Woher |
|---|---|
| Builds | `/api/builds`, Produkt `wowf` |
| Welche Dateien sich geändert haben | `/builds-diff?from=…&to=…` (25 Dateien je Seite; ein normaler Build hat 2 bis 60 Seiten) |
| Clienttabellen (DB2) | `/db2/<Tabelle>/csv?build=…` |
| Einzelne Dateien (Lua, XML) | `/api/casc/<FileDataID>?version=…` |

Ein Lauf über einen Build braucht 15 bis 250 Anfragen und 10 Sekunden bis 3 Minuten; ändert der Build eine Tabelle,
aus der `generate.py` liest, kommen die Tabellen der betroffenen Generatoren dazu (alle elf zusammen rund 9 MB).
Zwischen zwei Anfragen
wartet er 0,3 Sekunden. Den Test-Client von Forever führt wago.tools nicht. Ihn meldet weiter nur der
Versionswächter.

## Was verglichen wird

1. **Clienttabellen**: die Tabellen, aus denen conUIs Daten stammen (`TABLES` in `watch_forever.py`): ItemSparse,
   Item, ItemSet, ItemLimitCategory, QuestV2, QuestLine, QuestLineXQuest, Faction, FactionTemplate, Map,
   DungeonEncounter, AreaTable, UiMap, WorldMapOverlay, TaxiNodes, SpellName, Spell, SpellReagents, SpellEffect,
   GlobalStrings. Zeilen werden über die ID verglichen (GlobalStrings über den Namen), Spalten über ihren Namen.
   Andere geänderte Tabellen stehen nur mit Namen im Issue.
2. **Unsere Daten**: Welche geänderten Zeilen in conUIs Datendateien vorkommen, liest `refs.py` aus den Dateien
   (`DATA`), z. B. Item-IDs aus `EldoUI_LootData/Items.lua` und `EldoUI/Data/ItemOverlay.lua`. Zauber zählen auch,
   wenn der Talentplaner (`EldoUI/Modules/Talents/Calc/ForeverData.lua`) oder die Kampfsimulation
   (`EldoUI_LootSim/Data.lua`) sie nennt. Eine `SpellEffect`-Zeile gehört über ihre `SpellID` zu unseren Daten,
   aber nur über diese beiden Dateien: Die Trainer-Listen nennen auch Zauber, führen aber keine Werte. So meldet der
   Wächter Werte, die sich nur dort ändern; die Beschreibung (`Spell`) bleibt dann oft gleich, weil sie Platzhalter
   wie `$s2%` enthält (1.60.1.71346: Lone Wolf 20 → 15 %, Hemorrhage 100 → 145 % Waffenschaden).
3. **API-Dokumentation** (`Blizzard_APIDocumentationGenerated`): Funktionen, Events, Enums, Strukturen,
   Konstanten und Widget-Methoden, die neu, anders oder weg sind (`apidoc.py` liest die Lua-Tabellen, ohne sie
   auszuführen). „Anders“ heißt: andere Argumente, Rückgaben, Werte (bei Konstanten) oder Kennzeichen wie
   `SecretArguments`. Widget-Methoden behalten ihr Widget im Namen (`SimpleEditBoxAPI:SetFont`), weil viele
   Widgets dieselben Methodennamen haben.
4. **Interface-Code** (Blizzards Lua und XML): neue und verschwundene globale Namen sowie Funktionen, deren Inhalt
   sich geändert hat.

Was conUIs Code benutzt, findet `refs.py`: `C_…`-Aufrufe, `Enum.…`, `Constants.…`, Methodenaufrufe
(`:SetFont(`), Event-Namen als Text, die Namen aus `tools/ci/globals.lua`, jedes `hooksecurefunc` mit dem Namen
im Aufruf und jeden Blizzard-Namen, der im Code in Anführungszeichen steht (ein Hook über eine Schleife wie
`for _, name in ipairs({ "QuestLog_Update" })`, ein `rawget(_G, "…")`). Ein Hook auf `WorldMapFrame:OnShow` zählt
auch für `WorldMapMixin.OnShow`, weil der Frame seine Methoden aus dem Mixin hat.

## Das Issue

| Zeichen | Heißt | Tun |
|---|---|---|
| 🔴 | Etwas, das conUI benutzt, ist weg (API, globaler Name, Funktion mit Hook) | Stelle ansehen, bricht sehr wahrscheinlich |
| 🟡 | Etwas, das conUI benutzt, ist anders | Stelle ansehen, im Spiel prüfen (`/eui errors`) |
| 🔵 | Zeilen aus conUIs Daten haben sich geändert, oder `generate.py` würde aus dem Build andere Daten schreiben | conUI zeigt dort den alten Stand; „Aus diesem Build neu erzeugt“ nennt die Dateien und den Befehl, der sie neu schreibt (siehe unten) |

Danach folgen alle Tabellen mit Zahlen, Einzelheiten zum Aufklappen (unsere Zeilen zuerst), API und
Interface-Code. Texte aus dem Spiel stehen immer in `Code`, ein `@` darin erwähnt niemanden. Ist ein Build zu groß
für die Dateiliste (mehr als 200 Seiten, so wie der erste Forever-Build mit 225.000 Dateien), werden alle Tabellen
direkt verglichen und das Interface nicht. Das Issue sagt das dann.

## Daten neu erzeugen

`generate.py` schreibt die Datendateien, die aus Forevers Clienttabellen stammen, aus den Tabellen eines Builds
neu (Stufe 2). Je Datei ein Generator in `gen/`; die Tabellen holt `wago.py`.

```sh
python3 tools/forever/generate.py --check                        # stimmen die Dateien noch? (Build aus den Dateiköpfen)
python3 tools/forever/generate.py --build latest                 # aus dem neuesten Build neu schreiben
python3 tools/forever/generate.py --build 1.60.1.71346 --only factions,pvp
python3 tools/forever/generate.py --cache /tmp/wago              # Downloads für den nächsten Lauf behalten
python3 tools/forever/test_generate.py                           # Tests, ohne Netz
```

| Generator | Datei | Tabellen | Was |
|---|---|---|---|
| `factions` | `EldoUI/Data/ForeverFactions.lua` | Faction, ItemSparse, Item | Forevers eigene Fraktionen (Reihenfolge, Seite, Obergrenze) und was ihre Rüstmeister verkaufen |
| `dungeons` | `EldoUI/Data/ForeverDungeons.lua`, `ClassicDungeonEncounters.lua` | Map, DungeonEncounter | Bosse jedes Dungeons in der Reihenfolge des Spiels |
| `pvp` | `EldoUI/Data/PvPRewards.lua` | ItemSparse, Item, GlobalStrings, Faction | Rangbelohnungen und die Belohnungen der Schlachtfeld-Rufe |
| `world_places` | `EldoUI/Data/WorldPlaceFactions.lua` | FactionTemplate | welche Seite eine Fraktionsvorlage hat |
| `item_overlay` | `EldoUI/Data/ItemOverlay.lua` | ItemSparse, Item (gegen `EldoUI_LootData/Items.lua`) | Forevers Werte, wo sie von den Classic-Werten der Loot-Daten abweichen |
| `quest_starters` | `EldoUI/Data/ForeverQuestStarters.lua` | ItemSparse, QuestV2 | Gegenstände, die eine Quest beginnen |
| `gold_overlay` | `EldoUI/Data/ForeverGold.lua` | ItemSparse, Item, ItemDisenchantLoot (gegen `EldoUI_LootData/Gold.lua`) | Forevers Händlerpreis und Bindung der Gold-Farm-Items, wo sie abweichen; die Entzauberungs-Bänder mit nötiger Fertigkeit (bei 1.60.1.71139, 1.60.1.71309 und 1.60.1.71346 überall 0) |
| `item_limit_groups` | `EldoUI/Data/ItemLimitGroups.lua` | ItemSparse, ItemLimitCategory | Items, von denen man nur eins einer Gruppe tragen kann (zwei gleiche Ringe, ein Teil von „Artisan's Tier“) |
| `quest_lines` | `EldoUI/Data/QuestLines.lua` | QuestLine, QuestLineXQuest | Forevers Questreihen mit Namen und Quests in ihrer Reihenfolge |

Mit Build 1.60.1.71139 schreiben sie die Dateien byte-genau so, wie EldoUI sie geliefert hat; nur die erste Zeile
nennt jetzt `tools/forever/generate.py`. Die Regeln stehen jeweils oben im Generator.

**Stand:** alle zehn Dateien aus Build **1.60.1.71619** (Issue #71; `--check --build 1.60.1.71619`: 0 von 10).
Gegenüber 1.60.1.71542 ändert sich nur die Build-Nummer. Die zwei geänderten Items führt keine Datei mit dem
geänderten Wert: 17756 „Shadowshard Fragment“ hat `Flags_0` 2048 (0x800, Gruppenbeute: jeder in der Gruppe kann es
looten), 286415 „Reliquary of Tyr“ dasselbe Kennzeichen und Qualität 3 (selten) statt 4 (episch);
`ForeverDungeonLoot.lua` nennt von ihr nur die Nummer und die Quelle, die Farbe kommt vom Spiel.

Davor, 1.60.1.71542 (Issue #66), gegenüber 1.60.1.71427: außer der Build-Nummer nur die Gegenstandsstufe: `PvPRewards.lua` (die 292
epischen „Premier“-Rangbelohnungen haben 68 statt 65, die 245 seltenen bleiben bei 60; die 60 Brust-, Bein- und Robenteile darunter 70) und
`ForeverFactions.lua` (die vier „Warden's Signet“ der Watchers, 275981 bis 275984, 70 statt 65). Die übrigen acht
Dateien bleiben bis auf die Build-Nummer gleich. Was der Build sonst an Items ändert, führt keine Datei: die neuen
Werteverteilungen (`StatPercentEditor`) von 44 Premier-Waffen, -Schilden und -Nebenhänden und einem Warden's Signet,
21524 und 21525 „Red/Green Winter Hat“ (neu in `ItemSparse`, Unterklasse 5 kosmetisch statt 1), die Kennzeichen von
13086 „Reins of the Winterspring Frostsaber“ und `Flags_2` 0x20000 (in TrinityCores Liste `PUSH_LOOT`, Beute direkt in die Taschen), das 25 Behälter
verlieren: die Schließkassetten 4632 bis 5760, 19425 und 241233, die Junkboxes 16882 bis 16885, Pirate's Footlocker,
Thaurissan Family Jewels, die Darkmoon Prizes, die Sacks of Gems und zwei weitere. Sie öffnen jetzt wohl wieder ein
Beutefenster; der Behälteröffner (`Modules/LootFilter.lua`) wartet auf `LOOT_OPENED` oder darauf, dass der Behälter
aus dem Platz verschwindet, beides geht.

Davor, 1.60.1.71427 (Issue #61), gegenüber 1.60.1.71346: `ItemOverlay.lua` (10443 „Singed Letter“ hat Bindung 4,
Questgegenstand, statt 1; 15741 „Pattern: Stormshroud Pants“ und 18652 „Schematic: Gyrofreeze Ice Reflector“ sind
beim Aufheben gebunden, Bindung 1 statt 0) und `ForeverQuestStarters.lua` (die sechs „Letter of Recommendation“
268605 bis 268610, Alchemy bis Tailoring, beginnen die Quests 95356 bis 95361). `ForeverGold.lua` bleibt bis auf die
Build-Nummer gleich; den gesunkenen Händlerpreis von Felblood Soul Bag (80000 auf 5000 Kupfer) führt keine Datei.

Davor, 1.60.1.71346 (Issue #49), gegenüber 1.60.1.71309: außer der Build-Nummer nur `ClassicDungeonEncounters.lua`: vier neue Bosse der Dungeon-Set-2-Quests, Theldren (Blackrock Depths,
nach Ring of Law), Isalien (Dire Maul), Jarien and Sothos (Stratholme) und Mor Grayhoof (Blackrock Spire). Die zwei
neuen Karten Hyjal Summit (2981) und The Barrow Deeps (3052) sind Raids (`InstanceType` 2) ohne Bosse; `dungeons`
nimmt sie nicht auf (siehe „Bekannte Eigenheiten“). Item 10575 „Black Dragonflight Molt“ hat `Flags_0` 2048 (0x800,
Gruppenbeute: jeder in der Gruppe kann es looten); das liest kein Generator und keine Datei.

Für 1.60.1.71619 (Issue #71) war an `EldoUI/Data/Forever.lua` nichts nachzuziehen: `SpellReagents`, `SpellTotems`,
`SkillLineAbility`, `TradeSkillCategory`, `SpellFocusObject`, `TotemCategory`, `Item` und `TaxiNodes` sind gleich mit
71542. Die Rezeptzeilen nennen als Quelle weiter den Build, aus dem ihre Werte stammen.

Von Hand nachgezogen für 1.60.1.71542 (Issue #66), weil `EldoUI/Data/Forever.lua` keinen Generator im Repo hat:
`SpellReagents` senkt die Zutaten von 26 Alchemierezepten (33 Mengen kleiner, keine größer, 5 Zutaten getauscht). 17
davon stehen mit ganzer Liste in `crafts` (Forevers eigene Elixiere und Tränke 1244421 bis 1251747) und nennen als
Quelle jetzt 1.60.1.71542; fünf davon (Elixir of the Owl, Elixir of Sages, Major Spellblasting, Major Frenzy und
Major Mender's Potion) nehmen Crystal Vial (8925) statt Imbued Vial (18256). Die übrigen neun sind Classic-Rezepte aus
`Recipes.lua` ohne Zeile in `crafts`: Elixir of Shadow Power, Mighty Rage Potion, Superior Mana Potion, Greater Arcane
Elixir, Major Mana Potion und die vier Flasks (20 statt 30 vom Kraut, 6 statt 10 von der zweiten Zutat). Sie bekommen
je eine Zeile, die nur die geänderten Mengen setzt (`reagents`, `result`, `source`, so wie die Zeilen aus Blizzards
Hotfix vom 11. November); der Loot Guide legt sie über die Classic-Liste (`DecodeCraft` in
`Modules/LootGuide/Data.lua`), `entries` zählt 1047 statt 1038. Damit stimmen alle 843 Zutatenlisten mit 71542 überein,
so wie der Loot Guide sie liest (823 ganze Listen; 20 setzen nur Mengen eines Classic-Rezepts). Die übrigen Eingaben von `crafts`
sind für ihre Rezepte gleich; `SkillLineAbility` ändert nur die Kategorie von 23703 (ein Classic-Rezept ohne Zeile).
`ItemSparse` bindet acht Kochrezepte (250174 bis 250189) und Formula: Enchant Bracer - Agility (249488) nicht mehr
(`Bonding` 0 statt 1) und gibt neun Kochrezepten 5 Silber Händlerpreis, die Zutat Hyjal Berries (249796) kostet beim
Händler 1 statt 1,5 Silber; das führt `crafts` nicht. Nicht von diesem
Build: 64 weitere Classic-Rezepte haben bei Forever andere Mengen und 45 andere Zutaten als `Recipes.lua` (in
1.60.1.70888, dem Build von EldoUIs Datei, schon 64 und 46); EldoUIs Datei hatte für sie keine Zeile, sie bleiben so.

Von Hand nachgezogen für 1.60.1.71427 (Issue #61):
`SpellReagents` senkt die Zutaten von 179 der 806 Rezepte in `crafts` (100 Schneiderei, 35 Lederverarbeitung, 32
Schmiedekunst, 10 Verzauberkunst, 2 Ingenieurskunst; 335 Mengen kleiner, 31 Zutaten gestrichen, keine Menge größer,
etwa Officer's Sabatons 12
statt 20 Thorium Bar, Enchant Necklace - Agility 2 statt 8 und 2 statt 4); sie nennen als Quelle jetzt 1.60.1.71427.
30 Schneiderrezepte (1257400 bis 1257424, 1257450 bis 1257461) brauchen keine Greater Astral Essence bzw. Greater
Nether Essence mehr: Der Build lässt das Item in `Reagent_5` stehen, aber mit `ReagentCount_5` 0, das verbraucht
nichts und fehlt deshalb in `reagents`. 1317270 Unsanctified Grenade nimmt 1 Thorium Bar statt 2 Enchanted Thorium
Bar (der einzige Tausch einer Zutat). Damit stimmen alle 834 Zutatenlisten mit 71427 überein, so wie der Loot Guide sie liest (823 ganze Listen; 11
setzen nur Mengen eines Classic-Rezepts aus `Recipes.lua` und bleiben gleich). Die übrigen Eingaben von `crafts`
(`SpellEffect`, `SkillLineAbility`, `SpellTotems`, `SpellCastingRequirements`, `SpellName`, `SpellLevels`,
`TradeSkillCategory`, `SpellFocusObject`, `TotemCategory`, `Item`) und die Items, Rares und Flugpunkte von
`Forever.lua` sind in 71346 und 71427 gleich. `ItemSparse` ändert an Items aus `crafts` nur Kennzeichen von 26
Ergebnissen (der Rezepte 1306520 bis 1306545) und den Preis von Felblood Soul Bag; beides führt `crafts` nicht. Die
letzte der 180 gemeldeten Zeilen, 18405 Runecloth Bag, ist ein Classic-Rezept: 71427 streicht seine zwei Farbstoffe,
Forever verlangt jetzt dieselben Zutaten wie die Loot-Daten.

Ebenfalls für 1.60.1.71619 von Hand geprüft: `TraitNode`, `TraitNodeEntry`, `TraitNodeXTraitNodeEntry`, `TraitTree`,
`TraitEdge`, `TraitCond`, `TraitNodeGroup` und `TraitDefinition` sind gleich mit 71542, alle 467 Knoten des
Talentplaners stimmen also auch mit 71619 überein. Von den Talentzaubern ändern sich Iron Will (12962: `EffectMiscValue_0`
5 statt 1, eine zweite Wirkung und die Kurve jetzt −5/−10/−15 statt positiv; der Text nennt die Dauer von Betäubung und
Furcht), Bastion (16538: Text jetzt „all Physical damage“) sowie Arcane Subtlety und Arcane Focus (nur die Maske der
betroffenen Zauber); der Planer führt Zauber und Ränge und zeigt den Text des Spiels. Mehr Schaden machen Fireball,
Fire Blast, Scorch, Pyroblast, Arcane Missiles, Arcane Blast und Arcane Wrath: Die Kampfsimulation liest den Schaden
aus der Beschreibung im Spiel, ihre Ersatzwerte in `EldoUI_LootSim/Data.lua` sind Classic-Werte und folgen keinem Build.

Ebenfalls für 1.60.1.71542 von Hand geprüft: `TraitNodeEntry` ändert einen Knoten des Talentplaners, Iron Will
(113570, Krieger) hat 3 statt 5 Ränge. `ForeverData.lua` folgt und nennt jetzt 1.60.1.71542; der Planer vergleicht
Zauber und Ränge jedes Knotens eines Links mit dem Spiel (`C.VerifiedRanks`) und hätte jeden Link mit Iron Will
abgelehnt. Damit stimmen alle 467 Knoten mit 71542 überein; die Plätze in `Forever.lua` bleiben (`TraitNode`,
`TraitNodeXTraitNodeEntry`, `TraitTree`, `TraitEdge`, `TraitCond`, `TraitNodeGroup` und `TraitDefinition` sind
gleich). `TraitDefinitionEffectPoints` und `CurvePoint` ändern Werte von Illumination, Tidal Focus, Iron Will,
Purification und Enrage; keins davon spielt die Kampfsimulation. Sie spielt Mortal Strike: Alle vier Ränge (12294,
21551, 21552, 21553) haben eine neue Wirkung 2, 150 % Waffenschaden (vorher 100 %), und die Beschreibung nennt sie zuerst
(„deals 150% weapon damage plus 160“). Die Wirkung steht hinter dem festen Bonus (Wirkung 1), so wie bei Backstab,
Ambush und Shred, und Classic Eras Beschreibungen dieser drei nennen den Bonus mal den Anteil (Backstab 150 × 1,5:
„plus 225“, Shred 80 × 2,25: „plus 180“, Ambush 116 × 2,5: „plus 290“): Das Spiel nimmt den Bonus mit mal, Mortal
Strike macht 1,5 × (Waffe + 160). Forevers neue Beschreibung nennt den Bonus ohne den Anteil. `Data.lua` gibt der
Fähigkeit `mult = 1.5` und `multBonus` (der Leser nimmt den Bonus nach der Prozentzahl, `afterPercent`, nicht die
erste Zahl, und mal 1,5; der Ersatzwert ist 240); `tools/lootsim/test_forever_values.lua` prüft beides. Was der
Server rechnet, zeigen die Tabellen nicht; im Spiel an einer Puppe prüfen. Französisch steht ein geschütztes
Leerzeichen vor „%“; das liest der Leser nicht als Prozent, Mortal Strike bekommt dort den Ersatzwert. Sonst ändert der Build nur
Zauber, die die Simulation nicht spielt: Drain Life (Ränge 1 bis 5 mehr Schaden je Tick) und Holy Shock (doppelte
Heilung) stehen in `D.NOT_SIMULATED`, die anderen geänderten Talentzauber (Power Infusion, Winter's Chill, Enrage, Purification, Infusion
of Light, Spearing Strike, Ice Barrier, Soul Warding, Riptide, Oath of Light) führt der Planer nur mit Zauber und Rängen.
Nicht von diesem Build, offen: Forevers Beschreibung von Backstab nennt den Bonus jetzt ohne den Anteil (`$s1`, 150
statt Classics „plus 225“), die Simulation liest also 150 und rechnet 1,5 × Waffe + 150; Shred macht bei Forever 200 %
(die Simulation 225 %), und Claw macht 140 % Waffenschaden plus den Bonus, die Simulation liest die 140 als Bonus und
spielt 100 %. `multBonus` und `afterPercent` passen auf alle drei.

Für 1.60.1.71427 von Hand geprüft: Keine Trait-Tabelle ändert sich (alle 16, die der Build hat, dazu `Curve`
und `CurvePoint`, sind byte-gleich mit 71346), und die 467 Knoten des Talentplaners stimmen mit 71427 überein. Kein
Zauber der Kampfsimulation oder des Talentplaners (alle Ränge nach Namen, auch Procs und Auren) ändert `SpellEffect`,
`SpellMisc`, `SpellCooldowns`, `SpellPower`, `SpellCategories`, `SpellLevels` oder `SpellAuraOptions`; die geänderten
Namensvettern (Moonfire, Multi-Shot, Rake, Mortal Strike, Shadow Bolt und andere) sind Kreaturzauber ohne
`SkillLineAbility`. Life Tap: Die Beschreibung nennt die Gesundheit jetzt ohne Improved Life Tap (`$18182m1`), das
Mana weiter mit. Die Simulation liest die erste Zahl und rechnet das Talent selbst dazu (10 % je Rang), braucht also
nichts; `Data.lua` sagt das, `tools/lootsim/test_forever_values.lua` prüft es. Explosive Trap: Der Schaden über Zeit
steckt jetzt in eigenen Zaubern (1334727, 1334724, 1334709) mit denselben Werten (15, 24 und 33 alle 2 Sekunden, 20
Sekunden lang). Die Simulation spielt keine Fallen, und die Trainerlisten (`Data/Training/*.lua`) führen nur IDs und
Kosten, keine Texte.

Für 1.60.1.71346 nicht von `generate.py`, sondern von Hand geprüft: Alle 467 Knoten des Talentplaners
(`ForeverData.lua`, Zauber und Ränge; `Forever.lua`, Plätze) stimmen mit 71346 überein. Der Build entfernt nur drei
verwaiste Knoten (104982 Lightning Reflexes und 105003 Improved Serpent Sting bei den Jägern, 105865 Holy
Specialization bei den Priestern), die der Planer schon nicht führte; die Dateien nennen weiter 1.60.1.71309. Die
Kampfsimulation (`EldoUI_LootSim/Data.lua`) folgt den neuen Werten von Hemorrhage, Lone Wolf und Call of Thunder
(Quelle jeweils im Kommentar). Was sie aus dem Spiel liest, braucht nichts: Arcane Shot und Hunter's Mark
(Beschreibung), Kosten (Call of Thunder −50 % Mana) und Zaubertrefferchance (Maelstrom Weapon).

Davor, 1.60.1.71309 (Issue #33), gegenüber 1.60.1.71139: `ItemOverlay.lua` (12806 „Unforged Rune Covered
Breastplate“ hat Bindung 4, Questgegenstand, statt 1; `trade` 5530 „Blinding Powder“ ungebunden), `ForeverGold.lua` (20404 „Encrypted Twilight Text“ ist nicht mehr
gebunden und gleicht damit `Gold.lua`), `ForeverQuestStarters.lua` (275985 beginnt Quest 97267) und
`ItemLimitGroups.lua` (Gruppe 722 „Band of Don“: 19325 und 21563). Was der Build sonst ändert, schreibt kein
Generator: `QualityModifier` und `MaxCount` liest keiner, `Faction.ReputationFlags` (2740 Kirin Tor, 471 Wildhammer
Clan) ebenso wenig, und die Klassen eines Items (`AllowableClass`, bei 21563 jetzt alle) führt `ItemOverlay.lua`
nicht (schon bei 1.60.1.71139 wichen 203 Items darin von den Loot-Daten ab).

Von Hand nachgezogen, weil `EldoUI/Data/Forever.lua` keinen Generator im Repo hat (siehe „Grenzen“): `SpellReagents`
1.60.1.71309 ändert die Zutaten zweier Kochrezepte in `crafts`, 1270633 Skywall Souffle (Ergebnis 263509: 6889 × 1 und
2678 × 1 statt 6889 × 2 und 10284 × 1) und 1270635 Pincer Bites (263512: 2675 × 1 und 2678 × 1 statt 2675 × 1 und 10284 × 1); beide
nennen als Quelle jetzt 1.60.1.71309. Sonst ändert 71309 an den 806 Rezepten nichts (`SpellEffect`,
`SkillLineAbility`, `SpellTotems`, `SpellCastingRequirements`, `SpellName`, `SpellLevels`, die Items ihrer Ergebnisse
und Zutaten), ebenso wenig an den Items und Flugpunkten von `Forever.lua`. Damit so etwas künftig gemeldet wird, liest
der Wächter `SpellReagents` (Zeilen über `SpellID`) und zählt die Rezept-Zauber aus `crafts` zu unseren Daten (`refs.py`,
`spells`).

### Bekannte Eigenheiten

Zwei Listen kommen nicht aus den Tabellen. Sie stehen im Generator, mit Grund:

| Liste | Was | Warum | Bei einem neuen Build |
|---|---|---|---|
| `pvp.EXCLUDE` | `First Sergeant's Plate Bracers` (272580), `First Sergeant's Mail Wristguards` (272581), `Knight's Lance` (281296) | Nach Name und Werten sehen sie aus wie Rangbelohnungen, in EldoUIs Liste fehlten sie. Die Tabellen geben keinen Grund dafür her. | Taucht im Diff von `PvPRewards.lua` ein neues Item auf, das keine Rangbelohnung ist (im Spiel prüfen), gehört es hierher. |
| `item_overlay.TRADE_ITEMS` | 24 Verbrauchsgüter (Gifte, `Blinding Powder`, `Gustberry Juice`), für die conUI Bindung und Verkaufspreis kennen muss, bevor das Spiel das Item geladen hat | Eine Auswahl; ihre Werte kommen aus den Tabellen. | Ein neues Verbrauchsgut, das conUI so braucht (Verbrauchsgüterleiste, Tooltip), hier ergänzen. |

Fehlt ein Item einer dieser Listen im neuen Build oder hat es einen anderen Namen, meldet `generate.py` das als
`WARNING` und endet mit Code 1 (die Dateien schreibt es trotzdem). Dann die Liste prüfen, statt die Meldung zu
übergehen. Ebenso, wenn `pvp` einer Gruppe „Premier <Wort> …“ keine Seite mehr geben kann: Die Seite solcher Items
kommt aus den Rangbelohnungen mit demselben Wort (`Premier Plate …` wie `Marshal's Plate …`). Benutzen beide
Seiten das Wort, bleibt die Seite leer, und ein einziges neues Item kann so eine ganze Gruppe für beide Seiten
freigeben.

Eine bewusste Abweichung von EldoUIs Datei: `ItemLimitGroups.lua` nimmt jedes Item auf, das man tragen kann
(`InventoryType` nicht 0) und dessen Gruppe eins erlaubt (`ItemLimitCategory.Quantity` 1), gleich ob die Grenze
angelegte (`Flags` 1) oder alle getragenen Items zählt (`Flags` 0). EldoUIs Datei kannte nur Finger, Schmuck und
Einhänder. Jetzt steht auch „Artisan's Tier“ drin (Gruppe 708: Spiritcaller-Teile für Schultern, Beine, Hände und
Füße, dazu ein Platzhalter für den Kopf). Das Spiel meldet die Gruppe ohnehin (`C_Item.GetItemUniquenessByID`), und der Loot Guide
wählt als Best in Slot über alle Plätze höchstens ein Item je Gruppe (`Modules/LootGuide/Rank.lua`). Erlaubt eine
Gruppe mit tragbaren Items mehr als eins, oder kennt `ItemLimitCategory` sie nicht, fehlt sie, und `generate.py`
warnt: Die Datei kann nur „eins davon“ sagen.

Weitere Eigenheiten, die EldoUIs Dateien schon hatten und die so bleiben:

- `QuestLines.lua`: Eine Questreihe ohne Quests steht nicht drin; die Quests einer Reihe ordnet `OrderIndex`
  (bei gleichem Index die Zeilen-ID). Nennt `QuestLineXQuest` eine Reihe, die `QuestLine` nicht kennt, oder eine
  Quest zweimal in einer Reihe, warnt `generate.py`; die Reihe fehlt dann bzw. die Quest steht einmal drin.
- `ItemOverlay.lua`: Die fünf Items mit einer Notiz in den Loot-Daten (`LD.itemNotes` in
  `EldoUI_LootData/Items.lua`) stehen mit vollständiger Zeile drin, auch mit Werten, die den Loot-Daten gleichen.
  EldoUIs Generator hat sie mit ihrer Notiz verglichen statt mit dem Classic-Eintrag. Harmlos, die Werte sind
  dieselben; `item_overlay` liest die Notizen aus derselben Datei und macht es genauso.
- `ClassicDungeonEncounters.lua` nimmt nur Bosse mit `DifficultyID` 0. Old Serra'kis, Twilight Lord Kelris und
  Aku'mai (Blackfathom Deeps) sowie Grubbis (Gnomeregan) stehen in den Tabellen unter `DifficultyID` 1 und fehlen
  deshalb in der Reihenfolge; der Loot Guide zeigt sie trotzdem, nach den geordneten Bossen (`ClassicBosses` in
  `Modules/LootGuide/Places.lua`).
- Der Loot Guide ordnet einen Boss über seinen Namen zu. Heißt der Boss im Spiel anders als der Eintrag der
  Loot-Daten, etwa eine Gruppe wie „Jarien and Sothos“ (Eintrag 16101 Jarien mit 16102 Sothos), braucht er eine Zeile
  in `CLASSIC_COMPOSITES` oder `CLASSIC_NAMES` in `Places.lua`; sonst steht er nach den geordneten Bossen. Bringt ein
  Build einen neuen Boss, im Diff von `ClassicDungeonEncounters.lua` danach sehen. Theldren (1.60.1.71346) hat in den
  Loot-Daten keinen Eintrag in Blackrock Depths und bleibt deshalb ohne Zeile.
- `ForeverDungeons.lua` nimmt nur Dungeons (`InstanceType` 1) mit dem Forever-Kennzeichen, `ClassicDungeonEncounters.lua`
  nur Karten unter 1000. Ein eigener Raid von Forever (seit 1.60.1.71346 Hyjal Summit, 2981, und The Barrow Deeps,
  3052, beide noch ohne Bosse) steht in keiner der beiden Dateien. Bekommt er Bosse, meldet der Wächter sie als neue
  `DungeonEncounter`-Zeilen, die nicht in unseren Daten stehen; dann braucht `dungeons` eine Regel für Raids.

Liest ein Generator `EldoUI_LootData/Items.lua` nicht mehr (anderes Format) oder fehlt eine Spalte, die er braucht,
bricht `generate.py` mit Code 2 ab und schreibt nichts.

Ohne `--build` liest jeder Generator den Build, den seine eigenen Dateien im Kopf nennen; so prüft `--check`, ob
jede Datei zu ihren Tabellen passt, auch wenn die Dateien aus verschiedenen Builds stammen. Nach einem neuen
Build: `--build <Build>` (das Issue des Wächters nennt den Befehl, wenn sich etwas ändern würde), dann `git diff`
ansehen und im Spiel prüfen. Fehlt eine Tabelle bei wago.tools, bricht der Lauf ab und schreibt nichts.

Der Wächter lässt die Generatoren bei jedem Build laufen, der eine ihrer Tabellen ändert, und vergleicht mit den
Dateien im Repo (ohne die Build-Nummer im Kopf). So meldet er auch neue Inhalte, etwa einen neuen Dungeon, die
noch in keiner Datei stehen. Scheitert ein Generator an dem Build oder warnt er, steht das im Issue.

## Grenzen

- Ändert ein Build eine Methode wie `SetFont`, meldet der Wächter jede Datei mit `:SetFont(`, auch wenn sie
  eine gleichnamige Methode von conUI selbst meint: lieber eine Stelle zu viel ansehen.
- Was der Server ändert (Hotfixes, Dropchancen, Skripte, Events), steht in keiner Clientdatei. Das zeigen nur das
  Spiel und die Meldungen der Spieler (Journal → „Report new content“).
- `EldoUI/Data/ForeverDungeonLoot.lua` (Bossbeute der neun Forever-Dungeons laut Guides, unbestätigt) wird von Hand
  gepflegt. Die meisten ihrer Items stehen nicht in der ItemSparse-Tabelle des Builds, nur in den Hotfix-Zeilen des
  Servers (bei wago.tools unter `/hotfixes`). Ändert ein Hotfix sie, meldet der Wächter das nicht.
- Der Wächter sagt, *was* sich geändert hat, nicht *ob* conUI dadurch kaputtgeht. 🟡 heißt „ansehen“, nicht
  „Fehler“.
- 🔵 lässt sich nur zum Teil beheben: Neun Dateien schreibt `generate.py` neu (siehe „Daten neu erzeugen“).
  `EldoUI/Data/Forever.lua` (aus Spielermeldungen) und die übrigen Dateien, deren Kopf einen anderen Generator
  nennt, haben noch keinen eigenen: Deren Generatoren gehören zu EldoUI und sind nicht veröffentlicht.
  Meldet der Wächter Zeilen daraus (bei `Forever.lua` etwa Rezepte über `SpellReagents`), werden sie von Hand
  nachgezogen, mit dem Build als Quelle; so bei 1.60.1.71309 zwei Kochrezepte, bei 1.60.1.71427 179 Rezepte und bei
  1.60.1.71542 26 Alchemierezepte
  (siehe „Stand“).
- `EldoUI/Data/RecipeChanges.lua` (Rezepte, die Forever einem anderen Beruf gegeben, mit neuen Rezeptitems versehen
  oder gestrichen hat) wird ebenfalls von Hand gepflegt, aus `SkillLineAbility`, `SpellName`, `SpellReagents`,
  `SpellEffect`, `ItemEffect` und `ItemSparse`.
- Die Loot-Daten (`EldoUI_LootData`) haben seit Stufe 3 einen eigenen Generator, `tools/lootdata/generate.py`
  ([`tools/lootdata/README.md`](../lootdata/README.md)). Sie sind Classic-Werte aus cmangos/classic-db; ein
  Forever-Build ändert sie nicht. Was Forever an einem Item ändert, steht in `EldoUI/Data/ItemOverlay.lua`
  (`item_overlay`, der Unterschied *Forever − `Items.lua`*). Daher die Reihenfolge: Nach jedem neuen
  `EldoUI_LootData/Items.lua` muss `python3 tools/forever/generate.py --only item_overlay` neu laufen, erst die
  Loot-Daten, dann Forever; ebenso nach jedem neuen `EldoUI_LootData/Gold.lua` `--only gold_overlay` (*Forever −
  `Gold.lua`*, `EldoUI/Data/ForeverGold.lua`). Der Workflow `.github/workflows/lootdata.yml` prüft beides mit
  `--only item_overlay,gold_overlay --check` nach jedem Neubau mit.
- Die Talentbäume (`TraitNode`, `TraitNodeEntry`, `TraitDefinition` …) beobachtet der Wächter nicht; geänderte
  Talent-Zauber meldet er über `Spell` und `SpellEffect`. Die Knoten des Talentplaners werden bei jedem Build mit
  Trait-Änderungen von Hand gegen die Tabellen geprüft (zuletzt 1.60.1.71619, siehe „Stand“).
- Der Wächter vergleicht vom Interface-Code Funktionen und globale Namen, aber keine Felder von Rahmen
  (`parentKey`, `self.x = …`). Beim Vergleich des Testclients 1.60.2 (Build 71567) mit 1.60.1.71619 fehlte deshalb
  der Bank-Skin in seiner Liste; solche Felder zeigt nur ein Blick in Blizzards Fenster, die conUI anfasst.
  `tools/forever/test_client_layouts.lua` prüft die Stellen, die 1.60.2 umbaut, mit beiden Clients (`1.60.1` oder
  `1.60.2` als Argument): Gruppensuche, Flugfenster, Bank, Fehlertexte, den Rand um die Minikarte und ihren
  Event-Knopf, die Stufe auf der Vermächtnis-Seite und die Klasse in Hardcore-Todesmeldungen.
- Eine neue Datendatei oder ein neuer Hook braucht keine Pflege: `refs.py` liest Code und Daten bei jedem Lauf neu.
  Ein neuer *Typ* von Datendatei gehört in `DATA` in `refs.py`, eine neue Tabelle in `TABLES` in
  `watch_forever.py`. Ein Test prüft, dass jede Datei aus `DATA` existiert.
