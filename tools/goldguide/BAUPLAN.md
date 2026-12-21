# Bauplan: Gold-Farm-Guide im Loot Guide

Stand: 2026-12-05. Der Nutzer hat entschieden (Abschnitt „Entscheidungen des Nutzers“). **Paket 1 (Daten) und Paket 2
(Rechnung) sind umgesetzt** (Branch `claude/goldguide-data`, Abschnitt 6.1), **Paket 3 (die Seite „Gold farmen“) auch**
(Branch `claude/goldguide-page`, Abschnitt 6.1): Seit Paket 3 ist der Guide für Spieler sichtbar (Reiter „Gold farmen“,
`/eui gold`). **Paket 5 (Eichen und daneben stellen)** ist umgesetzt (2026-12-06, Branch `claude/goldguide-calibrate`,
Abschnitte 1.2 „Eichen“ und 6.1). **Paket 6 (Angeln)** ist umgesetzt (2026-12-06, Branch `claude/goldguide-fishing`,
Abschnitte 4 und 6.1). **Paket 7 (Bergbau)** ist umgesetzt (2026-12-21, Branch `claude/practical-franklin-grt3nx`,
Abschnitte 4b und 6.1). Je Paket: Untersitzung, Prüfung, Gegenprüfung, PR.

Wunsch des Nutzers (Horde, PvE, EU, deutscher Client, Stufe 42, spielt allein): Der Guide zeigt, **welche Stellen sich
gerade lohnen, um Gold zu farmen**. Zuerst Mobs und ihre Drops, als Zusatz eventuell Angeln; Kürschnern, Kräuter und
Erz vorerst nicht (Erz seit 2026-12-21: Bergbaurouten, Abschnitt 4b). Alle Stufen, mit Filter auf die eigene Stufe. Preise **nur aus dem eigenen Auktionshaus-Scan**,
keine externen Preisseiten, keine mitgelieferten Preise.

Alle Zahlen unten sind gemessen: classic-db @ `be949c5` (der Stand von `EldoUI_LootData`, Version „con-2“), gebaut mit
`tools/lootdata/build_db.sh` (36 s im Container), dazu Client-Tabellen von wago.tools (WoW: Forever 1.60.1.71309 und
Classic Era 1.15.9.70576). Die Planzahlen kamen aus Mess-Skripten in `tools/goldguide/proto/` (bis Commit `14c123f`;
`git show 14c123f:tools/goldguide/proto/gold_proto.py`); `gen/gold.py` und `tools/lootguide/test_gold.lua` haben sie
ersetzt, die Skripte sind entfernt (Abschnitt 5, „So nachrechnen“). Was sich nicht messen ließ, steht als **offen** da.

## Kurzfassung

- **Rechnung:** Gold pro Kill = Münzen (Mittel aus `MinLootGold`/`MaxLootGold`) + Σ erwartete Menge × Wert jedes
  Drops. Wert = Auktionspreis aus dem eigenen Scan (abzüglich Auktionshaus-Anteil), höchstens bis hinunter zum
  Händlerpreis; Graues und Seelengebundenes immer Händlerpreis, Questdrops nie. Gold pro Stunde = Gold pro Kill ×
  Kills pro Stunde; die Kills kommen aus einem einfachen, erklärbaren Zeitmodell (Kampfzeit nach Stufe und Rang, Rast,
  Looten, Laufweg im Lager) mit einer Obergrenze aus Lagergröße und Respawn.
- **Daten:** `EldoUI_LootData` hat dafür heute fast nichts: keine Münzen, keine Händlerpreise, keinen Respawn, keine
  Welt-Drops in `LD.loot`, kein Graues und kaum Handelswaren; nur 123 der 251 Kandidaten der Stufe 38–48 haben
  überhaupt einen `LD.loot`-Eintrag. Vorschlag: **eine neue Datei `Gold.lua`** aus einem neuen Generator
  `gen/gold.py`, rund **880 KB** (kompakt, Welt-Drops pauschal je Qualität) statt 2,2 MB (jedes Item einzeln). Heute
  sind es 3,8 MB; Ladezeit +10 ms, Lua-Speicher +1,4 MB (gemessen mit Lua 5.1). `LD.format` bleibt 2. *Umgesetzt
  (Paket 1, nach der Gegenprüfung):* 966 KB mit den Feldern fürs Entzaubern, 2 843 Kreaturen (6.1).
- **Beispiel Stufe 38–48** (offene Welt, Spieler 42, ohne Elite, Lager ab 4 Exemplaren; Stand nach der Gegenprüfung,
  Abschnitt 5): **Variante A** (nur Münzen und Händlerpreise) 8,4 bis 12,6 g/h in den Top 15, vorn Todesstoßtaranteln
  (Sümpfe des Elends), Basilisken und Eisenfellbären (Feralas), Wüstenläufer (Tanaris) und Felselementare (Ödland); die
  Skullsplitter-Trolle des ersten Prototyps fielen heraus (geteilte Spawnpunkte). **Variante B** (mit
  **erfundenen** Auktionspreisen) 14,2 bis 20,4 g/h; Elementar-Verbannte (Elementarfeuer, -erde), Spinnen (Spinnenseide)
  und Mobs mit Mustern rücken nach vorn. Das passt zu bekannten Farmstellen dieser Stufe (mit Vorsicht, Abschnitt 5).
- **Die Rangliste ist empfindlich:** Die Top 15 liegen in A nur 30 % auseinander; eine andere Kampfzeit oder ein anderer
  Stufeneffekt tauscht 4 bis 10 der 15 Plätze. Der Guide soll darum **Gruppen** zeigen („sehr gut / gut“), die Annahmen
  im Tooltip offenlegen und eigene Messungen der Farming-Leiste daneben stellen.
- **Angeln:** classic-db hat Fang-Tabellen für 135 Gebiete und die Fertigkeit für 65; der Händlerwert liegt bei 10 bis
  24 Kupfer pro Wurf (rund 0,25 bis 0,7 g/h bei 300 Würfen). Ohne Auktionspreise für Fisch lohnt es nicht; mit Scan ist
  eine Schätzung je Zone möglich. Empfehlung: als letztes, kleines Paket.
- **Bergbau** (Paket 7, Abschnitt 4b): Runden durch die Vorkommen aus GatherMate2 und den eigenen Funden, nach Gold pro
  Stunde, auch über die Zonengrenze; Planer aus GatherRoutes; wie oft eine Stelle ein Vorkommen trägt, kommt aus den
  Pools von classic-db (`LD.goldMineFill`). Mit Händlerpreisen bei Fertigkeit 300 rund 10 bis 14 g/h.
- **7 Pakete** (Abschnitt 6), **9 offene Fragen** mit Empfehlung, **9 Risiken**.

## Entscheidungen des Nutzers (2026-12-05)

Nummern wie die offenen Fragen in 6.2.

1. **Welt-Drops pauschal je Qualität** (kompakt), bewertet mit einem Faktor aus dem eigenen Scan. Der Faktor ist
   **vorsichtig**: das **untere Viertel** (25-%-Quantil) von (Netto-Auktionspreis ÷ Händlerpreis), nicht der Median,
   weil im Auktionshaus nur Angebote stehen, keine Verkäufe. Mindestens **10 Items** der Qualität mit Scan-Preis,
   sonst Faktor 1 (bei 10 Items liegt das Viertel zwischen dem 3. und 4. billigsten; darunter entscheiden ein bis zwei
   Items). Der Faktor ist nie kleiner als 1.
2. **Preis** wie empfohlen: `GetUsualPrice` (Median der Tagestiefs, 14 Tage, ab 3 Tagen); sonst der letzte Preis als
   „unsicher“ mit den Schutzstufen aus 1.3; netto nach Auktionshaus-Anteil; nie unter dem Händlerpreis. Ohne jeden
   Scan nur Händlerpreise mit Hinweis.
3. **Elite standardmäßig aus** (Schalter, Faktor 3 in der Kampfzeit).
4. **Einträge je Mob** (nicht je Lager).
5. **Stufenfilter**: Spielerstufe −4 bis +3, dazu „alle Stufen“.
6. **Kürschnern**: nicht jetzt; das Datenformat lässt es später zu, ohne Format-Bruch.
7. **Angeln**: ja, als **letztes Paket**, ohne Fischschwärme. Der Nutzer angelt entspannt an einer Stelle; später
   „Wert pro Wurf je Zone × eigene Würfe pro Stunde aus dem Fanglog“. `goldFormat` 1 lässt eine Tabelle `LD.goldFish`
   zu.
8. **Entzaubern: ja, als Schalter** (der Nutzer hat einen Twink mit Verzauberkunst). Zählt für grüne, blaue und
   violette Rüstung und Waffen, die nicht beim Aufheben gebunden sind; hat der **aktuelle** Charakter selbst
   Verzauberkunst, auch für gebundene. Wert = max(Netto-Auktionswert bzw. Händlerpreis, Entzauberungswert). Die Regel
   kommt aus `EldoUI/Modules/Auction.lua` (jetzt ohne `GetItemInfo` aufrufbar: `M:DisenchantResultsFor`). Ein Item
   zählt nur, wenn ein gespeicherter Charakter (Realm und Fraktion) Verzauberkunst mit genug Fertigkeit für die
   Itemstufe hat; die nötige Fertigkeit kommt aus Forevers `ItemDisenchantLoot`.
9. **Angebotszahl im Vollscan**: erst nach Paket 3 entscheiden.

## 1. Die Rechnung

### 1.1 Gold pro Kill

**Münzen.** `creature_template` hat die Spalten `MinLootGold` und `MaxLootGold` (Kupfer; geprüft in `meta.json` der
Momentaufnahme). 2 869 der 10 384 Kreaturen haben Münzen. Der Server würfelt gleichverteilt zwischen beiden Werten;
der Guide nimmt das Mittel. Tiere geben keine Münzen (73 Tiere unter den Kandidaten 38–48, keines mit Münzen); bei
Humanoiden der Stufe 38–48 machen Münzen 29 % des Werts pro Kill aus (Händlerpreise).

**Drops.** Für jede Zeile der Loot-Tabelle die **erwartete Menge pro Kill** (nicht „mindestens einmal“ wie in
`gen/loot.py`, denn Gold zählt jede Kopie):

- Gruppe 0: Chance × mittlere Anzahl (`mincountOrRef` bis `maxcount`, Mittel). Gruppe > 0: genau eine Zeile je Wurf;
  Zeilen mit eigener Chance behalten sie, die Zeilen mit Chance 0 teilen sich den Rest von 100 gleich (dieselbe Regel
  wie Regel 2 in `gen/loot.py`). Die erwartete Menge ist die Chance der Zeile × Anzahl.
- Referenz (`mincountOrRef < 0`) mit Chance p und `maxcount` n: p × n × erwartete Menge der Referenztabelle (rekursiv).
- **Questdrops** (negative Chance) zählen **nicht**: sie fallen nur mit der Quest und sind nicht verkäuflich.
- **Bedingungen:** Zeilen, die nur mit aktivem Event fallen (`loot.Conditions.is_event`, dieselbe Regel wie heute),
  zählen nicht. Alle anderen Bedingungen ändern keine Chance (wie heute).

**Welt-Drops 60000–60999.** Heute fallen sie nach Regel 1 aus `LD.loot` heraus; für Gold zählen sie **mit**, denn sie
sind ein großer Teil des Werts. Gemessen:

| | |
|---|---|
| Tabellen | 294 (`reference_loot_template` 60000–60999) |
| Zeilen | 29 905: grau 322, weiß 1 785, **grün 24 600**, blau 2 685, episch 513 |
| Kreaturen der Auswahl (unten) mit Verweis darauf | 3 279 von 3 538 |
| Anteil am Wert pro Kill, Kandidaten 38–48, Händlerpreise | **39,7 %** (grau 19,6, grün 17,0, blau 1,6, weiß 1,3, episch 0,2) |
| je Item gespeichert | 29 904 Einträge, 430 KB |
| pauschal je Qualität gespeichert | 294 Einträge, 38 KB (unten) |

Die übrige Zusammensetzung (Variante A, 251 Kandidaten, Summe aller Werte pro Kill): eigene graue Drops 21,3 %, Münzen
18,8 %, eigene weiße Drops (Handelswaren, Stoff) 17,5 %, eigene grüne Drops 2,7 %.

**Pauschal statt je Item.** Ein Welt-Drop hat pro Kill eine winzige erwartete Menge: 72 380 Einträge grüner Items in
den Kreatur-Tabellen selbst liegen unter 0,1 % pro Kill und bringen zusammen über alle Mobs nur 4 g Händlerwert. Je
Item einen Auktionspreis nachzuschlagen, ändert das Ergebnis kaum, kostet aber 1,3 MB. Vorschlag (Frage 1):

- Ein Item mit erwarteter Menge ≥ 0,1 % pro Kill steht einzeln drin (Kreatur-Tabelle und Referenzen außer
  60000–60999).
- Alles darunter und **jede Welt-Drop-Tabelle** steht **pauschal je Qualität**: Summe aus erwarteter Menge ×
  Händlerpreis (`q2:<Kupfer>`).
- Zur Laufzeit wird ein pauschaler Händlerwert mit einem **Qualitätsfaktor aus dem eigenen Scan** bewertet
  (Entscheidung 1, so umgesetzt): das **untere Viertel** über alle ungebundenen Items dieser Qualität mit Scan-Preis
  von (Netto-Auktionspreis ÷ Händlerpreis), je Qualität (nicht je Itemstufe), ab 10 Items, nie unter 1. Ohne Scan
  ist der Faktor 1 (Händlerpreis). Das ist erklärbar („grüne Welt-Drops: Händlerwert × Faktor, aus N grünen Items
  deines Scans“) und braucht keine fremden Preise.

**Wert eines Items** (Frage 2):

| Item | Wert |
|---|---|
| grau (Qualität 0) | Händlerpreis |
| seelengebunden beim Aufheben (`bonding` 1) oder Quest-Item (`bonding` 4) | Händlerpreis (oft 0) |
| sonst, mit Scan-Preis | max(Händlerpreis, Auktionspreis × (1 − Auktionshaus-Anteil)) |
| sonst, ohne Scan-Preis | Händlerpreis, im Eintrag als „ohne Auktionspreis“ gezählt |
| grün/blau/violett, Rüstung oder Waffe, mit Verzauberer (Entscheidung 8) | max(Wert oben, Entzauberungswert) |

Der Auktionshaus-Anteil steht schon im Auktions-Modul (`FACTION_CUT` 5 %, `NEUTRAL_CUT` 15 %, `M.HouseCut()`). Der
Händlerpreis ist die Untergrenze, weil man jedes Item verkaufen kann. *Umgesetzt (Entscheidung 8):* Der
Entzauberungswert zählt, wenn ein Charakter auf Realm und Fraktion Verzauberkunst hat (Abschnitt 6.1, Paket 2).

### 1.2 Vom Wert pro Kill zum Wert pro Stunde

Ein Modell, das sich in einem Tooltip erklären lässt. Je Mob das **größte Lager** (dieselbe Lager-Regel wie
`gen/camps.py`: k-means mit höchstens 3 Gruppen, Zusammenlegen unter 80 Yards):

```
Kampfzeit  = 20 s × max(0,5; 1 + 0,08 × (Mobstufe − Spielerstufe)) × (3 bei Elite)
Zyklus     = Kampfzeit × 1,25 (Rast) + 5 s (Looten) + max(10 Yards; Abstand zum nächsten Spawn) ÷ 7 Yards/s
Tempo      = 3600 ÷ Zyklus                      (Kills pro Stunde, wenn immer ein Mob da ist)
Respawn    = Spawns im Lager × 3600 ÷ mittlerer Respawn der Spawns im Lager
Kills/h    = min(Tempo, Respawn)
Gold/h     = Gold pro Kill × Kills/h
```

Begründung der Annahmen:

| Annahme | Wert | Begründung |
|---|---|---|
| Kampfzeit gleich starker Mob | 20 s | Grobe Größe für eine Klasse ohne Gruppe in Grün/Blau auf Stufe 40; bewusst eine runde Zahl, die die Farming-Leiste später eicht (unten) |
| Stufeneffekt | 8 % je Stufe, mindestens 50 % | Höhere Mobs halten länger und treffen öfter; graue Mobs sterben schnell, aber nicht in null Sekunden |
| Elite | × 3 | Elite haben grob dreifache Lebenspunkte; Elite sind standardmäßig aus (Frage 3) |
| Rast | 25 % der Kampfzeit | Essen/Trinken nach einigen Kämpfen |
| Looten | 5 s | Leiche anklicken, Fenster, Laufen |
| Laufweg | mittlerer Abstand zum nächsten Spawn desselben Mobs im Lager (in der Ebene), mindestens 10 Yards, 7 Yards/s | Normale Laufgeschwindigkeit ohne Reittier; Mobs dazwischen zählen nicht (Risiko 4); die Höhe zählt nicht, weil man Hänge und Rampen ohnehin auf Wegen läuft |
| Laufweg bei einem Spawn (`SOLO_WALK`) | 120 Yards | Ein Lager aus einem Spawn hat keinen nächsten; 120 Yards stehen für den Weg zum nächsten Mob derselben Art in der Gegend. Solche Lager ranken nie (Grenze 4), der Wert zählt nur mit `minCamp` darunter |
| Lagergröße | erwartete Exemplare (Summe über die Punkte: ein geteilter Punkt `creature_spawn_entry` 1/n, Spawngruppen `MaxCount`, Pools `max_limit`, Event-Anteil) | nach dem CMaNGOS-Kern (Abschnitt 6.1, Gegenprüfung); eine Dezimalzahl |
| Respawn | `creature.spawntimesecsmin`/`max` (Mittel; im Lager nach Exemplaren gewichtet; `RespawnOverride` einer Spawngruppe gilt vor) | classic-db hat **keine** Spalte `spawntimesecs`, sondern diese beiden. Häufigste Werte: 300 s (27 890 von 66 537 Spawns), 7 200 s (6 818), 275 s (5 989), 120 s (3 166) |
| Raren, Bosse | nicht in der Rangliste | Rang 2, 3, 4: Einzelspawns mit langen, oft zufälligen Respawns; sie haben die Welt-Seite |
| Lager unter 4 Spawns (seit der Gegenprüfung: 4 erwartete Exemplare) | nicht in der Rangliste | Ein Einzelspawn ist kein Farmplatz; ohne die Grenze stand in Variante B ein Einzelmob (Schlammwühler, 1 Spawn, 10 Kills/h) auf Platz 1 |

**Wie empfindlich die Rangliste ist** (gemessen mit dem Prototyp, `proto/analyse.py` bis `14c123f`; „gleich“ = wie
viele der 15 Mobs der Basis-Rangliste auch nach der Änderung in den Top 15 stehen; Verschiebung = Median der Rangänderung dieser 15):

| Änderung | A: gleich / Verschiebung | B: gleich / Verschiebung |
|---|---|---|
| Kampfzeit 10 s statt 20 | 10/15, 5 | 6/15, 44 |
| Kampfzeit 30 s | 11/15, 2 | 12/15, 3 |
| Stufeneffekt 0 % statt 8 % | 8/15, 7 | 5/15, 15 |
| Stufeneffekt 15 % | 8/15, 3 | 10/15, 5 |
| Rast 0 % statt 25 % | 13/15, 1 | 8/15, 6 |
| Rast 50 % | 14/15, 1 | 14/15, 3 |
| ohne Respawn-Grenze | 11/15, 3 | 13/15, 3 |
| Lager ab 1 Spawn statt 4 | 15/15, 0 | 14/15, 1 |
| Lager ab 8 Spawns | 15/15, 0 | 14/15, 1 |
| gar kein Zeitmodell (nur Gold pro Kill) | 6/15, 26 | 4/15, 24 |

Lesart: Ohne Zeitmodell kippt die Liste (Mobs mit hohem Wert pro Kill, aber zu hoher Stufe oder kleinem Lager). Mit
Modell hängt die Reihenfolge innerhalb der Top 15 vor allem an Kampfzeit und Stufeneffekt; die Werte liegen eng
(A: 12,6 bis 8,9 g/h). Folge für die Oberfläche: **Gruppen statt Plätze** (z. B. „Spitze“ = bis 15 % unter dem
Besten, „gut“ = bis 35 %), die Annahmen im Tooltip, und die eigene Messung daneben.

**Eichen mit der Farming-Leiste und MobInfo** (Paket 5, umgesetzt; was anders kam als im Vorschlag, steht unter
„Paket 5, umgesetzt“ in 6.1). Die Farmleiste (`EldoUI/Modules/Farming.lua`) speichert jede Sitzung je Zone:
`FarmSessions.zones[zone] = { t, d = Sekunden, g = Münzen, v = Gegenstandswert, x, i, k = geplünderte Leichen, c = Charakter,
lv, n }`. **Neu seit Paket 5:** `lv` = Spielerstufe beim Start der Sitzung (übersteht ein `/reload` mitten in der
Sitzung über `SaveSession`/`RestoreSession`), `n = { [npcID] = Anzahl }` = geplünderte Leichen je Kreatur aus den GUIDs
der Leichen (`Creature-0-…-npcID-…`), die 20 häufigsten (Gleichstand: kleinere ID). Alte Sitzungen haben beides nicht
und bleiben lesbar (Verlauf, Summen, Tagebuch unverändert). `LG.Gold` meldet sich mit `Farming:RegisterCallback(owner,
fn)` an, wenn der Loot Guide startet, und wieder ab, wenn er aus geht; nach jedem Speichern und Löschen ruft die
Farmleiste die angemeldeten Funktionen (`fn(record)` bzw. `fn(nil)`, jede geschützt, ein Fehler stoppt die anderen
nicht). MobInfo hat denselben kleinen Rückruf für neu aufgezeichnete Leichen (`fn({ [npc] = true })`). Beide Module
kennen den Loot Guide nicht.

