# Prüfungen, Release-ZIP und Versionswächter

Vier GitHub-Workflows in `.github/workflows/`, die Skripte dazu liegen hier (der Forever-Wächter in
`tools/forever/`, der Journal-Bot in `tools/journal/`).

| Workflow | Wann | Was |
|---|---|---|
| `ci.yml` (Prüfungen) | jeder Push, jeder Pull Request | alle Prüfungen, danach das Addon-ZIP als Download (Actions → Lauf → Artifacts, 14 Tage) |
| `release.yml` (Release) | ein Tag `conUI<Version>` (`conUI*`), oder von Hand mit dem Tag als Eingabe | alle Prüfungen, ZIP bauen, GitHub-Release mit dem ZIP |
| `watch.yml` (Versionswächter) | täglich 05:23 UTC, oder von Hand | neuer WoW: Forever-Patch oder neue EldoUI-Version (nur zur Information) → Issue; jeder neue Forever-Build → Issue mit dem, was sich geändert hat (siehe Forever-Wächter) |
| `journal.yml` (Journal-Meldungen) | ein Issue mit Label `journal-data` oder `!EUJD1!`-Block wird geöffnet oder bearbeitet | Block lesen, ein Kommentar mit dem Inhalt (siehe Journal-Meldungen) |

## Prüfungen

Lokal genauso wie auf GitHub:

```sh
tools/ci/check_all.sh                 # alle (gut 40 Sekunden)
tools/ci/check_all.sh toc luacheck    # nur einzelne
```

Braucht `lua5.1`, `luac5.1`, `luacheck` und `python3` (Ubuntu: `apt-get install lua5.1 lua-check`).

