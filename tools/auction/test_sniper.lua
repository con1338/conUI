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
--   * the Sniper key (Sniper:Press): confirm before buy before scan, one
--     action per press and never two, the lock for new hits, the throttle
--     of a pressed search
--   * a buy list order out of reach keeps what its search saw (too dear,
--     not listed), said once in chat per change, cleared by a hit
--   * buy lists of other parts of EldoUI (M:SetBuyList): searched, locked,
--     price checked and bought with the same key
--   * with server prices (EldoUI_MarketData): items the server lists at or
--     under their limit are searched first, the others one search in four,
--     and nothing is bought without a press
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
local HELPERS = Between(AUCTION, "-- Buy list helpers: begin", "-- Buy list helpers: end", "Auction.lua buy list helpers")
assert(SEARCH:find("local function SearchBusy", 1, true), "Auction.lua: SearchBusy is gone")

local passed, failed = 0, 0
local SameItemKeyTest = function(a, b) return SAME_ITEM_KEY(a, b) end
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
		if entry.line:find("self:Buy(", 1, true) then
			Check("static: Buy only from Step and Press", entry.owner == "Step" or entry.owner == "Press", entry.owner)
		end
		if entry.line:find("self:Confirm(", 1, true) then Check("static: Confirm only from Step", entry.owner == "Step", entry.owner) end
		local definition = entry.line:match("^%s*function ") ~= nil
		if not definition and (entry.line:find("Sniper:Step(", 1, true) or entry.line:find("self:Step(", 1, true)) then
			Check("static: inside the core only Press calls Step", entry.owner == "Press", entry.line)
		end
		if not definition and (entry.line:find("Sniper:Press(", 1, true) or entry.line:find("self:Press(", 1, true)) then
			Check("static: the core never calls Press", false, entry.line)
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
		if line:find("Sniper:Step(", 1, true) or line:find("Sniper:Post(", 1, true) or line:find("Sniper:Press(", 1, true) then
			steps = steps + 1
			Check("static: Press/Step/Post only from OnClick or the key", line:find('"OnClick"', 1, true) ~= nil or current == "M:SnipeBinding", line)
		end
	end
	Check("static: the large button, row Buy, Post and the key reach Press/Step/Post", steps == 4, steps)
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
	w.store = { watch = {}, vendorItems = {} }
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
		GetServerTime = function() return 1700000000 + math.floor(w.now) end,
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
		Store = function() return w.store end,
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
	SameItemKey = function(a, b) return SameItemKey(a, b) end,
}
]]
	local chunk = assert(loadstring(SEARCH .. "\n" .. CORE .. "\n" .. HELPERS .. EXPORT, "@EldoUI/Modules/Auction.lua (sniper)"))
	setfenv(chunk, env)
	w.env = env
	w.api = chunk()
	SAME_ITEM_KEY = w.api.SameItemKey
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

