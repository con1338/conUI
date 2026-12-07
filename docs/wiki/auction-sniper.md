# Auction House Sniper

The Sniper is a tab of the Auction House module, next to Shopping List, Quick Sell and Cancel Undercut. It watches items you choose, searches them while you have it running, and lists what is up for sale under each item's price limit. You buy a hit with one click or one key press per step, and it offers to post what you bought again when that still pays.

It is **half automatic on purpose**. The game only lets a purchase, a confirmation or a post happen from a click or a key press of the player, so the Sniper never buys, confirms or posts by itself, and it queues nothing. Only its searches run on their own, and only while you have started it and the auction house is open.

## Getting started

1. Talk to an auctioneer and open the **Sniper** tab at the bottom of the auction window (turn on *Let conUI change this* for the auction house under Blizzard UI if conUI's tabs are missing).
2. Drop an item from your bags on **Drop an item to snipe**, for example Mageweave Cloth. The editor opens with a limit of 80 % of the item's usual price. Pick **Fixed price** instead if you want a set price. Optionally set **Most units** and **Most gold for this item**, keep **Snipe this item** ticked and click **Save**.
3. Under Key Bindings > AddOns, give **Buy the next sniper hit** a key.
4. Click **Start sniper**. It searches your items one after another.
5. When something is listed under the limit, you hear a sound, the Buy button flashes and the hit shows in the **Hits** list (and in chat or as a toast, as set under *Auction watch alerts*).
6. Press your key (or click the large Buy button). An item is bought at once. For a commodity such as Mageweave Cloth the auction house first sends its price; press again to confirm. If the price went up in between, the purchase is canceled instead.
7. After a purchase a line offers **Post for …**: one click posts the item once, at Quick Sell's price rules and duration. It only shows while the sale pays after the house's cut and the deposit.
8. Click **Stop sniper** when you are done, or just close the auction house.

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

## The purchase, step by step

| Press | Item | Commodity |
|---|---|---|
| 1 | Buys the auction at its buyout, which never costs more than the search showed. | Asks the auction house for the price of the units. |
| (answer) | Counted as bought. | The price arrives. Above the search's total, the limit or your limits: canceled at once. Otherwise the button says *Confirm*. |
| 2 | – | Confirms the purchase. A price offer that ran out (about a minute) is not confirmed. |

The **Cancel** button next to the Buy button drops an open price offer. A price that does not arrive within 10 seconds is dropped too. A purchase that gets no answer within 30 seconds counts as spent, so your limits hold.

## Posting again

After each purchase the Sniper offers to post the item again (*Offer to post bought items* on the options page):

- **Just under the cheapest listing** (default): the cheapest listing that is left after your purchase, less Quick Sell's undercut; the usual price when nothing is left.
- **At the usual price**: the usual price; just under the cheapest listing when the item has none yet.
- **Off**: no offers.

The offer shows only while *sale price × units − the house's cut − the deposit − what you paid* is above zero. The cut is 5 % at your faction's auction house and 15 % at a neutral one (also when the house is not known). Offers that do not pay are dropped with a line in chat. **Skip** drops an offer without posting.

## Saved data

The Sniper's items are the auction watch list (`EldoUIDB.auction.watch`). A plain target price stays a number, as before; an item with Sniper settings is saved as `{ p = copper | pct = percent, qty = units, spend = copper, snipe = true }`. Hits, purchases and the session's spending are not saved.

## Fair play

Searches are the only thing the Sniper does on its own, after your Start click and while the auction house is open. Every purchase, confirmation and post is one click or key press of yours, one action per press. Nothing is queued to happen later. There is no way to run it away from the keyboard, and it is not meant to be one.
