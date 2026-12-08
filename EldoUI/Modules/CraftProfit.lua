-- conUI crafting profit: which of your known recipes pay at the auction
-- house right now, how many to make, and what to buy for them.
--
-- Pure arithmetic over data the Auction module hands in: the listings its
-- searches read, the saved usual prices, vendor prices, your bag and bank
-- counts and the learned recipes. This file asks the game for nothing and
-- never buys, bids, posts or cancels. The Auction module's Crafting Profit
-- tab shows the result; "Make buy list" hands a plan's missing materials to
-- the Sniper's buy list (M:SetBuyList("crafting", ...)), where every
-- purchase stays one press of the player.
--
-- The sums:
--   * Materials are bought from the listings that are there, row by row
--     from the cheapest, never at an average. Vendor materials (flux, coal)
--     cost the vendor price and are marked "buy at a vendor".
--   * Your own stock (bags and bank; "Use your own materials", on to start)
--     is used first but costs its market
--     value (the lowest of the current price, the usual price and a vendor's
--     price), unless the player ticks "Count your own materials as free".
--   * A material a learned recipe makes (a bar from ore) is smelted when
--     buying the ore and smelting it costs less than buying the bars.
--   * The product sells at the lower of the current lowest price after
--     Quick Sell's undercut and the usual price, less the house's cut
--     (unknown house: 15 %, as the Sniper counts). The deposit comes back
--     with a sale (the game's sold-auction mail pays bid + deposit - cut),
--     so it is not taken off the profit; it is the risk of a round without
--     a sale, shown per item, with a warning when it eats half the profit.
--   * Materials the player marked "buy at a vendor" never go on the buy
--     list: they cost the vendor's price, or an estimate from the auction
--     house when no vendor price is known yet.
--   * A plan is good when its margin and its profit per item (in copper)
--     reach the player's two thresholds, and it still makes a profit when every unit
--     is bought at the highest unit price the plan used (the buy list's
--     maxUnit). The number of crafts is the largest good one up to the most
--     crafts setting; scarce or dearer listings make it smaller. A recipe
--     that misses a threshold gets the reason, and the largest number of
--     crafts that still makes a profit (also at the highest prices) as a
--     plan the player may buy for anyway.
--   * The auction house says nothing about how much sells, so every profit
--     is an estimate; the number of listings of the product shows the
--     competition.
local _, E = ...
local CP = {}
E.CraftProfit = CP

local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local HUGE = math.huge

CP.DEFAULTS = { minMargin = 20, minCopper = 2000, maxCrafts = 5, ownUse = true, ownFree = false }
-- The house's cut when the house is unknown (the Sniper's Cut does the same).
CP.UNKNOWN_CUT = 0.15
local COPPER_PER_GOLD = 10000

-- Rank of each state in the list: good plans first.
local ORDER = { good = 1, unprofitable = 2, short = 3, unchecked = 4, noprice = 5, soulbound = 6 }

local function Copy(t)
	local out = {}
	for key, value in pairs(t) do out[key] = value end
	return out
end

-- ctx.settings with the defaults filled in.
function CP.Settings(settings)
	local out = Copy(CP.DEFAULTS)
	for key, value in pairs(type(settings) == "table" and settings or {}) do out[key] = value end
	out.maxCrafts = max(1, floor(tonumber(out.maxCrafts) or CP.DEFAULTS.maxCrafts))
	return out
end

