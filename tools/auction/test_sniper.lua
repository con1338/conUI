-- Offline test for the Auction House Sniper (EldoUI/Modules/Auction.lua).
-- Run from the repository root:
--   lua5.1 tools/auction/test_sniper.lua
-- The real code is cut out of Auction.lua between fixed markers (a renamed
-- part makes the test fail instead of testing a stale copy): the throttle
-- and the item price search ("local waiter, poll" up to the panel), and the
-- Sniper's core ("-- Sniper core: begin" / "-- Sniper core: end"). The
-- auction house is a model of C_AuctionHouse written after Forever's API
-- documentation (Blizzard_APIDocumentationGenerated, build 1.60.1.71309):
-- searches answer when the test says so, purchases only record their call.
-- Checked:
--   * the price limit, fixed and as a percentage of the usual price, and
--     the watch list's saved forms (a plain number stays a number)
--   * the throttle: no search faster than the interval (at least 2 s), none
--     while the game's throttle isn't ready or the player's own search waits
--   * the Sniper stops when the auction window closes (and cancels an open
--     price quote), and when another visit begins
--   * no purchase or post without a press: timers and events never call
--     PlaceBid, StartCommoditiesPurchase, ConfirmCommoditiesPurchase,
--     PostCommodity or PostItem, and in the code only a click handler or the
--     key binding reaches Step and Post
--   * a commodity's price that rose between the search and the quote is
--     canceled, never confirmed; an expired quote too
--   * the item's units and gold, the session's gold and the gold you carry
--     limit every purchase, also at the confirming press
--   * posting again: the price after the purchase, the profit after the
--     house's cut and the deposit, unprofitable offers dropped, one post per
--     click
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
local BINDINGS = ReadFile("EldoUI/Core/Bindings.lua")
local SEARCH = Between(AUCTION, "local waiter, poll", "-- Panel on top of Blizzard's auction window", "Auction.lua search")
local CORE = Between(AUCTION, "-- Sniper core: begin", "-- Sniper core: end", "Auction.lua sniper core")
assert(SEARCH:find("local function SearchBusy", 1, true), "Auction.lua: SearchBusy is gone")

local passed, failed = 0, 0
local function Check(name, ok, detail)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL " .. name .. (detail ~= nil and (": " .. tostring(detail)) or ""))
	end
end

---------------------------------------------------------------------------
-- Static checks: who may reach a purchase or a post
---------------------------------------------------------------------------
local PROTECTED = { "PlaceBid", "StartCommoditiesPurchase", "ConfirmCommoditiesPurchase", "PostCommodity", "PostItem" }