| Prüfung | Inhalt |
|---|---|
| `syntax` | `luac5.1 -p` über alle Lua-Dateien, Python-Syntax der Werkzeuge |
| `toc` | `check_toc.py`: jede Datei aus den .toc-Dateien existiert (mit genauer Groß-/Kleinschreibung), keine doppelt, keine Lua-/XML-Datei ungeladen, überall dieselbe Interface-Nummer; dazu ist `EldoUI/CHANGELOG.md` (im ZIP) gleich `CHANGELOG.md` |
| `luacheck` | Globals: kein vergessenes `local`, kein Tippfehler in API-Namen (`.luacheckrc`); die Pinnwand zusätzlich mit ihren strengeren Regeln |
| `tests` | Offline-Tests der Pinnwand (`tools/groupboard/`), der Share-Strings anderer Versionen und der Größenprüfung vor dem Entpacken (`tools/share/`), von Click-Casting (`tools/clickcast/`), des Nameplate-Hooks (`tools/nameplates/`), der Info-Bar-Blöcke für andere Addons (`tools/infobar/`), von Masque außerhalb der Aktionsleisten (`tools/masque/`), der DKP-/EPGP-Stände (`tools/raidloot/`), der Zeitmessung `/eui perf` (`tools/perf/`), der Zauberleisten an Gruppenframes (`tools/groupframes/`), der Weltbuffs (`tools/worldbuffs/`), der Wowhead-Sprache, der Quest-EP im Questlog und des Signals nach dem Essen und des Hinweises bei fast vollen Taschen (`tools/qol/`), der Questgegenstandsleiste (`tools/questbar/`), des Setwechsels nach dem Kampf (`tools/character/`), der Zusatztasten auf der Verbrauchsgüterleiste (`tools/consumablebar/`), der Leistenschalter in den Leisten-Schnappschüssen (`tools/snapshots/`), des Richturteils als Fernkampfangriff in der Kampfsimulation (`tools/lootsim/`), des Tooltip-Verschiebefelds (`tools/tooltip/`), der Tooltip-Zeile „Reagenz für“ (`tools/lootguide/`), der Würfelleisten bei mehreren Würfen (`tools/loot/`), des Gruppenquests-Panels im Kampf und seines Minimap-Knopfs (`tools/partyquests/`), des Verschiebefelds der Taschen (`tools/bags/test_bags_mover.lua`), des Suchfelds der Taschen ohne Neuaufbau in jedem Bild (`tools/bags/test_search_redraw_loop.lua`), der Twinks im Adressbuch der Post und von „Alle öffnen“ bei langsamen Antworten des Servers (`tools/mail/`), der Namen der Gildenhandwerker (`tools/characters/`), des Öffnens von Weltkarte und Questlog (`tools/maps/`), des sichtbaren Namens conUI (`tools/brand/`), des Versionshinweises unter conUIs eigenem Präfix und der Prüfung von Plugins gegen die EldoUI-Basis (`tools/plugins/`), der Regeln für `Fork.lua` im deutschen Paket (`tools/locale/test_fork.py`), der Schlüsselliste aus dem Code (`tools/locale/test_keys.py`), einer gespeicherten Sprache ohne ihr Paket (`tools/locale/test_saved_language.lua`), der Sprachregeln für Deutsch und Englisch: Datum, Tastatur, Plural, Schriften, Wowhead, Wortspiele (`tools/locale/test_language_rules.lua`), der Punkte der Eldostar-Guides auf den vier Zonenkarten, die Forever anders zeigt (`tools/eldostar/test_guide_points.lua`), der Klassenlehrer der eigenen Seite und der kostenlosen Reitfertigkeit für Paladine und Hexenmeister (`tools/training/test_class_trainers.lua`), der Rezepte, die Forever verschoben, ersetzt oder gestrichen hat (`tools/lootguide/test_recipe_changes.lua`), der Dungeonstufen aus dem Gruppenfinder des Spiels (`tools/lootguide/test_dungeon_levels.lua`), der Listen des Journals, die nur zeigen, was es für deine Seite in Forever gibt (`tools/lootguide/test_only_forever.lua`), der Rufstufen und Fertigkeiten, die Mein Abenteuer aufschreibt (`tools/lootguide/test_chronicle.lua`), der Objekte, die als Fischschwarm gemerkt werden (`tools/fishing/test_pool_names.lua`), der Quizfragen, der Töne von Mein Abenteuer und der Erfahrungsboni in Forever (`tools/qol/test_forever_facts.lua`), der kleinen Fehler aus dem Abgleich mit EldoUI 0.8 in Infoleiste, Händler, Chat, Nachrichten und Freundesliste (`tools/qol/test_eldoui_082_fixes.lua`), aus demselben Abgleich der Einrichtung, der Stile und des Verschiebemodus (`tools/qol/test_eldoui_082_setup.lua`), der Plätze von Rahmen, die sich in den Layouts einen Teil des Bildschirms teilen (`tools/qol/test_eldoui_082_layouts.lua`), und der Fenster, Menüs und Karten mit großer Schrift und langen Namen (`tools/qol/test_eldoui_082_windows.lua`), der Plätze an der Minikarte und der Zeilen für Client 1.60.2 (`tools/forever/test_client_layouts.lua`), des Talentbaums mit den meisten Punkten und aller, die ihn lesen (`tools/character/test_talent_tree.lua`), der Zauber, die der Code je Klasse nennt: Ränge, IDs, Kanalticks, Schulen (`tools/classdata/`), eines niedrigeren Rangs beim Klickzaubern und von Ziel und Menü auf jedem Klick (`tools/clickcast/test_rank_and_target.lua`), der Einheitenrahmen (Reihenfolge der Auren, Seite des Namens, Zufriedenheit des Begleiters, Zielauren im klassischen Stil, Effektvorlagen bei der Suche, Totstellen; `tools/unitframes/test_unit_frames.lua`), der Gruppenframes bei nachrückenden Mitgliedern, fehlenden Buffs außer Sicht und Totstellen (`tools/groupframes/test_members.lua`), der Nameplates bei spät eintreffendem Namen und nach einem Neuladen im Kampf (`tools/nameplates/test_late_state.lua`), des Versionswächters, des Forever-Wächters und der Forever-Generatoren (`tools/forever/`) und des Journal-Bots (`tools/journal/`) |
| `load` | ganzes Addon offline starten (`tools/harness/`, siehe unten), mit englischem und deutschem Client; dazu der Gegentest, dass ein kaputtes Modul auffällt |
| `locale` | deutsches Paket: Platzhalter und Textcodes, `Fork.lua` (siehe unten), jeder `L["…"]`-Text im Code hat eine Übersetzung, zitierte Beschriftungen, Pinnwand-Texte; der Übersetzungsstand wird nur angezeigt |

