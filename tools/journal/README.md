# Journal-Meldungen

Spieler melden neue oder geänderte Forever-Inhalte (Quests, Dungeons, Zonenstufen, Rares) aus dem Spiel: Journal →
My Adventure → **Report new content** erzeugt einen `!EUJD1!`-Block, den sie in das Formular
[Journal data](../../.github/ISSUE_TEMPLATE/journal-data.yml) einfügen. Der Link im Spiel
(`LG.JOURNAL_DATA_ISSUE_URL` in `EldoUI/Modules/LootGuide/Quests.lua`) führt zu conUIs Formular, nicht mehr zu
EldoUIs.

```sh
python3 tools/journal/journal_intake.py meldung.txt     # Block oder Issue-Text aus einer Datei lesen
python3 tools/journal/test_journal_intake.py            # Tests, ohne Netz (braucht lua5.1)
```

## Der Bot

`.github/workflows/journal.yml` läuft, wenn ein Issue mit dem Label `journal-data` oder mit einem `!EUJD1!`-Block
geöffnet oder bearbeitet wird. `journal_intake.py` liest den Block selbst, ohne etwas daraus auszuführen:

- Base64, dann rohes Deflate (höchstens 1 MiB entpackt, wie `MAX_STRING` in `EldoUI/Core/Share.lua`), dann das
  Format des Addon-Serialisierers (`s<Länge in Bytes>:<Text>`, `n<Zahl>;`, `T`, `F`, `{…}`, höchstens 20 Ebenen).
- Er antwortet mit **einem** Kommentar (Englisch, für die Spieler) und aktualisiert ihn, wenn das Issue bearbeitet
  wird: was im Block steht, welche Quests, Rares und Dungeons conUIs Daten noch nicht kennen, und die Daten als JSON.
- Fehlt der Block oder ist er kaputt, sagt der Kommentar, was zu tun ist, und das Issue bekommt `needs-info`. Das
  Label verschwindet, sobald der Block lesbar ist; die Labels liest der Bot dafür frisch vom Issue, nicht aus dem
  Event. „Quest gone“ braucht keinen Block, nur Quest-IDs.
- Er bearbeitet nur seinen eigenen Kommentar (Marker und Absender `github-actions[bot]`). Ein Block mit Daten, die
  das Addon nie schreibt, bekommt eine Antwort wie ein kaputter Block, statt den Lauf abbrechen zu lassen.
- Nennt ein Freitextfeld Wowhead, nimmt der Bot nichts an (das Häkchen im Formular zählt nicht).
- Texte aus dem Block stehen in `Code`, `@` erwähnt niemanden, `|`, `` ` ``, `<` und `>` werden ersetzt.

Der Test lässt einen Block vom echten Serialisierer aus `Core/Share.lua` (mit lua5.1) erzeugen und liest ihn
zurück. Ändert EldoUI das Format, fällt das dort auf.

## Grenzen

- Aus einer Meldung werden noch keine Daten. Das bleibt Handarbeit, bis die Daten-Generatoren nachgebaut sind
  (Stufe 2). Das JSON im Kommentar ist dafür gedacht.
- conUIs Journal-Daten bauen weiter auf EldoUIs auf. Deshalb bittet der Kommentar, denselben Block auch in
  [EldoUIs Formular](https://github.com/Eldodeldo/EldoUI/issues/new?template=journal-data.yml) einzufügen.
