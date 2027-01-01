# Bauplan Stufe 3: Loot-Daten selbst erzeugen

Stand: 2026-12-05. **Stufe 3 ist abgeschlossen.** Umgesetzt sind P0 (Gerüst, siehe [`README.md`](README.md) und
Abschnitt „Befunde aus P0“), P1 (Items), P2 (Dropchancen und Creatures), P3 (Quests und Journey), P4 (World, Vendors
und Recipes), P5 (Sources), P6 (Spawns und Services), P7 (Instances, Attunements, Events), P8 (Routes), P9 (Locales;
Abschnitt 2) und P10 (Abschluss: Workflow, Wächter, Lizenzhinweise, `.toc`). Danach **Paket E (`format = 2`)**:
Felder und Tabellen, die niemand las, und `Locale/zhCN.lua` sind weg (Frage 4, Tabelle in Abschnitt 8); seitdem ist die
Referenz unser eigener Stand, nicht mehr EldoUIs (16 Dateien). Danach **Paket F**: Wechsel auf classic-db `be949c5`
(2026-12-04), Version „con-2“ (Ergebnis bei „Offene Punkte für das Update-Paket“ in Abschnitt 1, Anleitung „So geht
das nächste Update“ am Ende von Abschnitt 6). Die offenen Folgepakete stehen am Ende von Abschnitt 6. Der Plan beschreibt, wie
`EldoUI_LootData/` künftig aus cmangos/classic-db entsteht (bei der Planung 15 Dateien plus `Locale/deDE.lua` und
`Locale/zhCN.lua`, zusammen rund 4,6 MB; seit Paket E 14 plus `Locale/deDE.lua`, 3,8 MB), ohne EldoUIs unveröffentlichten Generator `tools/lootdata/gen_lootdata.py` 1.8.0.

Alle Zahlen unten stammen aus Probe-Läufen gegen classic-db @ `ec4f596` (dem Stand, den die Dateien nennen). Die
Probe-Skripte lagen nur im Scratch-Ordner der Planungssitzung. Die wichtigsten Abfragen stehen in Kurzform bei den
Dateien, damit die Untersitzungen sie nachbauen können.

## Kurzfassung

- **EldoUI hat die voll aufgebaute Datenbank gelesen, nicht nur den Dump.** Das Ergebnis passt zu Full-Dump +
  `Updates/*.sql` + `Updates/Instances/*.sql` und nicht zum Dump allein. Belege: 230 Loot-Zeilen, die erst die
  Updates anlegen, stehen in `LD.loot`. Mit den Instanz-Skripten stimmen 21 Spawn-Zählungen mehr als ohne sie.
  Dazu kommen die Locales in der Reihenfolge Deutsch/Chinesisch, danach `locales/OtherLocales_cmangos_fixes.sql`.
- **Die Updates sind echtes SQL.** Ein eigener Python-Interpreter dafür wäre zu riskant (32 443 UPDATE, 2 552
  DELETE, 394 Variablen, 67 ALTER, JOINs). Vorschlag: MariaDB baut die Datenbank, ein Export-Schritt schreibt die
  nötigen Tabellen in eine Momentaufnahme, und die Generatoren arbeiten in reinem Python auf dieser Momentaufnahme.
  Der Aufbau dauert im Container rund eine Minute.
- **Der größte Teil ist ableitbar, viele Felder stimmen schon in der Probe byte-genau.** Unsicher waren nur drei
  Regeln: die Dropchancen (nach P2: 100 % nachgebaut), die Zusammenfassung zu Camps (Spawns, Services; nach P6: 100 %
  nachgebaut) und die Routen (nach P8: 100 % nachgebaut, auch `routeShipped`). Rund ein Dutzend Listen ist von Hand
  gepflegt. Sie gehören als Eingabedateien unter `tools/lootdata/overrides/`, genau dort, wo EldoUIs Dateiköpfe sie
  schon verorten.
- **11 Arbeitspakete**, nacheinander, je eine Sitzung (siehe Abschnitt 6).

## Entscheidungen

Vom Nutzer am 2026-12-04 zu den Fragen in Abschnitt 8 entschieden; sie gelten für alle Pakete.

1. Generator-Code unter `tools/lootdata/`: **Apache-2.0** wie der Rest des Repos. Die erzeugten Daten bleiben
   GPL-3.0-or-later; `tools/lootdata/` ist ihre „corresponding source“. Die Overrides (`overrides/*.json`) sind
   Daten und **GPL-3.0-or-later** (nach der Prüfung von PR A; Abschnitt 5).
2. **MariaDB** als Werkzeug zum Aufbau der Datenbank: ja (lokal per apt, in CI als Service). *P10:* Im Workflow
   ebenfalls per apt (`mariadb-server-core`), mit dem eigenen Server von `build_db.sh` statt eines
   Service-Containers; Begründung in Abschnitt 4.
3. Erst **byte-genau gegen `ec4f596`**; der Wechsel auf den neuesten classic-db-Commit kommt danach als eigenes Paket.
4. Tabellen und Felder, die das Addon nicht liest, werden **vorerst weiter erzeugt** (byte-genau bleibt der Maßstab).
   *Erledigt mit Paket E:* aufgeräumt in `format = 2` (Frage 4).
5. Handgepflegte Teile als **JSON unter `tools/lootdata/overrides/`**.
6. `LD.version` „1.8.0“ und `attuneVersion` „1.8.0-ec4f596“ **bleiben**, solange sich der Inhalt nicht ändert
   (`attuneVersion` steuert den Gildenabgleich mit EldoUI-Spielern). *Paket E:* Der Inhalt hat sich geändert, also
   eigenes Schema: `LD.version` „con-1“, `attuneVersion` „con-1-ec4f596“, `.toc` `Version: con-1`. Der Nutzer spielt
   allein; der Gildenabgleich mit EldoUI-Spielern ist ihm unwichtig. *Paket F:* classic-db `be949c5`, also
   „con-2“ und „con-2-be949c5“.
7. **Chinesische Quests:** später, als Folgepaket. *Entfällt (Nutzer, Paket E):* Außer Deutsch und Englisch wird keine
   Sprache gebraucht; `Locale/zhCN.lua` ist weg.
8. Sind Camp-Clustering oder Routen nicht byte-genau nachzubauen: nicht still entscheiden, sondern **benannte
   Ausnahmen und Rückfrage** an die Elternsitzung.
9. `.toc` (erst in P10): `Author: conUI`, Eldodeldo wandert in `X-Credits`.
10. PRs an Meilensteinen (macht die Elternsitzung): PR A = P0 + P1 + P2 (+ BAUPLAN.md), PR B = P3 + P4 + P5 + P9,
    PR C = P6 + P7 + P8, PR D = P10.

## 1. Quelle: classic-db

### Aufbau

| Teil | Größe | Inhalt |
|---|---|---|
| `Full_DB/ClassicDB_1_12_1_z2815.sql.gz` | 13 MB gz, 73 MB entpackt | mysqldump: 189 `CREATE TABLE`, rund 880 000 Zeilen. Wichtige Tabellen: `item_template` (17 718), `creature_template` (10 384), `creature` (66 310), `creature_loot_template` (169 994), `reference_loot_template` (33 366), `quest_template` (4 245), `gameobject` (47 827), `spell_template` (22 374), `npc_vendor` (11 890), `npc_trainer` (27 309), `game_event` (67), `areatrigger_teleport` (103) |
| `Updates/[0-9]*.sql` | 357 Dateien, ~8 MB | Änderungen seit dem Dump, in Dateinamen-Reihenfolge |
| `Updates/Instances/[0-9]*.sql` | 30 Dateien, ~3 MB | Dungeons und Raids, laufen nach den Updates (`@CGUID+n`-Variablen) |
| `locales/German/*.sql`, `locales/Chinese/*.sql` | 15 bzw. 17 MB | `locales_item`, `locales_creature`, `locales_gameobject`, `locales_quest`, `locales_page_text` |
| `locales/OtherLocales_cmangos_fixes.sql`, `BroadcastTextLocales.sql` | | Korrekturen, die nach den Sprachdateien laufen |
| `ACID/`, `utilities/`, `dev/` | | KI-Skripte und Extras. Für die Loot-Daten nicht nötig (in P0 geprüft, siehe „Befunde aus P0“) |

`InstallFullDB.sh` baut in dieser Reihenfolge: Dump, Updates, Instanzen, danach Core-Updates aus mangos-classic,
ACID und Locales. Die Core-Updates (`sql/updates/mangos` im Core-Repo) haben wir nicht angewandt. Die Probe stimmt
trotzdem, sie scheinen also nichts zu ändern, was die Loot-Daten lesen.

### Lesen: gemessen

| Weg | Ergebnis |
|---|---|
| Reiner Python-Parser für den Dump (Regex-Tokenizer, Probe) | 14 s, 460 MB RAM. Liest alle 189 Tabellen korrekt, **wendet aber keine Updates an**. Damit stimmen Loot, Spawns und Quest-Ketten nicht. |
| MariaDB 10.11 (`apt-get install mariadb-server`) | Dump 6 s, alle 389 Update- und Instanz-Skripte ohne einen Fehler in unter einer Minute. Das ist die Wahrheit, gegen die wir prüfen. |
| Locales in MariaDB | Nur mit `--default-character-set=utf8mb4`, sonst entsteht Mojibake. `Chinese/locales_quest.sql` scheitert komplett (`Unknown column 'CompletedText_loc4'`). Daher sind die zhCN-Quests in EldoUIs Daten leer. Das README behauptet, die Quelle habe keine chinesischen Quests; das stimmt nicht. Die Daten sind da, nur nicht ladbar. |

**Vorschlag:** zwei Schritte.

1. `tools/lootdata/build_db.sh <classic-db-checkout> <momentaufnahme>` baut mit MariaDB (lokal per apt oder Docker
   `mariadb:10.11`, in CI als Service-Container). Danach exportiert es die rund 35 benötigten Tabellen als
   gzip-TSV in einen Cache-Ordner, die *Momentaufnahme*, zusammen mit `meta.json` (Commit, Tabellenliste,
   Zeilenzahlen).
2. `tools/lootdata/generate.py --db <momentaufnahme>` ist reines Python, ohne Datenbankserver und ohne Netz.

Die Momentaufnahme gehört nicht ins Repo. Tests laufen auf kleinen Fixture-TSVs.

Alternative, falls MariaDB nicht gewollt ist: SQLite mit einem Übersetzer für MySQL-Dialekt. Das ist machbar,
aber jede neue Update-Datei kann ihn brechen. Ich rate davon ab.

**Warum gegen eine Momentaufnahme statt direkt gegen MariaDB:**

- Die Generatoren und `test_generate.py` laufen ohne Server; `check_all.sh` bleibt wie heute ohne Datenbank.
- Ein `--check` braucht den Server nur einmal je classic-db-Commit.
- Die Fixtures sind dasselbe TSV-Format im Kleinen.

MariaDB ist nur in `build_db.sh` nötig.

### Aufsetzen Schritt für Schritt (Vorschlag `tools/lootdata/build_db.sh`)

So lief es in der Planungssitzung (Ubuntu 24.04, 4 Kerne, 15 GB RAM). Ein GitHub-Workflow kann es 1:1 übernehmen:
`ubuntu-latest` und `apt-get install mariadb-server`, oder ein Service-Container `mariadb:10.11` mit `mariadb`-Client.

