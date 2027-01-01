# Loot-Daten selbst erzeugen (Stufe 3)

`EldoUI_LootData/` entsteht hier aus [cmangos/classic-db](https://github.com/cmangos/classic-db), ohne EldoUIs
unveröffentlichten Generator. Der Plan mit allen Regeln und Arbeitspaketen steht in [`BAUPLAN.md`](BAUPLAN.md).
Stand: Stufe 3 ist abgeschlossen, Pakete P0 bis P10 (P10: Workflow, Wächter, Lizenzhinweise; siehe
„Workflow und Wächter“ unten), danach **Paket E: `format = 2`** (unten) und **Paket F: classic-db `be949c5`**
(2026-12-04, Version „con-2“; der Ablauf steht im BAUPLAN unter „So geht das nächste Update“), dann **`Gold.lua`** für
den Gold-Farm-Guide (Version „con-3“, gleicher Commit; seit „con-4“ mit den Chancen je Item und `LD.goldLoot`, seit „con-5“
mit den Angelgebieten `LD.goldFish`, seit „con-6“ von classic-db `0be6987` (2026-12-05, nur Kopfzeilen und `LD.commit`
geändert, siehe „con-6“ unten), seit „con-7“ von classic-db `9f8848e` (2026-12-15, siehe „con-7“ unten), seit „con-8“
mit den Vorkommen des Bergbaus `LD.goldMine` (gleicher Commit, siehe „con-8“ unten), seit „con-9“ von classic-db
`c68b2b7` (2026-12-26, nur Kopfzeilen, siehe „con-9“ unten);
Abschnitt „Gold.lua“ unten und
[`tools/goldguide/BAUPLAN.md`](../goldguide/BAUPLAN.md)). Erzeugt werden alle 17 Dateien:
`Attunements.lua`, `Instances.lua`, `Quests.lua`, `Journey.lua`, `Vendors.lua`, `Recipes.lua`, `World.lua`,
`Creatures.lua`, `Events.lua`, `Spawns.lua`, `Services.lua`, `Sources.lua`, `Items.lua`, `Routes.lua`, `Gold.lua`,
`Locale/deDE.lua` und `Core.lua`.

**Referenz ist unser eigener Stand.** Bis Stufe 3 war der Maßstab EldoUIs Fassung (format 1, byte-genau bis auf die
erste Zeile; so ist „byte-genau“ in den Abschnitten unten gemeint). Seit format 2 vergleicht `--check` mit den
Dateien in `EldoUI_LootData/`, die dieser Generator selbst geschrieben hat; die Regeln sind dieselben.

## Format 2 (Paket E)

Format 2 lässt weg, was kein Leser nutzte (Durchsicht aller Leser in `EldoUI/`, `EldoUI_LootSim/`,
`EldoUI_GroupBoard/`, `EldoUI_GuideData/` und `tools/`; Tabelle im BAUPLAN, Frage 4):

| Datei | entfernt | Folge für die Leser |
|---|---|---|
| `Core.lua` | `LD.license`, `LD.counts.services`, `LD.counts.worldDrops` | keine |
| `Items.lua` | Feld 15 `spells` (u/p/e-Zauber) | Felder 16–20 rücken auf 15–19 (`Data.lua`, `Catalogue.lua`, `QuestDrops/Core.lua`); `item_overlay.py` liest nur Felder vor 15 |
| `Creatures.lua` | `LD.mobs` Feld 7 `spawnCount` und 8 `creatureType`; der Typ in `LD.objects` (nur noch der Name); `LD.objectLoot` | `tameFamily` ist Feld 7. `objectLoot` rechnet `creatures.object_loot()` weiter aus, für `Sources.lua` (`o`) und die Boss-Truhen in `Instances.lua`; die Ausnahme Balnazzar in `overrides/creatures.json` (nur für spawnCount) ist weg |
| `Quests.lua` | Feld 11 `exclusiveGroup`, 25 `providedItem`, 27 `maxRep` | Felder dazwischen rücken auf (25 statt 28 Felder; `Quests.lua`, `Data.lua`, `Catalogue.lua`, `QuestDrops/Core.lua`, `gen/inputs.py`). Die Exklusivgruppen geben weiter `LD.questClosedBy`, das gestellte Item kommt für die Generatoren aus `quest_template.SrcItemId` (`inputs.quest_items(data, snap)`), der Höchstruf weiter `LD.questEligibilityUnknown` |
| `World.lua` | `LD.rareFlags` | keine |
| `Events.lua` | `every`, `length`, `phase` je Event; `LD.phases`, `phaseByFaction`, `phaseHonor`, `roleNotes` | `overrides/phases.json` und `roleNotes` in `notes.json` sind weg; `LG:Phases`, `LG:RoleNote` (nie aufgerufen) auch |
| `Instances.lua` | `area`, `phase` je Instanz | `area` bleibt in `overrides/instances.json` (die Zonenregel der Quests), `phase` ist weg |
| `Locale/zhCN.lua` | die ganze Datei | `build_db.sh` lädt `locales/Chinese/` nicht mehr, die Momentaufnahme hat keine `zh.*`-Tabellen; auf einem chinesischen Client zeigt das Addon die englischen Namen |

`LD.format` ist 2; `EldoUI/Modules/LootGuide/Data.lua` nimmt nur 2 an (eine Datei in format 1 hat den Status „old“).
Versionen nach eigenem Schema (BAUPLAN, Entscheidungen 6): `LD.version` „con-1“, `attuneVersion` „con-1-ec4f596“,
`.toc` `Version: con-1` (seit Paket F „con-2“, „con-2-be949c5“; seit `Gold.lua` „con-3“, seit dessen Chancen
„con-4“, seit den Angelgebieten „con-5“, seit classic-db `0be6987` „con-6“, seit `9f8848e` „con-7“, seit den Vorkommen „con-8“, seit `c68b2b7` „con-9“; `attuneVersion` bleibt „con-2-be949c5“, weil sich die Zugangsdaten nicht änderten). `tools/lootguide/test_lootdata_format.lua` prüft die umgestellten Leser an bekannten
Datensätzen der echten Dateien und den Format-Check. Dass jeder verbliebene Wert gleich blieb (format 1 gegen 2, nach
Abbildung der Feldpositionen), zeigte beim Umbau ein einmaliges Skript; es liegt nicht im Repo.

## con-9: classic-db `c68b2b7`

classic-db `c68b2b7` (2026-12-26, Issue #76) ist drei Commits neuer als `9f8848e`, Ablauf wie im BAUPLAN unter „So geht
das nächste Update“. Die drei Commits ändern nur `InstallFullDB.sh`, `.github/workflows/build-release.yml` und das neue
`utilities/publish_sqlite.py`; unter `Full_DB/`, `Updates/` und `locales/` ändert sich nichts. Zwei Neubauten gaben
byte-gleiche Momentaufnahmen, gegen `9f8848e` unterscheidet sich nur `meta.json` (Commit und Datum). Deshalb ändert sich in
allen 17 Dateien nur die erste Zeile, dazu in `Core.lua` `LD.version` „con-9“, `LD.commit` und `LD.build`.
`attuneVersion` bleibt „con-2-be949c5“, ebenso `ItemOverlay.lua` und `ForeverGold.lua`
(`tools/forever/generate.py --only item_overlay,gold_overlay --check`: 0 Abweichungen).

Dazu kommen in `Instances.lua` die Stufen von zehn Dungeon-Einträgen aus dem Gruppenfinder von Forever
(`GroupFinderActivity`, Build 1.60.1.71619), gepflegt in `overrides/instances.json`; `tools/lootguide/test_dungeon_levels.lua`
prüft sie.

## con-8: Vorkommen in `Gold.lua`

Gleicher Commit `9f8848e`. `Gold.lua` bekommt `LD.goldMine` (21 Arten von Vorkommen, je Name: die Abbauvorgänge und was
ein Abbauvorgang bringt), `LD.goldMineItems` (12 Items, die nur Vorkommen geben) und `LD.goldMineFill` (die Stellen der
Vorkommen in Zellen von 200 Yards und wie viele davon die Pools gleichzeitig füllen, gesamt und je Art
(`LD.goldMineKinds`, 10 Arten): 1 380 Zellen, 3 182 Stellen; in den Östlichen Königreichen 0,17, in Kalimdor 0,33
Vorkommen je Stelle), für die Bergbaurouten des
Gold-Farm-Guides (`EldoUI/Modules/LootGuide/Mining.lua`, [`tools/goldguide/BAUPLAN.md`](../goldguide/BAUPLAN.md),
Paket 7). Die Regeln stehen unten im Abschnitt „Gold.lua“. Sonst ändert sich keine Datei außer `Core.lua`
(`LD.version` „con-8“) und der `.toc`; die Pool-Regel der Kreaturen ist dafür eine gemeinsame Funktion geworden
(`pool_share_fn`), ihre Ausgabe ist byte-gleich. `--check` gibt danach 0 Abweichungen. **1 062 KB** (1 061 736 Bytes,
43 805 mehr).

## con-7: classic-db `9f8848e`

classic-db `9f8848e` (2026-12-15) ist 116 Commits neuer als `0be6987`; das Issue #60 nannte `35b4933` (2026-12-14),
HEAD war beim Bau schon weiter. Ablauf wie im BAUPLAN unter „So geht das nächste Update“. Neu sind 54 Update-Dateien
(`4897` bis `4950`), sieben Instanz-Dateien sind geändert; keine umbenannt, kein `db_version`, kein neuer Ladefehler
(die deutsche Datei `locales_page_text_german.sql` lädt jetzt sogar ohne den bekannten Fehler). Zwei Neubauten gaben
byte-gleiche Momentaufnahmen, `0be6987` gibt weiter 0 Abweichungen. Jede geänderte Zeile hat ihre Quelle:

| Datei | Änderung | Quelle |
|---|---|---|
| `Items.lua` | 22736 Andonisus, Reaper of Souls: Schaden 177–329 statt 159–296 | `4927_andonisus_reaper_of_souls.sql` |
| `Quests.lua` | 8249 Junkboxes Needed: jede Klasse statt nur Schurken | `4942_TDB-0080_junkboxes_needed.sql` |
| `Spawns.lua` | Verog the Dervish (3395) neu, mit eigener Spawngruppe; sein Spawn hat `spawnMask` 0, ein Skript ruft ihn, darum nicht in `Gold.lua` (siehe unten) | `4940_TDB-0075_verog.sql` |
| `Gold.lua`, `Spawns.lua` | neue oder verschobene Spawns: Nightbane Tainted One (920), Sharptooth Frenzy (905), Rot Hide Bruiser (1944), Feegly the Exiled (3421), Heavy War Golem im Slag Pit (5854), Akubar the Seer (8298) | 4929, 4930, 4907, 4918, 4911, 4943 |
| `Gold.lua`, `Spawns.lua`, `Routes.lua` | Stratholme: Die Untoten-Packs sind Spawngruppen mit zufälligen Einträgen (23 Gruppen zu 7, eine zu 5: 166 Spawns von Ravaged und Mangled Cadaver, Skeletal Guardian und Berserker), die Supply Crates spawnen an 60 von 78 Stellen | `Instances/329_stratholme.sql` |
| `Core.lua` | `goldMobs` 2 843 → 2 835 (ohne Hive'Ashi Drone 13136 und die sieben Hauptleute um General Rajaxx, siehe unten), `LD.version` „con-7“, `LD.commit`, `LD.build` | |

Was sonst neu ist (die Lockboxes 5758–5760 verlangen keine Fertigkeit mehr, Flags von Objekten, Pickpocket-Beute, Texte,
Skripte, Wegpunkte), lesen die Loot-Daten nicht. `attuneVersion` bleibt „con-2-be949c5“ (`Attunements.lua` hat außer
der ersten Zeile denselben Inhalt), `ItemOverlay.lua` und `ForeverGold.lua` ändern sich nicht
(`tools/forever/generate.py --only item_overlay,gold_overlay --check`: 0 Abweichungen).

**Spawngruppen:** Stratholme hat zwei Regeln auf die Probe gestellt. Der Routen-Generator ließ jeden guid weg, den nur
eine Spawngruppe füllt (so in EldoUIs Datei), und hätte Stratholme 33 von 88 und 3 von 57 Packs genommen; der
Gold-Guide teilte die Punkte einer Gruppe nur nach `Chance` und hätte die Skeletal Guardians mit 4 % statt 2 bis 3 von 7
gezählt. Beides folgt jetzt dem Kern (`common.group_fill`, „Routes.lua“ Regel 2 und „Gold.lua“, „Erwartete
Exemplare“). Damit hat Stratholme wieder alle Packs mit den IDs von `0be6987`, und es kommen Packs dazu, die schon
immer fehlten: Stockade +7 (die 16 Insassen), Sunken Temple +20, Wailing Caverns +4 (darunter Lady Anacondra mit `b1`),
Uldaman +1 (Revelosh mit `b1`), Shadowfang Keep (Odo the Blindwatcher in seinem Pack mit `b5`); zusammen 2 577 statt
2 545 Packs, `routeMobs` 181 statt 177. Die vorgeschlagenen Routen der fünf Dungeons außer Stratholme ändern sich mit;
Stratholmes zwei Routen bleiben gleich, dort ändert sich nur, wer in 25 und 2 Packs steht.

**`spawnMask` 0:** Die Gegenprüfung fand Verog the Dervish als Farm-Mob mit 5 Sekunden Respawn im Gold-Guide. Sein
einziger Spawn hat `spawnMask` 0, und so einen Punkt spawnt der Kern nie von selbst (`ObjectMgr::AddCreatureToGrid`
übergeht ihn, `LoadSpawnGroups` schaltet seine Spawngruppe ab); Verog ruft ein Skript (Relay 9005). Der Gold-Guide
zählt solche Punkte und jeden Punkt ihrer Spawngruppe jetzt nicht mehr (`gold.Presence`, „Erwartete Exemplare“). Bei
`9f8848e` haben 12 Spawns `spawnMask` 0: Verog, die drei Hive'Ashi Drones (13136, Gruppe 8001, Silithus; bisher im
Gold-Guide, jetzt nicht mehr) und acht Defias-Patrouillen der Deadmines ohne Gruppe (634, 1729, 4417, 4418 verlieren je
einen Teil ihrer Punkte, 4075 Rat zählt nicht). Ebenso zählt der Gold-Guide jetzt keine Spawngruppe mehr, die auf eine
`WorldStateExpression` wartet (`SpawnGroup::IsWorldstateConditionSatisfied` prüft sie wie `WorldState`): die acht
Wellen um General Rajaxx in Ruins of Ahn'Qiraj, deren sieben Hauptleute (15385, 15386, 15388 bis 15392, Respawn eine
Woche) bisher im Gold-Guide standen, samt ihren drei eigenen Items in `goldItems` und sechs deutschen Namen. Die
Routen prüfen das auch, bei `9f8848e` ohne Folgen (Raids haben keine Routen). `goldMobs` 2 835. Die Gegenprüfung fand
außerdem, dass `common.group_fill` nach einem leeren Punkt nicht weiterfüllte; der Kern würfelt für den nächsten guid
neu. Das ist behoben, ändert bei `9f8848e` aber nichts (keine Gruppe hat nur Chancen unter 100). Die Routen behalten die `spawnMask`-0-Spawns wie EldoUIs Datei
(Deadmines-Pack 3600204 und Mitglieder zweier Packs): ob ein Skript sie im Lauf ruft, zeigt classic-db nicht, die
Skripte des Kerns liegen nicht vor.

## con-6: classic-db `0be6987`

classic-db `0be6987` (2026-12-05) ist zwei Commits neuer als `be949c5`, Ablauf wie im BAUPLAN unter „So geht das nächste
Update“. Neu sind nur `Updates/4895_q.3463_set_them_ablaze.sql` (`quest_template` StartScript/CompleteScript von 3463,
`dbscripts_on_quest_*`) und `Updates/4896_gurubashi_arena_yell.sql` (`broadcast_text`); keine Datei umbenannt, kein
`db_version`, kein neuer Ladefehler. Zwei Neubauten gaben byte-gleiche Momentaufnahmen. Gegen `be949c5` unterscheidet
sich darin nur `quest_template` 3463, Spalte `StartScript` (3463 → 0); die liest kein Generator, `broadcast_text` und die
Skripttabellen exportiert `export.py` gar nicht. Deshalb ändert sich in allen 17 Dateien nur die erste Zeile, dazu in
`Core.lua` `LD.version` „con-6“, `LD.commit` und `LD.build`. `attuneVersion` bleibt „con-2-be949c5“
(`Attunements.lua` hat außer der ersten Zeile denselben Inhalt), ebenso `ItemOverlay.lua` und `ForeverGold.lua`
(`tools/forever/generate.py --only item_overlay,gold_overlay --check`: 0 Abweichungen).

## Aufruf

```sh
# 1. classic-db am Commit aus EldoUI_LootData/Core.lua (LD.commit) holen, außerhalb des Repos
GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/cmangos/classic-db ~/src/classic-db
git -C ~/src/classic-db fetch --depth 1 origin <commit> && git -C ~/src/classic-db checkout <commit>

# 2. Datenbank bauen und die Momentaufnahme schreiben (braucht MariaDB: apt-get install mariadb-server,
#    und Netz zu wago.tools für die Client-Tabellen CreatureSpellData, FactionTemplate und AreaTable)
tools/lootdata/build_db.sh ~/src/classic-db /tmp/lootsnap
#    ohne Netz: die Client-Tabellen aus einem Ordner (<ordner>/CreatureSpellData.csv, FactionTemplate.csv, AreaTable.csv,
#    wie wago.tools sie gibt)
LOOTDATA_CLIENT_CSV=~/src/client-csv tools/lootdata/build_db.sh ~/src/classic-db /tmp/lootsnap

# 3. Dateien erzeugen oder vergleichen (reines Python, ohne Server und ohne Netz)
python3 tools/lootdata/generate.py --db /tmp/lootsnap --check            # nur vergleichen
python3 tools/lootdata/generate.py --db /tmp/lootsnap --check --lines 50 # mehr Diff-Zeilen je Datei
python3 tools/lootdata/generate.py --db /tmp/lootsnap                    # schreiben
python3 tools/lootdata/generate.py --db /tmp/lootsnap --only core --out /tmp/out  # nach /tmp/out schreiben
python3 tools/lootdata/generate.py --db /tmp/lootsnap --check --summary /tmp/sum.md  # Ergebnis je Datei als Markdown

# 4. nach einem neuen Items.lua oder Gold.lua: die Forever-Overlays daraus (Stufe 2, braucht Netz zu wago.tools)
python3 tools/forever/generate.py --check --only item_overlay,gold_overlay

# 5. gibt es einen neueren classic-db-Stand? (Wächter, Netz zu github.com; --build braucht MariaDB und wago.tools)
python3 tools/lootdata/watch_lootdata.py                                 # Trockenlauf: Issue-Text ausgeben
python3 tools/lootdata/watch_lootdata.py --build --work /tmp/lootwatch   # dazu den neuen Commit bauen und vergleichen

python3 tools/lootdata/test_generate.py                                  # Tests (auch in tools/ci/check_all.sh)
python3 tools/lootdata/test_watch_lootdata.py                            # Tests des Wächters (offline)
```

`--data` ist der Ordner, aus dem die anderen Dateien gelesen werden (Standard `EldoUI_LootData`), `--out` der, in
den geschrieben und mit dem verglichen wird (Standard: der `--data`-Ordner). `--lines` wirkt nur mit `--check`.
`--summary <datei>` hängt das Ergebnis als Markdown an die Datei an (jede Datei mit Generator und Ergebnis, die
Warnungen oder der Fehler); der Workflow gibt seine Job-Zusammenfassung an.

Exit-Codes von `generate.py` wie in Stufe 2:

- **0** alles gleich bzw. geschrieben.
- **1** eine Abweichung (`--check`) oder eine `WARNING` (die Dateien werden trotzdem geschrieben): eine Eingabe aus
  `overrides/` passt nicht mehr zur Momentaufnahme (ihre festgehaltene Voraussetzung stimmt nicht mehr, die
  Momentaufnahme hat einen anderen Commit als `version.json`), eine aus dem Datenordner gelesene Datei nennt in
  Zeile 1 einen anderen classic-db-Commit als die Momentaufnahme (ihr Generator lief nicht; EldoUIs Kopfzeile und
  unsere werden erkannt), eine Loot-Bedingung ist nicht eindeutig (unten), ein Quest-Verweis zeigt auf eine Quest,
  die es nicht gibt, eine Quest-Belohnung steht in `LD.items`, aber nicht in `LD.questByItem` (beide unten).
- **2** ein Fehler, dann wird nichts geschrieben: keine oder kaputte Momentaufnahme (auch eine abgeschnittene
  `.tsv.gz`), Tabelle, Spalte oder Datendatei fehlt, ein Override ist kein JSON oder passt nicht zu seinem Schema
  (Meldung mit Dateiname und Stelle), ein Generator liest die Ausgabe eines Generators, der im selben Lauf erst
  nach ihm läuft (falsche Reihenfolge in `GENERATORS`), eine Quest steht in den `quests` zweier Instanzen von
  `Instances.lua`, ein Flügel einer geteilten Karte hat keinen Boss-Spawn dort (`instances`, `routes`), kein Pack
  eines Dungeons enthält einen Boss (`routes`: die Route braucht ihr Gerüst), unbekannter
  Generator, und **jede andere Ausnahme** (mit Traceback). Zu „passt nicht zum Schema“ zählen auch Widersprüche in
  einer Datei selbst (`instances.json`: `instanceOrder` nennt nicht jede Instanz genau einmal, ein Flügel ohne
  passendes `parent`, ein Alias doppelt, eine Quest in zwei Listen;
  `attunements.json`: `attuneOrder` passt nicht zu `attunes`, ein `links`-Ziel fehlt) und ein Wert außerhalb der erlaubten Werte eines Feldes (`instances.json`: `kind` „dungeon“/
  „raid“, `status` „classic“/„seen“/„none“/„announced“; `attunements.json`: `kind` „raid“/„key“/„misc“, `group`
  „raids“/„keys“/„misc“, `side` „Alliance“/„Horde“/„both“, `flags` „a“/„d“/„ad“; `gen/overrides.py`, `OneOf`). Ein
  Tippfehler wie `kind` „Dungeon“ ließe sonst Deadmines still aus `Routes.lua` fallen.

`--check` sagt dazu, wenn nur die erste Zeile abweicht (EldoUIs Kopf statt unserem).

`build_db.sh` holt zuerst die Client-Tabellen und prüft sie (ein Netz- oder Inhaltsfehler kommt so vor dem Aufbau),
verlangt einen sauberen classic-db-Checkout (`git status` leer, auch ohne unversionierte Dateien) und endet bei
jedem Fehler mit Exit-Code 2. Es startet ohne weitere Angaben einen eigenen MariaDB-Server in einem temporären Ordner und beendet ihn
am Ende. Mit `LOOTDATA_MYSQL="mariadb -h127.0.0.1 -uroot -proot"` nimmt es einen laufenden Server (etwa einen Service-Container);
dort legt es die Datenbanken `lootdata_world` und `lootdata_de` neu an. Gemessen im Container
(4 Kerne): rund 55 Sekunden für Aufbau und Export. Zweimal gebaut gibt dieselben Bytes (auch `meta.json` mit dem
Hash der Client-Tabelle).

## Aufbau

| Datei | Was |
|---|---|
| `build_db.sh` | Client-Tabellen holen und prüfen (`export.py --fetch-client`, mit `LOOTDATA_CLIENT_CSV` aus einem Ordner); MariaDB: Dump, `Updates/[0-9]*.sql`, `Updates/Instances/[0-9]*.sql` in `lootdata_world` (der erste Fehler bricht ab, ein Ordner ohne Dateien auch); `locales/German/*.sql` und danach `locales/OtherLocales_cmangos_fixes.sql` in `lootdata_de` (utf8mb4, `--force`; nur der bekannte Fehler geht durch und wird genannt, erkannt an Datei **und** Fehlermeldung); seit format 2 keine chinesischen Locales; dann `export.py` |
| `export.py` | schreibt die Tabellen als `<db>.<tabelle>.tsv.gz` (db: `world`, `de`), dazu die Client-Tabellen, die classic-db fehlen, als `client.<tabelle>.tsv.gz` (`CreatureSpellData`, `FactionTemplate` und `AreaTable`, von wago.tools über `tools/forever/wago.py`, Produkt `wow_classic_era`, Build `CLIENT_BUILD` 1.15.9.70576; ohne Netz mit `--client-csv <ordner>`), und `meta.json` (Commit, Datum, Server, Client-Build und sha256 je Client-Tabelle, Spalten, Schlüssel, Zeilenzahlen). Erst in einen temporären Ordner, der bei Erfolg die alte Momentaufnahme ersetzt; jeder Fehler: Exit-Code 2 |
| `generate.py` | `--db`, `--check`, `--only`, `--data`, `--out`, `--lines`; ruft die Generatoren aus `gen/` auf: `attunements`, `instances`, `quests`, `vendors`, `recipes`, `world`, `creatures`, `events`, `spawns`, `services`, `sources`, `items`, `routes`, `gold`, `locale`, `core` |
| `gen/common.py` | Leser der Momentaufnahme (eine fehlende Spalte ist ein Fehler mit Tabellenname), Fehlerklassen, Kopfzeile und ihr Commit, Lua-Ausgabe (Quoting, Zahlen, sortierte Schlüssel), Zählen der Einträge, Gemeinsames (`NOT_GEAR`, `CHEST`, `int_`) |
| `gen/inputs.py` | liest die Felder von `LD.quests`, `LD.journey` und `LD.attunes`, die andere Generatoren brauchen (ein Leser für `items`, `creatures`, `vendors` und `sources`; `quests` nimmt daraus die Feldnummern von `LD.attunes`); das gestellte Item einer Quest aus der Momentaufnahme (`SrcItemId`) |
| `gen/overrides.py` | liest `overrides/*.json` und prüft jede Datei gegen ihr Schema (erlaubte Schlüssel, Typen, Listen, `true`/`false`) |
| `gen/attunements.py` | `Attunements.lua`: `LD.attuneVersion` (aus `overrides/version.json`), `LD.attunes`, `attuneOrder`, `attuneForever` (aus `overrides/attunements.json`), `LD.attuneSteps`, `LD.classChains` (Regeln unten) |
| `gen/instances.py` | `Instances.lua`: `LD.instances`, `instanceOrder`, `groups` (Regeln unten); `access()`, die Zugänge, nutzt auch `attunements` |
| `gen/events.py` | `Events.lua`: `LD.events` (Regeln unten); `event_quests()`, die Event-Quests, nutzt auch `quests` |
| `gen/quests.py` | `Quests.lua` (`LD.quests`, `questText`, `questByItem`, `tokens`, `questClosedBy`, `questEligibilityUnknown`) und `Journey.lua` (`LD.journey`), Regeln unten; `Selection` und `named_items()` nutzt auch `instances` |
| `gen/vendors.py` | `Vendors.lua`: `LD.vendors`, `LD.vendorByItem`, `LD.price` (Regeln unten) |
| `gen/recipes.py` | `Recipes.lua`: `LD.crafts`, `LD.trainer`, `LD.trainerSets` (Regeln unten) |
| `gen/world.py` | `World.lua`: `LD.worldDrops`, `LD.rares`, `LD.worldMobs` (Regeln unten) |
| `gen/camps.py` | fasst die Spawns einer Kreatur oder eines Objekts zu höchstens 3 Camps zusammen (Regel unten); geteilt von spawns und services |
| `gen/spawns.py` | `Spawns.lua`: `LD.spawns`, `LD.objectSpawns` (Regeln unten) |
| `gen/services.py` | `Services.lua`: `LD.services`, `LD.serviceExtras` (Regeln unten) |
| `gen/sources.py` | `Sources.lua`: `LD.sources`, eine Zusammenfassung der anderen Tabellen (Regeln unten) |
| `gen/routes.py` | `Routes.lua`: `LD.routePacks`, `LD.routeShipped`, `LD.routeMobs` (Regeln unten) |
| `gen/items.py` | `Items.lua`: `LD.items` (Regeln unten) und `LD.itemNotes` aus `overrides/notes.json`; `with_source()`, die Regel für Quest-Belohnungen und Crafts, die `quests` und `sources` teilen |
| `gen/gold.py` | `Gold.lua`: `LD.goldFormat`, `LD.goldMobs`, `goldRefs`, `goldItems`, `goldNames`, `goldSpawns`, `goldLoot`, `goldFish`, `goldFishItems` für den Gold-Farm-Guide (Regeln unten) |
| `gen/locale.py` | `Locale/deDE.lua`: `LD.L.items`, `.mobs`, `.objects`, `.quests`, `.questText` (Regeln unten) |
| `gen/loot.py` | Dropchancen von Kreaturen, Objekten und Referenzen (Regel unten); geteilt von creatures, world und instances |
| `gen/creatures.py` | `Creatures.lua`: `LD.mobs`, `LD.tameSpells`, `LD.loot`, `LD.objects` (Regeln unten); `object_loot()`, was die Objekte geben, nutzt `sources` |
| `gen/core.py` | `Core.lua`: Version (aus `overrides/version.json`), Format, Commit, Datum, Zählungen (aus den anderen Dateien) |
| `gen/luaread.py` | liest Lua-Literale der Datendateien zurück (für `overrides/extract.py` und Tests) |
| `overrides/` | handgepflegte Eingaben als JSON (GPL-3.0-or-later, [`overrides/README.md`](overrides/README.md)); `extract.py` zieht sie einmalig aus den heutigen Lua-Dateien. Bisher: `notes.json` (`itemNotes`) und, von Hand und nicht aus den Lua-Dateien (`extract.HAND_KEPT`), `quests.json` (benannte Ausnahmen der Quest-Auswahl und von `questByItem`, je mit Begründung), `world.json`
(benannte Ausnahmen von `LD.worldDrops`), `gold.json` (Items, die `Gold.lua` nicht zählt, weil Forever sie nicht hat), `spawns.json` und `services.json` (benannte Ausnahmen von `Spawns.lua` und
`Services.lua`), `names_de.json` (benannte Korrekturen kaputter deutscher Namen aus classic-db, für `Locale/deDE.lua`) und `version.json` (`LD.version`, `attuneVersion` und der Commit, für den sie gelten); aus den Lua-Dateien gezogen und danach von Hand eingegrenzt: `instances.json`, `attunements.json` (Abschnitt unten) |
| `fixtures/snapshot/` | kleine Momentaufnahme für `test_generate.py` |
| `watch_lootdata.py` | der classic-db-Wächter (unten); die Issue-Anfragen teilt er mit dem Forever-Wächter über `tools/ci/gh_issues.py` |
| `test_watch_lootdata.py` | Offline-Tests des Wächters: ein classic-db als Git-Ordner über `file://`, ein Stand-in für GitHub |

**Momentaufnahme:** je Tabelle eine Kopfzeile mit den Spaltennamen, dann eine Zeile je Datensatz, sortiert nach
Primärschlüssel und danach allen Spalten. `NULL` ist `\N`; Backslash, Tab, Zeilenumbruch, Wagenrücklauf und NUL
stehen als `\\`, `\t`, `\n`, `\r`, `\0`. Zahlen so, wie der Server sie schreibt (FLOAT `7.5472`). Die gzip-Dateien
tragen weder Namen noch Zeit. Sie gehört nicht ins Repo.

**Kopfzeile** jeder erzeugten Datei (bis format 1 die einzige Zeile, die von EldoUIs Fassung abweichen durfte):
`-- Generated by tools/lootdata/generate.py from cmangos/classic-db @ <commit>. Licensed GPL-3.0-or-later.
Classic values; WoW: Forever may differ.`

## Workflow und Wächter

**Workflow** [`.github/workflows/lootdata.yml`](../../.github/workflows/lootdata.yml) (Actions > Loot-Daten), von
Hand, wöchentlich (montags) und bei Pull Requests, die ändern, was der Prüf-Job liest: `tools/lootdata/`,
`tools/forever/wago.py`, `tools/forever/generate.py`, `tools/forever/gen/`, `EldoUI_LootData/`,
`EldoUI/Data/ItemOverlay.lua` oder die Workflow-Datei. GitHub plant den Zeitplan nur auf `main`. Jeder Checkout
mit `persist-credentials: false`. Job „Loot-Daten neu erzeugen und vergleichen“:

1. `LD.commit` aus `EldoUI_LootData/Core.lua` lesen.
2. MariaDB aus Ubuntus Paketen (`mariadb-server-core`, `mariadb-client-core`; 10.11, wie lokal; apt entfernt dabei
   das vorinstallierte MySQL 8 des Runners). `build_db.sh` startet damit seinen eigenen Server, genau wie lokal.
   Gewählt statt eines Service-Containers: Der Container bringt seine eigene Konfiguration mit (Zeichensatz,
   Kollation, Dateizugriff) und braucht einen Client und ein Passwort; der Weg über `LOOTDATA_MYSQL` bleibt, läuft
   aber lokal nie. Der eigene Server ist der Weg, der byte-genau geprüft ist.
3. classic-db genau an diesem Commit holen: `git init`, `git fetch --depth 1` des Commits, ohne LFS-Dateien
   (`GIT_LFS_SKIP_SMUDGE=1`).
4. `build_db.sh`, 5. `generate.py --db <snap> --check --summary …`, 6. `tools/forever/generate.py --only
   item_overlay,gold_overlay --check` (die Overlays sind *Forever − `Items.lua`* und *Forever − `Gold.lua`* und folgen
   den Loot-Daten; BAUPLAN Abschnitt 7).

Die Job-Zusammenfassung nennt den Commit, die Dauer jedes Schritts und das Ergebnis je Datei (scheitert der Bau,
das Ende des Logs von `build_db.sh`); die Momentaufnahme (rund 13 MB) liegt 7 Tage als Artefakt
`lootdata-snapshot-<commit>` bei. Nichts davon kommt ins Repo. Eine Abweichung, eine `WARNING` oder ein Fehler
macht den Lauf rot. Lokal nachgestellt (Container, 4 Kerne, MariaDB schon installiert): Commit 0 s, MariaDB 3 s,
classic-db 2 s, `build_db.sh` 55 s, `--check` 55 s, Overlay 2 s; auf GitHub kommen rund eine Minute für apt dazu.

**Netz:** `build_db.sh` holt die Client-Tabellen `CreatureSpellData`, `FactionTemplate` und `AreaTable` von wago.tools und prüft
ihren sha256
(`export.py`). Antwortet wago.tools nicht, endet der Lauf rot mit „wago.tools is not reachable or does not answer
(…). Without wago.tools: … LOOTDATA_CLIENT_CSV=<folder>“; lehnt es ab (HTTP 403 und andere 4xx), ist es überlastet
(429) oder hat es selbst einen Fehler (5xx), sagt die Meldung das statt „not reachable“. Hat die Tabelle andere
Zeilen: „sha256 …, expected …“ mit demselben Ausweg. Der Ausweg ist ein lokaler Bau mit `LOOTDATA_CLIENT_CSV=<ordner>`
(darin `CreatureSpellData.csv`, `FactionTemplate.csv` und `AreaTable.csv`, wie wago.tools sie gibt), oder, nach einem Blick auf die Zeilen, der neue Hash
bewusst in `CLIENT_SHA256`. Schritt 6 liest ebenfalls wago.tools (die Forever-Tabellen). classic-db kommt von
github.com.

**Sicherheit beim Bauen:** Die SQL-Dateien kommen aus classic-db. Der eigene Server von `build_db.sh` läuft mit
`--secure-file-priv` auf einem leeren eigenen Ordner und ohne `LOAD DATA LOCAL` (Server und Client): Ein
`SELECT … INTO DUMPFILE` scheitert, `LOAD_FILE()` gibt NULL. Gebraucht wird beides nicht (keine classic-db-Datei
bei `ec4f596` und `be949c5` nutzt es), und die Momentaufnahme bleibt byte-gleich. `export.py` und `generate.py`
laufen mit `python3 -I`.

**Wächter** `watch_lootdata.py`, im selben Workflow, nur im Zeitplan und von Hand (nicht bei Pull Requests), in
**zwei Jobs**, weil der Neubau classic-dbs SQL ausführt und dabei kein Recht haben soll, Issues zu schreiben:

- *„classic-db-Wächter (prüfen und bauen)“* (`contents: read`, `issues: read`): `--status` vergleicht
  `git ls-remote https://github.com/cmangos/classic-db HEAD` mit `LD.commit` und liest die Issues; nur wenn ein
  Issue einen neuen Text braucht, folgen apt, der Neubau und `--report` (ohne Token: kein Unterprozess, weder git
  noch `build_db.sh` noch `generate.py`, bekommt `GITHUB_TOKEN` oder andere `GITHUB_*`/`ACTIONS_*`-Werte). Der
  Bericht (`report.json` und `report.md`) geht als Artefakt an den nächsten Job.
- *„classic-db-Wächter (Issue)“* (`issues: write`, `needs` den ersten): liest nur den Bericht (geprüft: Commits,
  Länge, Marker), führt kein git und kein SQL aus und legt das Issue an, aktualisiert oder schließt es.

Was der Bericht enthält:

- Den Commit-Bereich mit Datum und Link. Die Abstammung kommt aus `git rev-list` (Verlauf bis einen Tag vor dem
  älteren Commit): HEAD ist neuer (Nachfahre: „N Commits neuer“), älter (Vorfahre, auch am selben Tag: ein
  Fehler, kein Issue) oder auseinandergelaufen (etwa nach einem Force-Push: steht deutlich im Bericht und im Titel).
- Die Update-Dateien in `Updates/` und `Updates/Instances/` (`[0-9]*.sql`): neu, umbenannt (die
  **Ladereihenfolge** hat sich geändert), geändert, entfernt (auch eine Umbenennung aus dem Ordner heraus). Neue,
  geänderte und umbenannte Dateien liest er ganz in der Fassung von HEAD, entfernte in der von `LD.commit`; eine
  geänderte Zeile mitten in einem langen `INSERT … VALUES` hat kein eigenes Schlüsselwort. Jede Anweisung
  `UPDATE`, `INSERT`, `REPLACE`, `DELETE`, `TRUNCATE`, `ALTER`, `CREATE`, `DROP`, `RENAME TABLE` nennt eine
  Tabelle (Strings, Kommentare und `ON DUPLICATE KEY UPDATE` zählen nicht). Gelistet werden die Tabellen, die die
  Generatoren lesen (`TABLES` in `gen/*.py`), mit Zahl der Anweisungen und Dateien; die anderen nur gezählt.
  Gezählt sind Anweisungen in diesen Dateien, nicht nur geänderte; findet er keine, steht „Keine erkannt“.
- Die weiteren Quellen, die `build_db.sh` lädt, als eigene Zeilen: `Full_DB/`, `locales/German/`,
  `locales/OtherLocales_cmangos_fixes.sql` (nicht nach Tabellen ausgewertet; die chinesischen Locales seit format 2
  nicht mehr).
- Den Namen des Core-Updates, wenn `db_version` ein neues verlangt.
- Mit `--build` (im Workflow an): die geänderten Zeilen je Datei aus `generate.py --check` am neuen Commit (Dateien,
  bei denen nur die erste Zeile abweicht, getrennt) und die Warnungen. Exit-Code 1 des Generators (Abweichung,
  Warnung) ist das Erwartete; nur ein gescheiterter Bau oder Exit-Code 2 ist ein Fehler, steht im Bericht und macht
  den Lauf rot.

Text aus classic-db (Commit-Betreffe, Dateinamen) geht durch `tools/ci/gh_issues.py` (`defang`, `code`): keine
`@`-Erwähnung, keine `#12`- oder `owner/repo#12`-Verweise, HTML als Text, Markdown maskiert. Der Issue-Job wendet
`neutralize` noch einmal auf den ganzen Text an. Der Forever-Wächter nutzt dieselbe Funktion.

**Issues** (Label `classic-db`, Marker `<!-- lootdata-watch:<LD.commit>..<HEAD> -->`): **ein Issue je
`LD.commit`**. Ist es offen, folgt es dem neuesten HEAD (Titel und Text werden ersetzt). Ist es geschlossen, bleibt
es zu; sein Text folgt still, und es gibt kein zweites Issue für denselben `LD.commit`. Derselbe HEAD ändert nichts
(und baut nicht). Hat sich `LD.commit` geändert, schließt der Wächter die offenen Issues des alten Stands mit einem
kurzen Kommentar, auch wenn HEAD gleich dem neuen `LD.commit` ist.

Lokal: ohne Schalter ein Trockenlauf, der den Issue-Text ausgibt (`--build` baut dazu); `--report <datei>` schreibt
den Bericht, `--from-report <datei>` ohne `--issues` zeigt, was der Issue-Job schreiben würde. Kein automatischer PR:
Ein neuer Stand braucht einen Blick ins Spiel (BAUPLAN, „So geht das nächste Update“). Exit-Code 0
erledigt, 1 ein Problem (classic-db oder GitHub nicht erreichbar, HEAD älter als `LD.commit`, Bau oder Generator
gescheitert, ein kaputter Bericht).

## Instances.lua, Attunements.lua und Events.lua (gen/instances.py, gen/attunements.py, gen/events.py)

Alle drei byte-genau (bis auf die erste Zeile). Was classic-db nicht hergibt, steht als JSON in `overrides/`
(einmalig mit `overrides/extract.py` aus den Lua-Dateien gezogen, danach eingegrenzt); alles andere kommt aus der
Momentaufnahme.

**Von Hand und warum** (classic-db kennt diese Begriffe nicht):

| Datei | Hand-Felder | Grund |
|---|---|---|
| `instances.json` | je Instanz `name`, `map`, `kind`, `min`/`max`, `size`, `status`, `aliases`, `parent`, `area` (nur für die Zonenregel, nicht in `Instances.lua`); die Bosse in ihrer Reihenfolge mit `also`, `object`, `rare`; `instanceOrder`; `groups` (`name`, `aliases`, `wings`) | Anzeige-Namen, Stufenempfehlung, Suchbegriffe und die Aufteilung einer Karte in Flügel stehen nirgends in classic-db; die Boss-Reihenfolge weicht von der des Clients (`DungeonEncounter`) ab |
| `instances.json` `quests` | 229 Quests, die die Zonenregel nicht dorthin stellt (unten) | keine Regel gefunden |
| `attunements.json` | die 13 Ziele (`kind`, `group`, `side`, `instance`, Stufen, Zielquests und -items, Ruf, `links`, `flags`), `attuneOrder`, `attuneForever` (leer) | was als Zugang zählt, ist eine Auswahl |
| `attunements.json` `notClassChain` | 4 Ketten | benannte Ausnahmen der Kettenregel (unten) |
| `version.json` | `attuneVersion` | Gildenabgleich (BAUPLAN, Entscheidungen 6; eigenes Schema seit format 2) |

**`LD.instances`** (33 von 33):

1. **`access`** aus `areatrigger_teleport`: alle Trigger in die Karte der Instanz; die höchste `required_level`,
   alle `required_item`/`required_item2` und `required_quest_done` (Molten Core: die Quest 7848 kommt vom
   Fenster-Eingang 3528, der normale Eingang 2886 verlangt keine). Ohne Trigger kein `access`.
2. **Boss-`loot`:** die `LD.loot`-Einträge (`creatures.LootRule`) von `npc` und jedem `also` und der
   `creatures.LootRule.object_entry()` von `object` (die Truhe nach dem Kampf; bis format 1 stand das als `LD.objectLoot` in `Creatures.lua`); ein Item aus mehreren nimmt die beste Chance (beim
   Gleichstand die erste Quelle). Sortiert wie `LD.loot` (gerundete Chance absteigend, dann Item). 272 Bosse, alle.
3. **`trash`** `item:chance:npc`: je Item die Kreatur der Instanz, die kein Boss ist (`npc`/`also` irgendeiner
   Instanz), mit der besten exakten Chance (`LootRule`; beim Gleichstand die kleinere ID); 483 Einträge, alle. Die
   Kreaturen einer Instanz sind die mit einem Spawn auf ihrer Karte. Auf geteilten Karten (Scharlachrotes Kloster,
   Düsterbruch, Stratholme, Schwarzfelsspitze) gehört eine Kreatur zu dem Flügel mit der **kleinsten Summe** über
   ihre Spawns dort der Abstände zum nächsten Boss-Spawn (`npc` oder `also`) des Flügels; beim Gleichstand der
   erste in `instanceOrder`. Der Abstand ist derselbe wie bei den Routen (`common.weighted`, die Höhe zählt
   doppelt: √(dx² + dy² + (2·dz)²)). Eine Kreatur mit Spawns auf zwei Instanzkarten (Kleintiere) zählt für keine.
4. **`quests`** sortiert nach `QuestLevel`, dann ID (das ist die Reihenfolge der Datei, keine Hand-Reihenfolge). Welche
   Quests: `ZoneOrSort` = eine `area` der Instanz; gehört das Gebiet mehreren Flügeln einer Gruppe, bekommt die
   Gruppe die Quest. Dazu die Hand-Liste je Instanz oder Gruppe; eine Quest dort steht nur dort.

Die `LootRule` braucht, was `LD.quests` nennt, und die Weltdrops, bevor `quests` und `world` laufen: `instances` baut
`quests.Selection` auf den eigenen Quest-Listen (mit den Event-Quests aus `gen/events.py` und `Attunements.lua`) und
nimmt `world.world_drops()` aus der Momentaufnahme (`world` nutzt dasselbe Ergebnis wieder). Daher steht `instances`
nach `attunements` und vor `quests`, `vendors`, `world`, `creatures` und `spawns`.

**`LD.attunes`:** die Ziele aus `attunements.json`, als Text mit leeren Feldern am Ende weggelassen. **`doorQuest`**
(Feld 11) wird abgeleitet: bei einem Raid-Ziel (`kind` „raid“) die Quests, die die Tür der Instanz verlangt
(`access`), soweit sie keine Zielquests sind: Naxxramas 9378 (Molten Core und Blackwing Lair verlangen ihre Zielquest,
Onyxias Hort ein Item; die Aqual-Essenz, `kind` „misc“, hat keine Tür).

**`LD.attuneSteps`** (11 von 11; die zwei Ziele ohne Quest haben keinen Eintrag): die Zielquests, bei einem Ziel nur mit
Items die Quests, die ein Zielitem als `RewItemId` geben und die die Seite annehmen kann (`RequiredRaces` 0 oder mit
einer Rasse der Seite: Onyxia Allianz 6502, Horde 6602). Dann jede Quest, die davor erledigt sein muss
(`PrevQuestId` > 0 und die Quests, deren `NextQuestId` hierher zeigt; wiederholt). Sortiert nach Stufe (längster Weg
von einer Quest ohne Vorgänger), dann ID: Onyxia Allianz 16 Schritte, Zepter 22.

**`LD.classChains`** (83 von 83 Ketten, Zeichen für Zeichen): Quests, die über `PrevQuestId` (beide Vorzeichen),
`NextQuestId` oder `NextQuestInChain` verbunden sind, als zusammenhängende Gruppen über **alle** Quests; eine Gruppe aus
mindestens zwei Quests, die alle dasselbe `RequiredClasses` einer einzigen Klasse haben, ist eine Kette dieser Klasse
(eine Verbindung zu einer Quest für alle, etwa Vile Familiars 1499 → 794, nimmt die Gruppe heraus). In der Kette nach
Stufe (wie oben, über `PrevQuestId` beider Vorzeichen und `NextQuestId`), dann ID; die Ketten einer Klasse nach dem
`QuestLevel` der letzten Quest, dann der ersten Quest. Breadcrumbs verbinden nicht (sonst wüchsen drei Ketten um je
eine Quest, die EldoUI nicht führt). Eine Gruppe, deren Quests alle Breadcrumbs sind, ist keine Kette (Schurke
2259/2260 und 2298/2299, die nach 2281 führen; keine Kette von EldoUI besteht nur aus Breadcrumbs). Die Regel gibt
dann noch 4 Ketten mehr als EldoUI; `notClassChain` nimmt sie heraus.

**`LD.events`** (32 von 67, keine zu viel):

- **Welche:** jedes Event mit Quests, Händlern oder Mobs (unten); die 35 anderen haben nichts davon (Noblegarden nur
  Objekte, die Call-to-Arms-, Edge-of-Madness- und Ressourcen-Events nichts, was der Guide zeigt).
- **`name`** = `description` ohne Leerzeichen am Ende und ohne einen datierten Teil „ - <Monat> <Jahr>“
  („Darkmoon Faire (Mulgore) - June 2020 - Building Stage 1“ → „… - Building Stage 1“); danach fällt ein letzter Teil
  „ - X“ weg, wenn X mit dem Namen vor „ (“ (im ersten Teil) beginnt („Darkmoon Faire (Mulgore) - Darkmoon Faire
  Open“ → „Darkmoon Faire (Mulgore)“, Events 4 und 5). Ohne benannte Ausnahme (bis P8 standen die beiden Namen in
  `overrides/events.json`).
- **`holiday`** = `holiday` (0 bleibt weg). `every` und `length` (Zeitplan) stehen seit format 2 nicht mehr drin.
- **`quests`:** `game_event_quest` und jede Quest, die eine Kreatur des Events gibt (`game_event_creature` mit
  positivem Event, die guid über `spawn_guids`: `creature.id`, `creature_spawn_entry`, Spawngruppen;
  `creature_questrelation`). Quests von Event-Objekten zählen nicht.
- **`vendors`**, **`mobs`:** die Kreaturen des Events, die `LD.vendors` (`Vendors.lua`) bzw. `LD.loot`
  (`Creatures.lua`) führt. Eine einfachere Regel trifft nicht: 3 Event-Kreaturen haben Loot nach der `LootRule`,
  stehen aber nicht in `LD.mobs` (Watery Invader 14458, Blazing Invader 14460, Supreme Silithid Flayer 15759).

Deshalb steht `events` nach `vendors` und `creatures`; `quests` liest `Events.lua` nicht mehr, sondern nimmt die
Event-Quests aus `events.event_quests()` (nur die Momentaufnahme).

**Prüfungen** (`WARNING`, Exit-Code 1, die Dateien werden trotzdem geschrieben): Karte nicht in `instance_template`,
Boss-NPC oder Objekt fehlt, eine Kreatur mit Loot auf einer Instanzkarte, die ein Boss ist (Rang 3 oder Kredit in
`instance_encounters`), aber in keiner Instanz steht, eine Hand-Quest fehlt oder steht schon durch die Zonenregel
dort, eine Kreatur mit Loot auf zwei Instanzkarten; Zielquest, -item,
Instanz oder Fraktion eines Ziels fehlt, `notClassChain` nicht mehr nötig, eine Zugangs-Fraktion, die keine Quest- oder Kill-Ruf-Zeile von classic-db nennt
(classic-db hat keine Fraktionstabelle; `attunements.factions()`). Laufzeit der drei zusammen rund
11 s (davon `instances` 10 s: `Selection` und `LootRule` noch einmal). Der volle `--check` über alle 16 Dateien braucht
rund 42 bis 52 s, je nach Container (gemessen mit 4 Kernen: 42 s; ein zweiter Container: 52 s); seit `Gold.lua` (17
Dateien) rund 50 s, `--only gold` allein 4 s.

## Quests.lua und Journey.lua (gen/quests.py)

Beide Dateien byte-genau, mit drei benannten Ausnahmen (`overrides/quests.json`, unten). Jede der 4 245 Quests von
classic-db steht nach Regel in genau einer Liste: 2 957 in `LD.quests`, 1 177 in `LD.journey`, 111 in keiner.

**`LD.quests`** (die Quests, mit denen der Loot Guide arbeitet; 25 Felder, format 1: 28):

1. **Saaten:** die Quest gibt Ausrüstung (Wahl- oder feste Belohnung mit einem Slot außer keinem, Hemd, Tasche,
   Wappenrock, Munition; jede Qualität), sie hat einen `instanceKey`, oder sie ist eine Event-Quest
   (`events.event_quests()`, dieselbe Regel wie `LD.events[].quests`), oder `LD.classChains` oder die Ziel-Quests
   von `LD.attunes` (Feld 6, beide `Attunements.lua`) nennen sie.
2. **Ketten:** dazu, was vor einer Quest von `LD.quests` kommt (ihre `PrevQuestId` > 0 und jede Quest, deren
   `NextQuestId` sie nennt) und die nächste der Kette (`NextQuestInChain`), wiederholt. Danach kommen die
   **Breadcrumbs** (`BreadcrumbForQuestId`) dieser Quests dazu, ihre eigene Kette aber nicht (sonst 10 Quests zu
   viel, z. B. 62/76 vor dem Breadcrumb 239). Die zwei Schritte machen das Ergebnis unabhängig von der Reihenfolge:
   ein Breadcrumb, das zugleich Glied einer Kette ist, bekommt seine Kette immer (die frühere Fassung in einem
   Durchgang verlor sie, wenn sie die Quest zuerst als Breadcrumb erreichte; bei `ec4f596` ohne Wirkung).
3. Ob die Quest einen Geber hat und ihre `Method` zählen nicht: 8 Quests von `LD.quests` haben keinen Geber (614, 615,
   618, 1318, 7181, 7202, 7221, 7222), 7181 und 7202 sind Method 1.

**`LD.journey`**: jede andere Quest mit einem Geber (`creature_questrelation`, `gameobject_questrelation`,
`item_template.startquest`), die nicht abgeschaltet ist (`Method` 1). **Keine Liste**: der Rest, 111 Quests ohne
Geber oder mit Method 1 (die alten Schlachtfeld- und Alterac-Quests, 7361–7368 und andere).

**Felder** wie `quest_template` (Titel ohne Leerzeichen am Ende; 0 ist leer, außer bei Stufen und `zoneOrSort`):

- `instanceKey`: die Instanz (oder Flügelgruppe) aus `LD.instances`/`LD.groups` (`Instances.lua`), deren `quests` die
  Quest nennt; 2 957 von 2 957 getroffen (Zone und Karte allein treffen 225 nicht).
- `allOf`/`anyOf`: was vorher erledigt sein muss (`PrevQuestId` > 0 und jede Quest, deren `NextQuestId` hierher
  zeigt): eine Quest einer Exklusivgruppe < 0 („alle der Gruppe“) kommt nach `allOf`, die anderen nach `anyOf`; eine
  einzelne allein ist `allOf` (wie mangos-classic: aus der Liste genügt eine). `activeQuest` = −`PrevQuestId`, wenn < 0.
  (`exclusiveGroup`, `providedItem` und `maxRep` stehen seit format 2 nicht mehr im Datensatz.)
- `starts`/`ends`: `n<npc>`, `o<objekt>`, `i<item>`, sortiert nach Art (i, n, o) und Nummer. `reqTargets` in
  Slot-Reihenfolge, `o` für eine negative `ReqCreatureOrGOId`.
- Ein `PrevQuestId`, `NextQuestInChain` oder `BreadcrumbForQuestId`, das auf eine Quest zeigt, die es nicht gibt,
  steht unverändert in `allOf`/`anyOf`/`activeQuest`, `nextInChain`, `breadcrumbFor` und `LD.questClosedBy`;
  `generate.py` gibt dafür eine `WARNING` (bei `ec4f596` und `04bc476` keiner).
- `LD.journey` hat 18 dieser Felder; Flag `r` = wiederholbar (`SpecialFlags` Bit 1), `u` = kein Geber in der Welt: kein
  Item gibt die Quest und kein gebender NPC oder Objekt hat einen Spawn (`creatures.spawn_guids`/`object_guids`; ohne
  „Item zählt als Geber“ hätten 113 Quests ein `u` zu viel).

**`LD.questText`**: `Objectives` ohne Leerzeichen am Ende, für die Quests von `LD.quests`, die einen Text haben
(17 Texte enden in classic-db mit einem Leerzeichen).

**`LD.questByItem`**: je Belohnungs-Item der Quests von `LD.quests` die Quests, wenn `LD.items` das Item führt. Da
`Items.lua` erst nach dieser Datei entsteht, rechnet `quests` die Regel von `items` aus der Momentaufnahme nach:
`items.kept()`, von `LD.quests` (verlangt, gestellt, Starter) oder `LD.attunes` (Ziel) genannt, Ausrüstung ab
Qualität 1, oder Qualität ab 3 (`items.with_source()`). Die beiden letzten Punkte sind, was `Sources.lua` zu
`LD.items` beiträgt: `sources` nennt genau die Items von `LD.questByItem` (`q`/`c`) und für die Crafts dieselbe Regel
(`k`). Das ist eine **Annäherung** an „`LD.items` führt das Item“: ein Belohnungs-Item, das nur über `v`, `w` oder
`n`/`o` von `Sources.lua` in `LD.items` kommt, fehlte in `LD.questByItem` (bei `ec4f596` und `04bc476` keins).
`items` prüft das nach: jede Belohnung von `LD.quests`, die `LD.items` führt und `LD.questByItem` nicht (außer
`notQuestByItem`), ist eine `WARNING`.

**`LD.tokens`**: ein Item, das eine Quest von `LD.quests` verlangt, ist ein Token, wenn es selbst keine Ausrüstung
ist, kein Handwerksgut (Klasse 7), Qualität ab 2 hat und die Quest Ausrüstung ab Qualität 3 gibt; der Token führt
diese Ausrüstung mit der Klassenmaske der Quest (`RequiredClasses`), sortiert nach Maske und Item.

**`LD.questClosedBy`** (für jede Quest der DB): was die Quest für immer schließt: die nächste der Kette
(`NextQuestInChain`), die Quest, für die sie ein Breadcrumb ist, und die anderen Quests ihrer Exklusivgruppe > 0.

**`LD.questEligibilityUnknown`** (für jede Quest der DB): `requiredcondition`, `requiredskill`,
`requiredminrepfaction`, `requiredmaxrepfaction`, `maxlevel` (`MaxLevel` unter 255), in dieser Reihenfolge.

`quests` liest dafür `Attunements.lua` und `Instances.lua` über `data(path)`; ihre Generatoren (P7) laufen vor
`quests` und lesen `Quests.lua` und `Journey.lua` nicht (BAUPLAN, Abhängigkeiten). Die Event-Quests nimmt `quests` aus
`gen/events.py` (die Momentaufnahme allein), weil `Events.lua` erst nach `creatures` entsteht. `creatures` und
`items` lesen `Quests.lua`/`Journey.lua` und kommen danach.

## World.lua (gen/world.py)

Alle vier Abschnitte byte-genau; `LD.worldDrops` mit 11 benannten Ausnahmen (`overrides/world.json`, unten).

Die Chancen kommen aus `gen/loot.py`, hier **mit** den Weltdrop-Tabellen 60000–60999 (`Loot(snap, world_refs=True)`).
Ein Paar Kreatur–Item mit einem Event-Weg (`Chance.event`) fällt ganz weg: `loot.py` führt die Wege eines Paars
zusammen und setzt `event`, sobald einer über eine Zeile geht, die nur mit einem Event gilt; ein normaler Weg daneben
ginge mit verloren. Bei `ec4f596` hat kein Paar beides (nur die Event-Wege wegzulassen gibt dieselben Chancen).
Gespawnt heißt: `spawn_guids` von Creatures gibt
der Kreatur einen Spawn; in der offenen Welt: ein Spawn auf Karte 0 oder 1.

**`LD.worldDrops`** `itemID = "minLevel-maxLevel:chance"` für Waffen, Rüstung und Rezepte (Klasse 2, 4, 9) ab
Qualität 2. Die **Niedrig-Dropper** eines Items sind die gespawnten Kreaturen, die es mit weniger als 2 % geben (die
Schwelle von `LD.loot`). Ein Item ist ein Weltdrop, wenn

1. es einen Niedrig-Dropper hat;
2. eine gespawnte Kreatur, die es gibt (gleich mit welcher Chance), in der offenen Welt steht;
3. ein Niedrig-Dropper es über eine Referenztabelle bekommt oder es mindestens 8 Niedrig-Dropper hat;

außer den Items von `overrides/world.json` (`notWorldDrop`). Jedes Item der Tabellen 60000–60999 erfüllt alle drei; eine
eigene Regel für sie braucht es nicht. Regel 2 trennt die Zone-Drops der Dungeons: stehen deren Kreaturen auch draußen
(Scarlet Monastery, Uldaman, Blackrock Depths, Gnomeregan, …), sind es Weltdrops, stehen sie nur drinnen (Zul'Farrak,
Razorfen Kraul, Scholomance, Stratholme), nicht. Regel 3 lässt Ausrüstung weg, die wenige Kreaturen der offenen Welt
direkt fallen lassen (höchstens 7), und nimmt die Items auf, die viele direkt geben (Recipe: Wildvine Potion 46,
Recipe: Savory Deviate Delight 119, Pendant of Myzrael 310).

- `minLevel-maxLevel`: das 5. und das 95. Perzentil der Stufen der Niedrig-Dropper, `MinLevel` und `MaxLevel` jeder
  Kreatur in einer sortierten Liste `xs`: `xs[round(p · (len − 1))]`. Die Liste hat immer gerade Länge, `p · (len − 1)`
  endet also nie auf ,5; die Rundungsart spielt keine Rolle (Beispiel 647: 53–60 bei Rohspanne 38–63).
  Das Band ist belegt: 5/95 mit kaufmännischer Rundung trifft alle 2 923; das nächstbeste, 4/95 aufgerundet, trifft
  2 704, 10/90 trifft 146.
- `chance`: der Median der Chancen der Niedrig-Dropper (bei gerader Zahl das Mittel der beiden mittleren), geschrieben
  wie jede Chance (Prozent, eine Nachkommastelle, mindestens 0.05). Ob bei gerader Zahl der untere, der obere oder der
  Mittelwert gemeint ist, sagen die Daten nicht (alle drei treffen 2 923 von 2 923; Tabelle unten).

**`LD.rares`**: Kreaturen mit Rang 2, 3 oder 4, Loot-Tabelle und Spawns nur in der offenen Welt (General Rajaxx
steht auch in Ahn'Qiraj und fehlt; die Fraktionsführer, Rang 3, haben keine Loot-Tabelle). (`LD.rareFlags` mit den
Buchstaben e/r/b/l je Rare gab es bis format 1.)

**`LD.worldMobs`**: die anderen Kreaturen (nicht in `LD.rares`) mit Spawns nur in der offenen Welt, deren
`LD.loot`-Eintrag (`creatures.LootRule`, mit den hier gemachten Weltdrops) eine Waffe, Rüstung oder ein Rezept ab
Qualität 2 führt.

`world` liest über `creatures.LootRule` `Quests.lua`, `Attunements.lua` und `Instances.lua`, aber weder
`Creatures.lua` noch `Items.lua`; es steht vor `creatures` (die `LD.worldDrops`, `LD.rares`, `LD.worldMobs` liest).
`LootRule` bekommt die Weltdrops dafür als Argument (`world_drops=`) statt aus `World.lua`. Die Regel kostet rund 20 s
(exakte Brüche über alle Weltdrop-Tabellen; `Loot(…, only=…)` rechnet nur die Kandidaten) und läuft je Momentaufnahme
einmal (`generate` und `warnings` teilen sie).

## Vendors.lua (gen/vendors.py)

Alle drei Abschnitte byte-genau, ohne Ausnahme (312 Händler, 984 Items, 974 Preise).

**Was ein Händler verkauft:** seine Zeilen in `npc_vendor` und die Zeilen seiner `VendorTemplateId`
(`npc_vendor_template`). **Welche Items** (`keep()`; nicht bei Namen wie `Deprecated …`, `Test …`, siehe Items):

1. Ausrüstung ab Qualität 2 (wie bei Items: ein Slot außer keinem, Hemd, Tasche, Wappenrock, Munition);
2. ein Rezept, das ein Handwerk lehrt (`teaches` von Items);
3. alles ab Qualität 3 (Reittiere, Köcher und Standarten der Ruf-Händler);
4. ein Rezept (Klasse 9) ab Qualität 2 (Tome of Tranquilizing Shot);
5. ein Item, das Ruf verlangt (`RequiredReputationFaction`) und das eine Quest von `LD.quests` oder ein Ziel von
   `LD.attunes` nennt (Enriched Manna Biscuit und Hallowed Brazier der Argentumdämmerung; Blessed Sunfruit nennt keine
   Quest und fehlt).

Weiße Ausrüstung, Handwerksgut, Essen, Taschen, Munition und Reagenzien fallen also weg, auch wenn `LD.items` sie
führt. Ein Händler ohne gehaltenes Item fehlt.

- `LD.vendors`: `npcID = "itemID,..."` nach Item-ID; `*`, wenn eine seiner Zeilen begrenzten Vorrat hat (`maxcount` > 0,
  eigene oder Vorlage).
- `LD.vendorByItem`: die Händler von `LD.vendors` nach NPC-ID, die ersten 8, der Rest als `+<n>`.
- `LD.price`: `BuyPrice` jedes Items von `LD.vendorByItem`, wenn es einen hat (10 haben keinen).

`vendors` liest `Quests.lua` und `Attunements.lua` (Regel 5, über `gen/inputs.py`), aber nicht `Items.lua`: `Sources.lua`
führt die Händler-Items (`v`), und `Items.lua` führt, was `Sources.lua` nennt (93 Items stehen nur deshalb in `LD.items`).
Die Regel steht daher allein auf der Momentaufnahme.

## Recipes.lua (gen/recipes.py)

Alle drei Abschnitte byte-genau, ohne Ausnahme (1 257 Crafts, 441 Trainer-Crafts, 53 Sets).

**Welche Crafts:** jeder Zauber, den ein Rezept lehrt (`teaches` von Items: Effekt 36 eines Benutzen-Zaubers, dessen
Zauber ein Item herstellt (24) oder verzaubert (53); Rezepte mit Namen wie `Deprecated …` zählen nicht), und jeder
Craft von `LD.trainer`.

**`LD.crafts`** `craftSpellID = "resultItem:count|reagent:count,...|skill:rank|recipeItem,..."` (leere Felder am Ende
fallen weg):

- `resultItem:count`: das Item des ersten Effekts 24 und die kleinste Menge `EffectBasePoints + EffectBaseDice`,
  mindestens 1 (25 Crafts würfeln einen Bereich, z. B. 1–3: der Mindestwert; 18 haben 0 und machen 1). Eine
  Verzauberung (53) ist `0:0`.
- Reagenzien `Reagent1..8`/`ReagentCount1..8` in Slot-Reihenfolge.
- `skill:rank`: `RequiredSkill:RequiredSkillRank` der Rezepte (der höchste Rang, wenn mehrere lehren: 7153 hat 125 und
  185), sonst `reqskill:reqskillvalue` des Trainers wie in `LD.trainer`; leer ohne Fertigkeit (die Beschwörungen der
  Magier und Hexenmeister, die ein Buch lehrt). Das Rezept geht vor: 7771 lehrt der Trainer ab 70, das Rezept ab 90.
- `recipeItems`: die Items, die den Craft lehren, nach ID.

**`LD.trainer`** `craftSpellID = "skill:value|cost|reqLevel|trainerSet"`: was ein Trainer lehrt (`npc_trainer`, dazu
`npc_trainer_template` über `TrainerTemplateId`), ist ein Lern-Zauber: `Effect1` = 36, `EffectTriggerSpell1` = der Craft.
Nur Zeilen mit Beruf (`reqskill` > 0) zählen; Klassenzauber (Conjure Food, Create Soulstone) sind keine
Trainer-Crafts. Die Werte (`reqskill`, `reqskillvalue`, `spellcost`, `reqlevel`) kommen vom Trainer mit der kleinsten
ID.

**`LD.trainerSets`** `set = "npcID,..."`: jede Menge von Trainern (nach ID), die einen Craft von `LD.trainer` lehren,
nummeriert ab 1 in der Reihenfolge ihrer sortierten ID-Listen (lexikographisch: `223,…,7866,…` vor `223,…,5811,11083`).

`recipes` liest keine andere Datei.

## Spawns.lua und Services.lua (gen/camps.py, gen/spawns.py, gen/services.py)

Beide Dateien byte-genau, mit je einer benannten Ausnahme (unten). Die **Camps** (`"map|x,y,z,count;…"`, Weltkoordinaten
in Yards, höchstens 3, das größte zuerst) entstehen in beiden nach derselben Regel (`gen/camps.py`); sie trifft alle
4 613 Einträge von `LD.spawns` (zwei über die Ausnahmen), alle 649 von `LD.objectSpawns` und alle 980 von
`Services.lua`:

1. **Karte:** die mit den meisten Spawns (alle Spawns: `creatures.spawn_guids`/`object_guids`); bei Gleichstand die Karte, die der Aufrufer vorzieht (`spawns`: die Karte der eigenen Instanz), sonst
   die kleinste Karten-ID. Nur die Spawns auf dieser Karte zählen, die anderen fallen weg (36 Kreaturen haben Spawns
   auf zwei Karten; daher passt die Summe der Camps bei ihnen nicht zur Zahl ihrer Spawns).
2. **Positionen** als kürzeste Dezimalzahl, die denselben 32-Bit-Float ergibt (FLOAT-Spalten; so schreibt sie der
   Dump, `-11111.3`), nicht als exakter Wert des Floats (`-11111.2998046875`). Nur so kommen 4 Camps, deren
   Mittelwert genau auf ,5 liegt, richtig gerundet heraus.
3. **k-means in der Ebene** (x, y; z wird nur gemittelt) mit k = min(3, Spawns), die Spawns nach guid. Start: der
   Spawn mit dem kleinsten x (bei Gleichstand der erste), danach jeweils der Spawn, der am weitesten vom nächsten
   schon gewählten Start entfernt ist (bei Gleichstand der erste). Dann Lloyd-Schritte (jeder Spawn zum nächsten
   Mittelpunkt, bei Gleichstand dem ersten; leere Gruppen fallen weg; Mittelpunkt = Mittelwert), bis sich nichts mehr
   ändert (bei `ec4f596` höchstens 13 Schritte; `MAX_STEPS` 100 ist nur eine Sicherung).
4. **Zusammenlegen:** das erste Paar von Gruppen (in der Reihenfolge ihrer Starts), dessen Mittelpunkte weniger als
   **80 Yards** auseinander liegen, wird eine Gruppe (die spätere kommt zur früheren); wiederholen, bis kein Paar so
   nah ist. Danach kein neuer k-means-Lauf.
5. **Camp:** Mittelwert von x, y, z, je gerundet „half to even“, und die Zahl der Spawns. Das größte zuerst, bei
   Gleichstand nach x, dann y, dann z.

Beispiele: Mine Spider (43) ein Camp aus 8 Spawns (Mittelwert); Forest Spider (30) 16 Spawns als 9/4/3; Flesh Eater
(3) 8 + 1, obwohl der Einzelne nur 78 Yards vom nächsten Spawn steht (die Mittelpunkte liegen 105 Yards auseinander);
Kobold Vermin (6) 19 + 12, weil k-means drei Gruppen bildet und die erste mit der dritten zusammengelegt wird (die
zweite und dritte liegen näher beieinander, kommen aber in der Reihenfolge später).

**`LD.spawns`, `LD.objectSpawns`:** jede Kreatur von `LD.mobs` und jedes Objekt von `LD.objects` (`Creatures.lua`) mit
Spawn, nach ID. Bei Gleichstand der Karten zieht eine Kreatur die Karte ihrer Instanz vor (`instanceKey` von `LD.mobs`,
`map` in `LD.instances`): General Rajaxx (15341) hat je einen Spawn in Silithus und in Ahn'Qiraj und steht in
Ahn'Qiraj; die 17 anderen Gleichstände (ohne Instanz) nehmen Karte 0. Benannte Ausnahme in `overrides/spawns.json`
(`spawnsOf`): Balnazzar (10813) hat keinen eigenen Spawn und bekommt den von Grand Crusader Dathrohan (10812).

**`LD.services`** `npcID = "kind|factionTemplate|map|x,y,z,count;…|name|subname"`: jede Kreatur mit Spawn, deren Camps
in der offenen Welt liegen (Karte 0 oder 1), mit einer dieser Arten (`NpcFlags` in den Werten von 1.12):

| Art | Regel | Anzahl |
|---|---|---|
| `c` | Trainer (16) für eine Klasse: `TrainerType` 0 mit `TrainerClass`, oder `TrainerType` 3 (Tierausbilder) | 223 |
| `w` | Trainer mit `TrainerType` 2 und dem Untertitel „Weapon Master“ (die 8 Waffenmeister, keine Hand-Liste) | 8 |
| `p` | jeder andere Trainer mit `TrainerType` 2 (Berufe) | 248 |
| `f` | Flugmeister (8) | 61 |
| `i` | Gastwirt (128) mit dem Untertitel „Innkeeper“ | 45 |
| `b` | Bankier (256) | 26 |
| `a` | Auktionator (4096) | 29 |

Nicht dabei: Reitlehrer (`TrainerType` 1, 8), Trainer mit `TrainerType` 0 ohne Klasse (Hillsbrad Tailor, Faelyssa,
Junder Brokk, Meilosh), 9 Reittierhändler mit Gastwirt-Flag (Katie Hunter „Horse Breeder“ usw.), Dienste mit Spawns
nur auf anderen Karten (2 Trainer in Instanzen). Felder: `Faction`, Karte und Camps, `Name`, `SubName` (leer ohne).

**`LD.serviceExtras`:** dieselbe Auswahl mit `r` (repariert, 16384; 296) und `s` (Stallmeister, 8192; 44), Untertitel
immer leer. Eine Kreatur kann in beiden Tabellen stehen (eine bei `ec4f596`). Benannte Ausnahme in
`overrides/services.json` (`name`): Michael (10047), Stallmeister in Theramore, steht bei EldoUI ohne Namen.

Hat eine Kreatur zwei Arten derselben Tabelle (bei `ec4f596` keine), bricht `services` mit Exit-Code 2 ab, statt eine
Rangfolge zu raten. `spawns` liest `Creatures.lua` und `Instances.lua` und steht nach `creatures`; `services` liest
keine Datei und steht vor `locale` (das `LD.services` liest). Laufzeit beider zusammen rund 3 s.

## Routes.lua (gen/routes.py)

Byte-genau, ohne Ausnahme: alle 2 545 Packs der 26 Dungeons, die 26 vorgeschlagenen Routen und die 177 Kreaturen von
`LD.routeMobs` (bei `ec4f596`, gegen EldoUIs Datei; seit „con-7“ nimmt Regel 2 auch die Spawns von Spawngruppen auf,
siehe dort). Nur `EldoUI/Modules/DungeonRoutes` liest die Datei. Die Regeln (Konstanten oben in `gen/routes.py`):

1. **Dungeons:** jede Instanz von `LD.instances` mit `kind` „dungeon“ (die Raids haben keine Routen), Schlüssel
   alphabetisch.
2. **Spawns:** die Zeilen von `creature` auf der Karte; die Kreatur ist `creature.id`, sonst der kleinste Eintrag von
   `creature_spawn_entry` (bei `ec4f596` immer auch der erste), sonst bei einem guid, den eine Spawngruppe von `Type` 0
   ohne `WorldState` und `WorldStateExpression` aus ihren `spawn_group_entry`-Zeilen füllt, sein Teil der Zusammensetzung der Gruppe
   (`group_entries`): die erwarteten Exemplare von `common.group_fill` (siehe `Gold.lua`, „Erwartete Exemplare“) für
   die Punkte, die sie füllt (`MaxCount`; 0: alle, oder die Summe der `MaxCount` der Einträge, wenn jeder eine
   `Chance` hat), nach größtem Rest auf ganze Spawns gerundet (Gleichstand: der kleinere Eintrag), die Einträge mit den
   meisten zuerst (Gleichstand: der kleinere) der Reihe nach auf die guids verteilt; Punkte darüber hinaus (nach guid)
   fallen weg. Ein guid ohne all das oder nur in einer Gruppe mit `WorldState` (eine Quest oder ein Skript spawnt sie)
   fällt weg. Ein Spawn mit `spawnMask` 0 bleibt dagegen in den Packs (so in EldoUIs Datei; anders als im Gold-Guide,
   siehe „con-7“). Bis „con-6“ fiel jeder guid weg, den nur eine Spawngruppe füllt (so in EldoUIs Datei): der Trash von
   Stockade (16 Insassen, Gruppe 3400001 „Quell The Uprising“) und Sunken Temple (108), Lady Anacondra (Wailing
   Caverns), Revelosh (Uldaman) und Odo the Blindwatcher (Shadowfang Keep) ohne ihr Boss-Pack; seit classic-db
   `9f8848e` auch die Untoten-Packs von Stratholme (166 Spawns in 24 Gruppen: „2 Skeletal Berserker, 2–3 Skeletal
   Guardian, 2–3 Kadaver“). Mit der Regel hat Stratholme wieder alle 88 und 57 Packs mit denselben IDs wie bei
   `0be6987`, 63 und 55 davon gleich, die übrigen mit anderer Zusammensetzung. Eine Kreatur **zählt**, wenn sie Boss einer Instanz ist
   (`npc` oder `also`, 32 Bosse sind sonst freundlich oder haben NPC-Flags, z. B. die sieben Zwerge in BRD), oder
   wenn sie keine `NpcFlags` hat, kein Kleintier ist (`CreatureType` 8), wählbar ist (`UnitFlags` ohne `0x2000000`,
   Auslöser und Totems) und nicht `Faction` 35 hat. Damit steht jede NPC-ID einer Karte ganz oder gar nicht in den
   Packs (690 IDs auf 26 Karten, keine falsch).
3. **Flügel** (SM, DM, Stratholme, Blackrock Spire): je Spawn der Dungeon mit dem nächsten Boss-Spawn (`npc` und
   `also`, Rare-Bosse mit, Spawns wie `creatures.spawn_guids`, nur die auf der Karte des Dungeons), Abstand **√(dx² + dy² + (2·dz)²)** (`common.weighted`,
   derselbe wie für den Flügel des Trashs in `Instances.lua`). Ohne das
   Gewicht landen 30 Spawns von Blackrock Spire im falschen Flügel (die Scarshield-Gruppen vor dem UBRS-Tor liegen
   unter den UBRS-Bossen). Jeder Flügel wird für sich geclustert; ein Pack reicht nie über zwei Flügel (der
   Scarshield-Legionär 2290092 steht 12 Yards vom UBRS-Pack 2290030 und doch in LBRS).
4. **Packs:** Single-Linkage der Spawns, die in der Ebene höchstens **14 Yards** auseinander stehen und deren Höhe
   höchstens **6 Yards** abweicht (z zählt nicht im Abstand). Nur auf der obersten Stufe verbinden zusätzlich, ohne
   Abstandsgrenze in der Ebene: `creature_linking` (Spawn und Master, wenn ihr 3D-Abstand höchstens **35 Yards**
   ist; Maraudon-Paare 16–20 Yards, Shadowfangs Wolf Master Nandos mit Wölfen bis 32) und die Mitglieder einer
   Spawngruppe von `Type` 0 **ohne** `spawn_group_formation` (jedes zum kleinsten guid). Eine Gruppe mit mehr als
   **8** Spawns wird mit dem **0,7-fachen** Radius neu geteilt (Verlinkungen zählen dann nicht mehr), höchstens
   **dreimal** (14 → 9,8 → 6,86 → 4,802 Yards); was bei 4,802 noch zusammenhängt, bleibt ein Pack (die Patrouillen
   der Anvilrage-Reservisten in BRD mit 10–13 Spawns, Arcanasmiths und Weapon Technicians bei Argelmach mit 12, die Skorpide in Uldaman mit
   10). So zerfallen die 10er-Gruppen der Reservisten (Master mit 9 verlinkten) in Packs zu 2–4, die Patrouillen
   (Master mit `MovementType` 2 und dicht folgenden) bleiben ganz.
5. **Eintrag:** `id` = kleinster guid; `x,y,z` = Mittelwert der Spawns, je mit Pythons `round` („half to even“;
   „half up“ weicht ab); Mitglieder `npc*count` nach Anzahl absteigend, dann ID (`*1` fällt weg). **Flags:** `b<n>`
   für den ersten Boss der Kill-Reihenfolge von `LD.instances`, dessen `npc` (nicht `also`: die sechs anderen Zwerge
   bei Doom'rel tragen kein `b18`) im Pack steht (8 Packs haben zwei Bosse, z. B. Stockade 3400031 mit Targorr und
   Bruegal: `b1`); ein Boss mit Zufalls-Spawns markiert jedes Pack, in dem er stehen kann (Targorr in vier Packs);
   `r`, wenn dieser Boss `rare` ist; `p`, wenn das Pack einen Pfad hat. Packs nach gerundetem x, dann y, z, id.
6. **Pfad:** unter den Spawns mit `MovementType` 2 (nach guid) der erste mit mindestens **zwei Wegpunkten**:
   `creature_movement` des guid, sonst `creature_movement_template` der Kreatur mit `PathId` 0 (20 Packs, z. B.
   Blackfathoms Aku'mai-Patrouille 4800207). Punkte nach `Point`, gerundet, gleiche Nachbarn fallen weg (ein Pfad
   aus zwei gleichen Punkten bleibt ein Punkt: Maraudon 3490188). Mehr als **8** Punkte werden mit
   Ramer-Douglas-Peucker ausgedünnt, mit dem Abstand zur **unendlichen** Geraden durch die Endpunkte (so fällt ein
   Hin-und-zurück-Weg auf seine Enden zusammen: BRD 2300588 `1387,-331;1388,-318`), ε = **2**, dann jeweils ×**1,5**,
   bis höchstens 8 Punkte bleiben; ein Punkt genau ε entfernt fällt weg. Sind mehrere Punkte gleich weit (am
   weitesten) entfernt, teilt der erste (bei `ec4f596` und 04bc476 haben 415 Teilungen einen solchen Gleichstand;
   der letzte statt des ersten änderte 13 der 26 Zeilen von `routePacks`).
7. **`LD.routeShipped`** (ein voller Clear in Boss-Reihenfolge): Gerüst = je Boss der Kill-Reihenfolge das erste Pack
   (in `routePacks`-Reihenfolge) mit seinem `b<n>`. Jedes andere Pack gehört zum Gerüst-Pack mit dem kleinsten
   Abstand wie bei den Flügeln (gerundete Pack-Koordinaten; Gleichstand: der frühere Boss). Die Route geht die
   Segmente in Kill-Reihenfolge durch: nächster Nachbar ab der aktuellen Position (Gleichstand: der kleinere Index;
   4 Gleichstände bei `ec4f596` und 04bc476, der größere Index änderte 4 der 26 Routen: brd, downs, scholomance,
   zulfarrak),
   dann der Boss; nur das erste Segment beginnt bei seinem vom ersten Boss **fernsten** Pack (Gleichstand: der
   kleinere Index). Die Route endet also
   beim letzten Boss (in allen 26). Mit 3D statt der Gewichtung stimmen 3 von 26, mit dem Segmentanfang „fernstes
   Pack“ in jedem Segment 3.
8. **`LD.routeMobs`:** jede Kreatur eines Packs, die `LD.mobs` nicht führt, mit `Name`, `MinLevel`, `MaxLevel`,
   `Rank` aus `creature_template`.

**Wie die Regel gefunden wurde:** Aus `id`, Mitgliedern und gerundetem Mittelpunkt lässt sich die guid-Menge jedes
Packs eindeutig zurückrechnen (2 545 von 2 545). Gegen diese Mengen gemessen: Single-Linkage mit einem Radius trifft
höchstens 78 % (3D, 14 Yards), mit dem Neu-Teilen 95 %, mit 2D und Höhensperre 97,6 %, mit den Verlinkungen der
obersten Stufe 99,4 %, mit der Grenze von drei Teilungen und den Spawngruppen 100 %. Complete-, Average-, Centroid-
und Ward-Linkage (mit und ohne Größengrenze) kommen höchstens auf 80 %; Clustern über alle Spawns der Karte (auch Ratten,
Freundliche) und danach Filtern schlechter. Die Pfade: Visvalingam–Whyatt (Dreiecksfläche) und RDP mit
Streckenabstand oder festem ε treffen weniger (RDP fest 2 bis 15: höchstens 92 von 350). Die Route: billigste
Einfügung zwischen den Bossen trifft keine.

**Wie scharf die Regeln sind** (gemessen: geändert, bis die Datei nicht mehr byte-genau ist; die runden Werte
liegen jeweils am Rand oder knapp darin, was für EldoUIs eigene Werte spricht). „Entscheidet“: wie viele der 2 545
Packs (Mitglieder) bzw. der 26 Routen sich ändern, wenn man die Regel weglässt oder knapp verschiebt. „Wie viele
hängen daran“: wie viele Packs (`id`, Mittelpunkt, Mitglieder), Pfade und Routen sich ändern, wenn man die Konstante
um einen runden Schritt nach unten bzw. oben verschiebt (bei `ec4f596`); daran sieht man, welche Konstanten nur von
wenigen Fällen getragen werden (**fett**, in der Tabelle der Regeln mit nur einem Beleg unten).

| Regel | Wert | byte-genau bei | entscheidet | wie viele hängen daran (Schritt: Packs / Pfade / Routen) |
|---|---|---|---|---|
| `RADIUS` | 14 | 13,998–14,0006 (über 4,802 hängen davon auch die Teilungen ab) | 13,9: 23 Packs; 14,1: 40 | 13: 253 / 31 / 25; 15: 300 / 19 / 26 |
| `FACTOR` | 0,7 | 0,69985–0,70001 | 0,65: 136 Packs; 0,75: 206 | 0,65: 136 / 8 / 13; 0,75: 206 / 4 / 13 |
| `MAX_PACK` | 8 | nur 8 | 7: 40 Packs; 9: 74; ohne Teilen: 521 | 7: 40 / 7 / 14; 9: 74 / 2 / 10 |
| `SPLITS` | 3 | nur 3 | 2: 110 Packs; 4: 9; unbegrenzt: 14 | 2: 110 / 3 / 7; **4: 9 / 2 / 4** |
| `ZGATE` | 6 | 5,9–6,8 (Shadowfang braucht 5,9; ein Paar in BRD trennt bei 6,83) | ohne Sperre: 413 Packs; die Ränder (5,8 bzw. 6,9) je **2** Packs | **5: 8 / 0 / 2; 7: 4 / 0 / 2** |
| `common.Z_WEIGHT` (Flügel, Route; auch der Trash-Flügel von `Instances.lua`) | 2 | 2,0–2,0026 (`Instances.lua` allein: 1,29–2,003) | 1 (3D): 10 Packs, 23 Routen; 1,9 bzw. 2,1: 2 Packs, 15 bzw. 13 Routen | 1: 10 / 1 / 23; **1,5: 5** / 0 / 21; **2,5: 5** / 0 / 19; 3: 7 / 1 / 22 (die Packs dünn, die Routen nicht) |
| `creature_linking` (`LINK_RANGE`) | ≤ 35 Yards | 33,7–36,1 (Zul'Farrak 2090281 braucht 33,65; BRD 2300534 darf bei 36,28 nicht) | ohne Verlinkung: 43 Packs; ohne Grenze: **4**; die Ränder **1** bzw. **2** | **30: 3 / 0 / 3; 40: 4 / 0 / 2** |
| Spawngruppen ohne Formation | – | – | **1** Pack (Sunken 1090162) | – |
| Klausel Boss | – | – | 30 Packs | – |
| Klausel `NpcFlags` | – | – | 32 Packs | – |
| Klausel Kleintier | – | – | 216 Packs | – |
| Klausel nicht wählbar | – | – | 5 Packs | – |
| Klausel `Faction` 35 | – | – | 7 Packs | – |
| `PATH_POINTS` | 8 | nur 8 (auch der Kommentar in `DungeonRoutes/Core.lua`: „up to 8 points“) | 7 bzw. 9: 114 bzw. 113 Pfade | 7: 0 / 114 / 0; 9: 0 / 113 / 0 |
| `PATH_EPSILON`, `PATH_GROWTH` | 2, 1,5 | 2,0–2,0028 bzw. 1,5–1,5005 | 1,9: 52 Pfade; Wachstum 2: 83 | ε 1,5: 0 / 102 / 0, ε 2,5: 0 / 100 / 0; Wachstum 1,4: 0 / 63 / 0, 1,6: 0 / 76 / 0 |
| Pfad aus `creature_movement_template` | – | – | 21 Pfade | – |

**Neuester classic-db-Stand** (04bc476, 2026-11-27; gebaut wie oben): `Routes.lua` kommt byte-gleich heraus. In den
Dungeons ändert sich zwischen `ec4f596` und 04bc476 nur der Eintrag von 54 Spawns in Razorfen Downs (ohne Wirkung
auf die Packs); die Regel ist dort also nicht neu belastet, nur nicht gebrochen.

`routes` liest `Instances.lua` und `Creatures.lua` (`LD.mobs`) und steht in `GENERATORS` nach beiden, vor `locale`;
`Spawns.lua` braucht es nicht (es clustert die Spawns der Momentaufnahme selbst), und keine Datei liest
`Routes.lua`. Ein Flügel ohne Boss-Spawn oder ein Dungeon, in dessen Packs kein Boss steht: Exit-Code 2. Laufzeit
rund 1,5 s.

## Sources.lua (gen/sources.py)

Byte-genau, ohne Ausnahme (9 639 Items). `LD.sources` fasst die anderen Tabellen zusammen; jedes Item, das eine von
ihnen nennt, bekommt einen Eintrag `itemID = "n<npc>:<chance>,o<objekt>:<chance>,+<mehr>,c<quest>,q<quest>,w,v,k<zauber>,t<token>"`,
mit den Teilen in dieser Reihenfolge (die Kopfzeile der Datei nennt `q` vor `c`; die Daten haben `c` zuerst):

- **`n`, `o`:** jeder Eintrag von `LD.loot` (Kreatur) und von `creatures.object_loot()` (Objekt; bis format 1
  `LD.objectLoot`) mit dem Item, die Chance so, wie sie
  dort steht (negativ: Questdrop). Sortiert nach dem Betrag der geschriebenen Chance, absteigend (ein Questdrop mit
  −60 steht vor 50); bei Gleichstand Kreaturen vor Objekten, dann nach ID. Die ersten **8**, der Rest als `+<n>` (751
  Items haben genau an der Grenze einen Gleichstand; die Regel trifft alle).
- **`c`, `q`:** die Quests von `LD.questByItem` (`Quests.lua`) für das Item: `c` je Quest mit dem Item unter den
  Wahlbelohnungen, dann `q` je Quest mit dem Item unter den festen Belohnungen, jeweils nach Quest-ID. Damit nennt
  `Sources.lua` genau die Belohnungen, die `LD.questByItem` führt, und `LD.items` passt zu `LD.questByItem` (auch die
  Ausnahme 2173 aus `overrides/quests.json` wirkt so an beiden Stellen). Nennt `LD.questByItem` eine Quest, die das
  Item nicht gibt: Exit-Code 2.
- **`w`:** `LD.worldDrops` führt das Item. **`v`:** `LD.vendorByItem` führt es.
- **`k`:** die Crafts von `LD.crafts`, die das Item herstellen, nach Zauber-ID, aber nur für Items, die
  `items.with_source()` hält (dieselbe Regel wie bei `LD.questByItem`: `items.kept()`, von `LD.quests` oder
  `LD.attunes` genannt, Ausrüstung ab Qualität 1, alles ab Qualität 3). 388 Crafts bekommen deshalb kein `k`: Essen,
  Tränke, Handwerksgut, Taschen, Hemden und Munition der Qualität 1 und 2, die nichts anderes nennt (z. B. 724
  Goretusk Liver Pie, 2313 Medium Armor Kit); Verzauberungen (`0:0`) haben kein Item.
- **`t`:** die Tokens von `LD.tokens`, die das Item geben, nach ID.

`sources` liest `Creatures.lua`, `World.lua`, `Vendors.lua`, `Recipes.lua`, `Quests.lua` (`LD.quests`,
`LD.questByItem`, `LD.tokens`) und `Attunements.lua` über `data(path)`, aber nicht `Items.lua`; es steht nach
`creatures` und vor `items` (das die Schlüssel von `LD.sources` liest). Die Regel für `k` rechnet `with_source()` aus der
Momentaufnahme. Laufzeit rund 3 s.

## Items.lua

Ein Eintrag je Item, `itemID = "name|quality|class|subclass|slot|itemLevel|reqLevel|classMask|raceMask|bind|
skill:rank|stats|weapon|set|flags|startsQuest|faction:rank|honorRank|teaches"` (19 Felder; format 1 hatte nach `set`
noch `spells`), leere Felder am Ende fallen weg. `tools/forever/gen/item_overlay.py` liest `LD.items` (Felder 1, 2,
5, 6, 7, 10, 12, 13, 14) und `LD.itemNotes`; diese Felder müssen bleiben, wo sie sind.

**Welche Items** (alle 11 396 erklärt, keine Ausnahmeliste):

1. Ausrüstung ab Qualität 2 (grün). Ausrüstung heißt: ein Slot außer keinem, Hemd (4), Tasche (18), Wappenrock (19)
   und Munition (24), unabhängig von der Item-Klasse (also auch Schmuckstücke der Klassen 7, 12, 15).
2. Ausrüstung der Qualität 1 (weiß), die eine Kreatur (`creature_template.LootId`) oder eine Truhe
   (`gameobject_template` Typ 3, `data1`) fallen lassen kann, Referenz-Tabellen eingeschlossen, **auch** die
   zufälligen Weltdrop-Tabellen 60000–60999 (umgekehrt zu Regel 1 der Dropchancen unten; ohne sie fehlen 41 Items,
   z. B. 14086 Beaded Sandals).
3. Rezepte, die ein Handwerk lehren (siehe `teaches`).
4. Alles andere ab Qualität 3 (blau), das eine Kreatur fallen lassen kann (die Darkmoon-Karten, „Bottom Half of
   Advanced Armorsmithing: Volume II“).
5. Für 1–4 zählen Namen, die mit `Deprecated`, `Test`/`TEST` (als Wort), `ZZ` oder `Monster - ` beginnen, nicht.
6. Dazu jedes Item, das die anderen Dateien nennen: die Schlüssel von `LD.sources`, `reqItems`, das gestellte Item
   (`SrcItemId`, aus der Momentaufnahme) und die `i<item>`-Starter von `LD.quests`, die Ziel-Items von `LD.attunes`. Diese Dateien liest `items` über
   `data(path)`, also aus diesem Lauf oder aus dem Datenordner; ihre Generatoren müssen daher vor `items` laufen
   und dürfen `Items.lua` nicht selbst lesen.

**Felder:** Name ohne Leerzeichen am Ende. Klassenmaske leer, wenn alle neun Klassen (1503) erlaubt sind oder sie
0/-1 ist; Rassenmaske ebenso mit den acht Rassen (255). `stats`: eigene Werte (`stat_type` 3–7), Rüstung,
Widerstände, Blockwert, dazu die Anlege-Zauber (Aura 47 parry, 49 dodge, 51 block, 52 crit, 54 hit, 55 shit,
57 scrit, 99 ap bzw. `apferal` mit Gestaltwandel-Bedingung, 124 rap, 135 heal, 158 blk, 161 hp5; 13 Zauberschaden
als `spd` bei allen Schulen, sonst `spd_<schule>`; 71 `scrit` nur bei allen Schulen; 22 Widerstände je Bit; 30 `def`
bzw. `ws<skill>` für Waffenfertigkeiten; 85 `mp5`; 123 `spen` mit umgedrehtem Vorzeichen); Wert = BasePoints +
BaseDice; Schlüssel alphabetisch. Effekte, die die Stats nicht zeigen, und Benutzen- oder Treffer-Zauber stehen
nirgends (bis format 1 als `e<id>`/`u<id>`/`p<id>` in `spells`). `weapon` `min-max[+min-max:schule]@tempo`,
gerundet „half to even“ (20.5 → 20, 33.5 → 34). Flags `U` maxcount 1, `M` Reittier (Aura 78), `P` Haustier
(Effekt 97), `B<n>` Taschenplätze. `teaches`: Effekt 36 eines Benutzen-Zaubers, wenn der gelehrte Zauber ein Item
herstellt (24) oder verzaubert (53).

**`LD.itemNotes`** kommt aus `overrides/notes.json` (`itemNotes`). Eine Notiz zu einem Item, das `LD.items` nicht
hat, ist eine `WARNING` (Exit-Code 1, die Datei wird trotzdem geschrieben).

## Locale/deDE.lua (gen/locale.py)

Byte-genau bis auf die benannten Korrekturen unten (10 878 Items, 5 118 Mobs, 651 Objekte, 4 134 Quest-Titel, 2 604 Questtexte). Nur Deutsch:
`Locale/zhCN.lua` (chinesische Item-, Kreatur- und Objektnamen, keine Quests) fiel mit format 2 weg, andere Sprachen
braucht der Nutzer nicht. Die Texte kommen aus den Locale-Tabellen der Momentaufnahme (`de.*` mit den Spalten
`_loc3`), so wie sie dort stehen; NULL und leere Texte fallen weg (352 leere Texte bei
`ec4f596`). **Welche IDs:** die, die die englischen Dateien führen:

- `L.items`: die Schlüssel von `LD.items` (`locales_item.name`).
- `L.mobs`: die Schlüssel von `LD.mobs` **und** von `LD.services` (`Services.lua`; die 254 Mobs mehr als `LD.mobs` sind
  genau die Stadt-Dienste, `locales_creature.name`) **und** von `LD.goldNames` (`Gold.lua`: die 896 Kreaturen des
  Gold-Farm-Guides, die `LD.mobs` nicht hat; seit „con-3“).
- `L.objects`: die Schlüssel von `LD.objects` (`locales_gameobject.name`).
- `L.quests`: die Schlüssel von `LD.quests` und `LD.journey` (`locales_quest.Title`).
- `L.questText`: nur die Schlüssel von `LD.quests` (`locales_quest.Objectives`). Zwei Quests (9339, 9365) haben einen
  deutschen Text, aber keinen englischen; sie stehen hier, in `LD.questText` nicht.

Die deutschen Quest-Titel enthalten die vier Korrekturen aus `locales/OtherLocales_cmangos_fixes.sql` (z. B. 3301
„Mura Runentotem“); `build_db.sh` wendet die Datei nach den deutschen Dateien an.

**Benannte Korrekturen** (`overrides/names_de.json`): je Block (`items`, `mobs`, `objects`, `quests`; `questText` hat
keine) `{id: {name, classicdb, why}}`. `name` wird statt des Textes der Momentaufnahme geschrieben, `classicdb` ist der
Text in classic-db, als die Korrektur entstand. Eine `WARNING`, wenn classic-db inzwischen etwas anderes hat (vielleicht
selbst korrigiert: prüfen, ob die Korrektur noch nötig ist) oder die englischen Dateien die ID nicht mehr führen. Bei
`be949c5` sechs:

- Mob 6232: „Arkaner 'ifizierer X-21“ → „Arkaner Nullifizierer X-21“ (in `locales_creature_german.sql` fehlt „Null“;
  deutsche Wowhead-Classic-Seite).
- Quest 9251: „[Atiesh, the Befouled Greatstaff]“ → „Atiesh, der korrumpierte Hohestab“ (englischer Platzhalter in
  Klammern). Einziger Beleg ist die deutsche Wowhead-Classic-Seite: classic-db hat kein Item dieses Namens, gibt
  „Befouled“ sonst als „beschmutzt“ wieder (Items 4510, 16408, Quest 1918) und kennt „korrumpiert“ nicht. Das Wort des
  Spiels ist darum nicht sicher.
- Quests 9257, 9269, 9270, 9271: „[Atiesh, Greatstaff of the Guardian]“ → „Atiesh, Hohestab des Wächters“. Sie belohnen
  22589, 22630, 22631 oder 22632 und verlangen 22737, englisch alle „Atiesh, Greatstaff of the Guardian“, deutsch
  „Atiesh, Hohestab des Wächters“; die deutschen Questtexte sagen „Atiesh, den Hohestab des Wächters“; und 355 von 369
  Quests, deren englischer Titel ein englischer Itemname ist, tragen dessen deutschen Namen.

Gesucht wurde nach einem Apostroph am Wortanfang, doppelten und überzähligen Leerzeichen, Mojibake, Platzhaltern und
Klammern, englischen Wörtern in deutschen Namen und Namen gleich dem englischen. Nicht geändert, weil ohne Beleg oder
im Spiel genauso:

- die Objekte 180055, 180743, 180746, 180747, 180748, 180793 (englisch in Klammern, Wowhead Classic de zeigt sie
  genauso);
- die Testitems 18970 „Ring of Critical Testing 2“ (auch auf Wowhead de englisch), 19879 „Alex's Test Beatdown Staff“
  und 6766 „Flayed Demon Skin (old2)“ (englisch);
- die Quests 516 „Beren's Peril“, 562 „Stormwind Ho!“ und 663 „Land Ho!“ (deutsch gleich englisch);
- Quest 8699 „Band des behüteten Geheimnisse“ (Grammatikfehler; das Item heißt „Band der behüteten Geheimnisse“,
  vielleicht ein Fehler im Spiel selbst);
- die rund 1 100 Mobs, deren deutscher Name gleich dem englischen ist (meist Eigennamen; Titel wie „Marshal“ und
  „Captain“ blieben im deutschen Classic englisch).

`locale` liest `Items.lua`, `Creatures.lua`, `Services.lua`, `Quests.lua` und `Journey.lua` über `data(path)`; ihre
Generatoren laufen vorher (der von `Services.lua`, P6, muss vor `locale` stehen). Keine Datei liest die
Locale-Dateien. Laufzeit unter 1 s.

## Dropchancen (gen/loot.py)

Trifft alle 9 197 Chancen in EldoUIs `LD.loot` und alle 11 342 in `LD.objectLoot` von format 1 (Wert und Vorzeichen):

1. Referenzen auf die zufälligen Weltdrop-Tabellen 60000–60999 fallen weg, auch in Gruppen.
2. Gruppe 0: jede Zeile mit ihrer `ChanceOrQuestChance`. Gruppe > 0: Zeilen mit eigener Chance behalten sie, die
   Zeilen mit 0 teilen sich, was von 100 bleibt (nie unter 0).
3. Referenz (`mincountOrRef < 0`) mit Chance p und `maxcount` n: die Zeile würfelt einmal mit p, trifft sie, wird
   die Tabelle n-mal verarbeitet; ein Item, das die Tabelle mit v gibt, kommt mit p·(1 − (1 − v)^n) mindestens
   einmal (wie der Server: mangos-classic `src/game/Loot/LootMgr.cpp`, `LootTemplate::Process`). Bei `ec4f596`
   unterscheidet keine Zeile das von 1 − (1 − p·v)^n (keine Referenz mit Chance unter 100 und `maxcount` > 1
   außerhalb 60000–60999). Zeigen mehrere Zeilen einer Tabelle auf dieselbe Referenztabelle, würfelt jede
   für sich, ihre Fehlwürfe multiplizieren sich (Scarab Coffer: drei Zeilen auf eine Götzen-Tabelle,
   1 − (7/8)(31/32)(7/8) = 25.8, nicht 12.5). Referenzen schachteln; eine Schleife bricht ab.
4. Mehrere Wege: der beste direkte Weg d und die beste Referenztabelle r (Regel 3), dann 1 − (1 − d)(1 − r).
5. Negativ (Questdrop), wenn ein Weg eine Questchance hat.
6. Exakt als Bruch gerechnet, in Prozent kaufmännisch auf eine Nachkommastelle, über 0 mindestens 0.05.
   (Mit Float wird aus 13.5/18 = 0.75 eine 0.7.)

Für `LD.worldDrops` rechnet `gen/world.py` dieselben Chancen **mit** den Tabellen 60000–60999 (`Loot(snap,
world_refs=True)`, Regel 1 aus) und nur für die Kandidaten (`only=`: die Tabellen geben nur diese Items, mit denselben
Chancen; eine Gruppe teilt weiter, was alle ihre Zeilen übrig lassen).

`condition_id` ändert keine Chance; eine Zeile, deren Bedingung nur mit einem aktiven Event erfüllt sein kann,
markiert ihre Items als Event-Drop (`Chance.event`). Event-Bedingungen sind „Event aktiv“ (Typ 12) und „Feiertag
aktiv“ (26); kombinierte Bedingungen (NOT −3, OR −2, AND −1, mit `value3`/`value4`) werden aufgelöst, das
Umkehr-Flag (`flags & 1`) gilt für jedes Ergebnis (wie mangos-classic `src/game/Globals/Conditions.cpp`). Gleiche
Einzelbedingungen (gleicher Typ, gleiche Werte) zählen als eine. Event-Drop: ohne Event nie erfüllbar, mit einem
schon, egal was die übrigen Bedingungen sagen; normal: ohne Event erfüllbar („Event NICHT aktiv“ gehört dazu).
Alles andere ist **nicht eindeutig** (es hängt von einer anderen Bedingung ab, ob ein Event nötig ist; nie
erfüllbar; Verweis auf eine fehlende Bedingung; mehr als 12 Einzelbedingungen): die Zeile zählt wie bisher nach
ihrem eigenen Typ, und `generate.py` gibt eine `WARNING` mit Tabelle, Eintrag und Item. Bei `ec4f596` ist jede
in Loot benutzte Bedingung eindeutig, die Ausgabe ist dieselbe wie mit der alten Regel.

## Creatures.lua (gen/creatures.py)

Alle fünf Abschnitte von format 1 waren byte-genau, mit einer benannten Ausnahme (spawnCount von Balnazzar, mit
format 2 weggefallen). Format 2 schreibt vier Abschnitte (ohne `LD.objectLoot`).

**`LD.mobs`** `npcID = "name|minLevel|maxLevel|rank|instanceKey|displayID|tameFamily"`,
leere Felder am Ende fallen weg. Welche Kreaturen (bei `ec4f596` alle 4 864 von EldoUI außer Advanced Target
Dummy 2674, keine zu viel; bei `be949c5` 4 863):

1. Questgeber und -ender (`n…`) von `LD.quests` und `LD.journey`, dazu die Ziele, die `LD.quests` töten lässt
   (`reqTargets`). Ziele von Journey-Quests zählen nicht (85 fehlen deshalb).
2. Die Bosse (`npc`, `also`) und der Trash von `LD.instances`, `LD.rares` und `LD.worldMobs` (World.lua), die Händler
   von `LD.vendors`, die Trainer von `LD.trainerSets` (Recipes.lua).
3. Zähmbare Tiere (`CreatureTypeFlags` Bit 1) mit Spawn und ohne NPC-Flags.
4. **Farmquellen:** für jedes Item, das `LD.quests` verlangt (`reqItems`) oder mit dem eine Quest beginnt
   (`i<item>`-Starter), die 6 Kreaturen mit der besten Chance (`gen/loot.py`, Questdrops eingeschlossen; Gleichstand:
   kleinere ID zuerst). Chancen unter 2 % zählen nur, wenn weniger als 30 Kreaturen das Item fallen lassen.
   Daher stehen Stoffhändler-Wachen (Leinenstoff 100 %), Elementare (Elementarluft), Qiraji-Offiziere (Tränke) und
   Murlocs (Questkarten) drin, aber nicht jeder Kobold mit Questdrop.
   **Keine Farmquelle** ist eine Kreatur, die ein Ingenieurs-Gerät beschwört (`devices()`: ein Item der Klasse 7,
   Unterklasse 3, mit einem Zauber, dessen Beschwörungs-Effekt sie nennt) und die keinen Spawn hat; sie fällt vor der
   Auswahl der 6 heraus. Ein Geräte-Wesen mit Spawn in der Welt zählt (bei beiden Ständen hat keines einen).
   Das sind Target Dummy 2673, Advanced Target Dummy 2674, Compact Harvest Reaper 2676 und Masterwork Target Dummy
   12426: ohne Spawn, ein Spieler stellt sie auf, Loot erst seit classic-db 4876 („creator loot“; 2674 schon
   vorher). Ohne die Regel verdrängten sie bei `be949c5` Murphy West (1483, Leinenstoff) und Mechano-Frostwalker
   (6227, Kupfermodulator). Paket F, Begründung unten unter „Bekannte Eigenheiten“.

Eine Kreatur, die keine dieser Regeln nennt, hat auch keinen `LD.loot`-Eintrag (bei `ec4f596` hätten 321 Loot, bei
`be949c5` 322: dazu Masterwork Target Dummy 12426).

**Felder:** Name, `MinLevel`, `MaxLevel`, `Rank`, `DisplayId1` aus `creature_template`; tameFamily = `Family` eines
zähmbaren Tiers (format 1 hatte davor noch spawnCount und `CreatureType`). **instanceKey:** (1) die Instanz, deren Bosse oder Trash die Kreatur nennen; sonst (2) die Instanz auf der
Karte ihrer Spawns; teilen sich mehrere die Karte (SM, Dire Maul, Stratholme, Schwarzfelsspitze), die mit dem
Boss-Spawn, der der Mitte der Spawns (3D) am nächsten liegt. Spawns auf zwei Instanzkarten: Exit-Code 2.

**`LD.tameSpells`:** für zähmbare Tiere in `LD.mobs` die Zauber ihrer `PetSpellDataId` aus der Client-Tabelle
`CreatureSpellData` (nicht in classic-db; `export.py` holt sie von wago.tools in die Momentaufnahme). 304 Einträge,
alle getroffen; ein nicht zähmbarer Mob mit `PetSpellDataId` (13896) bekommt keinen.

**`LD.loot`:** `npcID = "itemID:chance,..."`, beste Chance zuerst, bei Gleichstand nach Item-ID. Welche Items
(trifft bei allen 2 066 Kreaturen jeden Eintrag, ohne Ausnahme):

1. Event-Drops nie. Questdrops, wenn `LD.quests` (benötigte, gestellte, `i`-Starter-Items) oder `LD.attunes`
   (Ziel-Items) das Item nennen.
2. Qualität 0 nie. Qualität 1 erst ab 1 % und nur Quest-Items oder Schlüssel (Klasse 12, 13), die diese Dateien
   nennen, oder Ausrüstung von einem Rare/Weltboss (Rang 2, 3, 4) oder einem Instanzboss (`LD.instances`, `npc`
   und `also`).
3. Waffen, Rüstung, Rezepte (Klasse 2, 4, 9) ab Qualität 2, außer unter 2 %, wenn `LD.worldDrops` das Item führt.
4. Alles andere ab Qualität 2 nur ab Qualität 3, als Schlüssel oder wenn die Quest-/Zugangsdateien es nennen; unter
   2 % zusätzlich nur ab Qualität 4 oder wenn weniger als 3 Kreaturen mit Spawn in der offenen Welt (Karte 0, 1) es
   fallen lassen.

**`LD.objects`** `objectID = "name"` (`gameobject_template`; format 1 hatte dazu den Typ). Welche Objekte (alle 651, keins zu viel):
Questgeber und -ender (`o…`) von `LD.quests` und `LD.journey`, die Objekte aus `reqTargets` von `LD.quests`, und
für jedes Item, das `LD.quests` verlangt (`reqItems`, **nicht** die `i`-Starter), die 6 Truhen (Typ 3) mit Spawn,
die es mit der besten Chance geben (Gleichstand: kleinere ID), ohne Untergrenze. Kräuter- und Erzvorkommen, Kisten.

**`object_loot()`** (bis format 1 `LD.objectLoot` in der Datei; heute nur für `Sources.lua` und `Instances.lua`):
dieselbe Regel wie `LD.loot` mit drei Unterschieden: weiße Ausrüstung nie (kein Objekt ist ein
Rare oder Boss); die Weltdrop-Ausnahme in 3 nur für Items, die allein über eine Referenztabelle kommen; die zweite
Bedingung unter 2 % in 4 entfällt. Ein Objekt ohne Eintrag fällt weg (315 von 651 haben einen).

`creatures` liest dafür `Quests.lua`, `Journey.lua`, `Attunements.lua`, `Instances.lua`, `World.lua`, `Vendors.lua`
und `Recipes.lua` über `data(path)`; ihre Generatoren müssen vor `creatures` laufen und dürfen `Creatures.lua` nicht
lesen (BAUPLAN, Abhängigkeiten).

## Gold.lua (gen/gold.py)

Die Daten des Gold-Farm-Guides ([`tools/goldguide/BAUPLAN.md`](../goldguide/BAUPLAN.md), Paket 1); die Rechnung macht
`EldoUI/Modules/LootGuide/Gold.lua` zur Laufzeit mit den Preisen des eigenen Auktionshaus-Scans. Eine eigene Datei, die
keinen bestehenden Datensatz ändert: `LD.format` bleibt 2, `Gold.lua` trägt `LD.goldFormat = 1`. Bei `be949c5`:
2 843 Kreaturen, 337 Referenztabellen, 5 155 Items, 896 neue Namen und Spawns, **966 KB** (Ziel ≤ 1 MB); seit
„con-4“ (Paket 5 des Gold-Bauplans) dazu 2 926 Chancen (`c<item>`) und 843 Einträge in `LD.goldLoot`: **1 014 KB**; seit
„con-5“ (Paket 6, Angeln) 129 Angelgebiete (`LD.goldFish`) und 79 Items nur aus dem Angeln (`LD.goldFishItems`): **1 022 KB**
(1 021 597 Bytes); bei `9f8848e` (con-7) 1 018 KB, seit „con-8“ (Paket 7, Bergbau) 21 Arten von Vorkommen (`LD.goldMine`)
, 12 Items nur aus Vorkommen (`LD.goldMineItems`) und die Füllung der Stellen (`LD.goldMineFill`, 1 380 Zellen, mit
den Arten je Zelle): **1 062 KB** (1 061 736 Bytes).

```lua
LD.goldFormat = 1
LD.goldMobs   = { [npc] = "minLevel:maxLevel:rank|coins|map:x:y:spawns:respawn:walk|sides|drops" }
LD.goldRefs   = { [ref] = "drops" }                        -- 60000-60999 nur Pauschalen
LD.goldItems  = { [item] = "sell:quality:itemLevel:kind:bound" }
LD.goldNames  = { [npc] = "name" }                         -- nur Kreaturen ohne LD.mobs
LD.goldSpawns = { [npc] = "map|x,y,z,count;..." }          -- nur Kreaturen ohne LD.spawns, Form wie LD.spawns
LD.goldLoot   = { [npc] = chance }                         -- seit con-4: Chance auf irgendeine Beute, nur unter 1
LD.goldFish   = { [area] = "zone|skill|drops" }            -- seit con-5: Angelgebiete der offenen Welt, drops je Fang
LD.goldFishItems = { [item] = "sell:quality:itemLevel:kind:bound" }   -- seit con-5: Items nur aus dem Angeln
LD.goldMine   = { [name] = "min:max|drops" }               -- seit con-8: Vorkommen nach englischem Namen, drops je Abbauvorgang
LD.goldMineItems = { [item] = "sell:quality:itemLevel:kind:bound" }   -- seit con-8: Items nur aus Vorkommen
LD.goldMineCell = 200                                      -- seit con-8: Yards je Zelle von goldMineFill
LD.goldMineKinds = { name, ... }                           -- seit con-8: die Arten von goldMineFill nach Index (sortiert)
LD.goldMineFill = { ["map:cx:cy"] = "places:held|kind:held,..." }   -- seit con-8: Stellen je Zelle, held in Hundertsteln
```

**Welche Kreaturen:** jede, die im Mittel irgendwo lebt (erwartete Exemplare über 0, unten), mit Rang 0 oder 1 (Rang
2, 3 und 4 – seltene Mobs, Weltbosse, die meisten Instanzbosse – stehen nicht drin; Instanzbosse mit Rang 1, 129 aus
`LD.instances`, stehen drin und fallen im Guide nur über „Elite aus“ oder die Lagergröße heraus), ohne `NpcFlags`, kein
Kleintier (`CreatureType` 8), angreifbar und wählbar (`UnitFlags` ohne 0x2, 0x100, 0x2000000), nicht Mitglied von
Allianz oder Horde (`FactionTemplate.FactionGroup & 6`: Wachen, Städte), nicht freundlich zu beiden Seiten, mit
Münzen oder mindestens einem Drop, der zählt. Der Bauplan zählte 3 538, weil er Spielerseite, Raren und Bosse mitnahm.

**Erwartete Exemplare je Spawnpunkt** (`gold.Presence`, nach dem CMaNGOS-classic-Kern, Belege im BAUPLAN 6.1,
„Gegenprüfung“): Ein Punkt mit eigener `creature.id` ist diese Kreatur; bei id 0 eine seiner `creature_spawn_entry`-
Zeilen gleichverteilt (1/n je Kreatur), sonst in einer Spawngruppe einer ihrer `spawn_group_entry`-Einträge nach
`Chance` (ohne Chance gleich verteilt). Hat ein Eintrag der Gruppe `MinCount` oder `MaxCount`, teilen sich ihre Punkte
die Exemplare, die `common.group_fill` für die Punkte erwartet, die die Gruppe füllt: Punkt für Punkt erst die Einträge,
denen noch Exemplare bis `MinCount` fehlen (jeder gleich), dann ein Wurf 1–100 über die Einträge mit `Chance`, die noch
Platz haben (`MaxCount`, 0 = unbegrenzt), der Rest gleich auf die ohne `Chance` mit Platz; ohne Platz bleibt der Punkt
leer, und der nächste würfelt mit demselben Stand neu (`SpawnGroup::Spawn` und `GetEligibleEntry`, exakt mit Brüchen
gerechnet). Bis „con-6“ blieben `MinCount` und
`MaxCount` weg; das zählte z. B. die Nightmare Whelps in Sunken Temple (mindestens 3 von 6) zu gering und bei
`9f8848e` die Skeletal Guardians in Stratholme (4 % statt 2 bis 3 von 7). Dazu, wie oft er
lebt: Spawngruppe min(1, `MaxCount` / Punkte) × `spawn_group_spawn.Chance`, eine Gruppe mit `WorldState` oder
`WorldStateExpression` (Quest-Welle, Eskorte, Skript) 0; ein Punkt mit `creature.spawnMask` 0 und jeder Punkt seiner Spawngruppe 0 (der Kern spawnt ihn nie
von selbst: `AddCreatureToGrid` übergeht ihn, `LoadSpawnGroups` schaltet die Gruppe ab; seit „con-7“, siehe dort); Pool nach `max_limit` (1: nach `chance`, mehr: `max_limit` / Mitglieder, 0: nie), ein Kind-Pool mal
seinem Anteil in der Mutter (`pool_pool`); ein positives Event (`game_event_creature`) nur, wenn es selbst mindestens
täglich wiederkehrt (`schedule_type` 1, `occurence` ≤ 1 440 Minuten, `linkedTo` 0), mit `length / occurence`, sonst 0;
ein negatives Event nimmt diesen Anteil weg. Pools, die an Events hängen (`game_event_pool`), sind nicht in der
Momentaufnahme und bleiben außen vor.

**Felder:** Stufen und Rang aus `creature_template`; `coins` das Mittel von `MinLootGold`/`MaxLootGold` (Kupfer).
**Lager:** mindestens die Hälfte der erwarteten Exemplare auf Karte 0 oder 1 → nur diese Punkte, sonst alle; davon die
Karte mit den meisten Punkten und die Lager nach der Regel von `Spawns.lua` (`camps.kmeans`, `merge`); das Lager mit
den meisten erwarteten Exemplaren; `x`, `y` die Mitte der Punkte (ganze Yards), `spawns` die erwarteten Exemplare (zwei
Nachkommastellen), `respawn` das nach Exemplaren gewichtete Mittel von (`spawntimesecsmin` + `spawntimesecsmax`) / 2
(eine Spawngruppe mit `RespawnOverrideMin/Max` setzt ihren; ganze Sekunden), `walk` der mittlere Abstand zum nächsten
Punkt des Lagers in der Ebene (ganze Yards, 0 bei einem Punkt). `goldSpawns` und `LD.spawns` behalten ihre Regel (jeder
Punkt, der die Kreatur zeigen kann). **`sides`:** wie ein
Spieler der Horde, dann der Allianz die Kreatur sieht (`h` feindlich, `n` neutral, `f` freundlich), nach der Regel
des Clients mit der Client-Tabelle `FactionTemplate` (Horde-Template 2, Allianz-Template 1: Feind, wenn die Fraktion
des Spielers in `Enemies` oder seine Gruppe in `EnemyGroup` steht; Freund entsprechend; sonst neutral).

**`drops`:** durch Komma getrennt, je die **erwartete Menge pro Kill** (nicht die Chance auf mindestens eins):
`<item>:<ev>`, `r<ref>:<mal>` (Referenz, im Mittel so oft gewürfelt: Chance × `maxcount`) und Pauschalen
`q<qualität><art><band>:<ev>:<kupfer>` (Art `a` Rüstung, `w` Waffe, `o` sonst, groß geschrieben für beim Aufheben
gebunden oder Quest-Item; Band = Entzauberungsband der Itemstufe aus `BANDS`, 0 für alles, was sich nicht
entzaubern lässt). Gruppe 0: Chance × mittlere Anzahl; Gruppe > 0: Zeilen mit Chance 0 teilen sich den Rest von 100
(wie Regel 2 in `gen/loot.py`); Questdrops (negative Chance) und Event-Zeilen (`loot.Conditions.is_event`) zählen
nicht. Einzeln steht ein Item der Kreatur-Tabelle ab 0,1 % pro Kill, darunter pauschal; Referenzen außerhalb
60000–60999 führen ihre Items einzeln, Welt-Drop-Tabellen nur Pauschalen; eine Referenz, die nichts gibt, fällt samt
Verweis weg. Ein Item ohne Händlerpreis bleibt, wenn es sich entzaubern lässt oder ungebunden und nicht grau ist (im
Guide zählt es dann nur mit Scan-Preis); gebundene und graue ohne Preis fallen weg, ebenso die Items aus
`overrides/gold.json` (`notOnForever`: bisher nur 15754 Pattern:
Warbear Woolies, das einzige Drop-Item, das Forevers Client weder in `Item` noch in `ItemSparse` hat).

**Chancen (seit con-4):** `c<item>:<chance>` in `drops` der Kreatur ist die Chance auf mindestens ein Exemplar pro
Kill, für jedes Item, das die Kreatur oder eine ihrer Referenzen einzeln nennt, wo sie um mehr als 1 % (relativ,
`CHANCE_OFF`) von der Summe der erwarteten Mengen abweicht, die ein Leser bildet (eigenes `ev` plus Referenz-`ev` ×
`mal`, höchstens 1); sonst ist die Chance dieses `ev`. Als eigener Eintrag statt als drittes Feld von `<item>:<ev>`,
weil Items aus Referenzen keinen eigenen Eintrag in `drops` der Kreatur haben, ihre Chance aber von der Kreatur
abhängt (Referenzen werden mit Chance `p` und `maxcount` gewürfelt, `mal` = `p` × `maxcount` reicht dafür nicht). Ein
Leser von `goldFormat` 1 überspringt den unbekannten Präfix `c` (geprüft an `Parse` in `LootGuide/Gold.lua` vor
„con-4“), darum bleibt `goldFormat` 1. Gerechnet nach den Regeln des Kerns (`mangos-classic`
`src/game/Loot/LootMgr.cpp`, `LootTemplate::Process`, `LootGroup::Roll`; Klasse `gold.Chances`): jede Zeile der Gruppe
0 für sich, eine Gruppe > 0 gibt eine ihrer Zeilen mit denselben Anteilen wie bei `ev`, eine Referenz-Zeile mit Chance
`p` wird bei Treffer `maxcount`-mal gewürfelt; die Chance eines Items ist 1 − das Produkt seiner Fehlwürfe über alle
Wege (Welt-Drop-Tabellen eingeschlossen). Bei 1 bis 2 Exemplaren ist die Chance kleiner als `ev`, bei einem Item in
zwei Gruppen 1 − (1 − a)(1 − b) statt a + b. **Bedingte Zeilen** zählen, wie ein Spieler ohne die Quest sie sieht: Ein
Questdrop (negative Chance) ist ohne die Quest unsichtbar, eine Event-Zeile gibt nichts, solange ihr Event nicht läuft;
beide nehmen in einer Gruppe trotzdem ihren Anteil des Wurfs (der Kern würfelt die Zeile und zeigt sie dann nur dem
Questinhaber). Der Guide misst mit dem Beutefenster des Spielers selbst, und farmen heißt hier meist ohne die Quest.
Items aus `overrides/gold.json` (`notOnForever`) geben nichts. **`LD.goldLoot`:** die Chance, dass eine Leiche
überhaupt Beute hat (ein Item über irgendeine Zeile, Welt-Drop-Tabellen eingeschlossen, oder Münzen:
`Loot::GenerateMoneyLoot` würfelt `MinLootGold` bis `MaxLootGold`, mit `MinLootGold` > 0 also sicher, mit 0 fehlen
sie 1-mal in `MaxLootGold` + 1, bei einem Bereich ab 32 700 in Schritten von 256; bei `be949c5` hat keine Kreatur mit
Münzen `MinLootGold` 0); nur unter 1, vier Nachkommastellen. Die Farmleiste und MobInfo zählen eine Leiche nur über
ihr Beutefenster, und eine Leiche ohne Beute füllt keines.

**`goldItems`:** jedes Item, das ein Drop einzeln nennt oder das in einer Pauschale steckt (so kann das Addon den
Faktor einer Pauschale aus dem Scan rechnen und entzaubern ohne `GetItemInfo`): `SellPrice`, Qualität, Itemstufe,
Art und Bindung (1 bei `bonding` 1 oder 4). Forevers eigene Händlerpreise, Bindungen und Qualitäten stehen in
`EldoUI/Data/ForeverGold.lua` (`tools/forever/generate.py`, `gold_overlay`); Pauschalen behalten die Classic-Preise.

**Angeln (seit con-5, `LD.goldFish`):** je Gebiet `"zone|skill|drops"` nach den Regeln des Kerns (`mangos-classic`
`src/game/Entities/GameObject.cpp` `GameObject::Use`, `GAMEOBJECT_TYPE_FISHINGNODE`; `src/game/Loot/LootMgr.cpp`
`Loot::CreateLoot`, `LOOT_FISHING`; `src/game/Maps/GridMap.cpp` `GetZoneAndAreaIdByAreaFlag`): Ein Wurf nimmt das Gebiet
unter dem Schwimmer und dessen Zone (`ParentAreaID` der Client-Tabelle `AreaTable`, Classic Era, sonst das Gebiet selbst);
die Fertigkeit ist die des Gebiets aus `skill_fishing_base_level`, sonst die der Zone (ein Eintrag 0 zählt wie keiner; ohne
beide rechnet der Kern mit 0, `skill` bleibt leer); die Fang-Tabelle ist die des Gebiets aus `fishing_loot_template`, sonst
die der Zone, kein weiterer Rückfall (der Kern nimmt die Tabelle des Gebiets, sobald es eine gibt, auch eine ohne Verkaufbares:
`Loot::FillLoot` gibt nur ohne Template `false` zurück). `zone` ist die `ParentAreaID` (0 für eine Zone); `drops` die erwarteten
Stückzahlen je Fang mit den Regeln der Kreaturen (Gruppen, Referenzen, Questfische zählen nicht, `c<item>` wo die Chance auf
mindestens eins abweicht), mit zwei Unterschieden: **jedes Item einzeln** (keine Schwelle `SINGLE`; Pauschalen nur für eine
echte Weltbeute-Tabelle, die keine Angel-Tabelle nennt), und eine Zeile, deren Bedingung nur „Ereignis aktiv“ ist (`conditions`
Typ 12, ohne Flags) und deren Ereignis jährlich von selbst wiederkehrt (`game_event` `schedule_type` 1, `occurence` 525 600,
`linkedTo` 0), zählt mit dem Anteil des Jahres `length / occurence` (`yearly_share`; die Saisonfische der Referenz 13755:
Winterkalmar 0,488, Sommerbarsch 0,512). Die Angel-Referenzen laufen über einen eigenen Zwischenspeicher; nennen Kreaturen und
Angeln dieselbe Referenz mit verschiedenem Ergebnis, behält `goldRefs` die der Kreaturen und es gibt eine `WARNING` (bei
`be949c5` keine). Geschrieben wird jedes Gebiet auf Karte 0 oder 1 (`ContinentID`) mit eigener Tabelle oder eigener Fertigkeit,
dessen Wurf eine Tabelle trifft, auch mit leeren `drops` (13 Stellen mit nur Saison- oder Questfischen); Instanzen fallen weg,
ebenso eine Fertigkeit ohne jede Tabelle (der Wurf fängt nichts). Ein Gebiet, das `AreaTable` nicht kennt, ist eine `WARNING`.
Die Erfolgschance (`skill - need + 5` von 100, unter `need` nichts) rechnet das Addon mit der eigenen Fertigkeit.
**`LD.goldFishItems`:** die Items von `goldFish`, die keine Kreatur gibt, in der Form von `goldItems`. Eine eigene Tabelle, damit
`goldItems` die Items der Kreaturen bleibt: Der Faktor der Pauschalen rechnet über `goldItems`, Fische darin hätten ihn für jede
Kreatur verschoben. Die Fang-Referenzen stehen in `goldRefs`. **Client-Tabelle `AreaTable`:** sie hat Text-Spalten; `export.py`
liest sie als CSV, prüft Kopfzeile und sha256 der ganzen Tabelle und behält nur `ID`, `ContinentID`, `ParentAreaID`
(`CLIENT_KEEP`). Forevers `AreaTable` (1.60.1.71309) hat alle Angelgebiete mit denselben Eltern und Karten.

**Bergbau (seit con-8, `LD.goldMine`):** je Art von Vorkommen `"min:max|drops"` nach den Regeln des Kerns (`mangos-classic`
`src/game/Loot/LootMgr.cpp` `Loot::Release`): Ein Vorkommen ist ein `gameobject_template` vom Typ 3 (`GAMEOBJECT_TYPE_CHEST`),
dessen `minSuccessOpens` (`data4`) über 0 und dessen `maxSuccessOpens` (`data5`) darüber liegt („only vein pass this check“);
nach jedem Abbauvorgang füllt der Kern die Beute (`data1`, `gameobject_loot_template`) neu, bis das Vorkommen erschöpft ist.
Unter `min` Vorgängen sicher, ab `max` nie, dazwischen mit `100 × 0,8 ^ (4 × Vorgänge / max) + Fertigkeit / (Bedarf + 25)`
Prozent; das rechnet das Addon mit der eigenen Fertigkeit (`LG.Gold.MineOpens`). Der Schlüssel ist der englische Name, unter dem
GatherMate2 und das Modul Sammeln ein Vorkommen kennen; von mehreren Vorlagen eines Namens gibt die mit den meisten Spawns
(`gameobject`-Zeilen ihrer `id` und `gameobject_spawn_entry`-Zeilen; bei Gleichstand die kleinste `entry`) den Datensatz.
`drops` je Abbauvorgang mit den Regeln des Angelns (jedes Item einzeln, `c<item>` wo die Chance auf mindestens eins
abweicht), mit einem Unterschied: Eine Zeile mit irgendeiner Bedingung zählt nichts (in den Tabellen der Vorkommen sind das
ein Ort oder ein Item in den Taschen: Blutsplitter nur im Brachland, Verdorbenes Vitriol nur mit dem Quest-Item in Teufelswald).
Die Referenzen laufen über einen eigenen Zwischenspeicher; eine abweichende Referenz ist eine `WARNING` (bei `9f8848e` keine).
**`LD.goldMineItems`:** die Items von `goldMine`, die weder eine Kreatur noch das Angeln gibt, in der Form von `goldItems`.
**`LD.goldMineFill`:** wie oft eine Stelle ein Vorkommen trägt. Jeder Spawn eines Vorkommens (jede Vorlage nach der Regel
oben, über `id` oder `gameobject_spawn_entry`) auf Karte 0 oder 1 mit `spawnMask` über 0; Spawns innerhalb von 3 Yards
sind eine Stelle (dort wechseln sich oft Arten ab: 1 322 der 3 182 Stellen haben Spawns mehrerer Arten, je eine eigene
`guid`). Ein Spawn ist so oft da, wie sein Pool es nach der Regel der Kreaturen zulässt (`pool_gameobject`,
`pool_gameobject_template` über die `id`, Kind-Pools über `pool_pool`: `max_limit` 1 nach `chance`, mehr `max_limit` /
Mitglieder, 0 nie, mal der Anteil der Mutter; ein Pool, den `pool_template` nicht hat, nie); ohne Pool immer. Eine Stelle
trägt die Summe ihrer Spawns, höchstens 1. Schlüssel `"map:cx:cy"` mit `cx = floor(position_x / 200)` (Norden) und
`cy = floor(position_y / 200)` (Westen), so wie `C_Map.GetWorldPosFromMapPos` sie gibt; Wert `"Stellen:Vorkommen"`, die
Vorkommen in Hundertsteln, dahinter nach `|` dieselben je Art (`Index:Hundertstel`, der Index in `LD.goldMineKinds`; ein
Spawn mehrerer Vorlagen gibt jeder Art seinen Anteil zu gleichen Teilen; eine Stelle über 1 alle Arten im selben Maß
weniger; Arten unter einem Hundertstel fehlen). Das Addon nimmt die Zelle einer Stelle und die acht um sie herum
(`LG.Mining.Fill`), sonst den Mittelwert aller Stellen (0,24); die Arten geben die seltenen zurück, die GatherMate2 neben
den häufigen nicht speichert (Silber, Gold, Echtsilber, Dunkeleisen), und teilen die Zeit einer Stelle unter ihren Arten auf.
Forevers eigenes Vorkommen (Schweres Thoriumvorkommen) kennt classic-db nicht; das Addon trägt es selbst (`G.FOREVER_VEINS`
in `EldoUI/Modules/LootGuide/Gold.lua`: ein Schweres Thoriumerz je Abbauvorgang, Händlerpreis aus Forevers ItemSparse).

**Erweiterbar ohne Format-Bruch:** Ein Leser überspringt unbekannte Präfixe in `drops` und unbekannte Tabellen; so
kamen die Chancen (con-4), das Angeln (con-5) und die Vorkommen (con-8) in `goldFormat` 1 dazu, und Kürschnern (eigener Präfix je Mob) könnte
folgen.

**Prüfen:** `generate.py --check` vergleicht `Gold.lua` wie jede andere Datei; `test_generate.py` (Abschnitt „gold“)
deckt Gruppen mit Chance 0, Referenzen mit `maxcount` und verschachtelt, Welt-Drop-Pauschalen, die Grenze 0,1 %,
Quest- und Event-Zeilen, Items ohne Händlerpreis, beide Seiten samt Spielerseite, Münzen, Respawn, geteilte Punkte,
Spawngruppen, Pools, Event-Spawns, die Hälfte-Regel der offenen Welt, den Weg in der Ebene, die Entzauberungsfelder
(Pauschalen-Schlüssel) und seit „con-4“ die Chancen (ein Exemplar, 1 bis 2 Exemplare, ein Item in zwei Gruppen, eine
Referenz zweimal gewürfelt, Quest-Zeilen in Gruppe 0 und in einer Gruppe) und `goldLoot` (sichere Gruppe, Münzen ab 0),
seit „con-5“ das Angeln (Zone mit Unterzone, Referenz mit Gruppe, Unterzone mit eigener Fertigkeit und der Tabelle der Zone,
Gebiet ohne Fertigkeit, Fertigkeit ohne Tabelle, Fertigkeit 0, negative Fertigkeit, Instanz, Gebiet ohne `AreaTable`-Eintrag,
wertlose Tabelle und Questfisch-Unterzone mit leeren `drops`, seltener Fang einzeln, Saison-Referenz mit jährlichem, täglichem
und umgekehrtem Ereignis, `goldFishItems`), seit „con-8“ die Vorkommen (ein Kraut ohne Abbauvorgänge, eine Truhe mit `max` nicht über `min`,
ein Fischschwarm, zwei Vorlagen eines Namens mit Spawns über `gameobject` und über `gameobject_spawn_entry`, ein
Gleichstand, ein Vorkommen ohne Spawn, Zeilen mit Bedingung, Händlerwert je Abbauvorgang, `goldMineItems`; in
`goldMineFill` zwei Spawns einer Stelle in einem Pool und ohne Pool (höchstens ein Vorkommen), ein Kind-Pool mit Chance in
einer Mutter, `max_limit` 0, ein Pool über die Vorlage, ein Spawn zweier Arten, eine Vorlage ohne Mindest-Abbauvorgänge,
`spawnMask` 0, eine Instanz, Kräuter, negative Zellen und die Arten je Zelle) und
den Export einer Client-Tabelle mit Text-Spalten ab; `tools/lootguide/test_lootdata_format.lua` liest die
echte Datei zurück, `tools/lootguide/test_gold.lua` rechnet mit ihr.

## Bekannte Eigenheiten

- **Benannte Ausnahmen** in `overrides/world.json` (11 von 2 923 Weltdrops, 0,38 %; `notWorldDrop`): Rezepte, die über
  die Weltboss-Tabellen (34002/34003: Azuregos, Kazzak, Onyxia, die Grünen Drachen) und die Beruf-Weltdrop-Tabellen
  50557/50563 (50499 für Bücher) kommen, dazu direkt von ein paar Raid- und Dungeon-Kreaturen: 12698, 12716, 12717,
  14509, 14510, 14511, 16253, 22388, 22389, 22390, 22890. Die Regel macht sie zu Weltdrops, EldoUI nicht. Plans:
  Stronghold Gauntlets (12720) und Plans: Invulnerable Mail (12728) kommen über dieselben Tabellen und stehen bei
  EldoUI drin. Unter diesen 13 Items trennen drei Zählungen die beiden Gruppen sauber: Niedrig-Dropper (die 11
  Ausnahmen 4–21, die beiden anderen 22 und 25), alle Dropper (≤ 29 gegen 33/37) und Niedrig-Dropper mit direktem Weg
  (≤ 13 gegen 17/20). Als Regel taugt keine: die Schwelle wäre an zwei Positiven eingepasst (bei den
  Niedrig-Droppern Abstand 1), und über alle Weltdrops angewandt würfe „mindestens 22 Niedrig-Dropper“ 18 Weltdrops
  hinaus, die EldoUI führt: 11 Zone-Drops von Razorfen Downs (z. B. 10567, je 19 Niedrig-Dropper) und die 7
  AQ-Formeln; „mindestens 30 Dropper“ 62, „mindestens 14 direkte“ 2 721. Andere Merkmale (Karten, Ränge, Bindung,
  Instanz-Listen) trennen nicht. Die benannten Ausnahmen bleiben daher. `generate.py` gibt eine `WARNING`, sobald die
  Regel eine Ausnahme nicht mehr braucht oder das Item fehlt.
- `LD.worldDrops`, **Regeln 2 und 3 sind schwächer belegt** als Band und Chance: sie sind aus den Daten gesucht
  (keine Spalte von classic-db sagt „Weltdrop“), lassen 11 benannte Ausnahmen übrig und hängen zum Teil an einem
  Beleg (AQ-Formeln, Tabelle unten). Ein neuer classic-db-Stand kann sie widerlegen.
- `LD.worldDrops`, wie knapp die Regeln trennen: **2 %** ist die Schwelle von `LD.loot`; mit 1 % oder 5 % treffen
  Band und Median nicht mehr alle (2 914 bzw. 2 908 von 2 923). **8** Niedrig-Dropper (Regel 3) hat Spielraum: von
  den Items, bei denen kein Niedrig-Dropper über eine Referenz kommt, haben die nicht aufgenommenen höchstens 7, die
  aufgenommenen mindestens 46; jede Grenze von 8 bis 46 gibt dasselbe (mit 47 fehlt Recipe: Wildvine Potion).
  Regel 2 mit „gleich mit welcher Chance“ belegen nur die AQ-Formeln (20727, 20728, 20729, 20730, 20731, 20734,
  20736): ihr einziger Dropper draußen ist General Rajaxx mit 5,8 %; verlangt man auch dort unter 2 %, fehlen diese 7.
  Ein Gegenbeleg ist 22890 (Tome of Frost Ward V, eine der 11 Ausnahmen): es kommt über Regel 2 nur durch Dropper
  draußen über 2 % herein (Azuregos 8,6 %, Lord Kazzak 3,8 %); mit „draußen unter 2 %“ fiele es weg, die AQ-Formeln
  aber auch.
- **Benannte Ausnahmen** in `overrides/spawns.json` (1 von 4 613 Einträgen von `LD.spawns`; `spawnsOf`) und
  `overrides/services.json` (1 von 340 Einträgen von `LD.serviceExtras`, 0,29 %; `name`):
  - Balnazzar (10813) steht mit dem Spawn von Grand Crusader Dathrohan (10812) in `LD.spawns`
    (`329|3416,-3045,137,1`). `generate.py` warnt, sobald er eigene Spawns hat, nicht
    mehr in `LD.mobs` steht oder Dathrohan keinen Spawn mehr hat.
  - Michael (10047) steht in `LD.serviceExtras` ohne Namen. Er ist die einzige Kreatur dieses Namens; kein anderer
    Stallmeister oder Reparierer hat einen leeren Namen, und nichts in classic-db unterscheidet ihn. `snapshotName`
    hält den Namen der Momentaufnahme fest; ein anderer Name oder ein Michael, der in keiner der beiden Tabellen mehr
    steht, gibt eine `WARNING`.
- Camps (`gen/camps.py`), wie sicher die Schritte sind: **80 Yards** sind scharf: das weiteste zusammengelegte Paar
  liegt 79,962 Yards auseinander, das nächste getrennte 80,003; jede Grenze in (79,962; 80,003] gibt dieselben Dateien
  (79,9 oder 80,1: 2 bzw. 4 Zeilen falsch; 79,5 oder 80,5: je rund 10). **Rundung half to even** statt half up
  entscheidet 58 Zeilen in `Spawns.lua` und 11 in `Services.lua`; **float32-Kurzform** statt exaktem Float-Wert
  6 Zeilen in `Spawns.lua` (keine in `Services.lua`). Bei Gleichstand der Karten widerspricht keiner der 17
  anderen Gleichstände der Instanz-Regel (keine dieser Kreaturen hat eine Instanz). Der **Start beim kleinsten x** ist der einzige
  getestete Start, der die 3-Camp-Einträge trifft (der erste Spawn nach guid trifft 863 von 1 339, der weiteste vom
  Mittelwert 751, k-means++ mit festem Zufall rund 380; jeder Spawn als Start durchprobiert: nur „kleinstes x“
  trifft 1 337, die übrigen 2 sind die Rundung aus Schritt 2). **Zusammenlegen in Reihenfolge** statt „nächstes Paar
  zuerst“ entscheidet 27 Einträge, „kein neuer k-means-Lauf“ 43 Einträge mit 2 Camps und einen mit 3. Bei gleicher
  Größe **x vor y** entscheidet 312 Zeilen. Die **Reihenfolge der Spawns** (nach guid) unterscheiden die Daten nicht:
  umgekehrt gibt dieselbe Datei; sie wirkt nur bei Gleichständen in der Startwahl und bei Rundungen auf ,5.
  Untersucht und verworfen: einfaches Single-Linkage mit festem Radius, Leader-Clustering (80 Yards, laufender
  Mittelwert), k-means mit festen oder zufälligen Starts, mit dem kleinsten SSE aus vielen Starts, mit 3D-Abstand,
  mit festen Schrittzahlen, „k verkleinern, bis alle Mittelpunkte 80 Yards auseinander liegen“.
- `Services.lua`: Ob „offene Welt“ die Karte der Camps meint, alle Spawns oder irgendeinen Spawn, unterscheiden die
  Daten nicht (keine Dienst-Kreatur hat Spawns drinnen und draußen). Welche Art gewinnt, wenn eine Kreatur zwei hat,
  ist offen (keine hat zwei; Exit-Code 2).
- `LD.rares`: Dass alle Spawns draußen sein müssen, belegt nur General Rajaxx (15341, auch auf Karte 509); dass eine
  Loot-Tabelle nötig ist, belegen die Fraktionsführer (Rang 3: Thrall, Cairne, …).

- `locales/German/locales_page_text_german.sql` hat doppelte Schlüssel (Seitentexte braucht niemand); `build_db.sh`
  nennt das bei jedem Lauf. (Der zweite bekannte Fehler, `locales/Chinese/locales_quest.sql`, entfiel mit format 2:
  die chinesischen Locales werden nicht mehr geladen; `deDE` kommt aus einer eigenen Datenbank und bleibt gleich.)
- `LD.build` ist das Datum des classic-db-Commits (`git log -1 --format=%cs`).
- `LD.version` folgt unserem Schema „con-<n>“, `attuneVersion` „con-<n>-<commit>“ (BAUPLAN, Entscheidungen 6;
  format 2 „con-1“, seit Paket F „con-2“). Beides sind Texte; nichts wertet sie als Zahl aus. `<n>` steigt, wenn sich der Inhalt
  ändert.
  `overrides/version.json` hält Version, `attuneVersion` und den Commit fest, für den sie gelten; eine
  Momentaufnahme eines anderen Commits gibt eine `WARNING` („LD.version und attuneVersion prüfen“). `attunements`
  schreibt `attuneVersion` aus dieser Datei; läuft `core` ohne `attunements` (`--only core`), gibt eine andere
  `attuneVersion` im vorhandenen `Attunements.lua` weiter eine `WARNING`.
- `LD.mobs`, Farmquellen: **6** ist exakt (5 oder 7: 59 bzw. 41 Kreaturen falsch); die Gleichstandsregel ebenso
  (größere ID zuerst: 114 fehlen, 109 zu viel). **2 %** ist die Schwelle von `LD.loot`; für die Farmquellen
  geben nur Werte in (1,82 %, 2,16 %] dasselbe `LD.mobs` (1,5 bis 1,7 % nehmen 3 Kreaturen mehr auf, 2,17 % eine
  weniger). **Weniger als 30 Droppern** ist eine Schwelle mit Spielraum: das größte Item, dessen Chancen unter 2 %
  zählen müssen, hat 24 Dropper (Narain's Scrying Goggles, Flamewaker Priest/Healer mit 1 %), das kleinste, bei dem
  sie nicht zählen dürfen, 45 (Purple Lotus, Firebloom); jede Grenze von 25 bis 45 gibt dasselbe.
- `LD.mobs`, **Ingenieurs-Geräte keine Farmquelle** (Paket F; statt einer benannten Ausnahme, weil die Regel die
  Ursache trifft und künftige Geräte mitnimmt). Geprüft gegen die Alternativen, je bei `ec4f596` und `be949c5`:
  „Farmquelle nur mit Spawn“ wirft bei `ec4f596` 131 echte Farmquellen hinaus (beschworene Quest-Gegner wie
  Myzrael 2755, Lord Kragaru 12369, Prince Skaldrenox 15203) und nimmt 21 andere auf; verworfen; „nicht von einem Item
  beschworen“ wirft auch Dig Rat (3444, vom Quest-Item Unconscious Dig Rat, Klasse 15) hinaus. Die Geräte-Regel
  nimmt bei `ec4f596` nur 2674 heraus, bei `be949c5` die vier Geräte und holt 1483 und 6227 zurück; sonst ändert
  sie nichts. Von den 12 Kreaturen, die Geräte beschwören, haben nur diese vier Loot und keine einen Spawn; die
  Regel greift nur ohne Spawn, weil ihr Grund ist, dass ein Spieler das Gerät hinstellt. Beschwörungs-Effekte:
  `SUMMON_EFFECTS` (28, 41, 42, 56, 73, 74, 87–90, 93, 97, 112; nicht 104–107, die Objekte beschwören).
- `LD.mobs`, Regel 3: dass Tiere mit NPC-Flags nicht zählen, belegt nur Crag Stalker (4126, Questgeber-Flag). Ziele
  von `LD.quests` (Regel 1) braucht `LD.mobs` (212 Kreaturen kämen sonst nirgends her), für `LD.objects` ändern sie
  nichts. Event-Mobs und -Händler (Events.lua) tragen nichts Eigenes bei und werden nicht gelesen.
- Farmquellen, welche Items: für Kreaturen zählen die `i`-Starter (sonst fehlen 126, 458 Murloc mit Captain
  Sander's Treasure Map und 10617 Galak Messenger), für Truhen nicht (sonst stünden 4 Objekte zu viel drin, die einen
  Questbrief geben: 2560, 2656, 3076, 19861). Gestellte Items und Zielitems von `LD.attunes` ändern bei `ec4f596`
  an keiner Stelle etwas und bleiben draußen.
- instanceKey: Der knappste Fall der Flügelregel ist Awbee (10740, Schwarzfelsspitze): der nächste Boss ist 1,16-mal
  näher als der des anderen Flügels. Nur Bosse zählen; mit Bossen und Trash als Bezugspunkten kommt dasselbe heraus.
- `object_loot()` (format 1: `LD.objectLoot`): Die Weltdrop-Ausnahme „nur über eine Referenz“ belegt nur eine Truhe (Battered Chest 106318, deren
  Rezepte über die Referenztabelle 50502 kommen); „Referenztabellen mit World Drop im Namen fallen weg“ erklärt es
  ebenso.
- `LD.tameSpells` hängt an wago.tools: `CreatureSpellData` ist Client-Datei, keine classic-db-Tabelle. Die Zeilen für
  die Tiere von classic-db sind in jedem Classic-Era-Build seit 1.13 gleich (1.15.9 hat eine Zeile mehr, die kein Tier
  nutzt); `CLIENT_BUILD` steht fest, damit die Momentaufnahme reproduzierbar bleibt.
- `LD.loot`, wie knapp die Schwellen trennen (gemessen an den 2 066 Kreaturen von `LD.loot`):
  - **2 %** ist eine echte Regel: Sie trennt in zwei unabhängigen Zweigen genau an derselben Stelle. Waffen,
    Rüstung und Rezepte aus `LD.worldDrops`: 935 Zeilen bleiben, die kleinste mit 2,0 % (9294 bei 2605); 64 575
    fallen weg, die größte mit 1,9 % (8390 bei 8200; davor 1,84, 1,74). Sonstige Items ab Qualität 2 mit 3 oder
    mehr Kreaturen in der offenen Welt: 136 bleiben ab 2,0 % (1206 bei 5932), 6 674 fallen weg, die größte mit
    1,9608 % (7910 bei 5320).
  - **1 % für Qualität 1** (`Q1_MIN`) ist schwach belegt: Nur eine Zeile fällt damit weg (Burning Key 4483 bei
    2760, 0,06 %); die kleinste, die bleibt, hat 1,0 % (Captain Sander's Treasure Map 1357). Jeder Wert über 0,06
    bis 1 % gibt dasselbe; es könnte ebenso eine Einzelausnahme sein.
  - **Weniger als 3 Kreaturen in der offenen Welt** (`OPEN_WORLD`): Items unter 2 %, die bleiben, haben 0 bis 2
    solche Kreaturen; die, die wegfallen, 4 und mehr (die kleinsten: 4, 6, 7). 3 oder 4 geben dasselbe. Gemeint
    ist vermutlich „Weltdrop, weil weit verbreitet“; eine Bedeutung wie bei den 60000er-Referenzen hat die Zahl
    nicht.
  - Ein neuer classic-db-Stand kann die beiden schwachen Schwellen verschieben.
- Items, Regel 4: Dass Truhen hier nicht zählen, belegt nur ein Item („Heated Ancient Blade“, Qualität 4, nur aus
  einer Truhe, nicht dabei). „Genau Qualität 3 von irgendwem“ erklärt die Daten ebenso; ein neuer classic-db-Stand
  kann zwischen beiden Lesarten unterscheiden.
- **Benannte Ausnahmen** in `overrides/quests.json` (3; je Abschnitt unter 0,1 %). `generate.py` gibt eine `WARNING`,
  sobald die Regel eine Ausnahme nicht mehr braucht (oder die Quest/das Item fehlt):
  - `toJourney` 151 „Poor Old Blanchy“: gibt einen weißen Umhang (feste Belohnung) und käme damit nach `LD.quests`;
    EldoUI führt sie in `LD.journey`. 11 Quests haben keine Ketten-Verbindung (weder eigene noch fremde
    `PrevQuestId`, `NextQuestId`, `NextQuestInChain`, `BreadcrumbForQuestId`), ein festes weißes Ausrüstungsteil als
    einzige Ausrüstungsbelohnung, und keine Datei nennt sie: 34, 83, 151, 385, 781, 816, 958, 1141, 5401, 5405, 5503.
    EldoUI führt alle außer 151 in `LD.quests`; von den 27 Quests dieser Art in `LD.quests` holt bei 17 keine andere
    Saat sie über eine Kette herein, sie stehen als eigene Saat dort. Keine Regel trennt 151 von den anderen zehn.
  - `toQuests` 2299 „To Hulfdan!“: Breadcrumb des Breadcrumbs 2298; nach der Regel nicht dabei, und sein Zwilling 2259
    (Breadcrumb des Breadcrumbs 2260) steht bei EldoUI in `LD.journey`. `quest_template` unterscheidet die beiden
    nicht.
  - `notQuestByItem` 2173 „Old Leather Belt“: weiße Wahlbelohnung von 376 wie Flax Bracers (6060) daneben und wie
    Rustic Belt (2172, Belohnung von 170 „A New Threat“), die EldoUI beide führt; nichts in `item_template`
    unterscheidet sie (EldoUI führt das Item auch nicht in `LD.items`).
- Quests, wie knapp die Regeln trennen (gegen EldoUIs Listen): ohne die Rückwärts-Kante über `NextQuestId` fehlen 105
  Quests, ohne `NextQuestInChain` 20, ohne Breadcrumbs 46, ohne Event-Quests 281, ohne `LD.classChains` 172, ohne
  Ziel-Quests 12, ohne `instanceKey` 147; ohne den Ausschluss von Method 1 stünden 34 Quests zu viel in `LD.journey`.
  Ob eine Ausrüstung der Qualität 0 als Saat zählt, entscheidet bei `ec4f596` nichts (mit „ab Qualität 1“ dasselbe).
- `LD.journey`, Flag `u`: Spawns zählen wie in `LD.mobs` (`spawn_guids`, auch `creature_spawn_entry` und
  Spawngruppen); bei `ec4f596` gibt die Spalte `creature.id` allein dasselbe (23 Quests mit `u`).
- `LD.tokens`: Qualität ab 2 für den Token (ab 1: 65 Tokens zu viel), Ausrüstung ab 3 als Belohnung (ab 2: 4
  falsch, ab 4: 18), Handwerksgüter ausgenommen (sonst 9 zu viel), Ausrüstung selbst ausgenommen (13347, 18706).
- `LD.questByItem`, „Ausrüstung ab Qualität 1“: belegt nur Ripped Prospector Belt (4982, Qualität 0, Belohnung von
  738), der fehlt; ebenso „jede Ausrüstung außer Qualität 0“. Steht in der Tabelle unten.
- **Instanz-Quests, Hand-Liste** (`instances.json` `quests`, 229 von 705 Einträgen): Die Zonenregel (`ZoneOrSort` =
  Gebiet der Instanz bzw. der Gruppe ihrer Flügel) stellt 476 Quests richtig und keine falsch. Für die übrigen fand
  sich keine Regel: 147 kommen aus anderen Zonen (die T0.5-Ketten „An Earnest Proposition“, „Just Compensation“,
  „Anthion's Parting Words“, „Saving the Best for Last“ verteilt auf LBRS/Strat/Scholo, Ruf-Abgaben wie
  „Uniform Supplies“, Klassenquests wie „The Test of Righteousness“, Bücher von Düsterbruch), 82 sind Zonen-Quests, die
  in einem Flügel oder einer anderen Instanz stehen: 50 Gruppen-Gebietsquests in einem Flügel ihrer Gruppe, 2
  Gruppen-Gebietsquests in einer anderen Instanz (6569 aus Schwarzfelsspitze in `bwl`, 8949 aus Düsterbruch in
  `lbrs`), 27 Quests mit dem Gebiet von AQ40 in `aq20` und 3 Quests mit dem Gebiet einer Instanz in einer anderen
  (6522 `downs` → `kraul`, 6642 `mc` → `brd`, 7604 `brd` → `mc`). Durchprobiert:
  `reqTargets` mit Spawn in der Instanz (dazu 3 Quests richtig), Ziel-Items, die dort droppen (bester Dropper, im
  Boss- oder Trash-Loot; bringt 14 Falsche und trifft die T0.5-Quests nicht), Ort von Geber/Ender, Nachbarn in der
  Kette (Flügel-Zuordnung: 76 bzw. 67 von 98 Gebietsquests). Keine trägt ohne Falsche. `generate.py` warnt, sobald die
  Zonenregel einen Hand-Eintrag schon selbst gibt oder die Quest fehlt.
- **Flügelregel des Trashs** (Summe der Abstände, die Höhe doppelt wie bei den Routen): trifft alle 184 Kreaturen von
  `LD.mobs` auf den geteilten Karten, ohne Ausnahme. Mit dem einfachen 3D-Abstand waren es 183: Rage Talon Fire
  Tongue (10372) hat 8 Spawns, je 4 näher an einem Flügel; die Summe (595 Yards zu LBRS, 630 zu UBRS) stellte ihn nach
  LBRS, EldoUI führt ihn in UBRS (bis P8 eine benannte Ausnahme, `trashWing`). Erst die Gewichtung, die die Routen
  ohnehin brauchen, stellt ihn richtig. Spielraum des Gewichts für `Instances.lua` allein (bei `ec4f596` und 04bc476
  gleich): **1,29 bis 2,003**; darunter (1,28) fällt 10372 wieder nach LBRS, darüber (2,004) wandert Blackhand
  Assassin (10318) nach UBRS. Bindend ist der engere Spielraum der Routen (2,0–2,0026). Mit 3D gemessen: Mittelpunkt
  zum nächsten Boss 181 (wie `creatures` für `instanceKey` außerhalb des Trashs), Mehrheit der Spawns 182, Median
  179, nächster Einzel-Spawn 181, Summe der Quadrate 180; jede in 2D schlechter (171 bis 180); ohne `also` dasselbe,
  ohne `rare`-Bosse 182.
- **Benannte Ausnahmen der Klassenketten** (`attunements.json` `notClassChain`, 4 zu 83 Ketten, 4,8 %): Die Regel
  macht diese Gruppen zu Ketten, EldoUI führt sie nicht: Schurke 1998/1999 (Fenwick Thatros, nur Untote),
  6681/6701 (Ravenholdt, die zweite wiederholbar); Schamane 7667/8258 (Darkreaver); Magier 9362/9364 (Warlord Krellian).
  Flags, Geber, Belohnungen, Rassen und Breadcrumbs trennen sie nicht von den 83 Ketten. Die Breadcrumb-Zwillinge
  2259/2260 und 2298/2299 (dieselben wie bei der Quest-Ausnahme 2299) erklärt dagegen eine Regel: alle Quests der
  Gruppe sind Breadcrumbs; das trifft unter den 87 Gruppen der Kettenregel genau diese zwei (belegt nur durch sie). Die Reihenfolge der Ketten
  einer Klasse geben „`QuestLevel` der letzten Quest“ und „kleinstes `MinLevel`“ (je dann die erste Quest) gleich;
  gewählt ist die erste.
- `LD.attuneSteps`: `PrevQuestId` < 0 (die Vorquest muss nur aktiv sein) ändert bei `ec4f596` nichts (mit und ohne
  dieselben 11 Einträge); die Regel folgt ihm nicht, wie `allOf`/`anyOf` in `LD.quests`. Kein Zielitem ist eine
  Wahlbelohnung (nur `RewItemId` zählt).
- `LD.events`, `quests`: Quests, die ein Event-Objekt gibt, zählen nicht (sonst 8 zu viel: 9029 in Love is in the
  Air, 8409 in Hallow's End, sechs Geschenke in Winter Veil: Gifts); Kreaturen, die das Event nur entfernt (negatives
  Event), auch nicht. Event-Namen: die Datumsregel belegen Event 28 allein und die Events 4 und 5 zusammen mit der
  Regel für den letzten Teil; die belegen nur diese beiden (bei `ec4f596` und 04bc476 die einzigen Beschreibungen,
  deren letzter Teil mit dem Namen beginnt).
- **Klauseln aus Korrektheitsgründen, von den Daten nicht entschieden** (bei `ec4f596` und 04bc476 gibt der Code ohne
  sie dieselben Dateien; sie stehen da, weil die Spalte es so meint, nicht weil ein Fall es verlangt):
  - `routes`: `also` in den Boss-Punkten der Flügel (nur `npc`: dieselbe `Routes.lua`); ein Test hält es.
  - `routes`: der Ersatzpfad aus `creature_movement_template` nur mit `PathId` 0 (andere `PathId`s als Ersatz:
    dieselbe Datei); ein Test hält es.
  - `routes`: beim Start der Route (fernstes Pack des ersten Segments) gewinnt bei Gleichstand der kleinere Index
    (umgedreht dieselbe Datei; bei `ec4f596` und 04bc476 kein Gleichstand); ein Test hält es.
  - `routes`: die Boss-Punkte nur auf der Karte des Dungeons (nur General Rajaxx hat einen Spawn draußen, ohne
    Wirkung); ein Test hält es.
  - `attunements`: `abs(NextQuestId)` in der Kettenregel (2 Quests haben eine negative `NextQuestId`; ohne `abs`
    dieselbe Datei); ein Test hält es.
  - `instances`: `required_item2` im `access` (kein Trigger setzt die Spalte).
  - `events`: der Lookahead `(?= - |$)` der Datumsregel (ohne ihn dieselbe Datei; ein Test hält ihn).
  - `events`: nur positive Events in `game_event_creature`. Als eigene Schlüssel gelesen ändern die 110 negativen
    Zeilen nichts (es gibt kein Event mit negativer Nummer). Liest man ein negatives Event dagegen als sein positives
    (Betrag), ändern sich die `mobs` von 2 Events (27 Nights, 123): in dieser Lesart entscheiden die Daten also doch.
  - `events`: nur Events, die `game_event` hat (`game_event_quest`/`game_event_creature` nennen keine anderen).
  - `spawns`: von `spawnsOf` nur borgen, wenn die Kreatur keine eigenen Spawns hat (Balnazzar hat keine; hätte er
    welche, warnt `generate.py` ohnehin).
- **Regeln mit nur einem Beleg** (bei `ec4f596`; der Code bleibt, wie er ist, aber ein neuer classic-db-Stand kann
  sie widerlegen). **Geprüft bei `be949c5` (Paket F): keine widerlegt, keine bekam einen zweiten Beleg.** Die
  Tabellen, an denen sie hängen, änderten sich kaum (`npc_trainer`, `npc_vendor` bis auf eine Zeile, Quest-Belohnungen,
  Locales, `game_event` und die Spawns der Dienste gleich). In `creature_template` änderten sich: `ExtraFlags` (598
  Kreaturen, nicht gelesen), `SkinningLootId` (23, nicht gelesen), `SpellList` (11, nicht gelesen), **`LootId`** (die
  drei Geräte 2673, 2676, 12426; gelesen, der Anlass der Geräte-Regel), `StaticFlags1` (3), `DamageMultiplier`,
  `DamageVariance`, `MechanicImmuneMask` (je 1, 7846), `EquipmentTemplateId` (1; alle nicht gelesen), **`NpcFlags`**
  (Tamed Kodo 11627, 1 → 0; gelesen von Regel 3, `services`, `routes`, ändert nichts: kein zähmbares Tier, kein Dienst),
  **`MovementType`** (Gahz'ranka 15114) und **`UnitFlags`** (15140; beide gelesen von `routes`, `Routes.lua` gleich),
  dazu die neue Spalte `ImmunityFlags` (nicht gelesen). Nachgemessen: `Q1_MIN` trennt weiter für jeden Wert über 0,06 % bis 1 %, `OPEN_WORLD` 3 oder 4,
  `FARM_FEW` 25 bis 45; ohne Rang 2 in `RARE_RANKS` fehlt weiter Sister Hatelash; Gleichstände der Karten weiter 18,
  nur General Rajaxx mit Instanz. `World.lua`, `Vendors.lua`, `Recipes.lua`, `Services.lua`, `Events.lua`,
  `Instances.lua`, `Routes.lua` und `Items.lua` sind bis auf die erste Zeile gleich geblieben.

  | Regel | einziger Beleg | bei neuen Daten prüfen |
  |---|---|---|
  | `LD.loot`: Qualität 1 erst ab 1 % (`Q1_MIN`) | Burning Key 4483 bei 2760 (0,06 %) fällt weg | ob weiße Quest-Items/Schlüssel unter 1 % dazukommen, die EldoUI zeigen würde; jeder Wert über 0,06 % bis 1 % trennt heute gleich |
  | `LD.objectLoot`: Weltdrop-Ausnahme nur über eine Referenz | Battered Chest 106318 (Rezepte über Referenz 50502) | Truhen mit direkten Weltdrop-Zeilen unter 2 %; „Referenztabellen mit World Drop im Namen“ erklärt es ebenso |
  | `LD.loot`: Rang 2 in `RARE_RANKS` (weiße Ausrüstung) | Sister Hatelash 5785 (Item 4772; der andere Rang-2-Fall, 6228, ist zugleich Instanzboss) | weitere Rang-2-Kreaturen mit weißer Ausrüstung ab 1 % |
  | `LD.mobs` Regel 3: zähmbare Tiere ohne NPC-Flags | Crag Stalker 4126 (Questgeber-Flag) | neue zähmbare Tiere mit NPC-Flags (Händler, Questgeber) |
  | Items, Regel 4: nur von Kreaturen, nicht aus Truhen | Heated Ancient Blade (Qualität 4, nur aus einer Truhe) | blaue/lila Items, die nur Truhen geben; „genau Qualität 3 von irgendwem“ erklärt es ebenso |
  | `LD.questByItem`: Ausrüstung erst ab Qualität 1 | Ripped Prospector Belt 4982 (Qualität 0, Quest 738) fehlt | graue Ausrüstung als Questbelohnung |
  | `LD.vendors` Regel 5: Ruf-Item, das eine Quest nennt | 13724, 22014 (Argentumdämmerung) | Ruf-Items mit und ohne Quest bei Händlern |
  | `LD.vendors` Regel 4: Rezept ab Qualität 2 ohne Handwerk | Tome of Tranquilizing Shot 16665 | grüne Klassenbücher oder Bücher ohne Handwerk bei Händlern |
  | `LD.trainer`: Werte vom Trainer mit der kleinsten ID | 13622 (1317: 2 255; 11072/11074: 2 250) | Crafts, die verschiedene Trainer verschieden teuer lehren |
  | `LD.trainer`: nur `Effect1` eines Lern-Zaubers | Goblin Mortar 12768 (13240 in Effekt 2 fehlt) | weitere Lern-Zauber mit zwei Crafts |
  | `LD.crafts`: höchster Rang mehrerer Rezepte | 7153 (Rezepte mit 125 und 185) | Crafts mit mehreren Rezepten verschiedenen Rangs |
  | `LD.worldDrops` Regel 2: draußen mit beliebiger Chance | AQ-Formeln 20727 ff. über General Rajaxx (5,8 %); Gegenbeleg 22890 (Ausnahme, nur über Azuregos/Kazzak über 2 %) | weitere Items, deren einziger Dropper draußen über 2 % liegt |
  | `LD.worldDrops`: Median bei gerader Zahl = Mittelwert der beiden mittleren | keiner: unterer, oberer und Mittelwert treffen alle 2 923 (1 256 Items mit gerader Zahl) | ein Weltdrop, bei dem die drei verschieden gerundet werden |
  | `LD.rares`: Spawns nur draußen | General Rajaxx 15341 (auch Karte 509) | Rares mit Spawns drinnen und draußen |
  | Locales: Texte, wie sie stehen (kein Abschneiden von Leerzeichen am Ende) | keiner: kein gewählter Text endet bei `ec4f596` mit einem Leerzeichen, mit `rstrip` kommt dasselbe heraus | Locale-Texte mit Leerzeichen am Ende (`LD.questText` schneidet sie im Englischen ab) |
  | Camps: bei Gleichstand der Karten die Karte der eigenen Instanz | General Rajaxx 15341 (je ein Spawn auf Karte 1 und 509, steht auf 509); die 17 anderen Gleichstände haben keine Instanz und nehmen die kleinste Karte (0) | Gleichstände einer Instanz-Kreatur; als Ausnahme statt Regel wäre es dieselbe Datei |
  | `LD.services` `i`: Gastwirt-Flag nur mit Untertitel „Innkeeper“ | die 9 Reittierhändler mit Gastwirt-Flag (alle mit anderem Untertitel) | Gastwirte mit anderem Untertitel |
  | `LD.services` `w`: Waffenmeister am Untertitel „Weapon Master“ | die 8 Waffenmeister (alle `TrainerType` 2) | Waffenmeister mit anderem Untertitel |
  | `LD.services`, `LD.serviceExtras`: nur Karte 0 und 1 | 2 Trainer (Henry Stern 8696, Annora 11073) und 11 Stallmeister/Reparierer in Instanzen und Schlachtfeldern | Dienste in Städten außerhalb von 0/1 |
  | `LD.attunes` `doorQuest` nur bei Raid-Zielen | Naxxramas 9378 (einziger Eintrag); Gegenbeleg die Aqual-Essenz (`misc`, Molten Core) ohne 7848 | weitere Raids mit Tür-Quest, die nicht Zielquest ist |
  | `LD.events` `name` ohne „ - <Monat> <Jahr>“ | Event 28 (Darkmoon Faire (Mulgore) - Building Stage 1) | weitere datierte Event-Namen |
  | `LD.events` `name` ohne letzten Teil, der mit dem Namen vor „ (“ beginnt | Events 4 und 5 („Darkmoon Faire (…) - Darkmoon Faire Open“; beide nach derselben Lesart) | weitere Event-Namen, deren letzter Teil den Namen wiederholt oder nur ähnlich beginnt |
  | `LD.instances` Boss-`loot`: beim Gleichstand die erste Quelle (`npc`, dann `also`, dann `object`) | keiner (ein Gleichstand gibt dieselbe Zahl; anders würde es nur bei Quest- gegen Normaldrop) | ein Item, das Boss und Truhe gleich wahrscheinlich geben, eins davon als Questdrop |
  | Flügel: beim Gleichstand der Summe der erste in `instanceOrder` | keiner | eine Kreatur genau zwischen zwei Flügeln |
  | Routen: Grenze der Verlinkung (35 Yards) | ohne Grenze ändern sich 4 Packs, die Ränder des Spielraums 33,7–36,1 hängen an 1 (Zul'Farrak 2090281) bzw. 2 Packs (BRD 2300528/2300534) | Verlinkungen über 30 Yards in Dungeons |
  | Routen: Ränder der Höhensperre (5,9–6,8) | je 2 Packs (Shadowfang 3300015/3300024 unten, BRD bei 6,83 oben); die Sperre selbst entscheidet 413 | Paare mit 6–7 Yards Höhenunterschied |
  | Routen: höchstens drei Teilungen (`SPLITS`) | 4 statt 3 ändert nur 9 Packs (unbegrenzt 14); 2 dagegen 110 | Gruppen über 8 Spawns, die bei 4,802 Yards noch zusammenhängen |
  | Routen: Höhe doppelt (`Z_WEIGHT`), soweit es die Packs betrifft | 1,5 bzw. 2,5 ändern nur je 5 Packs (die Flügelgrenze in Blackrock Spire); die Routen hängen dagegen stark daran (19–23 von 26) | Spawns zwischen zwei Flügeln mit großem Höhenunterschied |
  | Routen: Spawngruppen ohne Formation verbinden auf der obersten Stufe | Sunken Temple 1090162 (Gruppe 1090045, drei Saturated Oozes bis 16 Yards); Gegenbeleg die Formationen in DM West (Illyanna mit Ferra, zwei Arcane-Torrent-Patrouillen), die getrennte Packs bleiben | weitere Spawngruppen in Dungeons |
  | Routen: Eintrag eines Spawns = kleinster `creature_spawn_entry` | keiner: der kleinste ist bei `ec4f596` immer auch der erste | ein guid, dessen erster Eintrag nicht der kleinste ist |
  | Routen: Spawngruppen nach ihrer gerundeten Zusammensetzung, Einträge nach guid verteilt | bei `9f8848e` haben 43 der 48 Gruppen in Dungeons einen Gleichstand beim Runden (Stratholme: die Kadaver je 1,44; Sunken Temple: z. B. 1090290 `8319*3,5277,5280,5283` aus 3,75 und dreimal 0,75); der größere Eintrag beim Gleichstand ändert 49 Packs, die guids rückwärts 30 (dieselben Packs mit anderen Mitgliedern; dabei wandert Lady Anacondra (3671) mit `b1` von Pack 4300055 nach 4300301, und die vorgeschlagene Route von Wailing Caverns ändert sich). Im Spiel ist beides Zufall | eine Gruppe, die weniger Punkte füllt, als sie hat (bei `9f8848e` keine in Dungeons), oder die eigene und zufällige Einträge mischt (keine) |
  | Routen: Pfad des ersten Patrouillen-Spawns mit mindestens zwei Wegpunkten | 4 Packs, deren kleinster Patrouillen-guid nur einen Wegpunkt hat (LBRS 2290371, UBRS 2290056, Wailing 4300096, Zul'Farrak 2090018) | ob „der längste Pfad“ oder „der Master“ dasselbe gibt |
  | Routen: Gleichstände bei Flügel, Segment und fernstem Pack (der frühere Boss, der kleinere Index) | keiner (kein Gleichstand bei `ec4f596` und 04bc476) | Packs oder Spawns genau gleich weit von zwei Bossen |
  | `LD.sources`: bei gleicher Chance Kreaturen vor Objekten | 6 Items mit Gleichstand zwischen `n` und `o` (z. B. 12800 `n6146:0.5` vor `o153453:0.5`); in allen hat die Kreatur auch die kleinere ID, „nach ID über beide Arten“ gibt dasselbe, „Objekte zuerst“ nicht | ein Gleichstand, bei dem das Objekt die kleinere ID hat |

- `Vendors.lua`, Regel 5 (Ruf und von einer Quest genannt) belegen nur zwei Items (Enriched Manna Biscuit 13724,
  Hallowed Brazier 22014, beide bei den drei Quartiermeistern der Argentumdämmerung); Ruf allein (Blessed Sunfruit,
  Mantle of the Dawn) oder Quest allein (Coarse Thread, andere Handwerksgüter, Getränke) reicht nicht.
  Regel 4 (Rezept ab Qualität 2 ohne Handwerk) belegt nur Tome of Tranquilizing Shot (16665). Steht in der Tabelle.
- `Recipes.lua`: Dass die Kosten vom Trainer mit der kleinsten ID kommen, belegen 3 Crafts, bei denen Trainer
  verschieden viel verlangen (10621: 4 000 bei 7870, 9 000 bei 7871; 10647; 13622: 2 255 bei 1317, 2 250 bei 11072 und
  11074, also nicht das Minimum und nicht der häufigste Wert). Dass nur `Effect1` eines Lern-Zaubers zählt, belegt nur
  Goblin Mortar (12768: lehrt 12716 und in Effekt 2 13240 „The Mortar: Reloaded“, das fehlt); 28 Trainer-Zeilen haben
  einen zweiten Lern-Effekt. Der höchste Rang bei mehreren Rezepten belegt nur 7153.
- Items, nicht belegt bei `ec4f596` (kein ausgewähltes Item hat sie): die Waffenfertigkeiten 136, 176, 228, 229
  und 473 (aus der Liste der Classic-Waffenfertigkeiten übernommen), Aura 85 mit einer anderen Energie als Mana
  (wird als `e<id>` gelistet), Angelplätze (Typ 25) als Quelle für Regel 2. Ein unbekannter `stat_type` oder ein
  Zauber-Auslöser außer 0/1/2 bricht mit Exit-Code 2 ab, statt einen Schlüssel zu raten.

## Lizenz

- Der **Code** in diesem Ordner (Python, Shell: `*.py`, `gen/*.py`, `overrides/extract.py`, `build_db.sh`,
  `watch_lootdata.py`) ist Apache-2.0 wie der Rest von conUI; jede Datei sagt es in ihrem Kopf.
- Die **Overrides** (`overrides/*.json`) sind Daten und stehen unter **GPL-3.0-or-later**: `notes.json` ist
  wörtlich aus EldoUIs `Items.lua`/`Events.lua` übernommen, und alle sind Teil der „corresponding source“ der
  Daten ([`overrides/README.md`](overrides/README.md), Lizenztext `EldoUI_LootData/LICENSE`).
- Die **Testdaten** in `fixtures/snapshot/` sind Zeilen aus classic-db und stehen damit ebenfalls unter
  **GPL-3.0-or-later** ([`fixtures/README.md`](fixtures/README.md)); sie sind weder Code noch Overrides.
- `tools/forever/wago.py` (Apache-2.0) holt die Client-Tabellen `CreatureSpellData` und `FactionTemplate`; beide
  gehören zur „corresponding source“. Die Tabellen sind Blizzards Client-Daten (Classic Era 1.15.9.70576, über
  wago.tools), nicht classic-db; aus ihnen kommen die Begleiterfähigkeiten `LD.tameSpells` und die Einstufung je
  Seite in `LD.goldMobs`. Ins Repo kommen nur die abgeleiteten Werte, nicht die Tabellen.
- Die **erzeugten Dateien** (`EldoUI_LootData/`) sind von classic-db (GPL-3.0) abgeleitet und stehen unter
  GPL-3.0-or-later. Dieser Ordner ist ihre „corresponding source“ im Sinne der GPL: die Skripte und Eingaben, mit
  denen die Daten aus classic-db entstehen.