*Nur Leichen mit Beute zählen.* Farming zählt `k` über das Beutefenster (`OnLootWindow`: die Quellen der Plätze,
`GetLootSourceInfo`), MobInfo zählt `k` je Kreatur ebenso (`ScanLoot`). Eine Leiche ohne Beute hat kein Beutefenster
mit Plätzen und zählt nicht. Im CMaNGOS-classic-Kern (`mangos-classic` @ `255ab4b`) zeigt der Server mit
`Corpse.EmptyLootShow = 1` (Voreinstellung) zwar auch für eine leere Leiche ein Beutefenster (`Loot::CreateLoot`,
`m_isFakeLoot`), aber ohne Plätze: `GetNumLootItems()` ist 0, beide Module zählen nichts. Folge: Gezählte Kills sind zu
niedrig und beobachtete Dropraten zu hoch (Rate unter der Bedingung „Leiche hatte Beute“). Ausgleich mit `P_beute`, der
Wahrscheinlichkeit, dass eine Leiche Beute hat (`LG.Gold.LootChance`):

- **Mit Münzen: 1.** `Loot::CreateLoot` (`src/game/Loot/LootMgr.cpp`, Fall `LOOT_CORPSE`) ruft
  `GenerateMoneyLoot(MinLootGold, MaxLootGold)` auf, sobald `MaxLootGold > 0` ist, auch wenn die Loot-Tabelle nichts gibt
  (`if ((LootId && FillLoot(…)) || MaxLootGold > 0)`); `Loot::GenerateMoneyLoot` würfelt `urand(min, max)` (bei
  `max <= min` genau `max`), also nie unter `MinLootGold`. Alle Kreaturen in `Gold.lua` mit Münzen haben
  `MinLootGold > 0` (gemessen bei `be949c5`: keine mit `MinLootGold` 0 und `MaxLootGold` > 0), ihre Leiche hat also immer
  Geld. Forever ist Blizzards Server, nicht CMaNGOS; der Kern ist die Referenz für die Regeln, kein Beweis für Forever.
- **Ohne Münzen, seit der Korrekturrunde aus den Daten:** `gen/gold.py` rechnet `P_beute` genau nach den Regeln des
  Kerns und schreibt es in `LD.goldLoot` (nur unter 1, 843 Kreaturen; README der Werkzeuge, Abschnitt `Gold.lua`).
  Bedingte Zeilen zählen, wie ein Spieler ohne die Quest sie sieht: Questdrops unsichtbar, Event-Zeilen ohne ihr
  Event leer, beide nehmen in ihrer Gruppe trotzdem ihren Anteil. Münzen ab `MinLootGold` 0 rechnet der Generator mit
  (fehlen 1-mal in `MaxLootGold` + 1; bei `be949c5` keine solche Kreatur). Nie unter 0,05 (`MIN_LOOT_CHANCE`: eine
  Leiche zählt höchstens als 20 Kills). Ältere Beutedaten (ohne `goldLoot`) nimmt die Laufzeit mit der Näherung
  `1 − Π(1 − min(1, ev))` über die Items (Referenzen eingerechnet) und die Pauschalen, als fiele jedes für sich; sie
  ist der Grund für den Generator: Gruppen (genau eine Zeile je Wurf) machen die Näherung für einige Kreaturen zu niedrig, Quest- und
  Event-Zeilen (sie geben nichts Sichtbares) oder Referenzen mit `maxcount` > 1 zu hoch. **Gemessen** gegen den genauen
  Wert nach den Server-Regeln (Gruppe 0 jede Zeile für sich; Gruppe > 0: eigene Chancen nacheinander, die Zeilen mit
  Chance 0 teilen den Rest; Referenz `maxcount`-mal; Quest- und Event-Zeilen geben nichts) auf der Momentaufnahme
  `be949c5`, alle 889 Kreaturen von `Gold.lua` ohne Münzen: Näherung ÷ genau im Median 1,000, 5–95 % 0,986 bis 1,182;
  höchstens 5 % daneben bei 727, 10 % bei 771, 20 % bei 843. Die Spitzenmobs fast genau: 769 0,860/0,860, 1551
  0,724/0,724, 5268 0,749/0,752, 5272 0,770/0,772, 5286 0,850/0,852, 2592 0,912/0,893. Die größten Ausreißer: 3472, 3473,
  4130, 4131, 4133 (Gruppen mit sicherem Drop: 0,58 bis 0,68 statt 1,0) und 6220, 12803 (1,8-mal zu hoch). Nach der
  Korrekturrunde bei den 44 Spitzenmobs (Top 15 bei Spielerstufe 38–48) ohne Münzen genau gegen Näherung: 769
  0,860/0,860, 1551 0,724/0,724, 5268 0,752/0,749, 5272 0,772/0,770, 8956 0,829/0,828, 5305 0,744/0,741, 2592
  0,892/0,912, 2736 0,887/0,911, 92 0,894/0,914, 2791 0,891/0,914.
- **Tempo:** Ein geplünderter Kill zählt als `1 / P_beute` Kills. **Drop-Vergleich:** Die erwartete Rate je geplünderter
  Leiche ist `Chance / P_beute`.

*Häuten, Bergbau, Kräuter, Taschendiebstahl.* Ein Kürschner-Fenster hat dieselbe Kreatur-GUID wie die Leiche; vor der
Korrekturrunde zählten Farming und MobInfo es als Leiche, auch bei einer leeren Leiche, die man nur häutet, und MobInfo
nahm Leder und Bälge als Beute der Kreatur auf. Für einen Kürschner war der Tempo-Faktor dadurch bei 14 der 20
Spitzen-Wildtiere um ×1,11 bis 1,38 zu hoch, und der Drop-Vergleich meldete fälschlich „seltener als erwartet“. Jetzt
markiert `E:LootFromGathering()` (`Core/LootKind.lua`, ohne neue Abhängigkeit) das Beutefenster nach einem eigenen
erfolgreichen Zauber (`UNIT_SPELLCAST_SUCCEEDED` für `"player"`, höchstens 5 s vorher, bis das Fenster schließt):
Häuten 8613, 8617, 8618, 10768 und Forevers eigene 1240952, 1240963, 1240974, 1240987; Bergbau 2575, 2576, 3564, 10248,
1235230, 1240951, 1240962, 1240973, 1240986; Kräutersammeln 2366, 2368, 3570, 11993, 1235236 (Forevers Client-Tabelle
`SkillLineAbility`, Build 1.60.1.71309, Fertigkeitslinien 393, 186, 182); Taschendiebstahl 921 (öffnet ebenfalls ein
Beutefenster mit Kreatur-GUID). Beide Module zählen ein solches Fenster nicht, MobInfo nimmt auch seinen Inhalt nicht
auf. **Schon gespeicherte MobInfo-Daten bleiben, wie sie sind:** Wer vorher gehäutet hat, hat dort zu viele Leichen und
Leder als „Beute“; das wächst mit neuen Leichen heraus.

*Kills im Kampf.* `Farming:OnLootWindow` zählte im Kampf nichts (`InCombatLockdown()`), MobInfo prüft das nicht. Die
Sperre stand ohne Begründung im Code (seit dem Import von EldoUI 0.7.2001); im Kommentar stand nur „out of combat
only; a secret source is skipped untouched“. Beim Plündern wird nichts Geschütztes aufgerufen (kein Taint); was im
Kampf geheim sein kann, fangen die Prüfungen ohnehin ab: die Zahl der Plätze über `E.Plain` (geheim → nichts) und jede
Quelle über `E:IsSecret` (geheim → übersprungen, nie als Schlüssel benutzt). **Entfernt:** Wer zwischen zwei Mobs
plündert, verliert keine Kills mehr; die Instanz-Sperre bleibt.

*Daneben stellen, je Zone.* `LG.Gold:Farmed()` liest `FarmSessions` einmal (nur lesen, auch bei ausgeschaltetem
Farming-Modul) und behält das Ergebnis bis zur nächsten gespeicherten oder gelöschten Sitzung. Es zählen **nur Sitzungen
des aktuellen Charakters** (`c == E.charKey`). Je Zone: Anzahl, Gold pro Stunde `Σ(g + v) × 3600 ÷ Σd` und, aus den
Sitzungen mit `k`, geplünderte Leichen pro Stunde `Σk × 3600 ÷ Σd`. Beschriftet als Zahlen der Farmleiste: `v` ist ihr
eigener Itemwert (ihre Preisquelle, vor dem Auktionshaus-Anteil), nicht die Netto-Rechnung der Seite. Die Zone eines
Mobs: `LG.Gold:Zone(mob)` = `C_Map.GetMapInfo(C_Map.GetMapPosFromWorldPos(Kontinent, Lagermitte)).name` (wie die
Welt-Seite); Farming speichert `C_Map.GetMapInfo(C_Map.GetBestMapForUnit("player")).name`. Beides ist der Kartenname des
Clients; in der offenen Welt derselbe (im Harness geprüft; Classic Era hat keine Unterkarten für Höhlen, nur die
UiMap-Typen 1, 2, 3 und 6). Sitzungen aus einem anderssprachigen Client passen nicht.

*Persönlicher Tempo-Faktor* (ersetzt den Vorschlag „ersetzt die 20 s Kampfzeit“). Je Sitzung mit `lv`, `n` und
mindestens 10 geplünderten Kills (`k`, sonst `Σn`):

```
f = (Σ_i n_i ÷ P_beute,i ÷ KillsProStunde_i(lv)) ÷ (d ÷ 3600)
```

`KillsProStunde_i(lv)` ist das Modell für Mob i bei der Stufe der Sitzung, mit der Respawn-Grenze seines größten
Lagers: wie lange die Kills nach Modell gedauert hätten, geteilt durch die gemessene Zeit. Mobs, die nicht in
`LD.goldMobs` stehen, fallen aus der Summe; stammen mehr als 20 % der Kills von ihnen (dazu zählen auch die Leichen
jenseits der 20 Kreaturen in `n`, `k − Σn`), zählt die Sitzung nicht. Faktor = Median der `f` der letzten 10 solchen
Sitzungen, erst ab 3, begrenzt auf 0,3 bis 2; vorher gilt das Modell. Ein neuer Median, der weniger als 2 %
(`PACE_STEP`) vom verwendeten Faktor abweicht, ändert ihn nicht (die Tempo-Zeile nennt dann Median und verwendeten
Faktor, der Tooltip „beibehalten“ bzw. bei einem begrenzten Median „begrenzt“). Der Faktor multipliziert das Tempo (Kills pro
Stunde, wenn immer ein Mob da ist), nicht die Respawn-Grenze: `Kills/h = min(Tempo × Faktor, Respawn)`. Er steckt in den
Optionen (`opts.tempo`, Schalter `opts.pace`) und damit im Schlüssel jeder Rangliste; eine neue Sitzung meldet „gold“
(neu rechnen) nur, wenn sich der verwendete Faktor ändert, und verwirft dann die Ranglisten mit anderem Tempo (die mit
Tempo 1 für den ausgeschalteten Schalter bleiben; vorher sammelten sie sich an, +9,9 MB nach 10 Wechseln bei allen
Stufen); sonst nur „farm“ (die Seite malt Kopf und Notizen neu, Zeilen außerhalb des Bildes beim nächsten Sichtbarwerden).
Die anderen Optionen aus Paket 3 behalten ihren eigenen Zustand.

Wo die Näherung schwach ist:

- **Vom Respawn begrenzte Sitzung** (ein kleines Lager): Die Formel fängt sie ab, weil `KillsProStunde_i` die Grenze
  enthält (24 Leichen in einer Stunde an einem Lager mit höchstens 24/h geben `f = 1`, getestet). Sie sagt dann aber
  nichts über das eigene Tempo und zieht den Median Richtung 1.
- **Anderes Lager:** Das Modell rechnet mit dem größten Lager eines Mobs; farmt man ein kleineres, gilt dort eine andere
  Grenze und ein anderer Weg.
- **Gemischte Mobs, Wege zwischen Lagern, Händlergänge, Tode, Pausen** zählen in `d` mit. Das ist gewollt: Es ist das
  echte Tempo, und die Seite multipliziert damit auch nur das Tempo.
- **`P_beute`** ist seit der Korrekturrunde genau nach den Regeln des Kerns; nur mit älteren Beutedaten gilt die
  Näherung (oben).
- Die Stufe zählt nur zum Start der Sitzung; wer in einer Sitzung aufsteigt, hat danach ein etwas zu langes Modell.

*Drop-Vergleich mit MobInfo* (`LG.Gold:DropCheck(npc)`, nur ein Hinweis, die Rechnung bleibt). MobInfo speichert je
Kreatur `k` (Leichen), `c` (Kupfer zusammen) und `i[item]` (Leichen mit dem Item, nicht die Stückzahl; höchstens 40
Items). Gelesen über `LG:SeenItems(npc)` (jetzt mit `c` als drittem Wert); ist MobInfo aus oder ohne Daten: kein
Hinweis, kein Fehler. Neue Leichen meldet MobInfos Rückruf; die Seite füllt dann nur die Zeilen dieser Kreaturen neu
(die sichtbaren sofort). **Erwartete Chance je Item** (seit der Korrekturrunde): jedes Item, das die Kreatur oder eine
ihrer Referenzen einzeln nennt, mit seiner Chance auf mindestens ein Exemplar pro Kill aus `Gold.lua` (`c<item>`, wo
sie von `ev` abweicht, sonst `ev`, höchstens 1). Die Stapelgröße als Ersatz (`Single()`) und `LG:MobLoot` sind weg.
Ältere Beutedaten haben keine Chancen; dann werden nur die Münzen verglichen. Ein Item fehlt in einer vollen Liste
(40 Items) vielleicht, weil MobInfo es verworfen hat: dann kein Vergleich. Hinweis nur, wenn alles zutrifft:
mindestens 50 Leichen; erwartete Rate `Chance / P_beute` mindestens 5 %; beobachtet zu erwartet mindestens 2 oder
höchstens 0,5; Binomial-Rand (genau, über log-Fakultäten) unter 1 %. Münzen: mindestens 50 Leichen, erwartete Münzen
> 0, Mittel `c / k` gegen `coins / P_beute`, Faktor 2. `DropCheck` zählt, was verglichen wurde (`compared`: Items plus
Münzen, wenn die Kreatur welche hat); bei 0 sagt der Tooltip ehrlich „Von dieser Kreatur lässt sich noch nichts mit den
Beutedaten vergleichen“, und den `P_beute`-Hinweis gibt es nur, wenn Items verglichen wurden (bei Kreaturen mit Münzen
ist `P_beute` 1). **Abdeckung:** vor der Korrekturrunde hatten von den 44 Spitzenmobs (Top 15 bei Spielerstufe 38–48)
5 einen Item-Vergleich, 23 nur Münzen, 16 nichts, und von den 1 234 normalen Kreaturen der offenen Welt (Stufe 20–60)
nur 27 einen Item-Vergleich ab 5 % (`LD.loot` nennt keine Handelswaren, Stapelware hatte keine verlässliche Chance).
Jetzt: alle 44 Spitzenmobs und 1 195 der 1 234 Kreaturen. In classic-db kommen die Drops ab 5 % der Spitzen-Wildtiere
aus Zeilen mit `mincount = maxcount = 1` (Dicke Spinnenseide 20,1 %, Weißes Spinnenfleisch 47 %, Bärenflanke 43 %);
Solider Stein (1–2) bei den Steinelementaren hat jetzt seine eigene Chance.

### 1.3 Preise

**Was die Preisdatenbank hat** (`EldoUI/Modules/Auction.lua`, Abschnitt „Saved data“):
`prices["<Realm> - <Fraktion>"][itemID] = { l = letzter Preis, m = niedrigster der behaltenen Tage, t = Zeit des
letzten Preises, d = { [Tag] = Tagestief } }`. Behalten werden 14 Tage (`HISTORY_DAYS`). Ein Preis ist immer der
**niedrigste Stückpreis** einer Suche oder eines Vollscans. `M:GetUsualPrice(link, itemID)` gibt schon den **Median der
Tagestiefs** der letzten 14 Tage, wenn es mindestens 3 Tage gibt (`MIN_USUAL_DAYS`). **Mengen und Angebotszahlen speichert
die Datenbank nicht** (der Vollscan liest die Menge je Auktion nur, um den Stückpreis zu rechnen).

Vorschlag (Frage 2):

| Lage | Wert | Anzeige |
|---|---|---|
| ≥ 3 Tage mit Preis | `GetUsualPrice` (Median der Tagestiefs, 14 Tage) | normal |
| 1–2 Tage | `l` (letzter Preis) | „unsicher (1 Tag)“ |
| Preis älter als 14 Tage | wie oben, aber grau | „Preis vom 12.11.“ |
| kein Preis | Händlerpreis | zählt in „ohne Auktionspreis: 3 von 8 Drops“ |
| gar kein Scan für diesen Realm und diese Fraktion | nur Händlerpreise | Hinweis oben auf der Seite: „Noch kein Auktionsscan: die Werte sind Händlerpreise. Ein Vollscan im Auktionshaus macht sie genauer.“ |

**Alter:** je Eintrag das Alter des ältesten verwendeten Preises unter den drei wertvollsten Drops (aus `t`), als
„heute / vor 3 Tagen / vor 2 Wochen“; dazu oben das Datum des letzten Vollscans (`fullScanInfo[realm].at`).

**Ausreißer und Liquidität.** Weil die Datenbank keine Mengen hat, lässt sich ein einziges überteuertes Angebot nicht
erkennen. Der Median der Tagestiefs dämpft das: ein Ausreißer an einem Tag wirkt nicht. Ein Item, das nur ein einziges
Mal zu einem hohen Preis gesehen wurde, bleibt aber ein Risiko. Drei Schutzstufen, die ohne neue Daten gehen:

1. Der Median der Tagestiefs statt des letzten Preises (oben).
2. Ein Item zählt höchstens mit 50 % des Werts pro Kill, wenn es nur 1–2 Tage Preis hat („unsicher“); die Zeile zeigt
   das.
3. Der Tooltip zeigt je Drop den Anteil am Wert; ein einzelner Drop über 60 % wird markiert („hängt an einem Item“).

Optional (Frage 9, eigenes kleines Paket): Der Vollscan schreibt je Tag auch die **Zahl der Angebote** und die **Menge**
mit (`d[Tag] = { Preis, n, q }` oder eine zweite Tabelle). Das ändert das Speicherformat des Auktions-Moduls und
braucht dort eigene Tests; die Liquidität ließe sich dann zeigen („12 Angebote, 140 Stück“).

### 1.4 Filter

| Filter | Standard | Regel |
|---|---|---|
| Stufe | Spielerstufe −4 bis +3 (bei 42: 38–45) | Mittel aus `MinLevel`/`MaxLevel` im Band; Schalter „alle Stufen“; ein Eintrag über der eigenen Stufe bleibt sichtbar, mit Stufe in Orange/Rot |
| Offene Welt / Instanz | offene Welt | offene Welt = die meisten Spawns auf Karte 0 oder 1 (wie im Prototyp); Instanz = Karte einer Instanz aus `LD.instances` |
| Elite | aus | Rang 1 zählt nur mit „Elite an“ (mit Faktor 3 in der Kampfzeit) |
| Fraktion | eigene Fraktion | unten |

**Fraktion aus den Daten.** classic-db hat keine Fraktionstabelle; `creature_template.Faction` ist eine
**FactionTemplate**-ID der Client-Tabelle. Mit der Client-Tabelle `FactionTemplate` (454 Zeilen bei Forever; jede
`Faction` aus classic-db ist darin) gilt dieselbe Regel wie im Spielclient:

- **feindlich** für die Horde: die Fraktion des Horde-Spielertemplates (ID 2, `FactionGroup` 5) steht in `Enemies`
  oder `EnemyGroup & 5`;
- **freundlich**: in `Friend` oder `FriendGroup & 5`;
- **neutral**: weder noch (gelbe Mobs, angreifbar);
- **Spielerseite**: `FactionGroup & 6` (Mitglied von Allianz oder Horde: Wachen, Städte, Dorfbewohner) — fällt immer
  heraus.

Über alle 10 384 Kreaturen: feindlich 4 400, neutral 946, freundlich 1 352, Spielerseite 3 686, unbekannt 0. Dazu
fallen weg: Kreaturen mit `NpcFlags` (Händler, Questgeber), Kleintiere (`CreatureType` 8) und nicht angreifbare oder
nicht wählbare (`UnitFlags` 0x2, 0x100, 0x2000000). Der Generator speichert die Einstufung **für beide Seiten**
(Horde und Allianz), damit das Addon für jeden Charakter passt. Ruf (etwa „feindlich“ bei Blutsegelbukanieren nach
Ruf-Quests) ändert die Einstufung im Spiel; das bleibt außen vor (Risiko 6).

## 2. Die Daten

### 2.1 Was fehlt in `EldoUI_LootData`

| Was | Heute | Für Gold nötig |
|---|---|---|
| Kreaturen | `LD.mobs` 4 863: eine Auswahl (Quest-NPCs, Farmquellen für Quest-Items, Instanzen, Raren, zähmbare Tiere …) | jede angreifbare Kreatur mit Spawn und Loot oder Münzen: **3 538**, davon 2 468 schon in `LD.mobs`, **1 070 neu**; 2 730 davon mit Spawn in der offenen Welt |
| Drops | `LD.loot` für 2 066 Kreaturen; ohne Welt-Drops, ohne Graues, weiße Items nur als Quest-Item, Handelswaren meist nicht | jeder verkäufliche Drop mit erwarteter Menge; Welt-Drops; Graues |
| Kandidaten 38–48 (Prototyp) | 175 von 251 in `LD.mobs`, nur **123** mit `LD.loot` | alle 251 |
| Münzen | fehlen | `MinLootGold`/`MaxLootGold` |
| Händlerpreise | fehlen (`LD.price` in `Vendors.lua` ist der **Kaufpreis** von Händler-Items) | `SellPrice` jedes Drops |
| Bindung | `LD.items` Feld 10, aber nur für Items in `LD.items` | für jeden Drop |
| Respawn | fehlt | `spawntimesecsmin/max` je Mob (Mittel des Lagers) |
| Spawns | `LD.spawns` für die Kreaturen von `LD.mobs` | auch für die 1 070 neuen |
| Fraktion | fehlt | Einstufung je Seite (oben) |
| deutsche Namen | `L.mobs` für `LD.mobs` und `LD.services` | auch die 1 070 neuen; Item-Namen der Drops kommen zur Laufzeit aus dem Spiel (unten) |

