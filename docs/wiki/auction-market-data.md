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
- **Pattern** rows in an item's tooltip: when the price server has looked back at its scans for patterns, the ones it rates strong or medium show for the auction house you are at, such as *buy on Tuesday, sell on Saturday · rated strong · on average 1g 27s profit per unit*. They are hints from the past only: nothing is bought, sold or posted by them, and a pattern can end. They show for 14 days after the server's look; *Pattern hints in the tooltip* under Prices from the server turns them off. See [Pattern hints](#pattern-hints-optional) below.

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

### Byte-exact rules

Everything a writer needs to make the file without knowing conUI. A file that follows them byte for byte is what `tools/marketdata/make_sample.py` writes and what the tests read.

**Encoding and lines.** ASCII only (so also valid UTF-8, no byte order mark). Line ends are a single LF (`\n`), also after the last line. (Lua would read CRLF too, but write LF.)

**Layout**, line by line, with one tab per indent level:

```
-- EldoUI_MarketData 1 <etag>
EldoUI_MarketData = {
<TAB>version = 1,
<TAB>made = <made>,
<TAB>days = 14,
<TAB>houses = {
<TAB><TAB>{ key = "<key>", at = <at>, day = <day>, items = <count>, data = [[
<line>
<line>
]] },
<TAB><TAB>{ key = ... (the next house, same form) ... ]] },
<TAB>},
}
-- end
```

- Line 1: `-- EldoUI_MarketData 1 ` and then a tag of the writer's choice made of `A-Z a-z 0-9 . _ -` only (the server's ETag without quotes, or `sample-1`). The placeholder's tag is `placeholder`. conUI does not read line 1 or the last line; they are for the program that writes the file (which file is there, was it written to the end).
- One global, `EldoUI_MarketData`, and nothing else in the file besides comments.
- `data = [[` is followed directly by a line break: Lua drops that first line break, so the string starts with the first item line. After the last item line (with its LF) comes `]] },` at the start of a line. A house without items has `data = [[` + LF + `]] },`.
- No `]]` can appear inside: the string holds only `0-9`, `,` and LF. No escaping is needed or allowed, and no other long-bracket level (`[==[`) is used.
- The houses come in the order of their key (byte order). Each key at most once.

**Numbers.** Decimal integers, no sign, no leading zeros (except `0` itself, which no field should need), no decimal point, no exponent, no thousands separator. Prices are copper per unit (1 gold = 10000 copper). Times are Unix seconds (UTC). `day` is `floor(at / 86400)`.

**One string per house.** No splitting into several strings: a Lua 5.1 string has no practical length limit, and a house with 7,500 items is about 560 KB.

**Item lines.** `id,price,units,offers,d0,d1,...,d13`, sorted by `id` ascending, each `id` at most once:

- Not listed in the last scan: `price`, `units` and `offers` are empty, so the line starts `id,,,` and goes on with the daily lows.
- A missing daily low is an empty field (`120,,125`). Empty fields at the end are left out: a line ends with its last daily low (or with `offers`, or with `,,,` when neither is there).
- At most 14 daily lows (`days = 14`); more are ignored.
- `d0` is the lowest price of day `day`, including the last scan. An item with neither a price in the last scan nor a daily low in the 14 days is left out.
- Item 82800 (caged battle pets) is left out: its price would mix every pet species.
- No names and no quality: conUI takes names from the game, in the player's language.

**Limits** (what conUI expects, not what it enforces): at most 16 houses, at most 50,000 lines per house, at most 200 characters per line, prices at most 10^11 copper. A typical file is 1.6 MB for 3 houses of 7,500 items.

**What conUI does with a file that doesn't fit:**

| File | conUI |
|---|---|
| The placeholder, or `houses = {}` | Status *No server prices yet*; only your own prices count. |
| `version` other than 1 (a number) | Status *a format this EldoUI doesn't read*; nothing of it is used. |
| No `EldoUI_MarketData` table, no `version`, or a Lua syntax error (half a file) | Status *can't be read*; nothing is used. A syntax error is also reported by the game's error display when the addon loads. |
| A house without a string `key` of the form `<realm> - <kind>`, or without whole numbers `at` and `day`, or without a string `data` | That house is left out; the others are used. |
| A line that doesn't start with digits | Ignored. A field that isn't a number counts as empty. |
| The folder `EldoUI_MarketData` missing or switched off in the addon list | Status says so; only your own prices count. |

**Example** with two houses and three items (`tools/marketdata/fixtures/example.lua`):

```lua
-- EldoUI_MarketData 1 example
EldoUI_MarketData = {
	version = 1,
	made = 1765400520,
	days = 14,
	houses = {
		{ key = "Region-PvE - Horde", at = 1765400400, day = 20432, items = 3, data = [[
2589,120,500,12,110,130,,125
2772,,,,,900,950
14047,30000,4,2,29000,40000,42000,41000,40000,39000
]] },
		{ key = "Region-PvE - Neutral", at = 1765396800, day = 20432, items = 1, data = [[
2589,150,40,2,150,160,155
]] },
	},
}
-- end
```

Read: in the Horde house, Linen Cloth (2589) was listed at 120 copper each, 500 units in 12 listings, at 1765400400 (10.12.2025, 21:00 UTC). Its daily lows were 110 copper today (day 20432), 130 yesterday, none the day before, 125 three days ago. Wool Cloth (2772) was not listed in the last scan; its lows were 900 yesterday and 950 the day before.

**A `day` other than today.** conUI keeps every daily low under its own UTC day (`day - K`), so the file's days line up with conUI's own whatever day the file is from, and the 14 days count back from conUI's today:

