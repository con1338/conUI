# Auction House Sniper

The Sniper is a tab of the Auction House module, next to Shopping List, Quick Sell and Cancel Undercut. It watches items you choose, searches them while you have it running, and lists what is up for sale under each item's price limit. You buy a hit with one click or one key press per step, and it offers to post what you bought again when that still pays.

It is **half automatic on purpose**. The game only lets a purchase, a confirmation or a post happen from a click or a key press of the player, so the Sniper never buys, confirms or posts by itself, and it queues nothing. Only its searches run on their own, and only while you have started it and the auction house is open.

## Getting started

1. Talk to an auctioneer and open the **Sniper** tab at the bottom of the auction window (turn on *Let conUI change this* for the auction house under Blizzard UI if conUI's tabs are missing).
2. Type at least 3 letters of an item's name in the box next to **Start sniper** (for example *Mage*) and pick it from the suggestions with the arrow keys and Enter or a click, or drop an item from your bags on the box. The suggestions come from what conUI already knows: your saved prices, the watch list, your recipes and their materials, your bags, and on an English client the loot data's names; names that start with the text come first. Nothing is asked of the auction house while you type, so an item conUI has never seen is not suggested: search it once in the Shopping List, or drop it. The editor opens with a limit of 80 % of the item's usual price. Pick **Fixed price** instead if you want a set price. Optionally set **Most units** and **Most gold for this item**, keep **Snipe this item** ticked and click **Save**.
3. Under Key Bindings > AddOns, give **Sniper: confirm, buy or scan** a key. That one key scans and buys (see [The Sniper key](#the-sniper-key)); the large button at the bottom of the tab does the same and always says what the next press will do.
4. Either press the key again and again (each press with nothing to buy searches the next item), or click **Start sniper** to have the items searched in the background while you do other things in the auction house.
5. When something is listed under the limit, you hear a sound, the Buy button flashes and the hit shows in the **Hits** list (and in chat or as a toast, as set under *Auction watch alerts*). The button now reads *Buy: 20 × Mageweave Cloth for …*.
6. Press the key. An item is bought at once. For a commodity such as Mageweave Cloth the auction house first sends its price, and the button reads *Confirm: …*; press again to confirm. If the price went up in between, the purchase is canceled instead.
7. After a purchase a line offers **Post for …**: one click posts the item once, at Quick Sell's price rules and duration. It only shows while the sale pays after the house's cut and the deposit.
8. Click **Stop sniper** when you are done, or just close the auction house.

## The Sniper key

*Sniper: confirm, buy or scan* (Key Bindings > AddOns) and the large button at the bottom of the tab do exactly one thing per press, picked in this order:

1. **Confirm**: a commodity's price came back from the auction house and is still within the limit and your limits. The price and limits are checked once more, then the purchase is confirmed; otherwise it is canceled.
2. **Buy**: the best hit (the lowest price against its limit) is bought, or for a commodity its price is asked for.
3. **Scan**: the next item is searched, if the throttle allows it (the game's throttle, no search on its way, at least 2 seconds since the last search). If it does not, the press does nothing and the button says *Scan (waiting for the throttle)*.

While a price or a purchase is on its way, a press does nothing. A press never does two things, and nothing repeats while you hold the key.

**Lock for new hits** (options page, 0.5 seconds to start, 0 turns it off): a hit that is new, or would buy something else than a moment before, can only be bought after this time. A press in that time does nothing — it is not taken as a scan either — so a press meant as a scan never buys what turned up just then. The button shows the hit, greyed, until it can be bought.

The **Buy** button on a row of the Hits list buys that hit (after the same lock).

## Taking items off

- **A watched item**: right-click it for **Take out of the Sniper** (Snipe off; its target price stays on the watch list), **Edit the limit** or **Delete from the watch list**. The **x** on its row deletes it from the watch list.
- **A buy list order**: the **x** on its row or **Remove from the buy list** in its right-click menu takes it off the list. **Buy at a vendor** in the same menu also marks the item for the [Crafting Profit](crafting-profit.md) tab, so it does not come back on a buy list.
- **Clear buy list** (next to *Hits*, shown while a buy list is there) takes every order off.

Each of these is one click that buys nothing. The item's hit goes with it. A price the auction house is still checking for it, or one that waits for your confirming press, is canceled; a purchase already sent runs to its end and is counted.

## Limits

- **Price limit** per item: a fixed price, or a percentage (1 to 100) of the item's usual price. The usual price is the middle of the daily lows of your searches and scans; it needs prices from at least 3 days. Until then a percentage limit has no price, and the item is not searched.
- **Most units** and **Most gold for this item**: what the Sniper may buy of the item. Empty means no limit of its own.
- **Sniper gold per session** (options page, 100 gold to start): what the Sniper spends in all.
- The gold you carry.

The item's and the session's spending count from your log-in until you click **Reset limits** or reload. Every limit is checked when a hit is found, again at the first press and once more when you confirm a commodity. A hit that a limit stops shows *Limit* and cannot be bought.

For a commodity the Sniper takes the cheapest units, row by row, the way the auction house sells them, as many as the limits allow. Listings of your own never count. For other items it takes the one auction with the lowest price per unit whose buyout fits.

## Searching

- One search at a time, at most one every **Sniper search interval** seconds (5 to start, at least 2; the game allows 100 searches a minute).
- Each search also waits for the game's auction house throttle, and a search of your own (Quick Sell's price check, Cancel Undercut's scan) always goes first.
- The Sniper stops when you click Stop, when the auction house closes, or when the module is switched off. It does not start again by itself.
- With [prices from the server](auction-market-data.md) for this auction house, items the server's last scan listed at or under their limit are searched first; the others get one search in four, since the server's prices are an hour or more old. A watched item's tooltip in the list shows the server's last price. Without server data the Sniper searches round its list.

## Server bargains

With [prices from the server](auction-market-data.md), **Server bargains** next to *Hits* switches the list to items the server's last scan of this house shows well under their usual price: at most 70 % of it, with at least 5 daily lows and a usual unit price of at least 2 gold (Auction House settings, *Prices from the server*). The biggest savings per unit come first. A click on one puts it on the Sniper with your starting limit, Snipe on, and searches it once if the throttle allows; a right-click opens its limit editor. You buy only after that search in the game, with a click or the Sniper key, one press per step, as for every hit. **Hits** switches back. The age of the server's data shows at the bottom right of the tab, in orange once it is older than 3 hours.

## Full scan from the Sniper tab

The **Full scan** button at the top right of the Sniper tab (next to *Reset limits*) is the same button as on the Shopping List and AH Comparison tabs: one click asks the auction house once for every listing and saves the lowest price of each item. It is not the Sniper's own *scan* (the key *Sniper: confirm, buy or scan*), which searches only your watched items.

- The game allows one full scan every 15 minutes. While that lasts the button says *Full scan (12 min)*; a click then only says when it is possible again. The minutes follow while the auction window is open.
- While a full scan is asked for or read, the buttons are grey, and the Sniper (and the profit checks) wait with their searches until it is done.
- A full scan does not start while a Sniper purchase step is open: a price that waits for your confirming press, or a purchase that waits for the auction house's answer. The status line says so; buy or cancel first, then click again. This is checked again when the game's throttle lets the scan go.
- While a full scan waits for its answer, a press of the Sniper key starts no new price quote or purchase (*Full scan under way*); once the answer is being read, buying goes on.
- A full scan that gets no answer, or cannot be sent because the auction house stays busy, ends 2 minutes after the click, so nothing waits for it any longer.
- When the scan is done on the Sniper tab, the status line says that the usual prices, and with them the limits in percent of the usual price, include it now (a status line too long for the window is cut at your gold; point at it to read all of it). The deal list stays on the Shopping List tab.

## The purchase, step by step

| Press | Item | Commodity |
|---|---|---|
| 1 | Buys the auction at its buyout, which never costs more than the search showed. | Asks the auction house for the price of the units. |
| (answer) | Counted as bought. | The price arrives. Above the search's total, the limit or your limits: canceled at once. Otherwise the button says *Confirm*. |
| 2 | – | Confirms the purchase. A price offer that ran out (about a minute) is not confirmed. |

A purchase counts against your limits as soon as it is sent (the bid placed, the price confirmed), not only when the auction house answers: if you stop the Sniper, close the auction house or switch the module off while it is on its way, it still counts, and a late answer does not count it twice. Only a clear failure of that purchase gives the gold back.

A price the auction house sends is taken only when it fits the Sniper's own price check (its units) and not in the 3 seconds after a check ended; a new check waits those 3 seconds too. If another purchase starts a price check meanwhile (Blizzard's Buy tab), the Sniper's check is dropped. A second price while you are about to confirm is checked again.

If a press would buy something else than the hit shows (after *Reset limits*, more gold or a new limit), it buys nothing: the hit shows what it would buy now, behind a new lock, and the next press buys it.

Item auctions of more than one item are left out: their buyout is per item, and what the game charges for the whole stack is not sure. Posting again gives the price per item, as Blizzard's sell screen does.

The **Cancel** button next to the Buy button drops an open price offer. A price that does not arrive within 10 seconds is dropped too. A purchase that gets no answer within 30 seconds counts as spent, so your limits hold. Its answer may still come for two more minutes: a late failure then gives the gold back, a late success changes nothing, and neither is taken for a purchase sent after it. A failed bid is recognized by the error the game names for it (not enough money, a higher bid, the auction gone, Self-found and the like); other errors leave the purchase waiting for its answer or its time.

## Posting again

After each purchase the Sniper offers to post the item again (*Offer to post bought items* on the options page):

- **Just under the cheapest listing** (default): the cheapest listing that is left after your purchase, less Quick Sell's undercut; the usual price when nothing is left.
- **At the usual price**: the usual price; just under the cheapest listing when the item has none yet.
- **Off**: no offers.

The offer shows only while *sale price × units − the house's cut − the deposit − what you paid* is above zero. The cut is 5 % at your faction's auction house and 15 % at a neutral one (also when the house is not known). Offers that do not pay are dropped with a line in chat. **Skip** drops an offer without posting.

## Buy lists from other parts of conUI

Other parts of conUI can hand the Sniper a list of things to buy, which the same key then works off: each order is searched with the watched items, found listings become hits, and they are bought with the same lock, price check and session gold limit. Orders show in the item list as *Buy list*. When an order's search finds nothing at or under its price, its row reads *too dear* (others list it only dearer; the tooltip has the cheapest price seen) or *not listed* (others list none), in orange, and a line in chat says so once, again only when that changes; a search that finds it in reach again clears it. Bought items from a list are not offered for posting again.

```lua
local auction = EldoUI.modules.Auction -- in conUI's own code: E.modules.Auction
-- Replaces this source's list; nil or {} clears it. Returns the orders kept.
local orders = auction:SetBuyList("crafting", {
	{ itemID = 2772, quantity = 20, maxUnit = 1500, name = "Iron Ore" }, -- maxUnit: highest unit price in copper
})
-- orders[1].bought and orders[1].spent grow as you buy; a full order is no longer searched.
auction:GetBuyList("crafting")
```

An order needs a whole `itemID`, `quantity` and `maxUnit` of at least 1; others are left out. Battle pets are not supported on buy lists. Lists live until you change them or reload.

The [Crafting Profit](crafting-profit.md) tab uses the source `"crafting"`: *Make buy list* puts a profitable recipe's materials there, each with the highest unit price its plan counted with.
The [AH Comparison](ah-comparison.md) tab uses the source `"arbitrage"` (shown as *AH Comparison*): each order is an item cheaper here than it sells for at the other auction house, at most at the highest unit price that still meets its thresholds. What the Sniper buys from it is kept for the other house. Its list holds only at the auction house and in the visit it was made in (`SetBuyList(source, orders, { market = ..., visit = ... })`): elsewhere its orders are neither searched nor bought, and it ends when the auction window closes.

## Saved data

The Sniper's items are the auction watch list (`EldoUIDB.auction.watch`). A plain target price stays a number, as before; an item with Sniper settings is saved as `{ p = copper | pct = percent, qty = units, spend = copper, snipe = true }`. Hits, purchases and the session's spending are not saved.

## Fair play

Searches are the only thing the Sniper does on its own, after your Start click and while the auction house is open. Every purchase, confirmation and post — and every search you start with the key — is one click or key press of yours, one action per press. Nothing is queued to happen later. There is no way to run it away from the keyboard, and it is not meant to be one.
