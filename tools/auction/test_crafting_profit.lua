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
local PAGE = Between(AUCTION, "-- Crafting profit core: begin", "---------------------------------------------------------------------------\n-- AH Comparison:", "Auction.lua crafting page")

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
	Check("static: the tab is one of EldoUI's auction tabs", AUCTION:find('local TABS = { "Shopping", "Selling", "Cancelling", "Sniper", "Crafting", "Compare" }', 1, true) ~= nil)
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
	Check("defaults: margin 20 %, 20 silver, 5 crafts, own materials not free", CP.DEFAULTS.minMargin == 20 and CP.DEFAULTS.minCopper == 2000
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
	Check("revenue: less the cut; the deposit comes back with the sale", revenue.net == math.floor(9000 * 0.95) and revenue.deposit == 100, revenue.net)
	info[HELM].usual = 12000
	revenue = CP.Revenue(ctx, HELM)
	Check("revenue: the undercut listing when it is lower", revenue.price == 9999, revenue.price)
	info[HELM].usual = nil
	ctx.cut = nil
	revenue = CP.Revenue(ctx, HELM)
	Check("revenue: an unknown house keeps 15 %", revenue.cut == 0.15 and revenue.net == math.floor(9999 * 0.85), revenue.net)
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
	ctx.settings = CP.Settings({ minCopper = 0 })
	Check("threshold: the margin alone holds it back", CP.Evaluate(ctx, HELMET).status == "unprofitable")
	ctx.settings = CP.Settings({ minCopper = 0, minMargin = 10 })
	Check("threshold: a lower margin lets it through", CP.Evaluate(ctx, HELMET).status == "good")
	-- Cheap materials, a small product: 50 % margin but 0.5 g per item.
	local info = { [HELM] = { rows = Rows({ { 15 * SILVER * 100 / 100 * 10 + 1, 3 } }) }, [BAR] = { rows = Rows({ { 2500, 100 } }) },
		[COAL] = { vendor = 0 } }
	info[HELM].rows = Rows({ { 15001, 3 } })   -- sells at 1.5g, less 5 %: 1.425 g
	local small = NewCtx(info, { minCopper = GOLD })
	local recipe = { id = 1, name = "Small", result = HELM, count = 1, reagents = { { id = BAR, count = 4 } } }   -- 1 g of bars
	local r = CP.Evaluate(small, recipe)
	Check("threshold: the margin is met (42 %)", r.plan.margin >= 20, r.plan.margin)
	Check("threshold: the gold per item is not (0.42 g)", r.status == "unprofitable" and r.plan.perUnit < GOLD, r.plan.perUnit)
	small.settings = CP.Settings({ minCopper = 0 })
	Check("threshold: with 0 asked it is good", CP.Evaluate(small, recipe).status == "good")
	small.settings = CP.Settings({})
	Check("threshold: 0.42 g per item passes the 20 silver default", CP.Evaluate(small, recipe).status == "good")
	small.settings = CP.Settings({ minCopper = 4300 })
	Check("threshold: silver steps: 43 silver is too much for 42.5", CP.Evaluate(small, recipe).status == "unprofitable")
	small.settings = CP.Settings({ minCopper = 4200 })
	Check("threshold: silver steps: 42 silver is met", CP.Evaluate(small, recipe).status == "good")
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
	local risky = HelmWorld(6 * GOLD, { { 100, 4 }, { 15000, 100 } }, { minMargin = 0, minCopper = 0 })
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
	local ctx = NewCtx(info, { minMargin = 0, minCopper = 0 })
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
	ctx.settings = CP.Settings({ minMargin = 30, minCopper = 0, maxCrafts = 1 })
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
	ctx.settings = CP.Settings({ minMargin = 0, minCopper = 0 })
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
		usual = {}, vendor = { [COAL] = 500 }, have = {}, bags = {}, buyLists = {}, statuses = {}, spent = 0, sessionGold = 100,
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
	local M = { active = true, db = { craftMinMargin = 20, craftMinSilver = 100, craftMaxCrafts = 5, craftOwnFree = false, craftInterval = 2,
		duration = 2, snipeInterval = 5 } }
	function M.SetStatus(_, text) w.status = text; w.statuses[#w.statuses + 1] = text end
	function M.Visit() return w.visit end
	function M.HouseCut() return 0.05 end
	w.house = "Horde"
	function M.House() return w.house end
	-- What the Sniper bought after `since` (in the mail): w.inMail.
	w.inMail = {}
	function M.InMail(_, itemID, since)
		local count = 0
		for _, entry in ipairs(w.inMail) do
			if entry.itemID == itemID and entry.at > (since or 0) then count = count + entry.quantity end
		end
		return count
	end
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
	w.vendorItems = {}
	function M.IsVendorItem(_, itemID) return w.vendorItems[itemID] == true end
	function M.SetVendorItem(_, itemID, on)
		w.vendorItems[itemID] = on and true or nil
		local removed = 0
		if on and w.list then
			for index = #w.list, 1, -1 do
				if w.list[index].itemID == itemID then table.remove(w.list, index); removed = removed + 1 end
			end
		end
		return removed
	end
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
	w.E = E
	local C_Item = {
		GetItemInfo = function(itemID)
			local bind = w.bind[itemID]
			if bind == nil then return nil end
			return "Item " .. itemID, nil, nil, nil, nil, nil, nil, 1, nil, nil, 2000, nil, nil, bind
		end,
		GetItemNameByID = function(itemID) return "Item " .. itemID end,
		RequestLoadItemDataByID = function() end,
		GetItemCount = function(itemID, bank)
			if bank then return w.have[itemID] or 0 end
			return w.bags[itemID] or w.have[itemID] or 0
		end,
	}
	local env = setmetatable({
		M = M, Crafting = Crafting, AH = AH, C_Timer = C_Timer, C_Item = C_Item, E = E,
		Deals = { Whole = Whole, ReadableTable = function(value) return type(value) == "table" end },
		L = setmetatable({}, { __index = function(_, key) return key end }),
		floor = math.floor, max = math.max, min = math.min,
		GetTime = function() return w.now end,
		time = function() return 1700000000 + math.floor(w.now) end,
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
	w.env = env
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

	-- Make buy list: one craft to start.
	Check("crafts: 1 for a new page", NewWorld().Crafting:Crafts() == 1)
	Check("crafts: 1 to start", w.Crafting:Crafts() == 1)
	w.Crafting.selected = helm
	w.Crafting:MakeBuyList(helm)
	local first = w.buyLists[#w.buyLists]
	Check("crafts: the buy list is for 1 craft", first and first.orders[1].quantity == 4, first and first.orders[1].quantity)
	w.Crafting:SetCrafts(0)
	Check("crafts: never under 1", w.Crafting:Crafts() == 1)
	w.Crafting:SetCrafts(99)
	Check("crafts: at most the most that may be bought", w.Crafting:Crafts() == helm.plan.crafts, w.Crafting:Crafts())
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
	Check("close: the ranking stays to look at, not current", w.Crafting.list ~= nil and w.Crafting.stale == true)
	local lists = #w.buyLists
	for _, entry in ipairs(w.Crafting.list) do w.Crafting:MakeBuyList(entry) end
	Check("close: no buy list from a ranking that is not current", #w.buyLists == lists)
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

---------------------------------------------------------------------------
-- Least profit per item in silver: the saved gold moves over
---------------------------------------------------------------------------
do
	local text = Between(AUCTION, "function M.MigrateCraftMinGold(profile)", "E:RegisterProfileMigration(M.MigrateCraftMinGold", "migration")
	local M = {}
	local chunk = assert(loadstring("local M = ...\n" .. text, "@EldoUI/Modules/Auction.lua (migration)"))
	chunk(M)
	local function Run(auction)
		local profile = { modules = { Auction = auction } }
		M.MigrateCraftMinGold(profile)
		return profile.modules.Auction
	end
	local zero = Run({ craftMinGold = 0 })
	Check("migration: 0 gold stays 0 (in silver)", zero.craftMinSilver == 0 and zero.craftMinGold == nil, zero.craftMinSilver)
	local two = Run({ craftMinGold = 2 })
	Check("migration: 2 gold is 200 silver", two.craftMinSilver == 200 and two.craftMinGold == nil, two.craftMinSilver)
	local never = Run({})
	Check("migration: never changed, the new default stands", never.craftMinSilver == nil)
	local both = Run({ craftMinGold = 3, craftMinSilver = 55 })
	Check("migration: a silver value already there stays", both.craftMinSilver == 55 and both.craftMinGold == nil)
	local profile = {}
	M.MigrateCraftMinGold(profile)
	Check("migration: a profile without the module is left alone", next(profile) == nil)
	Check("migration: registered once per profile", AUCTION:find('E:RegisterProfileMigration(M.MigrateCraftMinGold, "Auction:craftMinSilver", 1)', 1, true) ~= nil)
	Check("default: 20 silver", AUCTION:find("craftMinSilver = 20,", 1, true) ~= nil and not AUCTION:find("craftMinGold = 1,", 1, true))
	Check("option: silver in steps of 1", AUCTION:find('key = "craftMinSilver", label = "Least profit per item", unit = "silver", min = 0, max = 100000, softMax = 1000, step = 1', 1, true) ~= nil)
end

---------------------------------------------------------------------------
-- Why a recipe is not good, and the plan that may be bought anyway
---------------------------------------------------------------------------
do
	local settings = CP.Settings({ minMargin = 20, minCopper = 2000 })
	local function P(t) t.margin = t.margin or 50; t.perUnit = t.perUnit or 5000; t.profit = t.profit or 100; t.worstProfit = t.worstProfit or 50; return t end
	Check("reason: materials missing", CP.Reason(P({ short = true }), settings) == "short")
	Check("reason: no profit", CP.Reason(P({ profit = 0 }), settings) == "loss")
	Check("reason: a loss at the highest prices", CP.Reason(P({ worstProfit = -1 }), settings) == "risk")
	Check("reason: margin", CP.Reason(P({ margin = 10 }), settings) == "margin")
	Check("reason: gold per item", CP.Reason(P({ perUnit = 1999 }), settings) == "gold")
	Check("reason: both missed, the margin first", CP.Reason(P({ margin = 10, perUnit = 1 }), settings) == "margin")
	Check("reason: none for a good plan", CP.Reason(P({}), settings) == nil)
	-- Thresholds missed, profit at every number of crafts: anyway = the most crafts.
	local ctx = HelmWorld(6 * GOLD, { { GOLD, 100 } }, { minMargin = 90 })
	local r = CP.Evaluate(ctx, HELMET)
	Check("anyway: unprofitable by the margin", r.status == "unprofitable" and r.reason == "margin", r.reason)
	Check("anyway: the most crafts that still make a profit", r.anyway and r.anyway.crafts == 5 and r.plan == r.anyway, r.anyway and r.anyway.crafts)
	Check("anyway: profit and the worst case above 0", r.anyway.profit > 0 and r.anyway.worstProfit > 0)
	-- Bars run out after two crafts: anyway stops there too.
	ctx = HelmWorld(6 * GOLD, { { GOLD, 9 } }, { minMargin = 90 })
	r = CP.Evaluate(ctx, HELMET)
	Check("anyway: no more crafts than the listings allow", r.anyway and r.anyway.crafts == 2, r.anyway and r.anyway.crafts)
	-- Dearer bars later: the anyway plan ends before the loss.
	ctx = HelmWorld(6 * GOLD, { { GOLD, 8 }, { 2 * GOLD, 100 } }, { minMargin = 90 })
	r = CP.Evaluate(ctx, HELMET)
	Check("anyway: ends before the dear listings make a loss", r.anyway and r.anyway.crafts == 2, r.anyway and r.anyway.crafts)
	-- A loss: no anyway plan.
	ctx = HelmWorld(3 * GOLD, { { GOLD, 100 } })
	r = CP.Evaluate(ctx, HELMET)
	Check("anyway: none at a loss", r.status == "unprofitable" and r.reason == "loss" and r.anyway == nil, r.reason)
	-- Materials missing: no anyway plan.
	ctx = HelmWorld(6 * GOLD, {})
	r = CP.Evaluate(ctx, HELMET)
	Check("anyway: none with materials missing", r.status == "short" and r.reason == "short" and r.anyway == nil)
	-- Profit, but a loss at the highest prices: no anyway plan for that many crafts.
	ctx = HelmWorld(6 * GOLD, { { 100, 4 }, { 15000, 100 } }, { minMargin = 0, minCopper = 0 })
	r = CP.Evaluate(ctx, HELMET)
	Check("anyway: never with a loss at the highest prices", not r.anyway or r.anyway.worstProfit > 0)
	Check("soulbound and no price have their reason", CP.Evaluate(HelmWorld(6 * GOLD, {}), { id = 2, result = BOUND, count = 1, reagents = {} }).reason == "soulbound")
end

---------------------------------------------------------------------------
-- Buy at a vendor: marked materials
---------------------------------------------------------------------------
do
	local info = { [FLUX] = { rows = Rows({ { 100, 50 } }), vendor = 2000, vendorMarked = true } }
	local line = CP.Material(NewCtx(info), FLUX, 2, 0, {})
	Check("vendor mark: never the auction house, even when it is cheaper", line.source == "vendor" and line.marked and line.cost == 4000, line.cost)
	Check("vendor mark: off the buy list", #CP.Orders({ materials = { line } }) == 0 and #select(3, CP.Orders({ materials = { line } })) == 1)
	info[FLUX] = { rows = Rows({ { 1950, 50 } }), usual = 1800, vendorMarked = true }
	line = CP.Material(NewCtx(info), FLUX, 2, 0, {})
	Check("vendor mark: no vendor price yet, the auction price as an estimate", line.source == "vendor" and line.estimated and line.vendorUnit == 1800
		and line.cost == 3600, line.vendorUnit)
	info[FLUX] = { vendorMarked = true }
	line = CP.Material(NewCtx(info), FLUX, 2, 0, {})
	Check("vendor mark: no price at all is said", line.unpriced == true and line.cost == 0 and not line.short)
	info[FLUX] = { vendor = 500, vendorMarked = true, have = 1, usual = 600 }
	line = CP.Material(NewCtx(info), FLUX, 3, 0, {})
	Check("vendor mark: your own first, the rest at the vendor", line.have == 1 and line.buy == 2 and line.buyCost == 1000)
	-- A marked bar is never smelted or bought: the vendor line stands.
	local bars = { [BAR] = { rows = Rows({ { 500, 50 } }), vendorMarked = true, vendor = 900 }, [ORE] = { rows = Rows({ { 10, 50 } }) } }
	local ctx = NewCtx(bars)
	ctx.smeltMap[BAR] = SMELT_IRON
	line = CP.Material(ctx, BAR, 4, 0, {})
	Check("vendor mark: not smelted either", line.source == "vendor" and line.buyCost == 3600)
end

---------------------------------------------------------------------------
-- The page: reasons in the column, Make buy list anyway, the vendor mark
---------------------------------------------------------------------------
do
	local w = NewWorld()
	Market(w)
	w.M.db.craftMinMargin = 500
	w.Crafting:Check()
	w.Run(30)
	local helm
	for _, entry in ipairs(w.Crafting.list or {}) do if entry.recipe.id == 9001 then helm = entry end end
	Check("page: the helm misses the margin", helm and helm.status == "unprofitable" and helm.reason == "margin", helm and helm.reason)
	Check("page: the reason in the column", w.Crafting.ReasonText(helm) == "margin under 500 %", w.Crafting.ReasonText(helm))
	w.M.db.craftMinMargin = 20
	helm.reason = "gold"
	Check("page: the gold reason in silver", w.Crafting.ReasonText(helm) == "under 10000c each", w.Crafting.ReasonText(helm))
	helm.reason = "margin"
	w.M.db.craftMinMargin = 500
	Check("page: a good recipe has no reason", w.Crafting.ReasonText({ status = "good", reason = "margin" }) == nil)
	w.Crafting.selected = helm
	w.Crafting:SetCrafts(99)
	local chosen, kind = w.Crafting:Chosen(helm)
	Check("page: the most crafts for anyway is the anyway plan", w.Crafting:Crafts() == helm.anyway.crafts and chosen == helm.anyway and kind == "anyway",
		w.Crafting:Crafts())
	w.Crafting:MakeBuyList(helm)
	local handed = w.buyLists[#w.buyLists]
	Check("page: Make buy list anyway hands the anyway plan", handed and handed.source == "crafting" and handed.orders[1].quantity == helm.anyway.crafts * 4,
		handed and handed.orders[1] and handed.orders[1].quantity)
	w.Crafting:Pin(helm)
	Check("page: Pin follows the same rule", w.planner.pins[1] and w.planner.pins[1].qty == helm.anyway.crafts)
	local lists = #w.buyLists
	local loss = { status = "unprofitable", reason = "loss", recipe = helm.recipe, plan = helm.plan }
	w.Crafting:MakeBuyList(loss)
	w.Crafting:Pin(loss)
	Check("page: at a loss nothing is handed or pinned", #w.buyLists == lists and #w.planner.pins == 1)
	w.Crafting:MakeBuyList({ status = "short", reason = "short", recipe = helm.recipe, plan = helm.plan })
	Check("page: with materials missing nothing is handed", #w.buyLists == lists)
	-- The ore is bought at a vendor from now on: it leaves the buy list.
	Check("vendor mark: the ore is on the buy list", w.list and w.list[1] and w.list[1].itemID == ORE)
	w.Crafting:ToggleVendor(ORE)
	Check("vendor mark: marked", w.vendorItems[ORE] == true)
	Check("vendor mark: taken off the buy list at once", w.list and #w.list == 0, w.list and #w.list)
	Check("vendor mark: said so", w.status:find("taken off the buy list", 1, true) ~= nil, w.status)
	for _, entry in ipairs(w.Crafting.list or {}) do if entry.recipe.id == 9001 then helm = entry end end
	local ore
	for _, line in ipairs(helm.plan.materials) do
		for _, sub in ipairs(line.sub or {}) do if sub.id == ORE then ore = sub end end
		if line.id == ORE then ore = line end
	end
	local orders = CP.Orders(helm.plan)
	local onList = false
	for _, order in ipairs(orders) do if order.itemID == ORE then onList = true end end
	Check("vendor mark: counted again without the ore on any buy list", not onList)
	w.Crafting:ToggleVendor(ORE)
	Check("vendor mark: taken back", w.vendorItems[ORE] == nil and w.status:find("auction house again", 1, true) ~= nil, w.status)
	Check("vendor mark: nothing bought by the page", #w.protected == 0)
end

---------------------------------------------------------------------------
-- The bottom tabs: German names fit, a label never grows past its tab
---------------------------------------------------------------------------
do
	local text = Between(AUCTION, "local TAB_TEXT, TAB_TEXT_MIN, TAB_FULL_MIN", "-- Tab fit: end", "tab fit")
	local M = {}
	local env = setmetatable({ M = M, max = math.max, E = {
		Key = function(t) return t end, TranslateValues = function(_, map) return map end } }, { __index = _G })
	local chunk = assert(loadstring(text, "@EldoUI/Modules/Auction.lua (tab fit)"))
	setfenv(chunk, env)
	chunk()
	-- An estimate of a label's width: about 0.55 of the size per letter (wide for
	-- the game's fonts, so the test errs on the side of overlap).
	local function Measure(t, size)
		local letters = select(2, t:gsub("[^\128-\191]", ""))
		return letters * size * 0.55
	end
	local german = {
		{ full = "Einkaufsliste", short = "Einkauf" }, { full = "Schnellverkauf", short = "Schnellverkauf" },
		{ full = "Unterbotene abbrechen", short = "Unterboten" }, { full = "Sniper", short = "Sniper" },
		{ full = "Herstellgewinn", short = "Herstellen" },
	}
	local function Fits(plan, items)
		for index, item in ipairs(items) do
			local t = plan.short and item.short or item.full
			if plan.widths[index] < Measure(t, plan.size) + 16 then return false end
		end
		return true
	end
	-- The room right of Blizzard's three tabs in an 800 px window: an estimate.
	for _, room in ipairs({ 600, 480, 420, 360 }) do
		local plan = M.TabPlan(german, room, Measure)
		Check(("tabs: German at %d px fits the window"):format(room), plan.total <= room, plan.total)
		Check(("tabs: German at %d px, every label inside its tab"):format(room), Fits(plan, german))
	end
	local roomy = M.TabPlan(german, 2000, Measure)
	Check("tabs: room enough, full names at 13", not roomy.short and roomy.size == 13)
	local tight = M.TabPlan(german, 360, Measure)
	Check("tabs: tight, the short names", tight.short == true, tight.size)
	local hopeless = M.TabPlan(german, 50, Measure)
	Check("tabs: no room at all, the smallest short names, labels still inside", hopeless.short and hopeless.size == 9 and Fits(hopeless, german))
	Check("tabs: no window size yet, the full names", not M.TabPlan(german, nil, Measure).short)
	Check("static: the tabs' font objects take the measured size", AUCTION:find("SizedTabFonts(item.tab, plan.size)", 1, true) ~= nil)
	Check("static: a short tab says its full name", AUCTION:find("GameTooltip:SetText(self.eldoFullTitle)", 1, true) ~= nil)
	Check("static: the estimate note may take two lines", PAGE:find("self.note:SetWordWrap(true)", 1, true) ~= nil)
end

-- The reasons in German fit the Crafts column (150 px at the list's 13 px
-- text, estimated at 0.55 of the size per letter: 20 letters).
do
	local pack = ReadFile("EldoUI_Locale_deDE/ModulesAL.lua") .. ReadFile("EldoUI_Locale_deDE/ModulesMZ.lua") .. ReadFile("EldoUI_Locale_deDE/Core.lua")
	for _, key in ipairs({ "soulbound", "no price", "materials missing", "no profit", "loss at top prices", "margin under %d %%", "under %s each" }) do
		local german = pack:match('%["' .. key:gsub("%%", "%%%%") .. '"%] = "([^"]*)"')
		Check("column: a German text for " .. key, german ~= nil)
		if german then
			local shown = german:gsub("%%d %%%%", "20 %%"):gsub("%%s", "20s")
			local letters = select(2, shown:gsub("[^\128-\191]", ""))
			Check(("column: %q fits the Crafts column"):format(shown), letters <= 20, letters)
		end
	end
	Check("column: the Crafts column is 150 px", PAGE:find('{ title = "Crafts", width = 150', 1, true) ~= nil)
	Check("column: Listed is wide enough for Angebote (8 letters)", PAGE:find('{ title = "Listed", width = 78', 1, true) ~= nil)
end

---------------------------------------------------------------------------
-- Picking the number of crafts
---------------------------------------------------------------------------
do
	-- Bars at 1 g for two crafts, then dearer: 2 crafts good, more only "anyway".
	local ctx = HelmWorld(6 * GOLD, { { GOLD, 8 }, { GOLD + 2000, 100 } }, { minMargin = 35 })
	local r = CP.Evaluate(ctx, HELMET)
	local s1 = ctx.settings
	Check("choice: good up to 2", r.status == "good" and r.plan.crafts == 2, r.plan.crafts)
	local _, k1 = CP.Choice(r, 1, s1)
	local _, k3 = CP.Choice(r, 3, s1)
	Check("choice: 1 craft is good", k1 == "good")
	Check("choice: 3 crafts are anyway (a profit, under the margin)", k3 == "anyway", k3)
	Check("choice: the picker goes up to the most with a profit", CP.MostChoice(r, s1) == 5, CP.MostChoice(r, s1))
	Check("choice: no plan past the most crafts", CP.Choice(r, 6, s1) == nil)
	-- Bars for two crafts only: 3 is short.
	ctx = HelmWorld(6 * GOLD, { { GOLD, 9 } }, { minMargin = 30 })
	r = CP.Evaluate(ctx, HELMET)
	Check("choice: materials missing at 3, no choice", CP.Choice(r, 3, ctx.settings) == nil and CP.MostChoice(r, ctx.settings) == 2)
	-- A loss: nothing to pick.
	ctx = HelmWorld(3 * GOLD, { { GOLD, 100 } })
	r = CP.Evaluate(ctx, HELMET)
	Check("choice: at a loss nothing", CP.MostChoice(r, ctx.settings) == 0 and CP.Choice(r, 1, ctx.settings) == nil)
	-- A profit, but a loss if every purchase costs its highest price: not even anyway.
	ctx = HelmWorld(6 * GOLD, { { 100, 4 }, { 15000, 100 } }, { minMargin = 0, minCopper = 0 })
	r = CP.Evaluate(ctx, HELMET)
	local risky
	for crafts, plan in pairs(r.plans) do
		if not plan.short and plan.profit > 0 and plan.worstProfit <= 0 then risky = crafts end
	end
	Check("choice: a plan with a loss at the highest prices exists here", risky ~= nil)
	Check("choice: it may not be picked", risky and CP.Choice(r, risky, ctx.settings) == nil)
	Check("choice: soulbound nothing", CP.MostChoice(CP.Evaluate(ctx, { id = 2, result = BOUND, count = 1, reagents = {} }), ctx.settings) == 0)
end

---------------------------------------------------------------------------
-- Bags and bank, counted once
---------------------------------------------------------------------------
do
	local GOLDBAR = 3577
	local info = { [GOLDBAR] = { have = 20, bags = 3, rows = Rows({ { 900, 50 } }) } }
	local used = {}
	local a = CP.Material(NewCtx(info), GOLDBAR, 2, 0, used)
	local b = CP.Material(NewCtx(info), GOLDBAR, 10, 0, used)
	Check("bank: the bags first", a.fromBags == 2 and a.fromBank == 0)
	Check("bank: then the rest of the bags and the bank", b.fromBags == 1 and b.fromBank == 9, b.fromBags .. "/" .. b.fromBank)
	local w = NewWorld()
	-- The planner's total counts other characters; the craft takes only this one's.
	w.planner.Have = function() return 34, 17, { { name = "Alt", count = 17 } } end
	w.bags[GOLDBAR] = 0
	local have, bags = w.Crafting.Have(GOLDBAR)
	Check("bank: this character's count once, never the alts' or a second one", have == 17 and bags == 0, have .. "/" .. bags)
	w.E.ProfessionPlanner = nil
	w.have[GOLDBAR], w.bags[GOLDBAR] = 17, 4
	have, bags = w.Crafting.Have(GOLDBAR)
	Check("bank: without the planner, the game's count with the bank", have == 17 and bags == 4)
end

do
	-- The Profession Planner's Have: GetItemCount(id, true) holds the bank;
	-- this character's own record is never added again.
	local text = Between(ReadFile("EldoUI/Modules/ProfessionPlanner/Planner.lua"), "function M:Have(itemID, options)", "\n---", "planner have")
	local E = { charKey = "Me - Realm" }
	local store = { ["Me - Realm"] = { counts = { [3577] = { 0, 17, 0 } } }, ["Alt - Realm"] = { counts = { [3577] = { 1, 2, 0 } } } }
	local C = { Keys = function() return { "Me - Realm", "Alt - Realm" } end, Get = function(_, key) return store[key] end }
	local env = setmetatable({ E = E, C_Item = { GetItemCount = function(_, bank) return bank and 17 or 0 end },
		Clean = function(v) return v end, Try = function(fn, ...) return fn(...) end, Characters = function() return C end }, { __index = _G })
	local chunk = assert(loadstring("local M = {}\n" .. text .. "\nreturn M", "@Planner.lua (Have)"))
	setfenv(chunk, env)
	local M = chunk()
	local total, mine = M:Have(3577, { includeBank = true, countAlts = false })
	Check("planner: bags and bank once (17)", total == 17 and mine == 17, total)
	total, mine = M:Have(3577, { includeBank = true, countAlts = true, altScope = "realm" })
	Check("planner: with the alts, this character's record is not added again", total == 20 and mine == 17, total)
end

---------------------------------------------------------------------------
-- What each material line says, and the steps after buying
---------------------------------------------------------------------------
do
	local STONE_ITEM, GRIND = 2838, 3486
	local grinding = { id = 3337, name = "Heavy Grinding Stone", result = GRIND, count = 1, reagents = { { id = STONE_ITEM, count = 3 } },
		profession = "Blacksmithing" }
	local smelt = { id = 3307, name = "Smelt Iron", result = BAR, count = 1, reagents = { { id = ORE, count = 1 } }, profession = "Mining" }
	local info = {
		[BAR] = { rows = Rows({ { 9000, 100 } }), have = 45, bags = 21, name = "Iron Bar" },
		[ORE] = { rows = Rows({ { 400, 100 } }), name = "Iron Ore" },
		[GRIND] = { rows = Rows({ { 9000, 100 } }), have = 6, bags = 6, name = "Heavy Grinding Stone" },
		[STONE_ITEM] = { rows = Rows({ { 350, 100 } }), have = 2, bags = 2, name = "Heavy Stone" },
	}
	local ctx = NewCtx(info)
	ctx.smeltMap[BAR], ctx.smeltMap[GRIND] = smelt, grinding
	local w = NewWorld()
	local bar = CP.Material(ctx, BAR, 70, 0, {})
	Check("text: bars from the bags, the bank and smelted ore", w.Crafting.SourceText(bar) == "in bags %d · from the bank %d · %s %d (%s)" and false or
		w.Crafting.SourceText(bar) == "in bags 21 · from the bank 24 · smelt 25 (Smelt Iron)", w.Crafting.SourceText(bar))
	Check("text: the ore line says buy", w.Crafting.SourceText(bar.sub[1]) == "buy 25", w.Crafting.SourceText(bar.sub[1]))
	local grind = CP.Material(ctx, GRIND, 10, 0, {})
	Check("text: grinding stones made, with what is left over", w.Crafting.SourceText(grind) == "in bags 6 · make 4 (Heavy Grinding Stone)", w.Crafting.SourceText(grind))
	Check("text: their stone: your own counted, the rest bought", w.Crafting.SourceText(grind.sub[1]) == "in bags 2 · buy 10", w.Crafting.SourceText(grind.sub[1]))
	-- A recipe that makes 2: 3 needed, 2 crafts make 4, one spare.
	grinding.count = 2
	info[GRIND].have, info[GRIND].bags = 7, 7
	grind = CP.Material(ctx, GRIND, 10, 0, {})
	Check("text: a spare one made is said", grind.spare == 1 and w.Crafting.SourceText(grind):find("1 spare", 1, true) ~= nil, w.Crafting.SourceText(grind))
	local recipe = { id = 3498, name = "Massive Iron Axe", result = 3855, count = 1 }
	local steps = w.Crafting.Steps({ crafts = 5, materials = { bar } }, recipe)
	Check("steps: bank, buy, smelt, craft in that order", steps[1] == "Get from the bank: 24 × Iron Bar" and steps[2] == "Buy with the Sniper key"
		and steps[3] == "smelt 25 × Iron Bar" and steps[4] == "Craft 5 × Massive Iron Axe", table.concat(steps, " | "))
end

---------------------------------------------------------------------------
-- A new visit: the known recipes at once, not current
---------------------------------------------------------------------------
do
	local w = NewWorld()
	w.usual[HELM], w.usual[BAR], w.usual[ORE] = 6 * GOLD, GOLD, 3000
	w.Crafting:OnShow()
	Check("new visit: the ranking shows before a check", w.Crafting.list and #w.Crafting.list == 3, w.Crafting.list and #w.Crafting.list)
	Check("new visit: marked not current", w.Crafting.stale == true)
	local helm
	for _, entry in ipairs(w.Crafting.list) do if entry.recipe.id == 9001 then helm = entry end end
	Check("new visit: counted from the saved prices (no material missing)", helm and helm.plan and helm.status ~= "short"
		and helm.plan.cost > 0, helm and helm.status)
	local lists = #w.buyLists
	w.Crafting.selected = helm
	w.Crafting:MakeBuyList(helm)
	Check("new visit: no buy list until a check", #w.buyLists == lists and w.Crafting:Chosen(helm) == nil)
	Market(w)
	w.Crafting:Check()
	Check("new visit: a check makes it current", w.Crafting.stale == false)
	w.Run(30)
	for _, entry in ipairs(w.Crafting.list) do if entry.recipe.id == 9001 then helm = entry end end
	w.Crafting.selected = helm
	w.Crafting:MakeBuyList(helm)
	Check("new visit: then the buy list works", #w.buyLists == lists + 1)
	Check("new visit: as of the check's time", w.Crafting.checkedAt ~= nil)
	Check("new visit: nothing bought", #w.protected == 0)
end

---------------------------------------------------------------------------
-- The player's Massive Iron Axe buy list (14 Iron Bar, 2 Strong Flux, 2
-- Heavy Grinding Stone, 4 Gold Bar, 2 Heavy Leather; a grinding stone is 3
-- Heavy Stone): which stock explains 25 ore, 10 stone, 10 leather, 10 flux
-- and no gold?
---------------------------------------------------------------------------
do
	local GOLDBAR, GRIND, STONE_ITEM, LEATHER, GOLDORE = 3577, 3486, 2838, 4234, 2776
	local AXE = { id = 3498, name = "Massive Iron Axe", result = 3855, count = 1, reagents = {
		{ id = BAR, count = 14 }, { id = FLUX, count = 2 }, { id = GRIND, count = 2 }, { id = GOLDBAR, count = 4 }, { id = LEATHER, count = 2 } } }
	local SMELT_GOLD = { id = 3308, name = "Smelt Gold", result = GOLDBAR, count = 1, reagents = { { id = GOLDORE, count = 1 } }, profession = "Mining" }
	local GRINDING = { id = 3337, name = "Heavy Grinding Stone", result = GRIND, count = 1, reagents = { { id = STONE_ITEM, count = 3 } } }
	local function Buy(stock, goldListed)
		local info = {
			[3855] = { rows = Rows({ { 4 * GOLD, 5 } }) },
			[BAR] = { rows = Rows({ { 900, 200 } }), have = stock.bar or 0 },
			[ORE] = { rows = Rows({ { 431, 200 } }) },
			[FLUX] = { rows = Rows({ { 1950, 100 } }) },
			[GRIND] = { rows = Rows({ { 2500, 100 } }), have = stock.grind or 0 },
			[STONE_ITEM] = { rows = Rows({ { 353, 200 } }), have = stock.stone or 0 },
			[GOLDBAR] = { rows = goldListed and Rows({ { 2500, 50 } }) or {}, have = stock.gold or 0 },
			[GOLDORE] = { rows = {} },
			[LEATHER] = { rows = Rows({ { 339, 100 } }) },
		}
		local ctx = NewCtx(info, { minMargin = 0, minCopper = 0 })
		ctx.smeltMap[BAR], ctx.smeltMap[GOLDBAR], ctx.smeltMap[GRIND] = SMELT_IRON, SMELT_GOLD, GRINDING
		local plan = CP.Plan(ctx, AXE, 5, CP.Revenue(ctx, 3855))
		local bought = {}
		for _, order in ipairs((CP.Orders(plan))) do bought[order.itemID] = order.quantity end
		return plan, bought
	end
	-- Gold 17 counted once (the bank), no gold listed: 5 axes are short.
	local plan = Buy({ bar = 45, grind = 6, stone = 2, gold = 17 }, false)
	Check("axe: 17 gold bars, none listed: 5 axes cannot be planned", plan.short == true)
	-- 17 gold bars and gold listed: 3 gold bars on the buy list.
	local _, bought = Buy({ bar = 45, grind = 6, stone = 2, gold = 17 }, true)
	Check("axe: 17 gold bars, gold listed: 3 bought", bought[GOLDBAR] == 3, bought[GOLDBAR])
	-- The player's list (no gold) needs 20 or more gold bars counted.
	plan, bought = Buy({ bar = 45, grind = 6, stone = 2, gold = 20 }, true)
	Check("axe: with 20 gold bars the list is 25 ore, 10 stone, 10 flux, 10 leather, no gold", not plan.short and bought[ORE] == 25
		and bought[STONE_ITEM] == 10 and bought[FLUX] == 10 and bought[LEATHER] == 10 and bought[GOLDBAR] == nil,
		("%s/%s/%s/%s/%s"):format(tostring(bought[ORE]), tostring(bought[STONE_ITEM]), tostring(bought[FLUX]), tostring(bought[LEATHER]), tostring(bought[GOLDBAR])))
end

---------------------------------------------------------------------------
-- The deposit: calibrated, learned, for the picked duration, given back
-- with the sale
---------------------------------------------------------------------------
do
	local AXE = 3855
	local w = NewWorld()
	local rate, learned = w.Crafting.DepositRate(3)
	Check("deposit: 24 h is 60 % of the vendor price (measured)", math.abs(rate - 0.6) < 1e-9 and not learned, rate)
	Check("deposit: 8 h is 20 %, 2 h 5 % (in a straight line)", math.abs(w.Crafting.DepositRate(2) - 0.2) < 1e-9
		and math.abs(w.Crafting.DepositRate(1) - 0.05) < 1e-9)
	-- The Massive Iron Axe: vendor price 11248; 5 for 24 h cost 33744 in the game.
	w.sell = { [AXE] = 11248 }
	local GetItemInfo = w.env.C_Item.GetItemInfo
	w.env.C_Item.GetItemInfo = function(itemID)
		if w.sell[itemID] then return "Axe", nil, nil, nil, nil, nil, nil, 1, nil, nil, w.sell[itemID], nil, nil, 0 end
		return GetItemInfo(itemID)
	end
	w.commodity[AXE] = false
	w.Crafting:SetDuration(3)
	Check("deposit: the tab's duration is Quick Sell's", w.M.selectedDuration == 3 and w.Crafting.Duration() == 3)
	local deposit, estimated = w.Crafting.Deposit(AXE)
	Check("deposit: the axe at 24 h, 67s49 each, an estimate", deposit == 6749 and estimated == true, deposit)
	w.Crafting:SetDuration(2)
	Check("deposit: at 8 h a third of it", w.Crafting.Deposit(AXE) == 2250, w.Crafting.Deposit(AXE))
	-- The game's own deposit teaches the share.
	Check("learn: from the game's deposit for 5 axes at 24 h", w.M:LearnDeposit(AXE, 3, 5, 33744) == 0.6)
	w.M:LearnDeposit(AXE, 2, 1, 1687)
	local r8, l8 = w.Crafting.DepositRate(2)
	Check("learn: a learned share beats the estimate", l8 == true and math.abs(r8 - 0.15) < 1e-4, r8)
	w.M.selectedDuration = 2
	local d8, e8 = w.Crafting.Deposit(AXE)
	Check("learn: the deposit uses it and is no longer an estimate", d8 == 1688 and e8 == false, d8)
	Check("learn: saved for the account, per auction house", w.store.depositRates.Horde[2] == 0.15 and w.store.depositRates.Horde[3] == 0.6)
	Check("learn: nonsense is ignored", w.M:LearnDeposit(AXE, 9, 1, 100) == nil and w.M:LearnDeposit(AXE, 3, 1, 0) == nil
		and w.M:LearnDeposit("x", 3, 1, 100) == nil)
	w.env.C_Item.GetItemInfo = GetItemInfo
	Check("static: Quick Sell's price check teaches the share", AUCTION:find("M:LearnDeposit(sell.entry.itemID, self:Duration(), quantity, deposit, sell.entry.link)", 1, true) ~= nil)
	Check("static: Blizzard's sell screen teaches it too, read only", AUCTION:find('hooksecurefunc(frame, "UpdateDeposit"', 1, true) ~= nil)
end

do
	-- The player's axe: sold at 2g88s69, cost 1g81s20 each, 24 h, 5 % cut.
	local info = { [3855] = { rows = Rows({ { 28870, 3 } }) }, [BAR] = { vendor = 18120 } }
	local ctx = NewCtx(info, { minMargin = 0, minCopper = 0 })
	ctx.deposit = function() return 6749 end
	local axe = { id = 3498, name = "Massive Iron Axe", result = 3855, count = 1, reagents = { { id = BAR, count = 1 } } }
	local revenue = CP.Revenue(ctx, 3855)
	local plan = CP.Plan(ctx, axe, 1, revenue)
	Check("axe: sells at 2g88s69, 2g74s25 after the cut", revenue.price == 28869 and revenue.net == 27425, revenue.net)
	Check("axe: 93s05 profit, the deposit comes back", plan.profit == 9305, plan.profit)
	Check("axe: 67s49 deposit at risk", plan.deposit == 6749 and plan.depositRisk == 6749)
	Check("axe: the deposit is 73 % of the profit: a warning", plan.depositWarn == true)
	Check("axe: thresholds on the profit of a sale (margin 51 %)", math.floor(plan.margin) == 51, plan.margin)
	ctx.deposit = function() return 4652 end
	Check("warning: just under half the profit, none", CP.Plan(ctx, axe, 1, CP.Revenue(ctx, 3855)).depositWarn == false)
	ctx.deposit = function() return 4653 end
	Check("warning: half the profit or more", CP.Plan(ctx, axe, 1, CP.Revenue(ctx, 3855)).depositWarn == true)
end

---------------------------------------------------------------------------
-- Use your own materials: on (bags and bank), off (as if you had none)
---------------------------------------------------------------------------
do
	local info = { [BAR] = { rows = Rows({ { 120, 50 } }), have = 3, bags = 1 } }
	local on = CP.Material(NewCtx(info), BAR, 5, 0, {})
	Check("own: on, the stock is used", on.have == 3 and on.quantity == 2)
	local off = CP.Material(NewCtx(info, { ownUse = false }), BAR, 5, 0, {})
	Check("own: off, everything is bought", off.have == 0 and off.quantity == 5 and off.fromBank == 0)
	Check("own: on to start", CP.DEFAULTS.ownUse == true and AUCTION:find("craftOwnUse = true,", 1, true) ~= nil)
	local w = NewWorld()
	w.M.db.craftOwnUse, w.M.db.craftOwnFree = false, true
	local settings = w.Crafting.Settings()
	Check("own: free only while they count", settings.ownUse == false and settings.ownFree == false)
	w.M.db.craftOwnUse = true
	Check("own: free again when they count", w.Crafting.Settings().ownFree == true)
	Check("option: free depends on use", AUCTION:find('key = "craftOwnFree", label = "Count your own materials as free", dependsOn = "craftOwnUse"', 1, true) ~= nil)
	Check("page: free greyed while off", PAGE:find("self.own:SetEnabledLook(ownUse)", 1, true) ~= nil)
	-- The buy list without the stock: all of it.
	Market(w)
	w.have[ORE] = 40
	w.M.db.craftOwnUse = false
	w.Crafting:Check()
	w.Run(30)
	local helm
	for _, entry in ipairs(w.Crafting.list) do if entry.recipe.id == 9001 then helm = entry end end
	w.Crafting.selected = helm
	w.Crafting:MakeBuyList(helm)
	local orders = w.buyLists[#w.buyLists].orders
	Check("own: off, the 40 ore in the bags are bought anyway", orders[1].itemID == ORE and orders[1].quantity == 4, orders[1].quantity)
end

do
	-- The player's gold: 17 bars and 3 gold ore in the bank, Smelt Gold
	-- learned, no gold listed: 20 bars for 5 axes, nothing to buy.
	local GOLDBAR, GOLDORE = 3577, 2776
	local info = { [GOLDBAR] = { rows = {}, have = 17, bags = 0 }, [GOLDORE] = { rows = {}, have = 3, bags = 0 } }
	local ctx = NewCtx(info)
	ctx.smeltMap[GOLDBAR] = { id = 3308, name = "Smelt Gold", result = GOLDBAR, count = 1, reagents = { { id = GOLDORE, count = 1 } }, profession = "Mining" }
	local line = CP.Material(ctx, GOLDBAR, 20, 0, {})
	Check("gold: 17 bars and 3 own ore smelted make 20", not line.short and line.have == 17 and line.source == "smelt" and line.sub[1].have == 3)
	Check("gold: nothing on the buy list", #CP.Orders({ materials = { line } }) == 0)
	Check("gold: the steps say bank and smelt", line.fromBank == 17 and line.sub[1].fromBank == 3)
end

---------------------------------------------------------------------------
-- The crafts picked, kept per recipe; many recipes counted over frames
---------------------------------------------------------------------------
do
	local w = NewWorld()
	Market(w)
	w.M.db.craftMinMargin = 0
	w.Crafting:Check()
	w.Run(30)
	local helm, smelt
	for _, entry in ipairs(w.Crafting.list) do
		if entry.recipe.id == 9001 then helm = entry elseif entry.recipe.id == 3307 then smelt = entry end
	end
	w.Crafting.selected = helm
	w.Crafting:SetCrafts(3)
	Check("picked: 3 crafts of the helm", w.Crafting:Crafts() == 3)
	w.Crafting.selected = smelt
	Check("picked: another recipe starts with 1", w.Crafting:Crafts() == 1)
	w.Crafting:SetCrafts(2)
	w.Crafting.selected = helm
	Check("picked: back on the helm, its 3 again", w.Crafting:Crafts() == 3)
	w.Crafting:Evaluate()
	Check("picked: kept through a new ranking", w.Crafting.selected.recipe.id == 9001 and w.Crafting:Crafts() == 3)
	Check("picked: in memory only", w.store.picked == nil and AUCTION:find("Crafting.picked = {}", 1, true) ~= nil)
end

do
	-- 80 recipes: counted 25 per frame, the ranking when all are done.
	local w = NewWorld()
	local recipes = {}
	for i = 1, 80 do recipes[10000 + i] = { name = ("Thing %02d"):format(i), out = 20000 + i, n = 1, r = { { id = BAR, count = 1 } } } end
	w.store.known["Tester - Realm"].Many = { recipes = recipes }
	w.Crafting:Evaluate()
	Check("frames: not all at once", w.Crafting.list == nil and w.Crafting.evaluating ~= nil)
	w.Advance(0.1)
	Check("frames: done after a few frames", w.Crafting.list and #w.Crafting.list == 83 and w.Crafting.evaluating == nil,
		w.Crafting.list and #w.Crafting.list)
	-- A newer count wins over one still running.
	local ranked, Ranked = 0, w.Crafting.Ranked
	w.Crafting.Ranked = function(self, list) ranked = ranked + 1; return Ranked(self, list) end
	w.Crafting:Evaluate()
	local first = w.Crafting.evaluating
	w.Crafting:Evaluate()
	Check("frames: a newer count replaces the running one", w.Crafting.evaluating ~= first)
	w.Advance(0.1)
	Check("frames: one ranking in the end, the older count dropped", #w.Crafting.list == 83 and ranked == 1, ranked)
	-- Few recipes: at once.
	local few = NewWorld()
	few.Crafting:Evaluate()
	Check("frames: a few recipes at once", few.Crafting.list and #few.Crafting.list == 3)
end

do
	-- An item stack (5 units in one auction) is no material: the Sniper
	-- never buys it. Its buyout per item still undercuts a sale.
	local w = NewWorld()
	local listings = w.Crafting.Listings({ { price = 100, quantity = 5 }, { price = 90, quantity = 1, own = true },
		{ price = 130, quantity = 1 } }, false)
	Check("listings: an item stack is not to buy", #listings.rows == 1 and listings.rows[1].unit == 130 and listings.rows[1].price == 130
		and listings.rows[1].whole == true, #listings.rows)
	Check("listings: its buyout per item is the others' lowest", listings.lowest == 100 and listings.offers == 2, listings.lowest)
	-- A material only as a stack of 5: no good plan, no buy list.
	w = NewWorld()
	Market(w)
	w.commodity[BAR], w.commodity[ORE] = false, false
	w.itemRows[BAR] = { { buyoutAmount = GOLD, quantity = 5, auctionID = 11, itemKey = { itemID = BAR, itemLevel = 0 } } }
	w.itemRows[ORE] = {}
	w.Crafting:Check()
	w.Run(40)
	local helm
	for _, entry in ipairs(w.Crafting.list or {}) do if entry.recipe.id == 9001 then helm = entry end end
	w.Crafting.selected = helm
	local lists = #w.buyLists
	w.Crafting:MakeBuyList(helm)
	Check("stack: a material only as a stack is missing", helm and helm.status == "short" and #w.buyLists == lists, helm and helm.status)
	-- The product as a stack of 3 at 5g each undercuts the sale price.
	local ctx = NewCtx({ [HELM] = { rows = {}, lowest = 5 * GOLD, usual = 6 * GOLD } })
	Check("stack: the product's stack undercuts per item", CP.Revenue(ctx, HELM).quick == 5 * GOLD - 1, CP.Revenue(ctx, HELM).quick)
end

---------------------------------------------------------------------------
-- Second review: what may be bought, and what the numbers rest on
---------------------------------------------------------------------------
local function FindRecipe(list, id)
	for _, entry in ipairs(list or {}) do if entry.recipe.id == id then return entry end end
end

-- Answers every search but those of the items in `skip` (they time out).
local function RunExcept(w, skip, seconds)
	for _ = 1, seconds * 2 do
		w.Advance(0.5)
		local last = w.searches[#w.searches]
		if last and not skip[last.itemID] then w.api.Deliver(last.itemID) end
	end
end

do
	-- 1: a ranking from saved prices stays unbuyable while "Check profit"
	-- runs: the helm usual 6g, the ore 30s, a click on Check profit, at once
	-- Make buy list and Pin.
	local w = NewWorld()
	w.usual[HELM], w.usual[BAR], w.usual[ORE] = 6 * GOLD, GOLD, 3000
	w.Crafting:OnShow()
	Market(w)
	w.Crafting:Check()
	local helm = FindRecipe(w.Crafting.list, 9001)
	w.Crafting.selected = helm
	local lists, pins = #w.buyLists, #w.planner.pins
	w.Crafting:MakeBuyList(helm)
	w.Crafting:Pin(helm)
	Check("stale: no buy list from the saved prices right after the click", #w.buyLists == lists, #w.buyLists - lists)
	Check("stale: no pin either", #w.planner.pins == pins)
	Check("stale: the list says it is not current", w.Crafting.list.stale == true and w.Crafting:Chosen(helm) == nil)
	w.Run(4)
	w.Crafting:MakeBuyList(helm)
	Check("stale: nor halfway through the check", #w.buyLists == lists and w.Crafting.running == true)
	w.Run(30)
	helm = FindRecipe(w.Crafting.list, 9001)
	w.Crafting.selected = helm
	w.Crafting:MakeBuyList(helm)
	Check("stale: after the check the buy list works", #w.buyLists == lists + 1 and not w.Crafting.list.stale)
end

do
	-- 1: Cancel before the first search went out: the saved prices' ranking
	-- stays, and stays unbuyable.
	local w = NewWorld()
	w.usual[HELM], w.usual[BAR], w.usual[ORE] = 6 * GOLD, GOLD, 3000
	w.Crafting:OnShow()
	w.ready = false
	w.Crafting:Check()
	w.Crafting:Stop("Profit check canceled.")
	local helm = FindRecipe(w.Crafting.list, 9001)
	w.Crafting.selected = helm
	local lists = #w.buyLists
	w.Crafting:MakeBuyList(helm)
	Check("stale: canceled before any search, still no buy list", #w.buyLists == lists and not w.Crafting.running)
	-- A vendor mark halfway through a check counts the ranking again from
	-- half the listings: no buy list until the check is done.
	w = NewWorld()
	w.usual[BAR], w.usual[ORE] = GOLD, 3000
	w.Crafting:OnShow()
	Market(w)
	w.Crafting:Check()
	w.Run(5)
	w.Crafting:ToggleVendor(STONE)
	helm = FindRecipe(w.Crafting.list, 9001)
	w.Crafting.selected = helm
	lists = #w.buyLists
	w.Crafting:MakeBuyList(helm)
	Check("running: no buy list from a count halfway through the check", #w.buyLists == lists and w.Crafting.running == true)
end

do
	-- 2: the helm's search times out (twice): its price is not checked.
	local w = NewWorld()
	Market(w)
	w.Crafting:Check()
	RunExcept(w, { [HELM] = true }, 90)
	Check("unchecked: the check ends", not w.Crafting.running and w.Crafting.checked == true)
	local helm = FindRecipe(w.Crafting.list, 9001)
	Check("unchecked: the helm is not good but unchecked", helm and helm.status == "unchecked" and helm.reason == "unchecked",
		helm and helm.status)
	Check("unchecked: its own reason text", w.Crafting.ReasonText(helm) == "price not checked", w.Crafting.ReasonText(helm))
	w.Crafting.selected = helm
	local lists = #w.buyLists
	w.Crafting:MakeBuyList(helm)
	Check("unchecked: no buy list, no anyway", #w.buyLists == lists and helm.anyway == nil and w.Crafting:Chosen(helm) == nil)
	Check("unchecked: the finish message counts it", w.status:find("1 products could not be searched", 1, true) ~= nil, w.status)
	local sorted, order = pcall(CP.Sort, { { status = "unchecked", recipe = { id = 1 } }, { status = "short", recipe = { id = 2 } } })
	Check("unchecked: after good and unprofitable in the ranking", sorted and order[1].status == "short")
	-- A product searched with no other offers is not "unchecked".
	w = NewWorld()
	Market(w)
	w.itemRows[HELM] = { ItemRow(5 * GOLD, 3, true) }
	w.Crafting:Check()
	w.Run(40)
	helm = FindRecipe(w.Crafting.list, 9001)
	Check("unchecked: searched without offers is no unchecked", helm and helm.status ~= "unchecked", helm and helm.status)
	-- Materials whose searches failed say so.
	w = NewWorld()
	Market(w)
	w.Crafting:Check()
	RunExcept(w, { [BAR] = true, [ORE] = true }, 120)
	helm = FindRecipe(w.Crafting.list, 9001)
	local bar = helm and helm.plan and helm.plan.materials[1]
	Check("unchecked: a material whose search failed", bar and bar.short and bar.unchecked
		and w.Crafting.SourceText(bar):find("search failed", 1, true) ~= nil, bar and w.Crafting.SourceText(bar))
end

do
	-- 3: coal marked for a vendor without any price: not free.
	local ctx, info = HelmWorld(6 * GOLD, { { GOLD, 100 } })
	info[COAL] = { vendorMarked = true }
	local result = CP.Evaluate(ctx, HELMET)
	Check("vendor price unknown: not good", result.status ~= "good", result.status)
	Check("vendor price unknown: its reason, no anyway", result.reason == "vendorprice" and result.anyway == nil, result.reason)
	Check("vendor price unknown: flagged on the plan", result.plan.unpriced == true and not CP.Profitable(result.plan))
	info[COAL] = { vendorMarked = true, vendor = 500 }
	Check("vendor price known: good again", CP.Evaluate(ctx, HELMET).status == "good")
end

do
	-- 4: a commodity row with units of yours: the other sellers' units count.
	local w = NewWorld()
	local listings = w.Crafting.Listings({ { price = 100, quantity = 10, own = true, owned = 3 }, { price = 120, quantity = 5 },
		{ price = 90, quantity = 4, own = true, owned = 4 } }, true)
	Check("own units: the row less yours", #listings.rows == 2 and listings.rows[1].unit == 100 and listings.rows[1].quantity == 7,
		listings.rows[1] and listings.rows[1].quantity)
	Check("own units: offers and units of others", listings.offers == 2 and listings.units == 12, listings.units)
	local items = w.Crafting.Listings({ { price = 100, quantity = 1, own = true }, { price = 120, quantity = 1 } }, false)
	Check("own units: item auctions unchanged (yours drop out)", #items.rows == 1 and items.rows[1].unit == 120)
	-- From the game's rows (numOwnerItems) through the search.
	w = NewWorld()
	Market(w)
	w.commodityRows[ORE] = { { unitPrice = 2000, quantity = 5, numOwnerItems = 2, containsOwnerItem = true, auctionID = 1 }, Row(3000, 40) }
	w.Crafting:Check()
	w.Run(30)
	local ore = w.Crafting.results[ORE]
	Check("own units: 3 of the 5 at 20s are others'", ore.rows[1].unit == 2000 and ore.rows[1].quantity == 3, ore.rows[1].quantity)
	Check("own units: the others' lowest is that row (stock before)", w.M.OtherLowest(ORE) == 2000, w.M.OtherLowest(ORE))
	w.commodityRows[ORE] = { { unitPrice = 2000, quantity = 5, numOwnerItems = 5, containsOwnerItem = true, auctionID = 1 }, Row(3000, 40) }
	w.Crafting.results = {}
	w.Crafting:Check()
	w.Run(30)
	Check("own units: a row all yours drops out", w.Crafting.results[ORE].rows[1].unit == 3000 and w.M.OtherLowest(ORE) == 3000)
end

do
	-- 6: a vendor mark with 83 recipes (counted over frames): Make buy list
	-- before the new count is done buys nothing, the next one has no ore.
	local w = NewWorld()
	local recipes = {}
	for i = 1, 80 do
		recipes[10000 + i] = { name = ("Thing %02d"):format(i), out = 20000 + i, n = 1, r = { { id = BAR, count = 1 } } }
		w.bind[20000 + i] = 1   -- soulbound: not searched, the check stays short
	end
	w.store.known["Tester - Realm"].Many = { recipes = recipes }
	Market(w)
	w.Crafting:Check()
	w.Run(60)
	local helm = FindRecipe(w.Crafting.list, 9001)
	Check("mark: the helm buys ore first", helm and helm.status == "good" and helm.plan.materials[1].source == "smelt")
	w.Crafting.selected = helm
	w.Crafting:ToggleVendor(ORE)
	Check("mark: counted again over frames", w.Crafting.evaluating ~= nil)
	local lists = #w.buyLists
	w.Crafting:MakeBuyList(helm)
	local handed = w.buyLists[#w.buyLists]
	local ore = false
	for _, order in ipairs(#w.buyLists > lists and handed.orders or {}) do if order.itemID == ORE then ore = true end end
	Check("mark: the ore is not on a buy list made right after", not ore and #w.buyLists == lists, #w.buyLists - lists)
	w.Advance(0.1)
	helm = FindRecipe(w.Crafting.list, 9001)
	w.Crafting.selected = helm
	w.Crafting:MakeBuyList(helm)
	ore = false
	for _, order in ipairs(w.buyLists[#w.buyLists].orders or {}) do if order.itemID == ORE then ore = true end end
	Check("mark: the new count's buy list has no ore", #w.buyLists == lists + 1 and not ore)
end

do
	-- 9: a recipe that makes 1 to 2: counted with 1; an old save's average.
	local w = NewWorld()
	local mine = w.store.known["Tester - Realm"]
	mine.Blacksmithing.recipes[9001].min, mine.Blacksmithing.recipes[9001].max = 1, 2
	mine.Blacksmithing.recipes[9001].n = 1.5
	mine.Mining.recipes[3307].n = 1.5   -- saved before min / max existed
	local helm, smelt
	for _, recipe in ipairs(w.Crafting:Recipes()) do
		if recipe.id == 9001 then helm = recipe elseif recipe.id == 3307 then smelt = recipe end
	end
	Check("yield: the least a craft makes is counted", helm.count == 1 and helm.countMax == 2, helm.count)
	Check("yield: an old average counts its whole part", smelt.count == 1, smelt.count)
	local ctx = HelmWorld(6 * GOLD, { { GOLD, 100 } })
	local plan = CP.Plan(ctx, helm, 3, CP.Revenue(ctx, HELM))
	Check("yield: revenue for 3 crafts is 3 items", plan.units == 3, plan.units)
end

do
	-- 10: the deposit's share per auction house, and the posted item's own
	-- vendor price.
	local AXE = 3855
	local w = NewWorld()
	w.sell = { [AXE] = 11248, ["item:3855:upgraded"] = 22496 }
	local GetItemInfo = w.env.C_Item.GetItemInfo
	w.env.C_Item.GetItemInfo = function(itemID)
		if w.sell[itemID] then return "Axe", nil, nil, nil, nil, nil, nil, 1, nil, nil, w.sell[itemID], nil, nil, 0 end
		return GetItemInfo(itemID)
	end
	w.house = "Horde"
	w.M:LearnDeposit(AXE, 3, 5, 33744)
	local rate, learned = w.Crafting.DepositRate(3)
	Check("house: learned at your faction's house", learned == true and math.abs(rate - 0.6) < 1e-4)
	w.house = "Neutral"
	rate, learned = w.Crafting.DepositRate(3)
	Check("house: not used at a neutral house", learned == false, rate)
	w.house = "Unknown"
	Check("house: an unknown house teaches nothing", w.M:LearnDeposit(AXE, 3, 5, 33744) == nil)
	w.house = "Horde"
	w.store.depositRates[2], w.store.depositRates[3] = 0.15, 0.6   -- the form before the houses
	w.M:LearnDeposit(AXE, 3, 5, 33744)
	Check("house: the old global shares are cleared", w.store.depositRates[2] == nil and w.store.depositRates[3] == nil
		and type(w.store.depositRates.Horde) == "table")
	Check("house: the link's vendor price (an upgraded axe)", w.M:LearnDeposit(AXE, 3, 1, 13498, "item:3855:upgraded") == 0.6,
		w.M:LearnDeposit(AXE, 3, 1, 13498, "item:3855:upgraded"))
	w.env.C_Item.GetItemInfo = GetItemInfo
end

do
	-- 11: what the Sniper bought is in the mail: a new buy list does not buy it again.
	local w = NewWorld()
	Market(w)
	w.Crafting:Check()
	w.Run(30)
	local helm = FindRecipe(w.Crafting.list, 9001)
	w.Crafting.selected = helm
	w.Crafting:MakeBuyList(helm)
	Check("mail: one craft buys 4 ore", w.buyLists[#w.buyLists].orders[1].quantity == 4)
	-- The Sniper bought them after the last look at the mailbox; an older
	-- purchase is already in the store's mail count (not twice).
	w.E.Characters = { Get = function() return { counts = { [ORE] = { 0, 0, 2, 0 } }, mailUpdated = 1700000050 } end }
	w.inMail = { { itemID = ORE, quantity = 2, at = 1700000040 }, { itemID = ORE, quantity = 2, at = 1700000200 } }
	local have, bags, mail = w.Crafting.Have(ORE)
	Check("mail: the store's mail and the Sniper's newer purchase", have == 4 and mail == 4 and bags == 0, have)
	w.Crafting:Evaluate()
	helm = FindRecipe(w.Crafting.list, 9001)
	w.Crafting.selected = helm
	local plan = w.Crafting:Chosen(helm)
	Check("mail: the 4 ore come from the mail", plan and plan.materials[1].sub[1].fromMail == 4, plan and plan.materials[1].sub
		and plan.materials[1].sub[1].fromMail)
	w.Crafting:MakeBuyList(helm)
	local orders = w.buyLists[#w.buyLists].orders
	Check("mail: nothing bought again", orders == nil or #orders == 0, orders and #orders)
	Check("mail: the steps say get it from the mail", w.Crafting.Steps(plan, helm.recipe)[1]:find("Get from the mail", 1, true) ~= nil)
end

do
	-- 12: your own stock without any price.
	local ctx, info = HelmWorld(6 * GOLD, { { GOLD, 100 } })
	info[BAR] = { have = 4, bags = 4 }
	local result = CP.Evaluate(ctx, HELMET)
	local bar = result.plans[1].materials[1]
	Check("no price: own stock counted 0, flagged", bar.unvalued == true and bar.haveValue == 0 and result.plans[1].unvalued == true)
	local w = NewWorld()
	Check("no price: the line says so", w.Crafting.SourceText(bar):find("no price: counted 0", 1, true) ~= nil, w.Crafting.SourceText(bar))
end

---------------------------------------------------------------------------
-- The recipe scan: a guild member's profession, a switch halfway, the yield
---------------------------------------------------------------------------
local SCAN = Between(AUCTION, "-- The profession a recipe belongs to (its name)",
	"---------------------------------------------------------------------------\n-- Theme:", "Auction.lua recipe scan")
local function ScanWorld()
	local s = { timers = {}, store = { recipes = {} }, guild = false, ids = {}, schematics = {}, profession = {}, slots = {}, names = {} }
	local TS = {
		GetRecipeSchematic = function(id) return s.schematics[id] end,
		GetRecipeInfo = function() return { learned = true } end,
		GetAllRecipeIDs = function() return s.ids end,
		IsNPCCrafting = function() return false end,
		IsTradeSkillLinked = function() return false end,
		IsTradeSkillGuild = function() return s.guild end,
		GetProfessionInfoByRecipeID = function(id) return { professionName = s.profession[id] } end,
		GetBaseProfessionInfo = function() return {} end,
	}
	local M = { active = true, db = { craftingPrices = true } }
	local function Get(fn, ...)
		if type(fn) ~= "function" then return nil end
		local results = { pcall(fn, ...) }
		if results[1] then return unpack(results, 2) end
	end
	local env = setmetatable({
		M = M, C_TradeSkillUI = TS, Enum = {}, Get = Get, time = function() return 1 end,
		E = { charKey = "Tester - Realm", Plain = function(value) return value end },
		Store = function() return s.store end,
		Recipes = function() return s.store.recipes end,
		C_Timer = { After = function(_, fn) s.timers[#s.timers + 1] = fn end },
		GetProfessions = function() return s.slots[1], s.slots[2], s.slots[3], s.slots[4], s.slots[5] end,
		GetProfessionInfo = function(slot) return s.names[slot] end,
	}, { __index = _G })
	local chunk = assert(loadstring(SCAN, "@EldoUI/Modules/Auction.lua (recipe scan)"))
	setfenv(chunk, env)
	chunk()
	s.M = M
	function s.Finish()
		while #s.timers > 0 do
			local list = s.timers
			s.timers = {}
			for _, fn in ipairs(list) do fn() end
		end
	end
	function s.Add(id, profession, low, high)
		s.profession[id] = profession
		s.schematics[id] = { name = "Recipe " .. id, outputItemID = 50000 + id, quantityMin = low or 1, quantityMax = high or 1,
			reagentSlotSchematics = { { reagents = { { itemID = BAR } }, quantityRequired = 2 } } }
	end
	return s
end
local function Count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

do
	-- 5: a guild member's profession (the guild roster's View) is not yours.
	local s = ScanWorld()
	s.Add(1, "Blacksmithing")
	s.ids = { 1 }
	s.guild = true
	s.M:ScanRecipes()
	s.Finish()
	Check("guild: not saved as your recipes", s.store.known == nil)
	s.guild = false
	s.M:ScanRecipes()
	s.Finish()
	Check("guild: your own window is", s.store.known and Count(s.store.known["Tester - Realm"].Blacksmithing.recipes) == 1)
end

do
	-- 7: another profession's window while a scan runs: the new list from its start.
	local s = ScanWorld()
	local smithing, mining = {}, {}
	for i = 1, 60 do s.Add(i, "Blacksmithing"); smithing[i] = i end
	for i = 1, 30 do s.Add(100 + i, "Mining"); mining[i] = 100 + i end
	s.ids = smithing
	s.M:ScanRecipes()       -- 40 at once, the rest in the next frame
	s.ids = mining
	s.M:ScanRecipes()
	s.Finish()
	local mine = s.store.known and s.store.known["Tester - Realm"] or {}
	Check("switch: all 30 Mining recipes", mine.Mining and Count(mine.Mining.recipes) == 30, mine.Mining and Count(mine.Mining.recipes))
	Check("switch: the half Blacksmithing scan is not saved", mine.Blacksmithing == nil)
	-- The same list again (the window updates) goes on.
	s = ScanWorld()
	for i = 1, 60 do s.Add(i, "Blacksmithing") end
	s.ids = smithing
	s.M:ScanRecipes()
	s.M:ScanRecipes()
	s.Finish()
	mine = s.store.known["Tester - Realm"]
	Check("switch: an update of the same list goes on", Count(mine.Blacksmithing.recipes) == 60)
end

do
	-- 9: the least and the most a craft makes are kept.
	local s = ScanWorld()
	s.Add(1, "Blacksmithing", 1, 2)
	s.ids = { 1 }
	s.M:ScanRecipes()
	s.Finish()
	local recipe = s.store.known["Tester - Realm"].Blacksmithing.recipes[1]
	Check("yield: min and max saved", recipe.min == 1 and recipe.max == 2 and recipe.n == 1.5, recipe.min)
end

do
	-- 8: a profession goes only when the last read named it and this one does not.
	local s = ScanWorld()
	local function Known()
		s.store.known = { ["Tester - Realm"] = { Blacksmithing = { recipes = {} }, Mining = { recipes = {} },
			["First Aid"] = { recipes = {} }, ["?"] = { recipes = {} } }, ["Other - Realm"] = { Mining = { recipes = {} } } }
		return s.store.known["Tester - Realm"]
	end
	local mine = Known()
	Check("prune: exists", type(s.M.PruneKnown) == "function")
	if type(s.M.PruneKnown) == "function" then
		-- The game's names never match the window's: nothing goes.
		s.slots[1], s.names[7] = 7, "Classic Blacksmithing"
		s.slots[2], s.names[9] = 9, "Classic Mining"
		s.M:PruneKnown()
		s.slots[2] = nil
		s.M:PruneKnown()
		Check("prune: names that never match remove nothing", mine.Blacksmithing and mine.Mining and mine["First Aid"] and mine["?"])
		-- Matching names: First Aid never listed stays; Mining listed, then gone, goes.
		s = ScanWorld()
		mine = Known()
		s.slots[1], s.names[7] = 7, "Blacksmithing"
		s.slots[2], s.names[9] = 9, "Mining"
		Check("prune: the first read removes nothing", s.M:PruneKnown() == 0 and mine.Mining ~= nil)
		-- A read without any name: no change, the kept names stay.
		s.slots[1], s.slots[2] = nil, nil
		Check("prune: an empty read changes nothing", s.M:PruneKnown() == nil and mine.Mining ~= nil
			and ((s.store.profs or {})["Tester - Realm"] or {}).Mining == true)
		s.slots[1] = 7
		Check("prune: Mining named before and missing now goes", s.M:PruneKnown() == 1 and mine.Mining == nil and mine.Blacksmithing ~= nil)
		Check("prune: First Aid, never named, stays", mine["First Aid"] ~= nil and mine["?"] ~= nil)
		Check("prune: other characters stay", s.store.known["Other - Realm"].Mining ~= nil)
	end
end

-- Options changed on the options page after the count (most crafts, your
-- own materials): no buy list from the old plans until counted again.
do
	local w = NewWorld()
	Market(w)
	w.Crafting:Check()
	w.Run(30)
	local helm = FindRecipe(w.Crafting.list, 9001)
	w.Crafting.selected = helm
	Check("options: a plan to buy for", w.Crafting:Chosen(helm) ~= nil)
	w.M.db.craftMaxCrafts = 2
	Check("options: most crafts changed: no plan", w.Crafting:Chosen(helm) == nil)
	w.M.db.craftMaxCrafts = 5
	w.M.db.craftOwnUse = false
	Check("options: own materials changed: no plan", w.Crafting:Chosen(helm) == nil)
	w.Crafting:Evaluate()
	for _ = 1, 10 do w.Advance(0.01) end
	helm = FindRecipe(w.Crafting.list, 9001)
	Check("options: counted again, a plan again", w.Crafting:Chosen(helm) ~= nil)
	-- The thresholds alone need no new count (the choice applies them).
	w.M.db.craftMinMargin = 21
	Check("options: a threshold needs no new count", w.Crafting:Chosen(helm) ~= nil)
end

print(("Crafting profit: %d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
