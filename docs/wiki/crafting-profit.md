# Crafting Profit

The **Crafting Profit** tab of the Auction House module (next to the [Sniper](auction-sniper.md)) looks at the recipes your character knows, checks at the auction house what their materials cost and what the products sell for, and ranks the recipes by profit. For a recipe that pays, one click hands the materials to the Sniper's buy list; the Sniper key then buys them, one press per step.

Nothing on this tab buys, posts or cancels anything. Its searches start only with your click while the auction house is open, crafting stays a click in the profession window and posting a click on Quick Sell.

## In the game

1. **Open each profession window once** (for example Blacksmithing and Mining). conUI notes which recipes this character knows and what they need (*Remember recipes* on the Auction House options page, on by default). Do this again after you learn new recipes. A guild member's profession (opened from the guild roster) is not saved as yours; a profession you unlearn drops its recipes at the next login or skill change, but only one the game listed for this character before and lists no more (conUI keeps the names it lists in `EldoUIDB.auction.profs`); a profession whose name never matches the profession window's stays. A recipe that makes 1 to 2 items is counted with the 1 it makes for sure (the tooltip shows *Makes 1–2 per craft*).
2. Talk to an auctioneer and open the **Crafting Profit** tab at the bottom of the auction window.
3. Click **Check profit**. Each product and material of your recipes is searched once, one after another (every 2 seconds to start). The line next to the button shows the progress; the same button cancels. Closing the auction house stops the check too.
4. Read the ranking: recipes that pay come first, with the best number of crafts, cost, revenue, profit, margin and how many auctions of the product other players list right now. Click a recipe to see its materials below: what is in your bags, what to get from the bank, what to buy, what to buy at a vendor and what to smelt or make first. The line under the list gives the steps in order (bank, buy, smelt or make, craft).
5. Pick the number of crafts with **–** and **+** (1 to start, kept for each recipe until you log out or reload; next to it *pays up to 5* says how far it pays). The materials, the sums and the buy list follow it. Click **Make buy list for 1 craft**. The materials to buy at the auction house go to the Sniper's buy list. If the Sniper's session gold is too small for it, the tab says so and offers **Raise limit**, which raises *Sniper gold per session* just enough for this buy list. **Pin in the planner** pins the recipe with its number of crafts in the Profession Planner, so its tracker shows what is still missing.
6. Buy at a vendor what the tab says to buy at a vendor (flux, coal). Right-click a material and pick **Buy at a vendor** to mark it for good (see below).
7. Press the **Sniper key** (*Sniper: confirm, buy or scan*, Key Bindings > AddOns), or click **To the Sniper** and use its large button: each press searches, buys or confirms one step of the buy list.
8. Smelt and craft in the profession window, then post on **Quick Sell**.

## How the sums work

**Materials** are bought from the listings that are there right now, row by row from the cheapest, never at an average price: 3 bars at 1 gold and then 10 at 1.5 gold cost 3 gold for 3 bars and 4.5 gold for the 4th to 6th. Listings of your own never count: in a commodity listing that also holds units of yours, only the other sellers' units count. An item auction of several units (a stack) is not bought: the Sniper buys only single items, so a stack is no material to buy (with nothing else listed the material is *missing*); for the product's sale price it still counts, at its price per item.

**Use your own materials** (on to start): your own materials (bags and bank of this character, counted once: the game's count with the bank; other characters never) are used first, the bags before the bank, then what waits in the mail (what the last look at the mailbox saw, plus what the Sniper bought since, so a new buy list does not buy it again), but they are not free: each counts at what it would sell for, the lowest of its current price, its usual price and a vendor's price. Stock with none of these prices counts at 0, and the tab says so (*no price: counted 0*). Tick **Count your own materials as free** on the tab (or the options page) if you want them at zero; the profit then looks higher than it is. With **Use your own materials** off, the plan counts as if you had nothing: everything goes on the buy list or to the vendor, and *as free* is greyed.

**Vendor materials** cost what a vendor asked for them (conUI remembers vendor prices when you visit a vendor). They are marked *buy at a vendor* and are not on the Sniper's buy list.

**Buy at a vendor, marked**: right-click a material in the list below the ranking and pick **Buy at a vendor** (pick **Buy at the auction house** to take it back). A marked item is never bought at the auction house or smelted: it costs the vendor's price, or, while conUI knows no vendor price for it yet, the auction price as an estimate (*estimated*). With no price at all (*price unknown*) it would cost nothing, so the plan is not good and has no *anyway*: the reason is *vendor price unknown*; visit a vendor that sells it (conUI then knows its price) or take the mark back. If it is on the crafting buy list, it leaves the list at once. *Reset vendor marks* on the options page (with the number of marks) takes every mark back. The Sniper tab's menu on a buy list order has the same entry. The marks are saved for your account (`EldoUIDB.auction.vendorItems`). conUI has no list of vendor goods of its own (its loot data keeps only some vendor items, not flux, coal, thread or vials), so nothing is marked to start.

**Smelting**: when a material is made by a recipe you know (a bar from ore by a Mining smelting recipe), the tab also prices buying the ore and smelting it. The cheaper way wins and shows as *smelt*; then the ore goes on the buy list instead of the bars.

**Revenue** is counted on the safe side: the lower of the cheapest current listing after Quick Sell's undercut and the item's usual price (the middle of the daily lows of your searches), less the house's cut (5 % at your faction's house, 15 % at a neutral or unknown one).