- A file from yesterday or the day before (the uploader didn't run, or just after midnight UTC): its days count where they are; of older data only the days within the last 14 count.
- A file ahead of the PC's clock (one clock is wrong): a daily low of a day after today is kept but counts for the usual price only once that day comes. A scan time `at` more than 5 minutes after the PC's clock doesn't count as newer than your own price: your own last price keeps its place, and the server's takes over once the clock passes `at` (or as the only price, if you have none). The tooltip then says *(server, ahead of your clock)* and the Sniper tab *Server data: as of … (ahead of your clock)*, both in orange.

How conUI reads a line: `price`, `units`, `offers` and the time `at` become the item's last price; without a price in the last scan, the newest daily low stands in, dated to the start of its day. The daily lows join the item's own daily lows (the lower one of each day). Days older than 14 days before today don't count, so old data count fewer days.

### Pattern hints (optional)

A writer may add a `hints` table after `houses`: the patterns a price server found in its own scans, for the tooltip's **Pattern** rows. It is part of format 1 and optional: a file without it is read as before, and a conUI without hints ignores it (it reads only the fields it knows). Only numbers, no text: conUI writes the words itself, in the player's language.

```
<TAB>},
<TAB>hints = {
<TAB><TAB>{ key = "<key>", run = <run>, data = [[
<hint line>
]] },
<TAB><TAB>{ key = ... (the next house, same form) ... ]] },
<TAB>},
}
-- end
```

- It stands between the houses' closing `<TAB>},` and the file's `}`, at most once. Without hints for any house the block is left out (a block without entries is not written).
- `key`: a house of this file (same form and byte order as in `houses`), each at most once; a house without hints has no entry. `run`: when the server looked for the patterns, Unix seconds. conUI shows a house's hints for 14 days after `run`.
- `data`: one line per hint, `id,kind,a,b,verdict,profit`, each ending in LF, the same rules for numbers as above (here `0` is a real value: hour 0). Sorted by `id`, `kind`, `a`, `b` ascending; the same four at most once. An item can have several lines.

| Field | Meaning |
|---|---|
| `id` | The item ID (never 82800). |
| `kind` | 1 weekday, 2 hour, 3 houses, 4 dip, 5 demand (below). |
| `a`, `b` | Depend on `kind`. |
| `verdict` | 1 strong, 2 medium. Weaker patterns are not written. |
| `profit` | The mean profit per unit in copper after the house's cut when the server played the pattern through its past days. Empty when it has none (or none above 0). |

| `kind` | `a` | `b` | The row reads |
|---|---|---|---|
| 1 weekday | the day to buy, 1 Monday … 7 Sunday | the day to sell | *buy on Tuesday, sell on Saturday* |
| 2 hour | the hour to buy, 0–23 | the hour to sell, 0–23 | *buy around 5:00, sell around 20:00 (Berlin time)* |
| 3 houses | the house to sell in: 1 Alliance, 2 Horde, 3 neutral | the share of the days it held, 0–100 | *buy here, sell in the neutral auction house (85 % of the days)* |
| 4 dip | buy under this % of the usual price, 1–99 | sell this many hours later, 1–168 | *buy under 70 % of the usual price, sell 24 h later* |
| 5 demand | the first hour of the four with the most sales, 0–23 | the end of them, 0–24 | *most sales between 18:00 and 22:00 (Berlin time)* |

Days and hours are Berlin time (the server time of the EU realms). A hint of kind 3 stands under the house to buy in. Each row ends with the verdict and, with a `profit`, *on average 1g 27s profit per unit*.

What conUI does with hints that don't fit: a line with another number of fields, a `kind` other than 1–5, an `a` or `b` out of its range, a `verdict` other than 1 or 2, or item 82800 is left out; an entry without a string `key` of a house in this file or without a whole number `run` is left out; at most 500 lines a house count. None of it changes the status or the prices.

**Example** (`tools/marketdata/fixtures/hints.lua`, written by the price server's renderer), after its houses:

```lua
	hints = {
		{ key = "Mal'Ganis.EU - Alliance", run = 1796890000, data = [[
1,1,2,6,1,12737
1,5,18,22,2,
4711,2,5,20,1,5811
19019,3,3,100,1,8478
]] },
		{ key = "Region-PvE - Neutral", run = 1796890000, data = [[
2589,4,70,24,2,17952
]] },
	},
}
-- end
```

Read: in the Alliance house of Mal'Ganis, item 1 was cheapest on Tuesdays and dearest on Saturdays (strong, 1g 27s 37c a unit on average), and sold most between 18:00 and 22:00 (medium). Item 19019 bought there sold for more in the neutral house on all days (strong). In the neutral house, Linen Cloth bought under 70 % of its usual price sold 24 hours later for 1g 79s 52c more a unit on average (medium).

## For developers

- `EldoUI/Modules/MarketData.lua` reads the file (`E.MarketData`: `Load`, `Record(market, itemID)`, `Lowest`, `Keys`, `Bargains`, `Merge`, `Hints(market, itemID)`, `HintsRun(market)`).
- The tooltip's Pattern rows come from `M.Server.Hints(itemID)` and `M.Server.HintText(hint)` in the Auction module.
- The Auction module puts a read-only layer in front of its saved prices (`M.PriceView(market)`, `M.PriceKeys(market)`); the public calls `GetPrice`, `GetPriceInfo`, `GetUsualPrice` and `HasPrices` go through it. Writing (`SavePrice`, packing other houses) never sees server data.
- Tests: `lua5.1 tools/marketdata/test_market_data.lua [Data.lua ...]` (format, merge, bargains, a full-size sample or a real file), `lua5.1 tools/harness/load_eldoui.lua --extra tools/marketdata/auction_smoke.lua` (the module with server data), and the search order in `tools/auction/test_sniper.lua`. `python3 tools/marketdata/make_sample.py OUT.lua` writes a made-up file of realistic size.
