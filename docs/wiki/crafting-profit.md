# Crafting Profit

The **Crafting Profit** tab of the Auction House module (next to the [Sniper](auction-sniper.md)) looks at the recipes your character knows, checks at the auction house what their materials cost and what the products sell for, and ranks the recipes by profit. For a recipe that pays, one click hands the materials to the Sniper's buy list; the Sniper key then buys them, one press per step.

Nothing on this tab buys, posts or cancels anything. Its searches start only with your click while the auction house is open, crafting stays a click in the profession window and posting a click on Quick Sell.

## In the game

1. **Open each profession window once** (for example Blacksmithing and Mining). conUI notes which recipes this character knows and what they need (*Remember recipes* on the Auction House options page, on by default). Do this again after you learn new recipes.
2. Talk to an auctioneer and open the **Crafting Profit** tab at the bottom of the auction window.
3. Click **Check profit**. Each product and material of your recipes is searched once, one after another (every 2 seconds to start). The line next to the button shows the progress; the same button cancels. Closing the auction house stops the check too.
4. Read the ranking: recipes that pay come first, with the number of crafts, cost, revenue, profit, margin and how many auctions of the product other players list right now. Click a recipe to see its materials below: what you have, what to buy, what to buy at a vendor and what to smelt.
5. Click **Make buy list**. The materials to buy at the auction house go to the Sniper's buy list. If the Sniper's session gold is too small for it, the tab says so and offers **Raise limit**, which raises *Sniper gold per session* just enough for this buy list. **Pin in the planner** pins the recipe with its number of crafts in the Profession Planner, so its tracker shows what is still missing.
6. Buy at a vendor what the tab says to buy at a vendor (flux, coal).
7. Press the **Sniper key** (*Sniper: confirm, buy or scan*, Key Bindings > AddOns), or click **To the Sniper** and use its large button: each press searches, buys or confirms one step of the buy list.
8. Smelt and craft in the profession window, then post on **Quick Sell**.

## How the sums work

**Materials** are bought from the listings that are there right now, row by row from the cheapest, never at an average price: 3 bars at 1 gold and then 10 at 1.5 gold cost 3 gold for 3 bars and 4.5 gold for the 4th to 6th. Listings of your own never count.

**Your own materials** (bags and bank of this character) are used first, but they are not free: each counts at what it would sell for, the lowest of its current price, its usual price and a vendor's price. Tick **Count your own materials as free** on the tab (or the options page) if you want them at zero; the profit then looks higher than it is.

**Vendor materials** cost what a vendor asked for them (conUI remembers vendor prices when you visit a vendor). They are marked *buy at a vendor* and are not on the Sniper's buy list.

**Smelting**: when a material is made by a recipe you know (a bar from ore by a Mining smelting recipe), the tab also prices buying the ore and smelting it. The cheaper way wins and shows as *smelt*; then the ore goes on the buy list instead of the bars.

**Revenue** is counted on the safe side: the lower of the cheapest current listing after Quick Sell's undercut and the item's usual price (the middle of the daily lows of your searches), less the house's cut (5 % at your faction's house, 15 % at a neutral or unknown one) and the deposit. The deposit of a commodity is the game's own; for other items it is an estimate from the vendor price (15 % per 12 hours of the default duration), marked *about* in the tooltip. Soulbound products and products without any price are left out of the ranking's top and shown as *Soulbound* and *No sale price*.

**A good plan** reaches both thresholds of the options page:

- **Least margin** (20 % to start): the profit is at least this share of what the materials cost.
- **Least gold per item** (1 gold to start): each crafted item earns at least this much.

It must also still make a profit if every unit on the buy list costs its highest planned price (see below).

**How many**: the tab counts 1, 2, … up to **Most crafts per recipe** (5 to start) and keeps the largest number that is still good. Fewer crafts show when the listings run out (*More would run out of listed materials*) or when the next craft would have to buy dearer listings and miss a threshold.

## The buy list

*Make buy list* hands the Sniper one order per material: the units the plan buys and, as **maxUnit**, the highest unit price the plan counted with. The Sniper never pays more than that per unit, so the plan's profit holds even if every unit costs that much. The tab shows the most the buy list may cost (the sum of maxUnit × units). A new buy list replaces the one before (one plan at a time); a reload clears it.

There is no gold limit of its own for a buy list: the Sniper's **session gold** and **maxUnit × units** are the limits, with the lock for new hits and the price check before every confirmation, as for every Sniper hit.

## What the tab cannot know

The auction house says nothing about how much of an item sells, so every profit on this tab is an **estimate**. The *Listed* column (other players' auctions of the product right now) shows how much competition you would post into. Prices also move after the check: the Sniper's maxUnit keeps purchases inside the plan, but the sale price is not guaranteed.

## Options

Auction House options page, section *Crafting Profit*: Least margin, Least gold per item, Most crafts per recipe, Count your own materials as free and Profit check interval (seconds between two searches, at least 2). *Forget recipes* (section *Crafting*) also forgets which recipes your characters know.

## Saved data

The recipes each character knows are saved in `EldoUIDB.auction.known[character][profession]`. The listings of a check, the ranking and the buy list live only while the auction house is open (the buy list until you replace it or reload).