**Offline-Start (`load`):** `tools/harness/load_eldoui.lua` lädt EldoUI so, wie das Spiel es tut, mit einem
Nachbau des Spiels (`tools/harness/wow.lua`):

1. alle Dateien der `EldoUI.toc` in ihrer Reihenfolge, dann `ADDON_LOADED`;
2. die Addons, die mit EldoUI laden (Gruppen-Pinnwand);
3. Addons, die erst bei Bedarf laden (Sprachpakete, Loot-Daten), wenn EldoUI danach fragt. Sie kommen aus ihren
   eigenen TOC-Dateien;
4. danach `PLAYER_LOGIN` und `PLAYER_ENTERING_WORLD` wie beim ersten Login ohne gespeicherte Einstellungen,
   außerdem die gestarteten Timer;
5. jedes Modul über den Schalter, den auch die Optionen nutzen: alle an, alle aus, zurück.

Jeder Fehler wird gesammelt (beim Laden mit Datei, sonst über `geterrorhandler` wie im Spiel). Ein einziger
lässt die Prüfung fehlschlagen.

```sh
lua5.1 tools/harness/load_eldoui.lua                  # englischer Client
lua5.1 tools/harness/load_eldoui.lua --locale deDE    # deutscher Client: EldoUI lädt das deutsche Paket
lua5.1 tools/harness/load_eldoui.lua --all            # alle Fehler statt der ersten 60
```

Der Nachbau beantwortet die API-Namen aus `tools/ci/globals.lua`:

- Einige sind von Hand nachgebaut: Spieler, Client, Zeit, Addons, CVars, Timer, Hooks, Farben, Konstanten.
- Frames merken sich Größe, Anker, Skripte, Attribute, Texte und Events.
- Alles andere ist ein „Mock“, der sich aufrufen und indizieren lässt. Ein Aufruf antwortet nach dem Namen:
  `Is*`/`Has*`/`Can*` mit false, alles mit „Num“ oder auf „Count“ mit 0, sonst nil.

Ein neuer Fehler in `load` heißt deshalb entweder:

- ein echter Fehler im Code (z. B. ein Modul, das beim ersten Start abstürzt), oder
- eine Lücke im Nachbau, wenn neuer Code eine Antwort braucht, die der Mock nicht gibt. Dann gehört sie in
  `wow.lua`.

Was der Lauf nicht zeigen kann: alles, was von echten Antworten des Spiels oder vom Zeichnen abhängt.
`tools/harness/test_harness.lua` startet den Lauf mit einem absichtlich kaputten Modul
(`tools/harness/fixtures/broken_module.lua`) und prüft, dass er fehlschlägt und das Modul nennt.

**Neue Texte im Code:** Die Liste der Texte, die das deutsche Paket braucht, liest `tools/locale/keys.py` aus dem
Code selbst (siehe unten). Ein neuer Text ohne deutsche Übersetzung lässt `locale` (`deDE.py check`) und `tests`
(`test_keys.py`) fehlschlagen, auch ein neuer Auswahlwert oder ein Optionsfeld wie `zeroText`. Nachtragen mit einer
JSON-Datei `{"English text": "Deutscher Text"}`:

```sh
python3 tools/locale/deDE.py apply fixes.json   # landet in der Datei, in deren Bereich der Code den Text nutzt
```

Zeigt der Code einen Text, den die Liste nicht kennt, lehnt `apply` ihn ab: Dann braucht `keys.py` eine Regel oder
einen Eintrag in `keys.SHOWN`. `EldoUI_Locale_deDE/Fork.lua` hält Texte außerhalb der vier Dateien (`Core`,
`ModulesAL`, `ModulesMZ`, `LootGuide`): aus der Zeit, als die Liste aus EldoUIs dänischem Paket kam, die Texte, die
dort fehlten. Neue kommen dort nicht mehr hin.

