# AH Comparison

WoW: Forever has two kinds of auction house: your faction's in the capitals (Alliance or Horde) and the neutral one in Gadgetzan, Booty Bay and Everlook. They have their own listings and their own prices. The **AH Comparison** tab of the Auction House module (short name *Compare*, after [Crafting Profit](crafting-profit.md)) puts the saved prices of both houses side by side and ranks what is cheaper at the house you stand at than it sells for at the other one, after that house's cut. For the rows that pay, one click hands them to the [Sniper](auction-sniper.md)'s buy list; the Sniper key then buys them, one press per step. What you buy comes by mail; you carry it to the other house yourself and sell it there with Quick Sell.

Nothing on this tab buys, posts or cancels anything. Its searches start only with your click while the auction house is open, and posting stays a click on Quick Sell.

## Is it possible?

Yes. conUI already keeps the prices of every auction house apart: each house has its own price list under the key *Realm - Alliance*, *Realm - Horde* or *Realm - Neutral* (the neutral house's list is shared by both factions of the realm). A full scan saves the lowest unit price of every item of the house where you scan it, and the usual price (the middle of up to 14 daily lows) grows from your searches and scans over the days. What the tab needs is one full scan in each house; from then on it can compare.

## In the game

1. **Scan both houses once.** At your faction's auctioneer click **Full scan** (on this tab, the Shopping List tab or the Sniper tab), then do the same at a neutral auctioneer, or the other way round. The game allows a full scan once every 15 minutes; the tab shows when the next one is possible. A usual price needs prices from at least 3 days, so scan on a few days.
2. Open the **AH Comparison** tab. The overview at the top shows both houses: how many items have a price, how old the newest price is and when the last full scan ran, then what to do next (*Scan once there*, *The prices there are older than 24 h*, *Click Check now*).
3. The ranking **Buy here, sell there** starts at once from the saved prices, marked *not current*: no buy list comes from saved prices.
4. Click **Check now**. The most promising items (40 to start) are searched once each, one after another, at most one every 2 seconds, while the auction house stays open; the same button cancels, and closing the auction house stops the check. A **full scan in this visit** works as well: its listings count as this visit's. Each item takes the newer of the two: its search in the check, or the full scan (an item the scan did not see has nothing listed). An item that neither read stays on saved prices.
5. Read the ranking: rows that pay come first, with the units to buy, the price per unit here, what a unit brings there after that house's cut, the profit per unit and in all, the margin, and the competition there (how many units others listed with the last price there). The sums are rounded to two coins (7g 83s, 39s 13c; from 100 gold on to the gold) so each fits its column. A row that does not pay says why. Hover a row for the exact sums and the selling side's data (how old the price there is, on how many days it had a price); hover a column header for what the column means.
6. Click rows that pay to **pick** them (optional). Click **Make buy list**: the picked rows, or every row that pays, go to the Sniper's buy list with the source *AH Comparison*. If the Sniper's session gold is too small, the tab says so and offers **Raise limit**.
7. Press the **Sniper key** (*Sniper: confirm, buy or scan*, Key Bindings > AddOns) or click **To the Sniper**: each press searches, buys or confirms one step. The Sniper buys only at or under each row's highest price (see below).
8. Take the mail, travel to the other house, open the tab there and pick **Sell here**. It lists what the Sniper bought from this tab's buy lists for this house, with the price it is planned to sell at and where the units are (bags, bank, mail). Select a row and click **Open in Quick Sell**: Quick Sell picks the item and checks its price. Post there with your own click. What Quick Sell posts at this house leaves the list by itself; **Remove** takes an entry off by hand.

**Buy there, sell here** shows the other direction, from the saved prices of both houses only: what to buy at the other house on your next visit there. It never makes a buy list.

## How the sums work

**Buying here** costs the listings that are there now, row by row from the cheapest, never an average. Only what the Sniper can buy counts: other sellers' units (in a commodity listing that also holds units of yours, only theirs) and item auctions of one unit. An item auction of several units (a stack) is never bought, but it counts as competition.

**Selling there** is counted carefully: the lower of the last lowest price there after Quick Sell's undercut and the usual price there, less that house's cut: 5 % at a faction house, 15 % at the neutral one. Which way pays follows from these sums; nothing prefers a house. Because the neutral house keeps 15 %, buying at the neutral house and selling at your faction's is the way that pays more often, but a large enough gap pays the other way too.

**The deposit there** comes back when the item sells, so the profit does not take it off. It is the risk of a round without a sale and is shown in the row's tooltip, with a warning when one such round eats half the profit per unit or more. It is counted with the share of the vendor price conUI learned at that kind of house (faction or neutral) for Quick Sell's duration, or the estimate (see [Crafting Profit](crafting-profit.md)).

**The highest price** (*maxUnit*) of a row is the highest unit price at which both thresholds still hold. The buy list orders each item at most at that price, so the Sniper never pays more, even when the listings changed since the check.

Worked example: 30 units at 1 gold each at the neutral house; at the Horde house the lowest price is 1g 60s and the usual price 1g 50s, Quick Sell undercuts by 1 copper. The sale counts at 1g 50s (lower than 1g 59s 99c), 1g 42s 50c after the 5 % cut. With 20 % margin and 20 silver per unit the highest price is 1g 18s 75c (profit 23s 75c = 20 % of 1g 18s 75c). All 30 units at 1 gold lie under it: profit 42s 50c each, 12g 75s for 30, margin 42.5 % (with *Most units per item* at 30; at the 20 to start, 20 units and 8g 50s).

**A row pays** when it reaches both thresholds and its data is sure. Otherwise it shows its reason, and no buy list takes it:

- *no profit*, *margin under 20 %*, *under 20s each*: the cheapest unit here misses the thresholds.
- *nothing listed to buy*: nothing here that the Sniper can buy.
- *not checked*: not searched in this check (or its search failed twice), or not in this visit's full scan: the saved lowest price stands in.
- *prices there too old*: the other house's price is older than *Oldest prices of the other house* (24 hours to start).
- *no usual price there*: fewer than 3 days of prices there.
- *weapon or armor: variants*: conUI keeps one price for every suffix and level of a weapon or armor, so its price there is not sure.
- *no sale price*: no price there at all.

The last two of the reasons about the data can be let through with *Also without a sure sale price* (off to start); unchecked rows and old prices never.

**No buy list** while a check runs, while the ranking is counted again, from saved prices only, from a ranking of an earlier visit, after the auction house closed, or when the options changed since the ranking was counted (on the options page or with another profile; the tab then counts it again): the ranking carries that flag itself, and *Make buy list* stays grey.

**The buy list holds only at this house in this visit.** When the auction window closes it ends, and a line in chat says how much of it was bought (*AH Comparison buy list ended: 12 of 20 bought.*). The Sniper never searches or buys it at another house or in a later visit: at the house you sell at, a listing under the buy list's price would only mean that the market there has dropped.

**Most units per item counts what was bought in this visit.** A second *Make buy list* from the same ranking asks only for the rest (12 bought of 20: 8 more).

## Options

On the Auction House options page, under *AH Comparison*:

- **Least margin (comparison)**, 20 % to start: the profit is at least this share of what a unit costs here.
- **Least profit per unit (comparison)**, 20 silver to start.
- **Most units per item**, 20 to start.
- **Most gold per buy list**, 100 gold to start, each unit counted at its highest price. A row that does not fit whole gets fewer units or stays out; the status line says how many.
- **Oldest prices of the other house**, 24 hours to start.
- **Also without a sure sale price**, off to start.
- **Items per check**, 40 to start.
- **Comparison check interval**, 2 seconds to start (never less).

The first six can also be set on the tab: the *Thresholds* button opens a panel with them (*Most units per item* is labeled *Most units per item for the Sniper* there: how many units of an item *Make buy list* hands the Sniper at most). Save or Enter keeps them, and the ranking is counted again; a buy list made before keeps its units until you click *Make buy list* again. Cancel or Esc closes the panel without a change. Ctrl-click on *Thresholds* opens this options page, for the last two. The line next to the button shows the current values (shorter when the window leaves too little room), and the button's tooltip lists them all.

## Saved data

- `EldoUIDB.auction.prices[house][item].n`: other sellers' units listed with the last price (from a full scan or a search of the item), the competition column. A price saved without it (a search in the game's Buy tab) clears it, so it always belongs to the price's time. It is packed with the other house's prices. For a synthetic full scan of 50,000 listings (11,583 items) it adds about 157 KB to the plain list (1,280 → 1,437 KB with one day of lows) and about 17 KB to a packed house (223 → 240 KB); with 14 days of lows 4,353 → 4,509 KB plain and 1,062 → 1,085 KB packed.
- `EldoUIDB.auction.arbitrage.bought[character]`: what the Sniper bought from this tab's buy lists, for each character (another character has other bags, and its posts don't take your entries off): `{ i = item, q = units, s = what they cost in all, c = price per unit in copper, f = house bought at, to = house to sell at, t = time }`, one entry per item and route. A purchase that fails after all takes its own units and copper off; a post takes units at the average price. The list of the first version, one for the whole account, goes to the first character that opens the tab.
- A full scan's listings of the items with a price at the other house stay in memory for the visit only (at most two numbers per listing) and are gone when the auction house closes.

## What it cannot know

- How much really sells at the other house: every profit is an estimate. The competition column helps.
- Prices move while you travel. The sale price uses the lower of the last price and the usual price, and the buy list's highest price keeps the margin at the time of the check.
- Your bags and bank of other characters: the Sell here list shows this character's units only.
