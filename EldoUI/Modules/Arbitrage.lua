-- conUI AH comparison: what is cheaper at this auction house than it sells
-- for at the other one (your faction's house in the capitals, or the
-- neutral one in Gadgetzan, Booty Bay and Everlook).
--
-- Pure arithmetic over data the Auction module hands in: this house's
-- listings (a check's searches, a full scan of this visit, or the saved
-- prices) and the other house's saved prices. This file asks the game for
-- nothing and never buys, bids, posts or cancels. The Auction module's AH
-- Comparison tab shows the result; "Make buy list" hands the good rows to
-- the Sniper's buy list (M:SetBuyList("arbitrage", ...)), where every
-- purchase stays one press of the player. What is bought comes by mail and
-- is carried to the other house by hand.
--
-- The sums:
--   * Buying here costs the listings that are there, row by row from the
--     cheapest, never an average. Only rows the Sniper can buy count: other
--     sellers' units (your own units in a mixed commodity row are taken
--     out) and item auctions of one unit (a stack of several is never
--     bought, but it is competition).
--   * Selling there is counted carefully: the lower of the last lowest
--     price there after Quick Sell's undercut and the usual price there,
--     less that house's cut (faction 5 %, neutral 15 %). The deposit there
--     comes back with a sale; it is the risk of a round without a sale and
--     is shown, not taken off.
--   * maxUnit is the highest unit price at which both thresholds still
--     hold: (net - maxUnit) * 100 >= minMargin * maxUnit and net - maxUnit
--     >= minCopper. The Sniper buys only at or under it.
--   * A row is good only when it has a profit at both thresholds and its
--     data is sure: this house's listings were read in a current check (or
--     full scan), the other house's price is no older than maxAge hours,
--     there is a usual price there (MIN_USUAL_DAYS days) and the price key
--     stands for one item (weapons and armor share one key for every
--     suffix and level, so their price there is not sure). Every other row
--     shows its reason and goes on a buy list only when the player picks
--     it ("allowUnsure" lets the last two through, off to start).
--   * A picked row that is not good (AR.Pick): with data that is not sure,
--     its units under maxUnit; with a profit under the thresholds, only
--     the units at or under its own cheapest price. From saved prices only
--     (no current listings), the units the saved data last saw (or the
--     most units when it doesn't know), as the Sniper's own search finds
--     them. Never a row at a loss, without anything to buy or without a
--     sale price.
--   * Both directions use the same sums: which way pays follows from the
--     prices and the two cuts, nothing prefers a house.
local _, E = ...
local AR = {}
E.Arbitrage = AR

local floor, max, min = math.floor, math.max, math.min
local HUGE = math.huge
local COPPER_PER_GOLD = 10000

AR.DEFAULTS = {
	minMargin = 20,          -- percent of what a unit costs
	minCopper = 2000,        -- profit per unit (20 silver)
	maxQty = 20,             -- the most units per item on a buy list
	maxListCopper = 100 * COPPER_PER_GOLD, -- the most one buy list may cost (at its maxUnit prices)
	maxAge = 24 * 3600,      -- seconds: older prices of the other house are not current
	allowUnsure = false,     -- buy also without a usual price there, or for weapons and armor
	candidates = 40,         -- the most items one check searches
}
-- The cut of a house kind: "Neutral" or a faction.
AR.NEUTRAL_CUT, AR.FACTION_CUT = 0.15, 0.05

-- Rank of each state in the list: good rows first.
local ORDER = { good = 1, unsure = 2, unprofitable = 3, noprice = 4 }
-- The reasons that a row is not worth it at these prices.
local ECONOMIC = { nostock = true, loss = true, margin = true, gold = true }
-- The reasons that only the data is not sure: lifted by allowUnsure.
local UNSURE = { nobasis = true, variants = true }

function AR.Settings(settings)
	local out = {}
	for key, value in pairs(AR.DEFAULTS) do out[key] = value end
	for key, value in pairs(type(settings) == "table" and settings or {}) do out[key] = value end
	out.minMargin = max(0, tonumber(out.minMargin) or AR.DEFAULTS.minMargin)
	out.minCopper = max(0, floor(tonumber(out.minCopper) or AR.DEFAULTS.minCopper))
	out.maxQty = max(1, floor(tonumber(out.maxQty) or AR.DEFAULTS.maxQty))
	out.maxListCopper = max(0, floor(tonumber(out.maxListCopper) or AR.DEFAULTS.maxListCopper))
	out.maxAge = max(0, tonumber(out.maxAge) or AR.DEFAULTS.maxAge)
	out.candidates = max(1, floor(tonumber(out.candidates) or AR.DEFAULTS.candidates))
	return out
end

function AR.Cut(kind)
	return kind == "Neutral" and AR.NEUTRAL_CUT or AR.FACTION_CUT
end

---------------------------------------------------------------------------
-- Selling there
---------------------------------------------------------------------------
-- there = { lowest (the last lowest unit price there), usual (nil with
-- fewer than MIN_USUAL_DAYS days), days (days with a price), at (time of
-- the last price), units (other sellers' units listed there at that time,
-- nil when unknown) }. ctx = { now, settings, cut (there), undercut(price,
-- itemID), deposit(itemID) (per unit there) }. Returns { price (gross per
-- unit), quick, usual, net, cut, deposit, days, age, units, basis (a usual
-- price there), fresh (no older than maxAge) }, nil without any price.
function AR.Sale(ctx, itemID, there)
	if type(there) ~= "table" then return end
	local lowest = there.lowest and there.lowest > 0 and floor(there.lowest) or nil
	local quick = lowest and (ctx.undercut and ctx.undercut(lowest, itemID) or lowest) or nil
	local usual = there.usual and there.usual > 0 and there.usual or nil
	local price
	if quick and usual then price = min(quick, usual) else price = quick or usual end
	if not price or price <= 0 then return end
	local cut = ctx.cut or AR.NEUTRAL_CUT
	local age = there.at and ctx.now and max(0, ctx.now - there.at) or nil
	return {
		price = price, quick = quick, usual = usual, cut = cut, net = floor(price * (1 - cut)),
		deposit = ctx.deposit and ctx.deposit(itemID) or 0, days = there.days or 0, age = age, at = there.at,
		units = there.units, basis = usual ~= nil, fresh = age ~= nil and age <= ctx.settings.maxAge,
	}
end

-- Does buying one unit at `unit` and selling it for `net` reach both
-- thresholds?
function AR.Meets(net, unit, settings)
	local profit = net - unit
	return unit > 0 and profit > 0 and profit * 100 >= settings.minMargin * unit and profit >= settings.minCopper
end

-- The highest whole copper unit price that still reaches both thresholds
-- for a sale that brings `net`; 0 when none does.
function AR.MaxUnit(net, settings)
	if not net or net <= 1 then return 0 end
	local unit = min(floor(net * 100 / (100 + settings.minMargin)), net - settings.minCopper)
	-- The division can land one copper high.
	if unit > 0 and not AR.Meets(net, unit, settings) then unit = unit - 1 end
	return max(0, unit)
end

---------------------------------------------------------------------------
-- One item
---------------------------------------------------------------------------
-- item = { key, itemID, name, variants (one price key for several versions:
-- weapons and armor), elsewhere (the buying side is the other house: shown,
-- never bought from here), here = { rows (what can be bought: { unit,
-- quantity, whole } cheapest first, other sellers only), lowest (the lowest
-- of every other seller's listing, stacks too), offers, units, checked (read
-- in this check or a full scan of this visit) }, there (AR.Sale's) }.
-- Returns { item, sale, maxUnit, quantity, cost, highest (the dearest unit
-- taken), profit, perUnit, margin (for the units taken; with none, for the
-- cheapest unit listed), net, status = "good" | "unsure" | "unprofitable" |
-- "noprice", reason (nil for a good row): "noprice", "nostock", "loss",
-- "margin", "gold", "unchecked", "stale", "nobasis", "variants",
-- "elsewhere" }.
function AR.Evaluate(ctx, item)
	local settings = ctx.settings
	local here = item.here or {}
	local result = { item = item, quantity = 0, cost = 0, maxUnit = 0, offers = here.offers, units = here.units }
	local sale = AR.Sale(ctx, item.itemID, item.there)
	result.sale = sale
	if not sale then
		result.status, result.reason = "noprice", "noprice"
		return result
	end
	result.net = sale.net
	local maxUnit = AR.MaxUnit(sale.net, settings)
	result.maxUnit = maxUnit
	local rows = here.rows or {}
	local quantity, cost, highest = 0, 0, nil
	for _, row in ipairs(rows) do
		if quantity >= settings.maxQty or not row.unit or row.unit > maxUnit then break end
		local units = row.quantity or 0
		if units > 0 and row.unit > 0 and not (row.whole and units > 1) then
			local take = min(units, settings.maxQty - quantity)
			quantity, cost, highest = quantity + take, cost + take * row.unit, row.unit
		end
	end
	result.quantity, result.cost, result.highest = quantity, cost, highest
	-- The figures shown: the units taken, or the cheapest unit listed.
	local shownUnits, shownCost = quantity, cost
	if quantity == 0 then
		for _, row in ipairs(rows) do
			if row.unit and row.unit > 0 and (row.quantity or 0) > 0 and not (row.whole and row.quantity > 1) then
				shownUnits, shownCost = 1, row.unit
				break
			end
		end
	end
	if shownUnits > 0 then
		result.profit = shownUnits * sale.net - shownCost
		result.perUnit = result.profit / shownUnits
		result.margin = shownCost > 0 and result.profit * 100 / shownCost or HUGE
		result.unit = floor(shownCost / shownUnits + 0.5)
	end
	local reason
	if shownUnits == 0 then
		reason = "nostock"
	elseif quantity == 0 then
		if result.profit <= 0 then
			reason = "loss"
		elseif result.margin < settings.minMargin then
			reason = "margin"
		else
			reason = "gold"
		end
	elseif item.elsewhere then
		reason = "elsewhere"
	elseif not sale.fresh then
		reason = "stale"
	elseif not sale.basis and not settings.allowUnsure then
		reason = "nobasis"
	elseif item.variants and not settings.allowUnsure then
		reason = "variants"
	elseif not here.checked then
		-- Last: the selling side's doubts say more than "not checked".
		reason = "unchecked"
	end
	result.reason = reason
	if not reason then
		result.status = "good"
		result.profit = quantity * sale.net - cost
		result.perUnit = result.profit / quantity
	elseif ECONOMIC[reason] then
		result.status = "unprofitable"
	else
		result.status = "unsure"
	end
	result.pick = AR.Pick(result, rows, settings)
	return result
end

-- What a buy list takes of a row the player picked: { quantity, maxUnit,
-- cost, profit }, nil when it can't be bought. A good row, and a row whose
-- data is not sure (old or unsure prices there): its units under maxUnit,
-- as when it were good. A row that has a profit but misses the thresholds
-- (margin, gold): at most its own cheapest price, never higher, so the
-- Sniper pays at most what the row shows. A row without current listings
-- (saved prices only): the units there are not known, so up to the most
-- units; the Sniper's own search buys only what is listed at or under
-- maxUnit (cost and profit then count at the saved price, an estimate).
-- Never a row at a loss, without anything to buy or without a sale price,
-- nor one bought at the other house.
function AR.Pick(result, rows, settings)
	local reason, sale = result.reason, result.sale
	if not sale or reason == "elsewhere" or result.item.elsewhere then return end
	local quantity, cost, maxUnit = result.quantity, result.cost, result.maxUnit
	if reason == "margin" or reason == "gold" then
		maxUnit = result.unit or 0
		quantity, cost = 0, 0
		for _, row in ipairs(rows or {}) do
			if quantity >= settings.maxQty or not row.unit or row.unit > maxUnit then break end
			local units = row.quantity or 0
			if units > 0 and row.unit > 0 and not (row.whole and units > 1) then
				local take = min(units, settings.maxQty - quantity)
				quantity, cost = quantity + take, cost + take * row.unit
			end
		end
	elseif ECONOMIC[reason] then
		return
	end
	local here = result.item.here
	if quantity > 0 and maxUnit > 0 and not (here and here.checked) then
		-- The units the saved data last saw listed, when it knows them.
		local known = here and here.units
		quantity = type(known) == "number" and known >= 1 and min(settings.maxQty, floor(known)) or settings.maxQty
		cost = quantity * min(maxUnit, result.unit or maxUnit)
	end
	if quantity <= 0 or maxUnit <= 0 then return end
	return { quantity = quantity, maxUnit = maxUnit, cost = cost, profit = quantity * sale.net - cost }
end

-- A row a buy list takes without a pick: good, and nothing else.
function AR.Buyable(result)
	return result ~= nil and result.status == "good" and result.quantity > 0 and result.maxUnit > 0
end

-- A row the player may pick for a buy list (AR.Pick).
function AR.Pickable(result)
	return result ~= nil and result.pick ~= nil
end

-- Is the reason only that the data is not sure (no usual price there, a
-- weapon or armor)?
function AR.Unsure(reason)
	return UNSURE[reason] == true
end

-- Every item, good rows first (largest profit first), then the rest.
function AR.Rank(ctx, items)
	local list = {}
	for _, item in ipairs(items or {}) do list[#list + 1] = AR.Evaluate(ctx, item) end
	return AR.Sort(list)
end

function AR.Sort(list)
	table.sort(list, function(a, b)
		if a.status ~= b.status then return ORDER[a.status] < ORDER[b.status] end
		local pa, pb = a.profit or -HUGE, b.profit or -HUGE
		if pa ~= pb then return pa > pb end
		return tostring(a.item.name or a.item.key) < tostring(b.item.name or b.item.key)
	end)
	return list
end

---------------------------------------------------------------------------
-- Candidates from the saved prices
---------------------------------------------------------------------------
-- How promising an item is at the saved prices: the profit per unit
-- (what a unit brings there, net, less the saved lowest here) times the
-- units the saved data knows of (at least 1, at most maxQty). Nil when the
-- saved lowest here is not under the net there. here and there: { lowest,
-- usual, days, at, units } or nil.
function AR.Score(ctx, key, here, there)
	local lowest = here and here.lowest
	if not (lowest and lowest > 0) then return end
	local sale = AR.Sale(ctx, key, there)
	if not sale or sale.net <= lowest then return end
	local units = min(ctx.settings.maxQty, max(1, here.units or 1))
	return (sale.net - lowest) * units
end

-- keys: the price keys of this house; hereInfo(key) and thereInfo(key) as
-- for AR.Score. Only item IDs (no caged pets). The most promising first,
-- at most `limit` (the settings' candidates).
function AR.Candidates(ctx, keys, hereInfo, thereInfo, limit)
	local list = {}
	for _, key in ipairs(keys or {}) do
		if type(key) == "number" then
			local score = AR.Score(ctx, key, hereInfo(key), thereInfo(key))
			if score then list[#list + 1] = { key = key, score = score } end
		end
	end
	table.sort(list, function(a, b)
		if a.score ~= b.score then return a.score > b.score end
		return a.key < b.key
	end)
	local out = {}
	for index = 1, min(#list, limit or ctx.settings.candidates) do out[index] = list[index].key end
	return out
end

---------------------------------------------------------------------------
-- The buy list
---------------------------------------------------------------------------
-- The good rows as Sniper orders { itemID, quantity, maxUnit, name }; when
-- picked has any (picked[key] = true), the picked rows instead, good or
-- not, each as AR.Pick takes it. Largest profit first, until the list's
-- most gold (each order counted at maxUnit x quantity): an order that no
-- longer fits whole gets fewer units, or is left out. already[key]: units
-- of the item bought from buy lists of the same listings (earlier buy
-- lists): the most units per item counts them. Returns orders, total,
-- left out (rows that didn't fit, whole or in part).
function AR.Orders(list, settings, picked, already)
	local any = picked and next(picked) ~= nil
	local rows = {}
	for _, result in ipairs(list or {}) do
		if any then
			if picked[result.item.key] and AR.Pickable(result) then rows[#rows + 1] = result end
		elseif AR.Buyable(result) then
			rows[#rows + 1] = result
		end
	end
	table.sort(rows, function(a, b)
		if a.pick.profit ~= b.pick.profit then return a.pick.profit > b.pick.profit end
		return a.item.key < b.item.key
	end)
	local orders, total, skipped = {}, 0, 0
	for _, result in ipairs(rows) do
		local pick = result.pick
		local room = settings.maxListCopper - total
		local left = max(0, settings.maxQty - (already and already[result.item.key] or 0))
		local want = min(pick.quantity, left)
		local quantity = min(want, floor(room / pick.maxUnit))
		if quantity >= 1 then
			orders[#orders + 1] = { itemID = result.item.itemID, quantity = quantity, maxUnit = pick.maxUnit, name = result.item.name }
			total = total + quantity * pick.maxUnit
		end
		if quantity < want then skipped = skipped + 1 end
	end
	return orders, total, skipped
end

---------------------------------------------------------------------------
-- What was bought for the other house
---------------------------------------------------------------------------
-- entries = { { i = itemID, q = units, s = what they cost in all (copper),
-- c = unit cost (s / q, rounded), f = market bought at, to = market to sell
-- at, t = time } }. Adds a purchase of `quantity` units for `total` copper
-- (merged with an entry of the same item, from and to). Returns the entry.
function AR.AddBought(entries, itemID, quantity, total, from, to, now)
	for _, entry in ipairs(entries) do
		if entry.i == itemID and entry.f == from and entry.to == to then
			entry.s = (entry.s or entry.c * entry.q) + total
			entry.q, entry.t = entry.q + quantity, now
			entry.c = floor(entry.s / entry.q + 0.5)
			return entry
		end
	end
	local entry = { i = itemID, q = quantity, s = total, c = floor(total / quantity + 0.5), f = from, to = to, t = now }
	entries[#entries + 1] = entry
	return entry
end

-- Takes `quantity` units of an item off the entries for market `to`. A
-- purchase that failed after all gives its own `total` (copper) back; a
-- post there takes the units at the entry's average cost (total nil). An
-- entry with none left goes. from: only that market's entries (nil: any).
-- Returns the units taken off.
function AR.TakeBought(entries, itemID, quantity, to, from, total)
	local left = quantity
	for index = #entries, 1, -1 do
		local entry = entries[index]
		if left <= 0 then break end
		if entry.i == itemID and entry.to == to and (from == nil or entry.f == from) then
			local take = min(left, entry.q)
			local sum = entry.s or entry.c * entry.q
			if total then
				sum = sum - floor(total * take / quantity + 0.5)
			else
				sum = sum - floor(sum * take / entry.q + 0.5)
			end
			entry.q, left = entry.q - take, left - take
			if entry.q <= 0 then
				table.remove(entries, index)
			else
				entry.s = max(0, sum)
				entry.c = floor(entry.s / entry.q + 0.5)
			end
		end
	end
	return quantity - left
end

-- An entry's plan in the house it goes to: the profit after the planned
-- sale (net of the cut) per unit and in all.
function AR.Planned(entry, sale)
	if not sale then return end
	local perUnit = sale.net - entry.c
	return { price = sale.price, net = sale.net, perUnit = perUnit, profit = perUnit * entry.q }
end