**Schlüsselliste aus dem Code:** `tools/locale/keys.py` liest die Texte nach EldoUIs Regeln (`EldoUI/Core/Locale.lua`)
aus dem Code: `L["…"]`, `Key(…)`, `E:Translate(…)`, Beschriftungen und Beschreibungen in Optionstabellen
(`title`, `desc`, `label`) und die weiteren Felder, die `Core/Config.lua` über `L` zeigt (`zeroText`, `emptyText`,
`tip` als Satz, `unit` außer Einheiten-Tokens wie `"player"`), Auswahlwerte, `E:Plural`, Befehlshilfen, Seitentitel
und `-- no-L (translated where shown)`-Zeilen, dazu die deutsche Tabelle des Loot Guides und eine kleine Hand-Liste
(`keys.SHOWN`: Texte, die keine Regel trifft; jeder zählt nur, solange seine Datei ihn noch enthält). `deDE.py` nimmt
immer diese Liste; das dänische Paket gibt es nicht mehr (Stufe 4: keine EldoUI-Releases).

```sh
python3 tools/locale/keys.py           # wie viele, nach Regel
python3 tools/locale/deDE.py status    # deutscher Stand gegen die Liste aus dem Code
python3 tools/locale/deDE.py prune     # Texte entfernen, deren Englisch nicht mehr im Code steht
```

Jeder Schlüssel braucht einen deutschen Text, auch Auswahlwerte und `no-L`-Texte. Ausnahme ist `deDE.NOT_TEXTS`:
elf Zeichenketten, die die lockeren Regeln finden, die aber niemand als Text liest (Sprachnamen in ihrer eigenen
Sprache, gespeicherte Werte, eine Knopf-ID, Suchwörter), jede mit Begründung. `status` zählt sie getrennt, `export`
gibt sie nicht an Übersetzer. Ein deutscher Text, dessen Schlüssel der Scan nicht findet, bleibt bei `prune`, solange
sein Englisch noch als Zeichenkette im Code steht (dieselben Ordner wie `keys.py`, beide Anführungszeichen).

`test_keys.py` bewacht die Liste ohne dänische Vergleichsliste:

- Mindestzahlen: über 21.900 Schlüssel, und jede Regel findet ihre Mindestzahl im echten Code;
- bekannte schwierige Fälle im echten Code (`E:Plural` mit verschachteltem Aufruf, der Kompass `E.Key("E")`,
  Auswahlwerte über eine lokale Tabelle, eine `no-L`-Zeile, ein Seitentitel, `zeroText`, `unit`, `tip`, die
  Hand-Liste);
- jeder deutsche Text hat einen Schlüssel, den der Scan selbst findet (fällt ein Schlüssel aus dem Scan, schlägt das an);
- Pluralschlüssel stimmen in beide Richtungen mit den deutschen Pluralformen überein;
- das deutsche Paket ist gegen die Liste vollständig, nur `NOT_TEXTS` dürfen fehlen, und jeder Eintrag dort steht noch
  im Code (fehlt ein deutscher Text, schlägt das an).

Schlägt eine Mindestzahl oder ein schwieriger Fall an, schreibt der Code Texte auf eine neue Art, und `keys.py`
braucht eine Regel dafür. `test_fork.py` prüft `check`, `apply`, `status` und `prune` auf einem kleinen Beispiel.

**Neue WoW-API-Namen:** `tools/ci/globals.lua` listet die rund 1.100 Namen, die der Code heute liest. Benutzt
neuer Code bewusst einen weiteren, schlägt luacheck an (W113). Dann die Liste neu erzeugen und mit committen:

```sh
python3 tools/ci/globals.py --update   # zeigt die neuen Namen an
```

Ein neuer Name in der Liste ist im Diff gut zu sehen. So fällt ein Tippfehler wie `UnitHelath` auf, statt
mit in die Liste zu rutschen.

## Release

Ein Release-Tag ist `conUI` und die Version: `conUI0.7.5` (bis 0.7.4003-p1 waren es `v<Version>`-Tags).

