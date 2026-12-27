# Verbesserungen und fehlende Features

Pfade relativ zum Repo. Aufwand: klein / mittel / groß.

**Rahmen:** WoW: Forever wendet die Addon-Regeln von Midnight an (`docs/PLUGINS.md:14`). Viele Kampfwerte
sind im Kampf geheim, und ein Kampflog gibt es für Addons nicht. Ein eigenes Damage-Meter, ein eigener
Boss-Mod oder Nameplate-Scripting wie in Plater sind deshalb nicht machbar.

## Übersicht

| Nr. | Kurz | Aufwand | Status | Commit |
|---|---|---|---|---|
| A1 | Deutsches Sprachpaket `EldoUI_Locale_deDE` | groß | umgesetzt | `7deb15e` … `37a75bf` |
| A2 | Texte außerhalb der dänischen Liste ins deutsche Paket (`Fork.lua`) | klein–mittel | umgesetzt | `6e7bdf4`, `bc5f0aa` |
| B1 | Gruppensuche-Board aus dem Chat (`EldoUI_GroupBoard`) | mittel | umgesetzt | `6fa6000`, `62ae50d` |
| B2 | Castbars an Party-/Raid-Frames | mittel | umgesetzt | `0192bd9` |
| B3 | DKP-/EPGP-Stände anzeigen | klein–mittel | umgesetzt | `66b7bee`, `2101fcd` |
| B4 | Weltbuff-Tracker (Forever hat Weltbuffs, laut Nutzer) | mittel | umgesetzt | `2b77920`, `ed1b99c` |
| B5 | Leiste mit allen benutzbaren Questgegenständen aus den Taschen (Wunsch des Nutzers) | mittel | umgesetzt | `597197f`, `c64271e`, `bbc944e` |
| B6 | Signal, wenn Essen und Trinken fertig sind (Wunsch des Nutzers) | klein | umgesetzt | `7213a3d`, `f90e7f1` |
| B7 | Taschen fast voll: früher Hinweis und Liste „Platz schaffen“ | klein–mittel | umgesetzt | `86fba91`, `fc8f1ee` |
| B8 | Quest-EP hinter jedem Titel im Questlog (Wunsch des Nutzers) | klein | umgesetzt | `7213a3d`, `f90e7f1` |
| B9 | „Wer fehlt?“ für Gruppe und Raid (Herbeirufen) | mittel | abwarten | |
| B10 | Wowhead-Links in der Spielsprache (Wunsch des Nutzers) | klein | umgesetzt | `7213a3d` |
| B11 | Absitzen und Aufstehen bei Fehlermeldung (einschaltbar) | klein | offen | |
| B12 | Ausrüstungsset nach dem Kampf anlegen (einschaltbar) | klein | umgesetzt | `9cdd6aa`, `dd84be6` |
| B13 | Muscheln von selbst öffnen, gewählte Beute liegen lassen („Nie plündern“) (Wunsch des Nutzers) | mittel | umgesetzt, im Spiel ungetestet | |
| C1 | Masque auch für Auren, Combat HUD, ConsumableBar, Totems, Quickdraw | klein–mittel | teilweise | `5753197`, `575bafc` |
| C2 | Info-Bar stellt ihre Blöcke als LDB-Objekte bereit | klein | umgesetzt | `98cb929` |
| C3 | Doku veraltet: README, CHANGELOG, CONTRIBUTING | klein | umgesetzt | `7781b25` |
| C4 | Versionsgrenzen bei Integrationen (Ace3-Skins bis AceGUI-Minor 41) | – | Daueraufgabe | |
| C5 | Combat Text: Stil „Kräftig“ (Wunsch des Nutzers, Entwurf gewählt) | mittel | umgesetzt | `d83f389` |
| C6 | RestedXP im deutschen Client: Zielnamen, Guide-Kette, Gruppennamen (Wunsch des Nutzers) | mittel | umgesetzt | `befb8ab` |
| C7 | Leisten-Schnappschüsse sichern auch, welche Aktionsleisten an sind (Forever-Hotfix 13.11.) | klein | umgesetzt | `95002b5` |
| C8 | Kampfsimulation: Richturteil würfelt als Fernkampfangriff (Forever-Hotfix 11.11.) | klein | umgesetzt (seit 0.7.3000 von EldoUI) | `95002b5`, `c323ceb` |
| C9 | RestedXP: Schrittliste per Klick ein- und ausklappen, Knopf im Knopfsammler der Minikarte (Wunsch des Nutzers) | klein–mittel | umgesetzt | `7f2a0a8`, `c944dc7`, `8b4d37d` |
| C10 | RestedXP: Schrift, Pfeil und Fenster mit einem Klick passend zu EldoUIs Textgröße (Wunsch des Nutzers) | klein | umgesetzt | `9df8a1d`, `fe372f7` |
| C11 | RestedXP: Pfeil auf den Pfeil-Platz des Layouts, aktive Gegenstände und Ziele neben den Guide (Wunsch des Nutzers) | mittel | umgesetzt | `4a50a5d`, `9df8a1d`, `d25ae5e`, `fe372f7` |
| C12 | Tooltip verschieben: Verschiebefeld im Kampfmodus, der Tooltip wächst vom Rand weg (Wunsch des Nutzers) | klein | umgesetzt | `853eb7e`, `0e18af3` |
| C13 | Einheitenrahmen: klare Kanten, helle Leistenkanten, Leistentextur „Clean“, dunkle Leisten (Wunsch des Nutzers) | mittel | umgesetzt, im Spiel ungetestet | |
| C14 | Loot Guide: Tooltip-Zeile „Reagenz für“, wofür ein Handwerksmaterial ist (Wunsch des Nutzers) | klein–mittel | umgesetzt, im Spiel ungetestet; am 03.12.2026 entfernt und am selben Tag wiederhergestellt (EldoUIs eigener Abschnitt braucht das Modul Alts, beim Nutzer aus) | `dbf743e`, Entfernung `4f24ace` zurückgenommen |
| C15 | Gruppenquests: Panel im Kampf ausblenden, an und aus über einen Minimap-Knopf (Wunsch des Nutzers) | klein | umgesetzt, im Spiel teilweise geprüft | |
| C16 | ForeverLFG: Flüstertexte abwechselnd formuliert, auf Deutsch oder Englisch je nach Empfänger (Wunsch des Nutzers) | mittel | umgesetzt, im Spiel ungetestet | |
| D1 | Upstream-Updates: Releases unverändert importieren, Eigenes als Plugin | klein | umgesetzt | `c77d98e`, `8b8f957`, `c323ceb`, `775b23d`, `f9c0fc9`, `8f839e4` |
| D2 | CI: Syntax, luacheck, TOC, Tests, Release-ZIP | klein–mittel | umgesetzt | `9eb8305` |
| D3 | Version und Fehler-Links des Forks | klein | umgesetzt | `260d193` |
| D4 | Offline-Test-Harness: API-Stubs, Dateien in TOC-Reihenfolge laden | mittel | umgesetzt | `fb8c242` … `141e84d` |
| E1 | Module erst bei Bedarf laden | groß | abwarten | |
| E2 | Profiling pro Modul (`/eui perf`) | mittel | umgesetzt | `cc64a52` |
| E3 | Combat Text setzt pro Frame Punkt, Skalierung, Alpha jeder Zeile | klein | umgesetzt | `d83f389` |
| E4 | Infoleiste: Speicher-Block hält das Spiel alle 30 s an (mit `/eui perf` gefunden) | klein | umgesetzt | `4c6cf53` |

**Reihenfolge der offenen Punkte** (für „nächster offener Punkt“): B11, C1 (Rest), E1.
**Stand 03.12.2026 (EldoUI 0.7.4003):** EldoUI bringt vier Funktionen, die sich mit Punkten hier überschneiden.
Behoben hat EldoUI damit nichts, was der Fork behoben hatte (das steht in `review/fehler.md`); es sind Funktionen.
- B1: EldoUIs Modul Social hat jetzt eine eigene „Gruppen-Pinnwand“ (`Modules/Social/GroupBoard.lua`, Standard:
  aus): Gruppeneinträge aus öffentlichen Chats nach Aktivität, Stufe und Rolle, Filter über Spielernotizen, ein
  Signal bei neuen Treffern. Das Plugin `EldoUI_GroupBoard` bleibt; beide nutzen auf Deutsch denselben Namen.
- B4: EldoUIs Aura Groups haben ein Beispiel „World Buffs“ mit den Weltbuff-IDs von Forever. Das Fork-Modul kann
  mehr (Infoleiste, Warnung, Gruppe, Spalte im Bereitschaftsbericht) und kennt diese IDs jetzt auch (`ed1b99c`).
- B9: EldoUIs Raid Tools zeigen Mitglieder an anderen bekannten Orten und heben Beschwörungsanfragen hervor (mit
  Liste, `/eui summon`). Das deckt den Kern von B9 ab; vor einer eigenen Umsetzung erst EldoUIs Liste ansehen.
- C14: EldoUIs Modul Alts (Characters) hat einen Tooltip-Abschnitt „Reagent for“ (`reagentFor`, Standard: mit
  Umschalt): Zahl der Rezepte, je Beruf Eurer gespeicherten Charaktere, „Andere Berufe“ und bis zu fünf Rezepte,
  mit denen ein Charakter noch Fertigkeit gewinnt. Mit C14 standen mit Umschalt zwei „Reagenz für“-Blöcke im
  Tooltip, sobald Alts an war. Der Nutzer wollte das nicht doppelt, und C14 wurde entfernt (`4f24ace`). Im Spiel zeigte danach aber
  keine Handwerksware mehr Rezepte: EldoUIs Abschnitt gehört zum Modul Alts, und das ist ab Werk aus, auch beim
  Nutzer. Auf seine Meldung (03.12.2026) ist C14 wieder da. Der Nutzer hat sich danach EldoUIs Fenster Alts
  angesehen und findet C14 besser. Deshalb hat C14 jetzt Vorrang: Zeigt C14 im Tooltip etwas, bleibt EldoUIs
  Abschnitt leer. Zwei Blöcke gibt es so nie. EldoUIs Block erscheint nur noch, wo C14 nichts zeigt (C14 auf der
  Seite Tooltip auf „Nie“, oder Schurkengifte für andere Klassen).