| Schritt | Befehl (vereinfacht) | Dauer | Anmerkung |
|---|---|---|---|
| 1. Pakete | `apt-get update && apt-get install -y --no-install-recommends mariadb-server` | ~1–2 min | MariaDB 10.11.14. In der Planungssitzung war `apt-get update` nötig, sonst fehlt das Paket |
| 2. Server starten | `mysqld_safe --user=root --datadir=/var/lib/mysql &`, dann warten, bis `mariadb -uroot -e 'select 1'` antwortet | Sekunden | Ohne systemd im Container; `policy-rc.d` verhindert den automatischen Start. Im Workflow übernimmt das der Service-Container |
| 3. classic-db holen | `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/cmangos/classic-db`, dann `git fetch --depth 1 origin <commit> && git checkout <commit>` | ~1 min | 97 MB. `<commit>` = `LD.commit` aus `Core.lua` |
| 4. Datenbank | `create database cdb` | | |
| 5. Dump | `zcat Full_DB/ClassicDB_1_12_1_z2815.sql.gz \| mariadb -uroot cdb` | 6 s | |
| 6. Updates | `for f in Updates/[0-9]*.sql; do mariadb -uroot cdb < "$f" \|\| exit 1; done` | zusammen mit 7 unter 1 min | Glob-Reihenfolge wie `InstallFullDB.sh` (sortiert nach Dateiname, `0000_…` zuerst, `9999_…` zuletzt). Bei ec4f596: 0 Fehler |
| 7. Instanzen | `for f in Updates/Instances/[0-9]*.sql; do mariadb -uroot cdb < "$f" \|\| exit 1; done` | | 0 Fehler |
| 8. Deutsch | `create database loc_de`; je Tabelle `create table loc_de.<t> like cdb.<t>` für `locales_item`, `locales_creature`, `locales_gameobject`, `locales_quest`; dann `for f in locales/German/*.sql; do mariadb -uroot --default-character-set=utf8mb4 --force loc_de < "$f"; done` | ~20 s | **`utf8mb4` ist Pflicht**, sonst Mojibake. `--force`, weil `locales_page_text_german.sql` doppelte Schlüssel hat (Tabelle wird nicht gebraucht) |
| 9. Korrekturen | `mariadb -uroot --default-character-set=utf8mb4 loc_de < locales/OtherLocales_cmangos_fixes.sql` | Sekunden | Ändert fast nur `_loc3` (Deutsch). Erklärt die 4 Quest-Titel. `build_db.sh` wendet die Datei an; ob die Titel damit stimmen, zeigt P9 |
| 10. Chinesisch (seit Paket E entfallen) | wie Schritt 8 mit `loc_zh` und `locales/Chinese/*.sql` | ~20 s | Getrennte Datenbank, weil Deutsch und Chinesisch dieselben Primärschlüssel einfügen. `locales_quest.sql` scheitert (Spalte fehlt), wie bei EldoUI |
| 11. Export | `export.py` liest per `mariadb -B -N` oder `pymysql` die rund 35 Tabellen nach `<snap>/<db>.<tabelle>.tsv.gz` und schreibt `meta.json` | geschätzt < 1 min | Escapes von `mariadb -B` (`\t`, `\n`, `\\`, `NULL`) im Leser umkehren. Floats als Text übernehmen, wie die DB sie liefert (`FLOAT`-Spalten, z. B. Loot-Chancen 7.5472) |

Ressourcen in der Planungssitzung:

- `mariadbd` belegte rund 280 MB RAM.
- Auf der Platte: 372 MB für `cdb`, 13 MB für die Locales, 97 MB für den Checkout.
- Der Python-Leser der Momentaufnahme dürfte, nach dem Dump-Test, unter 1 GB RAM bleiben.

Nicht angewandt, weil für die Loot-Daten ohne Wirkung (in P0 geprüft, siehe unten): `ACID/acid_classic.sql`,
`utilities/cmangos_custom.sql`, `locales/BroadcastTextLocales.sql`, `sql/scriptdev2/*.sql` und die Core-Updates aus
mangos-classic.

### Befunde aus P0

- **`build_db.sh`** (statt `load_db.sh`) startet einen eigenen MariaDB-Server in einem temporären Ordner, oder nimmt
  über `LOOTDATA_MYSQL` einen laufenden. Aufbau und Export dauern im Container rund **40 Sekunden** (ohne apt und
  Klonen). Zwei Läufe gaben byte-gleiche Momentaufnahmen (88 Tabellen, 769 194 Zeilen, 13 MB).
- **Dateireihenfolge:** `LC_ALL=C` sortiert drei Paare mit gleicher Nummer anders als eine deutsche oder englische
  Locale (`4583_TDB-…`/`4583_c17249_…`, `4671_…`, `4672_…`; Großbuchstaben vor Kleinbuchstaben). Beide
  Reihenfolgen geben dieselbe Momentaufnahme; `build_db.sh` nimmt `LC_ALL=C`.
- **Locales** (Stand P0; seit Paket E nur noch `lootdata_de`, der chinesische Ladefehler entfällt): `build_db.sh` legt in `lootdata_de` und `lootdata_zh` alle sechs Locale-Tabellen an, die die Dateien
  füllen (auch `locales_page_text` und `locales_trainer_greeting`). Bekannte Fehler, die es nennt und durchlässt:
  `Chinese/locales_quest.sql` (6 110 Fehler, Spalte fehlt) und `German/locales_page_text_german.sql`
  (2 Fehler, doppelte Schlüssel). Jeder andere Fehler bricht ab. `OtherLocales_cmangos_fixes.sql` ändert nur
  `UPDATE`s auf `_loc2/3/5/6` und läuft nur in `lootdata_de`; für `_loc4` (Chinesisch) steht nichts darin.
- **ACID** (`ACID/acid_classic.sql`): schreibt `creature_ai_scripts`, `creature_ai_summons`, `db_version` und in
  `creature_template` nur `AIName` und `ScriptName`. Nichts davon lesen die Loot-Daten.
- **`utilities/cmangos_custom.sql`:** `gameobject_template` (nur `data*`-Felder und `faction`, dazu 175622 neu
  angelegt), `item_template` 5514 (Klasse) und `creature_template` 3651, 16979, 11446 (Anzeige-IDs 2–4). Keines
  dieser Items, Mobs oder Objekte steht in den Loot-Daten; `data*` liest keine Regel des Plans.
- **Core-Updates aus mangos-classic:** Nach den Updates verlangt `db_version` `required_z2836_01_mangos_cls_rework`.
  Danach kommen nur `z2837` (`mangos_string`, `db_version`) und `z2839` (neue Spalte
  `creature_template.ImmunityFlags`, Vorgabe 0); Stand mangos-classic `38cd36b` (2026-12-04). `sql/scriptdev2/`
  setzt nur `ScriptName`. Ohne Wirkung auf die Loot-Daten.
- **Was später doch wirken könnte:** Ein neuer classic-db-Stand kann Core-Updates verlangen, die Spalten
  umbenennen, die wir lesen. `export.py` exportiert dann trotzdem; der Generator bricht mit Exit-Code 2 ab
  (`KeyError`). Beim Wechsel auf einen neuen Commit also `db_version` ansehen.
- *Paket F (`be949c5`):* classic-db bringt `z2837` und `z2839` jetzt selbst mit (`Updates/4891_z2837_…`,
  `4892_z2839_…`); `db_version` verlangt danach `required_z2839_01_mangos_creature_immunity_flags`. mangos-classic
  `255ab4b` (2026-12-05) hat nichts Neueres in `sql/updates/mangos`; es fehlt also kein Core-Update. `z2839` legt
  `creature_template.ImmunityFlags` an (Vorgabe 0): die Momentaufnahme hat eine Spalte mehr, gelesen wird sie nicht.

### Abstand zum neuesten classic-db-Commit

`ec4f596` (2026-09-22) bis `04bc476` (2026-11-27): 89 Dateien, +83 966/−1 401 Zeilen. Darin:

- 57 neue oder umbenannte Update-Dateien: Spawn-Einträge für Ashenvale, Azshara, Darkshore, Teldrassil, Durotar
  und Winterspring, 3 483 Zeilen Pfade, `wrong_level_drops`, Questkorrekturen, längere Feiertage.
- Alle 31 Instanz-Dateien geändert, Zul'Gurub allein mit 1 637 Zeilen.
- Russische Locales (für uns ohne Belang).

Ein Update lohnt sich: Spawns, Dropchancen, Events und Routen ändern sich spürbar. Aber erst, wenn der Stand
`ec4f596` byte-genau nachgebaut ist. Sonst lässt sich ein Fehler im Generator nicht von einer Änderung der Quelle
unterscheiden.

*Paket F, gemessen:* bis `be949c5` (2026-12-04) sind es 115 Commits: 53 neue und 2 umbenannte Update-Dateien, 3
geänderte ältere, 24 geänderte Instanz-Dateien, 5 neue russische Locale-Dateien; `Full_DB/` und `locales/German/`
gleich. In den
Loot-Daten kommt davon weniger an als gedacht: 7 von 16 Dateien ändern sich inhaltlich (`Spawns.lua` 148 Kreaturen,
sonst wenige Zeilen), Events und Routen gar nicht (die längeren Feiertage ändern nur `end_time`, die Instanz-Dateien
vor allem Pfade, Spawngruppen und Skripte). Jede Änderung wurde in der Paket-Sitzung einer Update-Datei zugeordnet
(Skripte im Scratch-Ordner, nicht im Repo); die Commit-Nachrichten von Paket F fassen das nach Dateien zusammen.

**Offene Punkte für das Update-Paket** (neuer classic-db-Commit; **erledigt mit Paket F**, Ergebnis je Punkt):

- **Farmquellen ohne Spawn** (Prüfung von PR A, L3): Im neuesten classic-db würden Ingenieurs-Kreaturen zu
  Farmquellen in `LD.mobs`: Target Dummy 2673, Masterwork Target Dummy 12426, Compact Harvest Reaper 2676. EldoUIs
  Regel verlangt dafür keinen Spawn (Advanced Target Dummy 2674 steht schon bei `ec4f596` in `LD.mobs`).
  Vorschlag: keine neue allgemeine Regel, sondern eine **benannte Ausnahme in den Overrides** (z. B.
  `creatures.json` `notFarmed {npc: why}`), damit `ec4f596` byte-genau bleibt; im Spiel ansehen, bevor entschieden
  wird.
  *Ergebnis:* bestätigt; die Geräte bekamen mit `4876_TDB-0017_dummy_loot_CREATOR_LOOT.sql` Loot und verdrängten
  Murphy West (1483, Leinenstoff) und Mechano-Frostwalker (6227, Kupfermodulator) aus den besten 6. Entschieden für
  eine **enge allgemeine Regel** statt einer Ausnahme (byte-gleich mit EldoUI bindet seit Paket E nicht mehr, und
  `creatures.json` gibt es nicht mehr): Kreaturen ohne Spawn, die ein Ingenieurs-Gerät (Item-Klasse 7/3) beschwört,
  sind keine Farmquelle. Sie entfernt bei `ec4f596` nur 2674, bei `be949c5` 2673, 2674, 2676, 12426 und holt 1483 und 6227
  zurück; die Alternativen „nur mit Spawn“ (131 echte Farmquellen weg) und „von keinem Item beschworen“ (Dig Rat weg)
  sind verworfen. Einzelheiten im README, „Creatures.lua“ und „Bekannte Eigenheiten“.
- Die Regeln mit nur einem Beleg (README, „Bekannte Eigenheiten“) mit den neuen Daten prüfen. *Ergebnis:* keine
  widerlegt, keine mit zweitem Beleg; die Spielräume der Schwellen sind gleich (README).
- `overrides/version.json` und `snapshotCount` in `overrides/creatures.json` melden sich beim ersten Lauf mit dem
  neuen Commit (`WARNING`); beides bewusst nachziehen. *Ergebnis:* nur `version.json` meldete sich (`creatures.json`
  ist seit Paket E weg); nachgezogen auf „con-2“. Sonst keine Warnung; die Hand-Daten (578 Verweise auf NPCs,
  Quests, Items, Objekte in `overrides/*.json`) zeigen alle auf Vorhandenes, geändert haben sich bei 7 davon nur
  Felder, die kein Generator liest.
- *Ladereihenfolge:* `4834_beast_lore_cls.sql` und `4835_charm_cls.sql` heißen jetzt `9997_4834_…` und
  `9998_4835_…` und laufen nach `4894_…`, vor `9999_…`; `build_db.sh` (`LC_ALL=C ls`) lädt sie so wie
  `InstallFullDB.sh`. Keine Änderung nötig, kein neuer Ladefehler (nur der bekannte in den deutschen Seitentexten).

## 2. Je Ausgabedatei

**Legende zur Einschätzung:**

- ✅ byte-genau machbar
- 🟨 mit kleinen benannten Ausnahmen oder offener Detailregel
- 🟥 nicht ableitbar, wird Eingabedatei

„Liest das Addon“ beruht auf einer Durchsicht aller Leser (`Modules/LootGuide/Data.lua` als Hauptlader, dazu
Quests, Places, Catalogue, Tooltip, World, DungeonRoutes, Attunements, MapNotes, Training, TrainingPets,
Gathering, ProfessionPlanner über die LG-API). Die Lua-Tabellen schreibt EldoUI mit alphabetisch sortierten
Schlüsseln (`access={items=…,level=…}`).

Erste Zeile jeder Datei: `-- Generated by tools/lootdata/gen_lootdata.py from cmangos/classic-db @ <commit>.
Licensed GPL-3.0-or-later. …`. Wie in Stufe 2 darf nur diese Zeile abweichen; sie nennt dann unseren Generator.

### Core.lua ✅ (Aufwand klein)

- **Inhalt:** `version`, `format` (=1), `commit`, `build` (das Commit-Datum), `source`, `license`, `counts`.
  *Format 2:* `format` = 2, ohne `license`, `counts` ohne `services` und `worldDrops`.
- **Liest das Addon:** `format` (Pflicht, nur 1 wird angenommen), `version`, `build`, `commit`, `source` und
  `counts` außer `services` und `worldDrops`. `license` liest niemand.