1. In `EldoUI/EldoUI.toc` (und `EldoUI_Locale_deDE/EldoUI_Locale_deDE.toc`) `## Version:` setzen, z. B. `0.7.5`, im
   `CHANGELOG.md` die Einträge unter `## [Unreleased]` unter die Überschrift `## [0.7.5] - <Datum>` stellen (mit den
   Links am Ende), `CHANGELOG.md` nach `EldoUI/CHANGELOG.md` kopieren (die Kopie geht ins ZIP; `check_all.sh toc`
   prüft, dass beide gleich sind), und nach `main` bringen.
2. Release starten, auf einem der zwei Wege:
   - **Auf GitHub, ohne git:** Actions → **Release** → **Run workflow**, Branch `main`, Tag `conUI0.7.5` eintragen → Run.
     Der Workflow legt den Tag auf den neuesten Commit von `main` und das Release dazu.
   - **Mit git:** `git tag conUI0.7.5 && git push origin conUI0.7.5`

Der Workflow bricht ab, wenn der Tag nicht `conUI` und die Version aus `EldoUI/EldoUI.toc` ist, es den Tag schon für
einen anderen Stand gibt oder eine Prüfung fehlschlägt. Das ZIP heißt
`conUI-<Version>.zip` und enthält alle `EldoUI*`-Ordner, die git kennt: entpacken nach `Interface\AddOns`, fertig.
Die Release-Notizen nennen den EldoUI-Stand aus `X-EldoUI-Base` (siehe unten).
Lokal: `python3 tools/ci/build_zip.py` → `dist/`, mit `--tag conUI0.7.5` auch die Prüfung des Tags.

**Eigene Versionsnummern (ab 0.7.5):** Bis 0.7.4003-p1 trug der Fork EldoUIs Version mit einer Endung (`-pN`). Seit
Stufe 4 zählt conUI selbst: `## Version:` ist conUIs Version (`0.7.5`, im Code `E.version`), und `## X-EldoUI-Base:` in
`EldoUI/EldoUI.toc` nennt das EldoUI-Release, auf dem conUI beruht (`0.7.4003`, im Code `E.eldouiBase`). Wo
EldoUI-Versionen gemeint sind, gilt die Basis: bei Plugins für EldoUI (`X-Min-EldoUI`, `E:IsVersionAtLeast` in
`EldoUI/Core/Plugins.lua`) und im Versionswächter. Gegen 0.7.5 verglichen wäre jedes EldoUI-Release seit 0.7.1000
„neuer“ (5 < 4003).

- **Versionshinweis im Spiel** (`EldoUI/Core/Plugins.lua`): conUI sendet und liest seine Versionsnachricht nur unter
  dem eigenen Präfix `conUIVer`, im Format von EldoUI (`1;<Version>;<Plugins>`). Nachrichten unter EldoUIs Präfix
  `EldoUIVer` lösen keinen Hinweis „neuere Version“ mehr aus, und EldoUI-Spieler bekommen von conUI nichts. Spieler mit
  conUI 0.7.4003-p1 (noch `EldoUIVer`) erfahren so nichts von 0.7.5. Test: `tools/plugins/test_version_notice.lua`.
- **Texte mit Versionen:** Plugin-Hinweise nennen EldoUI-Versionen als solche („needs EldoUI 0.7.4004 or newer, but
  this conUI is built on EldoUI 0.7.4003“); `EldoUI/Core/Brand.lua` lässt den Namen vor einer Versionsnummer stehen
  („EldoUI 0.7.4003“). Diagnose (`/eui diag`), Fehlerbericht, Journal-Block und Texturprobe nennen
  `E:VersionLabel()`, „conUI 0.7.5 (EldoUI 0.7.4003)“; Loot-Guide-Fußzeile und die Zeile im Verschiebemodus
  „conUI 0.7.5“.
- **Bereitschaftsbericht** (`EldoUI/Modules/ReadyReport/`): „Share mine“ sendet die Version mit Marke,
  `conUI-0.7.5`, im gemeinsamen Präfix `EUI_RR`. Verglichen werden nur markierte Versionen; `0.7.4003-p1` gilt als
  älter (orange), eine EldoUI-Version ohne Marke steht grau und ohne Vergleich. EldoUI liest in `conUI-0.7.5` keine
  Zahl und färbt sie nicht.