**Stand 16.11.2026:** B5 bis B12 kommen aus einer Suche nach QoL-Lücken (Abschnitt B, „QoL-Vorschläge“). Der Nutzer
hat B6, B8 und B10 gewählt. B9 wartet, bis er Stufe 60 erreicht und Gruppeninhalte spielt (seine Auskunft). Bei B11
erst im Spiel prüfen, ob Forever schon von selbst absitzt. B6 und B8 sind neue Dateien in der `EldoUI.toc`: Nach dem
Kopieren das Spiel ganz neu starten, denn `/reload` liest die Dateiliste nicht neu (wie bei C6). Ohne Neustart fehlen
nur die beiden Funktionen, Fehler gibt es keine, weil nichts in `QoL.lua` sie aufruft.
Danach wählte der Nutzer B5. Auch B5 ist eine neue Datei in der TOC, dazu kommen neue Einträge in `Bindings.xml`:
wieder das Spiel ganz neu starten. Die zwei offenen Fragen zu B8 (eigene EP je Quest, Häkchen) prüft der Nutzer am
Abend des 16.11. im Spiel. Nach dem Merge von B5 (PR #31) ging es mit dem nächsten offenen Punkt weiter, B7. Auch B7 ist
eine neue Datei in der TOC (`Modules/QoL/BagSpace.lua`): wieder ganz neu starten. Nach dem Merge von B7 (PR #33) wählte
der Nutzer B12. B11 bleibt offen; dort muss vorher ein Spieltest klären, ob Forever von selbst absitzt. B12 ändert nur
eine vorhandene Datei: `/reload` reicht.
**Stand 14.11.2026:** Was offline ging, ist erledigt. C1 (Rest) und E3 gehen wir gemeinsam an, sobald jemand im Spiel
testen kann (Absprache mit dem Nutzer). Der Rest von C1 (Auren, Combat HUD) braucht einen Test mit Masque. E3 ändert
das Zeichnen von Combat Text, das sieht man nur im Spiel. E1 plant Upstream (`EldoUI/Core/Modules.lua:252`), und
ein eigener Umbau gäbe bei jedem Upstream-Update große Konflikte (D1). Neue Texte brauchen seit A2 eine deutsche
Übersetzung in `EldoUI_Locale_deDE/Fork.lua`, sonst schlägt die CI fehl (bei `L["…"]`-Texten). Dazu kommen die
Spieltests aller umgesetzten Punkte (jeweils unter „Im Spiel prüfen“).

## Top-Empfehlungen

| # | Was | Aufwand |
|---|---|---|
| 1 | Arbeitsweise für Upstream-Updates: Releases unverändert importieren, eigene Features als Plugin | klein |
| 2 | CI: Syntaxcheck, luacheck mit `.luacheckrc`, TOC-Check, Release-ZIP (umgesetzt, siehe D2) | klein–mittel |
| 3 | Deutsches Sprachpaket `EldoUI_Locale_deDE` | Struktur klein, Inhalt groß |
| 4 | Versionscheck und Fehler-Links an den Fork anpassen (umgesetzt, siehe D3) | klein |
| 5 | Erstes eigenes Feature: Gruppensuche-Board aus dem LFG-Chat (umgesetzt: `EldoUI_GroupBoard`) | mittel |

## A – Deutsche Übersetzung

> **Umgesetzt:** `EldoUI_Locale_deDE` ist vollständig (20.827 von 20.827 Texten; seit EldoUI 0.7.3001 wieder
> vollständig mit 21.525, seit 0.7.3005 mit 21.557, seit 0.7.3100 mit 21.664, seit 0.7.4001 mit 21.610, siehe
> D1), Anrede „Ihr/Euch“, Begriffe des deutschen Clients. Werkzeuge, Prüfungen und Glossar: `tools/locale/`
> (`deDE.py status|check|xref`).
> Im Code: deutsches Datumsformat (`Core/Dates.lua`) und `E:InSentence` für Wörter, die in Sätze eingesetzt
> werden.
> Nicht geprüft am deutschen Client sind Zauber-, Gegenstands- und Gebietsnamen, die die Übersetzer aus dem
> Gedächtnis gesetzt haben. Die Analyse unten ist der Stand vor der Umsetzung.

**A2 – Texte außerhalb der dänischen Liste (umgesetzt):**
- Problem: Das Paket übernimmt die Schlüssel aus EldoUIs dänischem Paket, und `deDE.py check` lehnte alles andere
  ab. Texte, die der Fork neu geschrieben hat (F01, F03, F04, F07, C2), erschienen deshalb im deutschen Spiel
  englisch. Dasselbe galt für einige Texte von EldoUI selbst, die im dänischen Paket fehlen.
- Neu: `EldoUI_Locale_deDE/Fork.lua`, als letzte Datei geladen. `E:RegisterLocale` führt Tabellen derselben
  Sprache zusammen. Sie enthält 23 Texte:
  - die 11 des Forks;
  - 6 `L["…"]`-Texte von EldoUI: Prüfung von Profilnamen, „Profil … hat ausgeschaltet“, die Zeile beim Login;
  - 6 Texte, die EldoUI erst beim Anzeigen übersetzt (`-- no-L (translated where shown)`): drei
    Selbstgefunden-Hinweise und drei Finder-Einträge.
- `tools/locale/deDE.py`:
  - `check`: Jeder Schlüssel in `Fork.lua` muss ein String im Code sein und darf kein dänischer Schlüssel sein.
    Es gelten dieselben Platzhalter-Regeln wie überall.
  - Neu in `check`: Jeder `L["…"]`-Schlüssel im Code braucht eine deutsche Übersetzung, in einer der beiden
    Listen. Ein neuer Text ohne Übersetzung lässt die CI also fehlschlagen.
  - `apply` legt Schlüssel, die keine dänischen sind, aber im Code stehen, in `Fork.lua` ab. `build` und `xref`
    beziehen sie ein, `status` zählt sie.
  - Lua-Escapes werden als Bytes gelesen: `"\226\128\147"` ist ein Gedankenstrich. Bisher zerfiel er in drei
    falsche Zeichen, und die Fundstellen für Übersetzer stimmten bei solchen Texten nicht.
- Nicht automatisch geprüft: Texte, die erst beim Anzeigen übersetzt werden, also Beschriftungen und
  Beschreibungen in Optionstabellen und `no-L`-Zeilen. Eine Suche danach findet zu viel anderes (Bezeichner,
  Icon-Pfade, Diagnose-Ausgaben). Solche Texte kommen von Hand per `apply` dazu. `tools/ci/README.md` beschreibt
  den Ablauf.
- Test: `tools/locale/test_fork.py` (läuft in `tools/ci/check_all.sh tests`, 17 Prüfungen). Er baut ein
  Mini-Repository und lässt `check` und `apply` von `deDE.py` darauf laufen, mit dem echten `dump.lua`:
  - Ein Text ohne Übersetzung, ein Schlüssel in `Fork.lua`, den der Code nicht benutzt, und ein dänischer
    Schlüssel in `Fork.lua` lassen `check` fehlschlagen.
  - Nach `apply` steht der neue Text in `Fork.lua`, und `check` ist grün.
- Im Spiel prüfen, mit Deutsch unter General › EldoUI language:
  - Wie beim Test zu F07: `/eui exportlua chat`, im Text `["version"]` des Schemas auf 99 setzen, mit
    `/eui import` einfügen. Erwartung: „der String stammt aus einem neueren EldoUI …“.
  - Info Bar › Datentexte: Die Zeile „Datentext 1 für andere Addons“ ist deutsch, wenn Titan Panel o. Ä. geladen
    ist; sonst der deutsche Hinweis.
  - Beim Login (wenn die Begrüßung an ist): „v… geladen. Gebt /eui ein, um die Optionen zu öffnen.“
- Im Spiel geprüft (15.11.2026), deutscher Client: Die Meldung „… stammt aus einem neueren EldoUI …“ kommt auf
  Deutsch. Zur Begrüßung keine Abweichung gemeldet. Die Zeile für andere Addons in der Info Bar ist nicht geprüft
  (kein Titan Panel geladen).

**Locale-System** (`EldoUI/Core/Locale.lua`):
- Der englische Text ist der Schlüssel. Fehlt eine Übersetzung, erscheint Englisch (Metatable, `:101`).
- Sprachpakete melden sich mit `E:RegisterLocale(code, tabelle)` an (`:124`) und werden als eigenes Addon
  `EldoUI_Locale_<code>` per LoadOnDemand nur für die gewählte Sprache geladen (`:156`, `:230`).
- `deDE` hat schon Name, Flagge und Pluralregeln (`:56`, `:390`).
- Ein Tracker für fehlende Texte ist eingebaut: `/eui locale track`, `/eui locale missing` (`:547`).

**Umfang:**
- Das dänische Paket hat 20.827 Strings (Core 4.008, Module A–L 7.819, Module M–Z 5.814, LootGuide 3.186).
- 3.404 davon gibt es schon auf Deutsch in `EldoUI/Modules/LootGuide/Locale/deDE.lua`.
- Offen: 17.423 Strings, etwa 141.000 englische Wörter. Von Hand grob 2–3 Personenmonate; mit maschineller
  Vorübersetzung und Glossar etwa 2–4 Wochen Korrektur. Modulweise Auslieferung ist möglich.

**Nötige Anpassungen:**
- Paketstruktur von `EldoUI_Locale_daDK` übernehmen (TOC mit `## X-EldoUI-Locale: deDE`, `## LoadOnDemand: 1`).
- `EldoUI/Modules/LootGuide/Locale/deDE.lua:7` lädt nur auf einem deutschen Client → Kopie ohne diese Sperre ins Paket.
- `EldoUI/Core/Dates.lua:50`: `DAY_FIRST` um `deDE` ergänzen („14. Oktober“).
- Deutsch ist etwa 20 % länger als Englisch (Dänisch 6 %). Mindestens 21 Buttons mit fester Breite prüfen,
  z. B. `EldoUI/Modules/Chat/Messages.lua:1094` („Close“, 44 px).
- Schriften: alle Fonts in `EldoUI/Media/Fonts` enthalten äöüß – kein Handlungsbedarf.
- Nur englisch, nicht über das Locale-System: Story-Generator, Eldostar-Guides, Wortspiele, Trivia.
- Upstream-Werkzeuge für Locales (`tools/locale_keys.py` usw.) wurden nie veröffentlicht. Für den Fork braucht es
  einen eigenen Extraktor, einen Platzhalter-Check (`%s`, `%d`, `|c…|r`) und eine Pseudo-Locale mit +30 % Länge.

## B – Fehlende Features (per Codesuche geprüft)

> **Gruppensuche-Board umgesetzt** als Plugin `EldoUI_GroupBoard` („Gruppen-Pinnwand“, nach D1 über die öffentliche
> Plugin-API, nichts in `EldoUI/` geändert). Liest LFM/LFG-Beiträge aus SucheNachGruppe, Allgemein, Handel (aus)
> und Kanälen nach Name („World, Welt“), erkennt Orte (klassisch EN/DE mit Kürzeln, Forever-Dungeons, Dungeonliste
> des Clients), Rollen und Anzahl; Fenster mit Filter-Chips, Suche, Flüstern/Einladen per Klick; Infoleisten-Block,
> `/eui board`, Finder, Hinweis (aus). Deutsche Texte im Plugin. Offline geprüft (`tools/groupboard/`), **im Spiel
> nicht getestet**. Ordnername mit `EldoUI_`-Präfix wie das deutsche Paket: Fehler landen so im EldoUI-Fehlerlog;
> `docs/PLUGINS.md` reserviert das Präfix eigentlich für EldoUIs eigene Modul-Addons. Details:
> `EldoUI_GroupBoard/README.md`.
> Eine unabhängige Prüfung fand keine falschen Aufrufe der EldoUI- und WoW-API, aber Parser-Lücken: Alltagschat
> mit „need“/„sucht“ als Gruppe, „LF 2M“ übersehen, „summons ready“ verworfen, „DM w/ tank“ als Düsterbruch West,
> Flügel aus der Dungeonliste doppelt. Alle eingearbeitet und als Testzeilen in `tools/groupboard/` festgehalten.

| Feature | Beleg (Suche) | Aufwand |
|---|---|---|
| Gruppensuche-Board aus LFG-/World-Chat | `LFM\|LF[0-9]M\|bulletin`: nur Chat-Tab und eine LF2M-Zeile | mittel |
| Castbars an Party-/Raid-Frames | `UNIT_SPELLCAST\|UnitCastingInfo` in GroupFrames: 0 Treffer | mittel |
| DKP-/EPGP-Stände anzeigen | `EPGP\|DKP`: 0 Treffer (nur softres, TMB, GDKP) | klein–mittel |
| Weltbuff-Tracker (falls Forever Weltbuffs hat) | `songflower\|dragonslayer\|world buff`: 0 Treffer | mittel |

**B4 – Weltbuff-Tracker (umgesetzt):**
- Forever hat Weltbuffs (Auskunft des Nutzers, 14.11.2026). Neu: Modul „World Buffs“ (`Modules/WorldBuffs.lua`,
  Kategorie Gruppe, standardmäßig an).
- Info-Bar-Block „World buffs“: Anzahl der eigenen Weltbuffs und die kürzeste Restzeit. Der Tooltip zeigt jeden
  einzeln mit Zeit, in einer Gruppe außerhalb des Kampfs auch, wie viele jedes Mitglied hat.
- Warnung: eine lokale Chatzeile, wenn ein eigener Weltbuff nur noch wenige Minuten hat. Standard 5 Minuten, einmal
  pro Buff, nie im Kampf (dann gleich danach), nie gesendet.
- Bereitschaftsbericht: eine Spalte „World buffs“ mit der Anzahl je Mitglied. Standardmäßig aus, über
  `ReadyReport:AddColumn`.
- Welche Buffs: die der klassischen Welt, also Drachentöter (22888), Segen des Kriegshäuptlings (16609), Geist von
  Zandalar (24425), Liedblumen-Serenade (15366), Sayges dunkles Schicksal (8 IDs), die drei Düsterbruch-Tribute.
  Eine Aura zählt über die Spell-ID **oder** über den Namen, den der Client für eine dieser IDs liefert. Andere IDs
  desselben Buffs in Forever und jede Sprache passen damit auch.
- Regeln: Auren über `C_UnitAuras` in pcall. Andere Mitglieder werden nur außerhalb des Kampfs gelesen. Geheime
  Auren, Namen und Zeiten bleiben weg und werden nie verglichen.
- Deutsch: „Weltbuffs“. Das Glossar erlaubt die Kurzform „Buffs“, wo Platz knapp ist, und so heißt es unter
  deutschen Spielern.
- Test: `tools/worldbuffs/test_world_buffs.lua` (läuft in `tools/ci/check_all.sh tests`, 39 Prüfungen). Der
  Offline-Start (D4) lädt das Modul mit.
- Risiko: Die Spell-IDs stammen aus Classic. Hat Forever für einen Weltbuff eine andere ID **und** einen anderen
  Namen, wird er nicht erkannt. Das zeigt erst der Test im Spiel; dann gehört die ID in `M.BUFFS`.
- Im Spiel prüfen:
  - Info-Bar-Block „World buffs“ einem Platz zuweisen und einen Weltbuff holen (z. B. Liedblume oder
    Dunkelmond-Jahrmarkt). Erwartung: Anzahl und Restzeit; im Tooltip Name und Zeit.
  - Mit einem Buff kurz vor dem Ende: die Chatzeile „… läuft in … aus.“ kommt einmal.
  - In einer Gruppe den Tooltip öffnen: die Mitglieder mit ihrer Anzahl. Im Kampf steht dort der Hinweis.
  - Optionen › World Buffs › „Column in the Ready Check Report“ an, dann einen Bereitschaftscheck: Spalte mit
    der Anzahl je Mitglied.
  - Danach `/eui errors`: keine Lua-Fehler.

**B2 – Castbars an Party-/Raid-Frames (umgesetzt):**
- Neu: `Modules/GroupFrames/Cast.lua`. Eine schmale Leiste am unteren Rand des Rahmens zeigt, was das Mitglied
  zaubert. Zauber füllen sie, kanalisierte Zauber leeren sie, grau, wenn sich der Zauber nicht unterbrechen lässt.
- Einstellungen je Abschnitt (Gruppe, die Raid-Größen, Main Tanks) bei den Leisten: „Cast bar“, Höhe (2–16 px) und
  „Spell name on the cast bar“. Der Name erscheint ab 8 px. Standardmäßig aus; solange kein Abschnitt sie an hat,
  hört nichts auf das Spiel.
- So liest es das Spiel:
  - Ein Frame hört die `UNIT_SPELLCAST_*`-Events für Euch, party1–4 und raid1–40.
  - Welche Rahmen welche Unit zeigen, steht in einem Index. `SetUnit` in `GroupFrames.lua` meldet jeden
    Unit-Wechsel (eine Zeile dort). So wandert die Leiste bei einer Roster-Änderung im Kampf mit.
  - Jedes Event liest den Zauber neu (`UnitCastingInfo`, dann `UnitChannelInfo`). Ein gescheiterter Versuch eines
    anderen Zaubers lässt die Leiste stehen, ein Ende versteckt sie.
- Geheime Werte (wie bei F11):
  - Mit dem Dauer-Objekt des Spiels (`UnitCastingDuration`) lässt der Client die Leiste selbst laufen
    (`SetTimerDuration`). Geheime Zeiten sind dann kein Problem.
  - Das Grau für ein geheimes „nicht unterbrechbar“ wählt `C_CurveUtil.EvaluateColorFromBoolean`.
  - Ohne Dauer-Objekt läuft die Leiste über klare Start- und Endzeiten am gemeinsamen Ticker. Sind die geheim,
    bleibt sie aus. Nichts Geheimes wird getestet, verglichen oder gerechnet.
- Nicht dabei: Begleiter und die Ziele der Main Tanks, denn ihre Units bekommen keine eigenen Zauber-Events.
- Test: `tools/groupframes/test_cast.lua` (läuft in `tools/ci/check_all.sh tests`, 35 Prüfungen). Er lädt
  `Cast.lua` ganz, mit nachgebauten Zauber-APIs. Geheime Werte scheitern dort bei jedem Vergleich und jeder
  Rechnung, wie im Spiel. Der Offline-Start (D4) lädt die Datei mit und schaltet das Modul an und aus.
- Im Spiel prüfen, vor allem in einer Instanz und im Kampf, wo Werte geheim sein können:
  - Party › Leisten › „Cast bar“ an. Ein Gruppenmitglied zaubert: Die Leiste füllt sich, beim kanalisierten Zauber
    leert sie sich.
  - In einem Dungeon im Kampf: Die Leisten laufen weiter, auch wenn das Spiel Zeiten geheim hält. Grau erscheint
    nur bei Zaubern, die sich nicht unterbrechen lassen (bei Spielern selten).
  - Raid: Jemand verlässt im Kampf den Raid, während andere zaubern. Die Leisten sitzen danach am richtigen Rahmen.
  - Höhe 10 und „Spell name“ an: Der Name steht auf der Leiste.
  - Danach `/eui errors`: keine Lua-Fehler, auch nicht im Kampf.

**B3 – DKP-/EPGP-Stände (umgesetzt):**
- Datenquelle: Gilden mit DKP oder EPGP führen den Stand jedes Mitglieds in den Notizen des Gildenrosters,
  geschrieben vom DKP-/EPGP-Addon oder von einem Offizier. Neu: `Modules/RaidLoot/Points.lua` liest sie, nur
  lesend.
- Anzeige:
  - hinter jedem Namen in den SR- und TMB-Zeilen (Gegenstands-Tooltips, Würfelfenster);
  - im Tooltip von Gildenmitgliedern (Tooltip-Abschnitt „Guild points (DKP and EPGP)“);
  - im Info-Bar-Block „Guild points“: der eigene Stand; im Tooltip die Gruppe, ohne Gruppe die besten 15 der
    Gilde.
- Datenschutz: Der Chat-Beitrag mit den Reservierungen enthält die Stände nie, denn Offiziersnotizen sind für
  Offiziere.
- Formate:
  - EPGP „EP,GP“, wie EPGP und CEPGP es schreiben. Die Priorität ist EP / (GP + Basis-GP); das Basis-GP stammt aus
    der Gildeninfo (`@BASE_GP:n`, die Zeile des EPGP-Addons), sonst 0. Twinks, deren Notiz der Name des Mains ist
    (EPGPs Twink-Regel), zeigen den Stand des Mains.
  - DKP: „Net:350“ (QDKP), „DKP: 350“, „350 DKP“. Mit der Einstellung „DKP“ zählt auch eine bloße Zahl.
  - „Automatisch“ (Standard) nimmt nie eine bloße Zahl, weil eine Notiz für alles Mögliche eine Zahl enthalten
    kann.
- Notiz: Standard ist die Offiziersnotiz, gelesen nur, wenn das Spiel sie zeigt. Wahlweise die öffentliche Notiz
  oder beide. Die Optionen stehen auf der Raid-Loot-Seite vor „Posting“.
- Neu gelesen wird bei `GUILD_ROSTER_UPDATE`. Neu gezeichnet wird nur, wenn sich ein Stand geändert hat.
- Im Spiel gefunden (15.11.2026): WoW: Forever blockiert `GetGuildInfoText` im Kampf. Im Fehlerlog stand 10-mal
  „Blocked: EldoUI tried to call the protected function UNKNOWN()“ aus `Points.lua:179`, in Westfall im Kampf.
  Das Roster meldet sich auch im Kampf. Seitdem liest das Modul im Kampf nichts. Roster und Stände holt es direkt
  nach dem Kampf (`PLAYER_REGEN_ENABLED`), auch wenn das Modul im Kampf angeht.
- Nicht umgesetzt: Daten aus den Saved Variables anderer DKP-Addons (z. B. MonolithDKP) lassen sich nicht lesen.
  Nur was in den Notizen steht, zählt.
- Zwei neue WoW-API-Namen in `tools/ci/globals.lua`: `GetGuildInfoText`, `UnitIsInMyGuild`.
- Test: `tools/raidloot/test_points.lua` (läuft in `tools/ci/check_all.sh tests`, 78 Prüfungen). Er lädt
  `Points.lua` ganz und die Zeilenbauer aus `RaidLoot/Core.lua`, mit nachgebautem Roster, Einheiten und Info-Bar.
  Im Kampf zählt er jeden Aufruf einer Gildenfunktion als Fehler.
- Im Spiel prüfen, in einer Gilde mit EPGP- oder DKP-Notizen:
  - Maus über ein Gildenmitglied: Zeile „EPGP“ oder „DKP“ mit dem Stand.
  - Info-Bar-Block „Guild points“ in einen Platz setzen: eigener Stand; der Tooltip listet die Gruppe bzw. die
    Gilde.
  - Mit importierten Soft-Reserves: Im Gegenstands-Tooltip steht hinter den Namen „[PR …]“ bzw. „[… DKP]“.
    „Post reservations“ postet ohne Stände.
  - Eine Weile kämpfen, während Gildenmitglieder sich an- und abmelden: keine Meldung „Blocked …“ mehr. Nach dem
    Kampf stimmen die Stände.
  - Danach `/eui errors`: keine Lua-Fehler.
- Im Spiel geprüft (15.11.2026): Seit dem Fix (PR #20) kein neuer „Blocked …“-Eintrag, in keiner Session bis
  Nr. 52, darunter mehrere mit Kampf. Ob sich dabei Gildenmitglieder im Kampf an- oder abgemeldet haben, ist
  nicht bekannt. Tooltip, Info-Bar-Block und Soft-Reserves sind noch nicht geprüft.

**QoL-Vorschläge (16.11.2026):** Der Nutzer fragte nach weiteren QoL-Features. Geprüft wurden alle 100 Module und
rund 45 übliche QoL-Funktionen per Codesuche. Das meiste gibt es schon: Auto-Reparatur, Grau verkaufen, „LÖSCHEN“
vorausfüllen, schnelles Plündern, Rang-Upgrades auf den Leisten, Haltbarkeit je Platz, Itemlevel in Taschen, Quest-EP
auf der EP-Leiste, Kartenaufdeckung, Screenshots bei Ereignissen, Ausrüstungssets, Fanfare-Hinweise bei vollen Taschen
und fälliger Reparatur. Übrig blieben B5 bis B12. Alle halten EldoUIs Regeln ein: Nichts handelt ohne Klick, außer es
ist eingeschaltet, und es werden keine geheimen Werte gelesen.

| Nr. | Idee | Beleg (Suche) |
|---|---|---|
| B5 | Leiste mit allen benutzbaren Questgegenständen der Taschen, per Klick oder Taste | ein Knopf, nur für die verfolgte Quest (`EldoUI/Modules/ObjectiveTracker.lua:30`) |
| B7 | Hinweis ab z. B. 3 freien Plätzen, dazu die fünf billigsten Gegenstände; ein Klick öffnet Blizzards Löschdialog | Fanfare meldet sich erst bei 0 freien Plätzen |
| B9 | Liste der Mitglieder außerhalb Eurer Zone oder Instanz, offline oder AFK; ein Klick setzt das Ziel (Hexer) | `GetRaidRosterInfo` kommt im Code nicht vor |
| B11 | Bei „beritten“ oder „Ihr müsst stehen“ (auch am Flugmeister) absitzen bzw. aufstehen | kein Modul wertet diese Fehlermeldungen aus |
| B12 | Ein Setwechsel im Kampf wird gemerkt und danach ausgeführt | heute nur eine Meldung (`EldoUI/Modules/Character.lua:2064`) |

Unsicher bei B11: Vielleicht sitzt Forever schon von selbst ab, und ob `Dismount()` ohne Klick erlaubt ist, zeigt nur
das Spiel. B12 handelt nach dem Klick, deshalb einschaltbar und standardmäßig aus.

Geprüft und verworfen:
- „Alles lernen“ beim Lehrer: EldoUI lehnt das bewusst ab, viele Käufe auf einen Klick gelten als Automatisierung
  (`EldoUI/Modules/Skins.lua:845`).
- Energie-Ticker: Die eigene Energie kann im Kampf geheim sein (`EldoUI/Modules/ClassPower.lua:16`).
- Unterbrechungs-Tracker mit Ansagen: Fremde Abklingzeiten sind geheim, und Chatzeilen schreibt EldoUI nur auf Klick.
- Herbeirufen oder Wiederbeleben automatisch annehmen: gegen die Fair-Play-Regel. Die Abfragen gibt es schon.
- Entfernung zum Ziel in Metern: Reichweiten-Abfragen sind im Kampf eingeschränkt. Das Fadenkreuz nutzt schon die
  Reichweitenprüfung des Spiels.

**B5 – Leiste mit Questgegenständen (umgesetzt):**
- Neu: Modul „Quest Item Bar“, deutsch „Questgegenstandsleiste“ (`Modules/QuestBar.lua`). Es steht in der
  Kategorie „Quality of Life“ und ist standardmäßig an.
- Jeder benutzbare Questgegenstand aus den Taschen bekommt einen Platz, höchstens 12. Ein Klick oder die Taste des
  Platzes benutzt ihn, über Blizzards sichere Aktion „item“. Ohne Klick oder Tastendruck passiert nichts.
- Welche Gegenstände, in der Reihenfolge der Taschen, jeder nur einmal:
  - Der Gegenstand, den das Questlog für eine Quest nennt (`GetQuestLogSpecialItemInfo`), solange er in der Tasche
    liegt. Bei einer Quest, die zum Abgeben bereit ist, nur wenn das Spiel ihn dafür behält
    (`showWhenComplete`) oder „Auch abgeschlossene Quests“ an ist. Sonst bleibt er weg, auch wenn er nach der
    Regel darunter passen würde, außer eine andere offene Quest nennt ihn.
  - Gegenstände, die das Spiel als Questgegenstand markiert (`GetContainerItemQuestInfo`) oder deren Klasse
    „Quest“ ist (12). Sie brauchen eine Benutzung: einen Zauber (`GetItemSpell`) oder einen Inhalt zum Öffnen
    (`hasLoot`). Reine Questbeute wie Felle bleibt weg, ebenso Tränke.
  - Gegenstände, die eine Quest beginnen, die Ihr nicht habt und nicht erledigt habt, mit dem „!“ der Taschen.
    Der Schalter „Gegenstände, die Quests beginnen“ nimmt sie heraus.
- Umschalt-Rechtsklick nimmt einen Gegenstand von der Leiste, mit einer Chatzeile. „Ausgeblendete Gegenstände
  zeigen“ holt alle zurück. Ein normaler Rechtsklick tut nichts, so wird beim Ausblenden nichts benutzt.
- Regeln:
  - Welcher Gegenstand auf welchem Platz liegt, welche Plätze zu sehen sind, Größe und Lage ändern sich nur
    außerhalb des Kampfs (`E:RunOutOfCombat`). Im Kampf behalten die Plätze ihre Gegenstände. Anzahl und
    Abklingzeit laufen weiter, ein verbrauchter Gegenstand wird grau. Am Kampfende liest die Leiste die Taschen neu.
  - Jede Antwort des Spiels läuft über `pcall`. Eine geheime Antwort zählt als „nicht da“ und wird nie verglichen.
  - Die Abklingzeit kommt aus der gemeinsamen Quelle des Kampf-Kits, wie bei der Verbrauchsgüterleiste.
  - Reichweite: rotes Symbol, wenn das Spiel „außer Reichweite“ meldet (`IsQuestLogSpecialItemInRange`). Das gibt es
    nur für die Gegenstände des Questlogs und nur, solange einer davon zu sehen ist (fünfmal pro Sekunde). Den Platz
    der Quest im Questlog liest es jedes Mal neu (`GetLogIndexForQuestID`), ebenso der Tooltip.
  - Leuchten nur für Gegenstände, die seit dem letzten Lesen in die Taschen kamen.
  - Bündel von Taschen- und Quest-Events werden einmal gelesen (0,2 s). Bringt ein Event dieselben Gegenstände,
    wird nichts neu gesetzt.
- Einstellungen: Starter, abgeschlossene Quests, „Ausgeblendete Gegenstände zeigen“, „Tasten belegen“
  (Tastenbelegungsmodus mit allen 12 Plätzen, auch wenn die Sichtbarkeitsregel die Leiste gerade versteckt), Tastentext, Größe, Abstand, vertikal, Anzahlen, Farbe außer
  Reichweite, Leuchten bei neuem Gegenstand, Masque, dazu die gemeinsamen Sichtbarkeitsregeln.
- Tastenbelegung: 12 Einträge „Questgegenstand 1 … 12“ unter „EldoUI Questgegenstandsleiste“ im Tastenbelegungsfenster
  (`Bindings.xml`). Platz 1 hält den ersten Questgegenstand in den Taschen, und so weiter.
- Mover „Questgegenstandsleiste“ unten rechts über dem Extra-Aktionsknopf, in der Gruppe „Aktionsleisten“ und im
  Kampfmodus. Gruppe und Kampfmodus gibt das Modul beim Anlegen des Movers an (`E:CreateMover`, `opts.group` und
  `opts.combat`). Die Kategorie setzt die Optionsseite in die Gruppe „Quality of Life“. So braucht es keine Einträge in
  `Movers.lua` oder `Config.lua`.
- Upstream-Dateien (D1): nur eine Zeile in `EldoUI.toc` und 12 Zeilen in `Bindings.xml`.
- Die Schaltfläche für Questgegenstand der Questverfolgung bleibt, wie sie ist. Sie hält den Gegenstand der verfolgten
  Quest auf ihrer eigenen Taste. Dieser Gegenstand steht deshalb auch auf der Leiste.
- Deutsche Texte in `EldoUI_Locale_deDE/Fork.lua` (23 Texte). „Keys“ heißt im Paket schon „Schlüssel“, deshalb
  heißt der Abschnitt „Keybinds“ („Tastenbelegungen“).
- Test: `tools/questbar/test_quest_bar.lua` (läuft in `tools/ci/check_all.sh tests`, 157 Prüfungen). Er lädt die
  Datei ganz, dazu EldoUIs echtes `Core/Safe.lua` (geheime Werte) und `Core/BagCache.lua` (Taschen). Ein sicherer
  Knopf, der im Kampf gezeigt, versteckt, verschoben oder mit einem Attribut versehen wird, zählt als blockiert, wie
  im Spiel. Geprüft werden:
  - Welche Gegenstände kommen, in welcher Reihenfolge, einer pro Gegenstand, höchstens 12.
  - Abgeschlossene Quests mit und ohne `showWhenComplete` und Schalter, Starter an und aus, erledigte und
    angenommene Quests.
  - Geheime oder fehlerhafte Antworten, die Leiste ohne Gegenstände und im Verschiebemodus.
  - Kampf: nichts blockiert, Änderungen kommen am Kampfende. Dieselben Gegenstände werden nicht neu gesetzt.
  - Ein Lesen pro Bündel von Events, Layout waagrecht und senkrecht.
  - Anzahl, Aufladungen, „!“, Tastentext, Abklingzeiten.
  - Reichweitenfarbe, auch abgeschaltet, nach einer neuen Quest im Kampf und ohne `GetLogIndexForQuestID`.
  - Leuchten nur für Neues, nicht nach „Ausgeblendete Gegenstände zeigen“, Schaltern oder spät geladenen Daten.
  - Umschalt-Rechtsklick auch im Kampf, Tasten belegen, Tooltip, Modul aus im Kampf, Masque.
  - Namen der Tastenbelegungen, Standards, Optionen.
  - Gegenprobe: Drei absichtlich eingebaute Fehler (kein Kampfschutz, keine Benutzung nötig, Reichweite trotz
    Schalter) lassen den Test fehlschlagen.
- Grenzen:
  - Gegenstände, die eine Quest braucht, die das Spiel aber weder als Questgegenstand markiert noch dem Questlog
    zuordnet, fehlen. Ein Beispiel wäre ein normales Verbrauchsgut, das man für eine Quest auf ein Ziel anwendet.
    Die Questdaten des Loot Guides kennen solche Gegenstände, würden aber auch Tränke und Stoffe bringen, die eine
    Quest nur abholt.
  - Ein Questgegenstand mit Benutzung, dessen Quest schon erledigt ist, bleibt, bis man ihn wegwirft oder ausblendet.
  - Reichweite gibt es nur für die Gegenstände des Questlogs. Für andere Gegenstände ist die Reichweitenabfrage im
    Kampf eingeschränkt.
- Im Spiel prüfen (nach einem Neustart des Spiels, siehe „Stand 16.11.2026“):
  - Mit einem benutzbaren Questgegenstand in der Tasche: Die Leiste erscheint unten rechts über dem Extra-Knopf, mit
    dem Symbol. Ein Klick benutzt ihn (z. B. auf ein Ziel oder einen Ort).
  - Ein Gegenstand, der eine Quest beginnt: Er steht mit „!“ auf der Leiste. Ein Klick öffnet das Questfenster.
  - Quest annehmen, Gegenstand plündern, Quest abgeben: Die Leiste passt sich an. Ein neuer Gegenstand leuchtet kurz.
  - Im Kampf einen Questgegenstand plündern: Er erscheint erst nach dem Kampf. Danach `/eui errors`: kein
    „Blocked …“-Eintrag.
  - Optionen › Questgegenstandsleiste › „Tasten belegen“: alle 12 Plätze sind zu sehen. Eine Taste auf Platz 1
    legen, speichern, danach benutzt die Taste den ersten Gegenstand, auch im Kampf. Dasselbe mit der
    Sichtbarkeit „Im Kampf“: Beim Belegen ist die Leiste trotzdem da.
  - Umschalt-Rechtsklick auf einen Platz: Der Gegenstand verschwindet, mit einer Chatzeile. „Ausgeblendete
    Gegenstände zeigen“ holt ihn zurück.
  - Mit einem Ziel außer Reichweite eines Questlog-Gegenstands: Das Symbol wird rot.
  - Tooltip: Bei Questlog-Gegenständen der Gegenstand mit Questbezug, sonst der Gegenstand aus der Tasche, darunter
    die Taste und der Hinweis zum Ausblenden.
  - `/eui move`: Die Leiste lässt sich unter „Aktionsleisten“ verschieben.
  - Danach `/eui errors`: keine Lua-Fehler.

**Gegenprüfung von B5 (16.11.2026, Wunsch des Nutzers):** Ein unabhängiger Prüf-Agent las den Commit `597197f` und
die EldoUI-Funktionen, die er nutzt, und ließ alle Prüfungen laufen (grün). Er fand keine Lua-Fehler, keine Änderung
an sicheren Knöpfen im Kampf, keine Benutzung ohne Klick und keine Probleme mit geheimen Werten. Die Befunde und
was daraus wurde (Korrekturen in `c64271e`, jeder Fall im Test, der gegen den alten Stand fehlschlägt):

| # | Befund | Schwere | Ergebnis |
|---|---|---|---|
| 1 | „Auch abgeschlossene Quests“ wirkungslos: Der Questlog-Gegenstand einer fertigen Quest kam über die Taschenregel (Klasse „Quest“ mit Benutzung) zurück. Der Test sah es nicht, weil sein Questlog-Gegenstand keine Questklasse hatte | mittel | behoben |
| 2 | Platz der Quest im Questlog veraltet im Kampf (neue Quest darüber, Überschrift zugeklappt): Reichweitenfarbe und Tooltip zeigten auf eine andere Quest | klein | behoben |
| 3 | „Tasten belegen“ bei einer Sichtbarkeitsregel wie „Im Kampf“: Der sichere Treiber versteckt die Leiste, nichts zum Zeigen | klein | behoben (`opts.condition`, `forceShow`) |
| 4 | Leuchten ohne neuen Gegenstand: nach „Ausgeblendete Gegenstände zeigen“ und Schaltern (bestätigt), beim Login mit spät geladenen Daten (plausibel) | klein | behoben: nur, was neu in die Taschen kam |
| 5 | Test: Einige Fälle (Modul aus, Einstellung im Kampf) laufen im Spiel so nicht, weil die Optionen und der Modulschalter bis zum Kampfende warten | klein | bleibt als Prüfung der eigenen Schutzabfragen, im Test vermerkt |

**Nachtrag zu B5 (PR #32, `bbc944e`, aus einer anderen Sitzung):** Die Knöpfe setzten ihre Aktion als `type1`. Das
liest das Spiel nur für den Linksklick ohne Umschalt, Strg oder Alt (`SecureTemplates.lua`). Eine Taste mit
Modifikator oder ein `/click` mit gehaltener Taste benutzte deshalb nichts, bei der Verbrauchsgüterleiste ebenso.
Jetzt `*type1` (Linksklick mit jedem Modifikator). Weder die eigene Prüfung noch die Gegenprüfung hatten das gesehen;
der Test von B5 bildet die Attributsuche des Spiels seither nach. Im Spiel prüfen: eine Taste mit Strg oder Umschalt
auf einen Platz der Questgegenstandsleiste legen, sie benutzt den Gegenstand.

**B7 – Hinweis bei fast vollen Taschen (umgesetzt):**
- Neu: `Modules/QoL/BagSpace.lua`, ein Teil des Moduls Quality of Life (Reiter „Sound und Sonstiges“, Abschnitt
  „Taschenplatz“), standardmäßig an.
- Sinken die freien Plätze der normalen Taschen auf die Grenze (Standard 3, einstellbar 1–10), kommt eine Karte
  „Taschen fast voll“: „Noch freie Plätze: 3. Platz schaffen: …“, darunter die fünf billigsten Gegenstände.
  - Graue Gegenstände stehen zuerst, dann geht es nach dem Verkaufswert des Stapels.
  - Jede Zeile nennt den Gegenstand, die Anzahl und den Verkaufspreis.
  - Die Karte bleibt 30 Sekunden, solange die Maus darauf ist auch länger. Ein Sound ist wählbar, standardmäßig keiner.
  - Es ist immer eine Karte (`closable`), auch ohne Zeilen. Sonst ginge sie als Toast in die Alarmleiste.
- Ein Klick auf eine Zeile legt den Gegenstand an den Mauszeiger (`PickupContainerItem`, die Stelle wird neu
  gesucht, falls er gewandert ist, aber nur in normalen Taschen und nur, wenn er noch jede Prüfung der Liste besteht).
  Ein Klick außerhalb der Taschen öffnet dann Blizzards eigenen Löschdialog, mit „LÖSCHEN vorausfüllen“ und der
  Quest-Zeile aus `Modules/SystemUI.lua`. Auf einem offenen Händlerfenster abgelegt wird er verkauft. Hängt schon
  etwas am Mauszeiger (auch Geld oder ein Zauber, `GetCursorInfo`), passiert nichts außer einem Hinweis. Beim ersten Mal pro Sitzung erklärt eine
  Chatzeile, was man jetzt tun kann.
- Abweichung vom Vorschlag („ein Klick öffnet Blizzards Löschdialog“):
  - Den Dialog öffnet nur das Spiel selbst, wenn ein Gegenstand außerhalb der Taschen abgelegt wird.
  - `StaticPopup_Show("DELETE_ITEM")` aus EldoUIs Code würde das Popup-System mit Taint belegen.
  - `DeleteCursorItem` mit einem eigenen Dialog würde selbst löschen und ist unter den Midnight-Regeln vielleicht
    gesperrt.
  - Deshalb zwei Klicks, und das Löschen bleibt ganz bei Blizzard.
- Wann die Karte kommt:
  - Einmal pro Abfall auf die Grenze oder darunter. Erst wenn wieder mehr als die Grenze frei war, kann sie erneut
    kommen.
  - Beim Login nicht: Die Plätze beim Login sind der Ausgangspunkt. Fällt danach ein Platz weg, kommt sie. In den
    ersten 5 Sekunden nach dem Login oder einem Ladebildschirm zählt kein Abfall, weil die Taschen dann vielleicht
    noch laden.
  - Nie im Kampf. Ein Abfall im Kampf zeigt die Karte am Kampfende, wenn die Taschen dann noch so voll sind. Eine
    Karte, die im Kampf zu sehen war, holt am Kampfende nach.
  - Solange die Karte zu sehen ist oder auf ihren Platz wartet, folgt sie den Taschen, ohne Sound. Ist wieder Platz,
    verschwindet sie, auch aus der Warteschlange (`E:NoticeQueue`, `E:DismissAlert`).
  - Nur der Schalter, die Grenze und ein neues Profil fangen neu an. Andere Einstellungen der QoL-Seite lassen den
    Stand, wie er ist. Eine Grenze unter den freien Plätzen nimmt die Karte weg.
  - `/eui room` und „Jetzt zeigen“ zeigen die Karte jederzeit, als „Platz schaffen“, auch mit ausgeschaltetem Hinweis.
    Sie folgt den Taschen, bleibt aber, wenn Platz ist. Kommt der Hinweis, nimmt er ihren Platz ein.
- Was „Platz schaffen“ weglässt:
  - Gegenstände, die eine Quest oder ein lernbares Rezept braucht (`E:IsItemProtected`, `Core/ItemProtect.lua`).
  - Gegenstände ohne Händlerpreis oder mit der Spielmarke „kein Wert“, gesperrte Gegenstände, Ausrüstungssets, noch
    erstattbare Käufe und die Liste „nie verkaufen“ des Händler-Moduls (auch wenn das Modul aus ist).
  - Essen, Trinken und Tränke, Reagenzien, Munition, Köcher, Rezepte, Questgegenstände und Schlüssel. Bei ihnen sagt
    der Händlerpreis wenig über den Wert.
  - Gegenstände in Berufs- und Spezialtaschen. Nur normale Taschen zählen, auch beim Zählen der freien Plätze.
- Regeln: Die Taschen werden über den gemeinsamen Bag-Cache gelesen, jede Antwort in `pcall`. Eine geheime Antwort zählt
  als „nicht da“. Ein eigener Event-Besitzer für das Kampfende, wie bei B6. Die Liste wird nur gebaut, wenn die Karte
  kommt oder zu sehen ist.
- „Minimal“ schaltet es aus. Deutsche Texte in `EldoUI_Locale_deDE/Fork.lua` (19 Texte), „zerstören“ wie im
  Löschdialog des Clients.
- Test: `tools/qol/test_bag_space.lua` (läuft in `tools/ci/check_all.sh tests`, 89 Prüfungen). Er lädt die Datei ganz,
  dazu EldoUIs echtes `Core/Safe.lua` und `Core/BagCache.lua`. Die Alarm-Warteschlange ist nachgebaut, soweit der Teil
  sie sieht: Alarmleiste für Meldungen ohne Zeilen, drei Karten, wartende und schließende Karten. Geprüft werden:
  - Wann die Karte kommt: Abfall auf die Grenze, nicht beim Login, einmal bis wieder Platz ist, nach dem Kampf, nicht
    wenn im Kampf wieder Platz wurde.
  - Die Karte folgt den Taschen, auch wartend, holt nach dem Kampf nach und verschwindet bei Platz, nicht beim Schließen.
  - Andere Einstellungen, neues Profil, niedrigere Grenze, die ersten Sekunden nach Login und Ladebildschirm.
  - Die Karte von `/eui room`, auch bei ausgeschaltetem Hinweis.
  - Welche Gegenstände die Liste nennt und in welcher Reihenfolge, höchstens fünf, und was sie weglässt.
  - Aufnehmen: nur mit leerem Mauszeiger (auch ohne Geld), von der aktuellen Stelle und nur ein Exemplar, das die
    Prüfungen besteht, der Hinweis einmal pro Sitzung.
  - Sound, Schalter, Grenze, neues Profil, Modul aus, `/eui room`, „Jetzt zeigen“, Standards, „Minimal“, Optionen.
  - Gegenprobe: Drei absichtlich eingebaute Fehler (Karte im Kampf, geschützte Gegenstände in der Liste, Karte beim
    Login) lassen den Test fehlschlagen.
- Grenzen:
  - „Billig“ heißt Händlerpreis. Ein Gegenstand, der im Auktionshaus viel wert ist (z. B. ein seltener Stoff), kann
    trotzdem auf der Liste stehen.
  - Gegenstände, deren Daten der Client noch nicht geladen hat, fehlen in der Liste, bis sie geladen sind.
- Im Spiel prüfen (nach einem Neustart des Spiels):
  - Taschen bis auf 4 freie Plätze füllen, dann einen Gegenstand plündern. Erwartung: Die Karte „Taschen fast voll“
    mit „Noch freie Plätze: 3.“ und bis zu fünf Gegenständen, graue zuerst.
  - Noch einen Gegenstand plündern, während die Karte zu sehen ist: Die Zahl und die Liste ändern sich, keine zweite
    Karte.
  - Auf eine Zeile klicken: Der Gegenstand hängt am Mauszeiger, beim ersten Mal mit einer Chatzeile. Außerhalb der
    Taschen klicken: Blizzards Dialog „… zerstören?“ erscheint. Abbrechen legt ihn zurück.
  - Bei einem Händler eine Zeile anklicken, dann auf das offene Händlerfenster klicken: verkauft.
  - Questgegenstände, Essen, Munition und Gegenstände eines Ausrüstungssets stehen nie auf der Liste.
  - Im Kampf plündern, bis die Grenze erreicht ist: Die Karte kommt erst nach dem Kampf.
  - Platz schaffen, bis wieder 4 frei sind: Die Karte verschwindet. Beim nächsten Abfall kommt sie wieder.
  - `/eui room`: Die Karte „Platz schaffen“ kommt auch mit vielen freien Plätzen und bleibt, wenn man etwas verkauft.
  - Danach `/eui errors`: keine Lua-Fehler.

**Gegenprüfung von B7 (16.11.2026, Wunsch des Nutzers):** Ein unabhängiger Prüf-Agent las den Commit `86fba91` und
die EldoUI-Funktionen, die er nutzt, und ließ alle Prüfungen laufen (grün). Er fand keine Lua-Fehler, nichts, was ohne
Klick löscht, verkauft oder bewegt, keine geschützten Aufrufe und keine Blizzard-Dialoge. Die Befunde und was daraus
wurde (Korrekturen in `fc8f1ee`, jeder Fall im Test, der gegen den alten Stand fehlschlägt):

| # | Befund | Schwere | Ergebnis |
|---|---|---|---|
| 1 | Die Karte von `/eui room` verschwand beim nächsten Taschen-Event, wenn mehr als die Grenze frei war | mittel | behoben: bleibt, Titel „Platz schaffen“ |
| 2 | Leere Liste: Die Meldung ging ohne Zeilen als Toast in die Alarmleiste, die alte Karte blieb mit toten Zeilen | mittel | behoben (`closable`) |
| 3 | Eine wartende Karte wurde nie weggenommen oder aktualisiert und kam später mit alter Liste. Eine Karte, die gerade schließt, zählte als sichtbar | mittel | behoben (`E:NoticeQueue`) |
| 4 | Jede Einstellung der QoL-Seite setzte den Hinweis zurück, er konnte erneut kommen. Eine niedrigere Grenze ließ die Karte stehen | klein | behoben |
| 5 | Ein gewanderter Gegenstand wurde ohne die Filter gesucht (Ausrüstungsset, Berufstasche, gesperrt …) | klein | behoben |
| 6 | Eine sichtbare Karte wurde nach dem Kampf nicht aktualisiert | klein | behoben |
| 7 | Karte beim Login, wenn die Taschen erst spät geladen sind (plausibel) | klein | abgesichert: 5 Sekunden nach Login und Ladebildschirm |
| 8 | Geld oder ein Zauber am Mauszeiger wurde nicht erkannt (plausibel) | klein | behoben (`GetCursorInfo`) |
| 9 | Texte: Titel bei `/eui room`, Begründung der leeren Liste unvollständig, „klickt auf einen Händler“ statt Händlerfenster | klein | behoben |
| 10 | Test: Der Nachbau zeigte jede Karte sofort, Alarmleiste und Warteschlange fehlten | klein | behoben |

**B7 und EldoUI 0.7.3000 (16.11.2026, offen: Entscheidung des Nutzers):** EldoUI warnt jetzt selbst vor vollen
Taschen, aber nur, solange Taschen- oder Lootfenster offen sind: Die Fußzeile der Taschen färbt sich ab 5 freien
Plätzen (`Modules/Bags/Core.lua`), der Info-Bar-Block „Bags“ ab 4, ein Pfeil markiert ab 5 freien Plätzen den
billigsten Stapel (`Modules/Bags/Marks.lua`, Option `lowestValueMark`), und das Lootfenster nennt ihn, wenn kein
Platz mehr ist (`Modules/Loot.lua`). B7 bleibt, denn es meldet sich auch bei geschlossenen Taschen, mit Liste,
Klick an den Mauszeiger, `/eui room` und Warten bis nach dem Kampf. Beide laufen aber gleichzeitig und können
verschiedene Gegenstände nennen: B7 lässt Verbrauchsgüter, Reagenzien, Munition, Rezepte und Schlüssel weg, EldoUI nur
Quest-, geschützte, Set-, erstattbare und unverkäufliche Gegenstände. Möglich wäre, B7 auf EldoUIs Auswahl
(`Bags:LowestValueItem`) und Platzzählung (`E.BagCache:GeneralSlots`, meldet eine unlesbare Tasche als unbekannt statt
0 frei) zu stellen.

**B12 – Ausrüstungsset nach dem Kampf anlegen (umgesetzt):**
- Geändert: `Modules/Character.lua`, Abschnitt „Gear sets“, der einzige Ort, an dem EldoUI Sets wechselt (Set-Knöpfe im
  Charakterfenster, Menü des Infoleisten-Blocks „Ausrüstung“).
- Neuer Schalter „Nach dem Kampf anlegen“ unter Charakter › Ausrüstungssets, standardmäßig aus. Er handelt später für
  den Spieler und ist deshalb in der Liste als `acts` markiert.
- Klickt man an, solange der Kampf läuft:
  - Das Set wird gemerkt. Eine Meldung in Grün sagt: „EldoUI: Schaden wird angelegt, sobald der Kampf endet. Ein zweiter
    Klick darauf behält Eure Ausrüstung.“
  - Nur der letzte Klick zählt. Ein zweiter Klick auf dasselbe Set oder ein Klick auf das getragene Set nimmt es zurück
    („EldoUI: kein Setwechsel nach dem Kampf.“). Ein Klick auf das getragene Set ohne gemerktes Set tut nichts.
  - Am Kampfende (`PLAYER_REGEN_ENABLED`) wird es angelegt, mit der Chatzeile „Nach dem Kampf: Schaden angelegt.“
  - Ist man dann tot oder stellt sich tot, wartet es, bis man wieder lebt und steht (`PLAYER_ALIVE`,
    `PLAYER_UNGHOST`, beim Totstellen die Auren des Spielers) und außerhalb des Kampfs ist. Ein Klick, während man
    außerhalb des Kampfs tot ist, wird genauso gemerkt („… wird angelegt, sobald Ihr wieder lebt“).
  - Beginnt ein neuer Kampf, bevor es angelegt werden konnte, verfällt es mit „kein Setwechsel nach dem Kampf“. So kommt
    es nie nach einem späteren, fremden Kampf. Eine Wiederbelebung im Kampf zählt dabei als neuer Kampf.
  - Ein Klick außerhalb des Kampfs gilt vor dem gemerkten Set.
  - Ist der Schalter inzwischen aus, das Charakter-Modul aus, das Set gelöscht oder schon angelegt, passiert nichts.
    Schalter und Modul nehmen es sofort weg. Nach einem Neuladen ist nichts mehr gemerkt.
  - Die Chatzeile kommt nur, wenn das Spiel den Wechsel angenommen hat (Antwort von `UseEquipmentSet`).
  - Der Infoleisten-Block „Ausrüstung“ nimmt dafür im Kampf Klicks an (`combatClick`). Sein Menü ist EldoUIs eigenes.
- Anzeige: Das gemerkte Set hat an der Set-Leiste einen gelben Rand. Sein Tooltip sagt „Wird angelegt, sobald der Kampf
  endet.“ Der Tooltip des Infoleisten-Blocks zeigt „Nach dem Kampf: Schaden“. Die Klick-Hinweise lauten bei
  eingeschaltetem Schalter „anlegen (im Kampf: sobald er endet)“.
- Ohne den Schalter bleibt alles wie vorher („Ausrüstungssets wechseln nur außerhalb des Kampfes“).
- Regeln: Die Events laufen nur, solange ein Set gemerkt ist, unter einem eigenen Besitzer. Set-Infos werden in `pcall`
  gelesen; eine geheime Antwort ändert nichts. `UseEquipmentSet` läuft weiter in `pcall`.
- Die Beschreibung des Abschnitts hieß „… nichts wird für später vorgemerkt“. Sie heißt jetzt nur „Jeder Wechsel
  geschieht außerhalb des Kampfes“.
- Upstream-Datei (D1): `Character.lua`, gut 100 Zeilen im Abschnitt „Gear sets“ und zwei Zeilen bei Standards und
  Optionen. Deutsche Texte in `EldoUI_Locale_deDE/Fork.lua` (10 Texte).
- Test: `tools/character/test_gear_after_combat.lua` (läuft in `tools/ci/check_all.sh tests`, 57 Prüfungen). Er schneidet
  den Abschnitt „Gear sets“ sowie `OnDisable` und `OnProfileChanged` aus `Character.lua` heraus und lässt sie unverändert
  laufen. Geprüft werden:
  - Schalter aus: wie vorher.
  - Schalter an: gemerkt, der letzte Klick zählt, zurücknehmen, Klick außerhalb des Kampfs gilt, einmal am Kampfende.
  - Tot, Geist, wiederbelebt, im Kampf wiederbelebt, tot außerhalb des Kampfs, Totstellen, ein neuer Kampf, geheime
    Antworten zum Tod und zum Totstellen.
  - Schalter, Modul oder Profil aus, Set gelöscht oder schon angelegt, das Spiel lehnt ab (Fehler oder `false`), ein
    geheimer Set-Name. Der Block „Ausrüstung“ nimmt Klicks im Kampf an.
  - Events nur, solange ein Set gemerkt ist. Rand, Tooltips, Hinweise, Menü, Standard und Option.
  - Gegenprobe: Drei absichtlich eingebaute Fehler (Anlegen im Tod, Merken ohne Schalter, kein Zurücknehmen beim zweiten
    Klick) lassen den Test fehlschlagen.
- Offen, nur im Spiel zu klären: ob `C_EquipmentSet.UseEquipmentSet` unter den Midnight-Regeln auch aus einem Event
  ohne Tastendruck läuft. Andere Addons wechseln Sets seit Langem nach dem Kampf. Klappt es nicht, gibt es keinen
  Lua-Fehler, und die Chatzeile bleibt aus. Gibt das Spiel stattdessen „blockiert“ aus, steht das unter `/eui errors`.
- Im Spiel prüfen (`/reload` reicht):
  - Charakter › Ausrüstungssets › „Nach dem Kampf anlegen“ einschalten. Zwei Sets im Ausrüstungsmanager haben.
  - Im Kampf auf das andere Set klicken (Set-Leiste am Charakterfenster oder Infoleisten-Block „Ausrüstung“). Erwartung:
    die grüne Meldung, das Set bekommt einen gelben Rand.
  - Kampf beenden. Erwartung: Das Set wird angelegt, mit der Chatzeile „Nach dem Kampf: … angelegt.“
  - Im Kampf zweimal auf dasselbe Set klicken: Die zweite Meldung sagt „kein Setwechsel nach dem Kampf“, nach dem Kampf
    bleibt die Ausrüstung.
  - Im Kampf sterben, während ein Set gemerkt ist: Nach dem Wiederbeleben wird es angelegt.
  - Schalter aus: Ein Klick im Kampf sagt wie bisher „Ausrüstungssets wechseln nur außerhalb des Kampfes“.
  - Im Kampf den Infoleisten-Block „Ausrüstung“ anklicken: Das Menü öffnet sich, ein Set darin wird gemerkt.
  - Danach `/eui errors`: keine Lua-Fehler.

**Gegenprüfung von B12 (16.11.2026, Wunsch des Nutzers):** Ein unabhängiger Prüf-Agent las den Commit `9cdd6aa` und
die EldoUI-Funktionen, die er nutzt, und ließ alle Prüfungen laufen (grün). Er fand keine Lua-Fehler, keinen Wechsel im
Kampf, kein doppeltes Anlegen und nichts ohne Schalter. Die Befunde und was daraus wurde (Korrekturen in `dd84be6`,
jeder Fall im Test, der gegen den alten Stand fehlschlägt):

| # | Befund | Schwere | Ergebnis |
|---|---|---|---|
| 1 | Ein gemerktes Set wurde auch angelegt, nachdem das Charakter-Modul ausgeschaltet war: Die eigenen Events nimmt der Modulschalter nicht mit | mittel | behoben |
| 2 | Der Block „Ausrüstung“ nahm im Kampf keine Klicks an (`combatClick` fehlte), Hinweis und Option versprachen es | mittel | behoben |
| 3 | Die Chatzeile kam auch, wenn das Spiel den Wechsel ablehnte (Antwort `false`) | klein–mittel | behoben |
| 4 | Ein Klick, während man außerhalb des Kampfs tot ist, verwarf das gemerkte Set (plausibel) | klein | behoben: wird gemerkt |
| 5 | Den Schalter ausschalten nahm das gemerkte Set erst beim nächsten Event weg | klein | behoben |
| 6 | Ein gemerktes Set lief nie ab; bei Totstellen konnte es nach einem späteren Kampf kommen (plausibel) | klein | behoben: Totstellen wie tot, ein neuer Kampf verwirft es |
| 7 | Test: Block im Kampf, Modul aus, Profilwechsel und Ablehnung per `false` fehlten | klein | behoben |

**B6 – Signal, wenn Essen und Trinken fertig sind (umgesetzt):**
- Neu: `Modules/QoL/MealDone.lua`, ein Teil des Moduls Quality of Life (Reiter „Sound and misc“, Abschnitt „Essen
  und Trinken“), standardmäßig an.
- Beim Essen oder Trinken: ein Sound und ein Blinken des Spiels in der Taskleiste, sobald voll ist, was die Mahlzeit
  füllt. Bei Essen ist das die Gesundheit, bei Getränken das Mana und bei Rationen beides. Eine Klasse ohne Mana bekommt
  das Signal beim Trinken sofort.
- Essen, das „Satt“ gibt, wartet außerdem die 10 Sekunden, die der Buff braucht. Sie zählen ab dem Beginn dieses
  Essens, auch wenn vorher schon getrunken wurde.
- Nach dem Beginn oder einer Änderung der Mahlzeit wartet es eine Sekunde. So zählen Essen und Trinken aus einem
  Tastendruck (Makro) als eine Mahlzeit.
- Ein Signal pro Mahlzeit. Kommt zu einer fertigen Mahlzeit ein Getränk oder Essen mit „Satt“ dazu, gibt es ein
  neues Signal, sobald auch das fertig ist.
- Einstellungen: Schalter, Sound (Standard „Chime“, „Keiner“ für Stille), Blinken in der Taskleiste, Knopf „Test“.
  „Minimal“ schaltet es aus.
- Was als Mahlzeit zählt:
  - Auren mit dem Namen, den der Client für Essen (433) und Trinken (430) liefert, in jeder Sprache. Alle Ränge
    von normalem Essen und Wasser tragen diesen Namen.
  - Die Benutzungs-Zauber, die die Verbrauchsleiste kennt (`USE_SPELLS`, `BUFF_FOOD_SPELLS` in
    `Modules/ConsumableBar.lua`): Rationen, Kekse sowie die nahrhaften Speisen und Getränke von Forever. Die Leiste
    leiht nur ihre Listen und darf aus sein.
- Regeln: Im Kampf liest es nichts. Auren laufen über `C_UnitAuras` in pcall. Geheime Auren, Gesundheit oder Mana
  zählen als „nicht lesbar“ und werden nie verglichen. Es hört auf `UNIT_AURA` nur für Euch und liest am Kampfende
  einmal neu (`PLAYER_REGEN_ENABLED`, eigener Besitzer, weil Tweaks dieses Event schon für das Modul belegt). Nur
  während einer Mahlzeit schaut es viermal pro Sekunde nach, am gemeinsamen Ticker.
- Die Namen von Essen und Trinken liest es einmal pro Sitzung. Ohne Zauber-API nimmt es wie die Verbrauchsleiste die
  englischen Namen.
- Deutsche Texte in `EldoUI_Locale_deDE/Fork.lua`.
- Test: `tools/qol/test_meal_done.lua` (läuft in `tools/ci/check_all.sh tests`, 76 Prüfungen). Er lädt die Datei
  ganz, mit deutschen Namen für Essen und Trinken. Geprüft werden:
  - Welche Auren zählen, geheime nie, ohne die Listen der Verbrauchsleiste nur die Namen, ohne Zauber-API die
    englischen. Die Namen werden einmal gelesen.
  - Gesundheit, Mana, Rationen, eine Klasse ohne Mana, „Satt“ nach 10 Sekunden ab dem Essen, auch nach einem Getränk
    und nach einer schon fertigen Mahlzeit.
  - Essen und Trinken aus einem Tastendruck geben ein Signal.
  - Ein Signal pro Mahlzeit, ein neues für ein dazukommendes Getränk.
  - Eine Mahlzeit, die im Kampf endet: Am Kampfende ist sie weg, ohne spätes Signal, und die nächste Mahlzeit bekommt
    ihres.
  - Nichts im Kampf, nichts bei geheimen Werten, nichts nach frühem Aufstehen.
  - Der Ticker läuft nur während einer Mahlzeit.
  - Schalter, Sound, Blinken, Test-Knopf, Modul aus.
- Grenze: Ist das Spiel im Hintergrund, spielt es Sounds nur mit seiner Einstellung „Sound im Hintergrund“. Das
  Blinken in der Taskleiste kommt immer.
- Im Spiel prüfen (nach einem Neustart des Spiels, siehe „Stand 16.11.2026“):
  - Mit halber Gesundheit Brot essen. Erwartung: Ein Glockenton und das Blinken, sobald die Gesundheit voll ist,
    und nur einmal.
  - Als Klasse mit Mana Wasser trinken: das Signal bei vollem Mana. Essen und Trinken zusammen: ein Signal für das
    Essen, ein zweites für das Mana.
  - Essen, das „Satt“ gibt, bei voller Gesundheit: das Signal erst nach etwa 10 Sekunden, wenn „Satt“ da ist.
  - Eine Ration oder nahrhaftes Essen von Forever: Signal, wenn beides voll ist.
  - Vor dem Ende aufstehen: kein Signal.
  - Erst trinken, dann Essen mit „Satt“ dazu: das Signal erst, wenn „Satt“ da ist.
  - Beim Essen angegriffen werden, kämpfen, danach normal regenerieren: kein Signal.
  - `/eui qol` → Sound und Sonstiges → „Essen und Trinken“ → „Test“: Ton und Blinken.
  - Danach `/eui errors`: keine Lua-Fehler.

**B8 – Quest-EP im Questlog (umgesetzt):**
- Neu: `Modules/QoL/QuestXP.lua`, ein Teil des Moduls Quality of Life (Reiter „Quests“, Abschnitt „Belohnungen“),
  standardmäßig an. Questie zeigt die EP beim Nutzer nicht an, nur die EP-Leiste hat sie (gelb).
- Hinter jedem Questtitel im Questlog stehen die EP fürs Abgeben: „[24] The Collector  +1.250 EP“, in der Farbe der
  fertigen Quests auf der EP-Leiste (Erfahrungs- und Rufleisten › „Farbe für Quest-EP“, Standard gelb). Die Zahl
  kommt vom Spiel (`GetQuestLogRewardXP`), wie bei der EP-Leiste (`Modules/StatusBars.lua:98`), mit dem
  Tausendertrenner des Clients.
- Keine EP: auf der Höchststufe, bei gesperrter EP (`IsXPUserDisabled`), bei Quests ohne EP, bei geheimer oder
  fehlerhafter Antwort.
- Der Questlog ist die Questliste der Weltkarte (`QuestScrollFrame`), wie bei Quest Marks
  (`Modules/QuestTint.lua`). Blizzard schreibt jeden Titel bei jedem Update neu und passt die Zeile vorher an den
  Titel an. Darum:
  - Die EP kommen nur dazu, wenn der Titel dabei nicht mehr Zeilen braucht. Sonst weicht das Ende des Titels einem
    „...“.
  - Bliebe vom Titel fast nichts übrig (unter 10 Bytes samt „[24] “), bleibt er ohne EP.
  - Ein Titel, den das Spiel schon abschneidet, wird genauso gekürzt, damit die EP lesbar bleiben.
- Post-Hook auf `QuestLogQuests_Update`, auch wenn die Weltkarte später lädt. Nur Text: Kein Blizzard-Frame bekommt
  ein Feld. Was EldoUI geändert hat, steht in einer schwachen Tabelle. Ausgeschaltet bekommt jeder Titel Blizzards
  Text zurück, aber nur, wenn dort noch EldoUIs Text steht.
- Verträgt sich mit Quest Marks, das bei Farbenblindheit „[24 schwer]“ in denselben Titel schreibt. Dessen Wort
  kommt zuerst hinein (`AddDifficultyWord`, wirkt nur einmal), dann wird gemessen, egal welcher Hook zuerst läuft. Die
  EP am Ende werden erkannt und nicht doppelt gesetzt, auch nach einem Farbwechsel.
- Das Häkchen einer verfolgten Quest setzt Blizzards Zeilencode in Retail direkt hinter den Titel (bei dessen
  Breite). Steht es dort (ein Anker am Titel, höchstens 6 Punkte hinter dem Ende), rückt es hinter die EP und beim
  Ausschalten zurück. Jede andere Anordnung bleibt unberührt.
- Der Schalter folgt Blizzard UI › „World map and quest log“ › Improve. „Minimal“ schaltet ihn aus.
- Deutsche Texte in `EldoUI_Locale_deDE/Fork.lua` („+%s EP“, „EP im Questlog“).
- Test: `tools/qol/test_quest_xp.lua` (läuft in `tools/ci/check_all.sh tests`, 54 Prüfungen). Er lädt die Datei ganz.
  Ein Titel ist dort ein Textfeld, das nach einer festen Zahl Zeichen umbricht. Geprüft werden:
  - EP einmal, auch wenn der Hook ohne neues Schreiben von Blizzard läuft.
  - Quests ohne EP, mit geheimer Antwort oder einem Fehler bleiben, wie sie sind.
  - Lange Titel bekommen ein „...“ und behalten den Farbcode. Fast leere Titel bleiben ohne EP. Abgeschnittene
    Titel werden gekürzt.
  - Farbe aus der EP-Leiste, kaputte oder fehlende Farbe.
  - Das Wort von Quest Marks, auch wenn dessen Hook später läuft; ein Fehler dort wird gemeldet.
  - Das Häkchen rückt mit und zurück, andere Anker bleiben.
  - Höchststufe, gesperrte EP, Schalter aus, Blizzard-Schalter aus, Modul aus: Blizzards Text zurück. Ein Titel, den
    Blizzard inzwischen neu geschrieben hat, bleibt unberührt.
  - Ein Hook, Standards, „Minimal“, Optionen.
- Im Spiel prüfen (nach einem Neustart des Spiels):
  - Questlog öffnen (L). Erwartung: hinter jedem Titel „+… EP“ in Gelb. Zwei Quests mit verschiedener Belohnung
    zeigen verschiedene Zahlen (sonst liest das Spiel nur die ausgewählte Quest). Die Summe der fertigen Quests passt
    zum gelben Teil der EP-Leiste.
  - Eine verfolgte Quest: Das Häkchen steht hinter den EP, nicht darauf.
  - Gehen die gelben EP neben gelben Questtiteln unter, die Farbe unter Erfahrungs- und Rufleisten › „Farbe für
    Quest-EP“ ändern oder Bescheid geben.
  - Eine Quest mit langem Titel: Die Zeile wird nicht höher und überlappt nicht. Das Ende des Titels endet auf „...“,
    die EP bleiben sichtbar.
  - Quests verfolgen, abschließen, abbrechen, Zonen auf- und zuklappen: EP stehen nie doppelt da.
  - Optionen › Quality of Life › Quests › „EP im Questlog“ aus: Die EP verschwinden sofort.
  - Danach `/eui errors`: keine Lua-Fehler.

**B10 – Wowhead-Links in der Spielsprache (umgesetzt):**
- Bisher führten die Wowhead-Links (Strg+Alt-Klick im Chat, `/eui wowhead`, „Wowhead-Link kopieren“ im Loot Guide
  und im Questmenü) nur auf die englischen Seiten.
- Neu in `Modules/QoL.lua` (Reiter „Interface“, Abschnitt Wowhead): Auswahl „Wowhead-Sprache“. Standard
  „Spielsprache“ folgt dem Client, so heißen Dinge auf der Seite wie im Spiel. Wählbar sind auch Englisch, Deutsch,
  Français, Español, Italiano, Português, Русский, 한국어 und 简体中文.
- Adresse: `https://www.wowhead.com/classic/de/item=19019`, mit „Retail“ `https://www.wowhead.com/de/…`.
  Clients ohne eigene Wowhead-Sprache (zhTW, Englisch) bekommen die englische Seite. Ein unbekannter Wert ebenfalls,
  nie ein kaputter Pfad.
- Alte Profile ohne die Einstellung verhalten sich wie „Spielsprache“: Beim Nutzer kommt also ab jetzt die deutsche
  Seite.
- Deutsche Texte in `EldoUI_Locale_deDE/Fork.lua`.
- Test: `tools/qol/test_wowhead.lua` (läuft in `tools/ci/check_all.sh tests`, 48 Prüfungen). Er schneidet den
  Adressteil aus `QoL.lua` heraus. Geprüft werden:
  - Spielsprache für jeden Client und gewählte Sprachen.
  - Classic und Retail, alte Profile, ein unbekannter Wert.
  - Jede Sprache der Auswahl ergibt ihren eigenen Pfad.
  - Kopierfeld und Loot Guide nutzen dieselbe Adresse.
- Im Spiel prüfen: Strg+Alt-Klick auf einen Gegenstandslink im Chat. Erwartung: Das Kopierfeld zeigt
  `https://www.wowhead.com/classic/de/item=…`. Im Browser öffnet sich die deutsche Seite mit dem deutschen Namen.

**Gegenprüfung von B6, B8 und B10 (16.11.2026, Wunsch des Nutzers):** Ein unabhängiger Prüf-Agent las den Commit
`7213a3d` und ließ alle Prüfungen laufen. Er fand keine Lua-Fehler und keine Probleme mit geheimen Werten oder Taint.
Die Befunde und was daraus wurde (Korrekturen in `f90e7f1`):

| # | Befund | Schwere | Ergebnis |
|---|---|---|---|
| 1 | B6: „Satt“-Wartezeit zählte ab Beginn der Mahlzeit, nicht ab dem Essen (erst trinken, dann Buff-Essen: Signal zu früh) | mittel | behoben |
| 2 | B6: Endete die Mahlzeit im Kampf, blieb ihr Zustand stehen (spätes Fehlsignal, oder die nächste Mahlzeit ohne Signal) | mittel | behoben |
| 3 | B8: Das Wort von Quest Marks kam nach dem Messen dazu, wenn dessen Hook später lief | klein | behoben |
| 4 | B8: Das Häkchen verfolgter Quests sitzt an der alten Titelbreite (plausibel, Retail-Code) | klein | behoben, im Spiel prüfen |
| 5 | B8: Farbe fest verdrahtet statt „Quest XP color“ der EP-Leiste | klein | behoben |
| 6 | B8: EP bei gesperrter EP-Gewinnung | klein | behoben |
| 7 | B6: Beschriftung „Signal, wenn Ihr satt seid“ verwechselbar mit dem Buff „Satt“ und mit Anrede | klein | behoben: „Signal, wenn die Mahlzeit fertig ist“ |
| 8 | B6: keine Ersatznamen ohne Zauber-API, Namen bei jeder Aura neu gelesen | klein | behoben |
| 9 | B6: Makro mit Essen und Trinken bei voller Gesundheit gab ein Signal zu viel | klein | behoben (eine Sekunde Wartezeit) |
| 10 | B8: Liest `GetQuestLogRewardXP(questID)` wirklich die genannte Quest? | klein | im Spiel prüfen (die EP-Leiste nutzt denselben Aufruf) |

**B13 – Muscheln öffnen und Beute liegen lassen (umgesetzt, 12.12.2026, Wunsch des Nutzers):**
- Wunsch: Muscheln vom Angeln sollen sich von selbst öffnen, wie mit dem Addon Angleur. Fisch, der nichts wert ist,
  soll gar nicht erst in den Taschen landen, in den Optionen auswählbar und für jede Beute.
- Neu: `Modules/LootFilter.lua`, ein Teil des Moduls Beute (Reiter „Beutefilter“ vor „Würfe“). Beide Schalter handeln
  für den Spieler (`acts`) und sind standardmäßig aus. Standards in `Modules/Loot.lua`, die Datei steht in der
  `EldoUI.toc` direkt nach `Loot.lua`: nach dem Kopieren das Spiel ganz neu starten.
- „Behälter öffnen“: öffnet die vier Muscheln von Forever (5523, 5524, 7973, 15874, geprüft in ItemSparse von Build
  71346) oder mit „Jeder Behälter“ alles, was der Taschen-Cache als Beute-Gegenstand kennt (`hasLoot`). Nie:
  verschlossene Kassetten (Tooltip-Zeile „Verschlossen“, dazu eine feste Liste der 24 Forever-Gegenstände mit Schloss),
  die Liste „Geschlossen lassen“. Einer nach dem anderen, nur mit freiem Taschenplatz, nie im Kampf, beim Zaubern oder
  Angeln, während einer Beute, tot, mit etwas am Mauszeiger oder bei Händler, Bank, Briefkasten, Handel, Gildenbank
  oder Auktionshaus (dort würde `UseContainerItem` verkaufen, einlagern oder anhängen). Zwischen zwei Würfen öffnet
  die nächste Muschel gleich nach der Beute des Schwimmers; nach einem Wurf ohne Beute wartet es 0,6 s auf sie. Ein
  Stapel öffnet nacheinander. Ein Behälter, dessen Inhalt nicht passt, wartet auf einen Platz mehr oder einen anderen
  Stapel; einer ohne Beute bekommt nach 20 s noch einen Versuch. Blockiert das Spiel den Aufruf
  (`ADDON_ACTION_BLOCKED`/`FORBIDDEN`, auf Forever als „UNKNOWN()“, siehe `review/fehler.md` F22, F24), steht das
  einmal im Chat, und es versucht es erst nach dem nächsten Spiel-Update wieder.
- „Nie plündern“: Gegenstände der Liste (Name, Link oder ID, oder aus der letzten Beute gewählt) und mit
  „Auch graue Gegenstände“ alles Schlechte bleiben in jeder Beute liegen. Das Spiel plündert automatisch in C, ein
  Addon kann das nicht filtern. Darum hält EldoUI dafür die Spieleinstellung `autoLootDefault` auf aus (über `E:SetCVar`, mit
  dem Wert des Spielers im Schnappschuss) und plündert selbst mit `LootSlot`. Bleiben nur gelistete Gegenstände, schließt
  es die Beute. Geld, Währungen und der Inhalt eines Behälters (eine Muschel behält sonst den Rest) werden immer
  genommen. Wurf-Gegenstände, die des Plündermeisters und unlesbare Plätze bleiben unberührt. Umschalt nimmt alles
  (Spielregel); von Hand plündern geht solange nicht. Schalter aus, Modul aus oder ein Start mit „Nie plündern“ aus
  geben dem Spieler seine Einstellung zurück. Die Einstellung gilt für den ganzen Account: Hat der Spieler sie ohne
  EldoUI wieder eingeschaltet, hält EldoUI sie beim nächsten Start wieder aus.
- Braucht „Automatisch plündern“ des Spiels. Wartet der Schalter darauf (oder auf EldoUIs Fenster
  „Spieleinstellungen“, das die Einstellung schon geändert hat), startet er sofort, sobald sie sich ändert.
- Grenze: Eine Leiche, auf der etwas liegen bleibt, lässt sich nicht kürschnern. Wer EldoUI löscht, während „Nie
  plündern“ an ist, muss „Automatisch plündern“ selbst wieder einschalten.
- Beide Schalter stehen auch auf der Seite „Komfortfunktionen“ und im Einrichtungsschritt (`E:RegisterConvenience`).
  Der Besitzer der Einstellung heißt wie das Modul („Loot“), so nennt EldoUIs Fenster „Spieleinstellungen“ ihn „Beute“.
- Upstream-Dateien (D1): `Loot.lua` (Standards, drei Aufrufe), `Fishing.lua` (nur der Kopfkommentar). Deutsche
  Texte in `EldoUI_Locale_deDE/ModulesAL.lua` (35 Texte).
- Test: `tools/loot/test_loot_filter.lua` (läuft in `tools/ci/check_all.sh tests`, 194 Prüfungen). Er lädt die echte
  `LootFilter.lua`, die echten Standards aus `Loot.lua` und den CVar-Teil von `Core/Blizzard.lua` in ein Modell des
  Spiels (Beute, Taschen mit Stapeln und spätem Taschen-Update, Behälter, Interaktionen, Zauber, Kampf, Timer,
  Events). Gegenproben: Jede Korrektur der Gegenprüfung, die Behälter-Regel, die Fenster-Sperre und das Warten auf
  die Einstellung, einzeln zurückgedreht, lassen ihn fehlschlagen.
- Offen, nur im Spiel zu klären: ob `C_Container.UseContainerItem` auf Forever ohne Tastendruck läuft. Die
  API-Beschreibung von Forever (`ContainerDocumentation.lua`, Zweig `forever`) markiert es nicht als eingeschränkt
  (`HasRestrictions` fehlt, anders als etwa bei `CancelSpellByID`; nur `SecretArguments = "AllowedWhenUntainted"`).
  Die Sperren in F22 und F24 trafen Ruhestein, Rezepte und das Handelsfenster, also Benutzen mit Zauber oder Ziel.
  Eine Muschel wirkt keinen Zauber. Blockt das Spiel trotzdem, wäre der Weg wie bei Angleur: die Angel-Taste
  (Angelmodus) öffnet die nächste Muschel vor dem nächsten Wurf, per sicherem Knopf.
- Im Spiel prüfen (nach einem Neustart des Spiels):
  - `/eui` › Beute › Beutefilter › „Behälter öffnen“ an. Eine Muschel angeln. Erwartung: Sie öffnet sich kurz nach
    dem Plündern von selbst, ihr Inhalt landet in den Taschen. Beim Händler, im Kampf oder beim Angeln wartet sie.
  - Unter „Nie plündern“ „Diese Gegenstände liegen lassen“ an, einen Fisch über „Aus Eurer letzten Beute
    hinzufügen“ wählen. Erwartung: Der Fisch bleibt im Schwimmer, alles andere kommt in die Taschen, und das
    Beutefenster schließt sich von selbst. „Automatisch plündern“ steht in den Spieloptionen solange auf aus.
  - Mit Umschalt plündern: Alles wird genommen. Den Schalter wieder aus: „Automatisch plündern“ ist wieder an.
  - Danach `/eui errors`: keine Lua-Fehler.

**Gegenprüfung von B13 (12.12.2026, Wunsch des Nutzers):** Ein unabhängiger Prüf-Agent las den Code, prüfte die
API gegen den Blizzard-Code von Forever (Zweig `forever`) und ließ alle Prüfungen laufen (grün, ganzes Addon lädt
ohne Fehler, Modul an und aus). Er fand keine Lua-Fehler und keine Änderung der Einstellung im Kampf. Die Befunde und
was daraus wurde (jeder behobene Fall steht im Test und schlägt gegen den alten Stand fehl):

| # | Befund | Schwere | Ergebnis |
|---|---|---|---|
| 1 | Forever meldet einen blockierten C_Container-Aufruf als „UNKNOWN()“: Die Blockade wurde nie erkannt, jeder Behälter wurde weiter versucht | mittel–hoch | behoben: eine Blockade während des Aufrufs zählt |
| 2 | Ein Stapel Behälter öffnete nur einmal; kam das Taschen-Update spät, blieb eine neue Muschel im selben Platz zu | mittel | behoben: Stapelgröße zählt, alte Marken fallen mit dem Taschen-Update |
| 3 | War „Automatisch plündern“ ohne EldoUI wieder an, tat „Nie plündern“ still nichts | mittel–niedrig | behoben: Start und Optionswechsel halten sie wieder aus |
| 4 | Eine Leiche, geplündert während eine Muschel versucht wurde, galt als Muschel: Gelistetes wurde genommen | niedrig–mittel | behoben: das Flag des Spiels zählt |
| 5 | Ein Platz mit unlesbarem Typ galt als leer, die Beute konnte sich mit einem Gegenstand darin schließen | niedrig | behoben: wartet |
| 6 | Das Fenster „Spieleinstellungen“ zeigte den Besitzer als „lootFilter“ | niedrig | behoben: Besitzer „Loot“ |
| 7 | Von Hand plündern geht während „Nie plündern“ nicht, ohne dass die Option es sagt | niedrig | Beschreibung ergänzt (Spielregel, nicht änderbar) |
| 8 | Beim schnellen Angeln öffneten Muscheln erst nach dem Angeln | niedrig | behoben: gleich nach der Beute des Schwimmers |
| 9 | Nicht auf der Seite „Komfortfunktionen“; Kopfkommentar „nichts im Kampf“ falsch; „seit dem Einloggen“ stimmt nach /reload nicht | niedrig | behoben |
| 10 | Ein Shift-Plündern, solange das Halten noch auf das Kampfende wartet, plünderte EldoUI | sehr niedrig | behoben |

**Schon vorhanden:** Damage-Meter-Skin, Encounter Timeline, Fokus- und Boss-Frames, frei belegbare Datenleisten
(`RegisterDataText`), Profile pro Charakter und Talentgruppe, Nameplate-Farbregeln, 67 Tags, Aurenfilter-Editor,
Cooldown-Text, Chat kopieren, Gamepad, Spell-/Item-IDs im Tooltip, Quest-Automatik, Reichweiten-Fade.

**Bewusst ausgeschlossen:** Arena-Frames (keine Arenen in Forever), Gegner-Auren auf Nameplates,
Inspect-Anfragen, automatische Loot-Verteilung.

## C – Verbesserungen bestehender Features

- **Masque nur für Aktionsleisten** (`EldoUI/Modules/ActionBars/Buttons.lua:792`). Auren, Combat HUD,
  ConsumableBar, Totems, Quickdraw: kein Masque. Aufwand klein–mittel.
  - **Umgesetzt (C1, teilweise):**
    - Neue Schalter „Use Masque“: Verbrauchsleiste, Totemleiste mit Abklingleiste (ein Schalter für beide) und
      Quickdraw haben je einen. Sie sind standardmäßig aus, wirken nach einem Reload und erscheinen, wenn Masque
      geladen ist.
    - Masque-Gruppen: „EldoUI“ › Consumable Bar, Totem Bar, Shaman Cooldowns, Quickdraw. Die Namen sind fest
      englisch, weil Masque die Skin-Einstellungen unter dem Namen speichert. Ein Sprachwechsel verlöre sie sonst.
    - Neu: `Core/Masque.lua` mit
      - `E:MasqueButton`: `group:AddButton` mit den Teilen des Buttons (Icon, Cooldown, Count, HotKey,
        Highlight). Scheitert der Aufruf, bleibt EldoUIs Aussehen.
      - `E:MasqueReSkin`: nachdem ein Modul seine Buttons in der Größe gesetzt hat. Masque passt den Skin an die
        Größe an, die es beim Skinnen vorfindet.
      - `E:Masqued`.
    - `Core/Media.lua`: `E:DropTemplate` nimmt einem Masque-Button den `E:SetTemplate`-Rahmen dauerhaft weg.
      Sonst käme er zurück, denn die Totemleisten rufen bei jedem Apply `E:SetTemplate` auf, und auch
      Themenwechsel und neue UI-Skalierung bauen Rahmen neu.
    - Was EldoUI bleibt: Bei den Totems das Gedrückt-Aussehen in der Akzentfarbe und die Elementkante. Bei
      Quickdraw Beschriftung, Leuchten des gewählten Eintrags und der Untermenü-Pfeil.
    - Nicht umgesetzt:
      - Auren: `Modules/Auras.lua` hat eigene Icons nur für Waffenverzauberungen (Rückfall, wenn der Client
        keine Verzauberungs-Plätze hat). Alles andere sind Blizzards Buff-Buttons, die EldoUI nur einrahmt.
        Masque auf fremden Buttons, die Blizzard selbst neu aufbaut, lässt sich ohne Spiel nicht prüfen.
      - Combat HUD: Die Abklingzeit-Icons (`CombatHUD/CooldownRows.lua`) sind Frames, keine Buttons. Sie setzen
        Icon-Punkte und -Ausschnitt bei jedem Stil neu (`StyleIcon`) und tragen zwei Leucht-Ebenen. Ob Masque mit
        Frames arbeitet und wie sich die Leuchteffekte mit einem Skin vertragen, zeigt nur das Spiel.
    - Test: `tools/masque/test_masque.lua` (läuft in `tools/ci/check_all.sh tests`, 42 Prüfungen). Er lädt
      `Core/Masque.lua` ganz, dazu die Rahmen-Teile von `Core/Media.lua` und die echten Button-Funktionen der
      drei Module. Die Gegenseite ist ein Modell von Masques öffentlicher API. Geprüft wird:
      - Ohne Masque oder mit Schalter aus ändert sich nichts.
      - Mit beidem kommt jeder Button einmal in seine Gruppe, mit seinen Teilen.
      - Der Rahmen bleibt weg nach Neuzeichnen, Themenwechsel und neuer UI-Skalierung. Andere Rahmen bleiben
        unberührt.
      - Ein scheiternder Masque-Aufruf lässt EldoUIs Aussehen stehen.
    - Im Spiel prüfen, mit Masque und einem Skin:
      - Verbrauchsleiste › „Use Masque“ an, `/reload`. Erwartung: Die Buttons tragen den Masque-Skin, Masque zeigt
        unter EldoUI die Gruppe „Consumable Bar“, Anzahl und Abklingzeit sind lesbar.
      - Buttongröße der Leiste ändern: Der Skin passt sich an.
      - Dasselbe für die Totemleiste (als Schamane, mit Auswahlmenüs und Abklingleiste) und für Quickdraw (Menü
        öffnen).
      - UI-Skalierung ändern: Kein dunkler EldoUI-Rahmen erscheint über dem Skin.
      - Schalter aus und `/reload`: wieder EldoUIs eigenes Aussehen.
      - Danach `/eui errors`: keine Lua-Fehler.
- **Info-Bar liest LDB, stellt aber nichts bereit:** kein `NewDataObject` im Code, Titan Panel kann keine
  EldoUI-Blöcke zeigen. Aufwand klein.
  - **Umgesetzt (C2):**
    - Auswahl: Der Spieler wählt bis zu acht Info-Bar-Blöcke (Info Bar › Datatexts, unter „Other addons
      (LibDataBroker)“: „Block 1 for other addons“ usw.). Die Zeilen erscheinen erst, wenn ein Addon
      LibDataBroker geladen hat, sonst steht dort ein Hinweis.
    - Jeder gewählte Block wird ein Datenobjekt „EldoUI: <Block>“ mit Text, Name, Icon, Tooltip und Klick. Das
      macht `Modules/InfoBar/Broker.lua`.
    - Warum nicht alle Blöcke: Manche Displays (ChocolateBar) setzen jedes neue Objekt auf ihre Leiste. Gut 60
      EldoUI-Blöcke auf einen Schlag wären zu viel. Außerdem muss jeder angebotene Block ständig aktuell gehalten
      werden, weil ein Display nicht sagt, was es zeigt.
    - Aktualisierung wie auf der Leiste: bei den Events des Blocks, im Poll-Takt (1 s oder der eigene) und wenn
      die Info-Bar ihn per Name auffrischt (Post, Würfe usw.).
    - Geheime Texte (im Kampf) werden nicht weitergegeben, weil die Bibliothek jeden neuen Wert mit dem alten
      vergleicht. Das Objekt behält dann seinen letzten lesbaren Text.
    - Klicks: Ein Klick im Display macht dasselbe wie auf dem Block. Im Kampf gilt dieselbe Regel: Nur Blöcke
      mit `combatClick` reagieren, sonst erscheint „Not in combat.“ am Display. Menüs öffnen am Knopf des
      Displays.
    - Ein Block, der aus der Liste genommen wird, oder das ausgeschaltete Modul: Das Objekt zeigt „Off“, denn
      die Bibliothek kann Objekte nicht zurücknehmen. Bis zum Reload bleibt es in der Liste des Displays.
    - Die Bibliothek bringt jedes Display selbst mit, EldoUI liefert sie nicht. Lädt das Display nach EldoUI,
      findet `ADDON_LOADED` sie. Ein Name, den schon ein anderes Addon benutzt, wird nicht angefasst.
    - In `InfoBar.lua`:
      - Die Tooltip-Zeilen stehen jetzt in `TooltipLines`, das die Leiste und die Objekte teilen.
      - `UpdateButton` übergeht Frames ohne `dataName`: Ein Klick im Display gibt dessen Frame an Blöcke weiter,
        die sich danach selbst auffrischen (Speicher, Lautstärke, Gold).
      - Die Brücke, die fremde LDB-Feeds liest, überspringt EldoUIs eigene Objekte. Sonst kämen sie als
        „LDB: EldoUI: …“ zurück.
    - Test: `tools/infobar/test_broker.lua` (läuft in `tools/ci/check_all.sh tests`, 57 Prüfungen). Er lädt
      `Broker.lua` ganz und die geänderten Teile von `InfoBar.lua`. Dazu kommt ein Modell von LibDataBroker-1.1,
      das wie die Bibliothek Werte vergleicht und bei einem geheimen Wert scheitert.
    - Grenzen:
      - Das Mausrad hat in LibDataBroker kein Gegenstück.
      - Der Ruhestein-Block zeigt seinen Text, ein Klick benutzt ihn aber nicht. Das geht nur über den
        geschützten Knopf auf EldoUIs Leiste.
      - Die Optionstexte waren zuerst nur englisch; seit A2 sind sie auch deutsch.
    - Im Spiel prüfen, mit Titan Panel oder ChocolateBar:
      - Info Bar › Datatexts: „Durability“ und „Time“ als Block 1 und 2 wählen. Erwartung: Im Display erscheinen
        „EldoUI: Durability“ und „EldoUI: Time“. Die Uhr läuft mit, die Haltbarkeit ändert sich nach einem Tod
        bzw. beim Reparieren.
      - Maus darüber halten: derselbe Tooltip wie auf der Leiste.
      - Klick auf „Durability“: Das Charakterfenster öffnet sich. Im Kampf erscheint stattdessen „Not in combat.“.
      - Block 1 wieder leeren: Der Block zeigt „Off“ und ist nach `/reload` weg.
      - Danach `/eui errors`: keine Lua-Fehler.
- **Doku veraltet:** README nennt 0.7.1000; `CHANGELOG.md:3` hat einen verirrten Punkt; `.github/CONTRIBUTING.md`
  sagt „PRs cannot be merged“. Aufwand klein.
  - **Umgesetzt (C3):**
    - README: „0.7.1000“ ist kein Fehler im eigentlichen Sinn. Es ist EldoUIs Ausgangsstand für Profile und
      Presets. Upstream hat README und Wiki für 0.7.2000 und 0.7.2001 bewusst so gelassen (der Upstream-README
      von 0.7.2000 sagt dasselbe). Statt den Upstream-Text umzuschreiben, erklärt der Fork-Hinweis die Zahl und
      verweist auf CHANGELOG und `docs/wiki/current-release.md`. Das hält spätere Upstream-Importe konfliktarm (D1).
    - Im Original-Text geändert, weil es für den Fork falsch war: Sprachen nennen jetzt Deutsch; der Link für
      Fehlerberichte führt wie der Report-Knopf im Spiel (D3) zu diesem Repo.
    - CHANGELOG: Die verirrte Zeile („Pick the spell and rank each class buff reminder asks for…“) kam mit dem
      Upstream-Commit „EldoUI 0.7.1001“ (10.11.) in die damalige [Unreleased]-Liste, aus der 0.7.2000 wurde.
      Sie steht jetzt unter 0.7.2000 › Auras and cooldowns › New, in `CHANGELOG.md` und dem identischen
      `EldoUI/CHANGELOG.md`.
    - CONTRIBUTING: Fork-Hinweis oben. Einleitung und „Pull requests“ beschreiben den Fork: Code liegt hier,
      Änderungen per PR mit den Prüfungen aus `tools/ci/README.md`. Journal-Daten gehen wie der Link im Spiel an
      EldoUIs Formular.
    - Nicht geändert: Das Wiki (`docs/wiki/`) und `.github/SUPPORT.md` verweisen weiter auf Upstream. Das passt,
      weil Upstream sie pflegt. Die Issue-Vorlagen sind Upstreams. In diesem Repo ist das Fehlerformular für
      den Report-Knopf nötig, die anderen schaden nicht.
- **Versionsgrenzen bei Integrationen:** Ace3-Skins nur bis AceGUI-Minor 41 (`EldoUI/Modules/SkinsAddons.lua:29`).
  Bei Addon-Updates prüfen.
- **C5 Combat Text: Stil „Kräftig“:** Der Nutzer fand den Combat Text im Spiel lieblos (15.11.2026, Stil
  „Plakettenfokus“: dünne Kontur, gleichmäßige Bewegung, normale Treffer auf der Plakette rot wie eigener
  Schaden, Krits nur etwas größer). Aus einem bewegten Entwurf mit drei Varianten wählte er „Kräftig“.
  - **Umgesetzt:** neue Stil-Vorlage „Kräftig“ (`Punchy`, `Modules/CombatText/Options.lua`), dazu:
    - EldoUIs Schrift Anton, dicke Kontur, Textschatten (`scroll.shadow`, `plates.shadow`, `M.SetTextShadow`).
    - Haftende Zeilen und kritische Plakettentreffer blitzen weiß auf und nehmen in 0,35 s ihre Farbe an
      (`scroll.flash`, `plates.flash`, `M.FlashColor`).
    - Neue Bewegungen (`Animations.lua`): „Wurf“ für Scroll-Zeilen (schnell los, dann langsamer, kurz größer),
      „Wumms“ für haftende Zeilen (doppelt so groß, kurz unter Normalgröße, Ruckeln), „Wurf“ für Plaketten
      (zur Seite geworfen, steigt schnell, sinkt am Ende; Krits springen darüber heraus und bleiben länger).
    - Plakettenfarben „Elfenbein, kritische Treffer golden“ (`plates.colorMode = "warm"`): normale Treffer
      elfenbein, Krits gold, Zauberschulen in ihrer Farbe. Schrift und Kontur der Plaketten sind jetzt einstellbar.
    - Zusammengefasste Treffer können das „×3“ grau schreiben (`scroll.countGray`).
    - Alles Neue ist eine eigene Einstellung und standardmäßig aus. Andere Vorlagen schreiben sie nicht, beim
      Anwenden setzt `E:ApplyStyle` sie also auf den Standard zurück: Die alten Stile sehen aus wie vorher.
    - Grenzen des Spiels: Die Größe einer Zahl kann nicht vom Schaden abhängen (Werte sind im Kampf geheim),
      und Treffer nennen keinen Zauber, also keine Symbole pro Treffer.
    - Deutsche Texte in `EldoUI_Locale_deDE/Fork.lua`.
  - **Test:** `tools/combattext/test_punchy.lua` (läuft in `tools/ci/check_all.sh tests`). Er lädt
    `Animations.lua` ganz und schneidet die Standards (`Core.lua`), Zeilentext, Schulfarben, Schatten, Blitz und
    Updater (`Engine.lua`), die Plakettenfarben (`Plates.lua`) und die Stil-Liste (`Options.lua`) heraus.
    Geprüft: Form der drei neuen Bewegungen, die alten sind noch da; eine stehende Zeile kostet nach dem
    ersten Bild keinen Aufruf, kein `ClearAllPoints`; Blitz von Weiß zur Farbe; Schatten; grauer Zähler, auch
    mit geheimer Zahl; Plakettenfarben neu und alt; „Kräftig“ schreibt nur vorhandene Einstellungen, nennt
    Bewegungen der richtigen Art und eine mitgelieferte Schrift; alle anderen Stile bleiben beim alten Look.
  - **Im Spiel prüfen:** `/eui` → Combat Text → Vorlagen → „Kräftig“ anwenden, dann `/eui sct test` und kämpfen.
    Erwartung: Anton-Zahlen mit Schatten, Krits blitzen weiß und springen heraus, Treffer auf der Plakette
    elfenbein, Krits gold; keine Lua-Fehler. Danach eine andere Vorlage wählen: alter Look ohne Schatten.
  - **Im Spiel geprüft (15.11.2026):** „Kräftig“ angewendet, Test und Kampf: gefällt dem Nutzer („Passt so“), keine
    Einträge im Fehlerlog. Der Gegentest mit einer anderen Vorlage steht noch aus.
- **C6 RestedXP im deutschen Client:** Der Nutzer spielt mit den gekauften RestedXP-Guides (nur Englisch) und hatte
  das Gefühl, dass sie sich mit dem deutschen Forever-Client beißen (16.11.2026). Geprüft: RestedXP Guides v4.11.36 im
  Forever-Ordner, die 198 gekauften Guides aus RestedXPs Guide-Speicher (`WTF/…/SavedVariables/RXPGuides.lua`, nur
  lokal ausgewertet, nichts davon im Repo) und die NPC-Namen aus QuestieDB.
  - **Gefunden** (alles ohne Fehlermeldung, es passiert nur nichts):
    - Zielnamen: Die gekauften Guides haben rund 16.800 Einträge in `.target`, `.mob` und `.unitscan` mit englischen
      NPC-Namen. 556 Namen (rund 3.100 Einträge) heißen im deutschen Client anders und fehlen in RestedXPs eigener Liste
      (`locale/NPCnames.lua`). Zielmakro, Zielknöpfe, Plakettenmarkierung und Rare-Alarm finden diese NPCs nicht.
    - Guide-Kette: Die Gratis-Guides 1–22 laden auf Deutsch, mit eigenen Gruppen („RestedXP Forever Route (H)“,
      „RestedXP Forever Dungeonführer (H)“). Die gekauften bleiben in den englischen Gruppen und beginnen bei 21/22.
      Sechs „nächster Guide“-Verweise am Ende der Gratis-Guides laufen ins Leere (z. B. „22-24 Hügellandhof“ statt
      „22-24 Hillsbrad“); im englischen Client keiner.
    - Gruppennamen: RestedXPs deutsche Liste (`locale/deDE.lua:353-356`) übersetzt „RestedXP Forever Guide“ mit
      „Dungeonführer“ und „RestedXP Forever Dungeon Guide“ mit „Dungeon Dungeonführer“. Im Guide-Menü heißt die gekaufte
      Route deshalb wie der Gratis-Dungeonguide. Die Standardgruppe (`DB/forever/db.lua`) kommt aus diesem Text: Der
      Guide-Assistent bietet für die Open-World-Route den Dungeonguide an und für die Dungeon-Route gar nichts. Milka
      stand deshalb im Dungeonguide.
    - Levelstatistik: RestedXP erkennt Quest-Erfahrung nur am englischen Anfang „You“; im deutschen Client zählt sie
      zusätzlich als Erfahrung von Gegnern.
    - Sprachunabhängig (über IDs) und in Ordnung: Quests, Ruhestein, Zonen, Flugpunkte, Händler, Lehrer,
      Gesprächsoptionen, Gegenstände.
  - **Umgesetzt:** neuer Schalter „Fit RestedXP to this game language“ / „RestedXP an die Spielsprache anpassen“
    (`rxp.locale`, Standard an) im RestedXP-Reiter der Integrationen, sichtbar nur auf einem nicht-englischen Client mit
    RestedXP. Code in `EldoUI/Modules/IntegrationsRXPLocale.lua`. Das ist die einzige Stelle, an der EldoUI Funktionen
    eines anderen Addons umhüllt (Regel oben in `Integrations.lua` ergänzt). Jede Hülle ruft zuerst RestedXPs eigene
    Funktion und füllt nur Lücken. Ausgeschaltet (oder Integration bzw. Modul aus) gibt sie RestedXPs Antwort
    unverändert weiter. Dateien und gespeicherte Einstellungen von RestedXP bleiben unberührt.
    - `GetCreatureName`: Namen, die RestedXP englisch lässt, kommen aus QuestieDB (`LibQuestieDB.Npc`, Vertrag 4):
      englischer Name → NPC → deutscher Name. Die englischen Namen werden einmal pro Sitzung nach dem Login in Schritten
      gelesen (500 NPCs alle 0,05 s, nicht im Kampf), danach baut RestedXP seine Zielliste neu. Ohne QuestieDB bleibt
      RestedXPs Liste.
    - `GetGuideTable`: Einen Guide, den RestedXP in einer deutschen Gratis-Gruppe nicht findet, sucht EldoUI in der
      englischen Gruppe: unter dem Namen des gekauften Guides (feste Tabelle der Übergänge) oder über den Stufenbereich,
      wenn genau ein nutzbarer Guide passt.
    - `GetActiveGuidesByGroupNameOrId`: Deutsche Gratis-Gruppe und englische Gruppe stehen im Guide-Assistenten zusammen
      (eine Route von 1 bis 60).
    - Die vier falschen Gruppennamen bekommen die Namen der deutschen Gratis-Gruppen, so wie RestedXPs französische und
      spanische Liste es machen; die Standardgruppe ebenso. Nur Texte mit genau RestedXPs falschem Wortlaut, ausgeschaltet
      kommen sie zurück. Im Guide-Menü steht „RestedXP Forever Route (H)“ danach zweimal (Gratis 1–22, gekauft ab 21):
      so zeigt RestedXP das in den anderen Sprachen auch.
    - Levelstatistik: Die Quest-Meldungen der Spielsprache (Spieltexte `COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED…`) zählen
      nicht mehr als Gegner-Erfahrung.
    - Andere Sprachen bekommen Zielnamen und Levelstatistik; Daten für Gruppen und Guide-Kette gibt es nur für Deutsch.
    - Deutsche Texte in `EldoUI_Locale_deDE/Fork.lua`.
  - **Test:** `tools/integrations/test_rxp_locale.lua` (läuft in `tools/ci/check_all.sh tests`). Er lädt die echte Datei
    in ein Modell von RestedXP (nach dem Verhalten von v4.11.36 nachgebaut, kein RestedXP-Code) und von QuestieDB.
    Geprüft: Zielnamen aus QuestieDB erst nach dem Lesen, in Schritten und nicht im Kampf; RestedXPs eigene Liste und
    gleiche Namen bleiben; das „*“ vor einem Namen; NPC-IDs; mehrere NPCs mit einem englischen Namen; ohne QuestieDB
    oder mit falschem Vertrag nichts. Guide-Kette über die bekannten Namen und den Stufenbereich, nie zu einem Guide,
    den die Figur nicht nutzen kann, und nicht, wenn zwei passen. Der Assistent listet Gratis und gekauft zusammen.
    Gruppennamen und Standardgruppe ändern sich nur, solange sie RestedXPs falsche sind, und kommen zurück.
    Quest-Erfahrung auf Deutsch zählt nicht als Gegner. Ausgeschaltet, Modul aus oder englischer Client: RestedXP
    antwortet wie vorher. Ein französischer Client bekommt Namen und Statistik, aber nicht die deutschen Guide-Daten.
  - **Im Spiel prüfen:**
    1. `/reload`, ein paar Sekunden warten, `/eui` → Integrationen → RestedXP. Erwartung: Schalter „RestedXP an die
       Spielsprache anpassen“ an, darunter „Zielnamen: bisher … mit QuestieDB übersetzt.“
    2. Ohne Laufen, eine Zeile: `/run local r=LibStub("AceAddon-3.0"):GetAddon("RXPGuides") print(r.GetCreatureName("Thistlefur Shaman"),(r.GetGuideTable("RestedXP Forever Route (H)","22-24 Hügellandhof") or {}).name)`
       Erwartung: „Schamane der Distelfelle“ und „22-24 Hillsbrad“.
    3. Defron in „26-28 Ashenvale“: bei einem Schritt mit Distelfell-Gegnern oder Geisterpfotenalpha das Makro
       „RXPTargeting“ ansehen (deutsche Namen nach `/targetexact`) und den Zielknopf drücken: Er trifft.
    4. RestedXPs Guide-Menü: Gruppen „RestedXP Forever Route (H)“ und „RestedXP Forever Dungeonführer (H)“, kein
       „Dungeon Dungeonführer“ mehr.
    5. Milka: RestedXPs Guide-Assistent → Dungeon-Route: Die Liste ist nicht leer. Open-World-Route: bietet die Route an,
       nicht den Dungeonguide.
    6. Danach: Fehlerlog (`EldoUIErrorsDB`) ohne neue Einträge. Die Guide-Kette selbst zeigt sich erst bei Stufe 21/22
       (Milka); Punkt 2 prüft sie vorher.
  - **Im Spiel geprüft (16.11.2026, Defron, Stand `6a2c479` in den AddOns-Ordner kopiert, Client neu gestartet):**
    - 1.: Der Schalter steht im RestedXP-Reiter, laut Nutzer „sieht alles sauber aus“. Ob die Statuszeile die Zahl der
      übersetzten Namen zeigte, hat er nicht eigens gesagt.
    - 2.: Die `/run`-Zeile zeigt „Schamane der Distelfelle“ und „22-24 Hillsbrad“.
    - 3.: Zielmakro in „26-28 Ashenvale“: funktioniert bisher.
    - 4.: Im Guide-Menü stehen „RestedXP Forever Route (H)“ (zweimal, Gratis und gekauft) und „RestedXP Forever
      Dungeonführer (H)“, kein „Dungeon Dungeonführer“ mehr.
    - 6.: Nach `/reload` kein Eintrag im Fehlerlog aus der Zeit nach dem Einspielen. Der jüngste Eintrag stammt aus
      Sitzung 59 (16.11. 00:18, vor dem Einspielen) und hat mit C6 nichts zu tun, siehe F22 in `fehler.md`.
    - Noch offen: Guide-Assistent mit Milka (5., der Nutzer prüft das später, Milka ist ein Bankcharakter) und die
      Guide-Kette selbst bei Stufe 21/22.
- **C7 Leisten-Schnappschüsse: welche Aktionsleisten an sind:** Bis zum Forever-Hotfix vom 13.11.2026 haben sich
  mit Dual-Spezialisierung die Einstellungen der Aktionsleisten bei jedem Ausloggen zurückgesetzt („Fixed a bug that
  caused Action Bar settings to reset every time players who acquired Secondary Talents logged out“). Laut Timesaver
  (14.11.) meldete ein Spieler danach noch geleerte Leisten. Die Schnappschüsse sicherten Plätze, Makros, Tasten und
  das Layout des Bearbeitungsmodus, aber nicht die Schalter „Aktionsleiste 2 bis 8 anzeigen“.
  - **Umgesetzt** (`Modules/Snapshots.lua`): Ein Schnappschuss hält die sieben Werte von `GetActionBarToggles`, nur
    wenn das Spiel klar true oder false meldet. Neuer Teil „Welche Leisten an sind“ im Wiederherstellungsfenster und
    in den Optionen. Wiederherstellen setzt alle sieben mit einem Aufruf `SetActionBarToggles`, wie Blizzards
    Optionen (`Blizzard_SettingsDefinitions_Frame/ActionBars.lua`, Branch `forever`), und bietet danach das Neuladen
    an. EldoUI ruft `MultiActionBar_Update` bewusst nicht selbst auf: Es schreibt `VIEWABLE_ACTION_BAR_PAGES`, das
    `ActionBar_PageUp` beim Blättern liest, und aus Addon-Code wäre das im Kampf verseucht. Die Prüfung beim Einloggen
    zählt es als Zurücksetzen, wenn zwei oder mehr Leisten aus sind, die im Schnappschuss an waren, und keine neu an
    ist. Strings zum Teilen tragen die Werte mit, außerhalb der Prüfsumme, damit ältere Versionen neue Strings
    weiter annehmen. Test: `tools/snapshots/test_bar_toggles.lua` (31 Prüfungen, mit dem alten Code 11 Fehlschläge).
  - **Im Spiel prüfen:**
    1. Mit Blizzards Leisten (Aktionsleisten-Modul von EldoUI aus oder „Blizzards behalten“): `/eui snapshot take`.
    2. Unter Optionen → Aktionsleisten zwei Leisten ausschalten, dann `/eui snapshot restore 1`. Erwartung: Der Teil
       „Welche Leisten an sind“ ist angehakt und nennt „2 Leisten ändern sich“, der Tooltip die beiden Leisten.
    3. Wiederherstellen, dann über die Abfrage neu laden. Erwartung: Beide Leisten sind wieder da, im Fehlerlog kein
       `ADDON_ACTION_BLOCKED`. Danach im Kampf mit Umschalt + Mausrad bzw. Umschalt + Zahl blättern: Es geht.
    4. Mit „Wiederherstellung nach einem Zurücksetzen anbieten“: zwei Leisten aus, ausloggen, einloggen. Erwartung: Die
       Frage nennt „die Aktionsleisten … sind ausgeschaltet“.
- **C8 Kampfsimulation: Richturteil als Fernkampfangriff:** Forever-Hotfix vom 11.11.2026: „Judgement changed to now
  be considered a Ranged Attack … uses the Paladin's Ranged Hit chance“. Am 13.11. kam Richturteil des Befehls als
  Nahkampf zurück. Die Simulation (`EldoUI_LootSim`) würfelte Richturteil mit der Zauber-Trefferchance.
  - **Umgesetzt:** Richturteil (`Data.lua`, `rangedHit`) würfelt jetzt die Fehlschlagchance eines Fernkampfangriffs
    aus der Trefferchance (`Engine.lua`, `Fight:SpellLands`), ohne Ausweichen wie die anderen Fernkampfangriffe der
    Simulation. Schaden, Krit und Widerstand bleiben wie bei Zaubern, weil der Hotfix nur die Trefferchance nennt.
    Richturteil des Befehls betrifft die Simulation nicht: Die Variante mit Siegel des Befehls richtet nie.
    Test: `tools/lootsim/test_judgement.lua` (13 Prüfungen, ohne die Regel 5 Fehlschläge).
  - **Offen:** Ob ein Krit des Richturteils jetzt wie ein Fernkampf-Krit zählt, sagt der Hotfix nicht. Es gibt keinen
    Spieltest dafür, nur die Zahlen der Simulation.
- **C9 RestedXP: Schrittliste per Klick:** Der Nutzer levelt mit den gekauften RestedXP-Guides im klassischen
  Guide-Fenster auf einem 4K-Bildschirm (25.11.2026). Um den Text zu lesen, hat er das Fenster vergrößert. Danach
  füllt der ganze Guide die linke Seite. Gewünscht: nur der aktuelle Schritt und der Pfeil, die Liste aller Schritte
  bei Bedarf per Klick, am besten über einen Knopf im Knopfsammler der Minikarte. Kein Aufklappen beim Drüberfahren.
  - **Geprüft** (RestedXP-Code von GitHub, Tag v4.11.36 und Stand 24.11.2026, nur gelesen, nichts davon im Repo):
    RestedXP kann die Liste selbst einklappen, Option „Schrittliste anzeigen“ (Guide Window), Funktion
    `settings:SetStepListShown(bool)` in `SettingsPanel.lua`. Die Liste ist die Höhe von `RXPFrame`, gespeichert als
    `profile.frameHeight`; bei 10 ist sie eingeklappt, ab 35 sichtbar (`IsStepListShown`). Beim Aufklappen setzt
    RestedXP die Höhe auf seinen Standard 125 (`addon.height`) zurück, die eigene Höhe des Spielers geht verloren.
    Guides mit `hidewindow` haben keine Liste, dort tut der Schalter nichts. `RXPFrame` enthält keine geschützten
    Knöpfe. Für die Schriftgröße gibt es RestedXPs eigene Option „Schriftgroesse des Guides“ (Standard 9, bis 18,
    Neuladen): Auf 4K zeichnet EldoUI die 1440p-Fläche (1 Einheit sind 1,5 Pixel), Schrift 9 ist dort sehr klein.
    Darauf hat der Nutzer in der Antwort einen Hinweis bekommen; EldoUI ändert sie nicht.
  - **Umgesetzt:**
    - `EldoUI/Modules/Minimap.lua`: neue Schnittstelle `E:AddMinimapButton(key, spec)` und
      `E:RefreshMinimapButton(key)` für Minimap-Knöpfe anderer EldoUI-Module. Gezeichnet wie der EldoUI-Knopf
      (`Badge.Draw`, der EldoUI-Knopf nutzt sie jetzt auch), im Knopfsammler direkt nach dem EldoUI-Knopf, in
      „Schaltflächen verwalten“ mit eigenem Namen, mit ausgeschaltetem Knopfsammler am Kartenrand und dort
      ziehbar (Winkel je Knopf in `ownAngles`). Verschwindet mit dem Minimap-Modul und im Minikarten-Overlay.
    - `EldoUI/Modules/Integrations.lua`, Abschnitt „RestedXP's step list on a click“: Knopf „RestedXP-Schrittliste“
      (Schriftrolle, eingeklappt grau) und Taste „RestedXPs Schrittliste ein-/ausblenden“ (`ELDOUI_RXP_STEPLIST` in
      `Bindings.xml`). Beide rufen RestedXPs eigenen Schalter, nur auf Klick. EldoUI merkt sich die Höhe der sichtbaren
      Liste je RestedXP-Profil (`rxp.listHeights`, Profilname aus `GetSettingsDB`): beim Einklappen und bei jeder
      Größenänderung von `RXPFrame` mit sichtbarer Liste (`OnSizeChanged`, also auch nach RestedXPs eigenem Schalter
      und einem Alt-Ziehen). Beim Aufklappen gibt es sie zurück (`profile.frameHeight` und die Fensterhöhe, wie
      RestedXPs Größenänderung selbst). Im neuen Guide-Fenster nur der Schalter, es hat seine eigene Höhe. Ohne
      geladenen Guide und bei einem Guide ohne Liste bleibt alles, wie es ist, mit einer Chatzeile. Das graue Symbol
      folgt auch RestedXPs eigenem Schalter. Strg-Klick öffnet die Einstellung. Neuer
      Schalter „Schrittlisten-Schaltfläche an der Minikarte“ (`rxp.listButton`, Standard an) im RestedXP-Reiter.
      Regel oben in `Integrations.lua` ergänzt. Der Platz des Guides passt sich an, weil EldoUI die Größe des
      Fensters schon verfolgt (`HookRXP`, `OnSizeChanged`).
    - Deutsche Texte in `EldoUI_Locale_deDE/Fork.lua`.
  - **Test:** `tools/integrations/test_rxp_steplist.lua` (läuft in `tools/ci/check_all.sh tests`, 72 Prüfungen). Er
    startet ganz EldoUI im Offline-Spiel (`tools/harness/wow.lua`) neben einem Modell von RestedXP (nach v4.11.36
    nachgebaut, kein RestedXP-Code: Schalter, Profilname, `BottomFrame.UpdateFrame` beim nächsten Update, dazu
    `OnSizeChanged` wie im Spiel). Geprüft: Knopf im Knopfsammler direkt nach dem EldoUI-Knopf, auch vor dem Knopf
    eines anderen Addons, der zuerst gefunden wurde, und in „Schaltflächen verwalten“, dort auf der Karte behalten;
    Klick klappt ein (Fenster 28 hoch), der nächste gibt 400 statt 125 zurück; ohne gespeicherte Höhe RestedXPs
    Standard; RestedXPs eigener Schalter und Alt-Ziehen dazwischen (600 gemerkt, Symbol folgt); je Profil die eigene
    Höhe; Taste; Strg-Klick und sein Hinweis im Tooltip; kein Guide geladen, Guide ohne Liste; Kampf mit geschütztem
    Fenster wartet; neues Fenster; Knopf weg mit Integration, eigenem Schalter, Integrations- und Minimap-Modul und
    einem RestedXP ohne Schalter, danach wieder da; eine Aktualisierung ohne Änderung ruft kein Show; ein Knopf, den
    ein anderes Addon genommen hat, bleibt dort; Knopfsammler aus: am Kartenrand beim gespeicherten Winkel; keine
    Fehler. Gegen den Stand vor der Gegenprüfung schlagen 13 Prüfungen fehl (bricht dann ab), mit nur der alten
    `Minimap.lua` 2.
  - **Im Spiel prüfen:**
    1. Neue Version in den AddOns-Ordner kopieren, `/reload` reicht (keine neue Datei in der TOC, nur `Bindings.xml`
       geändert: Für die Taste das Spiel ganz neu starten).
    2. Knopfsammler der Minikarte öffnen. Erwartung: eine Schriftrolle „RestedXP-Schrittliste“ direkt nach dem
       EldoUI-Knopf, Tooltip „Klick: Die Liste aller Schritte einklappen …“.
    3. Klicken. Erwartung: Nur die Schrittkarte, der Guide-Name und der Pfeil bleiben, das Symbol wird grau. Der
       Guide bleibt an seinem Platz, oben bündig.
    4. Noch einmal klicken. Erwartung: Die Liste ist in der Höhe zurück, die sie vorher hatte.
    5. Tastaturbelegung > AddOns > EldoUI: „RestedXPs Schrittliste ein-/ausblenden“ belegen und drücken.
    6. Danach: `/eui errors` ohne neue Einträge.
  - **Gegenprüfung (25.11.2026, Wunsch des Nutzers):** Ein unabhängiger Prüf-Agent las die drei Commits und
    RestedXPs Code (v4.11.36 und aktueller Stand), ohne diesen Eintrag vorher zu kennen, und ließ alle Prüfungen
    laufen (grün). Keine Lua-Fehler, kein Taint, nichts ohne Klick; RestedXPs Verhalten ist richtig gelesen, der
    EldoUI-Knopf nach dem Umbau unverändert. Seine Befunde und was daraus wurde (Korrekturen in `8b4d37d`, jeder Fall
    im Test):

    | # | Befund | Schwere | Ergebnis |
    |---|---|---|---|
    | B1 | Die gemerkte Höhe lag im EldoUI-Profil (meist geteilt), RestedXPs Höhe gilt je Charakter: Charakter B überschrieb die Höhe von A | mittel | behoben: je RestedXP-Profil (`listHeights`) |
    | B2 | Gemerkt nur beim eigenen Einklappen: nach RestedXPs Schalter und Alt-Ziehen gab EldoUI eine alte Höhe zurück | klein–mittel | behoben: `OnSizeChanged` mit sichtbarer Liste |
    | B3 | Das graue Symbol folgte RestedXPs eigenem Schalter nicht | klein | behoben: nach jeder Größenänderung, beim Zeigen des Knopfs und mit dem Tooltip |
    | B4 | Mit einem anderen Knopfsammler-Addon holte jeder Klick den Knopf an den Kartenrand zurück | klein–mittel | behoben: platziert nur beim ersten Zeigen und im Layout des Moduls, wie der EldoUI-Knopf |
    | B5 | Bei offenem Minikarten-Overlay weckte jede Aktualisierung die Haken des Knopfsammlers (`SetShown` ohne Änderung) | klein | behoben: `SetShown` nur bei Änderung, im Overlay erst nach dem Schließen |
    | B6 | Der Test prüfte weniger als behauptet (Reihenfolge, Overlay, Kampf, Modul aus, Neu-Layout von RestedXP) | klein | erweitert (72 Prüfungen); das Overlay selbst läuft im Offline-Spiel nicht, geprüft wird das ausbleibende `Show` |
    | B7 | Regeln und Kommentare: Schreiben von `frameHeight` nicht als Ausnahme genannt, Version im Kopf, „10 or less“ | klein | korrigiert |
    | B8 | Deutsch: nach „Klick:“ klein, „RestedXP-Einbindung“ wie der Schalter | klein | korrigiert |
    | B9 | Ohne Guide die Meldung „zeigt keine Schrittliste“; kein Strg-Hinweis im Tooltip nach dem Klick; Kampfweg über `Queue`; Modul aus mit falscher Meldung | klein | behoben: eigene Meldung „Kein RestedXP-Guide geladen.“, Hinweis wieder da, `E:RunOutOfCombat`, Meldung nennt das Modul |

    Die Zeile `addon.updateBottomFrame = true` nach dem Zurückgeben der Höhe ist doppelt (RestedXPs Schalter setzt sie
    schon, sein Update läuft erst danach) und bleibt als Absicherung; der Test kann sie nicht unterscheiden.
- **C10 RestedXP: Größen passend zu EldoUI:** Aus der Frage nach weiteren Ideen zu C9 (25.11.2026); der Nutzer
  wählte diesen Punkt und C11. RestedXP zeichnet Guide-Text und Pfeiltext standardmäßig mit 9 UI-Einheiten. EldoUI
  zeichnet auf jedem Bildschirm seine 1440er-Fläche, auf 4K sind das rund 13 Pixel; EldoUIs eigener Text hat 13
  Einheiten (`E.tokens.size.body`, mal „Große Schrift“, `E:TextScale`).
  - **Umgesetzt** (`Modules/Integrations.lua`, Abschnitt „RestedXP's sizes to fit EldoUI's text“): neue Änderung
    `rxpSize` im Modell der Änderungen an fremden Einstellungen (wie die Schrittkarte: vorher fragen, RestedXP-Profil
    nennen, Rückgängig). Sie setzt in RestedXPs Profil `guideFontSize` und `arrowText` auf EldoUIs Textgröße
    (gerundet, in RestedXPs Grenzen 9–18 und 5–20). `arrowScale`, `activeItemsScale` und `activeTargetScale` wachsen im
    selben Maß (13/9, also 145 %, in 5-%-Schritten und RestedXPs Grenzen). Eine andere Fensterskalierung als 100 % geht auf
    100 % zurück, sonst würde das Fenster doppelt wachsen. Danach ruft EldoUI RestedXPs `settings:LoadScales()`, setzt
    die Pfeilschrift wie RestedXPs eigene Option und bietet ein Neuladen an, aber nur, wenn die Guide-Schrift jetzt
    anders ist als die, mit der RestedXP sein Fenster gebaut hat. Das Modell der Änderungen kennt dafür neu
    `Default(target, field)`: Ein AceDB-Profil speichert keinen Wert, der dem Standard gleicht, und wirft ihn beim
    Ausloggen weg; Plan und Rückgängig vergleichen deshalb, was RestedXP liest (auch Standards aus einem Profil, das
    RestedXP für neue Charaktere kopiert), nicht, was gespeichert ist. Die Frage zeigt Schriftgrößen als Zahl und
    Skalierungen in Prozent. Neue Zeilen im RestedXP-Reiter unter „RestedXPs eigene Einstellungen“: Status, „Größen
    passend zu EldoUI“ und „Größenänderung rückgängig machen“. Geprüft an RestedXP v4.11.36 (`SettingsPanel.lua`:
    Optionen, Grenzen, `LoadScales`).
  - **Test:** `tools/integrations/test_rxp_parts.lua` (zusammen mit C11, 82 Prüfungen): Plan mit allen Werten ab
    RestedXPs Standard und dem Profilnamen; Prozent in der Frage, auch 100 % und 200 %; Fensterskalierung nur, wenn
    nicht 100 %, auch aus RestedXPs Profilstandards; „Große Schrift“ 140 %; Anwenden mit `LoadScales`, Pfeilschrift
    und Neuladen-Angebot; Ausloggen wie AceDB (100 % weg), danach nichts neu anzubieten und Rückgängig gibt 130 %
    zurück; ein seitdem selbst geänderter Wert bleibt und wird genannt; Neuladen nur, wenn sich die Guide-Schrift
    gegenüber dem Aufbau ändert; Optionszeilen; ohne RestedXP-Einstellungen nichts.
  - **Im Spiel prüfen:** `/eui` → Integrationen → RestedXP → „Größen passend zu EldoUI“. Erwartung: Die Frage nennt
    Schriftgröße des Guides 9 → 13, Pfeilschrift 9 → 13, Skalierungen 100 % → 145 % und das Profil. Anwenden, neu laden:
    Guide-Text und Pfeil sind lesbar groß. Danach „Größenänderung rückgängig machen“: alles wie vorher, auch eine
    eigene Fensterskalierung.
- **C11 RestedXP: Pfeil und Fenster im Layout:** EldoUI platzierte nur das Guide-Fenster (`EldoUI_RXP`). RestedXPs
  Pfeil (`RXPG_ARROW`), das Fenster für aktive Gegenstände (`RXPItemFrame`) und das Ziel-Fenster (`RXPTargetFrame`,
  beide mit sicheren Knöpfen, beide mit jedem der zwei Guide-Fenster) standen, wo RestedXP sie hinsetzt. RestedXP
  speichert ihre Lage in seinem Profil (`framePositions`, beim Ausloggen und nach dem Ziehen aus den Punkten gelesen,
  beim Einloggen und Profilwechsel mit `settings:LoadFramePositions` zurückgesetzt).
  - **Umgesetzt:**
    - `Data/AddonFit.lua`: neuer Adapter `guideParts` („RestedXP-Pfeil und -Fenster“) im Addon-Fit, nur solange
      EldoUI RestedXPs Guide platziert (Integration an, RestedXP als Guide, „Mit dem Layout platzieren“). Sonst lässt
      EldoUI RestedXP in Ruhe, wie der Reiter sagt. Der Pfeil geht mit seiner Oberkante knapp unter den Platz `arrow`:
      EldoUIs eigener Pfeil (Wegpunkt per /way, Eldostars Ziel, der Leichenpfeil als Geist) behält den Platz, so
      liegen die beiden nie übereinander. TomTom ist früher registriert und behält den Platz, wenn der Spieler es für
      Wegpunkte gewählt hat. Die beiden Fenster gehen auf zwei neue Plätze `rxpItems` und `rxpTargets`, ohne
      Skalierung, nicht, solange der Guide für die Einrichtung unter dem Spielerrahmen wartet. Das Ziel-Fenster erst,
      wenn es eine Größe hat (vor dem ersten Ziel keine). Nach RestedXPs `LoadFramePositions` und
      `ResetArrowPosition` platziert der Fit neu.
    - `Modules/Integrations.lua`: zwei neue Mover „RestedXP: aktive Gegenstände“ und „RestedXP: Ziele“. Sie hängen am
      Mover des Guides (oben rechts daneben, Ziele darunter mit Platz für den Titel des Ziel-Fensters) und haben die
      Größe, die die Fenster in RestedXPs Skalierung zeigen. Jedes Layout setzt sie deshalb neben seinen Guide-Platz.
      Nach jedem Platzieren und Ziehen des Guides und nach Größen- und Skalierungsänderungen der Fenster platziert
      der Fit neu.
    - `Core/AddonFit.lua`, für alle Adapter: Eine Zeile, die ihren Platz verliert (ein anderes Addon bekommt ihn,
      oder `free` sagt nein), gibt ihr Fenster zurück, wie der ganze Adapter beim Ausschalten (`Fit:ReleaseRow`).
      Ziehen verschiebt den Mover nur noch bei echter Bewegung, denn RestedXP beendet jeden Klick mit
      `StopMovingOrSizing`, und nur für Fenster, die der Fit gerade hält. „Vom Spieler verschoben“ gilt pro Zeile.
      Die Seite „Andere Addons“ nennt nur die Plätze, die ein Addon wirklich hat. Ein Fenster, das der Spieler vor
      dem Fit platziert hat, bleibt dort; neu ist dafür „Auf den Layout-Platz setzen“ auf der Seite
      (`Fit:TakeOver`).
    - Wie immer im Fit: nur außerhalb des Kampfs und nie im Bosskampf, Schalter „RestedXP-Pfeil und -Fenster
      platzieren“ auf der Seite „Andere Addons“, beim ersten Platzieren ein Hinweis mit Rückgängig.
    - Deutsche Texte in `EldoUI_Locale_deDE/Fork.lua`.
  - **Test:** `tools/integrations/test_rxp_parts.lua`: Adapter erkannt und benannt; Pfeil knapp unter dem Pfeil-Platz,
    Gegenstände und Ziele auf ihren Plätzen; Seite nennt die Plätze; Mover neben dem Guide, Mover der Gegenstände so
    groß wie das Fenster bei 145 %; nach `LoadFramePositions` neu platziert; Klick ohne Bewegung verschiebt nichts,
    Ziehen den richtigen Mover; gesperrter Platz: nur dieses Fenster bleibt; im Kampf nichts, danach schon; ein
    anderes Addon zuerst auf dem Pfeil-Platz: RestedXPs Pfeil zurück, Seite nennt den Platz nicht mehr, Ziehen
    verschiebt nichts, Platz frei: wieder da; Guide nicht von EldoUI platziert und Integration aus: alle drei zurück,
    Grund auf der Seite; Guide wartet auf die Einrichtung: nur der Pfeil; ein selbst platzierter Pfeil bleibt, bis
    „Auf den Layout-Platz setzen“. Gegenproben: Gegen den Stand vor der Gegenprüfung 33 Fehlschläge; elf einzeln
    wieder eingebaute Fehler (u. a. kein Zurückgeben, Ziehen bei jedem Klick, Pfeil über EldoUIs Pfeil, feste
    Mover-Größe, Neuladen jedes Mal) je mindestens einer.
  - **Im Spiel prüfen:**
    1. Neue Version kopieren, `/reload`. Erwartung: einmal der Hinweis, dass das Layout „RestedXP-Pfeil und -Fenster“
       platziert hat. RestedXPs Pfeil steht knapp unter dem Platz des Wegpunktpfeils, aktive Gegenstände rechts oben
       neben dem Guide, Ziele darunter.
    2. War eines davon in RestedXP schon verschoben: Es bleibt; `/eui addons page` → „Auf den Layout-Platz
       setzen“.
    3. `/eui move`: Mover „RestedXP: aktive Gegenstände“ und „RestedXP: Ziele“ neben dem Guide, verschiebbar. Ein
       Klick auf RestedXPs Pfeil verschiebt nichts; Ziehen und `/reload`: Er bleibt am neuen Platz.
    4. Ein Quest mit Gegenstand im Kampf annehmen: Das Fenster rückt erst nach dem Kampf an seinen Platz. Kein
       `ADDON_ACTION_BLOCKED` in `/eui errors`.
  - **Gegenprüfung von C10 und C11 (25.11.2026, Wunsch des Nutzers):** Ein unabhängiger Prüf-Agent las die Commits
    `4a50a5d`, `9df8a1d` und `f3b1b83` und RestedXPs Code (v4.11.36 und aktueller Stand), ohne diese Einträge vorher zu
    kennen, und ließ alle Prüfungen laufen (grün). Keine Lua-Fehler, kein Taint; Werte und Grenzen, LoadScales und
    Pfeilschrift, das Ziel-Profil, die Reihenfolge gegenüber TomTom und RestedXPs Login sowie die Mover-Listen sind in
    Ordnung. Seine Befunde und was daraus wurde (Korrekturen in `d25ae5e` und `fe372f7`, jeder Fall im Test):

    | # | Befund | Schwere | Ergebnis |
    |---|---|---|---|
    | B1 | Rückgängig nach einem Neuladen: AceDB wirft das geschriebene 100 % weg, Rückgängig hielt es für vom Spieler geändert und gab 130 % nicht zurück | mittel–hoch | behoben: `Default` im Änderungsmodell |
    | B2 | Zeilen, die ihren Platz verlieren, wurden nie zurückgegeben (Fenster neben dem leeren Guide-Platz, RestedXPs Pfeil unter TomTom); die Seite nannte alle drei Plätze | mittel | behoben: `ReleaseRow`, Seite nennt nur gehaltene Plätze |
    | B3 | Der Pfeil wurde auch mit Integration aus oder Eldostar als Guide platziert und lag auf EldoUIs eigenem Pfeil | mittel | behoben: nur mit platziertem Guide, knapp unter dem Platz |
    | B4 | `ownSpot` übergeht, was der Spieler selbst platziert hat, und das lässt sich nach dem Ausloggen nicht mehr zurückholen | mittel | geändert: `ownSpot` entfernt, stattdessen „Auf den Layout-Platz setzen“ |
    | B5 | Das Ziel-Fenster überdeckt das Item-Fenster (feste Mover-Größe, Titel ragt 8 Einheiten hoch) | mittel | behoben: Mover so groß wie das Fenster, Abstand 24 |
    | B6 | Ein bloßer Klick wirkte wie Ziehen (Kette zum Guide gerissen, ohne Mover alles „verschoben“, Klick auf RestedXPs Pfeil verschob TomToms Mover) | klein–mittel | behoben: nur bei Bewegung, nur gehaltene Zeilen, „verschoben“ pro Zeile |
    | B7 | Ganze Skalierungen als nackte Zahl („to 1“, „to 2“) | klein | behoben |
    | B8 | Fenster neben dem leeren Guide-Platz, solange der Guide auf die Einrichtung wartet | klein | behoben |
    | B9 | Neuladen auch ohne neue Guide-Schrift; Kommentar „kein RXPItemFrame mit dem neuen Fenster“ falsch; Kopf veraltet; Standards aus RestedXPs Profilkopie; Ziel-Fenster ohne Größe als „geheim“ gemeldet; Status nannte den Ordner | klein | behoben; der Haken auf „Pfeil zurücksetzen“ bleibt (der Layout-Platz ist der Platz) |
    | B10 | Deutsch: „aktiven Ziele“, „eine andere Fensterskalierung als 100 %“, „stellt die früheren Werte wieder her“ | klein | korrigiert |
    | B11 | Testlücken zu B1 bis B8 | klein | ergänzt (82 Prüfungen) |
- **C12 Tooltip verschieben:** Wunsch des Nutzers (26.11.2026): Der Tooltip im Spiel soll sich verschieben lassen,
  er „klebt auf der rechten Seite“. Mit „Fest“ oder „Intelligent“ (Vorgabe) liegt der Tooltip auf dem Verschiebefeld
  „Tooltip“ (`EldoUI_Tooltip`), das die Einrichtung freischaltet (Blizzard-UI > Tooltips: Verschieben). Drei Gründe,
  warum es trotzdem festzusitzen schien:
  - Der Verschiebemodus öffnet in der Ansicht „Kampfmodus“. Dort fehlte das Feld (nicht in `COMBAT_MOVERS`), es stand
    nur unter „Alle Rahmen“, wie das Koordinatenfeld bei F25.
  - Der Tooltip hing immer mit seiner rechten unteren Ecke an der rechten unteren Ecke des Felds. Ein Feld links oder
    oben ließ ihn trotzdem nach links und oben wachsen.
  - „Intelligent“ setzte ihn bei offenen Taschen immer auf die Taschen, egal wo das Feld lag; die Taschen stehen rechts.
  - **Umgesetzt** (`Modules/Tooltip.lua`, Abschnitt „Anchor“):
    - Das Feld gehört zum Kampfmodus (`combat = true` beim Anlegen, wie die Minikarte).
    - `GrowPoint`: Der Tooltip wächst aus der Ecke des Ankerpunkts, den das Feld selbst hat, wenn es an einer Ecke
      oder Kante des Bildschirms hängt. Den wählt der Verschiebemodus nach dem Bildschirmdrittel, in dem das Feld liegt
      (`Measure`, `Core/Movers.lua`), und die Seite Positionen kann ihn setzen. Ein Feld an einem anderen („Anheften
      an“) oder von der Mitte aus gemessen (importierte Plätze) bekommt die Ecke aus dem Drittel, in dem es liegt
      (`ScreenCorner`). Links wächst er nach rechts, im oberen Drittel nach unten, in der Mitte von unten Mitte aus;
      sonst wie bisher nach oben. Die Plätze der Layouts sind rechts unten, dort ändert sich nichts.
    - „Intelligent“ setzt ihn nur noch auf die Taschen, wenn sie das Feld überdecken (`Overlaps`), oder wenn sich
      Taschen oder Feld nicht messen lassen (wie bisher).
    - Tooltip > Position hat „Verschieben“ (`E:MoveFrame`, wie bei der Klassenleiste): öffnet den Verschiebemodus und
      wählt den Kasten aus. Versteckt bei „Cursor“ und „Blizzard“, gesperrt ohne „Verschieben“ in Blizzard-UI. Der Text
      ist deutsch in `Fork.lua`.
  - **Test:** `tools/tooltip/test_tooltip_mover.lua` (44 Prüfungen, im ganzen Offline-Start): Feld im Kampfmodus; die
    Wachstumsecke für den Layout-Platz, oben links, links und oben, auch nach einem Zug im Verschiebemodus; Mitte und
    importierte Plätze, angeheftet an ein anderes Feld; „Intelligent“ mit Taschen über und neben dem Feld und mit
    Taschen, die sich nicht messen lassen; „Cursor“, „Blizzard“ und ohne „Verschieben“ unverändert; „Verschieben“ in
    den Optionen. Mit dem Code vor C12 schlagen 12 Prüfungen fehl, mit der ersten Fassung (`853eb7e`) 5.
  - **Gegenprüfung (26.11.2026):** Ein unabhängiger Prüfer hat den Diff gelesen, ohne diesen Ordner zu kennen. Er fand
    keinen Fehler, der die Änderung aufhält. Ohne Abweichung: `E.movers.EldoUI_Tooltip` ist das Verschiebefeld, der
    Anker liegt mittig darauf und gleich groß; der sichere Bereich ändert den Punkt nicht; alle Plätze der Layouts,
    Rollen und des Gamepads sind rechts unten; Tooltips bleiben mit „Verschieben“ am Bildschirm; der Hook liest nur
    EldoUIs eigene Rahmen (kein Taint); `combat = true` zieht das Feld nicht in die Platzprüfung der Einrichtung.

    | Befund | Gewicht | Reaktion |
    |---|---|---|
    | Der Ankerpunkt sagt nur bei Zügen das Drittel: angeheftete Felder (Seite der Verbindung) und importierte Plätze (immer CENTER) wuchsen in die falsche Richtung | niedrig–mittel | behoben: `ScreenCorner` |
    | Lassen sich die Taschen nicht messen, blieb der Tooltip auf dem Feld, womöglich über den Taschen | niedrig | behoben: dann wie bisher auf die Taschen |
    | Die Taschenprüfung nimmt den Kasten (250 × 120), nicht die Fläche, in die der Tooltip wächst: Ein Feld rechts oben, das nach unten wächst, kann hohe Taschen darunter verdecken | niedrig (plausibel) | bleibt: Die Größe des Tooltips steht beim Anheften noch nicht fest; zeigt er auf einen Taschenplatz, weicht „Intelligent“ ohnehin aus |
    | Kommentar „in der Mitte von der Mitte aus“ ungenau | kosmetisch | korrigiert |
    | Testlücken: Blizzard-Platz nur über die Optionszeile geprüft, falsche Kanten nicht zurückgesetzt, keine Verbindungen, Importe, sicherer Bereich | niedrig | ergänzt, bis auf den sicheren Bereich (der Nachbau hat keinen) |
  - **Im Spiel prüfen:** `/eui move` öffnen (Ansicht „Kampfmodus“): Der Kasten „Tooltip“ ist da. Ihn nach links oben
    ziehen, schließen, über eine Aktionstaste fahren: Der Tooltip steht oben links und wächst nach unten. Die Taschen
    öffnen, über einen Gegenstand fahren: Er bleibt oben links. Zurück nach rechts unten: wie vorher. Tooltip >
    Position > „Verschieben“ öffnet den Verschiebemodus mit dem Kasten ausgewählt. Fehlt der Kasten ganz, ist unter
    Blizzard-UI > Tooltips „Verschieben“ aus.
- **C13 Klare Kanten, helle Leistenkanten, Leistentextur „Clean“:** Wunsch des Nutzers (28.11.2026): Die
  Einheitenrahmen sollen in den Details aussehen wie ein Vorbild-Screenshot (Leisten in schwarzen Linien, leichter
  Glanz), die Farben bleiben. Befund aus seinen Screenshots (4K mit „Auto“-Skalierung, 1,5 Bildschirmpixel je
  UI-Einheit, Pixel gemessen):
  - Der Rand des Spielerrahmens ist eine 1-px-Linie in der Randfarbe des Skins (81/62/42, bronzebraun, dieselbe wie
    am Level-Kästchen). Auf dem rotbraunen Boden geht sie fast unter.
  - Zwischen Gesundheits- und Ressourcenleiste fehlt die 1-px-Linie, die `LayoutBars` vorsieht: Rosa geht direkt in
    Blau über, die Ressourcenleiste ist 10 statt 9 px hoch. Die Ursache ist nicht geklärt, das zeigt nur das Spiel.
    Die klaren Kanten zeichnen die Linie selbst, über den Leisten.
  - Jede Leistentextur hat ein eigenes Muster: Matte Körnung, Arkan eine harte Stufe im oberen Drittel, Forged
    Rillen, Smooth einen Verlauf ohne Kante. Das Vorbild hat eine Glanzkante oben, rund 10 % Verlauf, eine helle
    Kante unten und kein Muster. Eine Simulation mit den Farben des Nutzers (schwarze Kanten, saubere Textur mit
    Glanzkanten) hat er gewählt.
  - **Umgesetzt:**
    - `Modules/UnitFrames/Edges.lua` (neu), Einheitenrahmen > Allgemein > Alle Rahmen:
      - „Klare Kanten“: schwarze Linien um Gesundheits- und Ressourcenleiste, Porträt (eine Porträtbox innen, weil
        sie den Außenrand teilt), Infopanel, Zauberleiste und ihr Symbol. Die Leisten rücken um die Kantenstärke ein
        (`Edges.Inset` statt `E.pixel` in `LayoutBars` und im Zauberleisten-Layout), die Rahmen behalten ihre Größe.
        Die Linien von Gesundheit, Porträt und Infopanel liegen auf Ebene 5 unter der Ressourcenleiste, die der
        Ressourcenleiste auf ihr selbst: So folgen sie ihr auf den eigenen Mover (abgelöst) und decken über der
        Gesundheit (eingesetzt) nichts falsch ab.
      - „Kantenstärke“: Automatisch (1 px auf Bildschirmen bis 1600 Pixel Höhe, 2 px auf höheren wie 4K), 1, 2 oder 3
        Bildschirmpixel.
      - „Helle Leistenkanten“: zwei Linien auf der Füllung (ADD, Weiß mit 16 % oben, 7 % unten), oben 2 px bei
        Leisten ab 24 px, sonst 1 px, unten 1 px; unter 5 px keine. An der Füllung verankert, nie aus einem Wert
        gemessen. Gezeichnet statt in die Textur gemalt, weil eine Textur auf die Leistenhöhe gestreckt wird.
      - Nur beim flachen Look (Einheitenrahmen-Grafik Modern), nicht bei Orbs und Hohem Kontrast. Standard: alles aus.
      - Ein neuer Bildschirmpixel (UI-Skalierung, Auflösung) baut die Rahmen neu auf, wenn eine der Optionen an ist,
        ein Auflösungswechsel auch bei pixelgenauer Skalierung (dort bleibt der Pixel eine Einheit, Automatisch kann
        sich trotzdem ändern).
      - Der Glücksrand des Begleiters (`UpdateHappiness` färbt den Rahmenrand, den die Linien verdecken) liegt als
        Ring in derselben Farbe über den klaren Kanten.
    - `EldoUI/Media/Textures/EldoClean.tga` (neu, `tools/brand/gen_bar_clean.py`): Leistentextur „Clean“,
      Weiß von 100 % auf 88 %, ohne Körnung, Stufe oder Linie. Der deutsche Client zeigt sie als „Aufgeräumt“:
      `E:MediaValues` übersetzt die Namen, und `L["Clean"]` gibt es schon.
    - `Modules/UnitFrames/DarkBars.lua` (neu, zweiter Wunsch am selben Tag: ein Look, der für jede Klasse gleich
      ist), Einheitenrahmen > Allgemein > Alle Rahmen: „Dunkle Leisten“ malt jede Gesundheitsleiste in einer dunklen
      Farbe (Standard 0,17/0,155/0,24) und den leeren Teil heller (0,47/0,44/0,5), beide Farben einstellbar.
      „Farbige Texte“ (Standard an) setzt `[reactioncolor][classcolor]` vor den Namen (die Klassenfarbe gewinnt bei
      Spielern, NPCs behalten die Reaktionsfarbe) und `[healthcolor]` vor den Gesundheitstext; ein Text mit eigenem
      Farb-Tag bleibt, wie er ist. Tot, offline und beansprucht behalten ihre Farben (`StateColor` kommt zuerst), die
      Ressourcenleiste ihre Ressourcenfarbe, die Kugeln ihre eigene. Testrahmen und die Vorschau der Optionen zeigen
      die dunkle Farbe; Testrahmen malen den leeren Teil jetzt immer nach den Einstellungen. Vorher ging das nur über
      fünf Einstellungen pro Rahmen.
  - Upstream-Dateien (D1): `UnitFrames.lua` (Standards, eine Ebene, je ein Aufruf und der Einzug in `LayoutBars` und
    im Zauberleisten-Layout, je eine Zeile in `ColorHealth`, `ColorHealthBackdrop`, `LayoutTexts`,
    `UpdateHappiness` und bei den Testfarben, gut 40 Zeilen), `UnitFrames/Options.lua` (sieben Optionen, eine Zeile in der Vorschau),
    `Core/Media.lua` (zwei Zeilen), `EldoUI.toc` (zwei Zeilen), die beiden `Media.md`-Lizenzlisten und das CHANGELOG.
  - Deutsche Texte in `Fork.lua` (16 Texte).
  - **Test:** Offline noch nicht gelaufen, auf dem Rechner der Sitzung gibt es kein Lua 5.1. Die CI prüft beim Push.
  - **Gegenprüfung (28.11.2026):** Ein unabhängiger Prüfer hat den Diff gelesen, ohne die Überlegungen dahinter zu
    kennen. Nichts Blockierendes. Ohne Abweichung: Syntax und API-Aufrufe, keine neuen Locals im Hauptteil von
    `UnitFrames.lua` und `Options.lua`, Ladereihenfolge, alles aus wie vorher, Rechnung der Einzüge (Porträt, Infopanel,
    Zauberleiste angehängt, innen, auf eigenem Mover), Ebenen (auch Ressourcenleiste eingesetzt und abgelöst), Kampf
    und geheime Werte, Farb-Tags der dunklen Leisten, Übersetzungen, TGA-Kopf.

    | Befund | Gewicht | Reaktion |
    |---|---|---|
    | Klare Kanten verdecken den Glücksrand des Begleiterrahmens | sollte | behoben: Ring in der Glücksfarbe über den Kanten |
    | Die Textur heißt im deutschen Client „Aufgeräumt“, der Text sagte „Clean“ | sollte (Text) | behoben: „Aufgeräumt“ im deutschen Text |
    | Testrahmen behalten den hellen leeren Teil, wenn „Dunkle Leisten“ im Test ausgeht | klein | behoben: Testrahmen malen ihn immer nach den Einstellungen |
    | Automatisch: Schwelle 1600 Pixel, die Texte sagten 1440p | klein | behoben: Texte nennen 1600 Pixel |
    | Text der hellen Kanten: „immer ein Pixel“ stimmte nicht (oben 2 px ab 24 px, keine unter 5 px), Bedingung flacher Look fehlte | klein | korrigiert, auch im CHANGELOG |
    | Abgelöste Ressourcenleiste bei skaliertem Spielerrahmen: Linien in der Pixelgröße des Rahmens | klein | behoben: Pixel an der Leiste gemessen |
    | Auflösungswechsel bei pixelgenauer Skalierung prüft Automatisch nicht neu | klein | behoben: `DISPLAY_SIZE_CHANGED` |
    | Symbol innen in der Zauberleiste: doppelte Linien | kosmetisch | behoben: nur die Linie zur Schrift hin |
    | Gewählte Grafik Vanilla/Portrait Bars ohne Skin-Kunst fällt auf Modern zurück, die Kanten bleiben trotzdem aus | klein | bleibt: seltener Fall, die Kanten folgen der Wahl |
    | Infopanel behält seinen eigenen Skin-Rand innen an der schwarzen Linie | kosmetisch | bleibt: das Infopanel ist nur im Stil „Boxed“ an |
    | Senkrechte Gesundheitsleiste: die obere helle Linie wandert mit der Füllung; Vorschau ohne Kanten; Testrahmen mit weißen Texten | kosmetisch | bleibt |
  - **Im Spiel prüfen** (neue Datei in der TOC: das Spiel ganz neu starten, `/reload` reicht nicht):
    - Allgemein > Texturen > Leistentextur „Aufgeräumt“ („Clean“). Einheitenrahmen > Allgemein: „Klare Kanten“ an, „Kantenstärke“
      Automatisch, „Helle Leistenkanten“ an.
    - Spielerrahmen: schwarzer Rand, eine schwarze Linie zwischen Gesundheit und Mana, oben auf beiden Füllungen eine
      helle Linie, unten eine schwächere. Der Rahmen ist so groß wie vorher, Name und Werte sitzen wie vorher.
    - Einen Zauber wirken: Zauberleiste und Symbol mit demselben Rand, das Symbol nicht abgeschnitten.
    - Ein Ziel anvisieren: Zielrahmen und Ziel des Ziels genauso. „Kantenstärke“ 1, 2 und 3 durchschalten.
    - Gesundheit verlieren: Die hellen Linien enden mit der Füllung.
    - „Dunkle Leisten“ an: Spieler- und Zielrahmen dunkel, der Name in Klassenfarbe (ein NPC in Reaktionsfarbe:
      feindlich rot, neutral gelb), der Gesundheitswert grün, bei Verlust gelb bis rot, der verlorene Teil hell. Ein
      von anderen beanspruchter Gegner bleibt grau, ein Toter wie vorher. Beide Farben ändern; „Farbige Texte“ aus:
      Name und Wert wieder weiß. Bleibt der Wert weiß, kennt der Client die Farbkurve für `[healthcolor]` nicht.
    - Jäger mit Begleiter und „Glücksrand“: Mit klaren Kanten zeigt der Begleiterrahmen den farbigen Rand.
    - Alle neuen Schalter aus: alles wie vorher. `/eui errors` ohne neue Fehler, auch nach einem Kampf.
- **C14 Tooltip „Reagenz für“ (am 03.12.2026 entfernt und wiederhergestellt, siehe „Stand 03.12.2026“ oben):** Wunsch des Nutzers (30.11.2026): Bei Handwerkswaren im Inventar soll das Spiel
  zeigen, für welchen Beruf und welches Rezept sie sind, statt nebenbei Wowhead zu öffnen. Fremde Addons dafür gibt
  es („What's this for?“, „ProfessionTips“ u. a.), ob sie auf Forever laufen, ist offen. conUI hat die Daten schon:
  `EldoUI_LootData/Recipes.lua` (jedes Classic-Rezept mit Reagenzien) und die Forever-Fakten in `Data/Forever.lua`.
  - **Umgesetzt:**
    - `Modules/LootGuide/Catalogue.lua`: `LG:CraftsUsing(itemID)` und `LG:IsReagent(itemID)`. Ein Index Reagenz →
      Rezepte entsteht einmal pro Datenladen aus dem Reagenzfeld von `LD.crafts` (nichts wird dekodiert), den
      Forever-Fakten und den Rezepten, die das Berufsfenster gezeigt hat (`crafts.seen`). Jede Fundstelle wird über
      `LG:Craft` geprüft: Ein Forever-Fakt mit `reagentsComplete` nimmt ein Rezept vom alten Reagenz (2331 Schwacher
      Manatrank: Silberblatt → Friedensblume). Die Reagenzien aus dem Berufsfenster zählen vor den Classic-Daten. Der
      Index wird nur neu gebaut, wenn das Berufsfenster ein Rezept gesehen hat, das es noch nicht kannte (es liest
      nach jedem Herstellen neu).
    - `Modules/LootGuide/Tooltip.lua`: Abschnitt `lootReagent` (Reihenfolge 47.5, Standard Immer), je Beruf eine
      Zeile „Reagenz für   Schneiderei · 12 Rezepte“, die eigenen Berufe zuerst und weiß, die anderen grau. Mit
      Umschalt bis zu acht Rezepte „2 für <Rezept>   Schneiderei 30 · bekannt“ (Fertigkeit in der Farbe des
      Berufsfensters), die eigenen und noch nicht grauen zuerst, der Rest als „(+N weitere)“. Schurkengifte nur für
      Schurken. Zeilen gecacht wie in den Nachbarabschnitten; ohne Umschalt hängt der Schlüssel nur daran, welche
      Berufe man hat, mit Umschalt auch an der Fertigkeit.
    - Rezepte, die nur die Forever-Fakten kennen (Leinenstoffballen, Leinenverband), stehen im Tooltip. Auf der
      Handwerk-Seite des Katalogs erscheinen sie wie bisher erst nach dem Berufsfenster.
  - Upstream-Dateien (D1): `Catalogue.lua` (gut 110 Zeilen), `Tooltip.lua` (gut 100 Zeilen), seit 03.12.2026 auch
    `Characters/Professions.lua` (3 Zeilen, Vorrang vor EldoUIs „Reagent for“), CHANGELOG. Deutsche
    Texte in `Fork.lua` (4 Texte).
  - **Test:** `tools/lootguide/test_reagent_tooltip.lua` (41 Prüfungen), in `check_all.sh`. Startet das ganze EldoUI
    mit EldoUI_LootData im Offline-Spiel. Geprüft: Leinenstoff nennt 9 Rezepte (auch die nur aus den Forever-Fakten)
    mit Menge und in Berufsreihenfolge; der Forever-Fakt zu 2331; Rezepte und Reagenzien aus dem Berufsfenster; die
    Zeilen ohne und mit Umschalt, eigene Berufe zuerst, „bekannt“, „(+1 weitere)“; nichts bei Vergleichs-Tooltips
    und Nicht-Reagenzien; Schurkengifte nur für Schurken. Offline noch nicht gelaufen (kein Lua 5.1 auf dem Rechner
    der Sitzung), die CI prüft beim Push. Die Erwartungen hat der Gegenprüfer mit einem Python-Nachbau von
    `DecodeCraft`/`NewCraft` über die echten Daten nachgerechnet.
  - **Gegenprüfung (30.11.2026):** Ein unabhängiger Prüfer hat den Diff gelesen, ohne die Überlegungen dahinter zu
    kennen. Keine harten Fehler: keine nil-Fehler, gültige Sortierfunktionen, Cache-Schlüssel und Aufräumen stimmen.

    | Befund | Gewicht | Reaktion |
    |---|---|---|
    | Deutsche Texte auch in `LootGuide/Locale/deDE.lua`, einer Upstream-Datei: Konflikt beim nächsten Import | Risiko | behoben: Datei zurückgesetzt, die Texte stehen nur in `Fork.lua` |
    | Rezept in den Daten und im Berufsfenster mit anderen Reagenzien: die Daten gewannen | Risiko | behoben: die Reagenzien des Berufsfensters zählen |
    | Der Index wurde nach jedem Herstellen bei offenem Berufsfenster verworfen | klein | behoben: nur bei neuen gesehenen Rezepten |
    | Nicht-Reagenzien bauten bei jedem Tooltip neu, jeder Fertigkeitspunkt baute die Zeilen ohne Umschalt neu | klein | behoben: früher Ausstieg über `LG:IsReagent`, Schlüssel ohne Fertigkeit |
    | Schurkengifte für jede Klasse (Leere Phiole) | klein | behoben: nur für Schurken |
    | „Material für“ statt des Paket-Begriffs „Reagenz“ | Text | geändert: „Reagenz für“ |
    | Der Test hing an der Reihenfolge zweier gleich grauer Rezepte | klein | behoben: prüft nur, dass beide vorne stehen |
    | Kein Bezug zum Schalter „Handwerk“ der Drop-Chancen | klein | bleibt: der Abschnitt hat seine eigene Einstellung |
    | Essenzen zeigen sechs Berufszeilen | kosmetisch | bleibt: kein Beruf soll fehlen |
  - **Im Spiel prüfen** (drei Dateien kopiert: `Catalogue.lua`, `Tooltip.lua`, `Fork.lua`; `/reload` reicht):
    - Maus über Leinenstoff in den Taschen: „Reagenz für“ mit Schmiedekunst · 3 Rezepte, Ingenieurskunst · 3,
      Schneiderei · 1, Erste Hilfe · 2; eigene Berufe oben und weiß.
    - Umschalt halten: Rezepte wie „1 für Leinenverband“ mit Beruf und Fertigkeit, eigene zuerst, unten „(+N weitere)“.
      Ein Rezept, das man kann, sagt „bekannt“.
    - Leere Phiole als Paladin: keine Schurkengifte.
    - Ein Gegenstand, der in keinem Rezept vorkommt (Ruhestein, Ausrüstung): keine Zeile.
    - Tooltip-Seite: „Loot Guide: Reagenz für“ mit Immer/Umschalt/Nie; auf Nie verschwindet die Zeile.
    - Berufsfenster offen, ein paar Mal herstellen: kein Ruckeln. `/eui errors` ohne neue Fehler.
  - **Vorrang vor EldoUIs „Reagent for“ (03.12.2026, Wahl des Nutzers):** `Tooltip.lua` hat `LG:ReagentShown(itemID)`:
    Loot Guide an, `E:TooltipSectionShown("lootReagent")` (Modus und Umschalt), ein Reagenz und Zeilen für diesen
    Charakter (dieselben gecachten Zeilen wie der Abschnitt). EldoUIs `Modules/Characters/Professions.lua` fragt das
    in `AddCraftTooltip` vor seinem Abschnitt `reagentFor` und bleibt dann leer (3 Zeilen, Upstream-Datei, D1). Der
    Test hat 14 weitere Prüfungen (56 statt 42): Alts aus und an, beide Abschnitte auf Immer, C14 auf Nie,
    Schurkengifte für einen Krieger. Ohne die Zeile in `Professions.lua` schlägt „EldoUI's steps aside“ fehl
    (2 Zeilen von EldoUI). Im Spiel prüfen (`Tooltip.lua`, `Catalogue.lua`, `Professions.lua`, `Fork.lua` kopieren):
    - Alts aus (Stand des Nutzers): Leinenstoff zeigt C14 wie oben.
    - Alts an: Leinenstoff zeigt nur C14, auch mit Umschalt. C14 auf der Seite Tooltip auf „Nie“: mit Umschalt
      erscheint EldoUIs „Reagent for“.
- **C15 Gruppenquests im Kampf ausblenden, Minimap-Knopf:** Wunsch des Nutzers (01.12.2026): Das „Gruppen Quest Teil
  Fenster“ soll im Kampf verschwinden, danach wiederkommen, falls es vorher offen war, und sich über den Minimap-Knopf
  an- und abschalten lassen. Gemeint ist conUIs Panel „Gruppenquests“ (`Modules/PartyQuests`, Abschnitt „Geteilt“,
  Knöpfe „Teilen“), nicht das fremde ForeverLFG_GroupQuest: Dessen deutsche Texte kennen kein „Teilen“, und seine Liste
  ist eine Seite im eigenen Fenster. Im Spiel war Defron gerade in keiner Gruppe; beide Rahmen gab es, keiner war
  sichtbar.
  - **Umgesetzt:**
    - `PartyQuests/Core.lua`: neue Einstellungen `hideInCombat` und `minimapButton`, beide standardmäßig an.
      `PQ:OnCombat` setzt bei `PLAYER_REGEN_DISABLED` und `PLAYER_REGEN_ENABLED` ein eigenes Kampf-Flag (beim ersten
      Ereignis meldet `InCombatLockdown()` noch false). Das Panel verschwindet sofort und kommt nach dem Kampf sofort
      wieder, mit den Karten von jetzt (`Refresh`). Im Kampf liest das versteckte Panel keine Karten (`Changed` und
      `Refresh` warten). Ob es zurückkommt, folgt aus dem Zustand, ohne eigenen Merker: „Panel in einer Gruppe
      anzeigen“ an und in einer Gruppe. Startet das Modul im Kampf (`/reload`), liest `OnEnable` `InCombatLockdown()`.
    - Eine Sichtbarkeitsregel, die das Panel im Kampf zeigt („Anzeigen“: „Im Kampf“ oder „Im Kampf oder mit Ziel“; die
      HUD-Presets unter Allgemein > Sichtbarkeit schreiben sie in jeden Block), hat Vorrang (`PQ:CombatRuleShows`).
      Sonst wäre das Panel außerhalb des Kampfs ausgeblendet (Alpha) und im Kampf versteckt, also nie zu sehen. Der
      Schalter „Im Kampf ausblenden“ ist dann gesperrt und nennt den Grund.
    - Das Panel ist ein einfacher Rahmen (nichts Sicheres, nichts Geschütztes, Anker am eigenen Verschiebefeld). Echtes
      `Hide` und `Show` ist im Kampf erlaubt, ein ADDON_ACTION_BLOCKED kann so nicht entstehen.
    - `PartyQuests/Panel.lua`: `PanelShown` beachtet den Kampf. Läuft beim Kampfbeginn (oder Gruppenende) noch ein Zug
      an der Titelleiste, endet er dort, und sein Platz wird gespeichert wie bei einem Zug im Verschiebemodus (F14);
      `EndDrag` ist derselbe Weg wie das Loslassen. Der Minimap-Knopf kommt über `E:AddMinimapButton` wie bei C9:
      Schlüssel `PartyQuests`, Rahmen `EldoUI_PartyQuestsMinimapButton`, Symbol `ActiveQuestIcon` (gelbes
      Fragezeichen), im Knopfsammler hinter conUIs eigenen Knöpfen (conUI, gegebenenfalls RestedXP-Schrittliste) und
      vor fremden, in „Knöpfe verwalten“ als „Gruppenquests“. Ein Klick ist `PQ:TogglePanel()` wie `/eui party`. Das Symbol ist grau, solange
      das Panel aus ist, und der Tooltip sagt, was der nächste Klick tut; im Kampf „Im Kampf ausgeblendet …“, außerhalb
      einer Gruppe „Es erscheint, solange …“; ein offener Tooltip wird bei Kampfbeginn und -ende neu geschrieben, der
      Knopf selbst wird dabei nicht neu gesetzt. Strg-Klick öffnet die Einstellung. Ein Klick im Kampf ändert die
      Einstellung, sie gilt ab Kampfende; `/eui party` sagt im Kampf dazu, dass das Panel bis Kampfende wartet. conUIs
      eigener Minimap-Knopf bleibt, wie er ist (Klick: Verschiebemodus, Rechtsklick: Tastenbelegung).
    - `PartyQuests/Options.lua`: „Im Kampf ausblenden“ und „Minikartenknopf“ im Abschnitt „Panel“. Deutsche Texte in
      `Fork.lua` (7 Texte; die beiden Bezeichnungen gab es schon).
  - Upstream-Dateien (D1): `PartyQuests/Core.lua` (gut 60 Zeilen), `Panel.lua` (gut 100 Zeilen, davon der Zug an der
    Titelleiste nur verschoben), `Options.lua` (9 Zeilen), CHANGELOG. `tools/integrations/test_rxp_steplist.lua`
    vergleicht die Reihenfolge im Knopfsammler jetzt genau mit EldoUI-Knopf + eigenen Knöpfen in ihrer Reihenfolge +
    fremdem Knopf, weil dort ein zweiter eigener Knopf sitzt.
  - **Test:** `tools/partyquests/test_combat_hide.lua` (80 Prüfungen, im ganzen Offline-Start mit einer Gruppe aus
    „Mira“ und zwei Quests), in `check_all.sh`. Die Reihenfolge der Ereignisse ist die des Clients: Bei
    `PLAYER_REGEN_DISABLED` meldet `InCombatLockdown()` noch false. Geprüft: Das Panel verschwindet beim Kampfbeginn
    sofort (ohne Timer), bleibt bei Questfortschritt und Gruppenwechsel im Kampf weg und liest dabei keine Karten,
    kommt bei Kampfende sofort mit dem Fortschritt aus dem Kampf; vorher ausgeschaltet bleibt es aus; mit „Im Kampf
    ausblenden“ aus bleibt es (Teilen erst nach dem Kampf); ohne Gruppe nichts; ein laufender Zug endet mit
    gespeichertem Platz; „Anzeigen: Im Kampf“ und „Im Kampf oder mit Ziel“ lassen es im Kampf stehen und sperren den
    Schalter; Start im Kampf (`/reload`) und Einschalten im Kampf warten aufs Kampfende; `/eui party` im Kampf; der
    Knopf: gezeichnet, im Knopfsammler direkt hinter dem EldoUI-Knopf, in „Knöpfe verwalten“, Klick aus und an,
    graues Symbol, Tooltip (auch offen über einen Kampf), kein Neusetzen des Knopfs im Kampf, Klick im Kampf,
    Strg-Klick, eigener Schalter, Modul Gruppenquests und Modul Minikarte aus und wieder an; Panel.lua nutzt nichts
    Sicheres (gelesen aus der Quelle, weil die Offline-Rahmen nie „geschützt“ melden); keine Fehler. Mit dem Code vor
    C15 schlagen 17 Prüfungen fehl.
  - **Gegenprüfung (01.12.2026):** Ein unabhängiger Prüfer hat den Diff gelesen, ohne die Überlegungen dahinter zu
    kennen, und eigene Proben laufen lassen. Kein harter Fehler, kein Taint: Panel, Zeilen, Ziehgriff und
    Verschiebefeld sind einfache Rahmen, `UI.Button` ist ohne `secureClick` nicht sicher; kein Weg, auf dem das Panel
    im Kampf ungewollt sichtbar bleibt (Gruppe im Kampf verlassen und wieder beitreten, Schalter im Kampf umlegen,
    Modul aus und an, Profilwechsel, Verschiebemodus); der Knopf folgt dem RestedXP-Vorbild, Minimap.lua lädt vor
    PartyQuests.

    | Befund | Gewicht | Reaktion |
    |---|---|---|
    | „Im Kampf ausblenden“ gegen die Sichtbarkeitsregel „Im Kampf“ des Panels (z. B. per HUD-Preset „Nur im Kampf“): das Panel wäre nie zu sehen | Risiko | behoben: eine Regel, die im Kampf zeigt, hat Vorrang, der Schalter ist dann gesperrt und sagt warum |
    | `RefreshMinimapButton` bei jedem Kampf: unnötiges Neusetzen des Knopfs (bei offener Minikarten-Überlagerung ein ganzes Neulayout), ein offener Tooltip blieb veraltet | klein | behoben: nur der offene Tooltip wird neu geschrieben |
    | Ein Zug an der Titelleiste über den Kampfbeginn wurde verworfen statt gespeichert (anders als im Verschiebemodus, F14) | klein | behoben: `EndDrag` speichert wie das Loslassen |
    | Testprüfung „nicht geschützt“ war eine Tautologie (Offline-`IsProtected` immer false) | klein (Test) | behoben: liest Panel.lua auf sichere Vorlagen |
    | Neue Reihenfolge-Prüfung im RestedXP-Test zu schwach, der PQ-Test prüfte die Reihenfolge nicht | klein (Test) | behoben: genauer Vergleich, PQ-Test prüft „direkt hinter dem EldoUI-Knopf“ |
    | `/reload` im Kampf: meldet `InCombatLockdown()` beim Login noch false, bleibt das Panel bis Kampfende sichtbar | plausibel, nicht belegt | bleibt: heilt sich bei Kampfende; im Spiel prüfen |
    | Panel per Rechtsklick „Ausblenden“ versteckt, der Knopf zeigt es als an | klein | entfällt: das Feld gehört zur Gruppe „Gruppenrahmen“, die kein Rechtsklick ausblendet (`HideExclusion` = group, im Test geprüft) |
    | `/eui party` im Kampf: „an, erscheint …“, obwohl das Panel bis Kampfende wartet | kosmetisch | behoben: Zusatzzeile im Kampf |
    | C15: „direkt hinter conUIs eigenem Knopf“ stimmt mit RestedXP nicht | kosmetisch | korrigiert |
  - **Im Spiel geprüft (01.12.2026, Defron, ohne Gruppe):** Nach `/reload` keine Fehlermeldung. Der Knopf (gelbes
    Fragezeichen) sitzt im Knopfsammler hinter dem conUI-Knopf und dem RestedXP-Knopf, der Tooltip ist deutsch. Mit
    vorübergehend erzwungener Gruppe (`InScope`, Senden abgeschaltet, danach zurückgesetzt): Panel da,
    `PQ:OnCombat(true)` versteckt es, `PQ:OnCombat(false)` holt es mit seinen Karten zurück; ein Klick auf den Knopf
    blendet es aus und färbt das Symbol grau, der Tooltip bietet dann „anzeigen“ an, der zweite Klick holt es zurück.
    Das war die Fassung vor der Gegenprüfung. Die überarbeitete ist ins Spiel kopiert, aber noch nicht im Spiel
    geladen (der Offline-Start lädt sie auf Deutsch und Englisch ohne Fehler). Offen: `/reload` mit der neuen Fassung
    und ein echter Kampf in einer echten Gruppe.
  - **Im Spiel prüfen** (vier Dateien kopiert: `PartyQuests/Core.lua`, `Panel.lua`, `Options.lua`, `Fork.lua`;
    `/reload` reicht, keine neue Datei in der TOC):
    - In einer Gruppe ist das Panel „Gruppenquests“ da. Einen Gegner angreifen: Das Panel verschwindet sofort. Nach dem
      Kampf ist es wieder da, mit dem Fortschritt aus dem Kampf.
    - Minikarte: der Knopf mit dem gelben Fragezeichen im Knopfsammler („…“), hinter dem conUI- und dem
      RestedXP-Knopf. Klick:
      Panel weg, Symbol grau. Noch ein Klick: Panel wieder da. Ein Kampf bei ausgeschaltetem Panel: Es bleibt danach aus.
    - Strg-Klick auf den Knopf öffnet die Einstellungen „Gruppenquests“.
    - Gruppenquests > Panel > „Im Kampf ausblenden“ aus: Das Panel bleibt im Kampf. „Minikartenknopf“ aus: Der Knopf
      ist weg.
    - Sichtbarkeit des Panels auf „Anzeigen: Im Kampf“: Das Panel steht im Kampf, „Im Kampf ausblenden“ ist gesperrt
      und nennt den Grund. Zurück auf „Immer“.
    - `/eui errors` ohne neue Fehler.
- **C16 ForeverLFG: abwechselnde Flüstertexte auf Deutsch oder Englisch:** Wunsch des Nutzers (27.12.2026): Der Knopf
  „Schreiben“ von ForeverLFG öffnet immer denselben Text auf Englisch. Gewünscht: jedes Mal ein anderer, in der Sprache
  des Empfängers (nur Deutsch oder Englisch, sonst Englisch), und so, dass ein Update von ForeverLFG nichts kaputt macht.
  - **Umgesetzt** in der neuen Datei `Modules/IntegrationsForeverLFG.lua` (Reiter „ForeverLFG“ im Modul Integrationen):
    - ForeverLFG liest Sprache und Vorlage beim Klick aus `ForeverLFGCharacterDB` (`leaderWhisperLanguage`,
      `leaderWhisperTemplate`, `recruitDungeonWhisperTemplate`, `recruitNoDungeonWhisperTemplate`; die Vorlagen sind leer,
      solange der Spieler keine geschrieben hat). conUI setzt in `PreClick` die Sprache und beantwortet über eine
      Metatabelle die leeren Vorlagen; `PostClick` nimmt beides zurück, zur Sicherheit auch einen Frame später. So
      steht nie ein conUI-Text in den gespeicherten Einstellungen, und conUI weiß sicher, ob ForeverLFG einen neuen Text
      geschrieben oder einen stehenden weiterbenutzt hat. Dungeonnamen, Rollen,
      Eingabefeld und Markierungen macht weiter ForeverLFG. Keine Datei von ForeverLFG wird geändert und kein Code
      daraus übernommen (Lizenz „All Rights Reserved“). Heißen die Felder einmal anders, kommt der Text von ForeverLFG.
    - Ein selbst geschriebener Text in ForeverLFG hat Vorrang (getrennt für Gruppenleiter und Spieler), im Kampf
      passiert nichts.
    - Je Sprache 12 Texte an Gruppenleiter und 34 an Spieler (mit und ohne Dungeon, mit und ohne Rolle), aus einem
      gemischten Stapel, nie zweimal derselbe hintereinander.
    - Umschalt-Klick ersetzt einen unveränderten Text (auch einen zurückgelegten). Einen geänderten lässt er stehen, sagt
      das im Chat und merkt sich dann auch keine Sprache.
    - Sprache: Das Spiel nennt sie Addons nicht, nur `C_LFGList.Search` hat einen Sprachfilter. Reihenfolge: eigene
      Wahl (Umschalt-Klick auf „Schreiben“, wird gemerkt), deutsches Zeichen (Suche nur auf Deutsch, deutsche Zeile in
      einem Chatkanal oder Flüstern), anderes Zeichen (Suche ohne Deutsch, englische Zeile), sonst die eingestellte
      Sprache. Für Deutsch braucht eine Zeile mindestens ein rein deutsches Wort. Namen aus Suchen liegen accountweit in `global.lfgLanguages` (90 Tage, höchstens 3000, eigene Wahl zuletzt verworfen), aus dem Chat nur
      bis zum Neuladen (400).
  - Upstream-Dateien (D1): `Modules/Integrations.lua` (rund 40 Zeilen), `EldoUI.toc`, CHANGELOG.
  - **Test:** `tools/integrations/test_foreverlfg.lua` (769 Prüfungen, ganzer Offline-Start neben einem Modell von
    ForeverLFG), in `check_all.sh`; 30 absichtlich eingebaute Fehler im Modul findet er alle. Einmalig (nicht im
    Repository): alle Texte mit jeder Rollenkombination und 37 Dungeons durch den echten Code von ForeverLFG 0.9.44,
    0.9.45 und 0.9.47, je 8068 Entwürfe ohne Lücke, höchstens 255 Bytes. 0.9.44 hat noch keine eigene Liste; dort findet
    conUI die Knöpfe nicht, und der Text von ForeverLFG kommt.
  - **Gegenprüfung (27.12.2026):** Ein unabhängiger Prüfer hat den Diff ohne die Überlegungen dahinter gelesen und das
    Modul neben dem echten Code von ForeverLFG laufen lassen. Kein Weg, auf dem Einstellungen von ForeverLFG verändert
    bleiben.

    | Befund | Gewicht | Reaktion |
    |---|---|---|
    | Dänische, niederländische, polnische und italienische Chatzeilen zählten als Deutsch („der … der“, „gilde“, „ich“) | mittel | behoben: ein rein deutsches Wort ist Pflicht, geteilte Wörter zählen nur dazu |
    | Umschalt-Klick ließ den Text stehen, merkte sich aber die andere Sprache (Texte ohne Platzhalter; „Jedes Mal anders formulieren“ aus) | mittel | behoben: conUI weiß jetzt, ob ein neuer Text entstand, und merkt sich nur dann etwas |
    | Eine englische Chatzeile löschte ein deutsches Zeichen | klein–mittel | behoben: Deutsch bleibt |
    | Eine vom Spiel abgelehnte Suche verdarb die nächste deutsche Suche | klein–mittel | behoben: `ADDON_ACTION_BLOCKED` und `ADDON_ACTION_FORBIDDEN` beachtet |
    | Eigene Sprachwahl fiel beim Aufräumen als Erstes weg | klein | behoben |
    | Umschalt-Klick bei schon angeschriebenen Spielern oder zurückgelegtem Text: Sprache wechselte unsichtbar | klein | behoben |
    | Tooltip nannte nach dem Umschalt-Klick die alte Sprache | klein | behoben: er verschwindet, der nächste stimmt |
    | Eine sehr späte Antwort konnte der falschen Suche gutgeschrieben werden | klein | behoben: nach einer unbeantworteten Suche in anderer Sprache wird nichts gelernt |
    | „40 Texte an Spieler“ war falsch gezählt | Doku | korrigiert (34) |
    | „Eine Suche nur auf Deutsch findet nur deutsche Spieler“ stand als Tatsache da | Doku | umformuliert, im Spiel zu prüfen |

    Zweite Runde über die Korrekturen, nur Kleinigkeiten:

    | Befund | Gewicht | Reaktion |
    |---|---|---|
    | Umschalt-Klick konnte einen unveränderten Text leeren, ohne dass ein neuer kam (inzwischen anders angeschrieben, ForeverLFG lehnt ab) | klein | behoben: der alte Text kommt zurück |
    | Die Chatmeldung „bleibt“ konnte sich auf eine fremde Zeile im Eingabefeld beziehen | klein | behoben: nur im Feld des letzten Klicks |
    | „hast“ und „eine“ gibt es auch in Skandinavien; häufige deutsche Zeilen („bin gleich da“, „brauch hilfe“) fehlten | klein | behoben |
    | Zwischen zwei Suchen galt „Deutsch geht vor“ nicht | klein | behoben |
    | Jeder abgelehnte Aufruf eines Addons zählte als abgelehnte Suche | klein | behoben: nur `Search` und `UNKNOWN` |
  - **Im Spiel prüfen** (neue Datei in der TOC: Spiel ganz neu starten, `/reload` reicht nicht):
    - Gruppensuche öffnen, mehrere Leute anschreiben: Die Texte wechseln, Dungeon und Rolle stimmen. In den
      Einstellungen von ForeverLFG steht danach alles wie vorher.
    - Mit der Maus auf „Schreiben“: Die letzte Zeile im Tooltip nennt Sprache und Grund. Umschalt-Klick: der Text
      kommt in der anderen Sprache.
    - Sprachfilter nur auf Deutsch, suchen: Sind die Treffer wirklich Deutsche? Danach auf alle Sprachen stellen: Die
      eben gefundenen bekommen weiter Deutsch.
    - `/eui errors` ohne neue Fehler.

## D – Infrastruktur für den Fork

- **Ist-Zustand:** kein CI, keine `.luacheckrc`, keine Tests, keine Build-Skripte. Der Code verweist rund 40-mal
  auf nie veröffentlichte `tools/…`-Skripte. 42 Dateien sind generiert („never edit by hand“) und lassen sich
  nicht neu erzeugen – nur mit Vorsicht von Hand ändern.
- **D1 Upstream-Updates:**
  - neue Releases unverändert in einen Branch `upstream-release` importieren und von dort nach `main` mergen;
  - eigene Features möglichst als Plugin-Addons `EldoUI_<Name>` über die öffentliche API (`docs/PLUGINS.md`).
  - Der Versionswächter (`.github/workflows/watch.yml`) meldet jede neue EldoUI-Version als Issue, dazu neue
    WoW: Forever-Patches (live und im Test-Client).
  - **Umgesetzt (16.11.2026, EldoUI 0.7.3001, Issue #29):** Der Branch `upstream-release` hält die Releases
    unverändert: `e454ab1` (0.7.2001) und `8b8f957` (0.7.3001, ZIP byte-genau geprüft). `c323ceb` mergt ihn nach
    `main`, davor `549e229` EldoUIs Doku-Historie bis 0.7.3001. Der Weg steht in `tools/ci/README.md`
    („Neue EldoUI-Version übernehmen“).
    - Umfang 0.7.2001 → 0.7.3001: 332 Dateien geändert, 15 neu, rund +47.000/−17.000 Zeilen. Von den rund 60
      Upstream-Dateien, die der Fork geändert hat, hatten 11 Konflikte (18 Stellen).
    - Doppelte Fixes (Absprache: EldoUIs Lösung gilt, der Fork behält nur, was sie nicht abdeckt): F05 und F07
      teilweise, F14 und C8 ganz (Tabelle in `fehler.md`). C8: `EldoUI_LootSim` ist wieder ganz EldoUIs,
      `tools/lootsim/test_judgement.lua` prüft jetzt EldoUIs Regel (`hitType = "ranged"`).
    - Fork-Features gegen 0.7.3001 geprüft: keins ist doppelt. Überschneidungen: B7 (siehe dort), B5 (EldoUIs
      Questgegenstand-Knopf folgt jetzt der gewählten Quest; unsere Leiste bleibt) und E2 (EldoUI zeigt seine
      Gesamtzeit pro Bild unter der Seitenleiste, `/eui perf` teilt sie weiter nach Modulen auf).
    - Angepasst, weil EldoUI den Code umgebaut hat: F18 (Reihenfolge in EldoUIs neuen `Set`/`Apply`), E3 (EldoUIs
      Ereignis-Sounds im schlankeren Updater), C1 (Masque bekommt `button.hover` aus EldoUIs `E:SkinHudButton`;
      vorher zeigte der Code auf eine nicht mehr vorhandene Variable).
    - Deutsches Paket: 292 Texte, die die dänische Liste nicht mehr hat, sind raus. Die 989 neuen sind übersetzt
      (eigener PR nach dem Update): sieben Übersetzer-Agenten mit Glossar, der dänischen Fassung als
      Bedeutungshilfe und den alten Texten samt Übersetzung als Vorlage, wo EldoUI nur umformuliert hat; jede
      Antwort mit `deDE.py`s eigener Prüfung, danach `check` und `xref` über das ganze Paket. Wieder
      vollständig: 21.525 von 21.525. Dezimalkomma an (`E.decimalCommas.deDE`, neu in 0.7.3000).
      Nicht übersetzbar ohne Code-Änderung: die Rangnamen der Berufe in
      `Modules/Notifications/Professions.lua` (`NEXT_RANK`, nicht durch `L`), sie bleiben englisch.
    - Prüfungen: 21 neue WoW-API-Namen in `tools/ci/globals.lua`; Platzhalter in vier Tests für EldoUIs neue
      Helfer; `check_all.sh tests` läuft jetzt ganz durch und nennt am Ende alle roten Tests. Offline-Start:
      630 bzw. 636 Dateien, 103 Module (84 an), 0 Fehler, englischer und deutscher Client.
    - Version `0.7.3001-p1`. Im Spiel ist das Update noch nicht getestet.
    - Im Spiel prüfen (vorher `WTF` sichern; alte `EldoUI*`-Ordner löschen, das neue ZIP entpacken und das Spiel ganz
      neu starten, die TOC hat neue Dateien):
      - Login: `/eui errors` ohne neue Fehler; der Hinweis „Was ist neu“ zu 0.7.3001 kommt einmal.
      - Deutscher Client: EldoUIs Texte deutsch, nur Neues aus 0.7.3000 englisch; Schieberegler mit Komma (z. B. „0,71“).
      - F18: Profilseite „Neues Profil“, „Umbenennen“ und die Auswahllisten; eine Auswahl auch mit den Pfeiltasten.
      - F14 (jetzt EldoUIs): `/eui move`, einen Mover ziehen und dabei in den Kampf kommen: kein ADDON_ACTION_BLOCKED,
        der Verschiebemodus geht nach dem Kampf wieder auf.
      - E3/C5: Kampftext im Stil „Kräftig“; Loot-Zeilen mit Ton spielen ihn bei einem Schwung nur einmal.
      - C1: mit Masque Hover-Optik auf Verbrauchsgüter- und Totemleiste.
      - Rechtsklick auf einen Trank in der Tasche benutzt ihn (Hotfix 0.7.3001); dazu F22s Auktionshaus-Ablauf.
      - B7: Taschen bis auf 3 freie Plätze füllen: unsere Karte und EldoUIs Pfeil, ob sie verschiedene Gegenstände nennen.
  - **Umgesetzt (19.11.2026, EldoUI 0.7.3005, Issues #40, #41, #42):** `upstream-release` hält jetzt auch
    0.7.3002 (`df15974`), 0.7.3003 (`7b5e982`), 0.7.3004 (`6b68763`) und 0.7.3005 (`775b23d`), jedes ZIP byte-genau
    gegen seinen Commit geprüft. `f9c0fc9` mergt 0.7.3005 nach dem Fork, davor `f87148d` EldoUIs Doku-Historie bis
    0.7.3005. Für 0.7.3002 gab es kein Issue (am selben Tag wie 0.7.3003 erschienen).
    - Umfang 0.7.3001 → 0.7.3005: 30 Dateien, rund +1.600/−630 Zeilen, keine neue Datei. Das meiste ist der neue
      Layerwechsel (0.7.3002), Schriften für Namen in anderen Alphabeten (0.7.3003), Gnomensprint (0.7.3002–0.7.3004)
      und Fehler auf Schlachtfeldern (0.7.3005).
    - Konflikte: TOC (Version) und `Modules/MinimapLayer.lua` (F05, jetzt ganz EldoUIs; siehe `fehler.md`).
    - Fork-Features gegen 0.7.3005 geprüft: keins ist doppelt, keins überschneidet sich. Ohne Konflikt durchgelaufen
      und unabhängig: C1 (`E:DropTemplate`) neben EldoUIs Schrift-Objekten in `Core/Media.lua`; F23, C2 und E4 neben
      EldoUIs Kartenklick in `Modules/InfoBar.lua`; der Haken für `Blizzard_NamePlates` neben `E:SkipSnap` in
      `Modules/Nameplates.lua`.
    - Deutsches Paket: 17 Texte des alten Layerwechsels sind raus, die 49 neuen übersetzt (`ea79c06`). Wieder
      vollständig: 21.557 von 21.557.
    - Prüfungen: keine neuen WoW-API-Namen, keine Änderung an Tests oder am Nachbau nötig. Offline-Start: 630 bzw.
      636 Dateien, 103 Module (84 an), 0 Fehler, englischer und deutscher Client.
    - Beim Import gelernt: Im ZIP trägt jede Datei den Zeitstempel 1980-01-01, und Git übersah drei geänderte
      `.toc`-Dateien gleicher Größe. Die Import-Commits sind darum mit frisch eingelesenem Index gebaut; der Weg steht
      in `tools/ci/README.md`.
    - Version `0.7.3005-p1`. Im Spiel ist das Update noch nicht getestet.
    - Im Spiel prüfen (vorher `WTF` sichern; alte `EldoUI*`-Ordner löschen, das neue ZIP entpacken und das Spiel ganz
      neu starten, die Version steht in der TOC):
      - Login: `/eui errors` ohne neue Fehler; der Hinweis „Was ist neu“ zu 0.7.3005 kommt einmal, deutsch.
      - Layerwechsel: Klick auf die Layer-Anzeige, „Zu einem anderen Layer wechseln“; Statuszeilen deutsch, eine
        Einladung kommt im Fenster des Spiels. Mit „Anderen beim Wechseln helfen“: die Karte Einladen/Nicht jetzt.
      - Namen in kyrillischer, koreanischer oder chinesischer Schrift, falls einer auftaucht: Namensplaketten und Rahmen
        zeigen Zeichen statt leerer Kästchen.
      - Schlachtfeld betreten: keine Fehler von Kalender, Questverfolgung, Tooltip oder Weltkarte; Ergebnisfenster
        am Ende ohne Ruckler.
      - F23 (Gilden-Tooltip im Kampf) und F22 (Auktionshaus) wie vorher.
  - **Umgesetzt (23.11.2026, EldoUI 0.7.3100, Issues #3 und #5):** `upstream-release` hält jetzt auch 0.7.3006
    (`0874892`) und 0.7.3100 (`844f1b7`), jedes ZIP byte-genau gegen seinen Commit geprüft (`git archive`, `diff -r`).
    `b850d60` mergt 0.7.3100 nach dem Fork, davor `3f153cb` EldoUIs Doku-Historie bis 0.7.3100.
    - Umfang 0.7.3005 → 0.7.3100: 69 Dateien, rund +2.560/−270 Zeilen, vier neue Dateien (`Core/PvPRank.lua`,
      `Data/EldostarPlaces.lua`, `Data/ForeverFactions.lua`, `Data/Training/PetCare.lua`, alle in der TOC). Das meiste
      sind der PvP-Rang (Block, Leiste, Tooltip), die Fraktionen von WoW: Forever im Tagebuch, die Einstimmungsseiten
      für Barrow Deeps und Hyjalgipfel, das Jägertier im Trainingsfenster, die Heilmittel auf der Verbrauchsgüterleiste,
      die Volksfähigkeiten in der Tastenbelegung und der Umzug eines Charakters auf ein anderes Regelwerk; 0.7.3006 sind
      Würfelleisten, Beutefenster und Bankreiter.
    - Konflikte: TOC (Version), CHANGELOG, `Bindings.xml` und `Core/Bindings.lua`. Die Namen der neuen Tasten 10 bis 12
      setzen ihr Heilmittel mit `E:InSentence` ein wie die übrigen Tasten der Leiste (Deutsch behält das Substantiv groß).
    - Fork-Features gegen 0.7.3100 geprüft: keins ist doppelt, im Code überschneidet sich keins. Auf dem Bildschirm
      vielleicht: EldoUI Center legt die Verbrauchsgüterleiste weiter nach rechts (BOTTOM +420 statt +330), mit bis zu
      zwölf statt neun Schaltflächen; die Questgegenstandsleiste (fester Platz BOTTOMRIGHT −463, 246) könnte sie bei
      vielen Questgegenständen berühren (Rechnung der Gegenprüfung: bei 2560 Breite und voller Leiste ab sechs
      Gegenständen, vorher ab zehn). Im Spiel prüfen, dann ggf. den Platz der Questleiste je Layout setzen.
      Ohne Konflikt durchgelaufen und unabhängig: C1 (Masque) und die Tasten mit Umschalt/Strg/Alt auf der Verbrauchsgüterleiste gelten auch für die
      drei neuen Schaltflächen (dieselbe `CreateButton`); `E:InSentence` in `Chat/Core.lua` und `Gathering/Core.lua`
      neben EldoUIs Ausführungsmarke und dem Lernen neuer Vorkommen; F23, F24 und der Name conUI in `InfoBar.lua` neben
      dem PvP-Rang-Block; die Wowhead-Sprache in `QoL.lua` neben EldoUIs Flugleiste; der Name im DBM-Panel neben
      `E:BossModHidesTracker`.
    - Deutsches Paket: 9 Texte sind raus, die 116 neuen übersetzt (`dcd5e46`), 22 davon aus EldoUIs eigener
      Loot-Guide-Tabelle. „Fish“ heißt jetzt „Fisch“ (der Schlüssel benennt seit 0.7.3100 auch ein Futter des
      Jägertiers). Wieder vollständig: 21.664 von 21.664.
    - Prüfungen: vier neue WoW-API-Namen, sieben nicht mehr benutzte raus (`23a26d0`); keine Änderung an Tests oder am
      Nachbau nötig. Offline-Start: 635 bzw. 641 Dateien, 103 Module (84 an), 0 Fehler, englischer und deutscher Client.
    - CHANGELOG: Der Merge von 0.7.3001 hatte eine Zeile (Klassenbuff-Erinnerung) unter 0.7.2000 doppelt stehen
      lassen; sie ist raus, beide CHANGELOGs sind wieder EldoUIs plus der Abschnitt [Unreleased] des Forks.
    - Gegenprüfung (unabhängiger Prüfer, 23.11.2026): Importe byte-genau, den Merge in einem eigenen Klon wiederholt
      (dieselben vier Konflikte, alles andere gleich), `check_all.sh` grün, Zahlen in Notizen und Commits richtig.

      | Befund des Prüfers | Reaktion |
      |---|---|
      | F24: Der Finder ruft `ToggleAllBags` direkt auf (alter Weg, nicht aus dem Update); die Textprüfung des Tests liest ihn nicht, die Notiz zum Update nannte sie aber als Beleg | In `fehler.md` unter F24 eingetragen, die Notiz zum Update berichtigt; behoben im PR danach (Finder über das Taschen-Modul, Textprüfung über alle Lua-Dateien) |
      | Deutsch: fünf Sätze holprig (PvP-Rangleiste, Jäger in den Neuigkeiten, Obergrenze „öffnet sich“, „Sie“ wie Höflichkeitsform, „Obergrenze“ ohne „erreicht“) | Alle fünf geändert |
      | Namen aus dem Gedächtnis (Loyalitätsstufen, Futter, „Berg Hyjal“, „Gegenstandsinformationen werden abgerufen“) | Als Punkt für den Spieltest unten |
      | Glossar nicht nachgezogen | Neue Begriffe in `tools/locale/glossar-deDE.md` |
      | Questleiste neben der verschobenen Verbrauchsgüterleiste (plausibel) | Aussage oben berichtigt, Punkt für den Spieltest |
      | Sammeln lernt neue Vorkommen nur bei `LOOT_OPENED`; mit Auto-Loot schickt Forever beim Angeln nur `LOOT_READY` (F21), vielleicht auch beim Bergbau (plausibel, EldoUIs Code) | Punkt für den Spieltest; trifft es zu, an EldoUI melden |

    - Version `0.7.3100-p1`. Im Spiel ist das Update noch nicht getestet.
    - Im Spiel prüfen (vorher `WTF` sichern; alte `EldoUI*`-Ordner löschen, das neue ZIP entpacken und das Spiel ganz
      neu starten, die TOC hat neue Dateien):
      - Login: `/eui errors` ohne neue Fehler; der Hinweis „Was ist neu“ zu 0.7.3100 kommt einmal, deutsch.
      - Infoleiste: Block „PvP-Rang“ (Tooltip mit Rangpunkten und Obergrenze dieser Woche); Treffer und Zaubertreffer
        gleich dem Charakterbogen.
      - Verbrauchsgüterleiste: die drei Heilmittel an, je eine Taste darauf, auch mit Strg oder Umschalt gedrückt;
        mit Masque im selben Skin. Die Tastenbelegung zeigt „Beste Sorte benutzen: Mittel gegen Gift …“.
      - Bank: die Kaufschaltfläche auf der Seitenleiste; danach Rechtsklick auf den Ruhestein in den Taschen (F24).
      - Beute: Würfe in der Gruppe bekommen sofort ihre Leiste; das Beutefenster schließt mit Esc.
      - Jäger: Trainingsfenster, Reiter „Tierfähigkeiten“ mit Zufriedenheit, Loyalität und Futter (deutsch).
      - Instanzen: Stundenlimit 10; ein eigenes Limit bleibt.
      - Deutscher Client: die Loyalitätsstufen (Rebellisch … Bester Freund), die Futterarten und „Berg Hyjal“ so, wie
        das Spiel sie nennt; sonst die Übersetzung anpassen. „Gegenstandsinformationen werden abgerufen“ beim Würfeln.
      - `/eui move` mit voller Verbrauchsgüterleiste (die Heilmittel an) und mehreren Questgegenständen: Die beiden
        Leisten liegen nicht übereinander.
      - Sammeln mit Auto-Loot: eine Ader Heavy Thorium am Berg Hyjal abbauen; die Markierung zeigt Bergbau 300.
  - **Umgesetzt (26.11.2026, EldoUI 0.7.4001, Issue #11):** `upstream-release` hält jetzt auch 0.7.4000
    (`611cfd3`) und 0.7.4001 (`6b657da`), jedes ZIP byte-genau gegen seinen Commit geprüft (`git archive`, `diff -r`).
    Der Versionswächter hatte nur 0.7.4001 gemeldet: Am 25.11. fand er 0.7.4000, aber GitHub antwortete beim Anlegen
    des Issues mit HTTP 500 (der Lauf wurde rot, wie vorgesehen). `efe68ce` mergt 0.7.4001 nach dem Fork, davor
    `81f0090` EldoUIs Doku-Historie bis 0.7.4001.
    - Umfang 0.7.3100 → 0.7.4001: 68 Dateien, rund +2.830/−1.890 Zeilen. Neu ist `Data/RecipeThresholds.lua` (die
      Schwellen für Fertigkeitsanstiege von WoW: Forever, in der TOC), entfallen ist `Modules/MinimapLayer.lua`: Die
      Minikarte bietet keinen Layerwechsel mehr an. Das meiste sind Spieler ohne Realmnamen (Profile, Charakterdaten,
      Auktionspreise, Post, Spielernotizen mit dem vollen Namen in Anführungszeichen), der Start erst, wenn das Spiel
      den Charakter kennt (`Core/Init.lua`), Aktionsleiste 1 bei Übernahme und Fahrzeug, Questies Verfolgung und die
      Schätzung des Instanzlimits (Standard wieder fünf pro Stunde).
    - Konflikte: TOC (Version) und CHANGELOG. Doku: `current-release.md`, `getting-started.md`, `modules.md` und
      `showcase/features/interface.md` mit EldoUIs Text und dem Namen conUI, in `group.md` einmal den Namen ersetzt.
    - Fork-Fixes gegen 0.7.4001 geprüft (`fehler.md`): keiner ist doppelt. Fork-Features: keins ist doppelt; die
      Schaltflächen des Forks im Addon-Fach der Minikarte (RestedXP-Schrittliste) bleiben, der Layer-Chip daneben ist weg.
    - Deutsches Paket: 82 Texte sind raus, die 28 neuen übersetzt, 2 davon aus EldoUIs eigener Loot-Guide-Tabelle.
      Wieder vollständig: 21.610 von 21.610. Von den 82 gehörten 60 zum Layerwechsel (`MinimapLayer.lua` und seine
      Optionen in `Minimap.lua`), 22 zu Instanzprotokoll und Instanzlimit, Post, Spielernotizen, Questies Verfolgung und
      den geschätzten Berufsfarben des Loot Guides und des Berufsplaners. Der Commit `e63540c` nennt 72 und zählt die
      Berufsfarben nicht auf; berichtigt nach der zweiten Gegenprüfung.
    - Prüfungen: ein neuer WoW-API-Name (`GetCurrentRegion`), zwei nicht mehr benutzte raus; der Test der Profilseite
      bekommt einen Nachbau von `E:CreateProfile`. Offline-Start: 635 Dateien, 103 Module (84 an), 0 Fehler, englischer
      und deutscher Client.
    - Version `0.7.4001-p1`. Im Spiel ist das Update noch nicht getestet.
    - Im Spiel prüfen (vorher `WTF` sichern; alte `EldoUI*`-Ordner löschen, das neue ZIP entpacken und das Spiel ganz
      neu starten, die TOC hat eine neue Datei):
      - Login: `/eui errors` ohne neue Fehler; der Hinweis „Was ist neu“ zu 0.7.4001 kommt einmal, deutsch. Profil und
        Einstellungen sind dieselben wie vorher.
      - Minikarte: kein Layer-Chip mehr, die Schaltfläche der RestedXP-Schrittliste im Addon-Fach wie vorher.
      - Profile: „Neues Profil“ mit einem Namen, den es schon in anderer Schreibweise gibt, sagt, dass es ihn gibt.
      - Spielernotizen: `/eui note "Vorname Nachname" Text` speichert eine Notiz.
      - Berufe: Rezeptfarben und Berufsplaner mit den Schwellen von WoW: Forever.
    - Zweite Gegenprüfung (26.11.2026, ein unabhängiger Prüfer über den ganzen PR, ohne diesen Ordner zu kennen):
      Importe byte-genau gegen beide ZIPs, die Merges mit `--remerge-diff` nachgesehen (nur Versionszeilen und
      CHANGELOG), keine doppelten Fixes, alle Zahlen, Hashes und Testergebnisse nachgerechnet und gegen den alten Code
      nachgeprüft. Keine hohen oder mittleren Befunde. Was er fand und was daraus wurde:

      | Befund | Gewicht | Reaktion |
      |---|---|---|
      | Gildenhandwerker: Ein Charakter aus einer alten Liste („Joe“) und einer neuen („Joe Cutter“) steht doppelt da | niedrig | behoben: der Vorname allein weicht einer vollen Zeile mit diesem Vornamen und derselben Klasse (`Shadowed`) |
      | Gildenhandwerker: Ein Mitglied online heißt genau so wie der Vorname, das Flüstern ging trotzdem an „Vorname Nachname“ eines anderen | niedrig | behoben |
      | Gildenhandwerker: Ein Vorname allein aus einer alten Liste kann das falsche Mitglied online treffen (der eigentliche ist offline) | niedrig | bleibt: so beschrieben; das Flüstern schickt erst Enter ab |
      | Post: Zwei eigene Charaktere mit demselben Vornamen, „Zuletzt“ riet einen | niedrig | behoben: ein solcher Vorname bleibt, wie er ist |
      | Ist das Trennzeichen des Spiels kein Leerzeichen, passte ein mit Leerzeichen getippter Name nicht | niedrig | behoben: `C.NameKey` vergleicht in einer Schreibweise |
      | 72 statt 60 Layer-Texte; F03 statt F11 bei `UnitFrames.lua`; `MailName` im Kopf des Post-Tests; der Schlüssel trägt den Realm, nur ohne lesbaren Realm das Regelwerk | niedrig (Doku) | berichtigt |
      | Gildenhandwerker zeigten volle Namen gleich welchem Namensformat | kosmetisch | behoben: `E:FormatNameString` |
      | „Instance ruleset unavailable.“ als „Regelwerk der Instanzen …“ | kosmetisch | jetzt „Regelwerk für die Instanzzählung nicht verfügbar.“ |
      | „Fertigkeitssteigerungen“ in einem Loot-Guide-Text statt „Fertigkeitsanstiege“ | kosmetisch | bleibt: der Text kommt aus EldoUIs eigener Loot-Guide-Tabelle (so verlangt es der Ablauf) |
- **D2 CI** per GitHub Action:
  - `luac -p`, luacheck und TOC-Check;
  - bei Tag `v*` ein ZIP mit den sechs Addon-Ordnern.
  - **Umgesetzt:** `.github/workflows/ci.yml` (jeder Push und PR) und `release.yml` (Tag `v*`), Skripte und
    Beschreibung in `tools/ci/` (`check_all.sh` läuft lokal genauso). luacheck prüft nur Globals, gegen die Liste
    der heute benutzten WoW-API-Namen (`tools/ci/globals.lua`); Stilwarnungen bleiben aus, der Upstream-Code ist
    nicht dafür geschrieben. Das ZIP enthält alle acht `EldoUI*`-Ordner, nur von git erfasste Dateien.
  - **Geändert (17.12.2026):** Seit 0.7.5 heißen Release-Tags `conUI<Version>` (`conUI0.7.5`), siehe
    `tools/ci/README.md`, Abschnitt Release.
- **D3 Eigener Fork:**
  - **Umgesetzt:** Version `0.7.2001-p1` (EldoUI und deutsches Paket); der Hinweis „Was ist neu“ vergleicht die
    Version ohne Endung (`EldoUI/Core/Config.lua`, `CheckUpdateNote`). Fehlerbericht und Loot-Guide-Hilfe führen
    zu `con1338/WoW-UI-Addon`. Die Meldung von Journal-Daten (`LG.JOURNAL_DATA_ISSUE_URL`) geht bewusst weiter an
    Upstream: Die Daten pflegt EldoUI, nicht der Fork.
  - **Geändert (04.12.2026, Stufe 1 „unabhängig von EldoUI“):** Die Journal-Meldung führt jetzt zu conUIs Formular;
    ein Bot liest den Block (`tools/journal/`, `.github/workflows/journal.yml`). Weil conUIs Journal-Daten weiter auf
    EldoUIs aufbauen, bittet seine Antwort, denselben Block auch bei EldoUI einzufügen.
  - Der Versionscheck sendet über das Präfix `EldoUIVer` an Gilde und Gruppe (`EldoUI/Core/Plugins.lua:76`).
    Eine Version wie `0.7.2001.1` würde anderen EldoUI-Nutzern „newer version“ melden. Besser eine Endung
    `0.7.2001-p1` (wird ignoriert) oder den Versionscheck abschalten (Plugins > Notices).
  - **Geändert (17.12.2026):** Seit 0.7.5 hat conUI eigene Versionsnummern, und der Versionscheck sendet und liest
    nur unter dem eigenen Präfix `conUIVer`; die Endung `-pN` gab es bis 0.7.4003-p1 (`tools/ci/README.md`, Release).
  - Fehler-Links im Spiel zeigen auf das Upstream-Repo (`EldoUI/Core/Errors.lua:247`,
    `EldoUI/Modules/LootGuide/Options.lua:17`).
  - Schema-Nummern (`EldoUI/Core/Database.lua:588`) nicht selbst erhöhen, sonst kollidieren spätere
    Upstream-Migrationen.
- **D4 Offline-Test-Harness:** WoW-API-Stubs und Laden der Dateien in TOC-Reihenfolge. Aufwand mittel.
  - **Umgesetzt:**
    - Neu: `tools/harness/load_eldoui.lua` mit dem Spiel-Nachbau `tools/harness/wow.lua` und der neuen Prüfung
      `load` (eigener CI-Schritt „Ganzes Addon offline laden“). Der Lauf:
      - lädt alle Dateien der `EldoUI.toc` in ihrer Reihenfolge mit Addon-Namen und gemeinsamer Privattabelle,
        dann `ADDON_LOADED`;
      - lädt danach die Addons, die mit EldoUI laden (Gruppen-Pinnwand), und Bedarfs-Addons, sobald EldoUI sie per
        `C_AddOns.LoadAddOn` anfordert, aus ihren eigenen TOC-Dateien;
      - spielt `PLAYER_LOGIN` und `PLAYER_ENTERING_WORLD` wie ein erster Login ohne Einstellungen, dazu die
        gestarteten Timer;
      - schaltet zuletzt jedes Modul über `E:SetModuleEnabled` an, aus und zurück.
    - Zwei Läufe: englischer Client und deutscher Client. Beim deutschen wählt EldoUI selbst Deutsch und lädt das
      deutsche Paket samt `Fork.lua`.
    - Ergebnis beim Einbau: 608 bzw. 614 Dateien, 100 Module (80 starten an), alle 100 gleichzeitig an und aus,
      0 Fehler, gut 2 s pro Lauf.
    - Nachbau:
      - Die API-Namen aus `tools/ci/globals.lua` antworten. Wichtige sind von Hand gebaut: Spieler, Client, Zeit,
        Addons aus den echten TOCs, CVars, Timer, Hooks, Farben, Konstanten. Frames merken sich Größe, Anker wie
        im Spiel, Skripte, Attribute und Events. `ActionButtonTemplate` bringt seine Teile mit.
      - Der Rest ist ein „Mock“, aufrufbar und indizierbar; ein Aufruf antwortet nach dem Namen (`Is*` false,
        „Num“/„Count“ 0, sonst nil).
      - Andere Globals sind nil, wie bei einem fehlenden Addon.
    - Gegentest: `tools/harness/test_harness.lua` startet den Lauf mit einem absichtlich kaputten Modul
      (`fixtures/broken_module.lua`). Er muss fehlschlagen und Modul, Datei, Zeile und Phase nennen.
    - Beim Einbau gefunden wurden nur Lücken im Nachbau (Anker, Templates, Frame-Pools, TOC-Bedingungen, drei
      Blizzard-Funktionen, die LibActionButton hookt), kein Fehler in EldoUI.
    - Grenzen: Die Mocks sind großzügig. Wo das Spiel echte Daten liefern würde, nimmt der Code meist den Weg
      „keine Daten“. Der Lauf findet Abstürze und falsche Aufrufe, nicht falsches Verhalten oder Zeichnen.
      Beschrieben in `tools/ci/README.md`, mit dem Hinweis, was ein neuer `load`-Fehler bedeutet (echter Fehler
      oder Lücke im Nachbau).
    - Die Einzeltests mit ausgeschnittenem Code (`tools/share/`, `tools/clickcast/` usw.) bleiben. Sie prüfen
      Verhalten genauer, der Offline-Start prüft das Ganze.

## E – Performance

1. **Alles lädt beim Login:** 589 Dateien, rund 16,8 MB Lua, davon rund 1,8 MB für Module, die standardmäßig aus
   sind (FlightGames allein 0,66 MB). Upstream plant eine Aufteilung (`EldoUI/Core/Modules.lua:252`).
2. **Kein Profiling pro Modul:** Der zentrale Event-Dispatcher (`EldoUI/Core/Init.lua:200`) und `E.Ticker`
   könnten pro Modul messen (`/eui perf`).
   - **Umgesetzt (E2):**
     - Neu: `Core/Perf.lua` mit `/eui perf`. Der Befehl startet die Messung, und solange sie läuft, zeigt er die
       Ergebnisse. Dazu gibt es `stop`, `reset` und `copy`; `copy` öffnet ein Kopierfeld für Fehlerberichte.
     - Gemessen wird jeder Aufruf in `RunHandler` (`Init.lua`: `E:RegisterEvent`, `E:RegisterUnitEvent`, alle
       Modul-Events) und jeder Ticker-Aufruf (`Ticker.lua`), mit `debugprofilestop()`.
     - Gebucht wird auf den Besitzer: den Modulnamen, „Core“, den Namen, unter dem ein Teil sich angemeldet hat,
       oder den Anfang des Ticker-Schlüssels („InfoBar:holders“ → InfoBar).
     - Ergebnis: die zwölf teuersten Besitzer mit ms pro Sekunde, Anteil, Aufrufen und dem langsamsten Aufruf
       samt Event bzw. Schlüssel, dazu die Summe.
     - Standardmäßig aus. Ausgeschaltet prüfen Dispatcher und Ticker einen Wert pro Aufruf, sonst nichts.
     - Robust: Stoppen mitten in einem Handler ist sicher, und ein fehlerhafter Handler wird trotzdem gemessen
       und gemeldet.
     - Nicht gemessen: Frame-Skripte auf eigenen Frames eines Moduls (OnUpdate, OnEvent), Hooks auf
       Spielfunktionen, gesicherte Snippets, das Zeichnen des Spiels. Die Zeiten sind inklusiv: Löst ein Handler
       ein weiteres Event aus, zählt dessen Zeit mit.
     - Test: `tools/perf/test_perf.lua` (läuft in `tools/ci/check_all.sh tests`, 31 Prüfungen). Er nimmt
       `RunHandler` aus `Init.lua`, lädt `Ticker.lua` und `Perf.lua` ganz und läuft mit einer Uhr, die der Test
       selbst stellt.
     - Im Spiel prüfen:
       - `/eui perf` eingeben, ein paar Minuten spielen (Taschen, Kampf, Chat), wieder `/eui perf`. Erwartung:
         eine Liste mit Modulen und plausiblen Werten (meist deutlich unter 1 ms/s).
       - `/eui perf copy`: Das Ergebnis steht im Kopierfeld.
       - `/eui perf stop`: Die Messung endet. Danach `/eui errors`: keine Lua-Fehler.
     - Im Spiel geprüft (15.11.2026): 3 Minuten mit Kampf gemessen, Liste und Kopierfeld wie erwartet, keine
       Lua-Fehler. Gesamt 4,5 ms/s; 68 % davon die Infoleiste mit einem Ausreißer von 130 ms (daraus E4).
3. **OnUpdate ist sauber:** Frames verstecken sich im Leerlauf. Einzig Combat Text setzt pro Frame Punkt,
   Skalierung und Alpha jeder Zeile (`EldoUI/Modules/CombatText/Engine.lua:360`). Niedrige Priorität.
   - **Umgesetzt (E3, zusammen mit C5):** Die Updater der Scroll-Zeilen (`Engine.lua`) und der Plakettenzahlen
     (`Plates.lua`) setzen nur noch, was sich seit dem letzten Bild geändert hat: Skalierung, Punkt, Alpha und
     Sichtbarkeit. `ClearAllPoints` fällt pro Bild weg; jede Zeile hat einen festen Punkt, den `SetPoint`
     verschiebt, `Release` räumt ihn ab. Eine stehende Zeile (Stapel, haftende Zeilen nach dem Auftakt) kostet
     nach ihrem ersten Bild keinen Aufruf mehr. Test: `tools/combattext/test_punchy.lua` (siehe C5).
4. **Speicher-Block der Infoleiste ruckelt (E4, im Spiel gefunden):** `/eui perf` zeigte für die Infoleiste
   3,06 ms/s und einen langsamsten Aufruf von 130 ms („InfoBar:holders“). Der Block „Mem“ (im Stil „Full“
   dabei) ließ alle 30 s `UpdateAddOnMemoryUsage` laufen. Mit Questie, AtlasLoot, Details und DBM steht das
   Spiel dabei rund 130 ms still, also ein Ruckler alle 30 s.
   - **Umgesetzt (E4):** `Modules/InfoBar.lua` (`memorySnapshot.Read` und der Block „Memory“).
     - Jede Messung wird mit `debugprofilestop()` gestoppt. Bis zur nächsten vergehen 3 s pro Millisekunde,
       die sie gedauert hat, mindestens 30 s, höchstens 10 Minuten. Bei 130 ms also etwa alle 6,5 Minuten;
       kleine Addon-Sammlungen bleiben bei 30 s.
     - Der Tooltip liest beim Öffnen frisch, wenn der letzte Stand älter als 10 s ist, und die Leiste zeigt
       dann dieselbe Summe. Seine Neuzeichnungen alle 5 s nehmen den gehaltenen Stand.
     - Wie vorher: im Kampf nie von selbst, ein Klick (gibt Speicher frei) liest sofort.
     - Test: `tools/infobar/test_memory_poll.lua` (läuft in `tools/ci/check_all.sh tests`). Er schneidet den
       Speicher-Teil aus `InfoBar.lua` heraus und läuft mit einer eigenen Uhr, deren Messung eine feste Zeit
       dauert. Geprüft: 5 statt 61 Messungen in 30 Minuten bei 130 ms, 30 s bei 5 ms, höchstens 10 Minuten bei
       1 s, ohne Uhr wie bisher; Tooltip frisch nur auf altem Stand, Leiste zieht nach; Neuzeichnungen lesen
       nie; im Kampf nur per Klick.
     - Im Spiel prüfen: `/eui perf`, ein paar Minuten spielen, `/eui perf`. Erwartung: Die Infoleiste fällt von
       rund 3 ms/s deutlich herunter, kein Ruckler alle 30 s. Mit der Maus auf „Mem“: frische Werte, Leiste
       und Tooltip zeigen dieselbe Summe.
     - Im Spiel geprüft (15.11.2026), 4 Minuten `/eui perf` nach `/reload`: Infoleiste 0,31 ms/s statt 3,06 ms/s,
       langsamster Aufruf 0,24 ms statt 130 ms; EldoUI gesamt 2,13 ms/s statt 4,51 ms/s. In den 4 Minuten fiel
       keine Messung an (die nächste kommt bei diesem Setup nach etwa 6,5 Minuten). Tooltip über „Mem“:
       Leiste und Tooltip zeigen dieselbe Summe.