- **Ableitung:** Die Zählungen sind Längen der anderen Tabellen (`items`=11 396, `mobs`=4 864, `quests`=2 957,
  `journey`=1 177, `crafts`=1 257, `vendors`=312, `services`=640, `events`=32, `instances`=33,
  `worldDrops`=2 923). Alle stimmen mit den Tabellen überein.

### Items.lua ✅ (umgesetzt in P1)

- **Format:** `items` mit 20 Feldern (`name|quality|class|subclass|slot|itemLevel|reqLevel|classMask|raceMask|bind|skill:rank|stats|weapon|set|spells|flags|startsQuest|faction:rank|honorRank|teaches`)
  sowie `itemNotes`.
- **Liest das Addon:** Feld 1–14 und 16–20. **Feld 15 (spells) liest niemand.** *Format 2:* Feld 15 ist weg,
  16–20 sind jetzt 15–19.
  `tools/forever/gen/item_overlay.py` liest Name, Qualität, Slot, Itemlevel, Mindeststufe, Bindung, Stat-Schlüssel,
  Waffentempo und Set (nach P1 geprüft: `--check --only item_overlay` 0 Abweichungen).
- **Stand nach P1:** `gen/items.py` erzeugt die Datei byte-genau (bis auf die erste Zeile), ohne Ausnahmeliste. Die
  Regeln stehen im [README](README.md#itemslua) und im Kopf von `gen/items.py`; in Kurzform:
  - **Auswahl:** Ausrüstung (Slot außer keinem, Hemd, Tasche, Wappenrock, Munition) ab grün; weiße Ausrüstung, die
    eine Kreatur oder Truhe fallen lässt (Referenzen eingeschlossen); Rezepte, die ein Handwerk lehren; anderes ab
    blau, das eine Kreatur fallen lässt; Namen wie `Deprecated …`, `Test …`, `ZZ…`, `Monster - …` nicht über diese
    Regeln. Dazu alles, was `LD.sources`, `LD.quests` (`reqItems`, `providedItem`, `i<item>`-Starter) und
    `LD.attunes` (Ziel-Items) nennen. Ohne diesen letzten Teil fehlen 2 110 Items, ohne `LD.sources` allein 375.
  - **Stats:** eigene Werte, Rüstung, Widerstände, Block plus 18 Anlege-Auren (Tabelle im README), Schlüssel
    alphabetisch. Nicht abgebildete Anlege-Zauber stehen als `e<id>` in Feld 15.
  - **Flags:** `U` maxcount 1, `M` Aura 78, `P` Effekt 97, `B<n>` `ContainerSlots`. **teaches:** Effekt 36 eines
    Benutzen-Zaubers, wenn der gelehrte Zauber Effekt 24 oder 53 hat.
  - Waffenschaden gerundet „half to even“ (3 Fälle mit .5), alle weiteren Schadensbereiche mit Schule (1 Item hat drei).
- **Abhängigkeit:** `items` liest `Sources.lua`, `Quests.lua` und `Attunements.lua` (aus dem Lauf oder dem
  Datenordner). P3 (quests), P5 (sources) und P7 (attunements; alle erledigt) stehen in `GENERATORS` vor
  `items` und lesen `Items.lua` nicht (sonst Kreis); `quests` rechnet, was es aus `LD.items` braucht, aus der
  Momentaufnahme nach. Danach immer `tools/forever/generate.py --only item_overlay`.
- **Offen (ohne Wirkung bei `ec4f596`):** Regel „anderes ab blau“ zählt nur Kreaturen; das belegt ein einziges Item
  (Heated Ancient Blade, nur aus einer Truhe). Nicht belegt: Waffenfertigkeiten 136/176/228/229/473, Aura 85 mit
  anderer Energie als Mana, Angelplätze als Quelle. Unbekannter `stat_type` oder Auslöser → Exit-Code 2.
- **Nicht aus classic-db:** `itemNotes` (5 Notizen) → `overrides/notes.json` (mit `roleNotes` für Events.lua);
  eine Notiz zu einem fehlenden Item ist eine `WARNING`.

### Creatures.lua ✅ (umgesetzt in P2)

- **Format:** `mobs` (9 Felder), `tameSpells`, `loot` (`item:chance,…`, `-` = nur mit Quest), `objects`
  (`name|type`), `objectLoot`.
- **Liest das Addon:** Bei `mobs` Feld 1–6 und 9. **spawnCount (7) und creatureType (8) werden zwar
  entschlüsselt, aber nie benutzt.** `objects` nur den Namen. **`objectLoot` liest niemand.** *Format 2:* `mobs` mit
  7 Feldern (tameFamily ist Feld 7), `objects` nur der Name, kein `objectLoot` (`creatures.object_loot()` rechnet es
  für `Sources.lua` weiter aus); die Ausnahme Balnazzar in `overrides/creatures.json` ist mit spawnCount weg.
- **Stand nach P2:** `gen/creatures.py` erzeugt die Datei byte-genau (bis auf die erste Zeile), mit **einer**
  benannten Ausnahme: spawnCount von Balnazzar (10813) in `overrides/creatures.json`. Regeln im
  [README](README.md#creatureslua-gencreaturespy); in Kurzform:
  - **Dropchancen** (`gen/loot.py`): 9 197 von 9 197 in `loot`, 11 342 von 11 342 in `objectLoot`. In P2 dazu:
    Zeilen einer Tabelle, die auf dieselbe Referenztabelle zeigen, würfeln je für sich (Scarab Coffer 25.8).
    Die Abweichungen der Planung waren: `maxcount` heißt „mindestens einmal in n Würfen“ (Azuregos 19 statt 20),
    direkter Weg und bester Referenzweg kombinieren unabhängig (22890 8.6, Valthalak 44.7), zwei verschiedene
    Referenztabellen nehmen das Maximum (AQ20-Formeln 34023/34024), Weltdrop-Referenzen 60000–60999 fallen auch aus
    Gruppen (5807, Kirtonos 10506), Brüche statt Float-Rundung (0.75 → 0.8).
  - **Auswahl der Items in `loot`** (`LootRule`): bei den 2 066 Kreaturen jeder Eintrag getroffen, kein Item zu viel.
    Wie knapp die Schwellen trennen (2 % klar; 1 % für Qualität 1 und „3 Kreaturen in der offenen Welt“ nur schwach
    belegt), steht im README unter „Bekannte Eigenheiten“.
  - **`mobs`** (4 864 von 4 864, keine zu viel) = Questgeber/-ender von `quests` und `journey`, `reqTargets` von
    `quests`, Bosse und Trash von `instances`, `rares`, `worldMobs`, `vendors`, `trainerSets`, zähmbare Tiere mit
    Spawn und ohne NPC-Flags, und **Farmquellen**: je Item aus `reqItems` und `i`-Startern von `quests` die 6
    Kreaturen mit der besten Chance, unter 2 % nur bei Items mit weniger als 30 Droppern (die Daten erlauben 25–45).
    Die 84 Reste der Vorsitzung waren genau diese Farmquellen; die 85 „fehlenden Questziele“ sind Ziele von
    Journey-Quests, die nicht zählen.
  - **instanceKey:** Instanz, deren Bosse/Trash die Kreatur nennen; sonst die Instanz der Spawn-Karte, auf geteilten
    Karten (SM, DM, Strat, LBRS/UBRS) die mit dem nächsten Boss-Spawn zur Mitte der Spawns (46 von 46).
  - **tameFamily** = `Family`, wenn `CreatureTypeFlags` Bit 1. **`tameSpells`** = Zauber der `PetSpellDataId` aus der
    **Client-Tabelle `CreatureSpellData`** (nicht in classic-db): `export.py` holt sie von wago.tools
    (`wow_classic_era` 1.15.9.70576) als `client.CreatureSpellData` in die Momentaufnahme (304 von 304).
    `build_db.sh` braucht dafür Netz zu wago.tools (oder `LOOTDATA_CLIENT_CSV=<ordner>`, an `export.py
    --client-csv` durchgereicht); es holt die Client-Tabelle zuerst und prüft Kopfzeile, Zahlen und sha256
    (`export.CLIENT_SHA256`), bevor die Datenbank gebaut wird. Im Workflow (P10) beachtet: Kopfkommentar und
    README nennen den Netzbedarf, die Meldung nennt den Ausweg `LOOTDATA_CLIENT_CSV`.
  - **`objects`** (651 von 651) = Questgeber/-ender (`o…`) von `quests`/`journey`, `reqTargets` und je `reqItems`-Item
    die 6 Truhen mit Spawn mit der besten Chance (ohne Untergrenze, ohne `i`-Starter). **`objectLoot`** = `LootRule`
    mit drei Unterschieden (keine weiße Ausrüstung, Weltdrop-Ausnahme nur bei reinen Referenzwegen, keine zweite
    Bedingung unter 2 %).
- **Abhängigkeit (für P3, P4, P7):** `creatures` liest `Quests.lua` (starts/ends/reqItems/reqTargets/i-Starter,
  `providedItem`), `Journey.lua` (starts/ends), `Attunements.lua` (Zielitems), `Instances.lua` (`instances` mit
  `map`, Bossen, `also`, `trash`; `instanceOrder`), `World.lua` (`worldDrops`, `rares`, `worldMobs`), `Vendors.lua`
  (`vendors`) und `Recipes.lua` (`trainerSets`). Reihenfolge in `GENERATORS` heute (nach P8):
  `attunements`, `instances`, `quests`, `vendors`, `recipes`, `world`, `creatures`, `events`, `spawns`, `services`,
  `sources`, `items`, `routes`, `locale`, `core`; `vendors` liest `Quests.lua`/`Attunements.lua`,
  `recipes` nichts, `world` `Quests.lua`/`Attunements.lua`/`Instances.lua` (über `LootRule`).
  Kommen deren Generatoren dazu, stehen sie **vor** `creatures` und dürfen `Creatures.lua` nicht lesen. Für **P4**
  heißt das: `worldDrops`, `rares` und `worldMobs` aus der Momentaufnahme und `gen/loot.py` ableiten (nicht aus
  `LD.mobs`/`LD.loot`), `vendors` und `trainerSets` aus `npc_vendor`/`npc_trainer`. **P7** (erledigt): `instances`
  rechnet Boss-Loot und Trash mit `LootRule(named=…, bosses=…)` ohne `Creatures.lua`; `events` liest `LD.loot` und
  `LD.vendors` und steht deshalb nach `creatures` (niemand vor ihm liest `Events.lua`). **P5** (`sources`, erledigt) liest `LD.loot` und `LD.objectLoot` und steht nach
  `creatures`, vor `items`; kein Kreis.
- **Offen (ohne Wirkung bei `ec4f596`):** Spawns einer Kreatur auf zwei Instanzkarten (Exit-Code 2 statt raten);
  ob gestellte Items und Zielitems von `attunes` als Farm-Items zählen (ändert heute nichts, bleibt draußen).
- **Risiko:** erledigt; die Schwelle „weniger als 30 Dropper“ hat Spielraum 25–45 (README).

### Instances.lua ✅ (umgesetzt in P7, mit einer Hand-Liste der Quests)

- **Format:** `instances` (Lua-Tabellen), `instanceOrder`, `groups`.
- **Liest das Addon:** alles außer `area` und `phase` je Instanz. *Format 2:* beide nicht mehr in der Datei; `area`
  bleibt in `overrides/instances.json` (Zonenregel), `phase` ist weg.
- **Stand nach P7:** `gen/instances.py` erzeugt die Datei byte-genau (bis auf die erste Zeile). Regeln im
  [README](README.md#instanceslua-attunementslua-und-eventslua-geninstancespy-genattunementspy-geneventspy); in
  Kurzform:
  - **`access`** aus `areatrigger_teleport`: je Karte höchste Stufe, alle Items und Quests (33 von 33).
  - **Boss-`loot`:** beste Chance aus den `LD.loot`-Einträgen von `npc`/`also` und dem `LD.objectLoot`-Eintrag von
    `object` (272 Bosse). **`trash`:** je Item die beste exakte Chance unter den Nicht-Bossen der Instanz (483
    Einträge); auf geteilten Karten gehört eine Kreatur zum Flügel mit der kleinsten Summe der Abstände ihrer
    Spawns zum nächsten Boss-Spawn, die Höhe doppelt wie bei den Routen (`common.weighted`; 184 von 184, ohne
    Ausnahme; die frühere Ausnahme `trashWing` 10372 ist damit weg).
  - **`quests`:** sortiert nach `QuestLevel`, dann ID (die „Hand-Reihenfolge“ der Planung ist diese Regel);
    `ZoneOrSort` = Gebiet der Instanz bzw. der Gruppe ihrer Flügel (476 von 705), dazu eine **Hand-Liste von 229
    Quests** in `overrides/instances.json` (keine Regel gefunden; README, „Bekannte Eigenheiten“, und Rückfrage an die
    Elternsitzung).
- **Von Hand** (`overrides/instances.json`): Name, `map`, `kind`, Stufen, Größe, `status`, `aliases`, `parent`,
  `area`, `phase`, die Bosse in ihrer Reihenfolge mit `rare`/`also`/`object`, die Flügel (`groups`), `instanceOrder`,
  die 229 Quests.
- **Abhängigkeit:** liest nur `Attunements.lua` (für `quests.Selection`); rechnet, was es von `Quests.lua` und
  `World.lua` bräuchte (genannte Items, Weltdrops), aus der Momentaufnahme nach. Steht nach `attunements`, vor
  `quests`, `vendors`, `world`, `creatures`, `spawns` (die `Instances.lua` lesen). `creatures.LootRule` und
  `quests.Selection` bekamen dafür optionale Eingaben (`named`, `bosses`; `keys`).

### World.lua ✅ (umgesetzt in P4, mit 11 benannten Ausnahmen)

- **Format:** `worldDrops` (`min-max:chance`), `rares`, `rareFlags`, `worldMobs`.
- **Liest das Addon:** `worldDrops`, `rares`, `worldMobs`. **`rareFlags` liest niemand.** *Format 2:* weg.
- **Stand nach P4:** `gen/world.py` erzeugt die Datei byte-genau (bis auf die erste Zeile), mit **11 benannten
  Ausnahmen** in `overrides/world.json` (`notWorldDrop`, 0,38 % von 2 923; Weltboss-/Raid-Rezepte, die von
  12720/12728 nur eine eingepasste Schwelle der Dropperzahl trennt, README). Regeln im [README](README.md#worldlua-genworldpy); in Kurzform (die offenen Fragen beantwortet):
  - Chancen über `gen/loot.py` **mit** 60000–60999 (`Loot(…, world_refs=True, only=…)`); ein Kreatur-Item-Paar mit
    einem Event-Weg fällt ganz weg (bei `ec4f596` hat keins daneben einen normalen Weg).
  - **Welche Items** (Klasse 2/4/9 ab Qualität 2): Niedrig-Dropper = gespawnte Kreaturen unter 2 %. Weltdrop, wenn es
    einen gibt, eine gespawnte Kreatur mit dem Item in der offenen Welt steht (beliebige Chance) und ein Niedrig-Dropper
    es über eine Referenz bekommt oder es mindestens 8 Niedrig-Dropper gibt (Spielraum 8–46). Die Abgrenzung
    „60000–60999“ ist damit keine eigene Regel: alle ihre Items erfüllen das; dazu kommen Zone-Drops (mit Kreaturen
    auch draußen), die Beruf-Weltdrop-Tabellen 50xxx, Weltboss-Tabellen, AQ-Formeln und drei direkte Massendrops.
  - **Perzentil:** Min- und Max-Stufe jedes Niedrig-Droppers in einer Liste, `xs[round(p·(len−1))]`, p = 0,05/0,95; die
    Liste ist immer gerade lang, es gibt also keinen Halbfall. **Chance:** Median der Niedrig-Dropper (bei gerader
    Zahl geben unterer, oberer und Mittelwert dasselbe; die Wahl ist offen).
  - **`rares`:** Rang 2/3/4, Loot-Tabelle, alle Spawns auf Karte 0/1 (344 von 344). `rareFlags`: e/r/b + l.
  - **`worldMobs`:** nicht Rare, alle Spawns draußen, `LD.loot`-Eintrag (`creatures.LootRule` mit den eigenen
    Weltdrops) mit Waffe/Rüstung/Rezept ab Qualität 2 (267 von 267).
- **Abhängigkeit:** `world` liest über `creatures.LootRule` `Quests.lua`, `Attunements.lua`, `Instances.lua`; steht vor
  `creatures` und liest weder `Creatures.lua` noch `Items.lua`. `LootRule` bekam dafür das Argument `world_drops`.
  **Für P5:** `Sources.lua` (`w`) liest `LD.worldDrops`. **P7** (erledigt): `instances` liest `World.lua` nicht, sondern
  ruft `world.world_drops()` auf der Momentaufnahme auf (dasselbe Ergebnis, einmal je Momentaufnahme gerechnet und von
  `world` wiederverwendet), und nimmt die Bosse aus dem eigenen Override.
- **Laufzeit:** rund 20 s (exakte Brüche über alle Weltdrop-Tabellen), einmal je Momentaufnahme.

### Quests.lua ✅ (umgesetzt in P3)

- **Format:** `quests` (28 Felder), `questText`, `questByItem`, `tokens`, `questClosedBy`,
  `questEligibilityUnknown`, `questEligibilityVersion` (= 1, Pflicht).
- **Liest das Addon:** alles bis auf Feld 27 (`maxRep`). Feld 11 (`exclusiveGroup`) und 25 (`providedItem`) werden
  entschlüsselt, aber nicht benutzt. *Format 2:* alle drei weg (25 Felder); das gestellte Item lesen die Generatoren
  aus der Momentaufnahme (`inputs.quest_items(data, snap)`).
- **Stand nach P3:** `gen/quests.py` erzeugt `Quests.lua` und `Journey.lua` byte-genau (bis auf die erste Zeile), mit
  drei benannten Ausnahmen in `overrides/quests.json` (151 nach `journey`, 2299 nach `quests`, Item 2173 nicht in
  `questByItem`). Regeln im [README](README.md#questslua-und-journeylua-genquestspy) und im Kopf von
  `gen/quests.py`; in Kurzform:
  - **Auswahl:** `quests` = Saaten (gibt Ausrüstung; hat `instanceKey`; Event-Quests, seit P7 aus `gen/events.py`;
    `LD.classChains`; Ziel-Quests von `LD.attunes`) plus Ketten (rückwärts über `PrevQuestId` > 0 und „deren
    `NextQuestId` hierher zeigt“, vorwärts über `NextQuestInChain`; danach die Breadcrumbs dieser Menge dazu, ihre
    Kette nicht; zwei Schritte, also unabhängig von der Reihenfolge). Geber und
    `Method` zählen nicht. `journey` = alle anderen mit Geber und `Method` ≠ 1. Keine Liste: 111 ohne Geber oder
    Method 1 (die Frage aus der Planung ist damit beantwortet; es braucht keine Liste ausgeschlossener Quests).
  - **Felder:** wie `quest_template`; `instanceKey` aus den `quests` von `LD.instances`/`LD.groups`; `allOf`/`anyOf`
    nach Exklusivgruppe < 0 bzw. sonst (einzeln = `allOf`), `activeQuest` = −`PrevQuestId`; Geber sortiert nach Art
    (i, n, o) und Nummer; `reqTargets` in Slot-Reihenfolge. Ein `PrevQuestId`, `NextQuestInChain` oder
    `BreadcrumbForQuestId` auf eine Quest, die es nicht gibt, steht unverändert drin, mit `WARNING` (bei `ec4f596`
    keiner).
  - **`questClosedBy`** (alle 4 245 Quests): `NextQuestInChain`, Breadcrumb-Ziel, andere Quests der Exklusivgruppe > 0.
  - **`questEligibilityUnknown`** (alle Quests): Bedingung, Fertigkeit, Mindest-/Höchstruf, `MaxLevel` < 255.
  - **`tokens`:** verlangtes Item, selbst keine Ausrüstung, kein Handwerksgut, ab Qualität 2, wenn die Quest
    Ausrüstung ab Qualität 3 gibt; Klassenmaske aus `RequiredClasses`.
  - **`questByItem`:** Belohnungs-Items, die `LD.items` führt (die Regel von `items` aus der Momentaufnahme
    nachgerechnet, dazu Ausrüstung ab Qualität 1 und alles ab Qualität 3 aus den Quest-Belohnungen). Das nähert
    „`LD.items` führt es“ nur an (ein Item, das nur über `v`, `w`, `n`/`o` aus `Sources.lua` kommt, fehlte);
    `items` gibt für jede solche Belohnung eine `WARNING` (bei `ec4f596` keine).
- **Abhängigkeit:** `quests` liest `Attunements.lua` (`classChains`, `attunes`) und `Instances.lua` (`instances`/`groups`
  mit `quests`) über `data(path)` und steht in `GENERATORS` nach `attunements` und `instances` und vor `creatures` und
  `items` (die `Quests.lua`/`Journey.lua` lesen). Seit P7 liest es `Events.lua` nicht mehr: die Event-Quests kommen aus
  `events.event_quests()` (Momentaufnahme), denn `events` steht nach `creatures`. `instances` ruft
  `Selection(keys=…)` und `named_items()` auf, bevor `Quests.lua` entsteht. Die Instanz-Quests: Zonenregel 476 von
  705, dazu 229 von Hand (`overrides/instances.json`).
  **P5 (erledigt):** `Sources.lua` führt als `q`/`c` genau die Items von `LD.questByItem`; `quests` und `sources`
  teilen die Regel `items.with_source()`.
- **Offen:** nichts für `ec4f596`. Regeln mit nur einem Beleg und wie knapp die anderen trennen: README,
  „Bekannte Eigenheiten“.

### Journey.lua ✅ (umgesetzt in P3, zusammen mit Quests)

- **Format:** 18 Felder. Das Addon liest alle, Feld 18 roh.
- **Stand nach P3:** byte-genau (erzeugt von `gen/quests.py`). Flag `r` = `SpecialFlags` Bit 1; Flag `u` = kein
  Item gibt die Quest und kein gebender NPC oder Objekt hat einen Spawn (23 Quests). Die Auswahl „jede andere Quest,
  die man annehmen kann“ = Geber vorhanden und `Method` ≠ 1, ohne die Quests von `LD.quests`.

### Spawns.lua ✅ (umgesetzt in P6)

- **Format:** `spawns` und `objectSpawns`, `map|x,y,z,count;…`, bis zu 3 Camps, größtes zuerst.
- **Liest das Addon:** alles. Für Dungeons nur x und y.
- **Stand nach P6:** `gen/spawns.py` erzeugt die Datei byte-genau (bis auf die erste Zeile), mit **einer** benannten
  Ausnahme (`overrides/spawns.json`: Balnazzar 10813 bekommt den Spawn von Dathrohan 10812, wie bei spawnCount). Das
  Clustering (`gen/camps.py`, geteilt mit Services) trifft alle 4 613 Kreaturen und 649 Objekte. Regeln im
  [README](README.md#spawnslua-und-serviceslua-gencampspy-genspawnspy-genservicespy); in Kurzform:
  - **Welche IDs:** `LD.mobs` und `LD.objects` mit Spawn (dieselben Spawns wie spawnCount).
  - **Karte:** die mit den meisten Spawns; nur deren Spawns zählen (daher die 36 Kreaturen, deren Camps nicht
    spawnCount ergeben: Spawns auf zwei Karten). Gleichstand: die Karte der eigenen Instanz, sonst die kleinste
    (Rajaxx 15341 ist der einzige Beleg für die Instanz).
  - **Positionen** als kürzeste Dezimalzahl des 32-Bit-Floats (wie im Dump), sonst 4 Rundungen auf ,5 falsch.
  - **k-means** in der Ebene, k = min(3, n), Start beim kleinsten x, dann jeweils der weiteste Spawn; Lloyd bis
    stabil. Danach das erste Paar (in Startreihenfolge) mit Mittelpunkten unter **80 Yards** zusammenlegen, ohne
    neuen k-means-Lauf; Mittelwert „half to even“ gerundet; Sortierung nach Größe, dann x, dann y.
  - Die Fragen der Planung sind beantwortet: Forest Spider (30) 9/4/3 und Flesh Eater (3) 8+1 folgen aus k-means mit
    dieser Startwahl; Single-Linkage, Leader-Clustering und andere Startwahlen sind gemessen und verworfen (README).
- **Abhängigkeit:** liest `Creatures.lua` (`LD.mobs` mit `instanceKey`, `LD.objects`) und `Instances.lua` (`map`); steht
  nach `creatures`. `routes` (P8) liest `Spawns.lua` nicht (es clustert selbst). `instances` (P7) liest `Spawns.lua` nicht,
  es rechnet die Flügel aus den Spawns der Momentaufnahme.

### Sources.lua ✅ (umgesetzt in P5)

- **Format:** `n<npc>:<chance>,o<obj>:<chance>,+<mehr>,c<quest>,q<quest>,w,v,k<spell>,t<token>` (in den Daten steht
  `c` vor `q`, anders als in der Kopfzeile). Das Addon liest jedes Token.
- **Stand nach P5:** `gen/sources.py` erzeugt die Datei byte-genau (bis auf die erste Zeile), ohne Ausnahme (9 639
  Items). Regeln im [README](README.md#sourceslua-gensourcespy); in Kurzform (die offenen Fragen beantwortet):
  - **Drops:** alle Einträge von `LD.loot` (`n`) und `LD.objectLoot` (`o`) mit dem Item, Chance wie dort geschrieben;
    nach Betrag absteigend (Questdrops −80 zählen als 80), bei Gleichstand Kreaturen vor Objekten, dann nach ID; die
    ersten 8, Rest als `+n`.
  - **`c`/`q`:** genau die Quests von `LD.questByItem`, `c` (Wahlbelohnung) vor `q` (feste Belohnung), je nach Quest-ID.
    Damit passt `LD.items` zur `questByItem`-Regel (die Notiz aus P3 ist erfüllt).
  - **`w`/`v`/`t`:** `LD.worldDrops`, `LD.vendorByItem`, `LD.tokens`.
  - **`k`:** die Crafts von `LD.crafts` mit dem Item als Ergebnis, nur für Items, die `items.with_source()` hält
    (dieselbe Regel wie `questByItem`: `kept()`, genannt, Ausrüstung ab Qualität 1, alles ab 3); 388 Crafts ohne `k`.
  - **Welche Items:** jedes, für das einer dieser Teile etwas hat.
- **Abhängigkeit:** liest `Creatures.lua`, `World.lua`, `Vendors.lua`, `Recipes.lua`, `Quests.lua`, `Attunements.lua`,
  nicht `Items.lua`; steht in `GENERATORS` nach `creatures` und vor `items`. Kein Kreis.

### Vendors.lua ✅ (umgesetzt in P4)

- **Format:** `vendors` (`*` = begrenzter Vorrat), `vendorByItem` (`+<mehr>`), `price` (Kaufpreis in Kupfer).
- **Liest das Addon:** alles.
- **Stand nach P4:** `gen/vendors.py` erzeugt die Datei byte-genau (bis auf die erste Zeile), ohne Ausnahme. Regeln im
  [README](README.md#vendorslua-genvendorspy); in Kurzform:
  - Verkauft: `npc_vendor` plus die Zeilen der `VendorTemplateId` (`npc_vendor_template`); `*` bei `maxcount` > 0 in
    irgendeiner Zeile; `+<n>` nach 8 Händlern; `price` = `BuyPrice`, wenn > 0.
  - **Gehalten:** Ausrüstung ab Qualität 2, Rezepte mit Handwerk, alles ab Qualität 3, Rezepte (Klasse 9) ab Qualität 2,
    Ruf-Items, die eine Quest von `LD.quests` oder ein Ziel von `LD.attunes` nennt; nicht `JUNK_NAME`.
  - Die Auswahl ist **nicht** „steht in `LD.items`“: 93 Händler-Items kommen nur über `Sources.lua` (`v`) in
    `LD.items`, umgekehrt führt `LD.items` weiße Ausrüstung und Quest-Handwerksgut, die Händler nicht zeigen.
- **Abhängigkeit:** liest `Quests.lua` und `Attunements.lua`; steht in `GENERATORS` vor `creatures` (die Händler kommen
  nach `LD.mobs`) und vor `sources` (P5: `v`).

### Recipes.lua ✅ (umgesetzt in P4)

- **Format:** `crafts` (`result:count|reagents|skill:rank|recipeItems`), `trainer` (`skill:value|cost|reqLevel|set`),
  `trainerSets`. Das Addon liest alles.
- **Handwerkszauber stehen in classic-db** (`spell_template`). wago.tools ist dafür nicht nötig.
- **Stand nach P4:** `gen/recipes.py` erzeugt die Datei byte-genau (bis auf die erste Zeile), ohne Ausnahme. Regeln im
  [README](README.md#recipeslua-genrecipespy); in Kurzform (die offenen Fragen der Planung beantwortet):
  - Crafts = was ein Rezept lehrt (`items.teaches`, ohne `JUNK_NAME`) ∪ `LD.trainer`.
  - **Menge bei Würfelbereich:** Mindestwert `BasePoints + BaseDice`, mindestens 1; Verzauberung `0:0`.
  - **`recipeItems`:** die Items, deren Benutzen-Zauber (Auslöser 0, nicht 6) den Craft über Effekt 36 lehrt.
  - **Skill/Rang:** zuerst die Rezepte (höchster Rang), sonst der Trainer; leer ohne Fertigkeit.
  - **`trainer`:** Lern-Zauber nur über `Effect1`/`EffectTriggerSpell1`, nur Zeilen mit `reqskill` > 0, eigene Zeilen
    und `npc_trainer_template`; Werte vom Trainer mit der kleinsten ID (3 Crafts kosten bei Trainern verschieden).
  - **Nummerierung der Sets:** nach den sortierten NPC-Listen, lexikographisch (nicht nach erstem Auftreten).
- **Abhängigkeit:** liest keine andere Datei; steht in `GENERATORS` vor `creatures` (die Trainer kommen nach
  `LD.mobs`).

### Events.lua ✅ (umgesetzt in P7)

- **Format:** `events`, `phases`, `phaseByFaction`, `phaseHonor`, `roleNotes`.
- **Liest das Addon:** bei `events` Name, Holiday, Händler, Quests und Mobs; `every`, `length` und `phase` nicht.
  **`phases` und `roleNotes` stecken hinter Zugriffsfunktionen, die niemand aufruft. `phaseByFaction` und
  `phaseHonor` liest niemand.** *Format 2:* nur noch `events` mit Name, Holiday, Händler, Quests, Mobs;
  `overrides/phases.json` und `roleNotes` sind weg, ebenso `LG:Phases`/`LG:RoleNote`.
- **Stand nach P7:** `gen/events.py` erzeugt die Datei byte-genau (bis auf die erste Zeile). Die Auswahl ist eine Regel:
  jedes Event mit Quests, Händlern oder Mobs (32 von 67, keine zu viel). `every`/`length`/`holiday` aus `game_event`;
  Name = `description` ohne Leerzeichen am Ende und ohne „ - <Monat> <Jahr>“, dazu ohne einen letzten Teil, der mit
  dem Namen vor „ (“ beginnt (die beiden „… - Darkmoon Faire Open“); Quests = `game_event_quest` ∪ Quests der
  Questgeber unter den Event-Kreaturen (Objekte zählen nicht); Händler/Mobs = Event-Kreaturen in `LD.vendors`/`LD.loot`.
- **Von Hand:** Phasen (`overrides/phases.json`), `roleNotes` (`overrides/notes.json`). Die zwei Namen, die bis P8
  in `overrides/events.json` standen, gibt jetzt die Regel für den letzten Teil; die Datei ist weg.
- **Abhängigkeit:** liest `Vendors.lua` und `Creatures.lua` und steht daher **nach** `creatures` (nicht am Anfang wie
  die anderen beiden P7-Generatoren). `quests` liest `Events.lua` nicht mehr, sondern nimmt die Event-Quests aus
  `events.event_quests()` (nur die Momentaufnahme). Kein Kreis.

### Attunements.lua ✅ (umgesetzt in P7, mit 4 benannten Ausnahmen bei `classChains`)

- **Format:** `attunes` (11 Felder), `attuneOrder`, `attuneSteps`, `classChains`, `attuneForever` (leer),
  `attuneVersion`.
- **Liest das Addon:** alles. **`attuneVersion` ist die Versionskennung beim Abgleich in der Gilde** (Guild.lua).
  Sie kommt aus `overrides/version.json`; seit Paket E „con-1-ec4f596“ (Entscheidungen 6).
- **Stand nach P7:** `gen/attunements.py` erzeugt die Datei byte-genau (bis auf die erste Zeile):
  - `attuneSteps` (11 von 11): Vorgänger-Abschluss (`PrevQuestId` > 0, `NextQuestId`) ab den Zielquests bzw. den
    Quests, die ein Zielitem belohnen und die die Seite annehmen kann; nach Stufe (längster Weg), dann ID. Die
    Pfadfrage der Planung (Onyxia, 16 Schritte) ist damit beantwortet.
  - `classChains` (83 von 83): zusammenhängende Gruppen über `PrevQuestId`/`NextQuestId`/`NextQuestInChain` aller
    Quests, alle Mitglieder genau eine Klasse, nicht alle Breadcrumbs (das nimmt die Zwillinge 2259/2260, 2298/2299
    heraus); **4 Gruppen zu viel**, als `notClassChain` in `overrides/attunements.json` (5 %, über der 1-%-Grenze; an
    die Elternsitzung gemeldet, Antwort des Nutzers steht aus).
  - `doorQuest` (Feld 11) abgeleitet: Tür-Quests eines Raid-Ziels, die keine Zielquests sind (Naxxramas 9378).
- **Von Hand** (`overrides/attunements.json`): die 13 Ziele ohne `doorQuest`, `attuneOrder`, `attuneForever`,
  `notClassChain`.
- **Abhängigkeit:** liest keine Datei (die Karte einer Instanz aus `overrides/instances.json`); steht als erster
  Generator in `GENERATORS`.

### Services.lua ✅ (umgesetzt in P6, zusammen mit Spawns)

- **Format:** `services` (`kinds|factionTemplate|map|x,y,z,count;…|name|subname`), `serviceExtras` (`r`, `s`).
- **Liest das Addon:** alles. `count` wird übersprungen.
- **Stand nach P6:** `gen/services.py` erzeugt die Datei byte-genau (bis auf die erste Zeile), mit **einer** benannten
  Ausnahme (`overrides/services.json`: Michael 10047 steht ohne Namen in `serviceExtras`). Regeln im
  [README](README.md#spawnslua-und-serviceslua-gencampspy-genspawnspy-genservicespy); in Kurzform (die offenen Fragen
  beantwortet):
  - **Auswahl** („city services“): jede Kreatur mit Spawn, deren Camps auf Karte 0 oder 1 liegen, und einer Art aus
    `NpcFlags` (Werte von 1.12: 16 Trainer, 8 Flugmeister, 128 Wirt, 256 Bank, 4096 Auktion; 16384 Reparatur und
    8192 Stall für `serviceExtras`). Von den 539 Kreaturen mit Trainer-Flag fallen Reitlehrer (`TrainerType` 1),
    Trainer ohne Klasse (`TrainerType` 0 ohne `TrainerClass`), solche ohne Spawn und solche in Instanzen weg.
  - **Art:** `c` Klassen- (`TrainerType` 0 mit Klasse) und Tierausbilder (3); `w` `TrainerType` 2 mit Untertitel
    „Weapon Master“ (**keine Hand-Liste**); `p` die übrigen `TrainerType` 2; `i` nur mit Untertitel „Innkeeper“ (9
    Reittierhändler haben das Flag). Keine Kreatur hat zwei Arten einer Tabelle; käme eine, Exit-Code 2.
  - **Felder:** `Faction`, Camps wie Spawns, `Name`, `SubName` (in `serviceExtras` immer leer).
- **Abhängigkeit:** liest keine Datei; steht vor `locale` (das `LD.services` liest).

### Routes.lua ✅ (umgesetzt in P8)

- **Format:** `routePacks` (`id|x,y,z|npc*count,…|flags|path`), `routeShipped` (Indizes, eine Route je Dungeon),
  `routeMobs`.
- **Liest das Addon:** alles, nur in DungeonRoutes.
- **Stand nach P8:** `gen/routes.py` erzeugt die Datei byte-genau (bis auf die erste Zeile), **ohne Ausnahme und ohne
  Hand-Liste**: 2 545 Packs, 26 Routen, 177 `routeMobs`. Regeln im [README](README.md#routeslua-genroutespy); in
  Kurzform:
  - **Welche Kreaturen:** Bosse von `LD.instances` (`npc`/`also`) und alles ohne `NpcFlags`, kein Kleintier, wählbar,
    nicht `Faction` 35; Eintrag = `creature.id`, sonst kleinster `creature_spawn_entry`. Dungeons = `kind` „dungeon“.
  - **Flügel** je Spawn: nächster Boss-Spawn mit √(dx² + dy² + (2·dz)²) (`common.weighted`, dieselbe Metrik wie
    der Trash-Flügel in `Instances.lua`); jeder Flügel für sich geclustert.
  - **Packs:** Single-Linkage 14 Yards in der Ebene mit |dz| ≤ 6; auf der obersten Stufe dazu `creature_linking`
    (≤ 35 Yards 3D) und Spawngruppen ohne Formation; Gruppen über 8 mit 0,7× Radius neu teilen, höchstens dreimal.
    Die offenen Punkte der Planung sind damit beantwortet: Nähe **und** Verlinkung, Formationen nicht (die
    Formationen in DM West bleiben getrennt), Spawngruppen nur ohne Formation (ein Beleg).
  - **Felder:** Mittelwert half to even; `b<n>` des ersten Bosses (nur `npc`), `r`, `p` bei Pfad; Pfad aus
    `creature_movement` (sonst `creature_movement_template` PathId 0), ab zwei Wegpunkten, gerundet, ohne gleiche
    Nachbarn, über 8 Punkte RDP (Gerade, ε 2 × 1,5ⁿ). Packs nach x, y.
  - **`routeShipped`:** Gerüst = erstes Pack je Boss in Kill-Reihenfolge; jedes andere Pack zum nächsten Gerüst-Boss
    (dieselbe gewichtete Metrik); je Segment nächster Nachbar ab der aktuellen Position, dann der Boss; das erste
    Segment beginnt beim vom ersten Boss fernsten Pack. 26 von 26; kein `overrides/routes.json` nötig (Frage 8 für
    die Routen erledigt).
  - Alle Konstanten sind scharf (14, 0,7, 2, 1,5, ε 2 nur in schmalen Bändern um den runden Wert), nur Höhensperre
    (5,9–6,8) und Verlinkungsweite (33,7–36,1) haben Spielraum (Tabelle im README).
- **Abhängigkeit:** liest `Instances.lua` und `Creatures.lua` (`LD.mobs` für `routeMobs`), nicht `Spawns.lua`; steht
  in `GENERATORS` nach `items`, vor `locale` und `core`. Niemand liest `Routes.lua`; kein Kreis.

### Locale/deDE.lua ✅ (umgesetzt in P9)

- **Format:** `L.items`, `L.mobs`, `L.objects`, `L.quests`, `L.questText`.
- **Liest das Addon:** alles, nur auf einem deutschen Client.
- **Stand nach P9:** `gen/locale.py` erzeugt beide Locale-Dateien byte-genau (bis auf die erste Zeile), ohne Ausnahme.
  Regeln im [README](README.md#localededelua-genlocalepy); in Kurzform (die offenen Fragen
  beantwortet):
  - **Auswahl:** die IDs der englischen Dateien mit einem Text (nicht NULL, nicht leer): `LD.items`; `LD.mobs` **und
    `LD.services`** (die 5 118 Mobs sind 4 864 aus `LD.mobs` plus 254 Stadt-Dienste); `LD.objects`; Titel für
    `LD.quests` und `LD.journey`; `questText` (= `Objectives_loc3`) nur für `LD.quests`.
  - Die 4 Quest-Titel aus `OtherLocales_cmangos_fixes.sql` stimmen (`build_db.sh` wendet sie nach den deutschen
    Dateien an).
  - Doppelte Einträge in `locales_page_text_german.sql` (Fehler 1062) bleiben ohne Wirkung; `page_text` wird nicht
    gebraucht.
- **Abhängigkeit:** `locale` liest `Items.lua`, `Creatures.lua`, `Services.lua`, `Quests.lua`, `Journey.lua` und steht in
  `GENERATORS` nach `items` und vor `core`. Der Generator von `Services.lua` (P6) steht davor und liest die
  Locale-Dateien nicht (niemand liest sie).

### Locale/zhCN.lua ✅ (umgesetzt in P9, zusammen mit deDE; mit Paket E entfernt)

*Paket E:* Die Datei, ihr Teil in `gen/locale.py`, die chinesischen Locales in `build_db.sh`/`export.py` (und damit
der bekannte Ladefehler) und die Meldung im Wächter sind weg; auf einem chinesischen Client zeigt das Addon die
englischen Namen (geprüft im Harness). Was folgt, ist der Stand bis dahin.

- **Stand nach P9:** byte-genau (10 994 Items, 5 118 Mobs, 646 Objekte; Spalten `_loc4`). `quests` und `questText`
  sind leere Blöcke, weil `zh.locales_quest` leer ist (die Datei scheitert beim Laden, siehe oben).
- **Später möglich (nicht byte-genau):** die Spalte beim Import tolerieren und chinesische Quests liefern
  (Frage 7); `gen/locale.py` nimmt sie dann ohne Änderung auf.

## 3. Handgepflegte Teile

| Was | Heute in | Umfang | Vorschlag | Prüfung im Generator |
|---|---|---|---|---|
| Ziele der Zugänge `attunes` (ohne `doorQuest`), `attuneOrder`, `attuneForever`; benannte Ausnahmen der Klassenketten (`notClassChain`, 4) | Attunements.lua | 13 Ziele | `overrides/attunements.json` (P7 ✅) | Quests, Items, Fraktion und Instanz existieren (`WARNING`); jedes Ziel steht genau einmal in der Reihenfolge, `links` zeigen auf Ziele, `kind`/`group`/`side`/`flags` aus der erlaubten Menge (Exit-Code 2); `notClassChain` noch nötig |
| Phasen `phases`, `phaseByFaction`, `phaseHonor`, Event-`phase` | Events.lua | 6 Phasen, 3 Fraktionen, 12 Events | `overrides/phases.json` (P7 ✅) | Event steht in `LD.events`, Fraktion kommt in classic-db vor (`WARNING`); jede genannte Phase steht in `phases` (Exit-Code 2) |
| Notizen `itemNotes`, `roleNotes` | Items.lua, Events.lua | 5 + 5 Texte | `overrides/notes.json` | Item existiert |
| ~~Benannte Ausnahmen zu Creatures (spawnCount von Balnazzar)~~ | Creatures.lua | 0 | `overrides/creatures.json` **ist seit Paket E weg** (spawnCount entfiel mit format 2); `Creatures.lua` hat keine benannte Ausnahme mehr, die Geräte-Regel von Paket F ist eine allgemeine Regel | – |
| Benannte Ausnahmen der Weltdrops (Rezepte, die die Regel zu Weltdrops macht, EldoUI nicht) | World.lua | 11 | `overrides/world.json` (`notWorldDrop`, von Hand, mit Begründung; `extract.HAND_KEPT`) | Item existiert; die Regel braucht die Ausnahme noch |
| Instanzen: Namen, Karte, Art, Stufen, Größe, Status, Aliase, Eltern, Gebiet, Phase, Boss-Reihenfolge mit `rare`/`also`/`object`, Flügel, die Quests, die die Zonenregel nicht stellt (229), `instanceOrder`, `groups` | Instances.lua | 33 Instanzen, 272 Bosse, 4 Gruppen | `overrides/instances.json` (P7 ✅) | Karte, Boss-NPCs, Objekte und Quests existieren; jeder Boss (Rang 3 oder Kredit von `instance_encounters`) mit Loot ist genannt; Hand-Quest noch nötig (`WARNING`); Aliase eindeutig, Reihenfolge vollständig, Flügel und `parent` passen, keine Quest doppelt, `kind`/`status` aus der erlaubten Menge, `phase` steht in `phases.json` (Exit-Code 2) |
| Benannte Ausnahmen zu Spawns und Services (P6: Waffenmeister kommen aus dem Untertitel, keine Liste) | Spawns.lua, Services.lua | 1 + 1 | `overrides/spawns.json` (`spawnsOf`), `overrides/services.json` (`name`), von Hand mit Begründung (`extract.HAND_KEPT`) | Kreatur steht in der Tabelle; die Ausnahme ist noch nötig |
| Ausnahmen der Quest-Auswahl und von `questByItem` (P3: keine Liste ausgeschlossener Quests nötig, die Regel erklärt alle 111) | Quests/Journey | 3 | `overrides/quests.json` (von Hand, mit Begründung; `extract.HAND_KEPT`) | Quest/Item existiert; die Regel braucht die Ausnahme noch |

Die JSON-Dateien entstehen einmalig in P0/P7 aus den heutigen Lua-Dateien. Ein Skript schreibt sie, danach ist
die JSON die Quelle. Wie in Stufe 2 gilt: Passt ein Eintrag nicht mehr zur DB, gibt es eine `WARNING` und Exit-Code
1; die Dateien werden trotzdem geschrieben.

## 4. Aufbau von `tools/lootdata/`

```text
tools/lootdata/
  README.md            Aufruf, Regeln, bekannte Eigenheiten (wie tools/forever/README.md)
  build_db.sh          MariaDB: Dump + Updates + Instanzen + Locales (utf8mb4, Fixes zuletzt) → Momentaufnahme
  export.py            die benötigten Tabellen → <snap>/<db>.<tabelle>.tsv.gz + meta.json (Commit, Zeilenzahlen,
                       sha256 der Client-Tabellen); --fetch-client holt und prüft nur die Client-Tabellen
  generate.py          --db <snap> [--check [--lines N]] [--only items,creatures,…] [--data EldoUI_LootData] [--out <ordner>]
  gen/
    common.py          Snapshot-Leser (Tables wie in Stufe 2), Fehlerklassen, Lua-Ausgabe (sortierte Schlüssel, Quoting, Zahlen-Format)
    inputs.py          die Felder von LD.quests, LD.journey, LD.attunes, die mehrere Generatoren lesen
    overrides.py       overrides/*.json lesen und gegen ihr Schema prüfen
    luaread.py         Lua-Literale der Datendateien zurücklesen (overrides/extract.py, Tests)
    loot.py            Dropchancen (Gruppen, Referenzen, Rundung): geteilt von creatures, instances, world, sources
    camps.py           Zusammenfassen von Spawns zu Camps: geteilt von spawns, services
    core.py items.py creatures.py instances.py world.py quests.py   (quests schreibt Quests.lua + Journey.lua)
    spawns.py services.py vendors.py recipes.py events.py attunements.py routes.py sources.py locale.py
  overrides/*.json     handgepflegte Eingaben (Abschnitt 3), GPL-3.0-or-later (overrides/README.md)
  overrides/extract.py zieht sie einmalig aus den heutigen Lua-Dateien
  fixtures/            kleine TSVs (einige Dutzend Zeilen je Tabelle) + erwartete Lua-Ausschnitte
  test_generate.py     Offline-Tests, in tools/ci/check_all.sh eingehängt
```

- **Aufbau der Generatoren:** wie in Stufe 2: `NAME`, `OUTPUTS`, `TABLES`, `generate(snap, data) -> {path: text}`,
  optional `warnings`. Pfade relativ zu `EldoUI_LootData/`; `data(path)` liefert, was dieser Lauf aus einer anderen
  Datei gemacht hat, sonst die Datei im Datenordner. Reihenfolge: core zuletzt (Zählungen), davor locale (liest Items, Creatures, Services, Quests, Journey), sources nach creatures/world/vendors/recipes/quests und vor items, spawns nach creatures, routes nach instances und creatures (vor locale), services vor locale;
  quests vor creatures und items, attunements und instances (P7) vor quests, events (P7) nach creatures.
  Liest ein Generator die Datei eines gewählten Generators, der erst nach ihm läuft, bricht `generate.py` mit
  Exit-Code 2 ab (falsche Reihenfolge fällt sofort auf); eine aus dem Ordner gelesene Datei eines anderen
  classic-db-Commits gibt eine `WARNING`.
- **`--check` gegen echte Daten:**
  - *Lokal:* `build_db.sh ~/src/classic-db /tmp/lootsnap && python3 tools/lootdata/generate.py --db /tmp/lootsnap
    --check`.
  - *Workflow* `.github/workflows/lootdata.yml` (von Hand, wöchentlich und bei Pull Requests auf
    `tools/lootdata/**`, `EldoUI_LootData/**` und die Workflow-Datei; umgesetzt in P10): conUI auschecken, classic-db
    am Commit aus `Core.lua` (`LD.commit`) mit `--depth 1` holen, MariaDB, bauen, `--check`, danach
    `item_overlay --check`. Das Ergebnis kommt als Job-Zusammenfassung (Commit, Dauer je Schritt, Ergebnis je Datei
    über `generate.py --summary`); die Momentaufnahme (13 MB) als Artefakt (7 Tage), nichts davon ins Repo.
    **MariaDB per apt statt als Service-Container** (Abweichung vom Plan): `build_db.sh` startet seinen eigenen
    Server mit festen Optionen (utf8mb4, Kollation, ohne Netz und Passwort), genau wie lokal, wo jeder Bau geprüft
    wird; ein Container brächte die Konfiguration seines Images mit und bräuchte Client und Passwort. Der Weg über
    `LOOTDATA_MYSQL` bleibt für Fälle ohne apt. Der Server läuft mit `--secure-file-priv` auf einem leeren Ordner
    und ohne `LOAD DATA LOCAL` (classic-dbs SQL kann keine Dateien lesen oder schreiben). Lokal nachgestellt: rund
    2 Minuten ohne apt (Bau 55 s, `--check` 55 s); auf GitHub dazu apt.
- **CI** (`check_all.sh tests`): `test_generate.py` mit Fixtures und, seit P10, `test_watch_lootdata.py` (der
  Wächter, mit einem classic-db als `file://`-Repo und einem GitHub-Stand-in); ohne MariaDB und ohne Netz.

## 5. Lizenz

**Stand:**

- `EldoUI_LootData/` ist GPL-3.0-or-later (`LICENSE`, `LICENSES/EldoUI_LootData-GPL-3.0.txt`), abgeleitet von
  classic-db (GPL-3.0).
- Der Rest des Repos ist Apache-2.0.
- EldoUI nennt seinen Generator Apache-2.0 und „corresponding source“, veröffentlicht ihn aber nicht. Genau das ist
  heute die Lücke: GPLv3 verlangt den Quelltext samt der Skripte, mit denen das Werk erzeugt wird
  („scripts used to control … installation“), wenn wir die Daten weitergeben.

**Was angepasst werden muss (in P10):** *Erledigt in P10* (`.toc` mit `Author: conUI` und Eldodeldo in
`X-Credits` nach Entscheidung 9; `NOTICE` und `THIRD_PARTY_NOTICES.md` nennen `tools/lootdata` als corresponding
source mit beiden Lizenzen und Eldodeldo als Urheber der ursprünglichen Fassung).

- `EldoUI_LootData/README.md`:
  - Generator `tools/lootdata/generate.py` im conUI-Repo.
  - Den Aufruf in zwei Schritten (`build_db.sh`, `generate.py`) nennen.
  - Den Commit von classic-db nennen, die MariaDB-Version als Werkzeug und den Satz „this is the corresponding
    source“.
  - Den Satz über chinesische Quests korrigieren.
- `.toc`:
  - `X-Generator: tools/lootdata/generate.py`.
  - `X-Data-Source` bleibt.
  - `Author` um conUI ergänzen. Das ist eine Entscheidung; „Eldodeldo“ ist Urheber der bisherigen Fassung.
- Kopfzeilen: `-- Generated by tools/lootdata/generate.py from cmangos/classic-db @ <commit>. Licensed
  GPL-3.0-or-later. …`
- `NOTICE`/`THIRD_PARTY_NOTICES.md`: Hinweis auf `tools/lootdata` und dessen Lizenz (die Zeile zu
  `EldoUI_LootData` nennt seit der Prüfung von PR A auch die GPL-Overrides).

**Optionen für den Generator-Code** (Frage 1):

- **A. Apache-2.0** wie der Rest des Repos und wie EldoUI es angibt. Unser eigener Code ist kein Werk, das von
  classic-db abgeleitet ist; die Ausgabe bleibt GPL. Einfach und einheitlich. **Die `overrides/*.json` aber sind
  GPL-3.0-or-later** (korrigiert nach der Prüfung von PR A): `notes.json` ist wörtlich aus EldoUIs GPL-Dateien
  kopiert, und die Overrides sind Teil der „corresponding source“ der GPL-Daten. Code (Python, Shell) bleibt
  Apache-2.0, Daten (JSON) sind GPL; `overrides/README.md` sagt es im Ordner.
- **B. GPL-3.0-or-later für `tools/lootdata/`.** Alles, was die GPL-Daten erzeugt, steht unter derselben Lizenz;
  das hat keine Grauzone. Eine eigene `LICENSE` im Ordner und ein Eintrag in `LICENSES/`.

**Empfehlung: A.** Dazu eine Zeile im README des Ordners: „Die Ausgabe ist GPL-3.0-or-later; dieser Ordner ist
ihre corresponding source“.

## 6. Arbeitspakete

Jede Sitzung bekommt: diesen Plan, den Branch-Namen und die Momentaufnahme oder den Weg dahin (`build_db.sh`
braucht ~1 min plus apt). Annahme heißt: `generate.py --only <name> --check` meldet für die Datei keinen
Unterschied außer der ersten Zeile, oder genau die im Paket benannten Ausnahmen; dazu laufen die Fixture-Tests.

| # | Paket | Umfang | Hängt ab von | Annahme | Größe | Risiko |
|---|---|---|---|---|---|---|
| P0 | Gerüst | `build_db.sh`, `export.py`, `generate.py`-Rahmen (`--db`, `--check`, `--only`, `--out`), `gen/common.py` (Leser, Lua-Ausgabe), `core`, `test_generate.py`, Eintrag in `check_all.sh`. Prüfen, ob ACID oder Core-Updates etwas ändern. Overrides-Grundgerüst: Skript, das die Hand-Teile einmalig aus den Lua-Dateien zieht | — | `Core.lua` byte-genau (Zählungen vorerst aus den bestehenden Dateien gelesen); Build reproduzierbar | M | gering |
| P1 | Items | `items.py` mit Stat- und Effekt-Abbildung, Flags, Auswahlregel; `notes.json` | P0 | `Items.lua` byte-genau | M | gering |
| P2 ✅ | Dropchancen + Creatures | `loot.py`, `creatures.py` (mobs, tameSpells, loot, objects, objectLoot), Auswahlregeln | P0 | `Creatures.lua` byte-genau oder ≤ 1 % benannte Ausnahmen (als Liste im README); erreicht mit 1 Ausnahme (Balnazzar) | L | **hoch** |
| P3 ✅ | Quests + Journey | `quests.py`: beide Dateien, questText, questByItem, tokens, questClosedBy, eligibility | P0 (P1 für Token-Items) | beide Dateien byte-genau oder ≤ 1 % benannte Ausnahmen; erreicht mit 3 Ausnahmen (151, 2299, Item 2173) | L | mittel |
| P4 ✅ | World + Vendors + Recipes | `world.py` (Perzentil-Band), `vendors.py`, `recipes.py` | P1, P2 | drei Dateien byte-genau; erreicht, World mit 11 benannten Ausnahmen (`world.json`) | M | mittel |
| P5 ✅ | Sources | `sources.py` (Zusammenfassung, Kappung `+n`) | P2, P3, P4 | byte-genau; erreicht ohne Ausnahme | S | gering |
| P6 ✅ | Spawns + Services | `camps.py`, `spawns.py`, `services.py` | P0 (P2 für die IDs) | byte-genau; erreicht mit je einer benannten Ausnahme (Balnazzar in `spawns.json`, Michaels Name in `services.json`); Clustering ohne Ausnahme | M–L | erledigt |
| P7 ✅ | Instances + Attunements + Events | `instances.json`, `attunements.json`, `phases.json`; Generatoren dazu | P2, P3 | drei Dateien byte-genau; erreicht, mit Hand-Listen und Ausnahmen: 229 Instanz-Quests (keine Regel gefunden), `notClassChain` 4 (die Ausnahme `trashWing` fiel später weg: die gewichtete Metrik der Routen ordnet 10372 selbst ein; ebenso die 2 Event-Namen von `events.json`: eine Regel) | L | erledigt |
| P8 ✅ | Routes | `routes.py` (Packs, Pfade, routeMobs, routeShipped) | P2, P7 | byte-genau; erreicht ohne Ausnahme, `routeShipped` nachgebaut (kein Einfrieren) | L | erledigt |
| P9 ✅ | Locales | `locale.py` deDE, zhCN (Auswahl über die englischen Tabellen) | P1, P2, P3 | beide byte-genau; erreicht ohne Ausnahme (Mobs auch aus `LD.services`, P6 davor) | S | gering |
| P10 ✅ | Abschluss | `README.md` (Ordner und Daten), `.toc`, Kopfzeilen, Lizenzhinweise, Workflow `lootdata.yml`, Wächter (Abschnitt 7), Eintrag im Forever-README unter „Grenzen“ | alle | vollständiges `--check` grün im Workflow; Doku; erreicht: alle Schritte lokal nachgestellt (0 von 17 Dateien weichen ab), Wächter `watch_lootdata.py` mit Offline-Tests | M | erledigt |

**Reihenfolge:** P0 → P1 → P2 → P3 → P4 → P5 → P9 → P6 → P7 → P8 → P10. P6 hängt nur an P0 und kann vorgezogen
werden, falls P2 hängt. Danach, als eigenes Paket: Wechsel auf den neuesten classic-db-Commit, Diff ansehen und
im Spiel prüfen.

Größen: S ≈ eine kurze Sitzung, M ≈ eine Sitzung, L ≈ eine volle Sitzung mit Risiko, dass ein Rest offen bleibt.
Bleibt in einem Paket ein Rest offen, landet er als benannte Ausnahme im README und in der nächsten Sitzung, statt
das Paket zu blockieren.

### Nach Stufe 3: offene Folgepakete

Stufe 3 ist mit P10 abgeschlossen: Alle 17 Dateien entstanden byte-genau aus classic-db `ec4f596` (seit Paket E 16
Dateien in format 2, Referenz ist der eigene Stand), der Workflow prüft das wöchentlich, und der Wächter meldet neue classic-db-Stände. Offen sind, jeweils als eigenes Paket:

1. **Wechsel auf einen neueren classic-db-Stand** mit eigenem Versionsschema (`LD.version`, `attuneVersion`;
   Entscheidung 6 und Frage 6; seit Paket E „con-1“, das Update wird „con-2“), siehe „Offene Punkte für das
   Update-Paket“ in Abschnitt 1. Der Wächter liefert den Diff dafür (Issue mit Label `classic-db`). **Erledigt mit
   Paket F** (classic-db `be949c5`, „con-2“); das nächste Update geht wie unten beschrieben.
2. ~~**Chinesische Quests**~~ (Entscheidung 7): **entfällt** auf Wunsch des Nutzers (nur Deutsch und Englisch);
   `Locale/zhCN.lua` ist mit Paket E ganz weg.
3. ~~**`format = 2`**~~ (Frage 4): **erledigt mit Paket E** (Tabelle bei Frage 4).

### So geht das nächste Update

So lief Paket F; die Schritte gelten für jeden neuen classic-db-Stand, den der Wächter meldet. Zuletzt so gelaufen für
„con-9“ (classic-db `c68b2b7`, 2026-12-26, nur Kopfzeilen), davor „con-7“ (`9f8848e`, 2026-12-15; Stratholmes
Spawngruppen brauchten eine neue Regel für Routen und Gold, README „con-7“) und „con-6“ (`0be6987`, nur Kopfzeilen).
Auch ein Stand ohne Änderung an den Daten wird übernommen: Ein nur geschlossenes Issue bleibt zu, und der Wächter
meldet bis zum nächsten Wechsel von `LD.commit` nichts mehr.

1. **Aufsetzen:** `apt-get install mariadb-server lua5.1 lua-check`, classic-db mit Historie klonen
   (`GIT_LFS_SKIP_SMUDGE=1`), außerhalb des Repos; je ein `git worktree` für `LD.commit` und den Ziel-Commit.
2. **Ausgangsstand:** `build_db.sh <alt> <snap-alt>`, dann `generate.py --db <snap-alt> --check`: 0 Abweichungen,
   sonst zuerst das klären.
3. **Ziel-Commit festhalten** (Hash, Datum) und `build_db.sh` zweimal bauen: die Momentaufnahmen müssen byte-gleich
   sein. Dabei ansehen: umbenannte Update-Dateien (Ladereihenfolge), `db_version` gegen `sql/updates/mangos` in
   mangos-classic (eine umbenannte oder entfernte Spalte, die wir lesen, gibt Exit-Code 2), neue Ladefehler (nur
   `KNOWN_LOCALE_ERRORS` darf durch).
4. **Erzeugen in einen Scratch-Ordner** (`--data` auf eine Kopie von `EldoUI_LootData/`) und jede Änderung
   erklären: die Momentaufnahmen Tabelle für Tabelle vergleichen (nach Schlüssel), jede geänderte Ausgabezeile einer
   geänderten Eingabezeile und diese einer Update-Datei zuordnen. Guids stehen nicht immer als Zahl in der Datei:
   `SET @CGUID := <n>` mit `@CGUID+<k>` auflösen, und Folgen wie in 4852 (`SET @MOVID=@CGUID; SET @CGUID=@CGUID+1`,
   dazwischen auch feste `SET @MOVID=<n>`) der Reihe nach mitzählen; Instanz-Dateien setzen `@CGUID` je Instanz
   (Zul'Gurub 3090000). Eine Änderung
   ohne Quelle ist ein Generatorfehler. Warnungen einzeln ansehen; `overrides/version.json` meldet sich immer.
5. **Hand-Daten und Regeln:** prüfen, dass `overrides/*.json` auf Vorhandenes zeigt, und die Regeln mit nur einem
   Beleg (README) samt den Spielräumen der Schwellen nachmessen.
6. **Version:** `overrides/version.json` (`con-<n+1>`; `attuneVersion` nur, wenn sich die Zugangsdaten ändern, dann
   `con-<n+1>-` mit 7 Zeichen des Commits; „con-6“ ließ sie bei „con-2-be949c5“), `.toc`
   `Version` und `X-Data-Source` (`tools/ci/check_toc.py` prüft beide gegen `Core.lua`); dann
   `generate.py --db <snap-neu>` ins Repo, `--check` neu 0, gegen den alten Stand ≠ 0. Der Test von
   `test_watch_lootdata.py` zum letzten Wechsel nennt den Commit fest und muss mitwandern.
7. **Forever-Overlay:** `tools/forever/generate.py --only item_overlay` (lootdata vor forever); jede Änderung muss
   aus `Items.lua` folgen; danach `tools/forever/generate.py --check`.
8. **Tests:** `test_generate.py`, `test_watch_lootdata.py`, `lua5.1 tools/lootguide/test_lootdata_format.lua`
   (prüft die Version), `tools/ci/check_all.sh`, Harness mit und ohne `--locale deDE`. Der Wächter schließt das
   Issue des alten `LD.commit` beim nächsten Lauf selbst.
9. **Doku und Spiel:** CHANGELOG, die beiden READMEs, dieser Plan; eine kurze Liste für den Blick ins Spiel.

## 7. Wächter

- **classic-db:** wöchentlich `git ls-remote https://github.com/cmangos/classic-db HEAD` gegen `LD.commit`. Ist er
  neuer, eröffnet oder aktualisiert der Wächter ein Issue:
  - Commit-Bereich und Zahl der neuen `Updates/`- und `Instances/`-Dateien.
  - Die Tabellen, die diese Dateien anfassen (per grep nach `UPDATE|INSERT|DELETE … \`tabelle\``), gefiltert auf
    die, die wir lesen.
  - Optional baut derselbe Workflow mit dem neuen Commit und hängt die Zahl der geänderten Zeilen je Ausgabedatei
    an, wie der Forever-Wächter.

  Kein automatischer PR: Ein neuer Stand braucht einen Blick ins Spiel. Umsetzung als eigener Job in
  `lootdata.yml` oder als Erweiterung von `tools/forever/watch_forever.py` (dort gibt es schon Issues und Dedup).
  Empfehlung: eigener kleiner `watch_lootdata.py`, der die Issue-Funktionen wiederverwendet.

  *Umgesetzt in P10:* `tools/lootdata/watch_lootdata.py` in `lootdata.yml` (nur Zeitplan und von Hand), in zwei
  Jobs: Prüfen und Bauen ohne Issue-Rechte (der Neubau führt classic-dbs SQL aus; kein Unterprozess bekommt ein
  Token), dann ein Issue-Job mit `issues: write`, der nur den Bericht liest. Die Issue-Funktionen liegen in
  `tools/ci/gh_issues.py`, geteilt mit dem Forever-Wächter (auch das Entschärfen von Text: keine Erwähnungen,
  keine Issue-Verweise). Ein Issue je `LD.commit` (Label `classic-db`): offen folgt es dem neuesten HEAD,
  geschlossen bleibt es zu und sein Text folgt still; Issues eines alten `LD.commit` schließt der Wächter. Die
  Abstammung (neuer, älter, auseinandergelaufen) kommt aus `git rev-list`. Geänderte Update-Dateien liest er ganz,
  dazu die weiteren Quellen (`Full_DB/`, Locales). Mit `--build` baut er den neuen Commit und hängt die geänderten
  Zeilen je Datei an. Einzelheiten im README, „Workflow und Wächter“.
- **Neuer Forever-Build:** Für die Loot-Daten bedeutet er nichts, sie sind Classic-Werte. Aber
  `EldoUI/Data/ItemOverlay.lua` (Stufe 2, `item_overlay`) ist der Unterschied *Forever − Items.lua*. Daraus folgt:
  - Nach jedem neuen Stand von `Items.lua` muss `tools/forever/generate.py --only item_overlay` neu laufen. Die
    Reihenfolge ist lootdata, dann forever.
  - Der Lootdata-Workflow sollte nach einem Neubau `item_overlay --check` mitprüfen. *Umgesetzt in P10* (Schritt
    „Forever-Overlay prüfen“; die Reihenfolge steht auch im Forever-README unter „Grenzen“).
  - Umgekehrt: Ändert Forever ein Item, aktualisiert nur das Overlay; die Loot-Daten bleiben.

## 8. Fragen an den Nutzer

1. **Lizenz des Generator-Codes:** Apache-2.0 (A) oder GPL-3.0-or-later (B)? *Empfehlung: A* (Abschnitt 5).
2. **MariaDB als Werkzeug** für den Neubau (lokal per apt oder Docker, in CI als Service): einverstanden? Ein
   reines Python ohne Datenbank trägt die Updates nicht. *Empfehlung: ja.*
3. **Erst byte-genau gegen `ec4f596`, dann Update auf den neuesten classic-db-Commit** als eigenes Paket?
   *Empfehlung: ja.*
4. **Tabellen und Felder, die das Addon nicht liest** (`license`, `counts.services`/`worldDrops`, `objectLoot`,
   `rareFlags`, `phases`, `phaseByFaction`, `phaseHonor`, `roleNotes`, Item-Feld 15, Quest-Feld 27, Objekt-Typ,
   `area`/`phase` je Instanz, `spawnCount`, `creatureType`; rund 15 % der Dateigröße): vorerst weiter erzeugen?
   *Empfehlung: ja, bis Stufe 3 steht, damit `--check` byte-genau bleibt. Danach mit `format = 2` aufräumen.*

   **Erledigt mit Paket E (`format = 2`).** Jeder Kandidat gegen alle Leser geprüft (`EldoUI/`, `EldoUI_LootSim/`,
   `EldoUI_GroupBoard/`, `EldoUI_GuideData/`, `tools/`; auch Feldnummern nach `Split`, Muster mit `[^|]*|`, `pairs(LD)`,
   `LD[field]`, `LD.counts`):

   | Kandidat | gelesen? | Fundstellen | Entscheidung |
   |---|---|---|---|
   | `license` | nein | – | weg |
   | `counts.services`, `counts.worldDrops` | nein | gelesen werden nur items, mobs, instances, quests, vendors, crafts, events (`Data.lua` `PrintDataStatus`), quests, journey (`Quests.lua` Export) | weg |
   | `objectLoot` | nein (nur `gen/sources.py`, `gen/instances.py`) | – | weg aus der Datei; `creatures.object_loot()` |
   | `rareFlags` | nein | – | weg |
   | `phases`, `roleNotes` | nur in `LG:Phases`/`LG:RoleNote` (`Data.lua`), die niemand aufruft | – | weg, mit den beiden Funktionen |
   | `phaseByFaction`, `phaseHonor` | nein | – | weg (`phases.json` ganz) |
   | Item-Feld 15 `spells` | nein | `Data.lua` `BuildItem` liest 1–14, 16–20; `item_overlay.py` Felder 1, 2, 5, 6, 7, 10, 12, 13, 14 | weg; Leser umgestellt (`Data.lua`, `Catalogue.lua`, `QuestDrops/Core.lua`) |
   | Quest-Feld 27 `maxRep` | nein | – | weg |
   | Quest-Feld 11 `exclusiveGroup`, 25 `providedItem` (zusätzlich gefunden) | nur entschlüsselt (`Quests.lua` `Build`), nie benutzt; 25 las `gen/inputs.py` | – | weg; Leser umgestellt (`Quests.lua`, `Data.lua`, `Catalogue.lua`, `QuestDrops/Core.lua`, `gen/inputs.py`) |
   | Objekt-Typ | nein | `Data.lua` `LG:ObjectName` nur der Name | weg |
   | `area`/`phase` je Instanz | nein | `info.phase` in `Common.lua`/`Attunements/Page.lua` ist `LG:InstanceStep` (Forever-Plan), nicht `inst.phase` | weg aus der Datei |
   | `spawnCount`, `creatureType` | nur entschlüsselt (`Data.lua` `BuildMob`), nie benutzt | – | weg; `tameFamily` jetzt Feld 7 |
   | Event `every`, `length`, `phase` (zusätzlich gefunden) | nur kopiert (`Data.lua` `BuildEvent`), nie benutzt | – | weg |
   | `Locale/zhCN.lua` | nur auf einem zhCN-Client als `LD.L` | `Data.lua` `LocalName` kommt ohne aus | weg (Nutzer: nur Deutsch und Englisch) |
   | Quest `skill:value` (der Wert) | nur entschlüsselt (`skillValue`), nie benutzt | – | **bleibt** (Teil eines gelesenen Feldes, kein eigenes Feld) |

   Gleichheitsbeweis (format 1 → 2: jeder verbliebene Wert gleich, nichts dazu außer `format`, `version`,
   `attuneVersion`) im Scratch-Ordner der Paket-Sitzung; Leser-Test `tools/lootguide/test_lootdata_format.lua`.
5. **Handgepflegte Teile als JSON unter `tools/lootdata/overrides/`**, wie EldoUIs Dateiköpfe es vorsehen?
   *Empfehlung: ja.*
6. **Versionen:** *(Paket E: „con-1“ und „con-1-ec4f596“, Paket F: „con-2“ und „con-2-be949c5“; siehe Entscheidungen 6)*
   - `LD.version` „1.8.0“ und `attuneVersion` „1.8.0-ec4f596“ bleiben, solange sich der Inhalt nicht ändert. Ab
     dem ersten eigenen Inhalt gilt ein eigenes Schema, z. B. „con-1“ und „con-1-<commit>“.
   - Achtung: `attuneVersion` steuert den Gildenabgleich. Eine andere Version trennt den Abgleich mit
     EldoUI-Spielern.
   - *Empfehlung: so verfahren und im CHANGELOG nennen.*
7. **Chinesische Quests:** Die Quelle hat sie, nur der Import scheitert an einer Spalte. Nach Stufe 3 tolerant
   importieren und liefern? *Empfehlung: ja, als kleines Folgepaket.* **Entfällt** (Nutzer: nur Deutsch und
   Englisch; `Locale/zhCN.lua` ist weg).
8. **Wenn das Camp-Clustering (Spawns, Services) oder die Routen nicht byte-genau nachzubauen sind:**
   - Für die Routen: `routeShipped` als Eingabedatei einfrieren. *Empfehlung.*
   - Für Spawns und Services: unser eigenes, dokumentiertes Verfahren nehmen und den einmaligen Diff hinnehmen.
     *Empfehlung, nach einem Blick in die Karte im Spiel.* **Nach P6 nicht mehr nötig:** das Clustering ist
     byte-genau nachgebaut. **Nach P8 auch für die Routen nicht:** `routeShipped` ist nachgebaut.
9. **`.toc`-`Author`:** „Eldodeldo“ behalten und conUI in `X-Credits` ergänzen, oder „Eldodeldo, conUI“?
   *Empfehlung: Author behalten, `X-Credits` ergänzen.*

## 9. Anhang: weitere Dateien mit fremdem Generator

| Datei | Kopf nennt | Quelle | Aus Forevers Clienttabellen? | Aufwand |
|---|---|---|---|---|
| `EldoUI/Data/Forever.lua` (280 KB) | `tools/lootdata/gen_forever.py` „from the Forever overlays“ | EldoUIs eigene Fakten über Forever (Spielermeldungen, Journal): neue und geänderte Quests, Instanzen, Zonen, Rares, Items, Crafts, Flugpunkte. Die Eingaben liegen nicht im Repo | nein | groß: Die Overlay-Eingaben müssten aus der Lua-Datei zurückgewonnen und künftig als JSON gepflegt werden. Eigene Stufe, an das Journal gekoppelt |
| `EldoUI/Data/ItemLimitGroups.lua` (1,5 KB) | `tools/item_limit_groups.py` | `ItemSparse.LimitCategory` (wowf 1.60.1.71139) | **ja**, Kandidat für Stufe 2 | klein |
| `EldoUI/Data/QuestLines.lua` (0,7 KB) | `tools/quest_lines.py` | `QuestLine`, `QuestLineXQuest` (wowf) | **ja**, Kandidat für Stufe 2 | klein |
| `EldoUI/Data/DungeonFloorEdges.lua` (8,7 KB) | `tools/dungeon_floors.py` | Stockwerke aus Classic 5.5.4.70631 (anderes Produkt bei wago.tools, vermutlich `UiMap`/`UiMapAssignment`/`DungeonMap`), Kartenbilder gegen wowf 1.60.1 geprüft. „Deren Kreaturen stehen darauf“ braucht Spawns, vermutlich aus den Loot-Daten | teilweise, zweites Produkt | mittel |
| `EldoUI/Data/BlizzardElements.lua` (23 KB) | `tools/gen_blizzard_elements.py` aus `tools/data/blizzard-ui-catalog.json` | handgepflegter Katalog; **der fehlt im Repo** | nein | mittel: Katalog aus der Lua-Datei zurückgewinnen oder die Lua-Datei selbst zur Quelle erklären (empfohlen) |
| `EldoUI_GuideData/` (Guides.lua 3,2 MB) | eigener Kopf: Polestar-Guides von fitzforge/polestar v0.3.7.2 (Commit 19bd636), GPL-3.0-only | Umwandlung des `.guide`-Formats; der Konverter fehlt | nein | mittel: Konverter schreiben und gegen die heutige Datei byte-genau prüfen; eigener Wächter auf Polestar-Releases |

`ItemLimitGroups` und `QuestLines` passen ohne neue Technik in `tools/forever/gen/` (je eine kleine Sitzung, auch
zusammen). Die anderen sind eigene Vorhaben.
