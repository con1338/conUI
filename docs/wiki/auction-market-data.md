# Prices from the server

conUI can take its auction prices from a price server instead of only from your own searches and scans: the server scans every auction house each hour, a program on your PC writes the latest prices into the folder `EldoUI_MarketData`, and conUI reads them when you log in or type `/reload`. Usual prices, the tooltip, Quick Sell, [Crafting Profit](crafting-profit.md), [AH Comparison](ah-comparison.md), disenchant values, the gold farm guide and the [Sniper](auction-sniper.md) all see them. The Sniper then mostly checks in the game whether a cheap listing is still there; buying stays one click or key press of yours, as always.

The website and the program on your PC are not part of conUI. This page describes what conUI does with the data and the file format both sides keep to.

## Why a file and a reload

An addon can't read files or the internet while the game runs, and on WoW: Forever an addon can't reload the UI by itself. The game reads an addon's files when the addon loads. So the way is:

1. The price server scans the auction houses (every hour).
2. A program on your PC fetches the prices from the server (about once an hour) and writes `Interface\AddOns\EldoUI_MarketData\Data.lua`.
3. conUI loads `EldoUI_MarketData` at your next login or `/reload` and reads the file.

Prices from the server are therefore one to two hours old, plus the time since your last reload. conUI shows how old they are (below).

## In the game