---------------------------------------------------------------------------
-- Listings
---------------------------------------------------------------------------
-- Takes `need` units from the listings, cheapest first. rows = { { unit =
-- copper per unit, quantity = units, whole = true for an auction that can
-- only be bought whole (an item, not a commodity), price = its buyout } },
-- sorted by unit price, other sellers only. `skip` units are already
-- taken by another line of the same plan (from the cheapest; a whole
-- auction is always taken whole, so skip ends on a row's edge). Returns the
-- cost, the units taken (a whole auction can bring more than needed) and
-- the highest unit price taken (nil when nothing was taken).
function CP.TakeRows(rows, need, skip)
	local cost, taken, highest = 0, 0, nil
	skip = skip or 0
	for _, row in ipairs(rows or {}) do
		if taken >= need then break end
		local quantity = row.quantity or 0
		if skip > 0 and quantity > 0 then
			local gone = min(skip, quantity)
			skip = skip - gone
			quantity = row.whole and (gone > 0 and 0 or quantity) or quantity - gone
		end
		if quantity > 0 and row.unit and row.unit > 0 then
			if row.whole then
				cost = cost + (row.price or row.unit * quantity)
				taken = taken + quantity
			else
				local take = min(quantity, need - taken)
				cost = cost + take * row.unit
				taken = taken + take
			end
			highest = max(highest or 0, row.unit)
		end
	end
	return cost, taken, highest
end

-- What one unit you own is worth: the lowest of the current listing, the
-- usual price and a vendor's price. Nil without any of them.
function CP.Value(info)
	local value
	local lowest = info.rows and info.rows[1] and info.rows[1].unit
	for _, price in ipairs({ lowest or false, info.lowest or false, info.usual or false, info.vendor or false }) do
		if price and price > 0 and (not value or price < value) then value = price end
	end
	return value
end

---------------------------------------------------------------------------
-- One material of a plan
---------------------------------------------------------------------------
-- ctx.info(itemID) -> { rows (what can be bought), lowest (the lowest of
-- all other sellers' listings), usual, vendor, have, bags and mail (of have:
-- in the bags and in the mail, the rest in the bank), name, vendorMarked,
-- unchecked (not searched in this check) };
-- ctx.smelt(itemID)
-- -> a learned recipe that makes it, or nil. `used` counts what the plan
-- already took: used[itemID] of your stock, used["rows" .. itemID] units of
-- the listings (two lines of one item never buy the same listing).
-- Returns a line:
--   { id, need, have, haveValue, buy (units still needed after your stock),
--     source = "stock" | "ah" | "vendor" | "smelt", cost (all of it, your
--     stock at its value included), buyCost, quantity and maxUnit (ah: units
--     to buy and the highest unit price), sub (smelt: the ore lines), crafts,
--     recipe, short (no way to get it all), available (ah units there),
--     fromBags and fromBank (your stock used: the bags first, then the bank),
--     spare (smelt: units made beyond the need),
--     marked (the player buys it at a vendor), estimated (marked, but no
--     vendor price known: the auction price stands in), unpriced }
function CP.Material(ctx, itemID, need, depth, used)
	local info = ctx.info(itemID) or {}
	local line = { id = itemID, need = need, have = 0, haveValue = 0, buy = 0, buyCost = 0, cost = 0, name = info.name,
		unchecked = info.unchecked }
	-- ownUse off: the plan counts as if you had none of it.
	local stock = ctx.settings.ownUse == false and 0 or max(0, (info.have or 0) - (used[itemID] or 0))
	local have = min(stock, need)
	used[itemID] = (used[itemID] or 0) + have
	line.have = have
	-- The bags first, then the bank, then what is in the mail (bought and
	-- not taken yet), in the order the plan uses them.
	local bags = info.bags or info.have or 0
	local mail = info.mail or 0
	local bank = max(0, (info.have or 0) - bags - mail)
	local bagsUsed, bankUsed = used["bags" .. itemID] or 0, used["bank" .. itemID] or 0
	line.fromBags = max(0, min(have, bags - bagsUsed))
	line.fromBank = max(0, min(have - line.fromBags, bank - bankUsed))
	line.fromMail = have - line.fromBags - line.fromBank
	used["bags" .. itemID] = bagsUsed + line.fromBags
	used["bank" .. itemID] = bankUsed + line.fromBank
	if have > 0 and not ctx.settings.ownFree then
		local value = CP.Value(info)
		line.haveValue = have * (value or 0)
		line.unvalued = value == nil
	end
	local rest = need - have
	line.buy = rest
	if rest <= 0 then
		line.source, line.cost = "stock", line.haveValue
		return line
	end
	if info.vendorMarked then
		-- The player buys it at a vendor: never from the auction house.
		local unit, estimated = info.vendor, false
		if not (unit and unit > 0) then
			local lowest = info.rows and info.rows[1] and info.rows[1].unit
			unit = lowest and info.usual and min(lowest, info.usual) or lowest or info.usual
			estimated = true
		end
		line.source, line.marked, line.estimated, line.unpriced = "vendor", true, estimated, unit == nil
		line.vendorUnit = unit and ceil(unit) or nil
		line.buyCost = (line.vendorUnit or 0) * rest
		line.cost = line.haveValue + line.buyCost
		return line
	end
	local best
	if info.vendor and info.vendor > 0 then best = { source = "vendor", cost = rest * info.vendor, unit = info.vendor } end
	local rowsKey = "rows" .. itemID
	local ahCost, taken, highest = CP.TakeRows(info.rows, rest, used[rowsKey])
	line.available = taken
	if taken >= rest and (not best or ahCost < best.cost) then
		best = { source = "ah", cost = ahCost, quantity = taken, maxUnit = ceil(highest) }
	end
	local recipe = depth == 0 and ctx.smelt and ctx.smelt(itemID)
	if recipe and (recipe.count or 0) > 0 then
		local crafts = ceil(rest / recipe.count)
		local subUsed, subs, cost, whole = Copy(used), {}, 0, true
		for _, reagent in ipairs(recipe.reagents or {}) do
			local sub = CP.Material(ctx, reagent.id, reagent.count * crafts, depth + 1, subUsed)
			subs[#subs + 1] = sub
			cost = cost + sub.cost
			if sub.short then whole = false end
		end
		if whole and #subs > 0 and (not best or cost < best.cost) then
			best = { source = "smelt", cost = cost, sub = subs, crafts = crafts, recipe = recipe, used = subUsed,
				spare = crafts * recipe.count - rest }
		end
	end
	if not best then
		line.short, line.cost = true, line.haveValue
		return line
	end
	line.source, line.buyCost, line.cost = best.source, best.cost, line.haveValue + best.cost
	line.quantity, line.maxUnit, line.vendorUnit = best.quantity, best.maxUnit, best.unit
	line.sub, line.crafts, line.recipe, line.spare = best.sub, best.crafts, best.recipe, best.spare
	if best.used then
		for key, value in pairs(best.used) do used[key] = value end
	elseif best.source == "ah" then
		used[rowsKey] = (used[rowsKey] or 0) + best.quantity
	end
	return line
end

-- What the plan's auction house purchases cost as planned (smelted ore
-- included).
local function AuctionCost(line)
	if line.source == "ah" then return line.buyCost end
	local cost = 0
	if line.source == "smelt" then
		for _, sub in ipairs(line.sub) do cost = cost + AuctionCost(sub) end
	end
	return cost
end

---------------------------------------------------------------------------
-- The product
---------------------------------------------------------------------------
-- What one unit of the product brings: the lower of the current lowest
-- price after the undercut (ctx.undercut, Quick Sell's rule) and the usual
-- price, less the cut. deposit (ctx.deposit, per unit) comes back with the
-- sale and is only at risk when the auction runs out. Nil when it has no
-- price at all. offers/units: other sellers' listings now (nil when
-- the product was not searched).
function CP.Revenue(ctx, itemID)
	local info = ctx.info(itemID) or {}
	local lowest = info.rows and info.rows[1] and info.rows[1].unit
	-- info.lowest: the lowest of all other sellers' listings, also those no
	-- one can buy as a material (an item stack): they still undercut a sale.
	if info.lowest and (not lowest or info.lowest < lowest) then lowest = info.lowest end
	local quick = lowest and ctx.undercut and ctx.undercut(floor(lowest), itemID) or (lowest and floor(lowest)) or nil
	local usual = info.usual and info.usual > 0 and info.usual or nil
	local price
	if quick and usual then price = min(quick, usual) else price = quick or usual end
	if not price or price <= 0 then return nil end
	local cut = ctx.cut or CP.UNKNOWN_CUT
	local deposit = ctx.deposit and ctx.deposit(itemID) or 0
	return { price = price, quick = quick, usual = usual, cut = cut, deposit = deposit, unchecked = info.unchecked,
		net = floor(price * (1 - cut)), offers = info.offers, units = info.units }
end

---------------------------------------------------------------------------
-- Plans
---------------------------------------------------------------------------
-- recipe = { id, name, result (item ID), count (made per craft), reagents =
-- { { id, count } } }. A plan for `crafts` crafts.
function CP.Plan(ctx, recipe, crafts, revenue)
	local used = {}
	local plan = { recipe = recipe, crafts = crafts, units = crafts * (recipe.count or 1), materials = {}, cost = 0 }
	local auction = 0
	for _, reagent in ipairs(recipe.reagents or {}) do
		local line = CP.Material(ctx, reagent.id, reagent.count * crafts, 0, used)
		plan.materials[#plan.materials + 1] = line
		plan.cost = plan.cost + line.cost
		auction = auction + AuctionCost(line)
		if line.short then plan.short = true end
		-- A vendor item without any price (cost 0) or your own stock without
		-- any price (valued at 0): the plan's profit is not sure.
		local function Flags(entry)
			if entry.unpriced then plan.unpriced = true end
			if entry.unvalued then plan.unvalued = true end
			for _, sub in ipairs(entry.sub or {}) do Flags(sub) end
		end
		Flags(line)
	end
	plan.revenue = floor(plan.units * revenue.net)
	plan.profit = plan.revenue - plan.cost
	if plan.cost > 0 then
		plan.margin = plan.profit * 100 / plan.cost
	else
		plan.margin = plan.profit > 0 and HUGE or 0
	end
	plan.perUnit = plan.units > 0 and plan.profit / plan.units or 0
	-- The deposit of one round: lost only when nothing sells. A warning when
	-- one such round eats half the profit per item or more.
	plan.deposit = revenue.deposit or 0
	plan.depositRisk = plan.deposit * plan.units
	plan.depositWarn = plan.deposit > 0 and plan.deposit >= 0.5 * max(plan.perUnit, 0)
	-- The worst case: every unit on the buy list at its order's maxUnit (the
	-- highest unit price planned for that item over all its lines).
	local _, total = CP.Orders(plan)
	plan.worstCost = plan.cost - auction + total
	plan.worstProfit = plan.revenue - plan.worstCost
	return plan
end

-- Both thresholds, and still a profit at the buy list's highest prices.
function CP.Good(plan, settings)
	if plan.short or plan.unpriced or plan.profit <= 0 or plan.worstProfit <= 0 then return false end
	if plan.margin < (settings.minMargin or 0) then return false end
	return plan.perUnit >= (settings.minCopper or 0)
end

-- Why a plan is not good, in one word: "short" (materials missing), "loss"
-- (no profit), "risk" (a loss if every purchase costs its highest price),
-- "margin" (under the least margin), "gold" (under the least profit per
-- item). Nil for a good plan. The margin goes first when both miss.
function CP.Reason(plan, settings)
	if plan.short then return "short" end
	if plan.unpriced then return "vendorprice" end
	if plan.profit <= 0 then return "loss" end
	if plan.worstProfit <= 0 then return "risk" end
	if plan.margin < (settings.minMargin or 0) then return "margin" end
	if plan.perUnit < (settings.minCopper or 0) then return "gold" end
end

-- A plan the player may buy for although it misses a threshold: it has
-- every material, a profit, and a profit at the buy list's highest prices.
function CP.Profitable(plan)
	return not plan.short and not plan.unpriced and plan.profit > 0 and plan.worstProfit > 0
end

-- One recipe: { recipe, status = "good" | "unprofitable" | "short" |
-- "noprice" | "soulbound", plan (the chosen crafts; otherwise the anyway
-- plan, or one craft to show why not), revenue, offers, limit = "max" |
-- "material" | "price" (what kept the number of crafts down), reason
-- (CP.Reason of one craft, or the status: why it is not good), anyway (an
-- unprofitable recipe's largest plan up to the most crafts that is still
-- CP.Profitable, nil when none), plans = { [crafts] = plan } (every number
-- of crafts counted, up to the first one with materials missing) }.
function CP.Evaluate(ctx, recipe)
	local settings = ctx.settings
	local result = { recipe = recipe }
	if ctx.bound and ctx.bound(recipe.result) then
		result.status, result.reason = "soulbound", "soulbound"
		return result
	end
	local revenue = CP.Revenue(ctx, recipe.result)
	result.revenue = revenue
	if not revenue then
		result.status, result.reason = "noprice", "noprice"
		return result
	end
	result.offers = revenue.offers
	local best, first, why, anyway = nil, nil, {}, nil
	result.plans = {}
	for crafts = 1, settings.maxCrafts do
		local plan = CP.Plan(ctx, recipe, crafts, revenue)
		result.plans[crafts] = plan
		first = first or plan
		if plan.short then
			why[crafts] = "material"
			break
		end
		if CP.Good(plan, settings) then best = plan else why[crafts] = "price" end
		if CP.Profitable(plan) then anyway = plan end
	end
	if revenue.unchecked then
		-- The product's price was not searched in this check (the search
		-- failed or was skipped): shown, never bought for.
		result.status, result.reason, result.plan = "unchecked", "unchecked", best or anyway or first
		return result
	end
	if best then
		result.status, result.plan = "good", best
		result.limit = best.crafts >= settings.maxCrafts and "max" or why[best.crafts + 1] or "price"
	else
		result.status = first.short and "short" or "unprofitable"
		result.reason = CP.Reason(first, settings)
		result.anyway = anyway
		result.plan = anyway or first
	end
	return result
