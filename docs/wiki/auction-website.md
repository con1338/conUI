# Auction website

conUI can keep each full scan of the auction house for a website of your own: a page where you look up prices, compare both auction houses and look back at older scans, also away from the game. conUI only keeps the scan in its saved file. Sending it on and showing it is the job of a small program on your PC and of the website itself, which are not part of conUI.

## Why a program on your PC

An addon can't make network requests or write files. The game writes conUI's saved file when you type `/reload`, log out or exit, and that file is the only way data leaves the game. So the way is:

1. You run a full scan at the auction house.
2. conUI keeps the scan as one text in the saved file and asks whether to reload now.
3. The game writes `WTF\Account\<account>\SavedVariables\EldoUI.lua`.
4. A program on your PC notices the new file, reads the scan from it and sends it to your website.

## In the game

1. Open the conUI settings, **Auction House**, and switch on **Save full scans for a website** (under *Crafting*, after the full scan line). It is off by default.
2. Click **Full scan** at an auctioneer (Shopping List, Sniper or AH Comparison tab). Reading a large scan takes a few seconds.
3. When the scan is read to the end, **Reload the UI?** asks for the reload that writes it. **Reload UI** writes it now; **Later** keeps it until your next reload, logout or exit. In combat, type `/reload` afterwards.

Scan both houses (your faction's and the neutral one in Booty Bay, Gadgetzan or Everlook) before you reload if you like: each house keeps its own newest scan, so one reload writes both.

- Only a whole scan is kept. A scan stopped half way (the auction house closed) saves its prices for conUI as always, but is not kept for the website: items it did not reach would look sold out.
- A newer scan of the same house replaces the older one in the file. The program on your PC keeps the history.
- Each house takes about 300 KB in the saved file. Switched off, the scans leave the file at your next logout.

## The format

The saved variable `EldoUIAuctionExport` holds one JSON text per auction house, under the house's key (the same key conUI's prices use, such as `Region-PvE - Neutral`):

```lua
EldoUIAuctionExport = {
["Region-PvE - Neutral"] = "{\"v\":1,\"house\":\"Region-PvE - Neutral\",\"kind\":\"Neutral\",...}",
}
```

The game writes the text as a Lua string: `\"` for a quote, `\\` for a backslash, `\n` for a line break; letters such as ä or ü stay as they are (UTF-8). Once read back, the text is JSON:

```json
{"v":1,"house":"Region-PvE - Neutral","kind":"Neutral","at":1796842371,"listings":48211,
 "items":[[2589,"Leinenstoff",1,40,312,9],[2592,"Wollstoff",1,95,180,6]]}
```

| Field | Meaning |
|---|---|
| `v` | The format's version, 1. |
| `house` | The auction house: the realm part and the house kind. |
| `kind` | `Alliance`, `Horde` or `Neutral`. |
| `at` | When the scan was read to the end, in Unix seconds. |
| `listings` | How many listings the scan read. |
| `items` | One row per item, sorted by item ID: item ID, name (`null` when nothing knew it: the scan names an item only when the game has seen it before, so conUI fills the gaps from the game's item cache and its loot data, asks the game for the rest and writes the names that arrive before the reload), quality (0 grey to 5 orange, or `null`), the lowest unit buyout in copper, the units listed and the number of listings. Every seller counts, you too. Listings with a bid only and caged battle pets are left out. |

No character name, account name or anything else about you is in the text.

## The other way: prices from the website

The same program can bring prices back: it fetches the server's latest scans of every auction house and writes them into the folder `EldoUI_MarketData`, which conUI reads at login or after `/reload`. See [Prices from the server](auction-market-data.md) for what conUI does with them and the file's format.