- **„Was ist neu“:** Der Hinweis nach einem Update erscheint nur, wenn der neueste Eintrag in `EldoUI/Data/WhatsNew.lua`
  zur laufenden Version gehört. Mit 0.7.5 (neuester Eintrag: EldoUI 0.7.4003) erscheint keiner (`EldoUI/Core/Config.lua`,
  `EldoUI/Data/WhatsNew.lua`). Soll ein conUI-Release einen bekommen, braucht `WhatsNew.lua` einen Eintrag mit genau
  dieser Version, mit deutschen Texten im Sprachpaket.

## Neue EldoUI-Version übernehmen

**Nicht mehr in Gebrauch:** Der Fork übernimmt keine EldoUI-Releases mehr (Stufe 4, keine Upstream-Merges). Der
Abschnitt bleibt als Beschreibung, wie es bis 0.7.4003 lief. Den Branch `upstream-release` gibt es auf GitHub nicht
mehr; seine Import-Commits (`Import EldoUI <Version> addon source from release zip`, zuletzt `f568966`) stecken in der
Historie von `main`. Das dänische Paket `EldoUI_Locale_daDK`, das die Ordnerliste
unten nennt, ist seitdem entfernt, und die Schlüssel des deutschen Pakets kommen aus dem Code (siehe oben).

EldoUIs Git-Repository enthält nur die Doku; der Addon-Code erscheint nur als ZIP auf der Releases-Seite. Darum
gibt es zwei Quellen und zwei Merges (zuerst so gemacht für 0.7.3001):

1. **Doku:** `git fetch https://github.com/Eldodeldo/EldoUI.git main:refs/remotes/upstream/main`, dann
   `upstream/main` nach dem Arbeitsbranch mergen (CHANGELOG, README, `docs/`).
2. **Code:** Der Branch `upstream-release` hält jedes Release unverändert, einen Commit pro Version
   (`Import EldoUI <Version> addon source from release zip`). Für das neue Release: die sechs Ordner aus dem ZIP
   (`EldoUI`, `EldoUI_Emoji`, `EldoUI_GuideData`, `EldoUI_Locale_daDK`, `EldoUI_LootData`, `EldoUI_LootSim`) in
   einem Commit auf `upstream-release` ersetzen, Binärdateien unverändert (ohne Zeilenende-Umwandlung). Danach
   `upstream-release` in den Arbeitsbranch mergen: Git legt die Änderungen des Forks per Dreiwege-Merge auf das
   neue Release, Konflikte gibt es nur, wo beide dieselben Zeilen geändert haben.
   - Liegen mehrere Versionen dazwischen (0.7.3001 → 0.7.3005), bekommt jede ihren eigenen Commit; gemergt wird
     einmal, mit der neuesten. Der Versionswächter meldet nur die neueste Version des Tages, ein Issue fehlt dann
     (0.7.3002 erschien am selben Tag wie 0.7.3003). Auch ein roter Lauf lässt eine Version ohne Issue (0.7.4000:
     GitHub antwortete beim Anlegen mit HTTP 500). Darum vor dem Import die Releases-Seite von EldoUI ansehen.
   - Im ZIP trägt jede Datei denselben Zeitstempel (1980-01-01). Git kann dann eine geänderte Datei gleicher
     Größe übersehen (bei 0.7.3003 drei `.toc`-Dateien, nur die Versionsnummer war anders). Darum vor dem
     `git add` die sechs Ordner mit `git rm -r -q --cached` aus dem Index nehmen, damit Git alles neu einliest,
     und den Commit gegen das ZIP prüfen: `git archive <Commit> <die sechs Ordner> | tar -x -C <leerer Ordner>`,
     dann `diff -r` gegen das entpackte ZIP.
   - Auch ein Merge ohne Konflikt kann brechen (bei 0.7.4003 zweimal): EldoUI benennt eine Funktion um, die ein
     Fork-Teil aufruft (`Overlaps` in `Modules/Tooltip.lua`, das fanden die Tests), oder führt eine neue mit
     demselben Namen wie eine des Forks ein (`LG:CraftsUsing` im Loot Guide; die später geladene Datei
     überschreibt die andere still, kein Test schlug fehl). Darum vor dem Merge die Funktionsnamen abgleichen, die
     beide neu definieren (`<alt>` = Import der bisherigen Version, `<fork>` = Arbeitsbranch, `<neu>` = neuer
     Import), und jeden Treffer mit `:` oder `.` ansehen; lokale Namen wie `Add` treffen meist verschiedene Dateien:
     ```bash
     names() { git diff "$1" "$2" -- 'EldoUI/*.lua' | grep -oE '^\+\s*(local )?function [A-Za-z_.:]+' \
       | sed -E 's/^\+\s*(local )?function //' | sort -u; }
     comm -12 <(names <alt> <fork>) <(names <alt> <neu>)
     ```