**The deposit** comes back when the item sells (Blizzard's sold-auction mail pays sale + deposit − cut), so the profit does not take it off. It is the risk of a round without a sale: the summary shows *deposit at risk … each*, and warns when one such round eats half the profit per item or more. For a commodity the deposit is the game's own. For other items it is the vendor price times a share per duration: 60 % for 24 hours, as measured on WoW: Forever (5 Massive Iron Axes, vendor price 1g12s48, deposit 3g37s44), and 5 % and 20 % for 2 and 8 hours in a straight line, marked *estimated*. As soon as Quick Sell or Blizzard's own sell screen shows a deposit for an item, conUI keeps that item's share for the duration at that auction house, your faction's or a neutral one, measured against the posted item's own vendor price (`EldoUIDB.auction.depositRates[house][duration]`), and uses it there instead. The buttons *2 h / 8 h / 24 h* next to *Materials* pick the duration; it is Quick Sell's duration for the visit too, so what is counted is what is posted (the default stays on the options page). Soulbound products and products without any price are left out of the ranking's top and shown as *Soulbound* and *No sale price*.

**A good plan** reaches both thresholds of the options page:

- **Least margin** (20 % to start): the profit is at least this share of what the materials cost.
- **Least profit per item** (20 silver to start, in steps of 1 silver; the slider goes to 10 gold, the box takes up to 1000 gold): each crafted item earns at least this much. A *Least gold per item* you set before moves over in silver (2 gold become 200 silver, 0 stays 0).

It must also still make a profit if every unit on the buy list costs its highest planned price (see below).

**Why not**: a recipe that does not pay shows the reason in the *Crafts* column instead of a number: *under 20s each*, *margin under 20 %*, *no profit*, *loss at top prices* (a profit only while not every purchase costs its highest price), *materials missing*, *vendor price unknown*, *price not checked*, *soulbound* or *no price*. When both thresholds miss, the margin is named. The tooltip has the long text.

**Make buy list anyway**: a recipe that misses a threshold but still makes a profit, also when every purchase costs its highest price, and has every material, can still get a buy list. The button then reads *Make buy list anyway*, the summary names the reason, and the plan is the largest number of crafts up to the most crafts that still makes that profit. *Pin in the planner* follows the same rule. At a loss or with materials missing both stay grey.

**Price not checked**: when the search for a product fails or is skipped (no answer, twice), its usual price is only shown: the recipe reads *price not checked*, has no buy list and no *anyway*, and the line at the end of the check says how many products could not be searched. A product searched without other sellers' listings is not this case. A material whose search failed says *search failed*.

**Before a check**: the tab shows the known recipes as soon as you open it, from the last check of this session or, after a reload, from the saved usual prices, marked *As of 14:32, not current* or *Saved prices only, not current*. A buy list needs a check in this visit that has finished: right after a click on *Check profit*, while it runs and while the ranking is counted again (after a vendor mark, with many recipes a few frames) the buttons stay grey and the summary says why (*wait until the check is done*, *check profit first*). Closing the auction house keeps the ranking, marked the same way.

**How many**: the tab counts 1, 2, … up to **Most crafts per recipe** (5 to start) and keeps the largest number that is still good. Fewer crafts show when the listings run out (*More would run out of listed materials*) or when the next craft would have to buy dearer listings and miss a threshold.

## The buy list

The buy list is for the number of crafts you picked (1 to start), up to the most crafts that still make a profit, also at the highest prices. A pick that misses a threshold turns the button into *Buy list for 3 crafts anyway*.

An order bought in full leaves the Sniper's list by itself, with a line in chat (*Buy list: 10 × Strong Flux done.*); when the whole list is bought, a line says what comes next (bank, smelt or make, craft).

*Make buy list* hands the Sniper one order per material: the units the plan buys and, as **maxUnit**, the highest unit price the plan counted with. The Sniper never pays more than that per unit, so the plan's profit holds even if every unit costs that much. The tab shows the most the buy list may cost (the sum of maxUnit × units). A new buy list replaces the one before (one plan at a time); a reload clears it.

There is no gold limit of its own for a buy list: the Sniper's **session gold** and **maxUnit × units** are the limits, with the lock for new hits and the price check before every confirmation, as for every Sniper hit.

## What the tab cannot know

The auction house says nothing about how much of an item sells, so every profit on this tab is an **estimate**. The *Listed* column (other players' auctions of the product right now) shows how much competition you would post into. Prices also move after the check: the Sniper's maxUnit keeps purchases inside the plan, but the sale price is not guaranteed.

## Options

Auction House options page, section *Crafting Profit*: Least margin, Least profit per item, Use your own materials, Most crafts per recipe, Count your own materials as free and Profit check interval (seconds between two searches, at least 2). *Forget recipes* (section *Crafting*) also forgets which recipes your characters know.

## Saved data

The recipes each character knows are saved in `EldoUIDB.auction.known[character][profession]`, the items you buy at a vendor in `EldoUIDB.auction.vendorItems`. The listings of a check, the ranking and the buy list live only while the auction house is open (the buy list until you replace it or reload).