- **Auction House > Prices from the server** in the conUI settings is on by default. Off, only your own prices count, as before (the memory the data take is freed at the next reload).
- The line under it says what conUI found: each auction house with its number of items and when the server scanned it, or why there is nothing (no file yet, the folder is missing or switched off in the addon list, a format this conUI doesn't read).
- The tooltip's auction price says where it comes from: *(server, 2 h ago)* for a price from the server's scan, in orange once the data are older than 3 hours; *(seen today)* for one of your own.
- The Sniper tab shows *Server data: as of 21:37 (2 h ago)* at the bottom right, in orange once older than 3 hours.

### Your own prices stay yours

- A price you saw yourself (a search, the Buy tab, a full scan) after the server's scan wins. A server price never replaces a newer one of yours.
- For each day, the lower of your daily low and the server's counts towards the usual price.
- Nothing of the server's is saved: conUI's saved file holds only what your own searches and scans bring, the same as without the server.
- The server knows items by their item ID. Weapons and armor with a random suffix (*of the Bear*) share one price for every suffix and level, as conUI's own prices always did. Caged battle pets are kept by their species in conUI and never get a price from the server.

### The Sniper with server data

- **Search order:** items the server's last scan listed at or under their limit are searched first. The others still get one search in four: the server's prices are an hour or more old, and a cheap listing may have come since. Without server data for the house the Sniper searches round its list as before.
- **Server bargains** (button next to *Hits*): items the server's last scan has at or under a share of their usual price (70 % to start), with enough daily lows (5 days to start) and a usual unit price of at least 2 gold, so small change stays off the list. The best savings come first; a price of your own seen since the server's scan that is no longer a bargain takes the item off. A click puts an item on the Sniper (with your starting limit, Snipe on) and searches it once if the throttle allows; right-click edits its limit first. Buying happens after that search in the game, with a click or the Sniper key, as always. The three thresholds are under *Prices from the server* in the settings.

Nothing else changes: every purchase, confirmation and post is one click or key press of yours, and searches keep the game's throttle and the Sniper's interval.

## How long loading takes

The file of three auction houses with about 7,500 items each and 14 days of daily lows is about 1.6 MB. In Lua 5.1 (the game's language) it loads in under 10 ms and takes under 2 MB of memory; conUI loads it when the Auction House module starts, which at login is still in the loading screen. An auction house's line index is made the first time a price of it is asked for (a few milliseconds); the bargain list is read 250 items per frame. Measured offline with `tools/marketdata/test_market_data.lua`.

## The file format (version 1)

This is the contract between conUI and the program that writes the file. `EldoUI_MarketData/Data.lua` sets one global table:

```lua
-- EldoUI_MarketData 1 <etag>
EldoUI_MarketData = {
	version = 1,
	made = 1765400520,
	days = 14,
	houses = {
		{ key = "Region-PvE - Alliance", at = 1765400400, day = 20432, items = 7512, data = [[
2589,120,500,12,110,130,,125
2772,,,,,900,950
14047,30000,4,2,29000,40000,42000,41000,40000,39000
]] },
		{ key = "Region-PvE - Horde", ... },
		{ key = "Region-PvE - Neutral", ... },
	},
}
-- end
```

| Field | Meaning |
|---|---|
| `version` | The format, 1. conUI reads only the versions it knows and otherwise says so in the settings. |
| `made` | When the server rendered the file, Unix seconds. |
| `days` | How many daily lows a line can have (14: conUI's usual price is the middle of the daily lows of the last 14 days, from at least 3 of them). |
| `houses[].key` | The auction house in conUI's key: `<realm> - <Alliance\|Horde\|Neutral>`, such as `Region-PvE - Horde` (the same key conUI's own prices and the [website export](auction-website.md) use). |
| `houses[].at` | When the server's last scan of this house ran, Unix seconds. |
| `houses[].day` | The UTC day of the first daily low on each line: `floor(unix seconds / 86400)`, normally the day of `at`. |
| `houses[].items` | The number of lines (a check only). |
| `houses[].data` | One long string, one line per item, each line ending in a line break. Only the characters `0-9`, `,` and the line break. |

A line is `id,price,units,offers,d0,d1,...,d13`:

| Position | Meaning |
|---|---|
| `id` | The item ID. Caged battle pets (item 82800) are left out or ignored. |
| `price` | The lowest unit buyout in copper in the house's last scan. Empty when the item was not listed in that scan. |
| `units` | The units listed in that scan, every seller and every price. Empty with an empty price. |
| `offers` | The number of listings in that scan. Empty with an empty price. |
| `d0`…`d13` | The lowest unit buyout in copper of each UTC day: `d0` is day `day`, `d1` the day before, and so on. Empty for a day without one; empty fields at the end may be left out. |

Why strings: a Lua table with hundreds of thousands of numbers in one file breaks Lua 5.1's limit of constants per function (and the "function or expression too complex" limit). A few long strings load fast, and conUI cuts them itself.

Rules for the program that writes the file:

- Write the whole file to a temporary file in the same folder and then replace `Data.lua`, so the game never reads half a file.
- Write only into an existing `Interface\AddOns\EldoUI_MarketData` folder (conUI ships it); don't create it.
- The first line starts with `-- EldoUI_MarketData 1`; the file ends with the line `-- end`. The placeholder conUI ships has `-- EldoUI_MarketData 1 placeholder` as its first line and no houses. When a conUI update brings the placeholder back, write the file again.
- No names, account or character data are needed or wanted in the file.

How conUI reads a line: `price`, `units`, `offers` and the time `at` become the item's last price; without a price in the last scan, the newest daily low stands in, dated to the start of its day. The daily lows join the item's own daily lows (the lower one of each day). Days older than 14 days before today don't count, so old data count fewer days.

## For developers

- `EldoUI/Modules/MarketData.lua` reads the file (`E.MarketData`: `Load`, `Record(market, itemID)`, `Lowest`, `Keys`, `Bargains`, `Merge`).
- The Auction module puts a read-only layer in front of its saved prices (`M.PriceView(market)`, `M.PriceKeys(market)`); the public calls `GetPrice`, `GetPriceInfo`, `GetUsualPrice` and `HasPrices` go through it. Writing (`SavePrice`, packing other houses) never sees server data.
- Tests: `lua5.1 tools/marketdata/test_market_data.lua [Data.lua ...]` (format, merge, bargains, a full-size sample or a real file), `lua5.1 tools/harness/load_eldoui.lua --extra tools/marketdata/auction_smoke.lua` (the module with server data), and the search order in `tools/auction/test_sniper.lua`. `python3 tools/marketdata/make_sample.py OUT.lua` writes a made-up file of realistic size.
