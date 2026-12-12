-- Offline test for the AH Comparison tab: the sums in
-- EldoUI/Modules/Arbitrage.lua and the check, buy list and "Sell here"
-- list in EldoUI/Modules/Auction.lua. Run from the repository root:
--   lua5.1 tools/auction/test_arbitrage.lua
-- Arbitrage.lua is loaded as it is. From Auction.lua the real code is cut
-- out between fixed markers (a renamed part makes the test fail instead of
-- testing a stale copy): the throttle and the item price search ("local
-- waiter, poll" up to the panel), Crafting Profit's core (its listings,
-- deposit and stock helpers) and the AH Comparison's core ("-- AH
-- comparison core: begin" / "-- AH comparison core: end"). The auction
-- house is the same kind of model of C_AuctionHouse as in
-- test_crafting_profit.lua: searches answer when the test says so, and
-- every protected call is recorded.
-- Checked:
--   * the worked example: 30 units at 1g in the neutral house, 1.6g lowest
--     and 1.5g usual at the faction house (5 % cut): price, net, maxUnit,
--     profit, margin and the reasons when the data is not sure
--   * maxUnit is the highest unit price that meets both thresholds
--   * both directions from the same sums: the cuts decide which way pays
--   * rows from the cheapest up to maxUnit and the most units; item stacks
--     never bought but counted as competition; your own units taken out of
--     mixed commodity rows
--   * every item with a profit at the saved prices is ranked (counted over
--     several frames); Check now searches only the first `candidates`
--   * from saved prices only a buy list of picked rows (up to the most
--     units, at most the price that still pays or the saved price under
--     the margin); none while a check runs, while the ranking is counted
--     again or after the window closed; searches that failed or were not
--     made are not bought unless picked
--   * the check is kept: the next visit and a reload rank with it until it
--     is older than the check age; a full scan's listings as long; what was
--     bought from them counts until the next check
--   * picks of rows that don't pay: not sure rows up to maxUnit, rows
--     under the thresholds only at their own cheapest price, never a loss,
--     nothing to buy, no sale price or a row of the other house
--   * the check: each candidate searched once, never two searches closer
--     than 2 s, only while the window is open, stop on Cancel and on close
--   * the buy list: source "arbitrage", maxUnit, the most gold per list,
--     picked rows; the Sniper's limit hint and the raise
--   * a full scan as the source of the listings
--   * what the Sniper bought is kept for the other house, a post there takes
--     it off, Open in Quick Sell only picks the item
--   * nothing in the calculator or the page buys, bids, confirms, posts or
--     cancels; the page reaches its actions only from clicks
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
local ARBITRAGE = ReadFile("EldoUI/Modules/Arbitrage.lua")
local CRAFTPROFIT = ReadFile("EldoUI/Modules/CraftProfit.lua")
local ARBITRAGE_CODE = ARBITRAGE:gsub("%-%-[^\n]*", "")
local SEARCH = Between(AUCTION, "local waiter, poll", "-- Panel on top of Blizzard's auction window", "Auction.lua search")
local CRAFT_CORE = Between(AUCTION, "-- Crafting profit core: begin", "-- Crafting profit core: end", "Auction.lua crafting core")
local CORE = Between(AUCTION, "-- AH comparison core: begin", "-- AH comparison core: end", "Auction.lua comparison core")
local PAGE = Between(AUCTION, "-- AH comparison core: begin", "---------------------------------------------------------------------------\n-- Events", "Auction.lua comparison page")
local PAGE_CODE = PAGE:gsub("%-%-[^\n]*", "")

local passed, failed = 0, 0
local function Check(name, ok, detail)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL " .. name .. (detail ~= nil and (": " .. tostring(detail)) or ""))
	end
end

local function Load(text, name, key)
	local E = {}
	local chunk = assert(loadstring(text, name))
	chunk("EldoUI", E)
	return E[key]
end
local AR = Load(ARBITRAGE, "@EldoUI/Modules/Arbitrage.lua", "Arbitrage")
local CP = Load(CRAFTPROFIT, "@EldoUI/Modules/CraftProfit.lua", "CraftProfit")

local GOLD, SILVER, HOUR = 10000, 100, 3600