3. **Doppelte Fixes:** Behebt EldoUI selbst etwas, das der Fork schon behoben hatte, gilt EldoUIs Lösung, und der
   Fork behält nur den Teil, den EldoUI nicht abdeckt (Entscheidung des Nutzers vom 16.11.2026). Das betrifft auch
   Fork-Änderungen, die ohne Konflikt durchgelaufen sind; welche es waren, steht in `review/`.
4. **Deutsches Paket:** Damals gab die dänische Liste die Schlüssel vor (heute der Code). Texte, die sie nicht mehr
   hatte, flogen aus den vier deutschen Dateien, neue brauchten eine Übersetzung (`deDE.py export` / `import`). Neue Texte des Loot
   Guides zuerst mit `deDE.py seed-lootguide` aus EldoUIs eigener deutscher Loot-Guide-Tabelle holen, dann sagen
   beide dasselbe (bei 0.7.3100 kamen so alle 22 neuen Loot-Guide-Texte, von 116 neuen insgesamt).
5. Versionen auf `<EldoUI-Version>-p1` setzen (so bis 0.7.4003-p1; seit 0.7.5 zählt conUI selbst, siehe Release),
   Prüfungen grün, im Spiel testen, Tag pushen.
6. **Name conUI:** Der Fork ändert nur den sichtbaren Namen, damit dieser Merge klein bleibt. Ordner, Globals,
   gespeicherte Einstellungen und alle Texte im Code heißen weiter EldoUI; `EldoUI/Core/Brand.lua` tauscht den
   Namen in jedem Text aus, der aus `E.L` oder `E:Plural` kommt (Regeln und Test: `tools/brand/test_brand.lua`).
   Nach einem Merge prüfen:
   - `## Title:` in den `.toc`-Dateien (`|cff33aaffcon|rUI …`), auch bei einem neuen Ordner aus dem ZIP;
   - `Core\Brand.lua` steht in `EldoUI/EldoUI.toc` direkt nach `Core\Locale.lua`;
   - die Stellen ohne `L`, die `E.brand` lesen (`git grep -n 'E\.brand' -- EldoUI`): Chat-Präfix, Tooltip der
     Addon-Schaltfläche und `/conui`, Schaltfläche im Spielmenü, Name unter Optionen > AddOns, Überschriften der
     Tastenbelegung, Titel im Auktionshaus, Mover-Tooltip, Info-Leiste und ihre Blöcke für andere Addons, DBM-
     und RestedXP-Anzeige. Ein Merge-Konflikt dort heißt: EldoUIs Zeile nehmen, den Namen wieder ersetzen;
   - Namen, die außerhalb von EldoUI gespeichert sind, bleiben bei EldoUIs Wortlaut (`E:UpstreamText`): die
     Details- und BigWigs-Profile „EldoUI - <Layout>“;
   - Texte über EldoUI selbst (Meldungen an EldoUIs Autoren, der Dank an Mitwirkende) behalten den Namen:
     `UPSTREAM_KEYS` in `Core/Brand.lua`;
   - Icon und Logo (`EldoIcon.tga`, `EldoLogo.tga`): Bringt ein Release sie neu mit, `python3
     tools/brand/gen_logo.py` laufen lassen; der Name des gemeinsamen Profils (`PROFILE` in `Core/Installer.lua`);
   - README und `docs/`: Der Name ist dort im Fließtext ersetzt, Merges von `upstream/main` kollidieren in diesen
     Zeilen. EldoUIs Fassung nehmen und den Namen wieder ersetzen;
   - neue Texte ohne `L`, die „EldoUI“ zeigen: `git grep -n '"[^"]*EldoUI[ .:"]' -- EldoUI | grep -v 'L\["'`.