-- The Sniper function each line of the core belongs to.
local function Functions(text)
	local owner, list = nil, {}
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local name = line:match("^%s*function Sniper[:.]([%w_]+)%(") or line:match("^%s*function Deals[:.]([%w_]+)%(")
		if name then owner = name end
		list[#list + 1] = { line = line, owner = owner }
	end
	return list
end

do
	local allowed = { PlaceBid = "Buy", StartCommoditiesPurchase = "Buy", ConfirmCommoditiesPurchase = "Confirm",
		PostCommodity = "Post", PostItem = "Post" }
	for _, entry in ipairs(Functions(CORE)) do
		for _, api in ipairs(PROTECTED) do
			if entry.line:find("AH." .. api .. ",", 1, true) or entry.line:find("AH." .. api .. "(", 1, true) then
				Check("static: " .. api .. " only in Sniper:" .. allowed[api], entry.owner == allowed[api], entry.owner)
			end
		end
		if entry.line:find("self:Buy(", 1, true) then Check("static: Buy only from Step", entry.owner == "Step", entry.owner) end
		if entry.line:find("self:Confirm(", 1, true) then Check("static: Confirm only from Step", entry.owner == "Step", entry.owner) end
		local definition = entry.line:match("^%s*function ") ~= nil
		if not definition and (entry.line:find("Sniper:Step(", 1, true) or entry.line:find("self:Step(", 1, true)) then
			Check("static: the core never calls Step", false, entry.line)
		end
		if not definition and (entry.line:find("Sniper:Post(", 1, true) or entry.line:find("self:Post(", 1, true)) then
			Check("static: the core never calls Post", false, entry.line)
		end
	end
	-- Outside the core: Step and Post only from a click (OnClick) or the binding.
	local outside = AUCTION:gsub(CORE:gsub("%p", "%%%0"), "", 1)
	local current, steps = nil, 0
	for line in (outside .. "\n"):gmatch("([^\n]*)\n") do
		current = line:match("^%s*function ([%w_.:]+)%(") or current
		if line:find("Sniper:Step(", 1, true) or line:find("Sniper:Post(", 1, true) then
			steps = steps + 1
			Check("static: Step/Post only from OnClick or the key", line:find('"OnClick"', 1, true) ~= nil or current == "M:SnipeBinding", line)
		end
	end
	Check("static: the Buy, row Buy, Post buttons and the key reach Step/Post", steps == 4, steps)
	local binding = 0
	for _ in AUCTION:gmatch(":SnipeBinding%(") do binding = binding + 1 end
	Check("static: SnipeBinding is not called inside Auction.lua", binding == 1, binding)
	Check("static: the key binding runs SnipeBinding", BINDINGS:find("AUCTION_SNIPE = function()", 1, true) ~= nil
		and BINDINGS:find("auction:SnipeBinding()", 1, true) ~= nil)
	Check("static: Bindings.xml names the key", ReadFile("EldoUI/Bindings.xml"):find('EldoUI:RunBinding("AUCTION_SNIPE")', 1, true) ~= nil)
	Check("static: closing the window stops the Sniper",
		Between(AUCTION, "function M:OnAuctionHouseClosed()", "local AH_EVENTS", "close"):find("Sniper:OnClosed()", 1, true) ~= nil)
	Check("static: the module going off stops the Sniper",
		Between(AUCTION, "function M:OnDisable()", "function M:OnProfileChanged()", "disable"):find("Sniper:Stop()", 1, true) ~= nil)
	for _, event in ipairs({ "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_FAILED",
		"COMMODITY_PURCHASE_SUCCEEDED", "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_SHOW_ERROR" }) do
		Check("static: " .. event .. " reaches the Sniper", AUCTION:find("\t" .. event .. " = function", 1, true) ~= nil)
	end
end

---------------------------------------------------------------------------
-- The model of the game
---------------------------------------------------------------------------
local MAGEWEAVE, SWORD = 4338, 2000
local GOLD = 10000

local function NewWorld()
	local w = {
		now = 100, timers = {}, protected = {}, cancels = 0, searches = {}, ready = true, money = 1000 * GOLD,
		visit = 1, shown = true, status = nil, prints = {}, alerts = {}, sounds = 0, flashes = 0,
		usual = { [MAGEWEAVE] = 1000, [SWORD] = 50000 }, commodityRows = {}, itemRows = {},
		commodity = { [MAGEWEAVE] = true, [SWORD] = false }, quoteLeft = 30, postCount = 0, deposit = 30,
		cut = 0.05, bags = {}, posted = {},
	}
	local function Protected(name)
		return function(...) w.protected[#w.protected + 1] = { name = name, args = { ... } }; return false end
	end
	local AH = {
		IsThrottledMessageSystemReady = function() return w.ready end,
		SendSearchQuery = function(itemKey) w.searches[#w.searches + 1] = { at = w.now, itemID = itemKey.itemID, itemKey = itemKey } end,
		SendSellSearchQuery = function(itemKey) w.searches[#w.searches + 1] = { at = w.now, itemID = itemKey.itemID, itemKey = itemKey } end,
		GetItemKeyInfo = function(itemKey) return { isCommodity = w.commodity[itemKey.itemID] } end,
		GetNumCommoditySearchResults = function(itemID) return #(w.commodityRows[itemID] or {}) end,
		GetCommoditySearchResultInfo = function(itemID, index) return w.commodityRows[itemID][index] end,
		GetNumItemSearchResults = function(itemKey) return #(w.itemRows[itemKey.itemID] or {}) end,
		GetItemSearchResultInfo = function(itemKey, index) return w.itemRows[itemKey.itemID][index] end,
		PlaceBid = Protected("PlaceBid"),
		StartCommoditiesPurchase = Protected("StartCommoditiesPurchase"),
		ConfirmCommoditiesPurchase = Protected("ConfirmCommoditiesPurchase"),
		PostCommodity = function(...) Protected("PostCommodity")(...); return false end,
		PostItem = function(...) Protected("PostItem")(...); return false end,
		CancelCommoditiesPurchase = function() w.cancels = w.cancels + 1 end,
		GetQuoteDurationRemaining = function() return w.quoteLeft end,
		GetAvailablePostCount = function() return w.postCount end,
		CalculateCommodityDeposit = function() return w.deposit end,
		CalculateItemDeposit = function() return w.deposit end,
	}
	w.AH = AH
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
	local frame = { IsShown = function() return w.shown end }
	w.frame = frame
	local function Whole(value, lowest)
		return type(value) == "number" and value >= lowest and value < math.huge and math.floor(value) == value
	end
	w.store = { watch = {} }
	local Deals = {
		Whole = Whole,
		ReadableTable = function(value) return type(value) == "table" end,
	}
	function Deals:WatchTargets() return w.store.watch end
	function Deals:Usual(key) return w.usual[key] end
	function Deals:Describe(row) row.name = row.name or ("Item " .. tostring(row.itemID)) end
	function Deals:Name(row) return row.name or ("Item " .. tostring(row.itemID)) end
	w.Deals = Deals
	local M = { active = true, db = {
		snipeInterval = 5, snipePercent = 80, snipeSessionGold = 100, snipeSound = true, snipeFlash = true,
		snipeRelist = "lowest", watchAlert = "chat", duration = 2,
	} }
	function M.SetStatus(_, text) w.status = text end
	function M.Print(_, text) w.prints[#w.prints + 1] = text end
	function M.PushAlert(_, data) w.alerts[#w.alerts + 1] = data end
	function M.Visit() return w.visit end
	function M.HouseCut() return w.cut end
	w.M = M
	local Sniper = {}
	function Sniper.Refresh() end
	function Sniper.Flash() w.flashes = w.flashes + 1 end
	w.Sniper = Sniper
	local function Get(fn, ...)
		if type(fn) ~= "function" then return nil end
		local results = { pcall(fn, ...) }
		if results[1] then return unpack(results, 2) end
	end
	local env = setmetatable({
		M = M, Deals = Deals, Sniper = Sniper, AH = AH, C_Timer = C_Timer,
		L = setmetatable({}, { __index = function(_, key) return key end }),
		E = {
			Plain = function(value) return value end,
			PlainCall = function(fn, ...) if type(fn) == "function" then return (fn(...)) end end,
			PlainCallEach = function(fn, ...) if type(fn) == "function" then return fn(...) end end,
			StandsBack = function() return false end,
			Debug = function() end,
		},
		floor = math.floor, max = math.max, min = math.min,
		GetTime = function() return w.now end,
		GetMoney = function() return w.money end,
		AuctionHouseFrame = frame,
		AHReady = function() return w.ready end,
		Allowed = function() return true end,
		Additions = function() return true end,
		IsPrice = function(price) return type(price) == "number" and price > 0 and price < math.huge end,
		IsSecret = function() return false end,
		Money = function(copper) return ("%dc"):format(copper or 0) end,
		Get = Get,
		Call = function(fn, ...) if type(fn) ~= "function" then return false end return pcall(fn, ...) end,
		RealmKey = function() return "Realm - Horde" end,
		SavePrice = function() end, SaveBatch = function() end,
		DBKey = function(itemID) return itemID end,
		DBKeyFromItemKey = function(itemKey) return itemKey.itemID end,
		PriceSorts = function() return {} end,
		Undercut = function(price) return price - 1 end,
		ItemLocationFor = function(bag, slot) return { bag = bag, slot = slot } end,
		RememberPost = function(_, key, price, quantity) w.posted[#w.posted + 1] = { key = key, price = price, quantity = quantity } end,
		PlaySound = function() w.sounds = w.sounds + 1 end,
		SOUNDKIT = { RAID_WARNING = 8959 },
		FlashClientIcon = function() end,
		NUM_BAG_SLOTS = 0,
		C_Container = {
			GetContainerNumSlots = function() return #w.bags end,
			GetContainerItemInfo = function(_, slot) return w.bags[slot] end,
		},
		C_Item = { GetItemInfo = function() end, GetDetailedItemLevelInfo = function() end },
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
}
]]
	local chunk = assert(loadstring(SEARCH .. "\n" .. CORE .. EXPORT, "@EldoUI/Modules/Auction.lua (sniper)"))
	setfenv(chunk, env)
	w.api = chunk()
	-- The answer to the last search, as the game's events bring it.
	function w.Answer()
		local last = w.searches[#w.searches]
		return last and w.api.Deliver(last.itemID)
	end
	function w.Calls(name)
		local list = {}
		for _, call in ipairs(w.protected) do if call.name == name then list[#list + 1] = call end end
		return list
	end
	return w
end

local function Row(price, quantity, extra)
	local row = { unitPrice = price, quantity = quantity, numOwnerItems = 0, containsOwnerItem = false, auctionID = price * 100 + quantity }
	for key, value in pairs(extra or {}) do row[key] = value end
	return row
end

local function ItemRow(buyout, auctionID, extra)
	local row = { buyoutAmount = buyout, quantity = 1, containsOwnerItem = false, auctionID = auctionID,
		itemKey = { itemID = SWORD, itemLevel = 20 }, itemLink = "|Hitem:2000::::::::|h[Sword]|h" }
	for key, value in pairs(extra or {}) do row[key] = value end
	return row
end

-- Mageweave watched at 80 % of 1000c (limit 800c), Snipe on.
local function MageweaveWorld(rule)
	local w = NewWorld()
	w.store.watch[MAGEWEAVE] = rule or { pct = 80, snipe = true }
	w.commodityRows[MAGEWEAVE] = { Row(700, 10), Row(800, 5), Row(801, 100) }
	return w
end

-- Searches the first target and answers it: the hit is ready to buy.
local function Hit(w)
	w.Sniper:Start()
	w.Answer()
	return w.Sniper.hits[MAGEWEAVE]
end

---------------------------------------------------------------------------
-- The price limit: fixed and as a percentage
---------------------------------------------------------------------------
do
	local w = NewWorld()
	local Deals = w.Deals
	w.store.watch[1] = 5000
	Check("limit: a plain target price is a fixed limit", Deals:Target(1) == 5000)
	Check("limit: and its rule says so", Deals.Rule(1).fixed == 5000 and not Deals.Rule(1).snipe)
	w.store.watch[MAGEWEAVE] = { pct = 80 }
	Check("limit: 80 % of a usual price of 1000c is 800c", Deals:Target(MAGEWEAVE) == 800, Deals:Target(MAGEWEAVE))
	w.usual[MAGEWEAVE] = 1001
	Check("limit: rounded down, never above the percentage", Deals:Target(MAGEWEAVE) == 800, Deals:Target(MAGEWEAVE))
	w.usual[MAGEWEAVE] = nil
	Check("limit: no usual price, no limit", Deals:Target(MAGEWEAVE) == nil)
	w.store.watch[MAGEWEAVE] = { pct = 150 }
	Check("limit: a percentage above 100 is no limit", Deals.Rule(MAGEWEAVE) == nil and Deals:Target(MAGEWEAVE) == nil)
	w.store.watch[MAGEWEAVE] = { p = 900, pct = 50 }
	w.usual[MAGEWEAVE] = 1000
	Check("limit: a percentage wins over a stray fixed price", Deals:Target(MAGEWEAVE) == 500)
	Deals:SetRule(7, { fixed = 1234 })
	Check("saved: a fixed price alone stays the watch list's number", w.store.watch[7] == 1234)
	Deals:SetRule(7, { fixed = 1234, snipe = true, maxQty = 20 })
	Check("saved: with the Sniper's settings it is a table", type(w.store.watch[7]) == "table" and w.store.watch[7].p == 1234
		and w.store.watch[7].qty == 20 and w.store.watch[7].snipe == true)
	local rule = Deals.Rule(7)
	Check("saved: read back the same", rule.fixed == 1234 and rule.maxQty == 20 and rule.snipe and not rule.percent)
	Deals:SetRule(7, { percent = 60, snipe = true })
	Check("saved: a percentage drops the fixed price", w.store.watch[7].pct == 60 and w.store.watch[7].p == nil)
	Deals:SetRule(7, nil)
	Check("saved: nil removes the item", w.store.watch[7] == nil)
	Check("text: fixed limit", Deals.LimitText({ fixed = 50 }, 50) == "50c")
	Check("text: percentage with its price", Deals.LimitText({ percent = 80 }, 800) == "80 % of usual (800c)", Deals.LimitText({ percent = 80 }, 800))
end

-- Evaluate: what lies under the limit, row by row.
do
	local w = MageweaveWorld()
	local target = { key = MAGEWEAVE, itemID = MAGEWEAVE, commodity = true }
	local rows = { { price = 700, quantity = 10 }, { price = 800, quantity = 5 }, { price = 801, quantity = 100 },
		{ price = 600, quantity = 50, own = true } }
	local hit = w.Sniper.Evaluate(target, rows, 800, nil, 1000 * GOLD)
	Check("evaluate: units at or under the limit", hit.available == 15 and hit.quantity == 15, hit.quantity)
	Check("evaluate: total and the highest unit price taken", hit.total == 7000 + 4000 and hit.unit == 800)
	Check("evaluate: your own rows never count", hit.available == 15)
	Check("evaluate: nothing under the limit, no hit", w.Sniper.Evaluate(target, rows, 699, nil, GOLD) == nil)
	local item = w.Sniper.Evaluate({ key = SWORD, itemID = SWORD, commodity = false },
		{ { price = 30000, quantity = 1, auctionID = 11 }, { price = 20000, quantity = 1, auctionID = 12 }, { price = 45000, quantity = 1, auctionID = 13 } },
		40000, nil, GOLD * 1000)
	Check("evaluate: an item's cheapest buyout under the limit", item.auctionID == 12 and item.total == 20000 and item.available == 2)
end

---------------------------------------------------------------------------
-- Throttle
---------------------------------------------------------------------------
do
	local w = MageweaveWorld()
	w.store.watch[SWORD] = { p = 40000, snipe = true }
	w.itemRows[SWORD] = {}
	w.Sniper:Start()
	local function AnswerAll()
		while w.Answer() do end
	end
	for _ = 1, 60 do
		w.Advance(0.5)
		AnswerAll()
	end
	-- 30 s at one search every 5 s: the first at once, then 6 more.
	Check("throttle: one search every interval", #w.searches == 7, #w.searches)
	local close = math.huge
	for index = 2, #w.searches do close = math.min(close, w.searches[index].at - w.searches[index - 1].at) end
	Check("throttle: never two searches closer than the interval", close >= 5, close)
	local mage, sword = 0, 0
	for _, search in ipairs(w.searches) do
		if search.itemID == MAGEWEAVE then mage = mage + 1 else sword = sword + 1 end
	end
	Check("throttle: the items take turns", math.abs(mage - sword) <= 1, mage .. "/" .. sword)
	w.Sniper:Stop()
end

do
	local w = MageweaveWorld()
	w.M.db.snipeInterval = 0.1
	w.Sniper:Start()
	for _ = 1, 20 do w.Advance(0.5); w.Answer() end
	Check("throttle: an interval under 2 s counts as 2 s", #w.searches <= 6, #w.searches)
	w.Sniper:Stop()
end

do
	local w = MageweaveWorld()
	w.ready = false
	w.Sniper:Start()
	w.Advance(20)
	Check("throttle: nothing while the game's throttle isn't ready", #w.searches == 0, #w.searches)
	w.ready = true
	w.Advance(0.5)
	Check("throttle: the search goes once it is ready", #w.searches == 1, #w.searches)
	w.Sniper:Stop()
end

do
	local w = MageweaveWorld()
	-- The player's own price check (Quick Sell) is on its way: the Sniper waits.
	w.M:SearchItem({ itemID = 999, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }, true, function() end)
	local before = #w.searches
	w.Sniper:Start()
	w.Advance(10)
	Check("throttle: the player's own search goes first", #w.searches == before and w.api.Busy(), #w.searches - before)
	w.api.Deliver(999)
	w.Advance(0.5)
	Check("throttle: the Sniper searches once it is answered", #w.searches == before + 1, #w.searches - before)
	w.Sniper:Stop()
end

---------------------------------------------------------------------------
-- Stop when the window closes
---------------------------------------------------------------------------
do
	local w = MageweaveWorld()
	w.Sniper:Start()
	w.Answer()
	Check("close: running with a hit", w.Sniper.running and w.Sniper.hits[MAGEWEAVE] ~= nil)
	w.shown = false
	w.Advance(1)
	Check("close: the next tick stops it", not w.Sniper.running and w.Sniper.ticker == nil)
	local count = #w.searches
	w.shown = true
	w.Advance(30)
	Check("close: no search after that", #w.searches == count)
	Check("close: says why", w.status == "Sniper stopped: the auction house closed.", w.status)
end

do
	local w = MageweaveWorld()
	Hit(w)
	w.Sniper:Step()
	Check("close: a price quote is open", w.Sniper.purchase and w.Sniper.purchase.state == "quote")
	w.Sniper:OnClosed() -- AUCTION_HOUSE_CLOSED
	Check("close: the quote is canceled", w.cancels == 1 and w.Sniper.purchase == nil, w.cancels)
	Check("close: stopped, hits gone", not w.Sniper.running and next(w.Sniper.hits) == nil)
	w.Sniper:OnPriceUpdated(700, 7000)
	Check("close: a late price confirms nothing", #w.Calls("ConfirmCommoditiesPurchase") == 0 and w.Sniper.purchase == nil)
end

do
	local w = MageweaveWorld()
	w.Sniper:Start()
	w.visit = 2 -- closed and opened again: another visit
	w.Advance(1)
	Check("close: a new visit doesn't continue the old run", not w.Sniper.running)
end

do
	local w = MageweaveWorld()
	w.store.watch[MAGEWEAVE] = { pct = 80 }
	w.Sniper:Start()
	Check("start: nothing with Snipe on, nothing starts", not w.Sniper.running and #w.searches == 0)
end

---------------------------------------------------------------------------
-- No purchase, confirm or post without a press
---------------------------------------------------------------------------
do
	local w = MageweaveWorld()
	w.store.watch[SWORD] = { p = 40000, snipe = true }
	w.itemRows[SWORD] = { ItemRow(20000, 12) }
	w.bags[1] = { itemID = MAGEWEAVE, hyperlink = "mageweave" }
	w.postCount = 20
	w.Sniper:Start()
	for _ = 1, 240 do
		w.Advance(0.5)
		w.Answer()
	end
	-- Every answer the game can send, with nothing asked.
	w.Sniper:OnPriceUpdated(700, 7000)
	w.Sniper:OnPurchased(true)
	w.Sniper:OnPurchased(false, 12)
	w.Sniper:OnPurchaseFailed(true)
	w.Sniper:OnPurchaseFailed(false)
	w.Sniper:CheckOffers()
	w.Advance(120)
	Check("no press: two minutes of hits, no purchase, confirm or post", #w.protected == 0, #w.protected)
	Check("no press: but both hits are there", w.Sniper.hits[MAGEWEAVE] and w.Sniper.hits[SWORD])
	Check("no press: a new hit sounds and flashes once each", w.sounds == 2 and w.flashes == 2, w.sounds .. "/" .. w.flashes)
	Check("no press: and is said in chat", #w.prints == 2, #w.prints)
	w.Sniper:Stop()
end

---------------------------------------------------------------------------
-- A commodity: two presses, the price checked in between
---------------------------------------------------------------------------
do
	local w = MageweaveWorld()
	local hit = Hit(w)
	Check("buy: the hit is 15 units for 11000c", hit and hit.quantity == 15 and hit.total == 11000)
	w.Sniper:Step()
	local start = w.Calls("StartCommoditiesPurchase")
	Check("buy: the first press asks for the price", #start == 1 and start[1].args[1] == MAGEWEAVE and start[1].args[2] == 15)
	Check("buy: and buys nothing yet", #w.Calls("ConfirmCommoditiesPurchase") == 0)
	w.Sniper:Step()
	Check("buy: a press before the price answers does nothing", #w.protected == 1)
	w.Sniper:OnPriceUpdated(734, 11001)
	Check("rise: one copper more than the search is canceled", w.cancels == 1 and w.Sniper.purchase == nil, w.cancels)
	Check("rise: never confirmed", #w.Calls("ConfirmCommoditiesPurchase") == 0)
	Check("rise: says so", w.status and w.status:find("went up", 1, true) ~= nil, w.status)
	w.Sniper:Step()
	Check("rise: the next press has no stale hit to buy", #w.protected == 1 and w.status == "No sniper hit to buy.", w.status)
end

do
	local w = MageweaveWorld()
	Hit(w)
	w.Sniper:Step()
	w.Sniper:OnPriceUpdated(801, 11000)
	Check("rise: a unit price above the limit is canceled", w.cancels == 1 and #w.Calls("ConfirmCommoditiesPurchase") == 0)
end

do
	local w = MageweaveWorld()
	Hit(w)
	w.Sniper:Step()
	w.Sniper:OnPriceUpdated(733, 11000)
	Check("confirm: the same price waits for the second press", w.Sniper.purchase.state == "confirm" and #w.Calls("ConfirmCommoditiesPurchase") == 0)
	w.Advance(5)
	Check("confirm: no timer confirms it", #w.Calls("ConfirmCommoditiesPurchase") == 0)
	w.Sniper:Step()
	local confirm = w.Calls("ConfirmCommoditiesPurchase")
	Check("confirm: the second press confirms", #confirm == 1 and confirm[1].args[1] == MAGEWEAVE and confirm[1].args[2] == 15)
	w.Sniper:OnPurchased(true)
	Check("confirm: bought and counted", w.Sniper.spent == 11000 and w.Sniper.bought[MAGEWEAVE].qty == 15
		and w.Sniper.bought[MAGEWEAVE].spend == 11000)
	Check("confirm: the hit is gone until the next search", w.Sniper.hits[MAGEWEAVE] == nil and w.Sniper.purchase == nil)
end

do
	local w = MageweaveWorld()
	Hit(w)
	w.Sniper:Step()
	w.Sniper:OnPriceUpdated(733, 11000)
	w.quoteLeft = 0
	w.Sniper:Step()
	Check("expired: a quote that ran out is not confirmed", #w.Calls("ConfirmCommoditiesPurchase") == 0 and w.Sniper.purchase == nil)
	Check("expired: and canceled", w.cancels == 1)
end

do
	local w = MageweaveWorld()
	Hit(w)
	w.Sniper:Step()
	w.Advance(11)
	Check("quote: no price in 10 s cancels it", w.Sniper.purchase == nil and w.cancels == 1)
	w.Sniper:OnPriceUpdated(733, 11000)
	Check("quote: a late price confirms nothing", #w.Calls("ConfirmCommoditiesPurchase") == 0 and w.Sniper.purchase == nil)
end

do
	local w = MageweaveWorld()
	Hit(w)
	w.Sniper:Step()
	w.Sniper:OnPriceUpdated(733, 11000)
	w.money = 10999 -- spent elsewhere in between
	w.Sniper:Step()
	Check("confirm: less gold than the price, canceled at the second press", #w.Calls("ConfirmCommoditiesPurchase") == 0 and w.cancels == 1)
end

---------------------------------------------------------------------------
-- An item: one press, the buyout as searched
---------------------------------------------------------------------------
do
	local w = NewWorld()
	w.store.watch[SWORD] = { p = 40000, snipe = true }
	w.itemRows[SWORD] = { ItemRow(45000, 11), ItemRow(30000, 12), ItemRow(20000, 13, { containsOwnerItem = true }) }
	w.Sniper:Start()
	w.Answer()
	local hit = w.Sniper.hits[SWORD]
	Check("item: your own auction is skipped", hit and hit.auctionID == 12 and hit.total == 30000)
	w.Sniper:Step()
	local bid = w.Calls("PlaceBid")
	Check("item: one press bids the buyout", #bid == 1 and bid[1].args[1] == 12 and bid[1].args[2] == 30000)
	w.Sniper:OnPurchased(false, 99)
	Check("item: another auction's answer counts nothing", w.Sniper.spent == 0 and w.Sniper.purchase ~= nil)
	w.Sniper:OnPurchased(false, 12)
	Check("item: its own answer counts it", w.Sniper.spent == 30000 and w.Sniper.purchase == nil)
end

do
	local w = NewWorld()
	w.store.watch[SWORD] = { p = 40000, snipe = true }
	w.itemRows[SWORD] = { ItemRow(30000, 12) }
	w.Sniper:Start()
	w.Answer()
	w.Sniper:Step()
	w.Advance(31)
	Check("item: no answer in 30 s counts the price as spent", w.Sniper.spent == 30000 and w.Sniper.purchase == nil)
end

---------------------------------------------------------------------------
-- Limits
---------------------------------------------------------------------------
do
	local w = MageweaveWorld({ pct = 80, snipe = true, qty = 10 })
	local hit = Hit(w)
	Check("limit: most units 10 of 15", hit.quantity == 10 and hit.total == 7000 and hit.available == 15)
	w.Sniper:Step()
	w.Sniper:OnPriceUpdated(700, 7000)
	w.Sniper:Step()
	w.Sniper:OnPurchased(true)
	w.Sniper.nextAt = 0
	w.Advance(0.5)
	w.Answer()
	hit = w.Sniper.hits[MAGEWEAVE]
	Check("limit: after 10 bought, the hit is blocked", hit and hit.blocked)
	local count = #w.protected
	w.Sniper:Step()
	Check("limit: a press buys nothing", #w.protected == count, #w.protected - count)
	w.Sniper:ResetLimits()
	Check("limit: Reset limits starts again", w.Sniper.spent == 0 and next(w.Sniper.bought) == nil)
end

do
	local w = MageweaveWorld({ pct = 80, snipe = true, spend = 5000 })
	local hit = Hit(w)
	Check("limit: most gold for the item", hit.quantity == 7 and hit.total == 4900, hit.quantity)
end

do
	local w = MageweaveWorld()
	w.M.db.snipeSessionGold = 1
	w.Sniper.spent = 9000 -- 1g limit, 90s spent
	local hit = Hit(w)
	Check("limit: the session's gold", hit.quantity == 1 and hit.total == 700, hit.quantity)
end

do
	local w = MageweaveWorld()
	w.money = 2100
	local hit = Hit(w)
	Check("limit: the gold you carry", hit.quantity == 3 and hit.total == 2100, hit.quantity)
	w.money = 600
	w.Sniper:Step()
	Check("limit: rechecked at the press, nothing bought", #w.protected == 0 and w.Sniper.hits[MAGEWEAVE].blocked)
end

do
	local w = MageweaveWorld()
	Hit(w)
	w.Sniper:Step()
	w.M.db.snipeSessionGold = 1
	w.Sniper.spent = 9000
	w.Sniper:OnPriceUpdated(733, 11000)
	Check("limit: a quote over the session's gold is canceled", w.cancels == 1 and w.Sniper.purchase == nil)
end

---------------------------------------------------------------------------
-- Posting again
---------------------------------------------------------------------------
do
	local Profit = NewWorld().Sniper.Profit
	-- 10 at 100c: 1000c, 5 % cut: 950c, less 15c deposit and the 500c it cost.
	Check("profit: after the cut and the deposit", Profit(100, 10, 500, 10, 15, 0.05) == 435, Profit(100, 10, 500, 10, 15, 0.05))
	Check("profit: half the units carry half the cost", Profit(100, 5, 500, 10, 0, 0.05) == 475 - 250)
	Check("profit: the neutral house's 15 %", Profit(100, 10, 850, 10, 0, 0.15) == 0)
end

local function Bought(w)
	Hit(w)
	w.Sniper:Step()
	w.Sniper:OnPriceUpdated(733, 11000)
	w.Sniper:Step()
	w.Sniper:OnPurchased(true)
	return w.Sniper.offers[1]
end

do
	local w = MageweaveWorld()
	w.usual[MAGEWEAVE] = 1000
	w.commodityRows[MAGEWEAVE] = { Row(700, 10), Row(800, 5), Row(950, 100) }
	local offer = Bought(w)
	Check("offer: just under the cheapest listing left", offer and offer.price == 949, offer and offer.price)
	Check("offer: of what was bought", offer.quantity == 15 and offer.cost == 11000)
	local before = #w.protected
	w.Sniper:CheckOffers()
	Check("offer: waits for the item in the bags", offer.state == nil and #w.Sniper.offers == 1)
	w.bags[1] = { itemID = MAGEWEAVE, hyperlink = "mageweave" }
	w.postCount = 40
	w.Sniper:CheckOffers()
	-- 15 × 949c = 14235c, 5 % cut: 13523c, less 30c deposit and 11000c.
	Check("offer: its profit", offer.state and offer.state.profit == 2493 and offer.state.quantity == 15, offer.state and offer.state.profit)
	Check("offer: no post without a click", #w.protected == before)
	w.Sniper:Post()
	local post = w.Calls("PostCommodity")
	Check("offer: one click posts once", #post == 1 and post[1].args[3] == 15 and post[1].args[4] == 949 and post[1].args[2] == 2)
	Check("offer: remembered like Quick Sell", w.posted[1] and w.posted[1].price == 949 and w.posted[1].quantity == 15)
	Check("offer: gone after posting", #w.Sniper.offers == 0)
	w.Sniper:Post()
	Check("offer: a second click posts nothing more", #w.Calls("PostCommodity") == 1)
end

do
	local w = MageweaveWorld()
	w.M.db.snipeRelist = "usual"
	local offer = Bought(w)
	Check("offer: at the usual price when chosen", offer and offer.price == 1000)
end

do
	local w = MageweaveWorld()
	-- Only 801c listings left: 800c each after the undercut, 15 × 800c =
	-- 12000c, 5 % cut 11400c, less 30c and 11000c: 370c.
	local offer = Bought(w)
	w.bags[1] = { itemID = MAGEWEAVE, hyperlink = "mageweave" }
	w.postCount = 15
	w.Sniper:CheckOffers()
	Check("offer: a small profit is still offered", offer.price == 800 and #w.Sniper.offers == 1 and offer.state.profit == 370,
		offer.state and offer.state.profit)
	w.cut = nil -- the house is unknown: counted as 15 %
	w.Sniper:CheckOffers()
	Check("offer: with the larger cut it doesn't pay and goes", #w.Sniper.offers == 0)
	Check("offer: said once", #w.prints >= 1 and w.prints[#w.prints]:find("no profit", 1, true) ~= nil, w.prints[#w.prints])
end

do
	local w = MageweaveWorld()
	w.M.db.snipeRelist = "off"
	Bought(w)
	Check("offer: none when switched off", #w.Sniper.offers == 0)
end

do
	local w = MageweaveWorld()
	local offer = Bought(w)
	w.bags[1] = { itemID = MAGEWEAVE, hyperlink = "mageweave" }
	w.postCount = 15
	w.deposit = 400 -- 370c profit less the extra deposit
	w.Sniper:Post()
	Check("offer: a click on an offer that no longer pays posts nothing", #w.Calls("PostCommodity") == 0 and #w.Sniper.offers == 0)
	Check("offer: and says why", w.status and w.status:find("No profit", 1, true) ~= nil, w.status)
	Check("offer: it was 15 units", offer.quantity == 15)
end

print(("Auction sniper: %d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