end

-- The plan for a number of crafts the player picked, and whether it is
-- "good" (both thresholds) or "anyway" (a profit, also at the highest
-- prices, every material there). Nil when that number may not be bought.
function CP.Choice(result, crafts, settings)
	local plan = result and result.plans and result.plans[crafts]
	if not plan or plan.short then return end
	if result.status ~= "good" and result.status ~= "unprofitable" then return end
	if CP.Good(plan, settings) then return plan, "good" end
	if CP.Profitable(plan) then return plan, "anyway" end
end

-- The most crafts the picker offers: the largest number with a choice.
function CP.MostChoice(result, settings)
	local most = 0
	for crafts in pairs(result and result.plans or {}) do
		if crafts > most and CP.Choice(result, crafts, settings) then most = crafts end
	end
	return most
end

-- Every recipe, good plans first (largest profit first), then the rest.
function CP.Rank(ctx, recipes)
	local list = {}
	for _, recipe in ipairs(recipes or {}) do list[#list + 1] = CP.Evaluate(ctx, recipe) end
	return CP.Sort(list)
end

-- The ranking's order (in place): good plans first, largest profit first.
function CP.Sort(list)
	table.sort(list, function(a, b)
		if a.status ~= b.status then return ORDER[a.status] < ORDER[b.status] end
		local pa, pb = a.plan and a.plan.profit or -HUGE, b.plan and b.plan.profit or -HUGE
		if pa ~= pb then return pa > pb end
		return tostring(a.recipe.name or a.recipe.id) < tostring(b.recipe.name or b.recipe.id)
	end)
	return list
end

---------------------------------------------------------------------------
-- Searches, smelting, the buy list and the Sniper's gold
---------------------------------------------------------------------------
-- A learned recipe for each item it makes (the first one found), for
-- materials you can smelt yourself.
function CP.SmeltMap(recipes)
	local map = {}
	for _, recipe in ipairs(recipes or {}) do
		if recipe.result and not map[recipe.result] and #(recipe.reagents or {}) > 0 then map[recipe.result] = recipe end
	end
	return map
end

-- The items "Check profit" searches, each once: every product that is not
-- bound (bound(itemID) == true), its materials, and the materials of a
-- material you can smelt.
function CP.SearchItems(recipes, bound, smelt)
	local list, seen = {}, {}
	local function Add(itemID)
		if itemID and not seen[itemID] then
			seen[itemID] = true
			list[#list + 1] = itemID
		end
	end
	for _, recipe in ipairs(recipes or {}) do
		if not (bound and bound(recipe.result)) then
			Add(recipe.result)
			for _, reagent in ipairs(recipe.reagents or {}) do
				Add(reagent.id)
				local sub = smelt and smelt[reagent.id]
				if sub and sub ~= recipe then
					for _, ore in ipairs(sub.reagents or {}) do Add(ore.id) end
				end
			end
		end
	end
	return list
end

-- The plan's auction house purchases as Sniper buy list orders ({ itemID,
-- quantity, maxUnit, name }, one per item), the most they may cost (the sum
-- of maxUnit x quantity) and the vendor purchases ({ itemID, quantity,
-- cost, name }), which stay the player's own errand.
function CP.Orders(plan)
	local orders, byItem, vendor, total = {}, {}, {}, 0
	local function Add(line)
		if line.source == "ah" and (line.quantity or 0) > 0 then
			local order = byItem[line.id]
			if not order then
				order = { itemID = line.id, quantity = 0, maxUnit = 0, name = line.name }
				byItem[line.id] = order
				orders[#orders + 1] = order
			end
			order.quantity = order.quantity + line.quantity
			order.maxUnit = max(order.maxUnit, line.maxUnit)
		elseif line.source == "vendor" then
			vendor[#vendor + 1] = { itemID = line.id, quantity = line.buy, cost = line.buyCost, name = line.name }
		elseif line.source == "smelt" then
			for _, sub in ipairs(line.sub or {}) do Add(sub) end
		end
	end
	for _, line in ipairs(plan and plan.materials or {}) do Add(line) end
	for _, order in ipairs(orders) do total = total + order.maxUnit * order.quantity end
	return orders, total, vendor
end

-- Does the buy list fit the Sniper's session? room = { left (copper the
-- session limit still allows), spent (copper spent this session), money
-- (copper you carry, nil = unknown) }. Returns { fits, sessionShort,
-- moneyShort, raiseTo (gold: the session limit that would fit) }.
function CP.Budget(total, room)
	local out = { total = total, sessionShort = max(0, total - (room.left or 0)), moneyShort = 0 }
	if room.money then out.moneyShort = max(0, total - room.money) end
	if out.sessionShort > 0 then out.raiseTo = ceil(((room.spent or 0) + total) / COPPER_PER_GOLD) end
	out.fits = out.sessionShort == 0 and out.moneyShort == 0
	return out
end