**Neue Datei statt Umbau.** `LD.mobs`, `LD.loot` und `Sources.lua` folgen festen Regeln, auf denen andere Seiten
stehen (die Farmquellen-Auswahl, `Sources.lua` nennt die besten 8 Quellen je Item). 1 070 Kreaturen und alle Welt-Drops
dort hinein zu nehmen, würde `Sources.lua`, `Items.lua` und die Locale verschieben und Seiten ändern, die nichts mit
Gold zu tun haben. Vorschlag: **neue Datei `EldoUI_LootData/Gold.lua`** aus einem neuen Generator `gen/gold.py`, die
die bestehenden Dateien nicht ändert, mit zwei kleinen, abgeleiteten Erweiterungen:

```lua
LD.goldFormat = 1
LD.goldMobs   = { [npc] = "coins|respawn|side|item:ev,...,q2:copper,r60012:ev" }   -- side: Horde/Allianz je ein Zeichen h/n/f/p
LD.goldRefs   = { [ref] = "item:ev,...,q2:copper,r<ref>:ev" }                      -- Referenzen; 60000–60999 nur pauschal
LD.sell       = { [item] = copper | "copperb" }                                   -- b: seelengebunden/Quest (nur Händlerpreis)
LD.goldNames  = { [npc] = "name|minLevel|maxLevel|rank" }                        -- nur die Kreaturen, die LD.mobs nicht hat
LD.goldSpawns = { [npc] = "map|x,y,z,count;..." }                                 -- dieselbe Form wie LD.spawns, nur die neuen
```

Erweiterungen: `Locale/deDE.lua` `L.mobs` nimmt nach Regel auch die Schlüssel von `LD.goldNames` (37 KB);
`Core.lua` zählt `goldMobs`. `LD.spawns` bleibt, wie es ist; `LG:SpawnPoints` liest für Gold-Mobs ohne `LD.spawns`
`LD.goldSpawns`.

**Größe** (Planung: gemessen mit `proto/size.py` bis `14c123f`, Entwurf der Datei mit allen 3 538 Kreaturen; die
umgesetzte Datei steht in 6.1, Paket 1):

| Teil | je Item | kompakt (Vorschlag) |
|---|---|---|
| `goldMobs` | 1 615 KB, 133 885 Einträge | 708 KB, 56 623 Einträge |
| `goldRefs` | 430 KB, 479 Tabellen, 32 216 Einträge (Welt-Drops 29 904) | 38 KB, 479 Tabellen, 2 606 Einträge (Welt-Drops 294) |
| `sell` | 101 KB, 5 944 Preise | 58 KB, 3 272 Preise |
| `goldSpawns` | 56 KB, 1 070 Kreaturen | 56 KB |
| `goldNames` | 41 KB, 1 070 Kreaturen | 41 KB |
| **Gold.lua** | **2 190 KB** | **880 KB** |
| `Locale/deDE.lua` dazu | 36 KB | 36 KB |

**Wirkung auf Ladezeit und Speicher** (Planung: Lua 5.1 im Container, `proto/load.lua`, je drei Läufe; der Spielclient ist
anders schnell, das Verhältnis zählt):

| | Bytes | Laden | Lua-Speicher |
|---|---|---|---|
| heute, 15 Dateien ohne Locale | 3,8 MB (mit Locale) | 39–51 ms | 6,7 MB |
| Gold.lua je Item | +2,2 MB | +13–21 ms | +2,8 MB |
| **Gold.lua kompakt** | **+0,9 MB** | **+7–11 ms** | **+1,4 MB** |

Der Ordner lädt bei Bedarf (außer Kampf, einige Sekunden nach dem Login), daher spürt man +10 ms nicht. Weitere
Einsparung, wenn nötig: nur Spawns in der offenen Welt und in Instanzen bis Stufe 60 (2 730 statt 3 538 Kreaturen,
nicht gemessen) oder die Einträge unter 1 Kupfer Händlerwert pro Kill weglassen (nicht gemessen).

### 2.2 Händlerpreise: classic-db oder Forevers `ItemSparse`

Vergleich aller Items (Spalten `item_template.SellPrice` und `ItemSparse.SellPrice`, Forever 1.60.1.71309):

| | |
|---|---|
| Items classic-db / Forever / gemeinsam | 17 718 / 19 403 / 12 590 |
| gemeinsam, `SellPrice` verschieden | 655 (fast alle „Monster - …“-Waffen, die man nicht bekommt) |
| gemeinsam, Bindung verschieden | 268 |
| **Drop-Items** (alles, was eine Kreatur-Tabelle geben kann) | 6 804 |
| davon `SellPrice` verschieden | **19** (12 bei Forever niedriger, z. B. Naxxramas-Beute auf rund ein Viertel; 6 bei Forever 0; 1 höher) |
| davon **nicht in Forevers `ItemSparse`** | **4 447**, vor allem grüne und blaue Rüstung und Waffen (2 504 grüne Rüstungsteile) |

**Korrektur (2026-12-05, Paket 1): Forever hat diese Items nicht entfernt.** Der Plan las das Fehlen in `ItemSparse`
als mögliches Entfernen (Risiko 2). Geprüft mit Forevers Client-Tabelle **`Item`** (1.60.1.71139 und 1.60.1.71309,
beide gleich): `Item` hat 32 011 Zeilen, `ItemSparse` 19 403, und jede Zeile von `ItemSparse` steht auch in `Item`.
Gezählt über alles, was eine Kreatur-Tabelle samt Referenzen geben kann (7 620 Items; die 6 804 oben zählten enger),
fehlen 4 449 in `ItemSparse`, und davon stehen **4 448 in `Item`**, mit passender Klasse (bei 26 weicht nur Unterklasse
oder Inventartyp ab, z. B. Einhand 13 statt Waffenhand 21). Stichproben: 15114 Rigid Cape, 14901 Saltstone Shoulder
Pads, 7518 Gossamer Robe, alle mit Symbol. Forever führt diese Items also; Name und Preis schickt der Server nach.
**Das eine Item, das in keiner Forever-Tabelle steht:** 15754 Pattern: Warbear Woolies (weißes Muster, Händlerpreis
375; Chance 0,02 bis 0,1 %, teils nur mit Event). Was der Client nicht kennt, kann dort nicht fallen; es zählt in
`Gold.lua` nicht (`tools/lootdata/overrides/gold.json`, `notOnForever`, mit Begründung; eine `WARNING`, sobald es
nirgends mehr fällt). Der Forever-Generator warnt, wenn ein Item aus `Gold.lua` in `Item` fehlt.

**Umgesetzt:** Der Generator nimmt `item_template.SellPrice`. Wo Forever ein Item in `ItemSparse` führt und Preis oder
Bindung anders sind, gilt Forevers Wert: `EldoUI/Data/ForeverGold.lua` aus `tools/forever/generate.py`
(`gold_overlay`, *Forever − `Gold.lua`*, wie das Item-Overlay; bei 1.60.1.71139 23 Items mit anderem Preis, anderer
Bindung oder Qualität). Pauschalen behalten die
Classic-Preise (sie sind im Generator summiert). `GetItemInfo` ruft die Rangliste nicht auf: Für Items außerhalb des
Caches fragt der Client den Server, über alle Mobs wäre das eine Anfrageflut. Paket 3 holt Namen und Preise der
angezeigten Drops aus dem Spiel (`Item:ContinueOnItemLoad`).

### 2.3 Was zur Laufzeit gerechnet wird und was im Generator

| Generator (fest) | Laufzeit (braucht Preise oder Spieler) |
|---|---|
| erwartete Mengen je Item, Referenzen, Welt-Drops pauschal | Wert jedes Items (Scan, Händler, Bindung) |
| Münzen (Mittel), Respawn (Mittel je Lager), Lager | Qualitätsfaktoren der Pauschalen aus dem Scan |
| Fraktions-Einstufung je Seite | Filter (Stufe, Welt/Instanz, Elite, Seite) |
| Spawns, Namen, Händlerpreise, Bindung | Kampfzeit nach Spielerstufe, Gold/h, Gruppen, Sortierung |
| — | Eichung aus Farming-Sitzungen, MobInfo-Hinweise |

Item-Namen der Drops stehen nicht in `Gold.lua` (die meisten Handelswaren und grauen Items fehlen in `LD.items`); die
Seite zeigt nur die drei wertvollsten Drops je Eintrag und holt deren Namen und Symbole aus dem Spiel
(`C_Item.GetItemInfo`, mit `Item:ContinueOnItemLoad` für nicht geladene Items).

### 2.4 Format und Version

- **Kein Format 3.** `Gold.lua` ändert keinen bestehenden Datensatz; die heutigen Leser bleiben gleich. `LD.format`
  bleibt 2. Die neue Datei trägt ein eigenes `LD.goldFormat = 1`; die Gold-Seite liest nur diese Fassung und zeigt
  sonst „Loot-Daten zu alt“.
- **Version** `con-3` (`overrides/version.json`, `.toc`, README des Ordners); `attuneVersion` bleibt `con-2-be949c5`
  (Gilden-Abgleich unberührt, `Attunements.lua` byte-gleich).
- `generate.py --check` vergleicht auch `Gold.lua`; der Workflow und der Wächter brauchen nichts Neues außer der
  Client-Tabelle `FactionTemplate` (unten).
- **Client-Tabelle:** `FactionTemplate` kommt wie `CreatureSpellData` über `export.py` in die Momentaufnahme
  (`client.FactionTemplate.tsv.gz`, Classic Era `CLIENT_BUILD`, sha256 in `CLIENT_SHA256`). Lizenzhinweis im README des
  Ordners wie bei `CreatureSpellData`. *Entschieden (Paket 1):* **Classic Era 1.15.9.70576**. Forever 1.60.1.71309 hat
  alle 264 Vorlagen, die classic-db nutzt; 4 davon weichen ab (Forever fügt Feinde hinzu: seine eigenen Fraktionen 2743,
  2769, 2778 und die Zentauren-Clans 92/93 untereinander), und keine der 4 ändert, wie Horde (Vorlage 2) oder Allianz
  (Vorlage 1) eine Kreatur sehen. Classic Era hält die Momentaufnahme bei einem Produkt und Build.

## 3. Die Oberfläche

**Eigene Seite „Gold farmen“** (`LG:RegisterPage("gold", …)`, Datei `UI/Pages/Gold.lua`), nicht ein Abschnitt der
Welt-Seite: Die Welt-Seite ist nach Zone gegliedert, der Gold-Guide ist eine Rangliste über Zonen hinweg. Später kann
die Welt-Seite je Mob ein kleines „≈ 9 g/h“ zeigen (nicht Teil der Pakete).

```
┌ Gold farmen ────────────────────────────────────────────────────────────────────────┐
│ Stufe [38–45 ▾]  [Offene Welt ▾]  [ ] Elite   Preise: Vollscan vor 2 Tagen (Horde)  │
│ Spitze ───────────────────────────────────────────────────────────────────────────── │
│ ◉ Todesstoßtarantel        Sümpfe des Elends  40–41   16 s/Kill   ≈ 20 g/h   [Karte]│
│   Dicke Spinnenseide · Schattenseide · Tropfender Spinnenunterkiefer    Preise: 2 T. │
│ ◉ Schurke der Wüstenläufer Tanaris            43–44   18 s/Kill   ≈ 18 g/h   [Karte]│
│   Muster: Feste Skorpidgamaschen · Magiestoff · Münzen 2 s 36           Preise: heute│
│ Gut ──────────────────────────────────────────────────────────────────────────────── │
│ …                                                                                   │
│ Deine Sitzungen in Tanaris: 15 g/h, 102 Kills/h (3)                                 │
└─────────────────────────────────────────────────────────────────────────────────────┘
```

Ein Eintrag: Porträt, Name, Zone (aus der Lager-Position über die Karten-API, wie die Welt-Seite), Stufe (farbig zur
eigenen Stufe), Gold pro Kill, **≈ Gold pro Stunde** (gerundet auf ganze Gold), die drei wertvollsten Drops (Symbol,
Name), Preisalter, ein Hinweis „ohne Auktionspreis: 3 von 8“. Gruppen „Spitze“ und „gut“ statt Platznummern (1.2).

**Klick:** Karte = Lager-Markierung wie bei den Raren (`LG:CycleCamps("npc", id, title)`, jeder Klick das nächste
Lager); Klick auf den Namen = Kreatur-Seite. Für die 1 070 Kreaturen ohne `LD.mobs`-Eintrag braucht die Kreatur-Seite
einen Weg über `LD.goldNames` (Name, Stufe, Rang) und `LD.goldMobs` (Drops mit Wert statt Chance).

**Tooltip = die Rechnung**, Beispiel:

```
Todesstoßtarantel – so ist gerechnet
  Münzen                          0 s 00
  Dicke Spinnenseide  0,27 × 15 s 4 s 02   (Auktion, Median 14 Tage, −5 %)
  Schattenseide       …
  grüne Welt-Drops    Händler 0 s 61 × 2,7  (Faktor aus 412 Items deines Scans)
  = 16 s 68 pro Kill
  Kills/h ≈ 122: Kampf 20 s (Stufe 40–41 gegen 42), Rast 25 %, Looten 5 s, Weg 17 Yards
           Lager: 20 Spawns, Respawn 6 min 15 s → höchstens 192/h
  ≈ 20 g 40 s pro Stunde. Classic-Werte; WoW: Forever kann abweichen.
```

**Leistung.** Gemessen in der Planung (`proto/bench.lua` bis `14c123f`, Lua 5.1): alle 3 538 Mobs der kompakten Datei
bewerten und sortieren **rund 48 ms**; mit Stufenfilter sind es wenige hundert Mobs. *Umgesetzt (Paket 2):* alle 2 870
rankbaren Mobs mit dem vollen Modell (Pauschalen, Entzaubern, „unsicher“, Zeitmodell) **56 bis 65 ms** beim ersten Mal
(Dekodieren eingeschlossen, bestes von drei), danach Stufe 42 in 3 bis 4 ms. Nach der Gegenprüfung (mehr rankbare
Lager, ein gemeinsamer Rechenweg für Rangliste und Tooltip) 2 792 Mobs in 85–125 ms, Stufe 42 danach 6–10 ms;
`tools/lootguide/test_gold.lua` misst und gibt es aus und schlägt erst über 500 ms fehl (die Zeit hängt an der
Maschine). Vorschlag:

- Rechnen nur, wenn die Seite offen ist, nie im Kampf; in Häppchen über mehrere Frames (wie der Vollscan schreibt).
- Zwischenspeicher je Sitzung: Wert pro Kill je Mob (hängt nur an Preisen) und die Werte der Referenzen; verworfen,
  wenn das Auktions-Modul neue Preise meldet (`Auction:RegisterPriceListener`, gesammelt, höchstens alle 5 s) oder sich
  Realm/Fraktion ändert. Kills/h hängen an der Spielerstufe: neu bei `PLAYER_LEVEL_UP`.
- Nichts davon wird gespeichert (keine neuen SavedVariables außer den Filtereinstellungen in `LG:UI()`).

**Deutsche Texte.** Jeder neue Text (Seitentitel, Filter, Tooltip-Zeilen, Hinweise, Gruppen) bekommt seine deutsche
Fassung im Sprachpaket (`tools/locale/deDE.py check` muss grün sein); die Mob-Namen kommen aus `Locale/deDE.lua`.

## 4. Angeln (Zusatz)

*Stand nach Paket 6 (2026-12-06, umgesetzt; was anders kam als geplant, steht in 6.1 unter „Paket 6, umgesetzt“).*

**Datenlage** (classic-db @ `be949c5`):

| Quelle | Inhalt |
|---|---|
| `fishing_loot_template` | 135 Gebiete (Zonen und Unterzonen, Schlüssel = AreaTable-ID), 155 Zeilen; fast alle verweisen auf wenige gemeinsame Referenztabellen je Stufe (11000–11106); Questfische mit negativer Chance, Winterkalmar/Sommerbarsch nur mit Jahreszeit-Bedingung |
| `skill_fishing_base_level` | 65 Gebiete mit nötiger Fertigkeit (−70 bis 330, z. B. Dun Morogh −70, Tanaris 205, Östliche Pestländer 330); 9 davon ohne eigene Fang-Tabelle (meist Instanzen) |
| Client-Tabelle `AreaTable` (Classic Era 1.15.9.70576) | die Zone (`ParentAreaID`) und Karte (`ContinentID`) jeder Unterzone; neu in der Momentaufnahme (`export.py`, nur diese drei Spalten, sha256 geprüft) |
| Fischschwärme | **nicht Teil des Guides** (Entscheidung des Nutzers) |
| conUI | `Fishing.lua`: Fanglog je Zone und Stelle, seit Paket 6 die letzten 20 Angel-Sitzungen je Charakter; `Gold.lua`: `LD.goldFish` (129 Gebiete der offenen Welt) und `LD.goldFishItems` (79 Items) |

**Was der Kern rechnet** (CMaNGOS classic, `mangos-classic` @ `cd5e79c`, Stand 2026-12-06):

- **Welches Gebiet:** `TerrainManager::GetZoneAndAreaIdByAreaFlag` (`src/game/Maps/GridMap.cpp`): `areaid` ist das Gebiet unter dem
  Schwimmer, `zoneid` dessen `ParentAreaID` aus `AreaTable` (die Zone selbst, wenn es keine Eltern hat). In der Classic-Tabelle hat
  keine Unterzone der Angelgebiete selbst wieder Eltern; es gibt also genau zwei Stufen.
- **Welche Fertigkeit:** `GameObject::Use` (`src/game/Entities/GameObject.cpp`, `GAMEOBJECT_TYPE_FISHINGNODE`):
  `zone_skill = GetFishingBaseSkillLevel(subzone)`, bei 0 die der Zone; hat keine einen Eintrag, schreibt der Kern einen Fehler ins
  Log und rechnet mit 0 weiter. Ein Eintrag mit 0 zählt darum wie keiner.
