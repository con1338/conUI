-- Offline test for the Crafting Profit tab: the sums in
-- EldoUI/Modules/CraftProfit.lua and the check, buy list and Sniper limit
-- in EldoUI/Modules/Auction.lua. Run from the repository root:
--   lua5.1 tools/auction/test_crafting_profit.lua
-- CraftProfit.lua is loaded as it is. From Auction.lua the real code is cut
-- out between fixed markers (a renamed part makes the test fail instead of
-- testing a stale copy): the throttle and the item price search ("local
-- waiter, poll" up to the panel) and the page's core ("-- Crafting profit
-- core: begin" / "-- Crafting profit core: end"). The auction house is the
-- same kind of model of C_AuctionHouse as in test_sniper.lua: searches
-- answer when the test says so, and every protected call is recorded.
-- Checked:
--   * materials cost the listings row by row from the cheapest, not an
--     average; whole auctions of items are bought whole
--   * your own stock is used first at its market value (or free, when the
--     player says so)
--   * smelting ore when it is cheaper than buying bars, only with a learned
--     smelting recipe
--   * vendor materials at the vendor price, off the buy list
--   * the conservative sale price (the lower of the undercut lowest listing
--     and the usual price), the house's cut (15 % when unknown), the deposit
--   * both thresholds (margin and gold per item), the most crafts, fewer
--     crafts when listings run out or get dearer, still a profit at the buy
--     list's highest prices
--   * soulbound products and products without a price are left out
--   * the buy list's maxUnit and total, the Sniper's session limit hint and
--     the raise to exactly what the buy list needs
--   * the check: each item searched once, the throttle, stop on Cancel and
--     when the auction window closes, a failed search once more
--   * nothing in the calculator or the page core buys, bids, confirms,
--     posts or cancels; the page reaches its actions only from clicks
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/auction/") or "./"

local function ReadFile(path)
	local file = assert(io.open(ROOT .. path, "rb"), "can't open " .. path)
	local text = file:read("*a")
	file:close()
	return (text:gsub("\r\n", "\n"))
end

local function Between(text, first, last, where)
	local from = text:find(first, 1, true)
	assert(from, where .. ": marker not found: " .. first)
	local to = text:find(last, from + #first, true)
	assert(to, where .. ": end marker not found after " .. first .. ": " .. last)
	return text:sub(from, to - 1)
end

local AUCTION = ReadFile("EldoUI/Modules/Auction.lua")
local CRAFTPROFIT = ReadFile("EldoUI/Modules/CraftProfit.lua")
-- The calculator's code without its comments (which may name what it never calls).
local CRAFTPROFIT_CODE = CRAFTPROFIT:gsub("%-%-[^\n]*", "")
local SEARCH = Between(AUCTION, "local waiter, poll", "-- Panel on top of Blizzard's auction window", "Auction.lua search")
local CORE = Between(AUCTION, "-- Crafting profit core: begin", "-- Crafting profit core: end", "Auction.lua crafting core")
local PAGE = Between(AUCTION, "-- Crafting profit core: begin", "---------------------------------------------------------------------------\n-- Events", "Auction.lua crafting page")

local passed, failed = 0, 0
local function Check(name, ok, detail)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL " .. name .. (detail ~= nil and (": " .. tostring(detail)) or ""))
	end
end

local function LoadCraftProfit()
	local E = {}
	local chunk = assert(loadstring(CRAFTPROFIT, "@EldoUI/Modules/CraftProfit.lua"))
	chunk("EldoUI", E)
	return E.CraftProfit
end
local CP = LoadCraftProfit()

---------------------------------------------------------------------------
-- Static checks: no auction action from the calculator or the page
---------------------------------------------------------------------------
do
	local actions = { "PlaceBid", "StartCommoditiesPurchase", "ConfirmCommoditiesPurchase", "PostCommodity", "PostItem",
		"CancelAuction", "CancelCommoditiesPurchase", "CancelSell", "ReplicateItems", "SendBrowseQuery" }
	for _, api in ipairs(actions) do
		Check("static: CraftProfit.lua never names " .. api, not CRAFTPROFIT_CODE:find(api, 1, true))
		Check("static: the Crafting page never names " .. api, not PAGE:find(api, 1, true))
	end
	Check("static: CraftProfit.lua never touches the auction house", not CRAFTPROFIT_CODE:find("C_AuctionHouse", 1, true)
		and not CRAFTPROFIT_CODE:find("AH%.") and not CRAFTPROFIT_CODE:find("SearchItem%(") and not CRAFTPROFIT_CODE:find("SetBuyList%(")
		and not CRAFTPROFIT_CODE:find("E%.modules"))
	for _, call in ipairs({ "Sniper:%w+%(", "Sniper%.%w+%(", "SnipeBinding", ":Press%(", ":Step%(", ":Buy%(", ":Confirm%(", ":Post%(" }) do
		Check("static: the Crafting page never calls " .. call, not PAGE:find(call))
	end
	-- The page's one search call, and the buy list as its only way to the Sniper.
	local searches = 0
	for _ in PAGE:gmatch("M:SearchItem%(") do searches = searches + 1 end
	Check("static: the page searches in one place only", searches == 1, searches)
	Check("static: the page hands purchases only to the crafting buy list",
		select(2, PAGE:gsub('M:SetBuyList%("crafting"', "")) == 2 and select(2, PAGE:gsub("SetBuyList", "")) == 2)
	-- Check, MakeBuyList, RaiseLimit and Pin only from a click: each call
	-- stands in the handler of the last SetScript before it, an OnClick.
	for _, action in ipairs({ "Check", "MakeBuyList", "RaiseLimit", "Pin" }) do
		local count, handler = 0, nil
		for line in (AUCTION .. "\n"):gmatch("([^\n]*)\n") do
			handler = line:match(':SetScript%("(%w+)"') or (line:match("^%s*function ") and "function") or handler
			if line:find("Crafting:" .. action .. "(", 1, true) and not line:match("^%s*function ") then
				count = count + 1
				Check("static: Crafting:" .. action .. " only from OnClick", handler == "OnClick", line)
			end
		end
		Check("static: Crafting:" .. action .. " has its button", count == 1, count)
	end
	local inCore = 0
	for line in CORE:gmatch("[^\n]+") do
		if (line:find("self:Check(", 1, true) or line:find("Crafting:Check(", 1, true)) and not line:match("^%s*function ") then inCore = inCore + 1 end
	end
	Check("static: the check is not started inside the core", inCore == 0, inCore)
	Check("static: closing the window stops the check",
		Between(AUCTION, "function M:OnAuctionHouseClosed()", "local AH_EVENTS", "close"):find("Crafting:OnClosed()", 1, true) ~= nil)
	Check("static: the module going off stops the check",
		Between(AUCTION, "function M:OnDisable()", "function M:OnProfileChanged()", "disable"):find("Crafting:Stop()", 1, true) ~= nil)
	Check("static: the tab is one of EldoUI's auction tabs", AUCTION:find('local TABS = { "Shopping", "Selling", "Cancelling", "Sniper", "Crafting" }', 1, true) ~= nil)
	Check("static: CraftProfit.lua loads before Auction.lua",
		ReadFile("EldoUI/EldoUI.toc"):find("Modules\\CraftProfit.lua\nModules\\Auction.lua", 1, true) ~= nil)
end

---------------------------------------------------------------------------
-- The calculator
---------------------------------------------------------------------------
local ORE, BAR, COAL, FLUX, STONE = 2772, 3575, 3857, 3466, 7912
local HELM, MAIL, BOUND, NOPRICE, SPEAR = 7914, 7915, 7916, 7917, 7918
local GOLD, SILVER = 10000, 100

local function Rows(list)
	local rows = {}
	for _, pair in ipairs(list) do rows[#rows + 1] = { unit = pair[1], quantity = pair[2] } end
	return rows
end

-- A small world: info[itemID] = { rows, usual, vendor, have }, recipes,
-- bound products, smelting recipes, cut and deposit.
local function NewCtx(info, settings)
	local ctx = {
		settings = CP.Settings(settings),
		cut = 0.05,
		undercut = function(price) return price - 1 end,
		deposit = function() return 0 end,
		bound = function(itemID) return itemID == BOUND end,
		smeltMap = {},
	}
	ctx.smelt = function(itemID) return ctx.smeltMap[itemID] end
	ctx.info = function(itemID) return info[itemID] end
	return ctx
end

local SMELT_IRON = { id = 3307, name = "Smelt Iron", result = BAR, count = 1, reagents = { { id = ORE, count = 1 } } }
local HELMET = { id = 9001, name = "Iron Helm", result = HELM, count = 1, reagents = { { id = BAR, count = 4 }, { id = COAL, count = 1 } } }

-- Row by row: never the average of the listings.
do
	local rows = Rows({ { 100, 3 }, { 150, 2 }, { 300, 10 } })
	local cost, taken, highest = CP.TakeRows(rows, 4)
	Check("rows: 4 units cost 3 x 100 + 1 x 150", cost == 450 and taken == 4 and highest == 150, cost)
	cost, taken, highest = CP.TakeRows(rows, 6)
	Check("rows: 6 units reach the 300 row", cost == 300 + 300 + 300 and highest == 300, cost)
	cost, taken = CP.TakeRows(rows, 20)
	Check("rows: no more than is listed", taken == 15 and cost == 300 + 300 + 3000, taken)
	local whole = { { unit = 50, quantity = 5, whole = true, price = 250 } }
	cost, taken = CP.TakeRows(whole, 3)
	Check("rows: an item's auction is bought whole", cost == 250 and taken == 5, cost)
	local ctx = NewCtx({ [BAR] = { rows = rows } })
	local line = CP.Material(ctx, BAR, 4, 0, {})
	Check("material: listing rows, not the average (4 bars = 450)", line.source == "ah" and line.cost == 450 and line.maxUnit == 150, line.cost)
	line = CP.Material(ctx, BAR, 16, 0, {})
	Check("material: more than is listed is short", line.short == true and line.available == 15)
end

-- Your own stock: used first, at its market value.
do
	local info = { [BAR] = { rows = Rows({ { 120, 10 } }), usual = 100, have = 3 } }
	local line = CP.Material(NewCtx(info), BAR, 5, 0, {})
	Check("stock: used first", line.have == 3 and line.quantity == 2, line.have)
	Check("stock: at market value (the lower of 120 now and the usual 100)", line.haveValue == 300, line.haveValue)
	Check("stock: the cost holds the stock's value and the purchase", line.cost == 300 + 240, line.cost)
	local free = CP.Material(NewCtx(info, { ownFree = true }), BAR, 5, 0, {})
	Check("stock: free only when the player says so", free.haveValue == 0 and free.cost == 240, free.cost)
	local enough = CP.Material(NewCtx(info), BAR, 2, 0, {})
	Check("stock: enough in the bags buys nothing", enough.source == "stock" and enough.buy == 0 and enough.cost == 200)
	local used = { [BAR] = 3 }
	local again = CP.Material(NewCtx(info), BAR, 2, 0, used)
	Check("stock: what one line used is not used twice", again.have == 0 and again.quantity == 2)
	Check("defaults: margin 20 %, 1 gold, 5 crafts, own materials not free", CP.DEFAULTS.minMargin == 20 and CP.DEFAULTS.minGold == 1
		and CP.DEFAULTS.maxCrafts == 5 and CP.DEFAULTS.ownFree == false)
end

-- Smelting against buying bars.
do
	local info = { [BAR] = { rows = Rows({ { 500, 50 } }) }, [ORE] = { rows = Rows({ { 200, 50 } }) } }
	local ctx = NewCtx(info)
	local line = CP.Material(ctx, BAR, 4, 0, {})
	Check("smelt: without the learned recipe the bars are bought", line.source == "ah" and line.cost == 2000)
	ctx.smeltMap[BAR] = SMELT_IRON
	line = CP.Material(ctx, BAR, 4, 0, {})
	Check("smelt: ore and smelting when cheaper", line.source == "smelt" and line.cost == 800 and line.crafts == 4, line.source)
	Check("smelt: the ore line under it", line.sub and line.sub[1].id == ORE and line.sub[1].quantity == 4 and line.sub[1].maxUnit == 200)
	info[BAR].rows = Rows({ { 150, 50 } })
	line = CP.Material(ctx, BAR, 4, 0, {})
	Check("smelt: bars when they are cheaper than ore", line.source == "ah" and line.cost == 600)
	info[BAR].rows = Rows({ { 500, 2 } })
	info[BAR].have = 1
	info[ORE].have = 2
	line = CP.Material(ctx, BAR, 4, 0, {})
	Check("smelt: your own ore counts too, at its value", line.source == "smelt" and line.sub[1].have == 2 and line.sub[1].quantity == 1, line.source)
	local orders = CP.Orders({ materials = { line } })
	Check("smelt: the buy list holds the ore, not the bars", #orders == 1 and orders[1].itemID == ORE and orders[1].quantity == 1)
end

-- Vendor materials.
do
	local info = { [COAL] = { rows = Rows({ { 600, 20 } }), vendor = 500 } }
	local line = CP.Material(NewCtx(info), COAL, 2, 0, {})
	Check("vendor: at the vendor price when cheaper", line.source == "vendor" and line.cost == 1000 and line.vendorUnit == 500)
	local orders, total, vendor = CP.Orders({ materials = { line } })
	Check("vendor: not on the buy list, but named", #orders == 0 and total == 0 and #vendor == 1 and vendor[1].quantity == 2 and vendor[1].cost == 1000)
	info[COAL].rows = Rows({ { 400, 20 } })
	line = CP.Material(NewCtx(info), COAL, 2, 0, {})
	Check("vendor: the auction house when it is cheaper", line.source == "ah" and line.cost == 800)
	info[FLUX] = { vendor = 300 }
	line = CP.Material(NewCtx(info), FLUX, 3, 0, {})
	Check("vendor: never short when a vendor sells it", line.source == "vendor" and not line.short and line.cost == 900)
end

-- The conservative sale price.
do
	local info = { [HELM] = { rows = Rows({ { 10000, 1 }, { 12000, 1 } }), usual = 9000, offers = 2, units = 2 } }
	local ctx = NewCtx(info)
	ctx.deposit = function() return 100 end
	local revenue = CP.Revenue(ctx, HELM)
	Check("revenue: the usual price when it is lower", revenue.price == 9000 and revenue.quick == 9999, revenue.price)
	Check("revenue: less the cut and the deposit", revenue.net == math.floor(9000 * 0.95) - 100, revenue.net)
	info[HELM].usual = 12000
	revenue = CP.Revenue(ctx, HELM)
	Check("revenue: the undercut listing when it is lower", revenue.price == 9999, revenue.price)
	info[HELM].usual = nil
	ctx.cut = nil
	revenue = CP.Revenue(ctx, HELM)
	Check("revenue: an unknown house keeps 15 %", revenue.cut == 0.15 and revenue.net == math.floor(9999 * 0.85) - 100, revenue.net)
	Check("revenue: the listings of others show the competition", revenue.offers == 2 and revenue.units == 2)
	info[HELM] = { rows = {}, usual = nil }
	Check("revenue: no listing and no usual price, no price", CP.Revenue(ctx, HELM) == nil)
	info[HELM] = { usual = 5000 }
	revenue = CP.Revenue(ctx, HELM)
	Check("revenue: the usual price alone when nobody lists it", revenue and revenue.price == 5000 and revenue.offers == nil)
end

-- Plans: both thresholds, the most crafts, scarce and dearer listings,
-- soulbound and unpriced products.
local function HelmWorld(helmPrice, barRows, settings)
	local info = {
		[HELM] = { rows = Rows({ { helmPrice, 3 } }), usual = helmPrice + 1, offers = 3, units = 3 },
		[BAR] = { rows = Rows(barRows) },
		[COAL] = { vendor = 500 },
	}
	return NewCtx(info, settings), info
end

do
	-- One helm: 4 bars at 1g + coal 5s = 4.05g; it sells at 6g - 1c, less 5 %.
	local ctx = HelmWorld(6 * GOLD, { { GOLD, 100 } })
	local result = CP.Evaluate(ctx, HELMET)
	local net = math.floor((6 * GOLD - 1) * 0.95)
	Check("plan: good", result.status == "good", result.status)
	Check("plan: the most crafts (5)", result.plan.crafts == 5 and result.limit == "max", result.plan.crafts)
	Check("plan: cost, revenue and profit", result.plan.cost == 5 * (4 * GOLD + 500) and result.plan.revenue == 5 * net
		and result.plan.profit == 5 * net - 5 * (4 * GOLD + 500), result.plan.profit)
	ctx.settings = CP.Settings({ maxCrafts = 3 })
	Check("plan: the most crafts follow the setting", CP.Evaluate(ctx, HELMET).plan.crafts == 3)
	-- Only 9 bars listed: two crafts.
	ctx = HelmWorld(6 * GOLD, { { GOLD, 9 } })
	result = CP.Evaluate(ctx, HELMET)
	Check("plan: fewer crafts when the materials run out", result.status == "good" and result.plan.crafts == 2 and result.limit == "material",
		result.plan.crafts)
	-- Cheap bars for two crafts, then dear ones: two crafts.
	ctx = HelmWorld(6 * GOLD, { { GOLD, 8 }, { 2 * GOLD, 100 } })
	result = CP.Evaluate(ctx, HELMET)
	Check("plan: fewer crafts when dearer listings miss the thresholds", result.plan.crafts == 2 and result.limit == "price", result.plan.crafts)
	-- No bars at all: short.
	ctx = HelmWorld(6 * GOLD, {})
	result = CP.Evaluate(ctx, HELMET)
	Check("plan: no materials, short", result.status == "short" and result.plan.crafts == 1)
end

do
	-- Margin: 4.05g cost; at 5g the profit per helm is 0.7 g (17 %): neither threshold.
	local ctx = HelmWorld(5 * GOLD + 1, { { GOLD, 100 } })
	local result = CP.Evaluate(ctx, HELMET)
	Check("threshold: below both, not worth it", result.status == "unprofitable", result.status)
	-- The margin alone: 0 gold per item asked, 20 % margin missed.
	ctx.settings = CP.Settings({ minGold = 0 })
	Check("threshold: the margin alone holds it back", CP.Evaluate(ctx, HELMET).status == "unprofitable")
	ctx.settings = CP.Settings({ minGold = 0, minMargin = 10 })
	Check("threshold: a lower margin lets it through", CP.Evaluate(ctx, HELMET).status == "good")
	-- Cheap materials, a small product: 50 % margin but 0.5 g per item.
	local info = { [HELM] = { rows = Rows({ { 15 * SILVER * 100 / 100 * 10 + 1, 3 } }) }, [BAR] = { rows = Rows({ { 2500, 100 } }) },
		[COAL] = { vendor = 0 } }
	info[HELM].rows = Rows({ { 15001, 3 } })   -- sells at 1.5g, less 5 %: 1.425 g
	local small = NewCtx(info)
	local recipe = { id = 1, name = "Small", result = HELM, count = 1, reagents = { { id = BAR, count = 4 } } }   -- 1 g of bars
	local r = CP.Evaluate(small, recipe)
	Check("threshold: the margin is met (42 %)", r.plan.margin >= 20, r.plan.margin)
	Check("threshold: the gold per item is not (0.42 g)", r.status == "unprofitable" and r.plan.perUnit < GOLD, r.plan.perUnit)
	small.settings = CP.Settings({ minGold = 0 })
	Check("threshold: with 0 gold asked it is good", CP.Evaluate(small, recipe).status == "good")
end

do
	-- Soulbound and unpriced products.
	local ctx = HelmWorld(6 * GOLD, { { GOLD, 100 } })
	local bound = { id = 2, name = "Bound", result = BOUND, count = 1, reagents = { { id = BAR, count = 1 } } }
	local unpriced = { id = 3, name = "Unpriced", result = NOPRICE, count = 1, reagents = { { id = BAR, count = 1 } } }
	Check("left out: soulbound", CP.Evaluate(ctx, bound).status == "soulbound")
	Check("left out: no sale price", CP.Evaluate(ctx, unpriced).status == "noprice")
	local ranked = CP.Rank(ctx, { bound, unpriced, HELMET })
	Check("rank: good plans first, then the rest", ranked[1].recipe == HELMET and ranked[2].status == "noprice" and ranked[3].status == "soulbound")
	local items = CP.SearchItems({ bound, HELMET, SMELT_IRON }, ctx.bound, CP.SmeltMap({ SMELT_IRON }))
	local set = {}
	for _, id in ipairs(items) do set[id] = (set[id] or 0) + 1 end
	Check("search: a soulbound product is not searched", set[BOUND] == nil)
	Check("search: each item once", set[BAR] == 1 and set[ORE] == 1 and set[HELM] == 1 and set[COAL] == 1 and #items == 4, #items)
	local again = CP.SearchItems({ HELMET, { id = 4, result = SPEAR, count = 1, reagents = { { id = BAR, count = 2 } } } })
	Check("search: a material two recipes share once", #again == 4, #again)
end

-- The buy list: maxUnit, the total and the profit at the highest prices.
do
	local ctx = HelmWorld(6 * GOLD, { { 9000, 6 }, { 11000, 100 } })
	local result = CP.Evaluate(ctx, HELMET)
	local plan = result.plan
	local orders, total, vendor = CP.Orders(plan)
	Check("buy list: one order per item", #orders == 1 and orders[1].itemID == BAR, #orders)
	Check("buy list: the units the plan buys", orders[1].quantity == plan.crafts * 4, orders[1].quantity)
	local highest = plan.crafts * 4 > 6 and 11000 or 9000
	Check("buy list: maxUnit is the highest unit price the plan used", orders[1].maxUnit == highest, orders[1].maxUnit)
	Check("buy list: total = maxUnit x quantity", total == orders[1].maxUnit * orders[1].quantity, total)
	Check("buy list: the vendor's coal stays the player's errand", #vendor == 1 and vendor[1].itemID == COAL and vendor[1].quantity == plan.crafts)
	Check("buy list: still a profit at the highest prices", plan.worstProfit > 0 and plan.worstProfit <= plan.profit)
	-- Cheap first rows, a very dear last one: the plan stops before the
	-- dear one makes the worst case a loss.
	local risky = HelmWorld(6 * GOLD, { { 100, 4 }, { 15000, 100 } }, { minMargin = 0, minGold = 0 })
	local r = CP.Evaluate(risky, HELMET)
	Check("buy list: never a loss at maxUnit for every unit", r.plan.worstProfit > 0, r.plan.worstProfit)
end

-- One item on two lines of a plan (directly and inside a smelted bar):
-- the listings are shared, never bought twice.
do
	local STEEL = 3859
	local smeltSteel = { id = 3569, name = "Smelt Steel", result = STEEL, count = 1, reagents = { { id = BAR, count = 1 }, { id = COAL, count = 1 } } }
	local recipe = { id = 9100, name = "Steel Thing", result = HELM, count = 1, reagents = { { id = BAR, count = 2 }, { id = STEEL, count = 1 } } }
	local info = {
		[HELM] = { rows = Rows({ { 2000, 5 } }) },
		[BAR] = { rows = Rows({ { 10, 1 }, { 100, 1 } }) },
		[STEEL] = {},
		[COAL] = { vendor = 5 },
	}
	local ctx = NewCtx(info, { minMargin = 0, minGold = 0 })
	ctx.smeltMap[STEEL] = smeltSteel
	local revenue = CP.Revenue(ctx, HELM)
	local plan = CP.Plan(ctx, recipe, 1, revenue)
	Check("shared rows: 3 bars needed over two lines, 2 listed: short", plan.short == true, plan.short)
	Check("shared rows: not buildable", CP.Evaluate(ctx, recipe).status == "short", CP.Evaluate(ctx, recipe).status)
	-- Ten more bars at 200: the third bar costs 200, not 10 again.
	info[BAR].rows = Rows({ { 10, 1 }, { 100, 1 }, { 200, 10 } })
	plan = CP.Plan(ctx, recipe, 1, revenue)
	Check("shared rows: the third bar from the 200 row", not plan.short and plan.cost == 10 + 100 + 200 + 5, plan.cost)
	local orders, total = CP.Orders(plan)
	Check("shared rows: one merged order of 3 bars", #orders == 1 and orders[1].itemID == BAR and orders[1].quantity == 3, orders[1] and orders[1].quantity)
	Check("shared rows: the merged order's maxUnit is the highest planned price over both lines", orders[1].maxUnit == 200, orders[1].maxUnit)
	Check("shared rows: the worst case is the buy list's total", plan.worstCost == 5 + total and total == 600
		and plan.worstProfit == plan.revenue - plan.worstCost, plan.worstCost)
	-- The margin: at 400 copper a helm (380 after the cut) the true cost of
	-- 315 gives 20 %; counting the cheapest bar twice (125) would give 204 %.
	info[HELM].rows = Rows({ { 401, 5 } })
	ctx.settings = CP.Settings({ minMargin = 30, minGold = 0, maxCrafts = 1 })
	local r = CP.Evaluate(ctx, recipe)
	Check("shared rows: the margin from the dearer third bar misses 30 %", r.status == "unprofitable" and r.plan.margin < 30, r.plan.margin)
	-- A whole auction (an item) taken by one line is gone for the next.
	local whole = { { unit = 50, quantity = 2, whole = true, price = 100 }, { unit = 70, quantity = 2, whole = true, price = 140 } }
	local cost, taken = CP.TakeRows(whole, 1, 2)
	Check("shared rows: a whole auction taken before is skipped", cost == 140 and taken == 2, cost)
	cost, taken = CP.TakeRows(whole, 1, 1)
	Check("shared rows: a whole auction is never split between two lines", cost == 140 and taken == 2, cost)
	-- The smelted line first, the direct one after: the bars the smelting
	-- took are gone for the direct line too.
	local steelFirst = { id = 9101, name = "Steel First", result = HELM, count = 1, reagents = { { id = STEEL, count = 1 }, { id = BAR, count = 2 } } }
	info[BAR].rows = Rows({ { 10, 1 }, { 100, 1 } })
	ctx.settings = CP.Settings({ minMargin = 0, minGold = 0 })
	plan = CP.Plan(ctx, steelFirst, 1, revenue)
	Check("shared rows: smelting's bars count for the next line (short)", plan.short == true, plan.short)
	info[BAR].rows = Rows({ { 10, 1 }, { 100, 1 }, { 200, 10 } })
	plan = CP.Plan(ctx, steelFirst, 1, revenue)
	Check("shared rows: smelting first, then the direct bars at 100 and 200", plan.materials[2].buyCost == 300 and plan.materials[2].maxUnit == 200,
		plan.materials[2].buyCost)
end

-- The Sniper's session: the hint and the raise.
do
	local budget = CP.Budget(50 * GOLD, { left = 30 * GOLD, spent = 70 * GOLD, money = 1000 * GOLD })
	Check("session: 20 gold short", budget.sessionShort == 20 * GOLD and not budget.fits, budget.sessionShort)
	Check("session: raise to exactly spent + the buy list", budget.raiseTo == 120, budget.raiseTo)
	budget = CP.Budget(50 * GOLD + 1, { left = 30 * GOLD, spent = 70 * GOLD })
	Check("session: a raise rounds up to whole gold", budget.raiseTo == 121, budget.raiseTo)
	budget = CP.Budget(20 * GOLD, { left = 30 * GOLD, spent = 0, money = 10 * GOLD })
	Check("session: enough room, but not enough gold carried", budget.sessionShort == 0 and budget.moneyShort == 10 * GOLD
		and budget.raiseTo == nil and not budget.fits)
	budget = CP.Budget(20 * GOLD, { left = 30 * GOLD, spent = 0, money = 100 * GOLD })
	Check("session: it fits", budget.fits)
end

---------------------------------------------------------------------------
-- The page's core with a model of the auction house
---------------------------------------------------------------------------
local function NewWorld()
	local w = {
		now = 100, timers = {}, protected = {}, searches = {}, ready = true, money = 1000 * GOLD, visit = 1, shown = true,
		commodity = { [ORE] = true, [BAR] = true, [COAL] = true, [HELM] = false }, commodityRows = {}, itemRows = {},
		usual = {}, vendor = { [COAL] = 500 }, have = {}, buyLists = {}, statuses = {}, spent = 0, sessionGold = 100,
		bind = { [HELM] = 0, [BOUND] = 1 },
	}
	local function Protected(name)
		return function(...) w.protected[#w.protected + 1] = { name = name, args = { ... } }; return false end
	end
	local AH = {
		IsThrottledMessageSystemReady = function() return w.ready end,
		SendSearchQuery = function(itemKey) w.searches[#w.searches + 1] = { at = w.now, itemID = itemKey.itemID } end,
		SendSellSearchQuery = function(itemKey) w.searches[#w.searches + 1] = { at = w.now, itemID = itemKey.itemID } end,
		GetNumCommoditySearchResults = function(itemID) return #(w.commodityRows[itemID] or {}) end,
		GetCommoditySearchResultInfo = function(itemID, index) return w.commodityRows[itemID][index] end,
		GetNumItemSearchResults = function(itemKey) return #(w.itemRows[itemKey.itemID] or {}) end,
		GetItemSearchResultInfo = function(itemKey, index) return w.itemRows[itemKey.itemID][index] end,
		CalculateCommodityDeposit = function() return 15 end,
	}
	for _, name in ipairs({ "PlaceBid", "StartCommoditiesPurchase", "ConfirmCommoditiesPurchase", "PostCommodity", "PostItem",
		"CancelAuction", "CancelCommoditiesPurchase", "CancelSell", "ReplicateItems" }) do
		AH[name] = Protected(name)
	end
	local function Timer(seconds, fn, repeating)
		local timer = { at = w.now + seconds, every = repeating and seconds, fn = fn }
		function timer.Cancel(self) self.cancelled = true end
		w.timers[#w.timers + 1] = timer
		return timer
	end
	local C_Timer = {
		After = function(seconds, fn) Timer(seconds, fn, false) end,
		NewTicker = function(seconds, fn) return Timer(seconds, fn, true) end,
	}
	function w.Advance(seconds)
		local stop = w.now + seconds
		while true do
			local due
			for _, timer in ipairs(w.timers) do
				if not timer.cancelled and timer.at <= stop and (not due or timer.at < due.at) then due = timer end
			end
			if not due then break end
			w.now = math.max(w.now, due.at)
			if due.every then due.at = due.at + due.every else due.cancelled = true end
			due.fn()
		end
		w.now = stop
	end
	local function Whole(value, lowest)
		return type(value) == "number" and value >= lowest and value < math.huge and math.floor(value) == value
	end
	w.store = { known = { ["Tester - Realm"] = {
		Blacksmithing = { recipes = {
			[9001] = { name = "Iron Helm", out = HELM, n = 1, r = { { id = BAR, count = 4 }, { id = COAL, count = 1 } } },
			[9002] = { name = "Bound Thing", out = BOUND, n = 1, r = { { id = BAR, count = 2 } } },
		} },
		Mining = { recipes = { [3307] = { name = "Smelt Iron", out = BAR, n = 1, r = { { id = ORE, count = 1 } } } } },
	}, ["Other - Realm"] = { Tailoring = { recipes = { [1] = { name = "Cloth", out = 99, n = 1, r = { { id = 98, count = 1 } } } } } } } }
	local M = { active = true, db = { craftMinMargin = 20, craftMinGold = 1, craftMaxCrafts = 5, craftOwnFree = false, craftInterval = 2,
		duration = 2, snipeInterval = 5 } }
	function M.SetStatus(_, text) w.status = text; w.statuses[#w.statuses + 1] = text end
	function M.Visit() return w.visit end
	function M.HouseCut() return 0.05 end
	function M.TabsUsable() return w.shown end
	function M.SearchTargetFor(itemID)
		local target = { itemID = itemID, key = itemID, itemKey = { itemID = itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 } }
		target.commodity = w.commodity[itemID]
		return target
	end
	function M.GetPriceInfo(_, itemID) return w.usual[itemID] and { usual = w.usual[itemID] } or nil end
	function M.SetBuyList(_, source, orders)
		w.buyLists[#w.buyLists + 1] = { source = source, orders = orders }
		if not orders or #orders == 0 then w.list = nil return end
		w.list = {}
		for _, order in ipairs(orders) do
			w.list[#w.list + 1] = { itemID = order.itemID, quantity = order.quantity, maxUnit = order.maxUnit, bought = 0, spent = 0 }
		end
		return w.list
	end
	function M.GetBuyList(_, source) return source == "crafting" and w.list or nil end
	function M.SniperRoom() return { left = math.max(0, w.sessionGold * GOLD - w.spent), spent = w.spent, money = w.money } end
	function M.RaiseSniperLimit(_, gold)
		w.raised = gold
		if gold > w.sessionGold then w.sessionGold = gold end
		return w.sessionGold
	end
	w.M = M
	local Crafting = { refreshes = 0 }
	function Crafting.Refresh(self) self.refreshes = self.refreshes + 1 end
	w.Crafting = Crafting
	local planner = { active = true, pins = {} }
	function planner.Have(_, itemID) local n = w.have[itemID] or 0; return n, n, {} end
	function planner.VendorPrice(_, itemID) return w.vendor[itemID] end
	function planner.Pin(_, recipeID, qty, info) planner.pins[#planner.pins + 1] = { id = recipeID, qty = qty, info = info }; return true end
	w.planner = planner
	local function Get(fn, ...)
		if type(fn) ~= "function" then return nil end
		local results = { pcall(fn, ...) }
		if results[1] then return unpack(results, 2) end
	end
	local E = {
		charKey = "Tester - Realm", ProfessionPlanner = planner, CraftProfit = CP,
		Plain = function(value) return value end,
		PlainCall = function(fn, ...) if type(fn) == "function" then return (fn(...)) end end,
		PlainCallEach = function(fn, ...) if type(fn) == "function" then return fn(...) end end,
		Key = function(text) return text end,
	}
	local C_Item = {
		GetItemInfo = function(itemID)
			local bind = w.bind[itemID]
			if bind == nil then return nil end
			return "Item " .. itemID, nil, nil, nil, nil, nil, nil, 1, nil, nil, 2000, nil, nil, bind
		end,
		GetItemNameByID = function(itemID) return "Item " .. itemID end,
		RequestLoadItemDataByID = function() end,
		GetItemCount = function(itemID) return w.have[itemID] or 0 end,
	}
	local env = setmetatable({
		M = M, Crafting = Crafting, AH = AH, C_Timer = C_Timer, C_Item = C_Item, E = E,
		Deals = { Whole = Whole, ReadableTable = function(value) return type(value) == "table" end },
		L = setmetatable({}, { __index = function(_, key) return key end }),
		floor = math.floor, max = math.max, min = math.min,
		GetTime = function() return w.now end,
		AuctionHouseFrame = { IsShown = function() return w.shown end },
		AHReady = function() return w.ready end,
		IsPrice = function(price) return type(price) == "number" and price > 0 and price < math.huge end,
		Money = function(copper) return ("%dc"):format(copper or 0) end,
		Get = Get,
		Call = function(fn, ...) if type(fn) ~= "function" then return false end return pcall(fn, ...) end,
		Store = function() return w.store end,
		RealmKey = function() return "Realm - Horde" end,
		SavePrice = function() end, SaveBatch = function() end,
		DBKey = function(itemID) return itemID end,
		DBKeyFromItemKey = function(itemKey) return itemKey.itemID end,
		PriceSorts = function() return {} end,
		Undercut = function(price) return price - 1 end,
		DURATION_HOURS = { 2, 8, 24 },
		EldoUIDB = {},
		wipe = function(t) for key in pairs(t) do t[key] = nil end return t end,
	}, { __index = _G })
	local EXPORT = [[

return {
	Deliver = function(itemID)
		if not (itemSearch and itemSearch.sent and itemSearch.itemID == itemID) then return false end
		if itemSearch.commodity then FinishItemSearch(CollectCommodity(itemID))
		else FinishItemSearch(CollectItems(itemSearch.itemKey)) end
		return true
	end,
	Busy = function() return SearchBusy() end,
	Hold = function() itemSearch = { itemID = -1, done = function() end } end,
	Release = function() itemSearch = nil end,
}
]]
	-- The core's own locals are inside the page's do-block: wrap it the same way.
	local chunk = assert(loadstring(SEARCH .. "\ndo\n" .. CORE .. "\nend\n" .. EXPORT, "@EldoUI/Modules/Auction.lua (crafting)"))
	setfenv(chunk, env)
	w.api = chunk()
	function w.Answer()
		local last = w.searches[#w.searches]
		return last and w.api.Deliver(last.itemID)
	end
	function w.Run(seconds)
		for _ = 1, seconds * 2 do
			w.Advance(0.5)
			w.Answer()
		end
	end
	return w
end

local function Row(price, quantity, own)
	return { unitPrice = price, quantity = quantity, numOwnerItems = own and quantity or 0, containsOwnerItem = own or false, auctionID = price * 100 + quantity }
end

local function ItemRow(buyout, auctionID, own)
	return { buyoutAmount = buyout, quantity = 1, containsOwnerItem = own or false, auctionID = auctionID, itemKey = { itemID = HELM, itemLevel = 20 } }
end

-- A market where the helm pays: bars at 1g (9 cheap ones), ore at 30s, coal at a vendor.
local function Market(w)
	w.commodityRows[BAR] = { Row(GOLD, 9), Row(GOLD + 5000, 100) }
	w.commodityRows[ORE] = { Row(3000, 40), Row(2000, 5, true) }
	w.commodityRows[COAL] = { Row(900, 10) }
	w.itemRows[HELM] = { ItemRow(6 * GOLD, 1), ItemRow(7 * GOLD, 2), ItemRow(5 * GOLD, 3, true) }
	w.usual[HELM] = 6 * GOLD + 5000
end

do
	local w = NewWorld()
	Market(w)
	local recipes = w.Crafting:Recipes()
	Check("check: only this character's recipes", #recipes == 3, #recipes)
	w.Crafting:Check()
	Check("check: the first search at once", #w.searches == 1, #w.searches)
	w.Run(30)
	local seen = {}
	for _, search in ipairs(w.searches) do seen[search.itemID] = (seen[search.itemID] or 0) + 1 end
	Check("check: each item searched once", seen[HELM] == 1 and seen[BAR] == 1 and seen[ORE] == 1 and seen[COAL] == 1 and #w.searches == 4,
		#w.searches)
	Check("check: the soulbound product is not searched", seen[BOUND] == nil)
	local close = math.huge
	for index = 2, #w.searches do close = math.min(close, w.searches[index].at - w.searches[index - 1].at) end
	Check("check: never two searches closer than 2 s", close >= 2, close)
	Check("check: done and stopped", not w.Crafting.running and w.Crafting.checked == true)
	Check("check: listings of others only", w.Crafting.results[ORE].offers == 1 and w.Crafting.results[HELM].offers == 2)
	local list = w.Crafting.list
	Check("check: a ranking after the check", list and #list == 3, list and #list)
	local helm
	for _, entry in ipairs(list or {}) do if entry.recipe.id == 9001 then helm = entry end end
	Check("check: the helm pays", helm and helm.status == "good", helm and helm.status)
	Check("check: the helm smelts its bars from ore (30s ore against 1g bars)", helm and helm.plan.materials[1].source == "smelt")
	Check("check: the soulbound recipe is shown as such", list[3].status == "soulbound", list[3].status)
	Check("check: the competition: 2 helms listed by others", helm.offers == 2, helm.offers)
	Check("check: nothing bought, posted or canceled", #w.protected == 0, #w.protected)

	-- Make buy list: the Sniper's crafting list with the plan's highest prices.
	w.Crafting:MakeBuyList(helm)
	local handed = w.buyLists[#w.buyLists]
	Check("buy list: handed to the Sniper as \"crafting\"", handed and handed.source == "crafting")
	local orders = handed.orders
	Check("buy list: the ore, at most its highest planned price", #orders == 1 and orders[1].itemID == ORE and orders[1].maxUnit == 3000
		and orders[1].quantity == helm.plan.crafts * 4, orders[1] and orders[1].quantity)
	Check("buy list: the coal is a vendor errand", w.Crafting.vendor[1].itemID == COAL)
	Check("buy list: it fits the session", w.status:find("Buy list for the Sniper", 1, true) ~= nil, w.status)
	Check("buy list: still nothing bought by the page", #w.protected == 0)
	w.Crafting:Pin(helm)
	Check("pin: the recipe with its crafts in the planner", w.planner.pins[1] and w.planner.pins[1].id == 9001
		and w.planner.pins[1].qty == helm.plan.crafts)

	-- The session limit: 20 ore at 30s = 6g > 1g left.
	w.sessionGold, w.spent = 100, 99 * GOLD
	w.Crafting:MakeBuyList(helm)
	Check("session: the hint names the gold short", w.status:find("session limit", 1, true) ~= nil, w.status)
	local budget = w.Crafting:Budget()
	Check("session: short by the buy list less the room", budget.sessionShort == orders[1].maxUnit * orders[1].quantity - 1 * GOLD,
		budget.sessionShort)
	w.Crafting:RaiseLimit()
	Check("session: Raise limit asks for exactly spent + the buy list", w.raised == math.ceil((99 * GOLD + orders[1].maxUnit * orders[1].quantity) / GOLD),
		w.raised)
	Check("session: then it fits", w.Crafting:Budget().sessionShort == 0)
	w.list[1].bought = w.list[1].quantity
	Check("session: bought orders no longer count", w.Crafting:Budget().total == 0)
	Check("session: still nothing bought by the page", #w.protected == 0)
end

do
	-- The throttle: the setting, the game's throttle, another search waiting.
	local w = NewWorld()
	Market(w)
	w.M.db.craftInterval = 5
	w.Crafting:Check()
	w.Run(12)
	Check("throttle: the interval setting (5 s)", #w.searches == 3, #w.searches)
	w.Crafting:Stop()
	w = NewWorld()
	Market(w)
	w.M.db.craftInterval = 0
	w.Crafting:Check()
	w.Run(3)
	Check("throttle: under 2 s counts as 2 s", #w.searches <= 2, #w.searches)
	w.Crafting:Stop()
	w = NewWorld()
	Market(w)
	w.ready = false
	w.Crafting:Check()
	w.Run(10)
	Check("throttle: waits for the game's throttle", #w.searches == 0, #w.searches)
	w.ready = true
	w.api.Hold()
	w.Run(10)
	Check("throttle: another search goes first", #w.searches == 0, #w.searches)
	w.api.Release()
	w.Run(1)
	Check("throttle: then it goes on", #w.searches == 1, #w.searches)
end

do
	-- Cancel and the window closing.
	local w = NewWorld()
	Market(w)
	w.Crafting:Check()
	w.Run(2)
	local before = #w.searches
	w.Crafting:Stop("Profit check canceled.")
	w.Run(20)
	Check("cancel: no search after Cancel", #w.searches == before, #w.searches)
	Check("cancel: a partial ranking from what was read", w.Crafting.list ~= nil and not w.Crafting.checked)
	w = NewWorld()
	Market(w)
	w.Crafting:Check()
	w.Run(2)
	before = #w.searches
	w.shown = false
	w.Run(20)
	Check("close: the check stops when the window is gone", not w.Crafting.running and #w.searches == before, #w.searches)
	w = NewWorld()
	Market(w)
	w.Crafting:Check()
	w.Run(2)
	w.visit = 2
	before = #w.searches
	w.Run(20)
	Check("close: another visit stops it too", not w.Crafting.running and #w.searches == before)
	w.Crafting:OnClosed()
	Check("close: the ranking of a closed visit goes", w.Crafting.list == nil and next(w.Crafting.results) == nil)
	Check("close: nothing bought", #w.protected == 0)
end

do
	-- A search that gets no answer is tried once more at the end.
	local w = NewWorld()
	Market(w)
	w.Crafting:Check()
	local first = w.searches[1].itemID
	w.Advance(16)   -- the search gives up after 15 s
	w.Run(30)
	local count = 0
	for _, search in ipairs(w.searches) do if search.itemID == first then count = count + 1 end end
	Check("retry: a failed search once more", count == 2, count)
	Check("retry: and the check ends", not w.Crafting.running)
end

do
	-- No known recipes, no auction house: a hint, no search.
	local w = NewWorld()
	w.store.known = {}
	w.Crafting:Check()
	Check("hint: no known recipes, no search", #w.searches == 0 and w.status:find("profession windows", 1, true) ~= nil, w.status)
	w = NewWorld()
	w.shown = false
	w.Crafting:Check()
	Check("hint: the auction house closed, no search", #w.searches == 0 and not w.Crafting.running)
end

print(("Crafting profit: %d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