---------------------------------------------------------------------------
-- Static checks
---------------------------------------------------------------------------
do
	local actions = { "PlaceBid", "StartCommoditiesPurchase", "ConfirmCommoditiesPurchase", "PostCommodity", "PostItem",
		"CancelAuction", "CancelCommoditiesPurchase", "CancelSell", "ReplicateItems", "SendBrowseQuery", "SendSearchQuery" }
	for _, api in ipairs(actions) do
		Check("static: Arbitrage.lua never names " .. api, not ARBITRAGE_CODE:find(api, 1, true))
		Check("static: the AH Comparison page never names " .. api, not PAGE_CODE:find(api, 1, true))
	end
	Check("static: Arbitrage.lua never touches the game", not ARBITRAGE_CODE:find("C_AuctionHouse", 1, true)
		and not ARBITRAGE_CODE:find("AH%.") and not ARBITRAGE_CODE:find("SearchItem") and not ARBITRAGE_CODE:find("SetBuyList")
		and not ARBITRAGE_CODE:find("C_Item") and not ARBITRAGE_CODE:find("E%.modules") and not ARBITRAGE_CODE:find("C_Timer"))
	for _, call in ipairs({ "Sniper:%w+%(", "Sniper%.%w+%(", "SnipeBinding", ":Press%(", ":Step%(", ":Buy%(", ":Confirm%(", ":Post%(" }) do
		Check("static: the AH Comparison page never calls " .. call, not PAGE_CODE:find(call))
	end
	local searches = 0
	for _ in PAGE_CODE:gmatch("M:SearchItem%(") do searches = searches + 1 end
	Check("static: the page searches in one place only", searches == 1, searches)
	Check("static: the page hands purchases only to the arbitrage buy list",
		select(2, PAGE_CODE:gsub('M:SetBuyList%("arbitrage", orders, { market = list.market, visit = M.Visit%(%) }%)', "")) == 1
		and select(2, PAGE_CODE:gsub('M:SetBuyList%("arbitrage", nil%)', "")) == 1 and select(2, PAGE_CODE:gsub("SetBuyList", "")) == 2)
	Check("static: the page's full scan is the shared button (a click)", select(2, PAGE_CODE:gsub("M:FullScan%(", "")) == 0
		and select(2, PAGE_CODE:gsub("M:FullScanButton%(frame", "")) == 1)
	-- The page's actions only from a click: each call stands in the handler
	-- of the last SetScript before it, an OnClick (or a list's onClick).
	for _, action in ipairs({ "Check", "MakeBuyList", "RaiseLimit", "OpenSell", "RemoveBought", "TogglePick" }) do
		local count, handler = 0, nil
		for line in (AUCTION .. "\n"):gmatch("([^\n]*)\n") do
			handler = line:match(':SetScript%("(%w+)"') or (line:match("^%s*onClick = function") and "onClick")
				or (line:match("^%s*function ") and "function") or handler
			if line:find("Compare:" .. action .. "(", 1, true) and not line:match("^%s*function ") then
				count = count + 1
				Check("static: Compare:" .. action .. " only from a click", handler == "OnClick" or handler == "onClick", line)
			end
		end
		Check("static: Compare:" .. action .. " has its button", count == 1, count)
	end
	Check("static: closing the window stops the check",
		Between(AUCTION, "function M:OnAuctionHouseClosed()", "local AH_EVENTS", "close"):find("Compare:OnClosed()", 1, true) ~= nil)
	Check("static: the module going off stops the check",
		Between(AUCTION, "function M:OnDisable()", "function M:OnProfileChanged()", "disable"):find("Compare:Stop()", 1, true) ~= nil)
	Check("static: the tab is one of EldoUI's auction tabs",
		AUCTION:find('local TABS = { "Shopping", "Selling", "Cancelling", "Sniper", "Crafting", "Compare" }', 1, true) ~= nil)
	Check("static: Arbitrage.lua loads before Auction.lua",
		ReadFile("EldoUI/EldoUI.toc"):find("Modules\\Arbitrage.lua\nModules\\CraftProfit.lua\nModules\\Auction.lua", 1, true) ~= nil)
	local settle = Between(AUCTION, "function Sniper:Settle(", "function Sniper:Expire(", "settle")
	Check("static: a settled purchase reaches the AH Comparison", settle:find("M:OnBuyListBought(order, purchase, true)", 1, true) ~= nil)
	local late = Between(AUCTION, "function Sniper:LateAnswer(", "function Sniper:OnPurchased(", "late answer")
	Check("static: a late failure takes it back", late:find("M:OnBuyListBought(order, purchase, false)", 1, true) ~= nil)
	local post = Between(AUCTION, "function Selling:Post()", "function Selling:Skip()", "post")
	Check("static: a Quick Sell post reaches the AH Comparison", post:find("Compare:OnPosted(market, sell.dbKey, quantity)", 1, true) ~= nil)
	local replicate = Between(AUCTION, "local function ReadReplicate()", "function M:OnReplicateList()", "replicate")
	Check("static: a full scan counts other sellers' units", replicate:find("scan.units[key] = (scan.units[key] or 0) + count", 1, true) ~= nil
		and replicate:find("if not own and unit > 0 then", 1, true) ~= nil)
	Check("static: a full scan's listings go to the comparison only when whole",
		Between(AUCTION, "local function FinishScan(", "local function ReadReplicate()", "finish"):find(
			"if not partial then", 1, true) ~= nil)
	-- The interval's floor.
	Check("static: the check's interval is at least 2 s", CORE:find("local COMPARE_MIN_INTERVAL = 2", 1, true) ~= nil
		and CORE:find("return max(COMPARE_MIN_INTERVAL, seconds)", 1, true) ~= nil)
end

---------------------------------------------------------------------------
-- The calculator
---------------------------------------------------------------------------
local ITEM, OTHER, SWORD = 2772, 3575, 7914

local function Ctx(settings, cut, now)
	return {
		now = now or 1000 * HOUR, settings = AR.Settings(settings), cut = cut or 0.05,
		undercut = function(price) return price - 1 end,
		deposit = function() return 30 end,
	}
end

-- The worked example of the task: neutral buy 30 at 1g, the faction house
-- lowest 1.6g, usual 1.5g, 5 % cut, undercut by 1 copper.
do
	local ctx = Ctx({ maxQty = 30 }, AR.Cut("Alliance"))
	Check("cut: faction 5 %", AR.Cut("Alliance") == 0.05 and AR.Cut("Horde") == 0.05)
	Check("cut: neutral 15 %", AR.Cut("Neutral") == 0.15)
	local there = { lowest = 16000, usual = 15000, days = 7, at = ctx.now - 2 * HOUR, units = 120 }
	local item = { key = ITEM, itemID = ITEM, name = "Iron Ore",
		here = { rows = { { unit = 10000, quantity = 30 } }, checked = true, offers = 1, units = 30 }, there = there }
	local result = AR.Evaluate(ctx, item)
	local sale = result.sale
	Check("example: sells at the usual price (lower than 1.6g undercut)", sale.price == 15000 and sale.quick == 15999, sale.price)
	Check("example: net after the 5 % cut", sale.net == 14250, sale.net)
	Check("example: maxUnit is the highest price for 20 % and 20s", result.maxUnit == 11875, result.maxUnit)
	Check("example: maxUnit meets both thresholds", AR.Meets(14250, 11875, ctx.settings))
	Check("example: one copper more does not", not AR.Meets(14250, 11876, ctx.settings))
	Check("example: all 30 units", result.quantity == 30 and result.cost == 300000, result.quantity)
	Check("example: profit 30 x 4250", result.profit == 127500 and result.perUnit == 4250, result.profit)
	Check("example: margin 42.5 %", math.abs(result.margin - 42.5) < 1e-9, result.margin)
	Check("example: good, no reason", result.status == "good" and result.reason == nil, result.reason)
	Check("example: deposit there shown, not taken off", sale.deposit == 30 and result.profit == 127500)
	Check("example: data there 2 h old, 7 days, 120 listed", sale.age == 2 * HOUR and sale.days == 7 and sale.units == 120)
	-- The most units: 20 to start.
	result = AR.Evaluate(Ctx(nil, 0.05, ctx.now), item)
	Check("example: 20 units at the default most", result.quantity == 20 and result.profit == 20 * 4250, result.quantity)
	-- Not sure: each reason, and no buy list.
	local function With(change, settings)
		local copy = { key = ITEM, itemID = ITEM, name = "Iron Ore", here = {}, there = {} }
		for k, v in pairs(item.here) do copy.here[k] = v end
		for k, v in pairs(there) do copy.there[k] = v end
		change(copy)
		return AR.Evaluate(Ctx(settings or { maxQty = 30 }, 0.05, ctx.now), copy)
	end
	local r = With(function(c) c.there.usual, c.there.days = nil, 2 end)
	Check("example: no usual price there: not sure", r.reason == "nobasis" and r.status == "unsure" and not AR.Buyable(r), r.reason)
	Check("example: without the usual price the undercut lowest stands", r.sale.price == 15999, r.sale.price)
	r = With(function(c) c.there.at = ctx.now - 25 * HOUR end)
	Check("example: data there older than 24 h: not current", r.reason == "stale" and not AR.Buyable(r), r.reason)
	r = With(function(c) c.there.at = ctx.now - 23 * HOUR end)
	Check("example: 23 h is current", r.reason == nil, r.reason)
	r = With(function(c) c.there.at = ctx.now - 3 * HOUR end, { maxQty = 30, maxAge = 2 * HOUR })
	Check("example: the most age is a setting", r.reason == "stale", r.reason)
	r = With(function(c) c.there.at = nil end)
	Check("example: a price without a time is not current", r.reason == "stale", r.reason)
	r = With(function(c) c.here.checked = false end)
	Check("example: not checked here: not bought", r.reason == "unchecked" and not AR.Buyable(r), r.reason)
	r = With(function(c) c.variants = true end)
	Check("example: weapon or armor: not sure", r.reason == "variants" and not AR.Buyable(r), r.reason)
	r = With(function(c) c.variants = true; c.there.usual = nil end, { maxQty = 30, allowUnsure = true })
	Check("example: allowUnsure lets not-sure rows through", r.reason == nil and AR.Buyable(r), r.reason)
	r = With(function(c) c.here.checked = false end, { maxQty = 30, allowUnsure = true })
	Check("example: allowUnsure never lets unchecked through", r.reason == "unchecked", r.reason)
	r = With(function(c) c.there.at = ctx.now - 30 * HOUR end, { maxQty = 30, allowUnsure = true })
	Check("example: allowUnsure never lets old data through", r.reason == "stale", r.reason)
	r = With(function(c) c.there = nil end)
	Check("example: no price there", r.status == "noprice" and r.reason == "noprice", r.reason)
	r = With(function(c) c.here.rows = { { unit = 13000, quantity = 30 } } end)
	Check("example: 1.3g each: margin under 20 %", r.reason == "margin" and r.quantity == 0 and r.unit == 13000, r.reason)
	r = With(function(c) c.here.rows = { { unit = 14250, quantity = 30 } } end)
	Check("example: 1.425g each: no profit", r.reason == "loss", r.reason)
	r = With(function(c) c.here.rows = { { unit = 1000, quantity = 30 } }; c.there.usual = 2200; c.there.lowest = 2300 end, { maxQty = 30, minMargin = 0 })
	Check("example: 10s profit each: under 20s", r.reason == "gold", r.reason)
	r = With(function(c) c.here.rows = {} end)
	Check("example: nothing listed here", r.reason == "nostock", r.reason)
	-- An economic reason goes first: a loss stays a loss with old data.
	r = With(function(c) c.here.rows = { { unit = 20000, quantity = 3 } }; c.there.at = ctx.now - 30 * HOUR end)
	Check("example: no profit before old data", r.reason == "loss", r.reason)
end

-- maxUnit: the highest unit price that meets both thresholds, for many sales.
do
	local bad
	for _, settings in ipairs({ AR.Settings({}), AR.Settings({ minMargin = 0, minCopper = 0 }), AR.Settings({ minMargin = 33, minCopper = 1 }),
		AR.Settings({ minMargin = 150, minCopper = 5000 }) }) do
		for net = 1, 60000, 37 do
			local unit = AR.MaxUnit(net, settings)
			if unit > 0 and not AR.Meets(net, unit, settings) then bad = ("net %d unit %d"):format(net, unit) end
			if AR.Meets(net, unit + 1, settings) then bad = ("net %d unit+1 %d"):format(net, unit + 1) end
		end
	end
	Check("maxUnit: meets both, one copper more misses (every sale)", bad == nil, bad)
	Check("maxUnit: nothing for a sale of 0", AR.MaxUnit(0, AR.Settings({})) == 0)
end

-- Both directions from the same sums: the same 1g in both houses pays
-- neither way; a gap pays only where the cut leaves enough.
do
	local now = 1000 * HOUR
	local function Way(buy, sell, cutThere)
		local item = { key = ITEM, itemID = ITEM, here = { rows = { { unit = buy, quantity = 10 } }, checked = true },
			there = { lowest = sell, usual = sell, days = 7, at = now } }
		return AR.Evaluate(Ctx({ minMargin = 10, minCopper = 0 }, cutThere, now), item)
	end
	-- Neutral 1g, faction 1.3g.
	local toFaction = Way(10000, 13000, AR.Cut("Horde"))
	local toNeutral = Way(13000, 10000, AR.Cut("Neutral"))
	Check("ways: neutral -> faction pays", toFaction.status == "good", toFaction.reason)
	Check("ways: faction -> neutral does not", toNeutral.reason == "loss", toNeutral.reason)
	-- Faction 1g, neutral 1.3g: the 15 % cut eats the gap to 10.5 %.
	local fromFaction = Way(10000, 13000, AR.Cut("Neutral"))
	Check("ways: faction -> neutral counts the 15 % cut (12999 x 0.85)", fromFaction.net == 11049 and fromFaction.reason == nil, fromFaction.net)
	local thin = Way(10000, 12500, AR.Cut("Neutral"))
	Check("ways: a smaller gap misses the margin there", thin.reason == "margin", thin.reason)
	local same = Way(10000, 12500, AR.Cut("Alliance"))
	Check("ways: the same gap pays into a faction house", same.status == "good", same.reason)
end

-- Rows: cheapest first up to maxUnit and the most units; item stacks are never bought.
do
	local ctx = Ctx({ maxQty = 12 })
	local item = { key = ITEM, itemID = ITEM, here = { checked = true, rows = {
		{ unit = 9000, quantity = 5 }, { unit = 10000, quantity = 5 }, { unit = 11000, quantity = 5 }, { unit = 12000, quantity = 50 },
	} }, there = { lowest = 16000, usual = 15000, days = 7, at = ctx.now } }
	local r = AR.Evaluate(ctx, item)
	Check("rows: up to the most units", r.quantity == 12 and r.cost == 5 * 9000 + 5 * 10000 + 2 * 11000 and r.highest == 11000, r.cost)
	r = AR.Evaluate(Ctx({ maxQty = 5 }), item)
	Check("rows: the dearest unit taken stops at the most units", r.quantity == 5 and r.highest == 9000, r.highest)
	ctx = Ctx({ maxQty = 100 })
	r = AR.Evaluate(ctx, item)
	Check("rows: never over maxUnit (12000 > 11875)", r.quantity == 15 and r.highest == 11000, r.quantity)
	local stacks = { key = SWORD, itemID = SWORD, here = { checked = true, rows = {
		{ unit = 5000, quantity = 4, whole = true, price = 5000 }, { unit = 9000, quantity = 1, whole = true, price = 9000 },
	} }, there = { lowest = 16000, usual = 15000, days = 7, at = ctx.now } }
	r = AR.Evaluate(ctx, stacks)
	Check("rows: an item stack of 4 is not bought", r.quantity == 1 and r.cost == 9000, r.quantity)
end

-- The buy list: only good rows, the picked ones, the most gold.
do
	local ctx = Ctx({ maxQty = 10, maxListCopper = 15 * GOLD })
	local function Item(id, buy, quantity, checked)
		return { key = id, itemID = id, name = "Item " .. id, here = { checked = checked ~= false, rows = { { unit = buy, quantity = quantity } } },
			there = { lowest = 16000, usual = 15000, days = 7, at = ctx.now } }
	end
	local list = AR.Rank(ctx, { Item(1, 10000, 10), Item(2, 9000, 10), Item(3, 10000, 10, false), Item(4, 14000, 10) })
	Check("rank: good rows first, largest profit first", list[1].item.key == 2 and list[2].item.key == 1 and list[3].status ~= "good")
	local orders, total, skipped = AR.Orders(list, ctx.settings)
	Check("orders: the first fits whole at maxUnit", orders[1].itemID == 2 and orders[1].quantity == 10 and orders[1].maxUnit == 11875)
	Check("orders: the second only partly (15g at most)", orders[2].itemID == 1 and orders[2].quantity == 2
		and total == 12 * 11875 and skipped == 1, orders[2] and orders[2].quantity)
	Check("orders: unchecked and unprofitable rows never", #orders == 2)
	orders = AR.Orders(list, ctx.settings, { [1] = true })
	Check("orders: only the picked row", #orders == 1 and orders[1].itemID == 1 and orders[1].quantity == 10)
	orders = AR.Orders(list, ctx.settings, { [3] = true })
	Check("orders: a picked unchecked row goes (the player's pick), at maxUnit", #orders == 1 and orders[1].itemID == 3
		and orders[1].quantity == 10 and orders[1].maxUnit == 11875, #orders)
	-- Item 4 (1.4g here) misses the margin: a pick buys only at its own price.
	local four = list[4].item.key == 4 and list[4] or list[3]
	Check("pick: a row under the margin can be picked", four.reason == "margin" and AR.Pickable(four), four.reason)
	orders = AR.Orders(list, ctx.settings, { [4] = true })
	Check("pick: at most its own price, not more", #orders == 1 and orders[1].maxUnit == 14000 and orders[1].quantity == 10, orders[1] and orders[1].quantity)
	-- Picked and good rows together: only the picked ones.
	orders = AR.Orders(list, ctx.settings, { [4] = true, [2] = true })
	Check("pick: only the picked rows, the good one first", #orders == 2 and orders[1].itemID == 2 and orders[2].itemID == 4)
	-- A loss, nothing to buy, no sale price: never.
	local loss = AR.Evaluate(ctx, { key = 5, itemID = 5, here = { checked = true, rows = { { unit = 20000, quantity = 3 } } },
		there = { lowest = 16000, usual = 15000, days = 7, at = ctx.now } })
	Check("pick: never at a loss", loss.reason == "loss" and not AR.Pickable(loss))
	local none = AR.Evaluate(ctx, { key = 6, itemID = 6, here = { checked = true, rows = {} }, there = { lowest = 16000, usual = 15000, days = 7, at = ctx.now } })
	Check("pick: never with nothing to buy", none.reason == "nostock" and not AR.Pickable(none))
	local noprice = AR.Evaluate(ctx, { key = 7, itemID = 7, here = { checked = true, rows = { { unit = 100, quantity = 3 } } } })
	Check("pick: never without a sale price", noprice.reason == "noprice" and not AR.Pickable(noprice))
	local elsewhere = AR.Evaluate(ctx, { key = 8, itemID = 8, elsewhere = true, here = { rows = { { unit = 100, quantity = 3 } } },
		there = { lowest = 16000, usual = 15000, days = 7, at = ctx.now } })
	Check("pick: never a row of the other house", elsewhere.reason == "elsewhere" and not AR.Pickable(elsewhere))
	local elsewhereMargin = AR.Evaluate(ctx, { key = 10, itemID = 10, elsewhere = true, here = { rows = { { unit = 14000, quantity = 3 } } },
		there = { lowest = 16000, usual = 15000, days = 7, at = ctx.now } })
	Check("pick: nor one of the other house under the margin", elsewhereMargin.reason == "margin" and not AR.Pickable(elsewhereMargin))
	-- Under the margin with rows above its cheapest price: only those at it.
	local steps = AR.Evaluate(ctx, { key = 9, itemID = 9, here = { checked = true, rows = { { unit = 13000, quantity = 4 },
		{ unit = 13000, quantity = 2 }, { unit = 13500, quantity = 10 } } }, there = { lowest = 16000, usual = 15000, days = 7, at = ctx.now } })
	Check("pick: the units at its cheapest price only", steps.reason == "margin" and steps.pick.quantity == 6 and steps.pick.maxUnit == 13000
		and steps.pick.cost == 6 * 13000, steps.pick and steps.pick.quantity)
end

-- What was bought: merged per item and route, averaged, taken off by posts.
do
	local entries = {}
	AR.AddBought(entries, ITEM, 10, 10 * 10000, "R - Neutral", "R - Horde", 1)
	AR.AddBought(entries, ITEM, 10, 10 * 12000, "R - Neutral", "R - Horde", 2)
	AR.AddBought(entries, OTHER, 5, 5 * 500, "R - Neutral", "R - Horde", 3)
	Check("bought: merged per item", #entries == 2 and entries[1].q == 20 and entries[1].c == 11000 and entries[1].s == 220000, entries[1].c)
	Check("bought: taken off by a post there", AR.TakeBought(entries, ITEM, 15, "R - Horde") == 15 and entries[1].q == 5)
	Check("bought: a post elsewhere takes nothing", AR.TakeBought(entries, ITEM, 5, "R - Alliance") == 0)
	AR.TakeBought(entries, ITEM, 9, "R - Horde")
	Check("bought: an empty entry goes", #entries == 1 and entries[1].i == OTHER)
	local plan = AR.Planned({ q = 5, c = 500 }, { price = 1000, net = 950 })
	Check("bought: the plan's profit", plan.perUnit == 450 and plan.profit == 2250)
	-- A purchase that failed after all gives its own copper back: 10 at 1g
	-- and 10 at 5g, the 5g ones fail late: 10 at 1g stay (not "at 3g").
	entries = {}
	AR.AddBought(entries, ITEM, 10, 10 * GOLD, "R - Neutral", "R - Horde", 1)
	AR.AddBought(entries, ITEM, 10, 10 * 5 * GOLD, "R - Neutral", "R - Horde", 2)
	Check("bought: 20 at 3g on average", entries[1].c == 3 * GOLD)
	AR.TakeBought(entries, ITEM, 10, "R - Horde", "R - Neutral", 10 * 5 * GOLD)
	Check("bought: a late failure takes its own cost", entries[1].q == 10 and entries[1].c == GOLD and entries[1].s == 10 * GOLD, entries[1].c)
	-- A post takes units at the average.
	AR.TakeBought(entries, ITEM, 4, "R - Horde")
	Check("bought: a post at the average cost", entries[1].q == 6 and entries[1].c == GOLD and entries[1].s == 6 * GOLD, entries[1].s)
end

-- Already bought in this visit counts against the most units per item.
do
	local ctx = Ctx({ maxQty = 20 })
	local item = { key = ITEM, itemID = ITEM, name = "Ore", here = { checked = true, rows = { { unit = 10000, quantity = 30 } } },
		there = { lowest = 16000, usual = 15000, days = 7, at = ctx.now } }
	local list = AR.Rank(ctx, { item })
	local orders = AR.Orders(list, ctx.settings, nil, { [ITEM] = 12 })
	Check("already: 12 bought, 8 more", orders[1] and orders[1].quantity == 8, orders[1] and orders[1].quantity)
	orders = AR.Orders(list, ctx.settings, nil, { [ITEM] = 20 })
	Check("already: all 20 bought, none more", #orders == 0)
end

-- Candidates from saved prices: the most promising first, item IDs only.
do
	local ctx = Ctx({ candidates = 3 })
	local here = { [1] = { lowest = 10000, units = 5 }, [2] = { lowest = 10000, units = 50 }, [3] = { lowest = 20000 }, p77 = { lowest = 1, units = 50 } }
	local there = { [1] = { lowest = 16000, usual = 15000, at = ctx.now }, [2] = { lowest = 16000, usual = 15000, at = ctx.now },
		[3] = { lowest = 16000, usual = 15000, at = ctx.now }, p77 = { lowest = 16000, usual = 15000, at = ctx.now } }
	local list = AR.Candidates(ctx, { 1, 2, 3, "p77" }, function(k) return here[k] end, function(k) return there[k] end)
	Check("candidates: more units first, no loss, no pets", #list == 2 and list[1] == 2 and list[2] == 1, table.concat(list, ","))
	Check("candidates: no score at a loss", AR.Score(ctx, 3, here[3], there[3]) == nil)
	list = AR.Candidates(Ctx({ candidates = 1 }), { 1, 2, 3 }, function(k) return here[k] end, function(k) return there[k] end)
	Check("candidates: at most the setting's number", #list == 1 and list[1] == 2)
end

---------------------------------------------------------------------------
-- The page's core with a model of the auction house
---------------------------------------------------------------------------
local HERE, THERE = "Realm - Neutral", "Realm - Horde"
local ORE, BAR, HELM, PET = 2772, 3575, 7914, 8500

local function NewWorld()
	local w = {
		now = 100, timers = {}, protected = {}, searches = {}, ready = true, money = 1000 * GOLD, visit = 1, shown = true,
		commodity = { [ORE] = true, [BAR] = true, [HELM] = false, [PET] = false }, commodityRows = {}, itemRows = {},
		buyLists = {}, statuses = {}, spent = 0, sessionGold = 100, houses = { "Neutral", "Horde" }, house = "Neutral",
		class = { [HELM] = 4 }, packs = {}, bags = {},
	}
	w.store = { prices = { [HERE] = {}, [THERE] = {} }, fullScanInfo = {} }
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
	local M = { active = true, db = { compareMinMargin = 20, compareMinSilver = 20, compareMaxQty = 20, compareMaxGold = 100,
		compareMaxAge = 24, compareUnsure = false, compareCandidates = 40, compareInterval = 2, duration = 2 } }
	function M.SetStatus(_, text) w.status = text; w.statuses[#w.statuses + 1] = text end
	-- Without server prices the read-only view is the saved prices, and the
	-- keys are theirs (EldoUI/Modules/MarketData.lua adds the server's).
	M.Server = {
		View = function(market) w.store.prices[market] = w.store.prices[market] or {}; return w.store.prices[market] end,
		Keys = function(market)
			local keys = {}
			for key in pairs(w.store.prices[market] or {}) do keys[#keys + 1] = key end
			return keys
		end,
	}
	function M.Visit() return w.visit end
	function M.Houses() if w.houses then return w.houses[1], w.houses[2] end end
	function M.MarketOf(kind) return "Realm - " .. kind end
	function M.House() return w.house end
	function M.TabsUsable() return w.shown end
	function M.CanFullScan() return true end
	function M.FullScanWait() return w.scanWait or 0 end
	function M.InMail() return 0 end
	function M.SearchTargetFor(itemID)
		local target = { itemID = itemID, key = itemID, itemKey = { itemID = itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 } }
		target.commodity = w.commodity[itemID]
		return target
	end
	w.prints = {}
	function M.Print(_, text) w.prints[#w.prints + 1] = text end
	function M.SetBuyList(_, source, orders, scope)
		w.buyLists[#w.buyLists + 1] = { source = source, orders = orders, scope = scope }
		if not orders or #orders == 0 then w.list = nil return end
		w.list = {}
		for _, order in ipairs(orders) do
			w.list[#w.list + 1] = { source = source, itemID = order.itemID, quantity = order.quantity, maxUnit = order.maxUnit, bought = 0, spent = 0 }
		end
		return w.list
	end
	function M.GetBuyList(_, source) return source == "arbitrage" and w.list or nil end
	function M.SniperRoom() return { left = math.max(0, w.sessionGold * GOLD - w.spent), spent = w.spent, money = w.money } end
	function M.RaiseSniperLimit(_, gold)
		w.raised = gold
		if gold > w.sessionGold then w.sessionGold = gold end
		return w.sessionGold
	end
	function M.ShowPage(_, name) w.page = name; M.current = name end
	w.M = M
	local Compare = { refreshes = 0 }
	function Compare.Refresh(self) self.refreshes = self.refreshes + 1 end
	w.Compare = Compare
	local Crafting = { Refresh = function() end }
	w.Crafting = Crafting
	local sell = { order = {}, byKey = {} }
	local Selling = {}
	function Selling.RebuildGrid()
		sell.order, sell.byKey = {}, {}
		for itemID, count in pairs(w.bags) do
			local entry = { key = "i" .. itemID, itemID = itemID, count = count }
			sell.order[#sell.order + 1] = entry
			sell.byKey[entry.key] = entry
		end
	end
	function Selling.SelectEntry(_, entry) w.selected = entry end
	w.sell = sell
	local function Get(fn, ...)
		if type(fn) ~= "function" then return nil end
		local results = { pcall(fn, ...) }
		if results[1] then return unpack(results, 2) end
	end
	local E = {
		charKey = "Tester - Realm", CraftProfit = CP, Arbitrage = AR,
		Plain = function(value) return value end,
		PlainCall = function(fn, ...) if type(fn) == "function" then return (fn(...)) end end,
		PlainCallEach = function(fn, ...) if type(fn) == "function" then return fn(...) end end,
		Key = function(text) return text end,
		ProfessionPlanner = { Have = function(_, itemID) local n = w.bags[itemID] or 0; return n, n, {} end },
	}
	local C_Item = {
		GetItemInfo = function(itemID)
			return "Item " .. itemID, nil, nil, nil, nil, nil, nil, 20, nil, nil, 2000, nil, nil, 0
		end,
		GetItemInfoInstant = function(itemID) return itemID, nil, nil, nil, nil, w.class[itemID] or 7 end,
		GetItemNameByID = function(itemID) return "Item " .. itemID end,
		RequestLoadItemDataByID = function() end,
		GetItemCount = function(itemID) return w.bags[itemID] or 0 end,
	}
	local env = setmetatable({
		M = M, Compare = Compare, Crafting = Crafting, Selling = Selling, sell = sell, AH = AH, C_Timer = C_Timer, C_Item = C_Item, E = E,
		Deals = { Whole = Whole, ReadableTable = function(value) return type(value) == "table" end },
		L = setmetatable({}, { __index = function(_, key) return key end }),
		floor = math.floor, max = math.max, min = math.min,
		GetTime = function() return w.now end,
		time = function() return 1700000000 + math.floor(w.now) end,
		AuctionHouseFrame = { IsShown = function() return w.shown end },
		AHReady = function() return w.ready end,
		IsPrice = function(price) return type(price) == "number" and price > 0 and price < math.huge end,
		IsSecret = function() return false end,
		Money = function(copper) return ("%dc"):format(copper or 0) end,
		Get = Get,
		Call = function(fn, ...) if type(fn) ~= "function" then return false end return pcall(fn, ...) end,
		Store = function() return w.store end,
		PriceDB = function(market) w.store.prices[market] = w.store.prices[market] or {}; return w.store.prices[market] end,
		-- The saved record's usual price and days as the test sets them.
		PriceHistory = function(record) return { usual = record.u, count = record.days or 0 } end,
		RealmKey = function() return w.houses and ("Realm - " .. w.houses[1]) or nil end,
		ScheduleNeutralPack = function(key) w.packs[#w.packs + 1] = key end,
		SavePrice = function() end, SaveBatch = function() end,
		DBKey = function(itemID) return itemID end,
		DBKeyFromItemKey = function(itemKey) return itemKey.itemID end,
		PriceSorts = function() return {} end,
		Undercut = function(price) return price - 1 end,
		DURATION_HOURS = { 2, 8, 24 },
		MIN_USUAL_DAYS = 3,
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
	local chunk = assert(loadstring(SEARCH .. "\ndo\n" .. CRAFT_CORE .. "\nend\ndo\n" .. CORE .. "\nend\n" .. EXPORT,
		"@EldoUI/Modules/Auction.lua (comparison)"))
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
	-- Saved prices: here (the neutral house) and there (Horde).
	function w.Price(market, itemID, lowest, usual, days, age, units)
		w.store.prices[market][itemID] = { l = lowest, t = 1700000000 + math.floor(w.now) - (age or 0), u = usual, days = days or 7, n = units }
	end
	-- Counts the rankings (a frame a step) until they are done.
	function w.Evaluate()
		w.Compare:Evaluate()
		for _ = 1, 50 do
			if not w.Compare.evaluating then break end
			w.Advance(0.01)
		end
	end
	return w
end

local function Row(price, quantity, owned)
	return { unitPrice = price, quantity = quantity, numOwnerItems = owned or 0, containsOwnerItem = (owned or 0) > 0, auctionID = price * 100 + quantity }
end

local function ItemRow(buyout, quantity, auctionID, own)
	return { buyoutAmount = buyout, quantity = quantity, containsOwnerItem = own or false, auctionID = auctionID, itemKey = { itemID = HELM, itemLevel = 20 } }
end

local function Find(list, itemID)
	for _, result in ipairs(list or {}) do if result.item.itemID == itemID then return result end end
end

-- The market of the example: ore 1g here (neutral), 1.6g lowest and 1.5g
-- usual at the Horde house; bars at a loss; a helm (armor) that would pay.
local function Market(w)
	w.Price(HERE, ORE, GOLD, nil, 7, 0, 30)
	w.Price(THERE, ORE, 16000, 15000, 7, 2 * HOUR, 120)
	w.Price(HERE, BAR, 20000, nil, 7, 0, 10)
	w.Price(THERE, BAR, 21000, 21000, 7, 2 * HOUR)
	w.Price(HERE, HELM, 5 * GOLD, nil, 7, 0, 2)
	w.Price(THERE, HELM, 9 * GOLD, 9 * GOLD, 7, 2 * HOUR)
	w.commodityRows[ORE] = { Row(GOLD, 25), Row(GOLD, 10, 5), Row(GOLD + 5000, 50) }
	w.commodityRows[BAR] = { Row(20000, 10) }
	w.itemRows[HELM] = { ItemRow(5 * GOLD, 1, 1), ItemRow(4 * GOLD, 5, 2) }
	-- A caged pet (its own price key): never a candidate.
	w.store.prices[HERE]["p77"] = { l = 100, t = 1700000000, u = 100, days = 7, n = 5 }
	w.store.prices[THERE]["p77"] = { l = 90 * GOLD, t = 1700000000 - 10 * HOUR, u = 90 * GOLD, days = 7 }
end

do
	local w = NewWorld()
	Market(w)
	w.Evaluate()
	local C = w.Compare
	Check("saved: candidates from the saved prices", #C.candidates == 2 and C.candidates[1] == ORE and C.candidates[2] == HELM,
		table.concat(C.candidates, ","))
	Check("saved: a ranking at once", C.list and #C.list == 2)
	Check("saved: from saved prices, not checked", Find(C.list, ORE).reason == "unchecked")
	Check("saved: a ranking from saved prices may make a buy list of picks", C.list.source == nil and C:Usable())
	C:MakeBuyList()
	Check("saved: nothing picked, no buy list", #w.buyLists == 0 and w.status:find("No row is checked", 1, true) ~= nil, w.status)
	Check("overview: both houses counted", C.overview.here.items == 4 and C.overview.there.items == 4)
	Check("overview: the newest price there", C.overview.there.newest == 1700000000 + 100 - 2 * HOUR)
	Check("reverse: the other direction from saved prices", C.reverse and #C.reverse == 0, C.reverse and #C.reverse)

	-- Check now: each candidate once, 2 s apart.
	C:Check()
	Check("check: the first search at once", #w.searches == 1 and w.searches[1].itemID == ORE)
	-- While it runs: no buy list, also from a ranking counted meanwhile.
	C:MakeBuyList()
	Check("check: no buy list while it runs", #w.buyLists == 0)
	w.Run(20)
	Check("check: each candidate once", #w.searches == 2 and w.searches[2].itemID == HELM, #w.searches)
	Check("check: never two searches closer than 2 s", w.searches[2].at - w.searches[1].at >= 2, w.searches[2].at - w.searches[1].at)
	Check("check: done", not C.running and C.checked == true)
	w.Evaluate()
	local ore = Find(C.list, ORE)
	Check("check: the ore pays", ore.status == "good", ore.reason)
	Check("check: your own 5 units in the mixed row are taken out", ore.quantity == 20 and C.results[ORE].units == 80, C.results[ORE].units)
	Check("check: rows of the check", ore.item.here.checked == true and ore.cost == 20 * GOLD, ore.cost)
	local helm = Find(C.list, HELM)
	Check("check: the helm (armor) is not sure", helm.reason == "variants", helm.reason)
	Check("check: the helm stack of 5 is competition, not bought", helm.quantity == 1 and helm.offers == 2 and helm.units == 6, helm.offers)
	Check("check: a buy list now", C:Usable())
	-- Evaluating again: no buy list until it is done (1000 more saved
	-- prices: counted over several frames).
	for id = 100000, 100999 do w.Price(HERE, id, 50000, nil, 1, 0) end
	C:Evaluate()
	Check("check: no buy list while counted again", C.evaluating ~= nil and not C:Usable())
	C:MakeBuyList()
	Check("check: Make buy list does nothing while counted again", #w.buyLists == 0)
	for _ = 1, 10 do w.Advance(0.01) end
	C:MakeBuyList()
	local handed = w.buyLists[#w.buyLists]
	Check("buy list: handed to the Sniper as \"arbitrage\"", handed and handed.source == "arbitrage")
	Check("buy list: the ore, 20 at most 11875", handed and #handed.orders == 1 and handed.orders[1].itemID == ORE
		and handed.orders[1].quantity == 20 and handed.orders[1].maxUnit == 11875)
	Check("buy list: it fits the session", w.status:find("Buy list for the Sniper", 1, true) ~= nil, w.status)
	Check("buy list: planned for the Horde house", C.planned[ORE].from == HERE and C.planned[ORE].to == THERE)
	Check("buy list: nothing bought by the page", #w.protected == 0)
	-- The session limit: 20 x 11875 = 23.75g > 1g left.
	w.spent = 99 * GOLD
	C:MakeBuyList()
	Check("session: the hint names the gold short", w.status:find("session limit", 1, true) ~= nil, w.status)
	C:RaiseLimit()
	Check("session: raised to what the list needs", w.raised == 123, w.raised)

	-- A new check: no buy list while it runs, also from the last one.
	local made = #w.buyLists
	C:Check()
	Check("again: no buy list while a new check runs", C.running and not C:Usable())
	C:MakeBuyList()
	Check("again: Make buy list does nothing", #w.buyLists == made)
	w.Run(20)
	w.Evaluate()
	-- A ranking of another visit (a close the page missed): no buy list.
	w.visit = 7
	Check("visit: no buy list from another visit", not C:Usable())
	w.visit = 1
	Check("visit: the same visit again", C:Usable())
	-- The Sniper bought 12 at 1g: kept for the Horde house.
	w.M:OnBuyListBought(w.list[1], { quantity = 12, total = 12 * GOLD }, true)
	local bought = w.store.arbitrage.bought["Tester - Realm"]
	Check("bought: kept for the other house", #bought == 1 and bought[1].i == ORE and bought[1].q == 12 and bought[1].c == GOLD
		and bought[1].f == HERE and bought[1].to == THERE)
	w.M:OnBuyListBought({ source = "crafting", itemID = ORE }, { quantity = 3, total = 3 }, true)
	Check("bought: other buy lists are not kept", bought[1].q == 12)
	w.M:OnBuyListBought(w.list[1], { quantity = 2, total = 2 * GOLD }, false)
	Check("bought: a late failure takes it back", bought[1].q == 10)
	-- A post here (the neutral house) does not take it off.
	C:OnPosted(HERE, ORE, 4)
	Check("bought: a post in the house it came from takes nothing", bought[1].q == 10)

	-- The window closes: the ranking stays, not current, no buy list.
	w.shown = false
	C:OnClosed()
	Check("close: not current", C.list.stale == true and not C:Usable())
	w.visit, w.shown = 2, true
	w.Evaluate()
	Check("close: the next visit counts with the saved check", C:Usable() and Find(C.list, ORE).status == "good" and C:Source(HERE) == "check")
	local saved = w.store.arbitrage.checks[HERE].items[ORE]
	Check("close: the saved check keeps the rows and the competition", saved.units == 80 and #saved.rows == 3 and saved.rows[1].unit == GOLD)
	-- Saved small: the cheapest rows up to 1000 units, at most 200 rows.
	local many = { rows = {}, offers = 300, units = 1500, lowest = 1, at = 5 }
	for index = 1, 15 do many.rows[index] = { unit = index, quantity = 100, price = index } end
	local kept = C.Kept(many)
	Check("saved: up to 1000 units", #kept.rows == 10 and kept.units == 1500 and kept.offers == 300 and kept.rows[1].price == nil, #kept.rows)
	for index = 1, 1500 do many.rows[index] = { unit = index, quantity = 1, whole = true } end
	kept = C.Kept(many)
	Check("saved: item auctions up to 1000 units too", #kept.rows == 1000 and kept.rows[1].whole == true, #kept.rows)
	Check("close: no neutral house to pack here", #w.packs == 0)

	-- Open in Quick Sell only in the house the entry goes to.
	C:OpenSell(C:SellRows()[1])
	Check("sell: not in the house it came from", w.page == nil and w.selected == nil)
	-- At the Horde house: the list of what to sell here.
	w.houses, w.house, w.visit = { "Horde", "Neutral" }, "faction", 3
	w.bags[ORE] = 6
	local rows = C:SellRows()
	Check("sell: the ore for this house", #rows == 1 and rows[1].here and rows[1].plan.price == 15000 and rows[1].plan.net == 14250)
	Check("sell: its planned profit", rows[1].plan.perUnit == 4250 and rows[1].plan.profit == 42500)
	C:OpenSell(rows[1])
	Check("sell: Open in Quick Sell picks the item", w.page == "Selling" and w.selected and w.selected.itemID == ORE)
	Check("sell: and posts nothing", #w.protected == 0)
	C:OnPosted(THERE, ORE, 6)
	Check("sell: a post here takes it off", bought[1].q == 4)
	C:RemoveBought(bought[1])
	Check("sell: Remove takes the rest off", #bought == 0)
	-- At the faction house the other house is neutral: packed again on close.
	w.Evaluate()
	C:OnClosed()
	Check("close: the neutral house unpacked for the comparison is packed again", w.packs[1] == HERE, w.packs[1])
end

-- A failed search: that candidate is not bought, the rest are.
do
	local w = NewWorld()
	Market(w)
	w.Price(HERE, BAR, GOLD, nil, 7, 0, 10)
	w.Price(THERE, BAR, 16000, 15000, 7, HOUR)
	w.commodityRows[BAR] = { Row(GOLD, 10) }
	w.Evaluate()
	local C = w.Compare
	C:Check()
	for _ = 1, 80 do
		w.Advance(0.5)
		local last = w.searches[#w.searches]
		if last and last.itemID ~= BAR then w.api.Deliver(last.itemID) end
	end
	Check("failed: the check ends", not C.running)
	Check("failed: the bar was asked twice (once more at the end)", (function()
		local n = 0
		for _, search in ipairs(w.searches) do if search.itemID == BAR then n = n + 1 end end
		return n == 2
	end)())
	w.Evaluate()
	local bar = Find(C.list, BAR)
	Check("failed: the bar is not checked", bar and bar.reason == "unchecked", bar and bar.reason)
	C:MakeBuyList()
	local handed = w.buyLists[#w.buyLists]
	local ids = {}
	for _, order in ipairs(handed and handed.orders or {}) do ids[order.itemID] = true end
	Check("failed: the buy list has the ore, not the bar", ids[ORE] and not ids[BAR])
end

-- The check stops on Cancel and when the window closes; waits for the throttle and a search of the player's own.
do
	local w = NewWorld()
	Market(w)
	w.Evaluate()
	local C = w.Compare
	w.ready = false
	C:Check()
	Check("throttle: no search while the game is busy", #w.searches == 0)
	w.ready = true
	w.api.Hold()
	w.Advance(1)
	Check("throttle: a search of the player's own goes first", #w.searches == 0)
	w.api.Release()
	w.Advance(0.5)
	Check("throttle: then the check's", #w.searches == 1)
	C:Stop("canceled")
	w.Run(10)
	Check("cancel: no more searches", #w.searches == 1 and not C.running)
	C:Check()
	w.Answer()
	w.shown = false
	w.Run(10)
	Check("close: the check stops when the window closes", not C.running and #w.searches == 2, #w.searches)
	-- Not at the auction house: nothing starts.
	w.shown = false
	C:Check()
	Check("closed: no check without the window", not C.running and #w.searches == 2)
	w.shown = true
	w.houses = nil
	C:Check()
	Check("closed: no check when the house is unknown", not C.running)
	Check("throttle: nothing bought, posted or canceled", #w.protected == 0)
end

-- Old prices there: shown, never bought.
do
	local w = NewWorld()
	Market(w)
	w.Price(THERE, ORE, 16000, 15000, 7, 30 * HOUR)
	w.Evaluate()
	local C = w.Compare
	C:Check()
	w.Run(20)
	w.Evaluate()
	Check("old: the ore's price there is too old", Find(C.list, ORE).reason == "stale")
	C:MakeBuyList()
	Check("old: no buy list", #w.buyLists == 0 and w.status:find("No row pays", 1, true) ~= nil, w.status)
	-- No usual price there (2 days): not sure.
	w.Price(THERE, ORE, 16000, nil, 2, HOUR)
	w.Evaluate()
	Check("nobasis: no usual price there", Find(C.list, ORE).reason == "nobasis")
	w.M.db.compareUnsure = true
	w.Evaluate()
	Check("nobasis: allowed by the option", Find(C.list, ORE).status == "good")
end

-- A full scan of this visit as the source of the listings.
do
	local w = NewWorld()
	Market(w)
	w.Evaluate()
	local C = w.Compare
	local keys = C:DepthKeys(HERE)
	Check("scan: the keys of the other house", keys == w.store.prices[THERE])
	Check("scan: nothing for another market", C:DepthKeys(THERE) == nil)
	-- Ore: 30 at 1g from others; helm: one of 5g, a stack of 4.
	C:OnScanDepth(HERE, { [ORE] = { GOLD, 30, GOLD + 5000, 10 }, [HELM] = { 5 * GOLD, 1, 4 * GOLD, 4 } })
	w.Evaluate()
	Check("scan: the source", C:Source(HERE) == "scan")
	local ore = Find(C.list, ORE)
	Check("scan: the ore pays from the scan's listings", ore.status == "good" and ore.quantity == 20 and ore.item.here.checked)
	Check("scan: a buy list from it", C:Usable())
	local helm = Find(C.list, HELM)
	Check("scan: the helm stack is competition", helm.offers == 2 and helm.quantity == 1)
	-- A check after the scan wins: its failed searches are not bought.
	C:Check()
	Check("scan: a check after it is the source", C:Source(HERE) == "check")
	C:Stop("canceled")
	w.Evaluate()
	Check("scan: an item the check did not search keeps the scan's listings", Find(C.list, ORE).status == "good"
		and Find(C.list, ORE).quantity == 20, Find(C.list, ORE).reason)
	-- An item the check did search takes the newer listings: 3 ore at 1g.
	w.commodityRows[ORE] = { Row(GOLD, 3) }
	w.now = w.now + 5
	C:Check()
	w.Answer()
	C:Stop("canceled")
	w.Evaluate()
	Check("scan: the newer search of an item wins", Find(C.list, ORE).quantity == 3, Find(C.list, ORE).quantity)
	-- Closing while the ranking is counted: no error, the count ends.
	for id = 100000, 100999 do w.Price(HERE, id, 50000, nil, 1, 0) end
	C:Evaluate()
	Check("close: a count is under way", C.evaluating ~= nil)
	C:OnClosed()
	local ok, err = pcall(w.Advance, 1)
	Check("close: the count ends without an error", ok and C.evaluating == nil, err)
	Check("close: the count made no new ranking (the old one stays, not current)", C.list.stale == true)
	-- Another visit: the scan still counts while it is current (its
	-- listings stay in memory), not after the check age (60 min).
	w.visit = 5
	Check("scan: kept after the window closed", C:ScanHere(HERE) ~= nil)
	w.now = w.now + 61 * 60
	Check("scan: not after the check age", C:ScanHere(HERE) == nil and C:Source(HERE) == nil)
	Check("scan: nothing bought by the page", #w.protected == 0)
end

-- Picked rows.
do
	local w = NewWorld()
	Market(w)
	w.Price(HERE, BAR, GOLD, nil, 7, 0, 10)
	w.Price(THERE, BAR, 16000, 15000, 7, HOUR)
	w.commodityRows[BAR] = { Row(GOLD, 10) }
	w.Evaluate()
	local C = w.Compare
	C:Check()
	w.Run(20)
	w.Evaluate()
	C:TogglePick(Find(C.list, BAR))
	C:TogglePick(Find(C.list, HELM))
	Check("pick: a good row and a row not sure (armor) can be picked", C.picked[BAR] and C.picked[HELM])
	Check("pick: the unsure pick says what the buy list takes", w.status:find("picked", 1, true) ~= nil, w.status)
	C:MakeBuyList()
	local handed = w.buyLists[#w.buyLists]
	Check("pick: the buy list of the picked rows", #handed.orders == 2 and handed.orders[1].itemID == BAR and handed.orders[2].itemID == HELM,
		#handed.orders)
	C:TogglePick(Find(C.list, HELM))
	Check("pick: a second click takes it back", not C.picked[HELM])
	-- Most gold per list: 1g at 11875 a unit leaves 8 of the ore.
	C:TogglePick(Find(C.list, BAR))
	w.M.db.compareMaxGold = 1
	w.Evaluate()
	C:MakeBuyList()
	Check("most gold: no order fits 1g, the status says so", #w.buyLists == 1 and w.status:find("most gold per buy list", 1, true) ~= nil, w.status)
	w.M.db.compareMaxGold = 3
	w.Evaluate()
	C:MakeBuyList()
	handed = w.buyLists[#w.buyLists]
	Check("most gold: fewer units", #handed.orders == 1 and handed.orders[1].quantity == 2, handed.orders[1] and handed.orders[1].quantity)
	Check("most gold: the status says what did not fit", w.status:find("did not fit", 1, true) ~= nil, w.status)
end

-- The ranking shows every item with a profit at the saved prices; Check
-- now searches only the most promising `candidates` of them.
do
	local w = NewWorld()
	Market(w)
	w.M.db.compareCandidates = 1
	for id = 20001, 20500 do
		w.Price(HERE, id, 1000, nil, 7, 0, 1)
		w.Price(THERE, id, 1600 + id - 20001, 1600 + id - 20001, 7, HOUR)
	end
	w.Evaluate()
	local C = w.Compare
	Check("all rows: every item with a profit is ranked", #C.list == 502, #C.list)
	Check("all rows: the check searches only the best one", #C.candidates == 1 and C.candidates[1] == ORE, C.candidates[1])
	Check("all rows: counted over several frames", C.list.market == HERE and not C.evaluating)
	C:Check()
	w.Run(20)
	Check("all rows: one search", #w.searches == 1 and w.searches[1].itemID == ORE, #w.searches)
end

-- Saved prices only: a picked row goes on the buy list without a check, up
-- to the most units; the Sniper's own search decides what it buys.
do
	local w = NewWorld()
	Market(w)
	local MARGIN = 9998
	w.commodity[MARGIN] = true
	-- 1.3g here against 1.6g there: a profit, under the 20 % margin.
	w.Price(HERE, MARGIN, 13000, nil, 7, 0, 3)
	w.Price(THERE, MARGIN, 16000, 15000, 7, HOUR)
	w.Evaluate()
	local C = w.Compare
	local maxQty = C.Settings().maxQty
	local ore, margin = Find(C.list, ORE), Find(C.list, MARGIN)
	Check("saved pick: from saved prices only", C.list.source == nil and ore.reason == "unchecked" and margin.reason == "margin")
	C:TogglePick(ore)
	Check("saved pick: the ore picked", C.picked[ORE] == true and w.status:find("picked", 1, true) ~= nil, w.status)
	Check("saved pick: the units last seen (30), at most the most units", ore.pick.quantity == maxQty and ore.pick.maxUnit == 11875,
		ore.pick.quantity)
	C:TogglePick(margin)
	Check("saved pick: under the margin at most its saved price, the 3 units last seen", C.picked[MARGIN] == true
		and margin.pick.maxUnit == 13000 and margin.pick.quantity == 3, margin.pick.quantity)
	w.Evaluate()
	Check("saved pick: the picks stay when counted again", C.picked[ORE] == true and C.picked[MARGIN] == true and C:Usable())
	C:MakeBuyList()
	local handed = w.buyLists[#w.buyLists]
	local orders = {}
	for _, order in ipairs(handed and handed.orders or {}) do orders[order.itemID] = order end
	Check("saved pick: a buy list of both", handed and #handed.orders == 2 and orders[ORE].maxUnit == 11875 and orders[MARGIN].maxUnit == 13000,
		handed and #handed.orders)
	Check("saved pick: the units fit the most gold per list", orders[ORE].quantity >= 1 and orders[ORE].quantity <= maxQty)
	Check("saved pick: nothing bought by the page", #w.protected == 0)
	-- Close and come back: the picks stay at this house.
	C:OnClosed()
	w.visit = w.visit + 1
	w.Evaluate()
	Check("saved pick: kept for the next visit here", C.picked[ORE] == true and C:Usable())
end

-- From the review: what was bought counts only for a while; the selling
-- side's doubts show before "not checked"; an unknown unit count takes
-- the most units.
do
	local w = NewWorld()
	Market(w)
	w.Evaluate()
	local C = w.Compare
	local helm = Find(C.list, HELM)
	Check("doubts: the helm (armor) from saved prices says variants", helm.reason == "variants" and not helm.item.here.checked, helm.reason)
	-- 20 ore bought from a buy list of saved prices.
	C:TogglePick(Find(C.list, ORE))
	C:MakeBuyList()
	w.M:OnBuyListBought(w.list[1], { quantity = 20, total = 20 * GOLD }, true)
	w.Evaluate()
	local made = #w.buyLists
	C:MakeBuyList()
	Check("bought: the most units are reached for now", #w.buyLists == made and w.status:find("most units per item already", 1, true) ~= nil, w.status)
	-- An hour later the purchase no longer blocks a new pick.
	w.now = w.now + 61 * 60
	w.Evaluate()
	C:MakeBuyList()
	Check("bought: a new buy list after the check age", #w.buyLists == made + 1, #w.buyLists)
	Check("bought: the old count is dropped", next(C:Already(HERE)) == nil and next(C.Arb().already[HERE] or {}) == nil)
	-- A saved price without a unit count: the most units.
	local NOUNITS = 9997
	w.commodity[NOUNITS] = true
	w.Price(HERE, NOUNITS, GOLD, nil, 7, 0)
	w.Price(THERE, NOUNITS, 16000, 15000, 7, HOUR)
	w.Evaluate()
	local row = Find(C.list, NOUNITS)
	Check("units unknown: the most units", row and row.pick and row.pick.quantity == C.Settings().maxQty, row and row.pick and row.pick.quantity)
end

-- Rows under the thresholds and at a loss after a check.
do
	local w = NewWorld()
	local MARGIN, LOSS = 9998, 9999
	w.commodity[MARGIN], w.commodity[LOSS] = true, true
	-- Both look good at the saved prices; the check finds 1.3g (9.6 %) and 3g.
	w.Price(HERE, MARGIN, GOLD, nil, 7, 0, 10)
	w.Price(THERE, MARGIN, 16000, 15000, 7, HOUR)
	w.Price(HERE, LOSS, GOLD, nil, 7, 0, 10)
	w.Price(THERE, LOSS, 16000, 15000, 7, HOUR)
	w.commodityRows[MARGIN] = { Row(13000, 4), Row(14000, 10) }
	w.commodityRows[LOSS] = { Row(3 * GOLD, 5) }
	w.Evaluate()
	local C = w.Compare
	C:Check()
	w.Run(20)
	w.Evaluate()
	local margin, loss = Find(C.list, MARGIN), Find(C.list, LOSS)
	Check("margin: the row misses the margin", margin.reason == "margin" and margin.unit == 13000, margin.reason)
	C:TogglePick(loss)
	Check("loss: a row at a loss is not picked", not C.picked[LOSS])
	Check("loss: the status says why", w.status:find("can't go on a buy list", 1, true) ~= nil, w.status)
	C:TogglePick(margin)
	Check("margin: picked anyway", C.picked[MARGIN] == true)
	Check("margin: the status names its price", w.status:find("13000c", 1, true) ~= nil, w.status)
	Check("margin: a buy list from the pick", C:Usable())
	C:MakeBuyList()
	local handed = w.buyLists[#w.buyLists]
	Check("margin: 4 at most 1.3g, never the 1.4g ones", handed and #handed.orders == 1 and handed.orders[1].itemID == MARGIN
		and handed.orders[1].quantity == 4 and handed.orders[1].maxUnit == 13000, handed and handed.orders[1] and handed.orders[1].quantity)
	-- Counted again: the pick stays while the row can be bought.
	w.Evaluate()
	Check("margin: the pick stays when counted again", C.picked[MARGIN] == true)
	Check("margin: nothing bought by the page", #w.protected == 0)
end

-- The check is kept: after the window closed, after a reload, until it is too old.
do
	local w = NewWorld()
	Market(w)
	w.Evaluate()
	local C = w.Compare
	C:Check()
	w.Run(20)
	w.Evaluate()
	Check("kept: the check is saved for this house", w.store.arbitrage.checks[HERE] and w.store.arbitrage.checks[HERE].complete == true)
	C:MakeBuyList()
	w.M:OnBuyListBought(w.list[1], { quantity = 12, total = 12 * GOLD }, true)
	-- The window closes and opens again 10 minutes later.
	w.shown = false
	C:OnClosed()
	w.now = w.now + 600
	w.visit, w.shown = 3, true
	w.Evaluate()
	Check("kept: the next visit's ranking pays from the check", C:Usable() and Find(C.list, ORE).status == "good")
	C:MakeBuyList()
	local handed = w.buyLists[#w.buyLists]
	Check("kept: what was bought from it still counts (8 more)", handed.orders and handed.orders[1].quantity == 8,
		handed.orders and handed.orders[1] and handed.orders[1].quantity)
	-- A reload: a new page with the same saved data.
	local again = NewWorld()
	Market(again)
	again.store = w.store
	again.now, again.visit = w.now, 1
	again.Evaluate()
	local R = again.Compare
	Check("reload: the saved check counts", R:Source(HERE) == "check" and R:Usable() and Find(R.list, ORE).status == "good")
	R:MakeBuyList()
	handed = again.buyLists[#again.buyLists]
	Check("reload: and what was bought from it (8 more)", handed and handed.orders and handed.orders[1].quantity == 8)
	-- 61 minutes after the check started: too old.
	again.now = again.now + 61 * 60
	Check("old check: no buy list from it", not R:Usable() and R:Source(HERE) == nil)
	again.Evaluate()
	Check("old check: the rows are on saved prices again", Find(R.list, ORE).reason == "unchecked" and R:CheckOf(HERE, true) ~= nil)
	-- Raised to two hours: it counts again.
	again.M.db.compareCheckAge = 120
	again.Evaluate()
	Check("check age: the option decides", R:Usable() and Find(R.list, ORE).status == "good")
	-- A new check: the units bought before count no more once its search
	-- of the item answered (until then its rows are the older listings').
	R:Check()
	Check("new check: what was bought counts until the item is searched", R:Already(HERE)[ORE] == 12)
	again.Run(20)
	Check("new check: after its search it counts no more", R:Already(HERE)[ORE] == nil)
	again.Evaluate()
	R:MakeBuyList()
	handed = again.buyLists[#again.buyLists]
	Check("new check: 20 again", handed and handed.orders and handed.orders[1].quantity == 20)
	Check("kept: nothing bought by the page", #w.protected == 0 and #again.protected == 0)
end

-- Most units per item is never bought twice: a check started over the
-- listings the purchases came from, or canceled before its first search.
do
	local w = NewWorld()
	Market(w)
	w.Evaluate()
	local C = w.Compare
	-- From a full scan: 20 ore bought, the most.
	C:OnScanDepth(HERE, { [ORE] = { GOLD, 30 }, [HELM] = { 5 * GOLD, 1 } })
	w.Evaluate()
	C:MakeBuyList()
	w.M:OnBuyListBought(w.list[1], { quantity = 20, total = 20 * GOLD }, true)
	local made = #w.buyLists
	C:MakeBuyList()
	Check("twice: the scan's ore is bought out", #w.buyLists == made, #w.buyLists)
	-- A check that is canceled before the ore's answer: the ore stays on
	-- the scan's listings, and what was bought from them still counts.
	C:Check()
	Check("twice: the check asks for the ore", #w.searches == 1 and w.searches[1].itemID == ORE)
	C:Stop("canceled")
	w.Evaluate()
	Check("twice: the ore is still from the scan", Find(C.list, ORE).status == "good" and C:Usable())
	C:MakeBuyList()
	Check("twice: no second 20 from the same listings", #w.buyLists == made and w.status:find("No row pays", 1, true) ~= nil, w.status)
	-- Canceled before anything was searched: the ranking is counted again.
	w.ready = false
	local before = C.list
	C:Check()
	C:Stop("canceled")
	Check("twice: a check without a search counts the ranking again", C.list ~= before and #w.searches == 1)
	w.ready = true
	w.Evaluate()
	C:MakeBuyList()
	Check("twice: still no second 20", #w.buyLists == made, #w.buyLists)
end

-- A ranking is current only while every listing it took is: a full scan
-- behind a newer, partial check grows too old.
do
	local w = NewWorld()
	Market(w)
	w.Evaluate()
	local C = w.Compare
	C:OnScanDepth(HERE, { [ORE] = { GOLD, 30 }, [HELM] = { 5 * GOLD, 1 } })
	w.now = w.now + 50 * 60
	C:Check()
	C:Stop("canceled")
	w.Evaluate()
	Check("age: the ore from the scan, the check is newer", Find(C.list, ORE).status == "good" and C:Source(HERE) == "check" and C:Usable())
	w.now = w.now + 15 * 60
	Check("age: the scan is 65 min old: no buy list", C:Source(HERE) == "check" and not C:Usable())
	w.Evaluate()
	Check("age: counted again, the ore is on saved prices", Find(C.list, ORE).reason == "unchecked")
end

-- Picks belong to the house and its current listings.
do
	local w = NewWorld()
	Market(w)
	w.Evaluate()
	local C = w.Compare
	C:Check()
	w.Run(20)
	w.Evaluate()
	C:TogglePick(Find(C.list, HELM))
	Check("picks: the helm picked", C.picked[HELM] == true)
	w.Evaluate()
	Check("picks: kept while the listings are current", C.picked[HELM] == true)
	-- At the other house the ranking starts without picks.
	w.houses, w.house, w.visit = { "Horde", "Neutral" }, "faction", 4
	w.Price(THERE, HELM, 5 * GOLD, nil, 7, 0, 1)
	w.Price(HERE, HELM, 9 * GOLD, 9 * GOLD, 7, 0)
	w.Evaluate()
	Check("picks: none at the other house", next(C.picked) == nil)
	-- Back here two hours later: the check is too old, no picks.
	w.houses, w.house, w.visit = { "Neutral", "Horde" }, "Neutral", 6
	C.picked[HELM] = true
	w.now = w.now + 2 * 3600
	w.Evaluate()
	Check("picks: none without current listings", next(C.picked) == nil)
end

-- The review's cases: the buy list ends with the visit, options changed
-- after the count, what was bought counts, packing again, per character.
do
	local w = NewWorld()
	Market(w)
	w.Evaluate()
	local C = w.Compare
	C:Check()
	w.Run(20)
	w.Evaluate()
	C:MakeBuyList()
	local handed = w.buyLists[#w.buyLists]
	Check("scope: the buy list holds at this house in this visit", handed.scope and handed.scope.market == HERE and handed.scope.visit == 1)
	-- 12 bought; a new buy list in the same visit asks for the other 8.
	w.M:OnBuyListBought(w.list[1], { quantity = 12, total = 12 * GOLD }, true)
	C:MakeBuyList()
	handed = w.buyLists[#w.buyLists]
	Check("already: the second buy list asks for 8", handed.orders and handed.orders[1].quantity == 8, handed.orders and handed.orders[1].quantity)
	-- A late failure gives the units back to the most.
	w.M:OnBuyListBought(w.list[1], { quantity = 2, total = 2 * GOLD }, false)
	C:MakeBuyList()
	handed = w.buyLists[#w.buyLists]
	Check("already: after a late failure 10", handed.orders[1].quantity == 10, handed.orders[1].quantity)
	-- Options changed after the count: no buy list until counted again.
	w.M.db.compareMaxQty = 5
	Check("options: a changed most units stops the buy list", not C:Usable())
	local made = #w.buyLists
	C:MakeBuyList()
	Check("options: Make buy list does nothing", #w.buyLists == made)
	w.Evaluate()
	C:MakeBuyList()
	handed = w.buyLists[#w.buyLists]
	Check("options: counted again, the new most (5, of which 10 bought: none)", #w.buyLists == made and w.status:find("No row pays", 1, true) ~= nil,
		handed.orders and handed.orders[1] and handed.orders[1].quantity)
	w.M.db.compareMaxQty = 20
	w.M.db.compareUnsure = true
	Check("options: allowing unsure rows stops the buy list too", not C:Usable())
	w.Evaluate()
	C:MakeBuyList()
	handed = w.buyLists[#w.buyLists]
	local ids = {}
	for _, order in ipairs(handed.orders or {}) do ids[order.itemID] = true end
	Check("options: counted again, the helm may go now", ids[HELM] == true)
	w.M.db.compareUnsure = false
	Check("options: and back", not C:Usable())
	w.Evaluate()
	-- The window closes: the buy list ends, with a line in chat.
	C:MakeBuyList()
	w.shown = false
	C:OnClosed()
	Check("close: the buy list ends", w.list == nil and w.buyLists[#w.buyLists].orders == nil)
	Check("close: a line says how much was bought", w.prints[#w.prints] and w.prints[#w.prints]:find("ended", 1, true) ~= nil, w.prints[#w.prints])
	-- Per character: another character sees none of it.
	local mine = C.Bought()
	Check("char: this character's purchases", #mine == 1 and mine[1].q == 10)
	w.env.E.charKey = "Twink - Realm"
	Check("char: another character has none", #C.Bought() == 0)
	C:OnPosted(THERE, ORE, 5)
	w.env.E.charKey = "Tester - Realm"
	Check("char: its posts take nothing of this character's", C.Bought()[1].q == 10)
end

-- The first version's list for the whole account goes to the character on hand.
do
	local w = NewWorld()
	w.store.arbitrage = { bought = { { i = ORE, q = 4, c = GOLD, f = HERE, to = THERE, t = 1 } } }
	local mine = w.Compare.Bought()
	Check("char: the old list moves to this character", #mine == 1 and mine[1].q == 4 and mine[1].s == 4 * GOLD
		and w.store.arbitrage.bought[1] == nil)
end

-- At the faction house a full scan unpacks the neutral house: packed again on close.
do
	local w = NewWorld()
	w.houses, w.house = { "Horde", "Neutral" }, "faction"
	local C = w.Compare
	Check("pack: the scan's keys of the neutral house", C:DepthKeys(THERE) == w.store.prices[HERE])
	C:OnClosed()
	Check("pack: packed again on close", w.packs[1] == HERE, w.packs[1])
	-- The Sell here list reads the neutral house too.
	w.store.arbitrage = { bought = { ["Tester - Realm"] = { { i = ORE, q = 1, s = GOLD, c = GOLD, f = THERE, to = HERE, t = 1 } } } }
	C.unpackedNeutral = nil
	C:SellRows()
	Check("pack: the Sell here list marks it as well", C.unpackedNeutral == HERE)
end

print(("AH comparison: %d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