## Versionswächter

`watch_versions.py` liest einmal am Tag drei Quellen:

| Quelle | Woher | Meldet |
|---|---|---|
| WoW: Forever live | Blizzards öffentlicher Versionsserver, Produkt `wowf` (`1.60.1.70938` = Interface 16001) | Patch mit höherer Interface-Nummer als die .toc-Dateien |
| Test-Client | Produkt `wow_classic_beta`, nur solange dort ein 1.x-Build läuft | der nächste Patch, meist Tage bis Wochen vor dem Live-Gang |
| EldoUI | neuestes Release von github.com/Eldodeldo/EldoUI | Version neuer als `X-EldoUI-Base` in `EldoUI/EldoUI.toc`, nur zur Information (siehe unten) |

Für jede Neuigkeit legt er genau ein Issue mit dem Label **Versions-Check** an. Ein geschlossenes Issue wird nicht
wieder geöffnet. Gibt es nichts Neues, endet der Lauf still und grün, mit dem aktuellen Stand in der Zusammenfassung.
Ist eine Quelle nicht erreichbar oder sind Issues im Repo abgeschaltet, wird der Lauf rot, und GitHub schickt
die übliche Fehler-Mail.

Ein EldoUI-Release übernimmt conUI nicht (Stufe 4, siehe „Neue EldoUI-Version übernehmen“). Neu ist ein Release,
wenn es neuer ist als das EldoUI-Release, auf dem conUI beruht (`X-EldoUI-Base`), nicht als conUIs eigene Version
(siehe Release). Das Issue dazu ist zum Lesen: In den Release-Notizen nach Fehlerbehebungen und Anpassungen an
WoW: Forever suchen, die conUI auch braucht. Was davon gewünscht ist, von Hand als eigene Änderung umsetzen, dann
das Issue schließen. Was conUI schon behoben hat, steht in `review/fehler.md`. Einen neuen Patch passt conUI selbst
an: das Issue des Forever-Wächters zum Build lesen, `## Interface:` in den .toc-Dateien anheben, im Spiel prüfen.

Grenzen:

- Die Interface-Nummer sagt nur, dass die .toc hinterher ist. Ob alle Teile mit dem Patch noch laufen, zeigt erst
  das Spiel. Was der Build ändert und was davon conUI benutzt, nennt das Issue des Forever-Wächters.
- Geplante Workflows laufen nur aus dem Standard-Branch (`main`). In einem öffentlichen Repo schaltet GitHub sie
  nach 60 Tagen ohne Aktivität ab; ein Klick unter Actions schaltet sie wieder ein.

Lokal, ohne Issues: `python3 tools/ci/watch_versions.py`

## Forever-Wächter

Im selben Lauf vergleicht `tools/forever/watch_forever.py` jeden neuen Forever-Build mit dem davor, auch wenn die
Interface-Nummer gleich bleibt: Clienttabellen (Items, Quests, Zauber …), Blizzards API-Dokumentation und
Interface-Code, jeweils gegen das, was conUIs Code und Daten benutzen. Ein Issue mit dem Label **Forever-Build** je
Build. Quelle ist wago.tools. Ändert ein Build eine Tabelle, aus der `tools/forever/generate.py` Daten erzeugt,
lässt der Wächter die Generatoren laufen; würden sich Dateien ändern, nennt das Issue sie und den Befehl, der sie
neu schreibt. Einzelheiten, Legende und Grenzen: [tools/forever/README.md](../forever/README.md).

## Journal-Meldungen

„Report new content“ im Journal führt zu conUIs Formular **Journal data**. `journal.yml` liest den Block
(`tools/journal/journal_intake.py`) und antwortet mit einem Kommentar: was drin steht und was conUIs Daten noch
nicht kennen. Fehlt etwas, bekommt das Issue `needs-info`. Daten macht daraus noch niemand automatisch.
Einzelheiten: [tools/journal/README.md](../journal/README.md).