- **Welche Fang-Tabelle:** `Loot::CreateLoot` (`src/game/Loot/LootMgr.cpp`, `LOOT_FISHING`): `FillLoot(subzone)`, und nur wenn es
  dafür keine Tabelle gibt, `FillLoot(zone)`. **Kein weiterer Rückfall** über die Zone hinaus. Eine Instanz ohne Tabelle (z. B.
  Blackrock-Gebirge 25) gibt also keinen Fang. Umgekehrt nimmt der Kern die Tabelle einer Unterzone **auch dann**, wenn sie für
  einen Spieler ohne Quest nichts gibt (`Loot::FillLoot`, `LootMgr.cpp` 1006–1013, gibt nur ohne Template `false` zurück): An
  13 Stellen fängt man so nur Saisonfische (Jaguero-Insel 297, Die Aussichtsklippen 307, Revantusk 3317, Die Vergessene Küste
  1108, Mondfederfeste 1116, Ruinen von Solarsal 1117, Insel Sardor 1120, Insel des Schreckens 1121) oder nur Nat Pagles
  Questfische (Nebelschilfstrand 300, Die Wilde Küste 301, Sar'therisstrand 598, Südliche Wilde Küste 1578, Verdantisfluss 2521),
  nicht die Fische der Zone. Der Junk-Fang bei Misserfolg (Eintrag 0, `SkillFail.Loot.Fishing`) ist im Kern
  standardmäßig aus.
- **Erfolgschance:** in `GameObject::Use`: `chance = skill - zone_skill + 5`, `roll = irand(1, 100)`, Erfolg bei
  `skill >= zone_skill && chance >= roll`. Unter der nötigen Fertigkeit **fängt man nichts** (der Plan schrieb „entkommt öfter“; das
  war falsch), bei Gleichstand 5 %, ab 95 Punkten darüber jeder Wurf. Ein Wurf in einen Schwarm gelingt immer
  (`SkillFail.PossibleFishingPool`); Schwärme sind nicht Teil des Guides.
- **Eigene Fertigkeit:** `skill = player->GetSkillValue(SKILL_FISHING)` (`Player.h`: Wert + dauerhafter + zeitweiser Bonus;
  `Aura::HandleAuraModSkill` legt Rute, Köder und Ausrüstung als Bonus an; `Player::GetSkill`, `Player.cpp` 5596–5608, addiert
  beide Boni und begrenzt erst die Summe mit `std::max(0, value)`). Der Client zeigt denselben Bonus als `skillModifier` von
  `GetProfessionInfo`; der Guide nimmt Rang + Bonus (auch einen negativen) und begrenzt die Summe auf 0 oder mehr. Ohne gelernte
  Angel-Fertigkeit rankt nichts. *Offen:* im Spiel nicht nachgeprüft, ob Forevers Client den Bonus von Rute
  **und** Köder in diesem Wert meldet.
- **WoW: Forever:** Die Client-Tabelle `AreaTable` von Forever 1.60.1.71309 hat alle Angelgebiete mit denselben Eltern und Karten.
  Die Fertigkeitsregel ist Server-Code; aus Client-Tabellen lässt sich nicht ablesen, ob Forever sie ändert (**offen**, im Tooltip
  „Classic-Werte; WoW: Forever kann abweichen“). Was die Tabellen zeigen: Forever zahlt für die **Gewichtsfische** (17 bis 52 Pfund
  Wels, Lachs, Rotkiemer, Mondfisch …) ein Vielfaches (z. B. 32 Pfund Wels 32 s statt 3 s 75, 52 Pfund Rotkiemer 52 s), und die
  „aufgedunsenen“ Fische sind dort grün. Das kommt über `EldoUI/Data/ForeverGold.lua` (Forevers `ItemSparse`) in die Rechnung.

**Saisonfische:** Referenz 13755 (Winterkalmar, Roher Sommerbarsch) hängt an den Bedingungen 322/323, „Ereignis 35 bzw. 36
aktiv“ (`conditions` Typ 12). Die Ereignisse „Winter Season Fishing“ und „Summer Season Fishing“ (`game_event`: `schedule_type` 1,
`occurence` 525 600 Minuten = ein Jahr, `length` 256 320 bzw. 269 280) laufen jedes Jahr und decken es zusammen ab (rund ein Tag
Überlappung). **Regel nur für Angel-Tabellen:** Eine Zeile, deren Bedingung nur „Ereignis aktiv“ ist (Typ 12, ohne Flags) und
deren Ereignis jährlich von selbst wiederkehrt (`schedule_type` 1, `occurence` 525 600, `linkedTo` 0), zählt mit dem Anteil
des Jahres `length / occurence` (Winterkalmar 0,488, Sommerbarsch 0,512). Für Kreaturen bleibt es bei 0 (ihre Einträge in
`Gold.lua` sind byte-gleich, geprüft).

**Wert pro Fang** je Gebiet: Σ erwartete Stückzahl × Wert, mit denselben Kern-Regeln wie bei Kreaturen (Gruppen, Referenzen,
Questfische zählen nicht, Event-Zeilen nur nach der Saison-Regel) und denselben Preisen (1.3: Median der Tagestiefs ab 3 Tagen,
sonst „unsicher“ und höchstens die Hälfte des Fangs; netto nach Auktionshaus-Anteil; nie unter dem Händlerpreis; Graues und
Gebundenes nur Händlerpreis). Anders als bei Kreaturen steht **jeder Fang einzeln** (keine Schwelle von 0,1 %): Die seltenen
Gewichtsfische bekommen so Forevers Händlerpreis; Pauschalen gäbe es nur für eine echte Weltbeute-Tabelle (keine Angel-Tabelle hat
eine).

**Gold pro Stunde Angeln** = Wert pro Fang × Erfolgschance (Kern-Formel mit Eurer Fertigkeit) × Eure Würfe pro Stunde.

- **Würfe pro Stunde:** der Median Eurer Angel-Sitzungen mit mindestens 30 Würfen, ab 2 solchen Sitzungen; vorher die runde
  **Annahme 300/h**, so beschriftet. Angelzeit ist die Zeit von Wurf zu Wurf; eine Lücke über 2 Minuten ist eine Pause (Film) und
  zählt nicht, kürzere zählen (das ist das echte Tempo).
- **Fangquote** aus Euren Sitzungen (Fänge ÷ Würfe) steht nur zur Information daneben; gerechnet wird mit der Kern-Formel.
- **Gemessen** (Händlerpreise mit Forevers Preisen, ohne Scan, 300 Würfe/h): Bei Fertigkeit 225 bringen die besten Gebiete rund
  16 Kupfer pro Wurf (Unterstadt und die Oasen des Brachlands, Tabellen 11100–11102: die Gewichtswelse zu Forevers Preisen),
  also knapp 0,5 g/h; Zonen mit 330 sind bei 225 gesperrt (die Azshara-Küste brächte 49 Kupfer pro Fang). Mit Auktionspreisen für Fisch (Steinschuppenaal, Plattenpanzerfisch, Öliger
  Schwarzmaul) ändert sich das; das zeigt erst der eigene Scan.

## 4b. Bergbau (Zusatz)

*Stand nach Paket 7 (2026-12-21, umgesetzt; Abweichungen in 6.1 unter „Paket 7, umgesetzt“).*

**Wunsch des Nutzers (2026-12-21):** Der Bereich „Gold farmen“ bekommt lohnende **Bergbaurouten**. Gesucht sind Gebiete, in
denen gerade viele Vorkommen aktiv sind und in denen man effizient eine „Runde“ dreht; die Nachbarzone darf dazukommen,
wenn die Runde dadurch mehr Vorkommen abdeckt. Kräuterkunde kommt später (kein Charakter mit Kräuterkunde). Entschieden:

1. **Ort:** dritter Schalter der Seite, Mobs | Angeln | **Bergbau**.
2. **Anzeige:** Weltkarte, Minikarte und Pfeil (Modul Waypoints).
3. **Fertigkeit:** 230–300 ist der Bereich des Nutzers; der Guide nimmt die eigene Fertigkeit live, abgerundet auf die
   höchste Anforderung eines Vorkommens (`M.SkillStep`), damit nicht jeder Skillpunkt neu plant.
4. **Daten: die Datenbank von GatherMate2.** Der Nutzer installiert GatherMate2 (und importiert GatherMate2_Data); conUI
   liest sie zur Berechnung, schreibt nichts hinein. Vorteil: GatherMate2 wird gepflegt, die Punkte sind aktuell.
5. **GatherRoutes** (noobskies, MIT) darf eingebunden werden: Sein Planer steckt mit Änderungen in `MiningLoops.lua`.

**Quellen** (zur Laufzeit; nichts davon steckt in conUI):

| Quelle | Was conUI liest |
|---|---|
| GatherMate2 | `GetNodesForZone(zone, "Mining", true)` (jedes Vorkommen, gleich was sein Filter zeigt) über alle Zonen der Basis-Datenbank und jedes Speicher-Add-ons (`__gm2_base_storage`, `__gm2_storage_map`); Koordinate `floor(x·10000+0,5)·10⁶ + floor(y·10000+0,5)·100`; Knoten 201–220 (ohne 216, in GatherMate2 auskommentiert) und 4201 (Schweres Thoriumvorkommen), geprüft gegen `Constants.lua`; seltene Arten (`rare_spawns`) speichert es nicht neben den häufigen (`AddNodeChecked`) |
| Eigene Funde | der Speicher des Moduls Sammeln (`GatherNodes`, Art `ore`), Namen über `E.NodeSkill` (auch deutsche Namen, die der Account einmal gesehen hat) |
| `LD.goldMine` (con-8) | je Art: `minSuccessOpens:maxSuccessOpens` und was ein Abbauvorgang bringt (Regeln im README der Werkzeuge) |
| `LD.goldMineFill` (con-8) | je Zelle von 200 Yards: Stellen und wie viele Vorkommen die Pools dort gleichzeitig füllen, gesamt und je Art (`LD.goldMineKinds`) |
| `G.FOREVER_VEINS` | Forevers eigenes Schweres Thoriumvorkommen: 2–4 Abbauvorgänge, ein Schweres Thoriumerz je Vorgang (Händlerpreis aus Forevers `ItemSparse`); Edelsteine **offen** |

**Was der Kern rechnet** (`mangos-classic`, `src/game/Loot/LootMgr.cpp`, `Loot::Release`): Ein Vorkommen ist eine Truhe
(Typ 3) mit `minSuccessOpens` über 0 und `maxSuccessOpens` darüber. Nach jedem Abbauvorgang zählt der Kern eine Nutzung;
unter `min` füllt er die Beute sicher neu, ab `max` nie, dazwischen mit `100 × 0,8 ^ (4 × Nutzungen / max) + Fertigkeit /
(Bedarf + 25)` Prozent (`G.MineOpens`). Gemessen (Händlerpreise): Reiches Thorium 2,98 Vorgänge × 8,1 s = 24,2 s je
Vorkommen, Echtsilber 2,99 × 5,7 s = 17,0 s, Gold 3,00 × 5,2 s = 15,6 s, Kleines Thorium 1,65 × 7,9 s = 13,0 s
(Fertigkeit 300). Ein abgebautes Vorkommen kommt nach `spawntimesecs` wieder (classic-db: 300 s); wo, entscheidet sein Pool.

**Stellen statt Punkte.** classic-db hat 6 265 Spawns von Vorkommen in der offenen Welt an 3 182 Stellen (Spawns innerhalb
von 3 Yards); an **1 322 Stellen wechseln sich mehrere Arten ab** (Kleines und Reiches Thorium, Mithril und Echtsilber),
jede mit eigenem Spawn im selben Pool. GatherMate2 speichert je gefundener Art einen eigenen Punkt. Würde jeder Punkt
zählen, zählte so eine Stelle doppelt. Darum: **Punkte innerhalb von `SPOT` = 10 Yards sind eine Stelle** (GatherMate2
speichert, wo der Spieler beim Abbau stand: bis 5 Yards neben dem Vorkommen, von zwei Seiten also bis 10 Yards
auseinander; echte Stellen so nah sind selten, 261 der 3 182). Eine Stelle trägt ein Vorkommen zur Zeit; jede Art nach
ihrem Anteil in den Zellen ringsum (`LD.goldMineFill` je Art; eine Art, die classic-db dort nicht hat, mit dem Mittel der
anderen). **Seltene Arten:** GatherMate2 (`AddNodeChecked`, `rare_spawns`) speichert kein Silber neben Zinn oder Eisen,
kein Gold neben Eisen oder Mithril, kein Echtsilber oder Dunkeleisen neben Mithril oder Thorium, und baut man dort die
häufige Art ab, entfernt es sie. Eine Stelle bekommt sie zurück, wo classic-db sie ringsum hat (`M.RARE`; im Tooltip der
Quellen gezählt). **Dungeons und Schlachtzüge** fallen weg (eigene Karten; Pfeil und Füllung gelten der offenen Welt).

**Wie oft eine Stelle ein Vorkommen trägt** (`LD.goldMineFill`, `LG.Mining.Fill`): Jeder Spawn ist so oft da, wie sein
Pool es zulässt (die Pool-Regel der Kreaturen: `max_limit` 1 nach `chance`, mehr `max_limit` / Mitglieder, 0 nie, mal der
Anteil der Mutter); eine Stelle trägt die Summe ihrer Spawns, höchstens 1. Je Zelle von 200 Yards stehen die Stellen und
ihre Summe; das Addon nimmt die Zelle einer Stelle und die acht um sie herum (600 × 600 Yards), wo classic-db keine Stelle
hat den Mittelwert aller (0,24). Gemessen: 772 der 3 182 Stellen gleichzeitig gefüllt nach den Chancen des Kerns (eine
erste Messung mit gleichen Anteilen je Pool-Mitglied gab 908 von rund 3 150, also 0,29: daher die Annahme 0,3); **Östliche Königreiche 0,17, Kalimdor 0,33**; die großen Pools der niedrigen Zonen (Alteracgebirge,
Arathihochland, Dämmerwald) 0,14–0,20, die hohen Zonen höher (Winterquell 0,34, Tanaris 0,41, Azshara 0,48, ohne die
Chancen). Eine feste Annahme (zuerst 0,3 für alle) hob Zonen mit vielen, aber dünn gefüllten Stellen nach vorn: Im
Messlauf (unten) standen damit Alteracgebirge, Arathihochland und Vorgebirge des Hügellands vorn, mit der Füllung je
Gegend Winterquell, Tanaris, Azshara und Un'Goro.

**Der Wert einer Stelle** (`LG.Mining.BuildPoints`): `p` = Füllung × Anteil der Arten, die Ihr abbaut (über Eurer
Fertigkeit oder unter `MIN_SHARE` = 10 % Eures besten Vorkommens: nicht abgebaut, sie kosten keine Zeit); `g` = Mittel
ihres Werts je Vorkommen (`LG.Gold:MineValues`: jeder Abbauvorgang zu Euren Preisen wie bei Kreaturen, 1.3, mal den
Vorgängen des Kerns); `t` = `MOUNT` 4 s (ab- und aufsitzen) + `OPEN` 4 s × Mittel der Vorgänge.

**Die Runde** (`MiningLoops.lua`, aus GatherRoutes 0.2.0, `Tour.lua` und `Loops.lua`, Commit `e857bb9`, MIT): Stellen
innerhalb von `MERGE` 25 Yards sind eine Station (Wert: die Summe der Stellen; GatherRoutes nimmt „mindestens eine trägt
etwas“, weil seine Punkte Dubletten sein können, hier sind es schon Stellen). Je Zone Startpunkte, von denen eine Runde
wächst (nächster Nachbar, 2-opt, Or-opt), durch alle Stationen in Reichweite, auch der Nachbarzonen desselben Kontinents
(die Koordinaten sind Yards der Welt, `E.Waypoints.WorldPos`); Stationen bis `CORRIDOR` 35 Yards neben der Runde sind
„Abstecher“. Die Länge kommt aus der gewählten Rundenzeit: kurz 3–5, mittel 6–10, lang 10–16 Minuten Reiten bei Eurem
Tempo (zu Fuß 7, Reittier 60 % 11,2, 100 % 14 Yards/s; ab Stufe 40 ist 60 % der Standard), mal `PATH` 1,2 (Hügel, Bäume).
Reichen die Stationen nicht für die kürzeste Länge, nimmt die Runde alle mit und heißt „kürzere Runde“. Je Zone bis zu
3 Runden, in der Liste bis zu 30; eine Runde, die mehr als 30 % ihrer Stationen mit einer besseren teilt, fällt weg.
Gruppen wie bei den Mobs (bis 15 % und bis 35 % unter der besten).

**Gold pro Stunde** = Gold pro Runde × 3600 / max(Runde, Respawn 300 s); Runde = Reiten + Abbauen (`tt` der Stationen).
Eine Runde unter 300 s bringt die Vorkommen eines Respawns, nicht einer Runde (der Tooltip sagt es).

**Folgen und Karten:** „Start“ setzt den Waypoints-Pfeil auf die nächste Station (ohne Chatzeile und Ton beim Ankommen,
`quiet`); ab `ADVANCE` 25 Yards springt er weiter, „Überspringen“ auch. Ein eigener Wegpunkt derselben Stelle bleibt
(der Pfeil gehört nur der Route, `source = "mining"`). Weltkarte (Pin-Gruppe „Bergbauroute“, in jeder Detailstufe der
Kartennotizen) und Minikarte (abgeschnitten am Rand, rund oder eckig) zeigen Runde und Stationen; „Karte“ zeigt eine Runde
nur an. Geplant wird in Häppchen von `BUDGET` 6 ms je Frame, im Kampf nicht; auch das Zusammenfassen der Stationen, ihr
Gitter, die Abstecher, das Sortieren in Reichweite und die Endliste halten an. Das Ergebnis bleibt, bis sich Vorkommen,
Preise, die geplante Fertigkeit, Tempo oder Rundenlänge ändern; Stellen und Stationen bleiben bei anderem Tempo und
anderer Rundenlänge. GatherMate2: ein Import, ein Aufräumen, ein Profil (`GatherMate2ConfigChanged`,
`GatherMate2Cleanup`) plant 2 s später neu. Baut man ein bekanntes Vorkommen ab, schickt GatherMate2 „gelöscht“ und
„hinzugefügt“; gezählt wird je Zone, was netto dazukommt oder wegfällt, und neu geplant ab `DRIFT` 20 davon oder beim
nächsten Plan auf Wunsch (Seite geöffnet, Filter geändert). Scheitert ein Plan, sagt die Seite es (der Fehler geht
an die Fehleranzeige).

**Gemessen** (classic-db-Stellen als Ersatz für GatherMate2_Data: 6 103 Punkte, je Stelle einer je Art; Händlerpreise,
Fertigkeit 300, Reittier 60 %, Runde mittel): 3 054 Stellen, 1 332 in den Routen, 1 722 unter 10 % (Kupfer, Zinn, Eisen …),
Plan **2,3 s** Rechenzeit (Lua 5.1; im Spiel rund 380 Frames, der längste 6,6 ms), 30 Runden. Vorn: Alteracgebirge 13,8 g/h
(Echtsilber, 54 Stationen bei Füllung 0,15), Winterquell 12,0 g/h (Echtsilber, Kleines und Reiches Thorium; 0,46),
Tanaris mit Tausend Nadeln 11,6 g/h (Gold, Echtsilber, Mithril; 0,73), Tanaris mit Un'Goro 11,5 g/h (0,38), Azshara
10,8 g/h (Reiches Thorium, Echtsilber, Mithril; 0,44). Bei Fertigkeit 260: 2 017 Stellen, 3,7 s; lange Runden bei 260:
8,5 s, längster Frame 8 ms. Kurze Runden: 0,7 s, vorn 14,7 g/h. Eine andere Rundenlänge danach: 0,6 s (Stellen und
Stationen bleiben). Mit Auktionspreisen für Thorium, Echtsilber und Edelsteine verschiebt sich das; das zeigt erst der
eigene Scan. (Im Ersatz hat jede Stelle ihre seltenen Arten schon als Punkt; die Anteile je Zelle geben sie zusätzlich
den häufigen Stellen ringsum, das hebt die Werte dort leicht.)

**Offen:**

- **Die Füllung ist die von classic-db.** Forever ist Blizzards Server; ob seine Pools so füllen, lässt sich aus
  Client-Tabellen nicht ablesen (Tooltip: „Classic-Werte; WoW: Forever kann abweichen“). Ebenso der Respawn von 300 s.
- **Vorkommen auf Forever lassen sich mehrmals abbauen, bis sie erschöpft sind** (wie im Kern); die Zahl der Vorgänge
  ist die des Kerns mit Eurer Fertigkeit.
- **Schweres Thoriumvorkommen:** Edelsteine unbekannt, gerechnet nur das Erz.
- **GatherMate2s deutsche Menüs** („Import, Bergbau, Zusammenführen“) sind nicht im Spiel geprüft.
- **Seltene Arten je Gegend, nicht je Stelle:** Die Anteile einer Zelle gelten für alle Stellen dort; ob gerade diese
  Stelle Echtsilber tragen kann, sagt GatherMate2 nicht, weil es dort keins speichert.
- Kein Pfad über Hindernisse (Berge, Wasser): `PATH` 1,2 ist eine Pauschale.

## 5. Prototyp

**So nachrechnen** (seit Paket 1 und 2 mit den Werkzeugen des Repos; Momentaufnahme außerhalb des Repos):

```sh
# Momentaufnahme wie in tools/lootdata/README.md (classic-db @ be949c5); im Zielordner darf nichts mit ":" liegen
GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/cmangos/classic-db <scratch>/classic-db
git -C <scratch>/classic-db fetch --depth 1 origin be949c535ef82983399367c4db31bbe9b49bbfdc
git -C <scratch>/classic-db checkout be949c535ef82983399367c4db31bbe9b49bbfdc
tools/lootdata/build_db.sh <scratch>/classic-db <scratch>/snap        # holt auch FactionTemplate (wago.tools)
# Gold.lua erzeugen bzw. vergleichen; Forevers Preise und Entzauberungs-Bänder
python3 tools/lootdata/generate.py --db <scratch>/snap --check
python3 tools/forever/generate.py --only gold_overlay --check
# Rangliste: die Top 15 beider Varianten unten, ±1 %, dazu Rechenzeit und Speicher
lua5.1 tools/lootguide/test_gold.lua
```

`test_gold.lua` rechnet Variante A ohne Scan und Variante B mit der erfundenen Preisliste unten (als Scan-Eingabe;
dazu die festen Faktoren ×3/×4 statt des Scan-Faktors, Anteil 0). Die Prototyp-Skripte selbst (Rangliste in Python
rund 4 s, Empfindlichkeit, Größe, Angeln, Lade- und Rechenzeit) liegen im Verlauf unter `14c123f`
(`tools/goldguide/proto/`); sie waren Messwerkzeuge für den Plan und sind durch `gen/gold.py` und die Tests ersetzt.

**Einstellungen:** Spieler 42, Mobstufe (Mittel) 38–48, offene Welt, ohne Elite, ohne Raren und Bosse, Lager ab 4
erwarteten Exemplaren, Horde (feindlich oder neutral, ohne Spielerseite). 236 Kandidaten (der erste Prototyp: 251).

**Stand nach der Gegenprüfung (2026-12-05).** Die Tabellen unten rechnet `LG.Gold` auf `Gold.lua` (`test_gold.lua`
prüft sie auf ±1 %). Gegenüber dem ersten Prototyp: (1) geteilte Spawnpunkte zählen anteilig (ein Punkt, an dem
`creature_spawn_entry` drei Trolle zur Wahl stellt, zählt je Troll 1/3; dazu Spawngruppen und Pools), (2) Mobs, die nur
in einem Event leben, fallen weg (der tägliche Event „Nächte“ zählt mit seinem halben Tag), (3) ungebundene Items ohne
Händlerpreis bleiben in den Daten (sie zählen nur mit Scan-Preis), (4) die Spalte „wertvollste Teile“ fasst gleiche
Items aus mehreren Tabellen und Pauschalen gleicher Art zusammen. Folge in A: Die fünf Skullsplitter-Trolle fallen aus
den Top 15 (Kopfjäger 781: Lager 10 → 4, Grenze 120 → 48 Kills/h, 9 g 27 → rund 4 g pro Stunde); dafür kommen Fels-
elementare im Ödland, der Schattenmagier der Wüstenläufer, die Lavaspinne und die Syndikats-Mörder. In B fallen drei
Trolle heraus, der Berserker der Skullsplitter rutscht von 4 auf 13 (7,67 statt 17 Exemplare); der Sklavenhändler der
Dunkeleisenzwerge hat 16,5 statt 32 Exemplare, steht aber weiter oben (6 statt 8), weil andere herausfallen; neu sind
Zuchtmeister der Dunkeleisenzwerge, Skalpierer der Vilebranch und Brutwachen der Witherbark. Über alle Lager der offenen Welt mit Rang 0 und mindestens 4
Exemplaren: 386 von 1 457 Lagern sind kleiner geworden, 89 fallen unter 4 oder weg, 49 Mobs fallen ganz heraus.
Der Vergleich mit dem ersten Prototyp (±0,31 %, vor der Gegenprüfung) bestätigte nur, dass die Regeln richtig
übertragen waren, nicht das Modell selbst. Die Zone kommt im Prototyp aus den Rechtecken
von `UiMapAssignment` und ist dort, wo sich Zonen-Rechtecke überlappen, ungenau (Sterndeuter der Vilebranch stand als
„Arathihochland“ statt Hinterland da); das Addon nimmt die Karten-API wie die Welt-Seite.

**Variante A: nur Münzen und Händlerpreise** (der Grundwert ohne Scan; nach der Gegenprüfung, „Lager“ = erwartete
Exemplare im Lager):

| # | Mob (ID) | Zone | Stufe | Gold/Kill (Münzen) | Kills/h (Lager, Respawn) | Gold/h | wertvollste Teile je Kill |
|---|---|---|---|---|---|---|---|
| 1 | Todesstoßtarantel (769) | Sümpfe des Elends | 40–41 | 10 s 27 (0 s 00) | 122 (20, 375 s) | **12 g 56** | Tropfender Spinnenunterkiefer 2 s 86, graue Welt-Drops 2 s 31 |
| 2 | Eisenkieferbasilisk (1551) | Schlingendorntal | 43–44 | 11 s 60 (0 s 00) | 96 (8, 300 s) | **11 g 13** | Großer Basiliskenschwanz 2 s 59, Matschiges Basiliskenauge 2 s 51 |
| 3 | Grauer Eisenfellbär (5272) | Feralas | 44–45 | 12 s 45 (0 s 00) | 86 (15, 300 s) | **10 g 66** | Bärenkiefer 3 s 36, graue Welt-Drops 2 s 31 |
| 4 | Eisenfellbär (5268) | Feralas | 41–42 | 11 s 03 (0 s 00) | 95 (34, 300 s) | **10 g 49** | Bärenkiefer 3 s 81, graue Welt-Drops 2 s 31 |
| 5 | Wutklauenbär (8956) | Teufelswald | 47–48 | 12 s 63 (0 s 00) | 76 (28, 300 s) | **9 g 61** | Bärenkiefer 2 s 85, graue Welt-Drops 2 s 31 |
| 6 | Schurke der Wüstenläufer (5615) | Tanaris | 43–44 | 9 s 72 (2 s 36) | 98 (12, 300 s) | **9 g 57** | graue Welt-Drops 2 s 31, Magiestoff 0 s 90 |
| 7 | Akkordminenarbeiter der Venture Co. (674) | Schlingendorntal | 40–41 | 7 s 86 (2 s 08) | 119 (17, 300 s) | **9 g 38** | graue Welt-Drops 2 s 31, Seidenstoff 0 s 87 |
| 8 | Rumpelnder Verbannter (2592) | Arathihochland | 38–39 | 7 s 05 (0 s 00) | 132 (16, 400 s) | **9 g 29** | Lebloser Stein 2 s 10, Gezacktes Steinstück 1 s 50 |
| 9 | Fransenfederhimmelsstürmer (5305) | Feralas | 45–46 | 10 s 47 (0 s 00) | 86 (17, 300 s) | **9 g 00** | Rasiermesserscharfer Schnabel 2 s 94, Hohler Flügelknochen 2 s 08 |
| 10 | Dieb der Wüstenläufer (5616) | Tanaris | 40–41 | 8 s 32 (2 s 02) | 108 (9, 300 s) | **8 g 98** | graue Welt-Drops 2 s 31, Magiestoff 0 s 93 |
| 11 | Felselementar (92) | Ödland | 39–40 | 7 s 23 (0 s 00) | 121 (14, 300 s) | **8 g 71** | Lebloser Stein 2 s 05, Gezacktes Steinstück 1 s 64 |
| 12 | Schattenmagier der Wüstenläufer (5617) | Tanaris | 42–43 | 8 s 59 (2 s 37) | 101 (9, 300 s) | **8 g 66** | graue Welt-Drops 2 s 31, Magiestoff 0 s 89 |
| 13 | Wütender Felselementar (2791) | Ödland | 42–43 | 8 s 11 (0 s 00) | 107 (12, 300 s) | **8 g 65** | Lebloser Stein 2 s 05, Glattes Steinbruchstück 2 s 04 |
| 14 | Sengende Lavaspinne (5857) | Sengende Schlucht | 45–47 | 10 s 71 (0 s 00) | 79 (11, 500 s) | **8 g 48** | Tropfender Spinnenunterkiefer 2 s 81, Dicke Spinnenseide 1 s 74 |
| 15 | Auftragsmörder des Syndikats (2246) | Alteracgebirge | 38–39 | 6 s 39 (1 s 92) | 132 (11, 300 s) | **8 g 44** | graue Welt-Drops 0 s 99, Seidenstoff 0 s 89 |

**Variante B: mit einer erfundenen Preisliste.** ⚠️ **Die Preise sind erfunden** (`FAKE` im Prototyp, heute in
`tools/lootguide/test_gold.lua`,
keine Marktdaten, keine externe Seite): Stoffe (Seide 3 s, Magiestoff 6 s, Runenstoff 12 s, Schattenseide 25 s, Dicke
Spinnenseide 20 s), Erze (Eisen 6 s, Mithril 15 s, Echtsilber 50 s), Tränke (Großer Heiltrank 15 s, Überragender 30 s,
Großer/Überragender Manatrank 15/40 s), Verzauberungsmaterial (Visionenstaub 30 s, Traumstaub 50 s, große mystische
und geringe Nether-Essenz 60 s, große glänzende Splitter 80 s, kleine strahlende 1 g), Elementare (Elementarerde 20 s,
-feuer 30 s, -luft 25 s, -wasser 20 s, Kerne/Herzen/Odem/Kugeln und Untoten-Ichor 15 s, Essenzen 1 g 50 s), Edelsteine
(Aquamarin 40 s, Sternrubin 1 g, Citrin 30 s), Mojo 3/6 s; grüne Welt-Drops pauschal **Händlerpreis × 3**, blaue × 4;
seelengebundene und graue Items Händlerpreis.

| # | Mob (ID) | Zone | Stufe | Gold/Kill (Münzen) | Kills/h (Lager, Respawn) | Gold/h | wertvollste Teile je Kill |
|---|---|---|---|---|---|---|---|
| 1 | Todesstoßtarantel (769) | Sümpfe des Elends | 40–41 | 16 s 69 (0 s 00) | 122 (20, 375 s) | **20 g 41** | Dicke Spinnenseide 4 s 02, Tropfender Spinnenunterkiefer 2 s 86 |
| 2 | Schurke der Wüstenläufer (5615) | Tanaris | 43–44 | 18 s 08 (2 s 36) | 98 (12, 300 s) | **17 g 80** | Muster: Feste Skorpidgamaschen 2 s 58, Muster: Feste Skorpidstiefel 2 s 32 |
| 3 | Lord der Staubspeier (2719) | Sengende Schlucht | 44–45 | 20 s 41 (0 s 98) | 77 (7, 329 s) | **15 g 62** | Schwerfällige Ogeraxt 8 s 64, Magiestoff 2 s 32 |
| 4 | Dieb der Wüstenläufer (5616) | Tanaris | 40–41 | 14 s 37 (2 s 02) | 108 (9, 300 s) | **15 g 51** | graue Welt-Drops 2 s 31, Magiestoff 2 s 23 |
| 5 | Sengende Lavaspinne (5857) | Sengende Schlucht | 45–47 | 19 s 31 (0 s 00) | 79 (11, 500 s) | **15 g 29** | Dicke Spinnenseide 4 s 63, grüne Welt-Drops 3 s 34 |
| 6 | Sklavenhändler der Dunkeleisenzwerge (5844) | Sengende Schlucht | 45–46 | 16 s 39 (2 s 75) | 93 (16,5, 488 s) | **15 g 18** | Magiestoff 4 s 12, grüne Welt-Drops 2 s 60 |
| 7 | Brennender Verbannter (2760) | Vorgebirge des Hügellands | 38–39 | 11 s 99 (0 s 00) | 126 (14, 400 s) | **15 g 10** | Elementarfeuer 4 s 77, Brennendes Pech 2 s 80 |
| 8 | Akkordminenarbeiter der Venture Co. (674) | Schlingendorntal | 40–41 | 12 s 51 (2 s 08) | 119 (17, 300 s) | **14 g 94** | graue Welt-Drops 2 s 31, grüne Welt-Drops 1 s 84 |
| 9 | Auftragsmörder des Syndikats (2246) | Alteracgebirge | 38–39 | 11 s 30 (1 s 92) | 132 (11, 300 s) | **14 g 92** | Seidenstoff 1 s 77, Kapuzenmantel 1 s 55 |
| 10 | Schattenmagier der Wüstenläufer (5617) | Tanaris | 42–43 | 14 s 71 (2 s 37) | 101 (9, 300 s) | **14 g 83** | graue Welt-Drops 2 s 31, grüne Welt-Drops 2 s 30 |
| 11 | Rumpelnder Verbannter (2592) | Arathihochland | 38–39 | 11 s 14 (0 s 00) | 132 (16, 400 s) | **14 g 69** | Elementarerde 2 s 22, Lebloser Stein 2 s 10 |
| 12 | Zuchtmeister der Dunkeleisenzwerge (5846) | Sengende Schlucht | 47–48 | 17 s 29 (3 s 07) | 84 (13, 485 s) | **14 g 52** | Magiestoff 4 s 16, grüne Welt-Drops 3 s 30 |
| 13 | Berserker der Skullsplitter (783) | Schlingendorntal | 43–44 | 15 s 65 (2 s 34) | 92 (7,67, 300 s) | **14 g 40** | graue Welt-Drops 2 s 31, Helm der Skullsplitter 2 s 22 |
| 14 | Skalpierer der Vilebranch (4466) | Hinterland | 46–47 | 16 s 77 (2 s 92) | 86 (11, 350 s) | **14 g 37** | Magiestoff 4 s 10, grüne Welt-Drops 3 s 34 |
| 15 | Brutwache der Witherbark (2686) | Arathihochland | 44–45 | 15 s 98 (0 s 00) | 89 (9, 350 s) | **14 g 17** | Dicke Spinnenseide 4 s 19, Schattenseide 3 s 04 |

**Was B gegenüber A verschiebt:** Tiere mit nur grauen Drops (Bären, Basilisken, Fransenfeder) fallen aus den Top 15;
Mobs mit Handelswaren (Spinnenseide, Elementarfeuer und -erde, Magiestoff), Mustern und grünen Welt-Drops rücken nach
vorn: Sengende Schlucht (Staubspeier-Oger, Lavaspinnen, Dunkeleisenzwerge), der Brennende Verbannte, Vilebranch- und
Witherbark-Trolle. Gleich bleibt: Todesstoßtaranteln vorn, Wüstenläufer in der Spitze.

**Plausibel?** Mit Vorsicht, als Gegencheck aus dem allgemeinen Spielwissen über Classic, nicht aus Daten: Die
Skullsplitter- und Venture-Co.-Lager im Schlingendorntal und die Wüstenläufer in Tanaris gelten als Magiestoff-Farmen
dieser Stufen (die Skullsplitter-Lager mischen drei Trollarten; der Guide rechnet je Mob und unterschätzt so gemischte
Lager, Entscheidung 4); die Verbannten (Elementarerde im Arathihochland, Elementarfeuer im Vorgebirge) und Spinnen für
Spinnenseide/Schattenseide (Sümpfe des Elends) als Handelswaren-Farmen. Das passt. Was fehlt: Kürschnern (Bären,
Basilisken, Raptoren wären mit Leder deutlich mehr wert) und Gruppen-/Elite-Stellen; beides ist gewollt ausgelassen.
Ob die Stellen auf Forever genauso stehen und dieselben Respawns haben, ist **offen** (Risiken 1, 3).

Weitere Zahlen aus dem ersten Prototyp: Mit „Elite an“ kam nur ein Elite-Mob in die Top 15 (Kriegshetzer des
Anubisath, Silithus); er lebt nur im AQ-Krieg (einem Event) und fällt seit der Gegenprüfung heraus. 14 der 15 Mobs beider Varianten stehen schon in `LD.mobs`; die Drops, auf die es ankommt (Graues, Stoff,
Welt-Drops), fehlen dort aber.

## 6. Pakete, offene Fragen, Risiken

### 6.1 Pakete

Reihenfolge so, dass jedes Paket für sich prüfbar ist und das nächste darauf steht. **Erledigt: Pakete 1 und 2**
(2026-12-05, Branch `claude/goldguide-data`), **Paket 3** (2026-12-05, Branch `claude/goldguide-page`), **Paket 5**
(2026-12-06, Branch `claude/goldguide-calibrate`), **Paket 6** (2026-12-06, Branch `claude/goldguide-fishing`), **Paket 7**
(2026-12-21, Branch `claude/practical-franklin-grt3nx`); was anders kam als geplant, steht unter der Tabelle.

| # | Inhalt | Dateien | Tests | Annahme (fertig, wenn …) | Größe |
|---|---|---|---|---|---|
| 1 ✅ | **Daten im Generator:** Client-Tabelle `FactionTemplate` in die Momentaufnahme; `gen/gold.py` schreibt `Gold.lua` (Abschnitt 2.1, kompakt oder je Item nach Frage 1); `L.mobs` um `LD.goldNames`; Zählung in `Core.lua`; Version `con-3`; Händlerpreise mit Forever-Abgleich (2.2) | `tools/lootdata/export.py`, `build_db.sh` (nur Liste der Client-Tabellen), `gen/gold.py`, `gen/locale.py`, `gen/core.py`, `generate.py` (`GENERATORS`), `overrides/version.json`, `EldoUI_LootData/Gold.lua`, `.toc`, `Locale/deDE.lua`, `Core.lua`, beide READMEs; ggf. `tools/forever/gen/` | `test_generate.py` mit Fixture (Gruppen, Chance 0, Referenzen mit `maxcount`, Welt-Drop-Pauschale, Questdrop, Event-Bedingung, Fraktionen, Münzen, Respawn); `--check` byte-gleich bei zweitem Lauf; Größe im Bericht | `--check` grün, alle bestehenden Dateien bis auf `Core.lua`/`deDE.lua`/`.toc` unverändert, Gold.lua ≤ 1 MB (kompakt), Stichproben gegen den Prototyp gleich | groß |
| 2 ✅ | **Rechnung und Tests:** Modul `LootGuide/Gold.lua` (Wert pro Kill, Preiswahl 1.3, Qualitätsfaktoren, Kills/h 1.2, Gruppen, Filter 1.4, Zwischenspeicher); kein UI | `EldoUI/Modules/LootGuide/Gold.lua`, `.toc`/Ladeliste | `tools/lootguide/test_gold.lua` (Lua 5.1, Stub-Daten und Stub-Preis-DB): Händler/Auktion/grau/gebunden, Netto-Anteil, „unsicher“, kein Scan, Pauschale mit Faktor, Kills/h-Grenzen, Filter Horde/Allianz, Leistung (≤ 100 ms für alle Mobs im Test-Lua) | Tests grün, `luacheck` sauber, Ergebnisse auf echten Daten mit fester Preisliste gleich dem Prototyp (±1 %) | mittel |
| 3 ✅ | **Seite im Loot Guide:** „Gold farmen“ mit Filtern, Einträgen, Tooltip, Karte, Kreatur-Seite für Gold-Mobs; deutsche Texte | `UI/Pages/Gold.lua`, `Places.lua` (Spawns aus `LD.goldSpawns`), Kreatur-Seite, `EldoUI_Locale_deDE` | Lua-Tests der Lese-Wege (Spawn-Fallback, Namen), `tools/locale/deDE.py check`; umgesetzt: `test_gold_page.lua` zeichnet die Seite im Offline-Spiel (`tools/harness/wow.lua`, ohne echtes Zeichnen: Texte, Zustände, Zeiten) und prüft Texte, Tooltip, Karte, Kreaturenseite, Kampf, Frames und Speicher; kein Screenshot (der Harness zeichnet nicht) | Seite zeigt die Rangliste ohne Scan (Hinweis) und mit Scan; Karte und Kreatur-Seite gehen für alte und neue Mobs; kein Rechnen im Kampf | mittel–groß |
| 4 | *(Entscheidung 9: nach Paket 3 entscheiden)* **Angebotszahl im Vollscan:** `n`/`q` je Tag im Auktions-Modul, Anzeige der Liquidität | `EldoUI/Modules/Auction.lua` | Tests des Speicherformats (alte Daten bleiben lesbar), Größe der SavedVariables | alte Preisdaten unverändert lesbar | klein–mittel |
| 5 ✅ | **Eichen und daneben stellen:** Farming-Sitzungen je Zone neben der Schätzung; persönlicher Tempo-Faktor; `lv` in neuen Sitzungen; MobInfo-Hinweis bei abweichenden Drops | `Farming.lua` (ein Feld), `LootGuide/Gold.lua`, `UI/Pages/Gold.lua` | Tests: Faktor erst ab 3 Sitzungen, alte Sitzungen ohne `lv` zählen nicht für den Faktor | Schätzung und Messung stehen nebeneinander; Faktor nachvollziehbar im Tooltip | klein–mittel |
| 6 ✅ | *(Entscheidung 7: ja, als letztes Paket, ohne Schwärme)* **Angeln:** `LD.goldFish` (Fang-Tabellen, Fertigkeit je Gebiet), Ansicht „Angeln“ mit Wert pro Fang × Erfolgschance × eigenen Würfen/h aus den gespeicherten Angel-Sitzungen | `gen/gold.py`, `export.py` (`AreaTable`), `Gold.lua`, `UI/Pages/Gold.lua`, `Fishing.lua` (Sitzungen speichern, Bonus), Forever-Overlay | Generator-Fixture; Lua-Tests der Rechnung, der Seite und der Sitzungen | Gebiete sortiert nach Wert pro Stunde mit eigener Wurfzahl; Abschnitte „Unter Eurer Fertigkeit“ und „Nichts Verkaufbares“ | klein–mittel |
| 7 ✅ | *(Wunsch vom 2026-12-21, Abschnitt 4b)* **Bergbau:** Ansicht „Bergbau“ mit Runden durch die Vorkommen aus GatherMate2 und den eigenen Funden, Weltkarte, Minikarte, Pfeil | `gen/gold.py` (`goldMine`, `goldMineItems`, `goldMineFill`), `Gold.lua` (Vorkommen, Fertigkeit), `Mining.lua`, `MiningLoops.lua` (GatherRoutes, MIT), `MiningMap.lua`, `UI/Pages/GoldMining.lua`, `UI/Pages/Gold.lua`, `Waypoints` (`quiet`), `MapPins.lua` | Generator-Fixture; `test_mining.lua` (Rechnung, Stellen, Füllung, Planer, Folgen, Zeichnen, Zeit), `test_gold_page.lua` (Ansicht) | Runden nach Gold/h mit eigener Fertigkeit und Preisen; Pfeil und Karten folgen; nichts im Kampf | mittel–groß |


**Paket 1, umgesetzt** (Commit „Gold farm guide data“):

- `export.py` holt `FactionTemplate` (Classic Era 1.15.9.70576, sha256); Entscheidung Era statt Forever in 2.4.
  `build_db.sh` brauchte keine Änderung (es nimmt die Liste aus `export.py`).
- `gen/gold.py` schreibt `Gold.lua` (`LD.goldFormat = 1`, Format im README der Werkzeuge, Abschnitt „Gold.lua“). Anders
  als im Entwurf aus 2.1: (a) **2 892 Kreaturen** (nach der Gegenprüfung 2 843) statt 3 538: Der Entwurf nahm Spielerseite (Wachen der anderen
  Fraktion) und Raren/Bosse mit, die nach 1.2 und 1.4 nie ranken; jetzt Rang 0/1, Spielerseite raus, nicht freundlich zu
  beiden Seiten. (b) Statt `sell` heißt die Item-Tabelle **`goldItems`** und trägt `sell:quality:itemLevel:kind:bound`
  für **jedes** Item, das einzeln oder in einer Pauschale steckt (5 054, nach der Gegenprüfung 5 155): So rechnet das Addon den Faktor einer
  Pauschale aus genau ihren Items im Scan und den Entzauberungswert ohne `GetItemInfo`. (c) Pauschalen sind nach
  Qualität **und** Art (Rüstung/Waffe/sonst), Bindung (BoE/BoP) und **Entzauberungsband** getrennt
  (`q<qualität><art><band>:<menge>:<kupfer>`, Bänder 15, 20, …, 35, 39, 40, …, 65, 80 — 39/40 trennt Forevers epische
  Bänder ab Stufe 40), damit gebundene Welt-Drops nie mit Auktionsfaktor zählen und Entzaubern je Band geht. (d) Die
  Lager-Werte (Karte, Mitte, Spawns, Respawn, Weg) stehen schon fertig im Datensatz; `goldNames` trägt nur den Namen
  (Stufe und Rang stehen in `goldMobs` für alle).
- **Größe** (nach der Gegenprüfung): `Gold.lua` **966 KB** (`goldMobs` 734, `goldItems` 124, `goldSpawns` 46,
  `goldRefs` 37, `goldNames` 24), `Locale/deDE.lua` +28 KB (896 Namen). Laden (Lua 5.1 im Container, bestes von drei,
  maschinenabhängig): `Gold.lua` allein 7–8 ms und 1,7 MB Lua-Speicher; der ganze Ordner 48 → 61–74 ms, 9,1 →
  10,9 MB (der Plan schätzte +7–11 ms; der Rest ist die Speicherbereinigung bei mehr Tabellen).
- `--check` 0 von 17 Dateien; zweiter Lauf und zwei Neubauten der Momentaufnahme byte-gleich. Alle anderen Dateien
  bleiben byte-gleich außer `Core.lua` (Version, Zählung `goldMobs`), `Locale/deDE.lua` (neue Namen) und `.toc`.
- **Händlerpreise:** `EldoUI/Data/ForeverGold.lua` aus dem Forever-Generator (`gold_overlay`; 2.2), dazu Forevers
  Entzauberungs-Bänder. Der Loot-Daten-Workflow prüft `gold_overlay` mit `item_overlay`; der Forever-Wächter beobachtet
  `ItemDisenchantLoot`.

**Paket 2, umgesetzt** (Commit „Gold farm guide sums“): `EldoUI/Modules/LootGuide/Gold.lua` (`LG.Gold`):

- API für Paket 3: `Rank(opts, fn)` (Häppchen von 250 Mobs je Frame, nie im Kampf), `RankNow(opts)`,
  `Explain(npc, opts)` (Münzen, jedes Item mit Preisquelle, Tagen und Zeit, Pauschalen mit Faktor und Zahl der Items im
  Scan, Kampfzeit, Rast, Weg, Lager, Respawn, Grenze, Alter des ältesten Preises der drei wertvollsten Drops),
  `ScanState()` (kein Scan / Preise, letzter Vollscan), `SourceText(source)` (deutsche Texte der Preisquellen, Gruppen
  und des Hinweises ohne Scan).
- Anders als geplant: Der **Faktor gilt je Qualität**, nicht je Qualität und 10er-Itemstufe (Entscheidung 1 nennt nur
  die Qualität; mit Stufenbändern bliebe die Mindestzahl meist unerreicht). **„Unsicher“** (Schutzstufe 2) ist so
  umgesetzt: Ein Item mit 1–2 Tagen Preis zählt höchstens so viel wie der ganze Rest des Kills (= höchstens 50 %), nie
  unter dem Händlerpreis. Die **Entzauberungsfertigkeit** kommt aus Forevers `ItemDisenchantLoot.SkillRequired`; dort
  ist sie bei 1.60.1.71139 (und Classic Era 1.15.9) **in allen Zeilen 0**, und der CMaNGOS-classic-Kern prüft beim
  Entzaubern ebenfalls keine Fertigkeit (`Spell::CheckCast`: nur `DisenchantID`). Heute reicht also jede
  Verzauberkunst-Fertigkeit; setzt Forever Werte, folgt der Guide (die Prüfung ist da und getestet).
  `GetItemInfo` ruft die Rangliste nicht auf (2.2). Ein Entzauberungs-Twink zählt auf Realm und Fraktion (Post).
- Zwischenspeicher: neue Preise (Preis-Lauscher des Auktions-Moduls, 5 s gesammelt), anderer Markt (Realm/Fraktion),
  Stufenaufstieg, Berufsänderung, neue Loot-Daten.
- Prototyp: Vor der Gegenprüfung gaben Variante A und B dieselben Top 15 wie der erste Prototyp, Gold/h höchstens
  0,20 % (A) bzw. 0,31 % (B) auseinander (Rundung der gespeicherten Mengen auf 4 Stellen, Respawn und Weg auf ganze
  Sekunden und Yards; bei B zählen die Pauschalen je Tabelle; Forevers eigene Werte bleiben für den Vergleich weg). Das
  bestätigte nur die Übertragung der Regeln, nicht das Modell. Die Tabellen in Abschnitt 5 sind seitdem die der
  Gegenprüfung; `test_gold.lua` vergleicht mit ihnen.

**Gegenprüfung (2026-12-05), behoben** (Commits „Gold.lua after the review“ und „Gold farm guide sums: the review's
fixes“). Eine unabhängige Gegenprüfung
bestätigte die erwarteten Mengen aller Mobs (0,03 %), Münzen, Fraktionen, Bänder und Overlay, und fand:

- **Geteilte Spawnpunkte zählten voll.** Jetzt zählt die Lagergröße die **erwarteten Exemplare** (Klasse `Presence` in
  `gen/gold.py`), nach dem CMaNGOS-classic-Kern (`mangos-classic/src/game`): ein Punkt mit eigener `creature.id` ist
  diese Kreatur (`creature_spawn_entry` gilt nur bei id 0, `ObjectMgr.cpp LoadCreatures`); bei id 0 wählt der Kern
  gleichverteilt (`ObjectMgr.h GetRandomEntry`: `irand(0, size - 1)`), also 1/n; in einer Spawngruppe ohne eigene
  Einträge nach `spawn_group_entry.Chance`, sonst gleich (`SpawnGroup.cpp GetEligibleEntry`; `MinCount`/`MaxCount` der
  Einträge bleiben vereinfacht weg). Lebendig: Spawngruppe min(1, `MaxCount` / Punkte) × `spawn_group_spawn.Chance`
  (`MaxCount` 0 wie der Kern: Punktzahl bzw. Summe der Eintrags-`MaxCount`), eine Gruppe mit `WorldState` (Quest-Wellen,
  Eskorten, AQ-Krieg) 0; Pools nach `max_limit` (1: Zufall nach `chance`, sonst `max_limit` / Mitglieder; 0 spawnt nie,
  `PoolManager.cpp SpawnObject`), ein Kind-Pool mal dem Anteil in der Mutter. Die Lagergröße ist eine Dezimalzahl
  (zwei Stellen); die Grenze „ab 4“ gilt für sie: Im Mittel sollen 4 Mobs dieser Art im Lager leben, sonst ist es kein
  Farmplatz. Respawn ist das nach Exemplaren gewichtete Mittel, die Lagermitte bleibt die der Punkte. `LD.spawns` und
  `goldSpawns` (Kartenpunkte) behalten ihre Regel. Gemessen: 386 von 1 457 rankenden Lagern (offene Welt, Rang 0, ab
  4) sind kleiner, 89 fallen unter 4 oder ganz weg; in den Top 15 beider Varianten wechseln je 5 Einträge
  (Abschnitt 5).
- **Event-Mobs rankten.** Jetzt zählt ein Spawn mit positivem Event (`game_event_creature`) nur, wenn das Event selbst
  mindestens täglich wiederkehrt (`schedule_type` 1, `occurence` ≤ 1 440 Minuten, nicht an ein anderes gebunden), mit
  `length / occurence` („Nächte“: 720/1 440); alles andere (Feiertage, Elementarinvasion alle 3 Tage, AQ-Krieg,
  Geißel-Invasion) zählt 0. Negative Events nehmen den Anteil weg. 49 Mobs fallen ganz heraus (darunter
  Winterhauch-Entführer, AQ-Kriegsmobs, Elementarinvasion, Geißel-Bosse; Ghul 846 zählt halb).
- **Items ohne Händlerpreis** fehlten; ungebundene nicht-graue bleiben jetzt (Folianten, Core of Elements, …), sie
  zählen nur mit Scan-Preis. `Gold.lua` 966 KB, 2 843 Kreaturen, 5 155 Items.
- **Entzaubern mit „unsicheren“ Materialpreisen**: Es zählen nur Preise ab 3 Tagen; sonst kein Entzauberungswert,
  `Explain`/`ScanState` melden `deUnsure` („Entzauberungswert ab 3 Tagen Preisen“).
- **`Rank` mehrfach**: eine einzige Timer-Kette, Anfragen der Reihe nach, jeder Rückruf bekommt das Ergebnis seiner
  Optionen; das Budget von 250 Mobs je Frame hält.
- **Fertigkeit**: die des aktuellen Charakters kommt live aus dem Spiel, die der Twinks aus dem Characters-Modul (sie
  zählt nur, wenn der Twink mit eingeschaltetem Characters-Modul eingeloggt war, auf demselben Realm und derselben
  Fraktion); beide sind Teil des Schlüssels der Summen, und dessen „Updated“ (Berufe) verwirft sie.
- **`oneItem` und `share`** kamen aus zwei Rechenwegen; jetzt rechnen Rangliste und Tooltip über dieselbe Funktion
  (Items und Pauschalen gleicher Art zusammengefasst).
- **Zeittest**: gemessen und ausgegeben; er schlägt erst über 500 ms fehl (die Zeit hängt an der Maschine; im Container
  85–125 ms für alle rankbaren Mobs, bestes von drei).
- Kleinigkeiten: Schutz für fehlende Tabellen, alte Ranglisten werden bei einem neuen Preisstand verworfen,
  `gold_overlay` übernimmt auch Forevers Qualität (9 Items), leere Referenzen fallen samt Verweis weg (bei `be949c5`
  gibt es nach der Preis-0-Regel keine mehr).

**Paket 3, umgesetzt** (Commits „Gold farm guide: the ways the page needs“ und „Gold farm guide: the Gold farming
page“): `EldoUI/Modules/LootGuide/UI/Pages/Gold.lua`, ein Reiter nach „Welt“ (`order` 35, `/eui gold`, Seitenschalter
`pages.gold` unter Loot Guide > Seiten). Wie in Abschnitt 3, mit diesen Abweichungen und Entscheidungen:

- **Wie viele Einträge:** „Spitze“ und „Gut“ ganz, darunter die nächsten **40** („Weitere“), jeder Klick auf „Mehr zeigen“
  100 mehr. Bei Stufe 42 sind es 168 Einträge (Spitze 2, Gut 14 ohne Scan), mit „alle Stufen“ 1 368 (offene Welt, ohne Elite); was weit unter
  „Gut“ liegt, hilft beim Farmen nicht, die Liste bleibt kurz zum Lesen. Flüssig bleibt sie ohnehin (Korrekturrunde):
  Die Seite legt Zeilen an, wenn das Layout sie erreicht (`P.Flow` virtuell, wie die Welt-Seite), malt und rechnet eine
  Zeile aber erst, wenn sie auf dem Bildschirm ist.
- **Die Zeile:** Name, Zone, Stufe, Gold pro Kill, ≈ Gold/h (ganze Gold, darunter Silber), die drei wertvollsten Teile
  (Münzen zählen als Teil; Pauschalen gleicher Qualität und Bindung zusammengefasst, die Daten trennen sie nach Art und
  Entzauberungsband), Preisalter, Hinweise. Kein Porträt (die 896 Kreaturen nur aus `goldNames` haben keine Display-ID)
  und kein „16 s/Kill“ der Skizze (statt der Kampfzeit steht dort Gold pro Kill; die Zeit steht im Tooltip). „Deine
  Sitzungen in …“ bleibt Paket 5.
- **Item-Namen** kommen aus dem Spiel über `LG:RequestItem`, den gedrosselten Lader des Loot Guides (er wartet wie
  `Item:ContinueOnItemLoad` auf `GET_ITEM_INFO_RECEIVED`/`ITEM_DATA_LOAD_RESULT`, fragt aber höchstens einige je Sekunde);
  kommt ein Name, malt die Seite die Zeilen auf dem Bildschirm aus ihren Zusammenfassungen neu (nichts wird neu
  gerechnet, die Liste nicht neu aufgebaut). Bis dahin steht der Name aus `LD.items` bzw. dem Sprachpaket oder „…“. Ein
  Item, das der Server nicht hat oder auf das er 10 s nicht antwortet, fragt der Lader 5 Minuten lang nicht neu an
  (Korrekturrunde; sonst fragte jede Neuzeichnung erneut und jede Antwort zeichnete neu).
- **Lager und Karte passen meist, nicht immer:** Die Rechnung nimmt das Lager mit den meisten *erwarteten Exemplaren*, die
  Karte (`LG:SpawnPoints`) ordnet nach *Spawnpunkten*. Gemessen über alle 2 843 Kreaturen: 2 732 Mal ist das Lager der
  Rechnung das erste Kartenlager, 92 Mal ein späteres, 18 Mal liegt es 5 bis 82 Yards neben einem Kartenlager (andere
  Lagermitte durch anteilige Punkte), einmal 193 Yards (8555). Darum beginnt der Karten-Knopf mit dem Lager der Rechnung
  (dem nächsten Kartenlager bis 100 Yards; `LG:CycleCamps` hat dafür ein `first`), dann kommen die anderen; ohne Treffer
  sagt sein Tooltip, dass die Karte die Lager nach Spawnpunkten zeigt. Der Tooltip nennt „erwartete Exemplare“, nie
  „Spawns“.
- **Kreaturenseite:** die Detailseite mit `{ npc, gold = <die Optionen der Liste> }` (seit der Korrekturrunde; vorher
  rechnete sie mit den Standardoptionen und zeigte bei „Entzauberungswert“ aus anderes Gold als die Zeile). Name, Stufe und Rang einer Kreatur nur aus `goldNames`
  kommen aus `LG.Gold:Mob` (Name über `LG:DataName("mob", …)`, also deutsch aus `Locale/deDE.lua`); `LG:Mob` und seine
  Leser bleiben unverändert (getestet). Darunter „Gold pro Kill – Werte, keine Chancen“: Münzen, jedes Item mit Menge ×
  Wert und Quelle, die Pauschalen in einer Zeile, die Summe; die Beute aus `LD.loot` mit Chancen folgt, wenn es sie gibt.
- **`LG:SpawnPoints`** liest `LD.goldSpawns`, wenn `LD.spawns` die Kreatur nicht hat; das sind nur Kreaturen ohne
  `LD.mobs`-Eintrag (geprüft: keine der 896 steht in `LD.mobs`), andere Leser ändern sich nicht.
- **An `LG.Gold`** kamen drei kleine Dinge dazu, weil die Seite sie braucht: `HasData()` (alte Daten erkennen), `Mob(npc)`
  (oben) und die Nachricht „gold“ auf dem Bus, wenn die Summen verworfen werden (neue Preise, Daten, Stufe,
  Verzauberer): So rechnet eine offene Seite neu, ohne eigenen Preis-Lauscher und ohne Wettlauf mit den 5 s Sammelzeit.
  `LG:UpdatePageEmpty` (Fenster) zeigt den leeren Zustand, wenn das Rechnen nach dem Öffnen fertig wird.
- **Tooltip:** wie das Beispiel, gekürzt auf die 8 wertvollsten Teile; der Rest steht als eine Zeile „N weitere Teile“ mit
  Summe (gemessen über die 1 368 Kreaturen aller Stufen: bis 137 Teile, 127 nach dem Zusammenfassen der Weltbeute;
  537 haben mehr als 30, nach dem Zusammenfassen 237; die meisten Teile liegen unter 1 Kupfer pro Kill; die Summe bleibt
  genau). Weltbeute, von der nur ein Teil der Bänder entzaubert zählt, heißt „teils mit Entzauberungswert“. Dazu die Grenze
  („Euer Tempo“ oder „der Respawn“ mit dem Tempo allein), „ohne Auktionspreis: N von M“, „unsicher“, „hängt an einem
  Gegenstand“ und „Entzauberungswert ab 3 Tagen Preisen“.
- **Nie im Kampf:** Die Seite fragt `LG.Gold` im Kampf nichts (weder Rangliste noch Tooltip-Rechnung), zeigt „Im Kampf
  wird nichts berechnet“ und rechnet nach `PLAYER_REGEN_ENABLED`; das Fenster schließt sich im Kampf ohnehin.
- **Gemessen** (`tools/lootguide/test_gold_page.lua`, Lua 5.1 im Container, maschinenabhängig): Rangliste Stufe 42 kalt
  (Dekodieren eingeschlossen) 26–28 ms, alle Stufen kalt 72–76 ms; die Seite verteilt „alle Stufen“ auf 12 Frames zu
  höchstens 250 Kreaturen (größter Frame 31–34 ms, der erste mit dem Dekodieren). Die Frames der Seite nach der
  Korrekturrunde stehen unten.
- **Tests:** `test_gold_page.lua` (nach der Korrekturrunde 177 Prüfungen; in `check_all.sh`), dazu `test_gold.lua`.

**Korrekturrunde nach der Gegenprüfung (2026-12-06,** Commit „Gold farming page: the review's fixes“**):**

- **Kreaturenseite mit den Optionen der Liste**, und `LG.Gold` behält je Optionen einen eigenen Preis-Zustand (höchstens
  4): Summen mit anderen Optionen (`Explain` für die Kreaturenseite) verwerfen die gespeicherten Ranglisten nicht mehr.
  `ScanState().deUnsure` meldet den Zustand der letzten Summen.
- **Zurück** auf der Kreaturenseite führt zu „Gold farmen“ („Zurück zu „Gold farmen““); die Seite behält „Mehr zeigen“ und
  die Scrollposition, solange ihre Liste noch gilt (ein neuer Stand beginnt oben).
- **Neu rechnen im Hintergrund** (neue Preise, Stufe, Verzauberer): Die alte Liste bleibt stehen, der Kopf sagt „wird neu
  berechnet …“, danach steht die Ansicht an derselben Stelle (begrenzt auf die neue Höhe). Die Fortschrittsansicht
  kommt nur beim ersten Rechnen oder nach einem Filterwechsel.
- **Berufe:** `SKILL_LINES_CHANGED` und das „Updated“ des Characters-Moduls verwerfen die Summen nur, wenn sich die
  Verzauberer ändern (einer kommt oder geht, einer auf dem Charakter selbst); die Fertigkeitshöhe zählt nur, solange ein
  Forever-Band eine verlangt (heute alle 0). Ein Ereignis ohne Änderung rechnet nichts neu, zwei Auslöser derselben
  Änderung rechnen einmal.
- **Frames:** Zeilen werden erst auf dem Bildschirm gemalt und zusammengefasst, Karten-Knopf und Lager je Kreatur einmal
  je Liste. Gemessen im Harness, alle Stufen (1 368 Zeilen), „Mehr zeigen“ bis zum Ende, 600-px-Fenster, vorher (Stand
  `45005c2`, dasselbe Mess-Skript) → nachher: Neumalen nach „items“ 139–229 → 1–2 ms, Refresh aus der gespeicherten
  Liste 347–411 → 16–19 ms, neu zeichnen am Ende 147–164 → 16–29 ms, „Mehr zeigen“ 16–27 → 5–14 ms; Scrollschritte im
  Median um 10 ms (vorher ebenso), einzelne Ausreißer bis 30–80 ms in beiden Ständen kommen von der
  Speicherbereinigung des Offline-Lua.
- **Speicher:** Je Zeile nur noch eine kleine Zusammenfassung (die drei Teile, Zähler, Preisalter); die vollen Teile nur
  für den einen Tooltip, der gerade gezeigt wird; beim Verbergen der Seite geleert. Nach dem Durchscrollen aller 1 368
  Zeilen: die Zwischenspeicher der Seite 1,5 MB (vorher rund 29 MB: 99,7 gegen 70,6 MB Heap-Zuwachs im selben Lauf).
- **Item-Lader:** fehlgeschlagene oder unbeantwortete Items 5 Minuten nicht neu anfragen (alle Seiten: `Kit.SetItem`
  und die BiS-Liste fragen über denselben Lader).
- **Kleinigkeiten:** gemischte Weltbeute „teils mit Entzauberungswert“; der Karten-Schritt der Gold-Seite (mit erstem
  Lager) und der der Kreaturenseite sind getrennt; die Preiszeile nimmt ohne lesbare Markt-Fraktion die des Spielers;
  toter Code (`result.deUnsure`) entfernt; deutsche Begriffe wie im Sprachpaket (Beutedaten, Weltbeute, Meter,
  Plündern, Kreaturenseite, Elitegegner).
- **Mutationen:** 38 gefahren (die 12 aus Paket 3, die 14 der Gegenprüfung, 12 zu dieser Runde), alle schlagen fehl.

**Paket 5, umgesetzt** (2026-12-06, Branch `claude/goldguide-calibrate`): Farmleiste, `LG.Gold` und die Seite wie in
Abschnitt 1.2 „Eichen“. Abweichungen vom Plan und Entscheidungen:

- **Farming: zwei Felder statt einem.** Neben `lv` speichert eine neue Sitzung `n` (Leichen je Kreatur, die 20
  häufigsten), sonst ginge der Faktor nur je Zone, nicht je Mob. `n` kommt aus den GUIDs, die `corpses` schon für
  `/reload` sichert; `lv` steht jetzt auch dort. Dazu ein loser Rückruf (`Farming:RegisterCallback`), damit die Seite nach
  einer Sitzung neu rechnet, ohne dass Farming vom Loot Guide abhängt.
- **Kampf-Sperre entfernt** (1.2): Leichen, die man im Kampf plündert, zählen jetzt. Der Kopfkommentar von `Farming.lua`
  und der CHANGELOG sagen es; die Showcase-Seite der Farmleiste nennt die Leichen nicht, die MobInfo-Doku ändert sich
  nicht (MobInfo zählte schon im Kampf).
- **`P_beute`** zur Laufzeit aus den Drops (Näherung, gemessen in 1.2), kein neues Feld im Generator. Für Kreaturen mit
  Münzen 1 (CMaNGOS `Loot::CreateLoot` und `Loot::GenerateMoneyLoot`). *In der Korrekturrunde ersetzt: genau aus dem
  Generator (`LD.goldLoot`).*
- **Tempo-Faktor statt neuer Kampfzeit:** Er multipliziert das Tempo, nicht nur die 20 s; Rast, Plündern und Weg stecken
  im gemessenen Tempo mit drin. Nur die Sitzungen des aktuellen Charakters zählen (Klasse, Stufe, Ausrüstung).
- **Die Zone des Mobs** rechnet jetzt `LG.Gold:Zone` (vorher die Seite), damit `Explain` die Sitzungen der Zone gleich
  mitgibt; die Seite nimmt denselben Weg.
- **`Explain`** gibt zusätzlich `pace` (Faktor, an/aus, Sitzungen, ob er gilt), `zone`, `farmed` (die Sitzungen dort),
  `lootChance` und `drops` (der Vergleich) mit; Zeile, Tooltip und Kreaturenseite zeigen dieselben Zahlen.
- **Die Seite:** neben der Preiszeile die Tempo-Zeile („Tempo: × 0,9 aus Euren 3 Sitzungen“ bzw. „Tempo: Modell (noch 2
  von 3 Sitzungen mit Kills)“; ihr Tooltip erklärt die Rechnung, welche Sitzungen zählen, und nennt deren Faktoren); der
  Schalter „Euer Tempo“ (an, je Charakter; sein Tooltip sagt, was bis 3 Sitzungen fehlt); in der Notizzeile „gemessen
  hier 86 s/h“ und „Drops weichen ab“ (vor den Preis-Notizen); im Tooltip „Tempo × 0,9 (Median aus 4 Sitzungen)“ in der
  Kills-Rechnung und die Blöcke „Eure Sitzungen in <Zone>“ und „Eure Beobachtung (Gegner- und Beuteinfo)“ (so heißt
  MobInfo im deutschen Client); die Kreaturenseite zeigt den Beobachtungs-Block unter eigener Überschrift. Die
  Farming-Leiste heißt deutsch „Farmleiste“ (wie im Sprachpaket).
- **Neu rechnen:** Eine gespeicherte oder gelöschte Sitzung meldet „farm“; die Seite malt Kopf und Notizen der Zeilen auf
  dem Bildschirm neu (1,5 ms im Harness mit Sitzungen und MobInfo-Daten auf jeder Zeile). „gold“ (neue Rangliste) nur,
  wenn sich der Faktor ändert.
- **Chancen** für den Vergleich über das vorhandene `LG:MobLoot(npc)` (`UI/Pages/World.lua`: `LD.loot`, dazu Forevers
  Raren-Drops ohne Chance, die nicht verglichen werden); kein zweiter Parser. *In der Korrekturrunde ersetzt durch die
  Chancen aus `Gold.lua`.*
- **Der Item-Vergleich deckte wenig ab** (64 + 27 von 1 234 Kreaturen): `LD.loot` hat keine Handelswaren, und
  Stapelware hatte ohne Generator-Feld keine verlässliche Chance. *In der Korrekturrunde behoben (1 195 von 1 234).*
- **Gemessen** (Harness, Lua 5.1, maschinenabhängig): größter Frame beim Öffnen aller Stufen 33 ms, Scrollschritte im
  Median 8–9 ms (größter 24–27 ms), auch mit 20 Sitzungen und MobInfo-Daten für jede Kreatur.
- **Tests:** `test_gold.lua` 259 Prüfungen (80 neu: `P_beute`, Faktor, Zone, Drop-Vergleich), `test_gold_page.lua` 234
  (57 neu: Farming-Felder über `/reload`, Kills im Kampf, alte Sitzungen, Zonenname, Tempo-Zeile, Schalter, neue Liste nur
  bei neuem Faktor, Notizen, beide Tooltip-Blöcke, Kreaturenseite, `LG:MobLoot`, Münzen aus `LG:SeenItems`, MobInfo aus,
  Frames).
- **Mutationen:** 59 eigene gefahren, alle schlugen fehl; die Gegenprüfung fand mit ihren eigenen 13 überlebende
  (Korrekturrunde unten). Farming (10): ohne `lv`, ohne `n`, `SaveSession`/`RestoreSession`
  ohne Stufe, Start ohne Stufe, ohne Grenze von 20, Gleichstand andersherum, Kampf-Sperre zurück, kein Rückruf beim
  Speichern bzw. Löschen. `LG.Gold` (36): zwei Sitzungen genügen, unter 10 Leichen zählen, andere Charaktere zählen,
  Anteil Unbekannter egal, Leichen jenseits von `n` nicht unbekannt, Mittel statt Median, keine Grenzen, nicht nur die
  letzten 10, ohne `1 / P_beute`, Faktor auch auf die Respawn-Grenze, Faktor nicht im Schlüssel, „gold“ bei jeder bzw. bei
  keiner Sitzung, Schalter wirkungslos, `P_beute` bei Münzen nicht 1, ohne Pauschalen, ohne Referenzen, ohne Untergrenze,
  49 Leichen genügen, Verhältnis > 2 statt ≥ 2, Rand 2 %, Mindestrate weg, erwartete Rate ohne `P_beute`, Stapelware
  verglichen, Rüstung nicht einzeln, volle Liste als 0, Münzen unter 50 Leichen, Münzen ab 1,9, Questdrops verglichen,
  Zone ohne Itemwert, Leichen/h aus allen Sitzungen, Binomial-Rand um eins verschoben, `Explain` ohne Zonen-Sitzungen,
  Meldung bei ausgeschaltetem Loot Guide, kein Abmelden. Seite und Lesewege (13): Schalter standardmäßig aus, Optionen
  ohne Schalter, keine „gemessen hier“-Notiz, keine „Drops weichen ab“-Notiz, keine Tempo-Zeile im Tooltip, kein
  Sitzungs-Block, kein Beobachtungs-Block, Kreaturenseite ohne ihn, jede Sitzung rechnet neu, Tempo-Zeile nicht neu
  gemalt, falsche Restzahl, gar kein Neumalen, `LG:MobLoot` ohne `LD.loot`, `LG:SeenItems` ohne Münzen. Zwei überlebten
  zuerst und sind jetzt getötet: Questdrops (der Stub gab eine negative Chance statt `questOnly` wie `LG.ParseChance`)
  und `LG:MobLoot` (eine zweite Fassung in `Places.lua` wurde von der vorhandenen in `World.lua` überdeckt; entfernt).

**Korrekturrunde Paket 5** (2026-12-06, nach einer unabhängigen Gegenprüfung; Branch `claude/goldguide-calibrate`).
Bestätigt und unverändert: die `P_beute`-Belege, `SessionPace` (Respawn-Grenze, Sitzungsstufe, Median, Grenzen,
letzte 10, nur dieser Charakter), der Faktor aufs Tempo, der Rang-Schlüssel, `BinomialTail`, die Schwellen und die
40-Item-Regel, gleiche Zahlen in Zeile, Tooltip, Kopf und Kreaturenseite, die Farming-Felder, der Wegfall der
Kampf-Sperre, die Zonennamen. Geändert:

- **A. Chancen und `P_beute` aus dem Generator** (`gen/gold.py`, Klasse `Chances`; Regeln im README der Werkzeuge,
  Abschnitt `Gold.lua`): je Mob `c<item>:<chance>` (Chance auf mindestens ein Exemplar pro Kill, über Gruppen,
  Referenzen und mehrfach gewürfelte Referenzen, nur wo sie mehr als 1 % von `ev` abweicht; 2 926 Einträge) und
  `LD.goldLoot` (843 Kreaturen unter 1). **Entscheidung:** ein eigener Eintrag statt eines dritten Felds
  `<item>:<ev>:<chance>`, weil Items aus Referenzen keinen eigenen Eintrag beim Mob haben und ihre Chance vom Mob abhängt;
  der alte `Parse` überspringt den unbekannten Präfix `c` (geprüft), darum bleibt `goldFormat` 1. `LD.version` „con-4“,
  `attuneVersion` bleibt „con-2-be949c5“. `Gold.lua` **966 → 1 014 KB**; `generate.py --check` 0 von 17 Dateien, zweiter
  Lauf byte-gleich, außer `Gold.lua` ändern sich nur `Core.lua` und die `.toc` (Version). Die Laufzeit liest alte und neue Daten:
  ohne `goldLoot` gilt die Näherung und es werden nur Münzen verglichen. `Single()`, die Stapelgröße und der Weg über
  `LG:MobLoot` sind entfernt. Fixture-Fälle in `test_generate.py`: ein Exemplar, 1–2 Exemplare, ein Item in zwei
  Gruppen, Referenz zweimal gewürfelt, sichere Gruppe, Quest-Zeilen in Gruppe 0 und mit Anteil in einer Gruppe, Münzen
  ab 0.
- **B. Häuten zählt nicht als Leiche** (1.2): `Core/LootKind.lua`, beide Module; Bergbau, Kräutersammeln und
  Taschendiebstahl gleich mit. Alte MobInfo-Daten bleiben.
- **C. Fehler:** (1) „Kein Drop weicht ab“, obwohl nichts verglichen wurde → `compared`, ehrliche Zeile, `P_beute`-Hinweis
  nur mit verglichenen Items; (2) Ranglisten je Faktor sammelten sich an → bei einem Faktorwechsel nur die mit Tempo 1
  behalten, Änderungen unter 2 % nicht übernehmen (Tooltip „beibehalten“); (3) Zeilen außerhalb des Bildes behielten
  alte Notizen → nach „farm“ und neuen Gegenstandsnamen als „neu zu füllen“ markiert; (4) eine Sitzung mit `d` als
  Text legte `Farmed()` lahm → Sekunden mit dem Kandidaten gemerkt und als Zahl sortiert; (5) neue MobInfo-Daten
  erneuerten Notizen und Tooltip nicht → MobInfo-Rückruf, „seen“, die Zeilen dieser Kreaturen neu gefüllt.
- **D. Testlücken** der Gegenprüfung mit Tests geschlossen (Stufe beim Stop statt beim Start, Zuhörer ohne `pcall`,
  Sitzungen ohne `c`, `Invalidate` behielt `farmed`, `applies` in `OnFarm`, Charakterwechsel, `RepaintFarm` ohne
  Neumalen bzw. mit alten Tooltip-Summen, „gemessen hier“ als Geld, `P_beute`-Hinweis bei Münz-Kreaturen,
  50-Leichen-Grenze der Notizen, Warnfarbe der Kreaturenseite); der Absturz bei `F.session` ist abgesichert.
- **E. Texte:** „Beutefenster“, „Gegenstandswert“, „Beute weicht ab“ (statt „Drops“), „Der Faktor gilt ab …“, die Grenze
  heißt „Grenze: das Tempo (es ist immer ein Mob da)“ (nicht mehr „Euer Tempo“, das ist der Schalter), ein begrenzter
  Faktor „Tempo × 2 (begrenzt; Median 2,4 aus 3 Sitzungen)“.
- **Gemessen:** Abdeckung und `P_beute` in 1.2; `test_gold.lua` 291, `test_gold_page.lua` 249, `test_generate.py` 775,
  `test_lootdata_format.lua` 96 Prüfungen.
- **Mutationen:** 92 gefahren, alle schlagen fehl: die 59 der ersten Runde (vier an den geänderten Code angepasst; drei
  entfielen mit dem entfernten Code: Stapelgröße, Rüstung einzeln, `LG:MobLoot`), dazu Generator 7 (Chance immer
  geschrieben, Referenzen einmal gewürfelt, Gruppen addiert, Quest-Zeilen sichtbar, Quest-Zeilen ohne Anteil, Münzen ab 0
  immer, `goldLoot` auch bei 1), Laufzeit 4 (`goldLoot` übergangen, Chance-Einträge übergangen, alte Daten vergleichen
  Items, Münzen nicht als verglichen gezählt), Häuten 6 (Farming, MobInfo, Markierung bleibt, fremde Zauber, Forevers
  Häuten fehlt, MobInfo meldet nichts), Fehler C 8, Testlücken D 11, Texte 2. Vier überlebten zuerst und sind mit
  Tests getötet: Quest-Zeilen ohne Anteil (die erste Fassung der Mutation war gleichwertig zum Code; jetzt mit einer
  Gruppe aus Quest-Zeile und Zeile mit Chance 0), das Verwerfen der alten Faktor-Liste, die Anzeige „begrenzt“ und
  `P_beute` = 1 bei Münz-Kreaturen in alten Daten.

**Paket 6, umgesetzt** (2026-12-06, Branch `claude/goldguide-fishing`): Angeln wie in Abschnitt 4. Abweichungen vom Plan und
Entscheidungen:

- **Daten (`gen/gold.py`, `LD.goldFish`):** `area = "zone|skill|drops"`: `zone` die `ParentAreaID` (0 für eine Zone), `skill` die
  Fertigkeit, die der Kern dort nimmt (eigene, sonst die der Zone; leer ohne beide), `drops` je Fang wie bei `goldMobs`
  (`<item>:<ev>`, `r<ref>:<mal>`, Pauschalen, `c<item>:<chance>`). Geschrieben wird jedes Gebiet der Karten 0 und 1 mit eigener
  Fang-Tabelle oder eigener Fertigkeit, dessen Wurf eine Tabelle trifft: **129 Gebiete** (anfangs 116; die Korrekturrunde unten). **Entscheidungen:** (a) die
  Rückfälle (Fertigkeit, Tabelle) rechnet der Generator aus, die Laufzeit liest fertige Werte; dafür braucht er die Eltern, also die
  **Client-Tabelle `AreaTable`** (Classic Era 1.15.9.70576, sha256 geprüft wie `FactionTemplate`; sie hat Text-Spalten, darum liest
  `export.py` sie als CSV und behält nur `ID`, `ContinentID`, `ParentAreaID`, `CLIENT_KEEP`). (b) **Instanzen fallen weg** (allein
  angelt dort niemand für Gold; 8 Gebiete), ebenso eine Fertigkeit ohne jede Tabelle (fängt nichts) und eine Unterzone ohne eigene
  Tabelle und Fertigkeit (die Zone deckt sie ab). Eine Unterzone mit eigener Tabelle ohne Verkaufbares steht mit leeren `drops`
  da (Korrekturrunde). (c) Die Items, die **nur** Angeln gibt, stehen in einer eigenen Tabelle
  **`LD.goldFishItems`** (79 Items) statt in `goldItems`: Der Faktor der Pauschalen rechnet über `goldItems`, und weiße Fische darin
  hätten die Faktoren **aller Kreaturen** verschoben, auch für ältere Leser. (d) Die Fang-Referenzen (11000–11106) stehen in
  `goldRefs` wie die der Kreaturen. Ein älterer Leser kennt `goldFish` und `goldFishItems` nicht und liest nur Tabellen, die er
  kennt; `goldRefs` liest er nur über die Verweise seiner Kreaturen (geprüft: der Stand vor Paket 6, `main` @ `acec4bd`, mit der
  neuen Datei: `test_gold.lua` 291 und `test_gold_page.lua` 249 grün, beide Prototyp-Vergleiche gleich; dessen
  `test_lootdata_format.lua` schlägt nur bei der Version und bei seiner strengen Regel „jedes Item in `goldRefs` steht in
  `goldItems`“ fehl, die der neue Test um `goldFishItems` erweitert). Darum bleibt **`goldFormat` 1**.
  `LD.version` „con-5“, `attuneVersion` bleibt „con-2-be949c5“.
- **Größe:** `Gold.lua` 1 013 913 → 1 020 894 Bytes (+7 KB), nach der Korrekturrunde **1 021 597 Bytes**. `generate.py --check` 0 von 17 Dateien, zweiter Lauf byte-gleich;
  außer `Gold.lua` ändern sich nur `Core.lua` (Version) und die `.toc`. Die Momentaufnahme hat die neue Tabelle
  `client.AreaTable` (1 212 Zeilen).
- **Forever-Overlay:** `gold_overlay` liest jetzt auch `goldFishItems`. `EldoUI/Data/ForeverGold.lua` bekommt 41 Einträge:
  Forevers Händlerpreise der Gewichtsfische und die grünen „aufgedunsenen“ Fische (Abschnitt 4). Anfangs standen die Fänge unter
  0,1 % je Fang in Pauschalen mit Classic-Preisen, sodass 19 dieser Einträge nie wirkten; seit der Korrekturrunde steht jeder Fang
  einzeln und jeder Eintrag wirkt (getestet).
- **Fishing (`Fishing.lua`):** Eine gespeicherte Sitzung ist die Zählung der Angelleiste: Sie beginnt mit dem Angelmodus und
  läuft über Pausen-Taste und Rutentausch weiter bis `/reload`, `/eui fish reset` oder das Ausschalten des Moduls (wie vor Paket 6).
  Gespeichert wird je Charakter beim Ausloggen und bei `/reload` (`PLAYER_LOGOUT`), vor `/eui fish reset` und beim Ausschalten
  (`private.Fishing.sessions`, höchstens 20, die neuesten: `{ t, casts, catches, seconds, zone }`). **Angelzeit** = Zeit von Wurf zu
  Wurf bis 2 Minuten, dazu die Zeit des letzten Wurfs vor einer Pause bis zu seinem Ende (Kanal-Ende oder Fang); eine längere Lücke
  zählt nicht, darum schadet eine lange Spanne nicht. `zone` ist die Zone der meisten Würfe (bei Gleichstand der erste Name).
  *Anfangs endete die Sitzung mit dem Angelmodus; das zerstückelte sie (Korrekturrunde).* Fanglog und Journal sind unverändert; alte gespeicherte Daten ohne `sessions` bleiben lesbar. `FishingSkill()` gibt
  zusätzlich den Bonus (Rute, Köder) zurück. Loser Rückruf `Fishing:RegisterCallback` wie bei Farming; Fishing hängt nicht vom Loot
  Guide ab.
- **Rechnung (`LootGuide/Gold.lua`):** `RankFish`/`RankFishNow` (dieselbe Häppchen-Kette wie die Mobs, nie im Kampf),
  `ExplainFish` (Zeile und Tooltip zeigen dieselben Zahlen), `FishPace`, `FishSkill`, `FishChance`, `FishCatches`, `HasFish`. Der
  Wert pro Fang läuft über dieselbe Funktion wie der Wert pro Kill (Preiswahl, „unsicher“, Händler-Untergrenze, Entzaubern).
  Schlüssel der Fisch-Listen: Preis-Zustand (Markt, Preisstand, Verzauberer), Fertigkeit, Würfe/h. Eine gespeicherte Sitzung meldet
  „fish“; die Listen gehen nur, wenn sich die Würfe/h ändern („gold“). Eine neue Fertigkeit (Rute an, Anstieg) meldet „gold“.
- **Seite:** Umschalter **„Gegner | Angeln“** (so heißen „Mobs“ und „Fishing“ im Sprachpaket; zwei Schalter wie die Ansichten der
  BiS-Seite), je Charakter gespeichert; die Mob-Ansicht bleibt unverändert (getestet: dieselbe Liste vor und nach dem Umschalten).
  In der Angel-Ansicht verschwinden die Mob-Filter, „Entzauberungswert“ bleibt. Kopf: Preiszeile, rechts die Würfe-Zeile mit
  Tooltip (Regel, Eure Sitzungen, Fangquote), darunter „Eure Fertigkeit: 150 (mit Rute und Köder +10)“. Zeilen: Gebiet und Zone
  (`C_Map.GetAreaInfo`), „Fertigkeit 130 · 25 % · 2 s/Fang“, ≈ Gold/h, die drei wertvollsten Fänge, Preisalter und Hinweise;
  Gruppen „Spitze“/„Gut“/„Weitere“ und ein eigener Abschnitt **„Unter Eurer Fertigkeit“** (Erfolgschance 0, rankt nicht, mit
  „nötig 205, Ihr habt 150“). Tooltip: die Fänge mit Wert, „= … pro Fang“, die Erfolgschance mit Formel, die Würfe mit Quelle, die
  Fangquote als Information, „Eure Fänge hier (Fanglog): 7“ (nur die Zahl; eine Zone ohne ihre eigenen Unterzonen) und „Classic-Werte;
  WoW: Forever kann abweichen“. Ältere Beutedaten ohne `goldFish`: ein Hinweis statt der Liste.
- **Karten-Knopf** (seit der Korrekturrunde; die erste Fassung sagte, es gebe keinen Weg, das war falsch): Der Loot Guide kennt
  die Zonen der Welt-Seite mit ihrer `uiMapID` und ihrem Namen aus der Karten-API (`LG:WorldZones`) und öffnet eine Zone mit
  `LG:OpenWorldMapAt`. **Entscheidung:** Abgleich über den Namen in der Sprache des Clients (`C_Map.GetAreaInfo` der Zone, bei
  einer Unterzone ihrer Zone, gegen den Namen der Welt-Seite); nur ein genauer Treffer zählt, sonst ist der Knopf aus und sein
  Tooltip sagt es. Keine neue Client-Tabelle (`UiMapAssignment` ginge auch, ist aber größer und für diese Zonen nicht nötig).
  Städte und Zonen ohne Lager stehen nicht auf der Welt-Seite und haben darum keinen Knopf.
- **Gemessen** (Lua 5.1 im Container, maschinenabhängig): alle Gebiete kalt 1,6 ms (`test_gold.lua`), die Angel-Ansicht kalt im
  Harness 12–20 ms (ein Frame).
- **Tests:** `test_generate.py` 785 Prüfungen (Fixture: Zone mit Unterzone, Referenz mit Gruppe, Unterzone mit eigener Fertigkeit
  und der Tabelle der Zone, Gebiet ohne Fertigkeit, Fertigkeit ohne Tabelle, Fertigkeit 0, Instanz, Gebiet nicht in `AreaTable`,
  wertloses Gebiet, `goldFishItems` ohne Kreatur-Items; `AreaTable` mit Text-Spalten im Export), `test_gold.lua` 364,
  `test_gold_page.lua` 285, `test_fishing.lua` 93, `test_lootdata_format.lua` 105, Forever-Generator 136.
- **Mutationen:** 51 gefahren, 50 schlagen fehl, eine war gleichwertig zum Code. Generator (10): kein Rückfall der Fertigkeit
  bzw. der Tabelle auf die Zone, Fertigkeit 0 als Fertigkeit, Instanzen behalten, Fertigkeit ohne Tabelle geschrieben, Fisch-Items in
  `goldItems`, keine Chancen beim Angeln, die Zone statt der Eltern geschrieben, keine Warnung für unbekannte Gebiete, `AreaTable`
  ohne Spaltenauswahl. Rechnung (19): Chance 0 bei Gleichstand, ohne „+ 5“, über 1, Gebiete unter der Fertigkeit ranken, eine
  Sitzung genügt, 30 Würfe genügen nicht, Mittel statt Median, Fisch-Items im Pauschalen-Faktor, ohne `goldFishItems`, Schlüssel
  ohne Fertigkeit bzw. ohne Würfe/h, alte Listen bleiben, Fertigkeit ohne Bonus, Zone samt Unterzonen-Fängen, andere Annahme, keine
  Meldung bei neuer Fertigkeit, `ExplainFish` ohne Fanglog, kein Rückruf am Fishing-Modul, Sitzung ohne Angelzeit zählt. Fishing
  (11): 2 Minuten Lücke zählen nicht, Pausen zählen, keine Grenze 20, nicht beim Ausloggen gespeichert, letzter Wurf ohne Zeit,
  Wurf vor einer Pause ohne Zeit, kein Rückruf, nicht beim Ende des Angelmodus gespeichert, Sitzungen ohne Wurf gespeichert, erste
  statt häufigste Zone, Ausschalten speichert nicht. Seite (11): Ansicht nicht gespeichert, kein Abschnitt unter der Fertigkeit,
  Würfe-Zeile immer Annahme, Rechnen im Kampf, keine Fertigkeitszeile, keine Fänge im Tooltip, kein Hinweis unter der Fertigkeit,
  Tooltip ohne Formel, Sitzung malt die Würfe-Zeile nicht neu, Mob-Filter bleiben sichtbar, kein Hinweis bei alten Beutedaten.
  Drei überlebten zuerst und sind mit Tests getötet (alte Fisch-Listen nach neuen Würfen/h; häufigste Zone in beiden Richtungen,
  damit die Reihenfolge einer Tabelle nicht hilft; eine Sitzung ohne neue Würfe/h malt den Tooltip der Würfe-Zeile neu). Die
  gleichwertige (eine Fertigkeit ohne Tabelle trotzdem durchrechnen) zeigte einen überflüssigen Zweig im Generator; er ist entfernt
  (die leere Tabelle gibt keine Teile und fällt ohnehin weg).

**Korrekturrunde Paket 6** (2026-12-06, nach Prüfung und Gegenprüfung durch die Elternsitzung; Branch
`claude/goldguide-fishing`). Bestätigt und unverändert: die Kern-Formel, die Auflösung Unterzone → Zone, die `ev`-Werte, gleiche
Zahlen in Zeile, Tooltip und `ExplainFish`, der Schlüssel, die Häppchen, der alte Leser. Geändert:

- **A. Daten:** (1) Unterzonen mit eigener Tabelle ohne Verkaufbares stehen jetzt da (13 Gebiete, Abschnitt 4); sie ranken nicht
  und stehen auf der Seite unter „Nichts Verkaufbares“, `FishCatches` zieht sie von der Zone ab. (2) Saisonfische zählen mit
  dem Anteil ihrer Saison (Abschnitt 4, Klasse `Drops` mit `yearly_share`, nur für Angel-Tabellen; Kreaturen byte-gleich).
  (3) Jeder Fang einzeln (keine 0,1-%-Schwelle bei Angel-Tabellen): Wert pro Fang vorher → nachher (Händlerpreise mit Forevers
  Preisen, ohne Scan): Azshara-Küste 1222/1227/3140 36,31 → 48,92 Kupfer (+35 %), Schlingendorntal 33 8,68 → 10,87 (+25 %),
  Azshara 16 29,79 → 35,22 (+18 %, mit Saisonfisch), Tanaris 440 34,79 → 41,18 (+18 %), Un'Goro 490 und Mondlichtung 493
  29,79 → 34,42 (+16 %), Unterstadt 1497 13,86 → 16,06 (+16 %), Brennende Steppe 46 28,65 → 30,98 (+8 %), Beutebucht 35
  unverändert 4,10. Jedes Item von `goldFishItems` wird gelesen, jeder Fisch-Eintrag von `ForeverGold.lua` wirkt, keine
  Angel-Zeile hat eine Pauschale („Weltbeute“) (`test_lootdata_format.lua`). `Gold.lua` 1 020 894 → 1 021 597 Bytes. (4) Fixture
  mit negativer Fertigkeit, Saison-Referenz (jährlich, täglich, umgekehrte Bedingung), seltenem Fang und Questfisch-Unterzone.
- **B. Rechnung:** ohne gelernte Angel-Fertigkeit keine Rangliste (die Seite sagt „Ihr habt Angeln nicht gelernt“); ein negativer
  Bonus zählt, erst die Summe wird auf 0 begrenzt (`Player.cpp` 5596–5608); die Fertigkeit wird auch bei
  `PLAYER_EQUIPMENT_CHANGED`, `UNIT_INVENTORY_CHANGED` (player) und beim Zeigen der Angel-Ansicht verglichen (Köder).
- **C. `Fishing.lua`:** die Sitzung wie die Zählung der Leiste (oben, „Fishing“); `/eui fish reset` speichert vorher
  (`M:ResetSession`).
- **D. Seite:** die Würfe-Zeile kurz („Würfe: 300/h angenommen (noch 2 Sitzungen)“, die Regel im Tooltip; ein Test misst die
  deutschen Kopfzeilen gegen ihre 300 px im Harness); ein Gebiet mit Fertigkeit ≤ 0 oder ohne heißt „jede Fertigkeit“, die Formel
  „150 + 70 + 5 = 225“, der Gebietswert steht im Tooltip; „Bonus +10: Rute, Köder, Ausrüstung“; mit ausgeschaltetem Modul Angeln
  „Würfe: 300/h angenommen (Angeln ist aus)“ und im Tooltip, dass dann keine Sitzungen gespeichert werden; Ihr-Form „darunter
  fangt Ihr nichts“; der Karten-Knopf (oben).
- **Tests:** `test_generate.py` 790, `test_gold.lua` 375, `test_gold_page.lua` 303, `test_fishing.lua` 106,
  `test_lootdata_format.lua` 111, Forever-Generator 136.
- **Mutationen:** 48 gefahren, 47 schlagen fehl, eine ist gleichwertig. Die überlebenden der Gegenprüfung (Zeile pro Wurf statt
  pro Fang, Gold/h der Zeile bzw. der Rechnung ohne Chance, Preisalter nur aus dem ersten Teil, Reihenfolge unter der Fertigkeit,
  Tooltip ohne „unsicher“, kein `Tick` beim Fang bzw. beim Kanal-Ende, Bonus unter 0 gekappt, Summe nicht bei 0 gehalten, Bonus
  immer 0, Gleichstand der Zone, Sekunden abgeschnitten) schlagen jetzt fehl, dazu die neuen Stellen: leere Gebiete übersprungen,
  „Nichts Verkaufbares“ rankt, Fertigkeit ohne Tabelle geschrieben, keine Saison, Saison voll, tägliche Ereignisse zählen, Flags
  übergangen, Kreaturen zählen Saisons, Chancen ohne Anteil, Pauschalen beim Angeln, negative Fertigkeit wie keine, keine Warnung
  für eine geteilte Referenz, ohne Angeln Fertigkeit 0, keine Prüfung bei Ausrüstung bzw. Inventar, jede Einheit, Speichern beim
  Ende des Angelmodus, Reset ohne Speichern, „jede Fertigkeit“ nur ohne Wert, Formel mit Minus, kein Gebietswert im Tooltip, kein
  Hinweis bei ausgeschaltetem Modul, Bonus-Text nur über 0, Karte des Gebiets statt seiner Zone, ohne Namensabgleich, Knopf ohne
  Wirkung, kein Hinweis ohne Angeln, kein Abschnitt bzw. keine Notiz für Questfische, keine Fertigkeitsprüfung beim Zeigen,
  Fisch-Items wieder in Pauschalen (gegen die geschriebene Datei). Zwei überlebten zuerst (geteilte Referenz, Prüfung beim Zeigen)
  und haben jetzt Tests. **Gleichwertig:** `single_all` nach dem Angeln nicht zurücksetzen; die Kreaturen sind dann schon
  geschrieben. Das Zurücksetzen bleibt als Schutz, falls sich die Reihenfolge einmal ändert.

**Paket 7, umgesetzt** (2026-12-21, Branch `claude/practical-franklin-grt3nx`): Bergbau wie in Abschnitt 4b. Abweichungen
vom ersten Plan und was dabei auffiel:

- **Daten aus GatherMate2 statt aus classic-db.** Der erste Plan nahm die Spawns von classic-db als Punkte. Der Nutzer
  entschied für GatherMate2 (gepflegt, aktuell, mit Forevers eigenen Vorkommen); classic-db gibt nur noch, was ein
  Vorkommen bringt (`LD.goldMine`) und wie oft seine Stellen gefüllt sind (`LD.goldMineFill`). Ohne GatherMate2 zählen
  nur die eigenen Funde (Hinweis oben auf der Seite).
- **Stellen und Füllung** (nach einem Messlauf mit den Stellen von classic-db als Ersatz): Zuerst zählte jeder Punkt mit
  einer festen Füllung von 0,3; das zählte Stellen mehrerer Arten doppelt und hob Zonen mit vielen, dünn gefüllten
  Stellen nach vorn (4b). Jetzt sind Punkte innerhalb von 10 Yards eine Stelle, ihre Füllung kommt je Gegend aus den
  Pools, und eine Station zählt die Summe ihrer Stellen (GatherRoutes: die Chance auf mindestens eine).
- **GatherRoutes** (`MiningLoops.lua`): Gold statt Erz je Minute, der Respawn als Grenze, `PATH`, die Nachbarzonen
  (Startpunkte je Zone, Wachstum über alle Stationen in Reichweite), keine eigene Coroutine; dazu die „kürzere Runde“,
  wenn die Stationen in Reichweite keine Runde der kürzesten Länge geben, und die Stationen nach Abstand zum Startpunkt
  sortiert (halbiert die Zeit). Lizenz im Kopf der Datei und in `THIRD_PARTY_NOTICES.md`.
- **Fertigkeit:** `E.PlainCall` gibt nur den ersten Wert zurück; `GetProfessions` und `GetProfessionInfo` brauchen alle.
  `G:MineSkill` und das schon vorhandene `MyEnchanting` (Entzaubern mit dem aktuellen Charakter, Paket 2) nehmen jetzt
  `E.PlainCallAll`; vorher fand `MyEnchanting` die eigene Verzauberkunst nie (die gespeicherten Charaktere zählten
  weiter). Die Stand-ins der Tests geben jetzt wie das Original nur den ersten Wert.
- **Waypoints:** `quiet` (keine Chatzeile, kein Ton beim Ankommen), damit 30 Stationen einer Runde nicht 30 Meldungen
  geben; `MapPins.lua`: die Pin-Gruppe der Route in jeder Detailstufe.
- **Daten:** `Gold.lua` 1 017 931 → 1 061 736 Bytes (+43 805: `goldMine` 21 Arten, `goldMineItems` 12 Items,
  `goldMineFill` 1 380 Zellen mit den Arten je Zelle, `goldMineKinds` 10 Arten); `LD.version` „con-8“; die Pool-Regel ist
  eine gemeinsame Funktion (`pool_share_fn`), die Kreaturen bleiben byte-gleich (`--check`: 0 Abweichungen).
- **Gegenprüfung** (ein eigener Agent, vor dem PR): 11 Befunde und einige Kleinigkeiten, alle umgesetzt. Seltene Arten
  fehlen in GatherMate2 neben den häufigen (jetzt die Arten je Zelle und `M.RARE`); Dungeons zählten mit; der erste
  Frame dauerte bei 5 000 bis 24 000 Punkten 50 bis 340 ms (jetzt Haltepunkte überall, Stellen und Stationen gemerkt,
  die Endliste mit gemerkten Mengen: 8,7 → 1,0 ms); jedes abgebaute Vorkommen plante neu (jetzt netto je Zone, `DRIFT`,
  die Skill-Stufe); `GatherMate2Cleared` gibt es nicht (jetzt `ConfigChanged` und `Cleanup`); nach einem neuen Plan
  erkannte die Seite die gefolgte Runde nicht mehr (jetzt `M.Same` über die Kennung); eine Vorschau beim Folgen zeigte
  nichts (jetzt geht sie vor); die Minikarte zeichnete eine neue Runde erst beim Bewegen; ein gescheiterter Plan ließ die Seite warten;
  Ausschalten ließ die Karten stehen; ohne Ticker lief eine Schleife im Kampf endlos; `MineOpens` mit `min` 0.
  Eine zweite Gegenprüfung der Korrekturen fand drei Fehler, alle behoben: Die Skill-Stufe kannte Forevers Schweres
  Thorium nicht (bei 300 fiel es weg; jetzt aus `byName`); `M.Same` hielt Runden anderer Länge vom selben Startpunkt für
  dieselbe (die Kennung nennt jetzt Tempo und Länge); eine Vorschau beim Folgen verdeckte die gefolgte Runde und zeigte
  deren Ziel auf fremden Stationen (jetzt „Karte“ auf der gefolgten Runde ohne Vorschau, eine Zeile zum Ausblenden, das
  Ziel nur auf der gefolgten). Dazu: „ohne Stelle von classic-db“ zählt nur die Stellen der Routen, der Tooltip nennt
  die Fertigkeit von jetzt, und jede Neuplanung auf Wunsch (Seite, Filter) zählt die neuen Vorkommen.
- **Tests:** `test_generate.py` 806 (Vorkommen und ihre Stellen in der Fixture, die Arten je Zelle, zwei Spawns ohne Pool
  an einer Stelle, ein Spawn zweier Arten, keine Mindest-Abbauvorgänge), `test_mining.lua` 188 (Abbauvorgänge, Wert,
  Stellen mehrerer Arten, Füllung und Arten aus Zelle, Nachbarzellen und Mittel, seltene Arten zurück, Dungeons, echte
  Füllungsdaten, Planer, Respawn-Grenze, Runde über die Zonengrenze, Häppchen und Kampf, Skill-Stufe, gemerkte Stellen,
  gescheiterter Plan, C_Timer, Schlüssel, Folgen, Vorschau, `Same`, GatherMate2-Nachrichten, Zeichnen auf Welt- und
  Minikarte, Zeit für 1 200 Punkte), `test_gold_page.lua` 351 (Ansicht Bergbau, Skill-Stufe im Tooltip, Start und Stopp,
  Karte, Vorschau beim Folgen, neue Vorkommen und Import, ohne GatherMate2, ohne Bergbau, alte Daten), `test_gold.lua` 375.

### 6.2 Offene Fragen an den Nutzer

*Beantwortet am 2026-12-05, siehe „Entscheidungen des Nutzers“ oben; die Fragen bleiben als Begründung stehen.*

1. **Welt-Drops pauschal oder je Item?**
   *Empfehlung: pauschal je Qualität mit Faktor aus dem eigenen Scan.* Folgen: pauschal 880 KB statt 2,2 MB, +1,4 MB
   statt +2,8 MB Speicher; ein seltener wertvoller Welt-Drop (ein blaues Schwert für 50 g) geht im Mittel seiner
   Qualität auf und steht nicht einzeln im Tooltip. Je Item: genauer bei solchen Ausreißern, aber jeder Welt-Drop
   bräuchte einen eigenen Scan-Preis, den man für die meisten grünen Items nie hat.
2. **Welcher Preiswert?**
   *Empfehlung: Median der Tagestiefs (14 Tage, ab 3 Tagen), sonst letzter Preis mit „unsicher“; netto nach
   Auktionshaus-Anteil; nie unter dem Händlerpreis.* Folgen: ruhig und robust gegen einen Ausreißertag, reagiert aber
   2–3 Tage verzögert auf Preisstürze. Alternative „letzter Preis“: aktueller, aber springt mit jedem Einzelangebot;
   „niedrigster der 14 Tage“: vorsichtig, unterschätzt oft.
3. **Elite standardmäßig an oder aus?**
   *Empfehlung: aus.* Folgen: Der Nutzer spielt allein; Elite brauchen meist eine Gruppe. „An“ zeigte im Prototyp nur
   einen Elite-Mob in den Top 15, mit grober Faktor-3-Schätzung.
4. **Einträge je Mob oder je Lager?**
   *Empfehlung: je Mob (wie im Prototyp), Lager später.* Folgen: je Mob ist mit den heutigen Lager-Daten machbar; in
   gemischten Lagern (Trolle verschiedener Arten nebeneinander) unterschätzt das Modell die Kills/h, weil es nur
   Spawns derselben Art zählt. Je Lager bräuchte eine neue Lager-Regel über Arten hinweg.
5. **Stufenfilter-Standard?**
   *Empfehlung: Spielerstufe −4 bis +3, Schalter „alle Stufen“.* Folgen: bei 42 zeigt der Guide 38–45; Mobs über
   +3 sind allein langsam (die Kampfzeit steigt) und meist nicht lohnend; der Schalter zeigt sie trotzdem.
6. **Kürschnern als Schalter?** (der Nutzer hat es vorerst ausgeschlossen)
   *Empfehlung: nicht jetzt, aber im Datenformat vorsehen.* Folgen: Tiere (Bären, Basilisken) sind ohne Leder
   unterschätzt; `skinning_loot_template` ist in der Momentaufnahme schon da, ein späteres Paket bräuchte rund
   +100 KB (nicht gemessen).
7. **Angeln aufnehmen?**
   *Empfehlung: ja, als letztes Paket (6), erst ohne Schwärme.* Folgen: wenig Daten, wenig Aufwand; ohne
   Auktionspreise für Fisch zeigt es nur kleine Werte.
8. **Grüne Items: Auktion oder Entzauberungswert?**
   *Empfehlung: nur Auktion (bzw. Händler).* Folgen: Ein Verzauberer könnte grüne Items höher bewerten
   (`Auction:GetDisenchantValue` gibt es schon); als späterer Schalter möglich, wenn der Nutzer Verzauberer ist.
9. **Angebotszahl im Vollscan speichern (Paket 4)?**
   *Empfehlung: erst nach Paket 3 entscheiden.* Folgen: ohne sie bleibt ein Rest-Risiko durch einzelne überteuerte
   Angebote (die Schutzstufen in 1.3 dämpfen es); mit ihr ändert sich das Speicherformat des Auktions-Moduls.

### 6.3 Risiken

1. **Drops auf Forever ≠ classic-db.** Die Chancen sind Classic-Werte (der Hinweis steht in jeder Datei). Wo Forever
   Drops geändert hat, lenkt die Rangliste falsch. Gegenmittel: MobInfo-Vergleich (*umgesetzt in Paket 5*: „Drops
   weichen ab“ in der Zeile, Details im Tooltip und auf der Kreaturenseite; für Münzen bei 2/3 der Kreaturen, für Items
   nur, wo eine verlässliche Chance da ist, 1.2), Hinweis im Tooltip.
2. **Items, die es auf Forever nicht gibt.** *Korrigiert (Paket 1, 2.2):* Die 4 447 Drop-Items, die in Forevers
   `ItemSparse` fehlen, stehen alle bis auf eines in Forevers Client-Tabelle `Item`: Forever hat sie nicht entfernt.
   Das eine (15754 Pattern: Warbear Woolies) zählt nicht (`overrides/gold.json`), und der Forever-Generator warnt bei
   jedem weiteren. Bleibt: Ob Forever Drop-*Chancen* geändert hat, zeigt erst der MobInfo-Vergleich (Risiko 1).
3. **Respawn und Spawns auf Forever.** classic-db-Respawns (meist 5 min) können auf Forever anders sein (dynamischer
   Respawn, andere Lager). Die Respawn-Grenze bestimmt im Prototyp bei 2 der Top 15 in A und 4 in B die Kills/h. Gegenmittel: die eigene
   Messung daneben (*umgesetzt in Paket 5*: „gemessen hier“ je Zone; der Tempo-Faktor ändert die Respawn-Grenze nicht).
4. **Ein Modell, das Spieler auf eine Stelle lenkt, die im Spiel anders ist.** Andere Spieler im Lager, Patrouillen,
   Mobs anderer Arten im Weg, Wege ohne Reittier: nichts davon steht in den Daten. Gegenmittel: Gruppen statt Plätze,
   „≈“ vor jedem Wert, Annahmen im Tooltip, „Classic-Werte; Forever kann abweichen“, seit Paket 5 das eigene Tempo
   (es enthält Wege, Patrouillen und Pausen) und die eigenen Sitzungen je Zone.
5. **Größe der Daten.** +0,9 MB (kompakt) bzw. +2,2 MB (je Item). Bei „je Item“ wächst der Speicher des Ordners um
   rund 40 %.
6. **Fraktion.** Die Einstufung ist die Standard-Reaktion der FactionTemplate-Tabelle; Ruf (Blutsegel, Dunkelmond,
   Holzschlundfeste) und PvP-Flaggen ändern sie im Spiel. Spielerseite (Wachen, Städte) fällt immer heraus.
7. **Preisqualität.** Kein Scan → nur Händlerpreise; alter Scan → alte Preise; ein einzelnes überteuertes Angebot
   (ohne Angebotszahl nicht erkennbar). Gegenmittel in 1.3, optional Paket 4.
8. **Zone und Karte.** Die Zone eines Lagers kommt im Spiel aus der Karten-API (wie heute auf der Welt-Seite); Forever
   hat Karten, die Classic nicht hat (Mount Hyjal, Zephras-Insel, Riverglades u. a. in `UiMap`). Ob classic-db-Spawns
   dort liegen und erreichbar sind, ist **offen**.
9. **Vorkommen auf Forever ≠ classic-db.** Wie oft eine Stelle gefüllt ist und wann ein Vorkommen wiederkommt, sind
   Classic-Werte; Forevers Server kann anders füllen (Paket 7). Die Punkte selbst kommen aus GatherMate2 und sind die
   echten; wo classic-db keine Stelle in der Nähe hat, gilt der Mittelwert. Auch welche Art eine Stelle trägt und wo die
   seltenen Arten stehen, die GatherMate2 nicht speichert, kommt aus classic-db. Gegenmittel: Gruppen statt Plätze, die
   Füllung im Tooltip, „Classic-Werte; WoW: Forever kann abweichen“.