-- Searches the first target and answers it, then waits out the lock for
-- new hits: the hit is ready to buy.
local function Hit(w)
	w.Sniper:Start()
	w.Answer()
	w.Advance(0.6)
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
	-- The event's unit price is the average (Blizzard's buy dialog compares it with total / units).
	w.Sniper:OnPriceUpdated(801, 12015)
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
	-- Bought: in the mail until the mailbox is looked at (Crafting Profit counts it).
	local mail = w.Sniper.inMail and w.Sniper.inMail[#w.Sniper.inMail]
	Check("mail: the purchase is noted as in the mail", mail and mail.itemID == MAGEWEAVE and mail.quantity == 15
		and mail.at == 1700000000 + math.floor(w.now), mail and mail.quantity)
	Check("mail: counted after an older mailbox look only", mail and w.M.InMail and w.M:InMail(MAGEWEAVE, mail.at - 1) == 15 and w.M:InMail(MAGEWEAVE, mail.at) == 0)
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
	w.Advance(0.6)
	local hit = w.Sniper.hits[SWORD]
	Check("item: your own auction is skipped", hit and hit.auctionID == 12 and hit.total == 30000)
	w.Sniper:Step()
	local bid = w.Calls("PlaceBid")
	Check("item: one press bids the buyout", #bid == 1 and bid[1].args[1] == 12 and bid[1].args[2] == 30000)
	w.Sniper:OnPurchased(false, 99)
	Check("item: another auction's answer counts nothing more (the bid is reserved)", w.Sniper.spent == 30000 and w.Sniper.purchase ~= nil)
	w.Sniper:OnPurchased(false, 12)
	Check("item: its own answer counts it", w.Sniper.spent == 30000 and w.Sniper.purchase == nil)
end

do
	local w = NewWorld()
	w.store.watch[SWORD] = { p = 40000, snipe = true }
	w.itemRows[SWORD] = { ItemRow(30000, 12) }
	w.Sniper:Start()
	w.Answer()
	w.Advance(0.6)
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

---------------------------------------------------------------------------
-- The Sniper key: confirm > buy > scan, one action per press
---------------------------------------------------------------------------
-- What one press did: protected calls and searches it added.
local function Press(w)
	local calls, searches = #w.protected, #w.searches
	w.Sniper:Press()
	return #w.protected - calls, #w.searches - searches
end

do
	local w = MageweaveWorld()
	Check("key: nothing found yet, the next press scans", w.Sniper:NextAction() == "scan")
	local calls, searches = Press(w)
	Check("key: a press with no hit searches once", calls == 0 and searches == 1, calls .. "/" .. searches)
	Check("key: without Start", not w.Sniper.running)
	w.Answer()
	Check("key: the answer is a hit, locked at first", w.Sniper.hits[MAGEWEAVE] and w.Sniper:NextAction() == "locked")
	calls, searches = Press(w)
	Check("lock: a press right after the hit does nothing at all", calls == 0 and searches == 0, calls .. "/" .. searches)
	Check("lock: and says so", w.status == "A new hit: wait a moment before buying it.", w.status)
	w.Advance(0.4)
	calls, searches = Press(w)
	Check("lock: still nothing at 0.4 s", calls == 0 and searches == 0)
	w.Advance(0.2)
	Check("lock: buyable after 0.5 s", w.Sniper:NextAction() == "buy")
	calls, searches = Press(w)
	Check("key: a hit before a scan: the press asks for the price", calls == 1 and searches == 0
		and w.protected[#w.protected].name == "StartCommoditiesPurchase")
	calls, searches = Press(w)
	Check("key: while the price is on its way a press does nothing", calls == 0 and searches == 0)
	w.Sniper:OnPriceUpdated(733, 11000)
	Check("key: a checked price comes first", w.Sniper:NextAction() == "confirm")
	calls, searches = Press(w)
	Check("key: the press confirms, and does nothing else", calls == 1 and searches == 0
		and w.protected[#w.protected].name == "ConfirmCommoditiesPurchase")
	calls, searches = Press(w)
	Check("key: while buying a press does nothing", calls == 0 and searches == 0)
	w.Sniper:OnPurchased(true)
	Check("key: bought; the next press scans again", w.Sniper:NextAction() == "scan")
end

do
	local w = MageweaveWorld()
	Press(w) -- Mageweave
	w.Answer()
	w.Advance(0.6)
	-- A confirm waits while a newer hit shows: the confirm comes first.
	Press(w)
	w.Sniper:OnPriceUpdated(733, 11000)
	w.Advance(1.5)
	w.Sniper.lastSearch = -math.huge
	w.Sniper.hits[SWORD] = w.Sniper.Evaluate({ id = SWORD, key = SWORD, itemID = SWORD, commodity = false },
		{ { price = 1000, quantity = 1, auctionID = 77 } }, 40000, nil, 1000 * GOLD)
	w.Sniper.hits[SWORD].ready = 0
	w.store.watch[SWORD] = { p = 40000, snipe = true }
	local calls = Press(w)
	Check("order: confirm before a better hit", calls == 1 and w.protected[#w.protected].name == "ConfirmCommoditiesPurchase")
end

do
	local w = MageweaveWorld()
	w.M.db.snipeLock = 0
	Press(w)
	w.Answer()
	Check("lock: 0 is off: buyable at once", w.Sniper:NextAction() == "buy")
	w.M.db.snipeLock = 2
	w.commodityRows[MAGEWEAVE] = { Row(700, 10), Row(800, 6), Row(801, 100) }
	w.Advance(2)
	w.Sniper:Scan() -- the running Sniper's search would do the same; the hit has 16 units now
	w.Answer()
	Check("lock: a changed hit is locked again", w.Sniper:NextAction() == "locked")
	w.Advance(2.1)
	Check("lock: buyable after its 2 s", w.Sniper:NextAction() == "buy")
	w.Sniper:Scan() -- the same listings again
	w.Answer()
	Check("lock: the same hit again keeps its time", w.Sniper:NextAction() == "buy")
end

do
	local w = MageweaveWorld()
	w.commodityRows[MAGEWEAVE] = { Row(900, 10) } -- nothing under the limit
	Press(w)
	local _, searches = Press(w)
	Check("throttle: a second press while the search is on its way searches nothing", searches == 0)
	Check("throttle: and says it waits", w.status == "Waiting for the auction house's throttle...", w.status)
	w.Answer()
	_, searches = Press(w)
	Check("throttle: answered, but under 2 s since the last search: nothing", searches == 0)
	w.Advance(2)
	_, searches = Press(w)
	Check("throttle: 2 s later the press searches", searches == 1)
	w.Answer()
	w.Advance(2)
	w.ready = false
	_, searches = Press(w)
	Check("throttle: not while the game's throttle isn't ready", searches == 0)
	w.ready = true
	w.M:SearchItem({ itemID = 999, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }, true, function() end)
	local before = #w.searches
	_, searches = Press(w)
	Check("throttle: not while the player's own search waits", #w.searches == before)
end

do
	-- Many presses in a row, with answers in between: never two actions at once.
	local w = MageweaveWorld()
	w.store.watch[SWORD] = { p = 40000, snipe = true }
	w.itemRows[SWORD] = { ItemRow(30000, 12) }
	local worst, actions = 0, 0
	for step = 1, 300 do
		local calls, searches = Press(w)
		worst = math.max(worst, calls + searches)
		actions = actions + calls + searches
		if step % 3 == 0 then w.Answer() end
		if w.Sniper.purchase and w.Sniper.purchase.state == "quote" then w.Sniper:OnPriceUpdated(733, 11000) end
		if w.Sniper.purchase and w.Sniper.purchase.state == "buying" then
			if w.Sniper.purchase.commodity then w.Sniper:OnPurchased(true) else w.Sniper:OnPurchased(false, 12) end
		end
		w.Advance(0.25)
	end
	Check("one press: never more than one action", worst == 1, worst)
	Check("one press: and the presses did buy and search", actions > 10 and w.Sniper.spent > 0, actions)
	Check("one press: the session limit held", w.Sniper.spent <= 100 * GOLD, w.Sniper.spent)
end

do
	-- Holding the key: presses as fast as the game could send them, no answers.
	local w = MageweaveWorld()
	local total = 0
	for _ = 1, 50 do
		local calls, searches = Press(w)
		total = total + calls + searches
	end
	Check("one press: 50 presses without answers search once", total == 1, total)
end

---------------------------------------------------------------------------
-- Buy lists from other parts of EldoUI
---------------------------------------------------------------------------
do
	local w = NewWorld()
	local ORE = 2772
	w.commodity[ORE] = true
	w.commodityRows[ORE] = { Row(1200, 8), Row(1500, 30), Row(1600, 50) }
	local list = w.Sniper:SetList("craft", {
		{ itemID = ORE, quantity = 20, maxUnit = 1500, name = "Iron Ore" },
		{ itemID = "x", quantity = 1, maxUnit = 1 }, { itemID = 5, quantity = 0, maxUnit = 1 }, { itemID = 6, quantity = 1 },
	})
	Check("list: invalid orders are left out", list and #list == 1 and list[1].bought == 0)
	local order = list[1]
	Press(w)
	Check("list: the key searches the order's item", w.searches[1] and w.searches[1].itemID == ORE)
	w.Answer()
	local hit = w.Sniper.hits["o:" .. order.id]
	Check("list: its hit: the units still wanted, at most the highest unit price", hit and hit.quantity == 20
		and hit.total == 8 * 1200 + 12 * 1500 and hit.limit == 1500, hit and hit.quantity)
	Check("list: locked like a sniper hit", w.Sniper:NextAction() == "locked")
	w.Advance(0.6)
	local calls = Press(w)
	Check("list: a press asks the price of 20", calls == 1 and w.protected[1].args[1] == ORE and w.protected[1].args[2] == 20)
	w.Sniper:OnPriceUpdated(1501, 30020)
	Check("list: a unit price over its highest is canceled", w.cancels == 1 and #w.Calls("ConfirmCommoditiesPurchase") == 0)
	w.Advance(3)   -- the quiet moment after a canceled quote
	Press(w)
	w.Answer()
	w.Advance(0.6)
	Press(w)
	w.Sniper:OnPriceUpdated(1380, 27600)
	Press(w)
	w.Sniper:OnPurchased(true)
	Check("list: bought and counted on the order", order.bought == 20 and order.spent == 27600 and w.Sniper.spent == 27600)
	Check("list: no offer to sell what a list wanted", #w.Sniper.offers == 0)
	Check("list: a done order is not searched again", #w.Sniper:Targets() == 0)
	Check("list: a done order leaves the list by itself", w.Sniper.lists.craft == nil and order.removed == true)
	Check("list: a line in chat for the done order", w.prints[#w.prints - 1] == "Buy list: 20 × Iron Ore done.", w.prints[#w.prints - 1])
	Check("list: and one for the done list", w.prints[#w.prints] == "Buy list done.", w.prints[#w.prints])
	w.Sniper:SetList("craft", nil)
	Check("list: cleared", w.Sniper.lists.craft == nil)
end

do
	local w = NewWorld()
	w.M.db.snipeSessionGold = 1
	w.commodity[2772] = true
	w.commodityRows[2772] = { Row(1200, 50) }
	local id = "o:" .. w.Sniper:SetList("craft", { { itemID = 2772, quantity = 20, maxUnit = 1500 } })[1].id
	Press(w)
	w.Answer()
	Check("list: the session's gold limits a list too", w.Sniper.hits[id].quantity == 8)
	w.Sniper:SetList("craft", {})
	Check("list: a new list drops the old one's hits", w.Sniper.hits[id] == nil)
end

-- A buy list order out of reach: its search finds nothing at or under its
-- price. The order keeps what was there; chat says it once per change.
do
	local w = NewWorld()
	local ORE = 2772
	w.commodity[ORE] = true
	w.commodityRows[ORE] = { Row(1200, 8, { containsOwnerItem = true, numOwnerItems = 8 }), Row(1300, 5), Row(1500, 30) }
	local order = w.Sniper:SetList("arbitrage", { { itemID = ORE, quantity = 3, maxUnit = 1100, name = "Iron Ore" } })[1]
	Press(w)
	w.Answer()
	Check("miss: no hit over the order's price", w.Sniper.hits["o:" .. order.id] == nil)
	Check("miss: the cheapest of others is kept", order.miss and order.miss.cheapest == 1300, order.miss and order.miss.cheapest)
	local prints = #w.prints
	Check("miss: a line in chat", w.prints[prints] and w.prints[prints]:find("Iron Ore is listed from", 1, true) ~= nil, w.prints[prints])
	Check("miss: and on the status line", w.status and w.status:find("over its most", 1, true) ~= nil, w.status)
	w.Advance(5)
	Press(w)
	w.Answer()
	Check("miss: said once while it stays too dear", #w.prints == prints, w.prints[#w.prints])
	-- Gone: others list none (your own stay out).
	w.commodityRows[ORE] = { Row(1200, 8, { containsOwnerItem = true, numOwnerItems = 8 }) }
	w.Advance(5)
	Press(w)
	w.Answer()
	Check("miss: not listed by others", order.miss and order.miss.cheapest == nil)
	Check("miss: a line for the change", #w.prints == prints + 1 and w.prints[#w.prints]:find("don't list Iron Ore", 1, true) ~= nil, w.prints[#w.prints])
	Check("miss: kept for this house", order.miss.market == "Realm - Horde")
	-- At another house the same state is news again.
	w.env.RealmKey = function() return "Realm - Neutral" end
	w.Advance(5)
	Press(w)
	w.Answer()
	Check("miss: said again at another house", #w.prints == prints + 2 and order.miss.market == "Realm - Neutral", #w.prints)
	w.env.RealmKey = function() return "Realm - Horde" end
	-- Back in reach: a hit, the note goes.
	w.commodityRows[ORE] = { Row(1000, 5) }
	w.Advance(5)
	Press(w)
	w.Answer()
	Check("miss: cleared by a hit", order.miss == nil and w.Sniper.hits["o:" .. order.id] ~= nil)
	Check("miss: nothing bought by itself", #w.Calls("ConfirmCommoditiesPurchase") == 0)
end

---------------------------------------------------------------------------
-- Taking an entry off: an order, a whole list, a watched item
---------------------------------------------------------------------------
local ORE, BAR = 2772, 3575

-- Two orders, the ore searched and its price asked for (a quote is open).
local function QuoteWorld()
	local w = NewWorld()
	w.commodity[ORE], w.commodity[BAR] = true, true
	w.commodityRows[ORE] = { Row(1200, 50) }
	w.commodityRows[BAR] = { Row(3000, 50) }
	local list = w.Sniper:SetList("crafting", {
		{ itemID = ORE, quantity = 10, maxUnit = 1500, name = "Iron Ore" },
		{ itemID = BAR, quantity = 4, maxUnit = 3500, name = "Iron Bar" },
	})
	Press(w)
	w.Answer()
	w.Advance(0.6)
	Press(w)
	return w, list
end

do
	local w, list = QuoteWorld()
	Check("remove: a quote is open for the ore", w.Sniper.purchase and w.Sniper.purchase.state == "quote" and w.Sniper.purchase.id == "o:" .. list[1].id)
	local ore = list[1]
	Check("remove: the order leaves its list", w.Sniper:RemoveOrder(ore) == true and #w.Sniper.lists.crafting == 1 and w.Sniper.lists.crafting[1].itemID == BAR)
	Check("remove: its open quote is canceled", w.cancels == 1 and w.Sniper.purchase == nil, w.cancels)
	Check("remove: its hit goes", w.Sniper.hits["o:" .. ore.id] == nil)
	Check("remove: it is no longer searched", #w.Sniper:Targets() == 1 and w.Sniper:Targets()[1].order.itemID == BAR)
	Check("remove: a removed order has no limit", w.Sniper:Limits({ order = ore }) == nil)
	Check("remove: the other order keeps its limit", w.Sniper:Limits({ order = w.Sniper.lists.crafting[1] }) == 3500)
	Check("remove: nothing bought or confirmed", #w.Calls("ConfirmCommoditiesPurchase") == 0 and #w.Calls("PlaceBid") == 0)
	Check("remove: twice does nothing", w.Sniper:RemoveOrder(ore) == false and w.cancels == 1)
	Check("remove: the last order takes its list along", w.Sniper:RemoveOrder(w.Sniper.lists.crafting[1]) and w.Sniper.lists.crafting == nil)
end

do
	-- The price came back: the order is removed before the confirming press.
	local w, list = QuoteWorld()
	w.Sniper:OnPriceUpdated(1200, 12000)
	Check("remove: price checked, waiting for the press", w.Sniper.purchase.state == "confirm")
	w.Sniper:RemoveOrder(list[1])
	Check("remove: the checked price is canceled too", w.cancels == 1 and w.Sniper.purchase == nil)
	Press(w)
	Check("remove: the next press confirms nothing", #w.Calls("ConfirmCommoditiesPurchase") == 0)
end

do
	-- The purchase is already sent: it runs to its end and is counted.
	local w, list = QuoteWorld()
	w.Sniper:OnPriceUpdated(1200, 12000)
	Press(w)
	Check("remove: the purchase is sent", w.Sniper.purchase.state == "buying" and #w.Calls("ConfirmCommoditiesPurchase") == 1)
	local ore = list[1]
	w.Sniper:RemoveOrder(ore)
	Check("remove: a sent purchase is not canceled", w.cancels == 0 and w.Sniper.purchase ~= nil)
	w.Sniper:OnPurchased(true)
	Check("remove: and counted when it arrives", ore.bought == 10 and ore.spent == 12000 and w.Sniper.spent == 12000)
end

do
	-- Clear buy list (SetList(source, nil)) with a quote open.
	local w = QuoteWorld()
	w.Sniper:SetList("crafting", nil)
	Check("clear: the list goes", w.Sniper.lists.crafting == nil and next(w.Sniper.hits) == nil)
	Check("clear: its open quote is canceled", w.cancels == 1 and w.Sniper.purchase == nil)
	Press(w)
	Check("clear: nothing left to buy or confirm", #w.Calls("ConfirmCommoditiesPurchase") == 0 and #w.Calls("StartCommoditiesPurchase") == 1)
end

do
	-- A watched item taken out of the Sniper while its price is asked for.
	local w = MageweaveWorld()
	Hit(w)
	Press(w)
	Check("forget: a quote is open for the watched item", w.Sniper.purchase and w.Sniper.purchase.state == "quote")
	w.Sniper:Forget(MAGEWEAVE)
	Check("forget: its quote is canceled and its hit gone", w.cancels == 1 and w.Sniper.purchase == nil and w.Sniper.hits[MAGEWEAVE] == nil)
	w.Sniper:Forget(MAGEWEAVE)
	Check("forget: again, nothing more", w.cancels == 1)
	w.Sniper:Stop()
end

do
	-- Buy at a vendor: the mark, and the crafting buy list without the item.
	local w = NewWorld()
	w.Sniper:SetList("crafting", {
		{ itemID = ORE, quantity = 10, maxUnit = 1500 }, { itemID = BAR, quantity = 4, maxUnit = 3500 }, { itemID = ORE, quantity = 2, maxUnit = 1600 },
	})
	Check("vendor: not marked yet", not w.M:IsVendorItem(ORE))
	local removed = w.M:SetVendorItem(ORE, true)
	Check("vendor: marked and saved", w.M:IsVendorItem(ORE) and w.store.vendorItems[ORE] == true)
	Check("vendor: every order of it left the buy list", removed == 2 and #w.Sniper.lists.crafting == 1 and w.Sniper.lists.crafting[1].itemID == BAR, removed)
	Check("vendor: taking it back removes nothing", w.M:SetVendorItem(ORE, false) == 0 and not w.M:IsVendorItem(ORE) and w.store.vendorItems[ORE] == nil)
	Check("vendor: a bad item ID is ignored", w.M:SetVendorItem("x", true) == 0 and w.store.vendorItems.x == nil)
	Check("vendor: nothing bought", #w.protected == 0)
end

do
	-- Who may take entries off: only clicks (a menu entry, the X, the button).
	local function Callers(name)
		local count, handler, ok = 0, nil, true
		for line in (AUCTION .. "\n"):gmatch("([^\n]*)\n") do
			handler = line:match(':SetScript%("(%w+)"') or line:match("menu:CreateButton") and "menu" or (line:match("^%s*function ") and line) or handler
			if line:find(name, 1, true) and not line:match("^%s*function ") then
				count = count + 1
				if not (handler == "OnClick" or handler == "menu" or (type(handler) == "string" and handler:find("function Sniper:Remove(", 1, true))
					or (type(handler) == "string" and handler:find("function M:RemoveBuyItem(", 1, true))) then ok = false end
			end
		end
		return count, ok
	end
	local count, ok = Callers("Sniper:RemoveOrder(")
	Check("static: RemoveOrder only from Remove and RemoveBuyItem", count >= 1 and ok, count)
	count, ok = Callers("Sniper:ClearLists(")
	Check("static: ClearLists only from its button", count == 1 and ok, count)
	count, ok = Callers("Sniper:Remove(")
	Check("static: Remove only from the X and the menu", count >= 2 and ok, count)
end

do
	-- Two crafting orders: the first done leaves with its line, the list
	-- stays; the last one done says what comes next.
	local w = NewWorld()
	w.commodity[ORE], w.commodity[BAR] = true, true
	w.commodityRows[ORE] = { Row(1200, 50) }
	w.commodityRows[BAR] = { Row(3000, 50) }
	local list = w.Sniper:SetList("crafting", {
		{ itemID = ORE, quantity = 10, maxUnit = 1500, name = "Iron Ore" },
		{ itemID = BAR, quantity = 4, maxUnit = 3500, name = "Iron Bar" },
	})
	local ore, bar = list[1], list[2]
	local function BuyNext()
		Press(w)
		w.Answer()
		w.Advance(0.6)
		Press(w)
		local purchase = w.Sniper.purchase
		w.Sniper:OnPriceUpdated(purchase.hit.unit, purchase.expected)
		Press(w)
		w.Sniper:OnPurchased(true)
		w.Advance(2.5)
	end
	BuyNext()
	Check("done: the ore leaves, the bars stay", ore.removed and #w.Sniper.lists.crafting == 1 and w.Sniper.lists.crafting[1] == bar)
	Check("done: its line", w.prints[#w.prints] == "Buy list: 10 × Iron Ore done.", w.prints[#w.prints])
	BuyNext()
	Check("done: the last one empties the list", w.Sniper.lists.crafting == nil and bar.bought == 4)
	Check("done: the next steps for Crafting Profit", w.prints[#w.prints]:find("get your materials from the bank", 1, true) ~= nil, w.prints[#w.prints])
	-- Half bought: stays on the list.
	w = NewWorld()
	w.commodity[ORE] = true
	w.commodityRows[ORE] = { Row(1200, 4) }
	list = w.Sniper:SetList("crafting", { { itemID = ORE, quantity = 10, maxUnit = 1500 } })
	Press(w)
	w.Answer()
	w.Advance(0.6)
	Press(w)
	w.Sniper:OnPriceUpdated(1200, 4800)
	Press(w)
	w.Sniper:OnPurchased(true)
	Check("done: a part bought stays on the list", #w.Sniper.lists.crafting == 1 and list[1].bought == 4 and not list[1].removed)
end

---------------------------------------------------------------------------
-- Typing an item's name: suggestions
---------------------------------------------------------------------------
do
	local text = Between(AUCTION, "-- Item suggest: begin", "-- Item suggest: end", "item suggest")
	local typing = Between(AUCTION, "-- Item suggest: begin", "local function CreateSniperEditor", "typing")
	local Sniper = {}
	local chunk = assert(loadstring("local Sniper = ...\n" .. text, "@EldoUI/Modules/Auction.lua (suggest)"))
	chunk(Sniper)
	local index = Sniper.NameIndex({
		{ id = 4306, name = "Seidenstoff", quality = 1 }, { id = 4305, name = "Seidenstoffballen", quality = 1 },
		{ id = 2996, name = "Leinenstoffballen", quality = 1 }, { id = 3577, name = "Goldbarren", quality = 2 },
		{ id = 7, name = "Feiner Seidenstoff", quality = 1 }, { id = 8, name = "Grüner Edelstein", quality = 2 },
		{ id = 9, name = "Großer Stein", quality = 1 }, { id = 4306, name = "Seidenstoff (doppelt)", quality = 1 },
	})
	local function Names(list)
		local out = {}
		for _, entry in ipairs(list) do out[#out + 1] = entry.name end
		return table.concat(out, ", ")
	end
	local got = Sniper.Suggest(index, "Seidenst")
	Check("suggest: names that start with it first", Names(got) == "Seidenstoff, Seidenstoffballen, Feiner Seidenstoff", Names(got))
	Check("suggest: upper and lower case alike", Names(Sniper.Suggest(index, "SEIDENST")) == Names(got))
	Check("suggest: umlauts alike (grun finds Grüner)", Names(Sniper.Suggest(index, "grun")) == "Grüner Edelstein", Names(Sniper.Suggest(index, "grun")))
	Check("suggest: ß as ss (gross finds Großer)", Names(Sniper.Suggest(index, "gross")) == "Großer Stein")
	Check("suggest: an umlaut typed finds it too", Names(Sniper.Suggest(index, "Grün")) == "Grüner Edelstein")
	Check("suggest: under 3 letters nothing", #Sniper.Suggest(index, "Se") == 0 and #Sniper.Suggest(index, "Gr") == 0)
	Check("suggest: 3 letters with an umlaut count as 3", #Sniper.Suggest(index, "grü") == 1)
	Check("suggest: an item once", #Sniper.Suggest(index, "seidenstoff (") == 0)
	Check("suggest: inside the name too", Names(Sniper.Suggest(index, "stoffballen")) == "Leinenstoffballen, Seidenstoffballen")
	local many = {}
	for i = 1, 40 do many[#many + 1] = { id = 1000 + i, name = ("Kupfer %02d"):format(i) } end
	Check("suggest: at most 12", #Sniper.Suggest(Sniper.NameIndex(many), "kupfer") == 12)
	Check("suggest: at most what is asked", #Sniper.Suggest(Sniper.NameIndex(many), "kupfer", 5) == 5)
	-- Cost of one key press: 20000 names, a 3-letter text (Lua 5.1 here, not the game).
	local big = {}
	for i = 1, 20000 do big[i] = { id = i, name = ("Gegenstand Nummer %05d"):format(i) } end
	local started = os.clock()
	local bigIndex = Sniper.NameIndex(big)
	local built = os.clock() - started
	started = os.clock()
	for _ = 1, 20 do Sniper.Suggest(bigIndex, "num") end
	local perKey = (os.clock() - started) / 20
	print(("suggest timing (offline estimate): index of 20000 names %.1f ms, one key %.2f ms"):format(built * 1000, perKey * 1000))
	Check("suggest: one key stays well under a frame (offline)", perKey < 0.016, perKey)
	-- No auction house request while typing.
	for _, call in ipairs({ "AH%.", "SearchItem", "SendBrowseQuery", "SendSearchQuery", "Scan%(" }) do
		Check("suggest: typing never calls " .. call, not typing:find(call), call)
	end
	Check("suggest: a pick opens the editor", typing:find("if entry then self:AddItem(entry.id) end", 1, true) ~= nil
		and AUCTION:find("self:Edit({ key = DBKeyFromLink(link, itemID), itemID = itemID, link = link })", 1, true) ~= nil)
	Check("suggest: Enter picks the marked one", AUCTION:find("Sniper:PickSuggestion(list.entries and list.entries[list.selected or 1])", 1, true) ~= nil)
	Check("suggest: the arrow keys move", AUCTION:find('if key == "UP" then Sniper:MoveSuggest(-1) elseif key == "DOWN" then Sniper:MoveSuggest(1) end', 1, true) ~= nil)
	Check("suggest: a drop on the box still adds", AUCTION:find('add:SetScript("OnReceiveDrag", function() Sniper:AddCursor() end)', 1, true) ~= nil)
end

---------------------------------------------------------------------------
-- Review findings (7897799): each scenario as it was reported
---------------------------------------------------------------------------
-- 1. A purchase already sent is counted, even after Stop, the window
-- closing or the module going off.
do
	local w = MageweaveWorld({ pct = 80, snipe = true, qty = 15 })
	Hit(w)
	w.Sniper:Step()
	w.Sniper:OnPriceUpdated(733, 11000)
	w.Sniper:Step()
	Check("sent 1: confirmed, on its way", #w.Calls("ConfirmCommoditiesPurchase") == 1)
	w.Sniper:Stop("Sniper stopped.")
	Check("sent 1: Stop counts what was sent at once", w.Sniper.spent == 11000 and w.Sniper.bought[MAGEWEAVE].qty == 15, w.Sniper.spent)
	Check("sent 1: Stop takes the hit away", w.Sniper.hits[MAGEWEAVE] == nil)
	w.Sniper:OnPurchased(true)
	Check("sent 1: the late answer does not count it twice", w.Sniper.spent == 11000 and w.Sniper.bought[MAGEWEAVE].qty == 15)
	w.Sniper.nextAt = 0
	w.Sniper:Start()
	w.Answer()
	w.Advance(0.6)
	w.Sniper:Step()
	Check("sent 1: the most units hold: no second 15", #w.Calls("StartCommoditiesPurchase") == 1, #w.Calls("StartCommoditiesPurchase"))
	w.Sniper:Stop()
end

do
	local w = NewWorld()
	w.M.db.snipeSessionGold = 5
	w.store.watch[SWORD] = { p = 40000, snipe = true }
	w.itemRows[SWORD] = { ItemRow(30000, 12) }
	w.Sniper:Start()
	w.Answer()
	w.Advance(0.6)
	w.Sniper:Step()
	Check("sent 2: the bid is sent", #w.Calls("PlaceBid") == 1)
	w.Sniper:Stop()
	w.Sniper:OnPurchased(false, 12)
	Check("sent 2: an item bought after Stop is counted", w.Sniper.spent == 30000, w.Sniper.spent)
	w.itemRows[SWORD] = { ItemRow(30000, 13) }
	w.Sniper:Start()
	w.Advance(5.5)
	w.Answer()
	w.Advance(0.6)
	w.Sniper:Step()
	Check("sent 2: no second bid past the session's gold", #w.Calls("PlaceBid") == 1, #w.Calls("PlaceBid"))
	w.Sniper:Stop()
end

do
	local w = NewWorld()
	local ORE = 2772
	w.commodity[ORE] = true
	w.commodityRows[ORE] = { Row(1200, 50) }
	local list = w.Sniper:SetList("crafting", { { itemID = ORE, quantity = 20, maxUnit = 1500 } })
	local order = list[1]
	Press(w)
	w.Answer()
	w.Advance(0.6)
	Press(w)
	w.Sniper:OnPriceUpdated(1200, 24000)
	Press(w)
	w.shown = false
	w.Sniper:OnClosed()
	Check("sent 3: the window closed right after the confirm: counted", order.bought == 20 and w.Sniper.spent == 24000, order.bought)
	w.Advance(31)
	Check("sent 3: no answer: it stays counted, the order is done", order.bought == 20 and w.Sniper.lists.crafting == nil)
	Check("sent 3: nothing searched or bought again", #w.Sniper:Targets() == 0)
end

do
	-- A purchase that fails clearly gives its money back.
	local w = NewWorld()
	w.store.watch[SWORD] = { p = 40000, snipe = true }
	w.itemRows[SWORD] = { ItemRow(30000, 12) }
	w.Sniper:Start()
	w.Answer()
	w.Advance(0.6)
	w.Sniper:Step()
	Check("sent 4: reserved while on its way", w.Sniper.spent == 30000)
	w.Sniper:OnPurchaseFailed(false, 1)
	Check("sent 4: a bid error gives it back", w.Sniper.spent == 0 and w.Sniper.purchase == nil, w.Sniper.spent)
	w.Sniper:Stop()
end

do
	-- A purchase that ran out (counted) gets a late failure after a second
	-- purchase was sent: the late answer is the first one's (in order).
	local w = MageweaveWorld()
	Hit(w)
	w.Sniper:Step()
	w.Sniper:OnPriceUpdated(733, 11000)
	w.Sniper:Step()
	Check("late: A sent", #w.Calls("ConfirmCommoditiesPurchase") == 1 and w.Sniper.spent == 11000)
	w.Advance(31)
	Check("late: A ran out, counted as bought", w.Sniper.spent == 11000 and w.Sniper.purchase == nil)
	w.commodityRows[MAGEWEAVE] = { Row(700, 10), Row(801, 100) }   -- B: 10 units for 7000
	for _ = 1, 20 do
		w.Advance(0.5)
		w.Answer()
		if w.Sniper.hits[MAGEWEAVE] then break end
	end
	w.Advance(0.6)
	w.Sniper:Step()
	w.Sniper:OnPriceUpdated(700, 7000)
	w.Sniper:Step()
	Check("late: B sent", #w.Calls("ConfirmCommoditiesPurchase") == 2 and w.Sniper.spent == 18000, w.Sniper.spent)
	w.Sniper:OnPurchaseFailed(true)    -- A's late failure
	Check("late: A's failure gives A back", w.Sniper.spent == 7000, w.Sniper.spent)
	w.Sniper:OnPurchased(true)         -- B's answer
	Check("late: B counted, the sum is B's", w.Sniper.spent == 7000 and w.Sniper.bought[MAGEWEAVE].qty == 10
		and #w.Sniper.sent == 0, w.Sniper.bought[MAGEWEAVE] and w.Sniper.bought[MAGEWEAVE].qty)
	Check("late: B in the mail, not A", #w.Sniper.inMail == 1 and w.Sniper.inMail[1].quantity == 10, #w.Sniper.inMail)
	-- A late success changes nothing; after 2 minutes no late answer is taken.
	w = MageweaveWorld()
	Hit(w)
	w.Sniper:Step()
	w.Sniper:OnPriceUpdated(733, 11000)
	w.Sniper:Step()
	w.Advance(31)
	w.Sniper:OnPurchased(true)
	Check("late: a late success leaves it counted once", w.Sniper.spent == 11000 and #w.Sniper.sent == 0 and #w.Sniper.inMail == 1)
	w = MageweaveWorld()
	Hit(w)
	w.Sniper:Step()
	w.Sniper:OnPriceUpdated(733, 11000)
	w.Sniper:Step()
	w.Advance(31 + 121)
	w.Sniper:OnPurchaseFailed(true)
	Check("late: after 2 minutes it is gone from the line", #w.Sniper.sent == 0 and w.Sniper.spent == 11000)
	w.Sniper:Stop()
end

-- 2. A price that is not the answer to the Sniper's quote is never taken.
do
	-- Quote 1 runs out; quote 2 waits a moment; a late answer to quote 1
	-- does not fit quote 2's units; the real one is above the limit.
	local w = MageweaveWorld({ pct = 80, snipe = true })
	w.commodityRows[MAGEWEAVE] = { Row(700, 15) }
	Hit(w)
	w.Sniper:Step()
	w.Advance(11)
	Check("quote 2: the first quote ran out and was canceled", w.Sniper.purchase == nil and w.cancels == 1)
	w.commodityRows[MAGEWEAVE] = { Row(800, 5) }
	w.Sniper.nextAt = 0
	w.Answer()
	w.Sniper:Start()
	w.Answer()
	w.Advance(0.6)
	w.Sniper:Step()
	local started = #w.Calls("StartCommoditiesPurchase")
	w.Advance(3)
	w.Sniper:Step()
	Check("quote 2: the second quote starts after a quiet moment", #w.Calls("StartCommoditiesPurchase") == started + (started == 1 and 1 or 0)
		and w.Sniper.purchase and w.Sniper.purchase.quantity == 5, #w.Calls("StartCommoditiesPurchase"))
	w.Sniper:OnPriceUpdated(700, 2100)
	Check("quote 2: a price for other units is not taken", w.Sniper.purchase and w.Sniper.purchase.state == "quote")
	w.Sniper:OnPriceUpdated(1200, 6000)
	Check("quote 2: the real price above the limit cancels", w.Sniper.purchase == nil and #w.Calls("ConfirmCommoditiesPurchase") == 0)
	w.Sniper:Stop()
end

do
	-- Within the quiet moment after a canceled quote, prices are not taken.
	local w = MageweaveWorld()
	Hit(w)
	w.Sniper:Step()
	w.Sniper:DropPurchase()
	w.Sniper:Step()
	Check("quiet: no new quote right after a cancel", #w.Calls("StartCommoditiesPurchase") == 1, #w.Calls("StartCommoditiesPurchase"))
	w.Sniper:Stop()
end

do
	-- Blizzard's own commodity purchase starts while the Sniper's quote is open.
	local w = MageweaveWorld()
	Hit(w)
	w.Sniper:Step()
	Check("foreign: the Sniper's quote is open", w.Sniper.purchase and w.Sniper.purchase.state == "quote")
	local cancels = w.cancels
	w.Sniper:OnQuoteStarted()
	Check("foreign: another quote drops the Sniper's (without canceling Blizzard's)", w.Sniper.purchase == nil and w.cancels == cancels)
	w.Sniper:OnPriceUpdated(700, 10500)
	w.Sniper:Step()
	Check("foreign: its price never leads to a confirm", #w.Calls("ConfirmCommoditiesPurchase") == 0)
	w.Sniper:Stop()
end

do
	-- A second price while waiting for the press is checked again.
	local w = MageweaveWorld()
	Hit(w)
	w.Sniper:Step()
	w.Sniper:OnPriceUpdated(733, 11000)
	Check("again: price checked", w.Sniper.purchase.state == "confirm")
	w.Sniper:OnPriceUpdated(900, 13500)
	Check("again: a higher price cancels", w.Sniper.purchase == nil and #w.Calls("ConfirmCommoditiesPurchase") == 0)
	w.Sniper:Stop()
end

-- 3. A pet's search takes only its own species.
do
	Check("pets: the same item key", SameItemKeyTest({ itemID = 82800, battlePetSpeciesID = 123 }, { itemID = 82800, battlePetSpeciesID = 123 }))
	Check("pets: another species is not the search's answer",
		not SameItemKeyTest({ itemID = 82800, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 123 }, { itemID = 82800, itemLevel = 25, battlePetSpeciesID = 456 }))
	Check("pets: an item's level counts only when searched for", SameItemKeyTest({ itemID = 2000, itemLevel = 0 }, { itemID = 2000, itemLevel = 20 })
		and not SameItemKeyTest({ itemID = 2000, itemLevel = 25 }, { itemID = 2000, itemLevel = 20 }))
	Check("pets: the event handler compares the whole key",
		Between(AUCTION, "ITEM_SEARCH_RESULTS_UPDATED = function(itemKey)", "OWNED_AUCTIONS_UPDATED", "event"):find("SameItemKey(itemSearch.itemKey, itemKey)", 1, true) ~= nil)
end

-- 4. A hit that changed with today's budgets is not bought by that press.
do
	local w = MageweaveWorld({ pct = 80, snipe = true, qty = 20 })
	w.commodityRows[MAGEWEAVE] = { Row(700, 50) }
	w.Sniper.bought[MAGEWEAVE] = { qty = 19, spend = 13300 }
	local hit = Hit(w)
	Check("changed: shown is 1 unit", hit and hit.quantity == 1)
	w.Sniper:ResetLimits()
	w.Sniper:Step()
	Check("changed: the press after Reset limits buys nothing", #w.Calls("StartCommoditiesPurchase") == 0)
	Check("changed: the hit shows 20 now, locked again", w.Sniper.hits[MAGEWEAVE].quantity == 20 and w.Sniper:NextAction() == "locked")
	Check("changed: and says so", w.status:find("changed", 1, true) ~= nil, w.status)
	w.Advance(0.6)
	w.Sniper:Step()
	local start = w.Calls("StartCommoditiesPurchase")[1]
	Check("changed: the next press asks for the 20 shown", start and start.args[2] == 20)
	w.Sniper:Stop()
end

-- 5. Only an error about the bid ends an item purchase on its way.
do
	local w = NewWorld()
	w.store.watch[SWORD] = { p = 40000, snipe = true }
	w.itemRows[SWORD] = { ItemRow(30000, 12) }
	w.Sniper:Start()
	w.Answer()
	w.Advance(0.6)
	w.Sniper:Step()
	w.Sniper:OnPurchaseFailed(false, 12)   -- NotEnoughItems: a post's error, not the bid's
	Check("error: another error leaves the purchase on its way", w.Sniper.purchase and w.Sniper.purchase.state == "buying" and w.Sniper.spent == 30000)
	w.Sniper:OnPurchaseFailed(false, nil)
	Check("error: an error without a code too", w.Sniper.purchase ~= nil)
	w.Advance(31)
	Check("error: no answer counts as spent", w.Sniper.spent == 30000 and w.Sniper.purchase == nil)
	w.Sniper:Stop()
end

-- 5b. The codes by name from the game's Enum.AuctionHouseError (numbers only
-- without it); SelfFound is a bid error.
do
	local function Fails(code, enum)
		local w = NewWorld()
		w.env.Enum = enum
		w.store.watch[SWORD] = { p = 40000, snipe = true }
		w.itemRows[SWORD] = { ItemRow(30000, 12) }
		w.Sniper:Start()
		w.Answer()
		w.Advance(0.6)
		w.Sniper:Step()
		w.Sniper:OnPurchaseFailed(false, code)
		local failed = w.Sniper.purchase == nil and w.Sniper.spent == 0
		w.Sniper:Stop()
		return failed
	end
	Check("codes: SelfFound (27) without the enum", Fails(27, nil))
	Check("codes: HigherBid by the enum's value", Fails(41, { AuctionHouseError = { HigherBid = 41 } }))
	Check("codes: the fallback number does not count beside the enum", not Fails(1, { AuctionHouseError = { HigherBid = 41 } }))
	Check("codes: a name the enum lacks is no bid error", not Fails(27, { AuctionHouseError = { HigherBid = 1 } }))
end

-- 6. Items: the buyout of an auction is per item; a stack is not bought,
-- and posting again gives the price per item.
do
	local w = NewWorld()
	local stack = w.Sniper.Evaluate({ key = SWORD, itemID = SWORD, commodity = false },
		{ { price = 10000, quantity = 5, auctionID = 21 }, { price = 30000, quantity = 1, auctionID = 22 } }, 40000, nil, 1000 * GOLD)
	Check("stack: a stack of 5 is left out, the single one is the hit", stack and stack.auctionID == 22 and stack.total == 30000 and stack.unit == 30000)
	Check("stack: only stacks: no hit", w.Sniper.Evaluate({ key = SWORD, itemID = SWORD, commodity = false },
		{ { price = 10000, quantity = 5, auctionID = 21 } }, 40000, nil, 1000 * GOLD) == nil)
	Check("stack: posting again gives PostItem the price per item",
		AUCTION:find("pcall(AH.PostItem, state.location, state.duration, state.quantity, nil, state.unit)", 1, true) ~= nil
		and not AUCTION:find("local buyout = state.unit * state.quantity", 1, true))
end

-- 7. A new list never reuses an old order's ID.
do
	local w = NewWorld()
	local ORE = 2772
	w.commodity[ORE] = true
	w.commodityRows[ORE] = { Row(1200, 50) }
	local old = w.Sniper:SetList("crafting", { { itemID = ORE, quantity = 10, maxUnit = 1500 } })[1]
	Press(w)
	w.Answer()
	w.Advance(0.6)
	Press(w)
	w.Sniper:OnPriceUpdated(1200, 12000)
	Press(w)
	local new = w.Sniper:SetList("crafting", { { itemID = ORE, quantity = 4, maxUnit = 1500 } })[1]
	Check("ids: the new order has its own ID", new.id ~= old.id, new.id)
	w.Sniper:OnPurchased(true)
	Check("ids: the old purchase is the old order's", old.bought == 10 and new.bought == 0, new.bought)
end

do
	-- Posting again after a purchase: a commodity row with units of yours
	-- still holds other sellers' units (stock before the purchase).
	local w = MageweaveWorld()
	local purchase = { commodity = true, quantity = 5, itemID = MAGEWEAVE, key = MAGEWEAVE, hit = { rows = {
		{ price = 700, quantity = 5 },                            -- bought
		{ price = 720, quantity = 10, own = true, owned = 4 },    -- 6 of others with 4 of yours
		{ price = 800, quantity = 20 },
	} } }
	Check("relist: others' units in a row with yours undercut", w.Sniper.RelistPrice(purchase) == 719, w.Sniper.RelistPrice(purchase))
	purchase.hit.rows[2].owned = 10
	Check("relist: a row all yours does not", w.Sniper.RelistPrice(purchase) == 799, w.Sniper.RelistPrice(purchase))
	-- An item auction's buyout is per item: a stack of 5 at 900 each.
	local item = { commodity = false, quantity = 1, auctionID = 1, itemID = MAGEWEAVE, key = MAGEWEAVE, hit = { rows = {
		{ price = 850, quantity = 1, auctionID = 1 }, { price = 900, quantity = 5, auctionID = 2 } } } }
	Check("relist: an item stack's buyout per item", w.Sniper.RelistPrice(item) == 899, w.Sniper.RelistPrice(item))
end

-- A buy list with a scope (the AH Comparison's) holds only at its auction
-- house in its visit: elsewhere it is neither searched nor bought.
do
	local w = NewWorld()
	local ORE = 2772
	w.commodity[ORE] = true
	w.commodityRows[ORE] = { Row(1200, 8) }
	local list = w.Sniper:SetList("arbitrage", { { itemID = ORE, quantity = 8, maxUnit = 1500 } },
		{ market = "Realm - Horde", visit = 1 })
	local order = list[1]
	Check("scope: searched at its house in its visit", #w.Sniper:Targets() == 1 and w.Sniper:Limits({ order = order }) == 1500)
	w.visit = 2
	Check("scope: not in another visit", #w.Sniper:Targets() == 0 and w.Sniper:Limits({ order = order }) == nil)
	w.visit = 1
	w.env.RealmKey = function() return "Realm - Neutral" end
	Check("scope: not at another house", #w.Sniper:Targets() == 0 and w.Sniper:Limits({ order = order }) == nil)
	w.env.RealmKey = function() return "Realm - Horde" end
	-- A hit found before, then the visit changed: a press buys nothing.
	Press(w)
	w.Answer()
	w.Advance(0.6)
	w.visit = 3
	local calls = Press(w)
	Check("scope: a press elsewhere buys nothing", calls == 0 and #w.Calls("StartCommoditiesPurchase") == 0)
	-- A list without a scope holds everywhere, as before.
	local plain = w.Sniper:SetList("crafting", { { itemID = ORE, quantity = 8, maxUnit = 1500 } })
	Check("scope: a list without one holds everywhere", w.Sniper:Limits({ order = plain[1] }) == 1500)
end

-- A full scan waits for its answer: no new quote or bid meanwhile.
do
	local w = MageweaveWorld()
	local hit = Hit(w)
	Check("scan: a hit to buy", hit ~= nil)
	w.M.FullScanPending = function() return true end
	w.Sniper:Press()
	Check("scan: no quote while a full scan waits for its answer", #w.Calls("StartCommoditiesPurchase") == 0
		and w.status:find("Full scan under way", 1, true) ~= nil, w.status)
	w.M.FullScanPending = function() return false end
	w.Sniper:Press()
	Check("scan: after it, the press asks the price", #w.Calls("StartCommoditiesPurchase") == 1)
end

-- Server data (EldoUI_MarketData) set the search order: items the server's
-- last scan lists at or under their limit come first, the others get one
-- search in Sniper.COLD_EVERY, never none. Without server data the plain
-- round stays. Searching is all they change: no press, no purchase.
do
	local ORE2, CLOTH2 = 2772, 2589
	local function OrderWorld(server)
		local w = NewWorld()
		w.usual[ORE2], w.usual[CLOTH2] = 1000, 1000
		w.commodity[ORE2], w.commodity[CLOTH2] = true, true
		w.store.watch[MAGEWEAVE] = { pct = 80, snipe = true }   -- limit 800
		w.store.watch[SWORD] = { pct = 80, snipe = true }       -- limit 40000
		w.store.watch[ORE2] = { pct = 80, snipe = true }        -- limit 800
		w.store.watch[CLOTH2] = { pct = 80, snipe = true }      -- limit 800
		if server then
			w.M.ServerHouse = function() return true end
			w.M.ServerLowest = function(key) return server[key], true end
		end
		return w
	end
	local function Order(w, count)
		w.Sniper:Start()
		for _ = 2, count do
			w.Answer()
			w.Advance(5)
		end
		w.Answer()
		local list = {}
		for _, search in ipairs(w.searches) do list[#list + 1] = search.itemID end
		return list
	end
	-- Mageweave at 700 and the sword at 30000 lie under their limits; the
	-- ore at 900 lies above, the cloth wasn't listed.
	local w = OrderWorld({ [MAGEWEAVE] = 700, [SWORD] = 30000, [ORE2] = 900 })
	local order = Order(w, 12)
	local hot, cold = 0, 0
	for index, id in ipairs(order) do
		if id == MAGEWEAVE or id == SWORD then hot = hot + 1 else cold = cold + 1 end
		if index % 4 ~= 0 then Check("server order: search " .. index .. " is a hot item", id == MAGEWEAVE or id == SWORD, id) end
	end
	Check("server order: 12 searches", #order == 12, #order)
	Check("server order: 9 hot, 3 others", hot == 9 and cold == 3, hot .. "/" .. cold)
	local seenOre, seenCloth = false, false
	for _, id in ipairs(order) do
		if id == ORE2 then seenOre = true elseif id == CLOTH2 then seenCloth = true end
	end
	Check("server order: the others are searched too", seenOre and seenCloth)
	Check("server order: nothing bought", #w.protected == 0)
	-- Only items above their limits: every search goes to them, round the list.
	w = OrderWorld({ [MAGEWEAVE] = 5000, [SWORD] = 90000, [ORE2] = 900 })
	order = Order(w, 8)
	local counts = {}
	for _, id in ipairs(order) do counts[id] = (counts[id] or 0) + 1 end
	Check("server order: no hot item, all take turns", counts[MAGEWEAVE] == 2 and counts[SWORD] == 2 and counts[ORE2] == 2 and counts[CLOTH2] == 2)
	-- Without server data: the plain round, each item in turn.
	w = OrderWorld(nil)
	order = Order(w, 8)
	counts = {}
	for _, id in ipairs(order) do counts[id] = (counts[id] or 0) + 1 end
	Check("server order: without server data the plain round", counts[MAGEWEAVE] == 2 and counts[SWORD] == 2 and counts[ORE2] == 2
		and counts[CLOTH2] == 2 and order[1] ~= order[2])
	-- A search the server put first still buys only after a press.
	w = OrderWorld({ [MAGEWEAVE] = 700 })
	w.commodityRows[MAGEWEAVE] = { Row(700, 10) }
	w.Sniper:Start()
	w.Answer()
	w.Advance(2)
	Check("server order: a hit waits for a press", w.Sniper.hits[MAGEWEAVE] ~= nil and #w.protected == 0)
end

-- A click on a server bargain (Sniper:BargainClick). Left: on the Sniper
-- and one search, only when the throttle allows and no purchase step is
-- open. Right: the limit editor only. Never a purchase.
do
	local function BargainWorld()
		local w = NewWorld()
		w.edits = {}
		function w.Sniper.Edit(_, row) w.edits[#w.edits + 1] = row end
		return w
	end
	local entry = { key = MAGEWEAVE, itemID = MAGEWEAVE }
	-- Left click, throttle ready: on the Sniper with the starting limit, searched once.
	local w = BargainWorld()
	w.Sniper:BargainClick(entry, "LeftButton")
	local rule = w.store.watch[MAGEWEAVE]
	Check("bargain: on the Sniper at the starting limit", type(rule) == "table" and rule.pct == 80 and rule.snipe == true)
	Check("bargain: searched once", #w.searches == 1 and w.searches[1].itemID == MAGEWEAVE, #w.searches)
	Check("bargain: no purchase", #w.protected == 0)
	-- The answer shows a hit; still no purchase without a press.
	w.commodityRows[MAGEWEAVE] = { Row(700, 10) }
	w.Answer()
	w.Advance(1)
	Check("bargain: the search's hit waits for a press", w.Sniper.hits[MAGEWEAVE] ~= nil and #w.protected == 0)
	-- A second click right after: the throttle (2 s) stops the search, the item stays.
	w.Sniper:BargainClick(entry, "LeftButton")
	Check("bargain: no search inside the throttle", #w.searches == 1, #w.searches)
	-- The game's throttle not ready: on the Sniper, no search.
	w = BargainWorld()
	w.ready = false
	w.Sniper:BargainClick(entry, "LeftButton")
	Check("bargain: throttle not ready, no search", #w.searches == 0 and w.store.watch[MAGEWEAVE] ~= nil, #w.searches)
	-- An item already watched keeps its own limit; Snipe goes on.
	w = BargainWorld()
	w.store.watch[MAGEWEAVE] = 650
	w.Sniper:BargainClick(entry, "LeftButton")
	rule = w.store.watch[MAGEWEAVE]
	Check("bargain: a watched item keeps its limit", type(rule) == "table" and rule.p == 650 and rule.snipe == true and rule.pct == nil)
	-- Right click: the editor, nothing else.
	w = BargainWorld()
	w.Sniper:BargainClick(entry, "RightButton")
	Check("bargain: right click opens the editor", #w.edits == 1 and w.edits[1].key == MAGEWEAVE)
	Check("bargain: right click changes and searches nothing", w.store.watch[MAGEWEAVE] == nil and #w.searches == 0 and #w.protected == 0)
	-- A purchase step open (a commodity's price asked for): the click only adds.
	w = MageweaveWorld()
	w.edits = {}
	function w.Sniper.Edit(_, row) w.edits[#w.edits + 1] = row end
	Hit(w)
	w.Sniper:Press()
	Check("bargain: a price check is open", w.Sniper.purchase ~= nil and #w.Calls("StartCommoditiesPurchase") == 1)
	w.Advance(3)
	local searches = #w.searches
	w.usual[SWORD] = 50000
	w.Sniper:BargainClick({ key = SWORD, itemID = SWORD }, "LeftButton")
	Check("bargain: no search while a purchase step is open", #w.searches == searches and w.store.watch[SWORD] ~= nil, #w.searches - searches)
	Check("bargain: the open purchase is untouched", w.Sniper.purchase ~= nil and #w.Calls("ConfirmCommoditiesPurchase") == 0
		and #w.Calls("PlaceBid") == 0)
	-- Static: the click path reaches no purchase or post.
	local click = Between(AUCTION, "function Sniper:TakeBargain(", "-- Sniper core: end", "bargain click")
	for _, call in ipairs({ "Step", "Buy", "Confirm", "Post", "PlaceBid", "Commodit" }) do
		Check("bargain: the click never calls " .. call, not click:find(call .. "(", 1, true) and not click:find(":" .. call, 1, true), call)
	end
end

print(("Auction sniper: %d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
