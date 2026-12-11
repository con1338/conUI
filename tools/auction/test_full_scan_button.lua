-- Offline test for the full scan button of the Shopping List, Sniper and
-- AH Comparison tabs (EldoUI/Modules/Auction.lua). Run from the repository
-- root:
--   lua5.1 tools/auction/test_full_scan_button.lua
-- The real code is cut out between fixed markers: the throttle and the item
-- price search ("local waiter, poll" up to the panel), the full scan with
-- its shared button ("-- Full scan: one click" up to the Shopping List) and
-- Sniper:PurchaseOpen. The auction house is a model: ReplicateItems is
-- recorded, its answer comes when the test says so.
-- Checked:
--   * every tab's button is the shared one; one click is one M:FullScan,
--     nothing asks for a scan by itself
--   * the label shows the minutes left of the 15-minute lock and follows
--     them while the window is open; a click in the lock asks for nothing
--   * the buttons are grey while a scan is asked for or read
--   * no full scan while a Sniper purchase step is open (also when it opens
--     while the scan waits for the throttle), with the reason
--   * the Sniper (and the profit checks) wait while a scan is asked for or read
--   * the tooltip says it is not the Sniper's scan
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
local SEARCH = Between(AUCTION, "local waiter, poll", "-- Panel on top of Blizzard's auction window", "search")
local SCAN = Between(AUCTION, "-- Full scan: one click", "---------------------------------------------------------------------------\n-- Shopping\n", "full scan")
local OPEN = Between(AUCTION, "function Sniper:PurchaseOpen()", "-- Start (a click)", "purchase open")
local LOAD_MORE = Between(AUCTION, "function Shopping:LoadMore()", "\nend\n", "load more") .. "\nend\n"
local QUERY = Between(AUCTION, "function Cancelling:Query()", "\nend\n", "query") .. "\nend\n"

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
-- Static checks
---------------------------------------------------------------------------
do
	local function Create(page)
		return Between(AUCTION, "function " .. page .. ":Create(frame)", "\nend\n", page .. ":Create")
	end
	Check("static: the Shopping List's button is the shared one", Create("Shopping"):find("M:FullScanButton(frame", 1, true) ~= nil)
	Check("static: the Sniper tab has the shared button", Between(AUCTION, "function Sniper:Create(frame)", "self.targets = CreateListView",
		"Sniper:Create"):find("M:FullScanButton(frame", 1, true) ~= nil)
	Check("static: the AH Comparison's button is the shared one", Between(AUCTION, "function Compare:Create(frame)", "self.viewButtons = {}",
		"Compare:Create"):find("M:FullScanButton(frame", 1, true) ~= nil)
	local calls, onClick = 0, 0
	for line in AUCTION:gmatch("[^\n]+") do
		if line:find("M:FullScan()", 1, true) and not line:find("function M:FullScan()", 1, true) then
			calls = calls + 1
			if line:find(':SetScript("OnClick", function() M:FullScan() end)', 1, true) then onClick = onClick + 1 end
		end
	end
	Check("static: M:FullScan() only from the button's click", calls == 1 and onClick == 1, calls)
	Check("static: the Sniper waits for a full scan", Between(AUCTION, "local function SearchBusy()", "\nend\n", "busy"):find(
		"M:FullScanBusy()", 1, true) ~= nil)
	Check("static: the Sniper's tick waits for SearchBusy", Between(AUCTION, "function Sniper:Tick()", "function Sniper:Search(",
		"tick"):find("SearchBusy()", 1, true) ~= nil)
	Check("static: Load more is the button's click", AUCTION:find('more:SetScript("OnClick", function() Shopping:LoadMore() end)', 1, true) ~= nil)
	Check("static: the page switch updates the buttons", Between(AUCTION, "function M:ShowPage(name)", "function M:HidePanel(",
		"show page"):find("self:UpdateScanButton()", 1, true) ~= nil)
end

---------------------------------------------------------------------------
-- The model
---------------------------------------------------------------------------
local MARKET = "Realm - Horde"

local function NewWorld()
	local w = { now = 0, clock = 1700000000, timers = {}, replicate = 0, ready = true, statuses = {}, listings = {}, shown = true,
		buttons = {}, tooltip = {} }
	local function Timer(seconds, fn, repeating)
		local timer = { at = w.now + seconds, every = repeating and seconds, fn = fn }
		function timer.Cancel(self) self.cancelled = true end
		w.timers[#w.timers + 1] = timer
		return timer
	end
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
	function w.Tickers()
		local n = 0
		for _, timer in ipairs(w.timers) do if timer.every and not timer.cancelled then n = n + 1 end end
		return n
	end
	local AH = {
		IsThrottledMessageSystemReady = function() return w.ready end,
		ReplicateItems = function() w.replicate = w.replicate + 1 end,
		GetNumReplicateItems = function() return #w.listings end,
		GetReplicateItemInfo = function(index)
			local l = w.listings[index + 1]
			return "Item", 1, l.count, 1, true, 1, nil, 0, 0, l.buyout, 0, nil, nil, l.owner, nil, nil, l.itemID
		end,
	}
	local function Button(_, label, width)
		local button = { text = label, width = width, enabled = true, scripts = {}, hooks = {} }
		function button.SetText(self, text) self.text = text end
		function button.GetText(self) return self.text end
		function button.SetEnabled(self, on) self.enabled = on and true or false end
		function button.SetScript(self, kind, fn) self.scripts[kind] = fn end
		function button.HookScript(self, kind, fn) self.hooks[kind] = fn end
		function button.Click(self) self.scripts.OnClick(self) end
		w.buttons[#w.buttons + 1] = button
		return button
	end
	local GameTooltip = {
		SetOwner = function() w.tooltip = {} end,
		AddLine = function(_, text) w.tooltip[#w.tooltip + 1] = text end,
		Show = function() end,
	}
	local M = { current = "Sniper" }
	-- Without server prices the read-only view is the saved prices.
	M.Server = { View = function() return {} end }
	function M.SetStatus(_, text) w.status = text; w.statuses[#w.statuses + 1] = text end
	w.M = M
	local Sniper = { sent = {} }
	w.Sniper = Sniper
	w.store = {}
	local Deals = {
		Whole = function(value, lowest)
			return type(value) == "number" and value >= lowest and value < math.huge and math.floor(value) == value
		end,
		NewResults = function() return { rows = {} } end,
		FinishResults = function() w.finished = (w.finished or 0) + 1 end,
		WatchTargets = function() return {} end,
		Usual = function() return nil end,
	}
	local env = setmetatable({
		M = M, Sniper = Sniper, Compare = { DepthKeys = function() return nil end, OnScanDepth = function() end }, Deals = Deals,
		AH = AH, Button = Button, GameTooltip = GameTooltip, GameTooltip_Hide = function() end,
		Kit = { TEXT = { 1, 1, 1 } },
		E = { Plain = function(v) return v end, PlainCall = function(fn, ...) if type(fn) == "function" then return (fn(...)) end end,
			TokenColor = function() return 1, 1, 1 end },
		L = setmetatable({}, { __index = function(_, key) return key end }),
		C_Timer = { After = function(seconds, fn) Timer(seconds, fn, false) end, NewTicker = function(seconds, fn) return Timer(seconds, fn, true) end },
		AuctionHouseFrame = { IsShown = function() return w.shown end },
		AHReady = function() return w.ready end,
		Call = function(fn, ...) if type(fn) ~= "function" then return false end return pcall(fn, ...) end,
		Get = function(fn, ...) if type(fn) == "function" then return fn(...) end end,
		Store = function() return w.store end,
		RealmKey = function() return MARKET end,
		PriceDB = function() return {} end,
		QueueBatch = function(batch, _, units) w.saved, w.units = batch, units end,
		DBKeyFromLink = function(_, itemID) return itemID end,
		Abbreviate = function(n) return tostring(n) end,
		UnitName = function() return "Me" end,
		floor = math.floor, max = math.max, min = math.min,
		time = function() return w.clock + math.floor(w.now) end,
		wipe = function(t) for key in pairs(t) do t[key] = nil end return t end,
		GetTime = function() return w.now end,
	}, { __index = _G })
	local chunk = assert(loadstring(SEARCH .. "\n" .. SCAN .. "\nreturn { Busy = function() return SearchBusy() end, WhenReady = WhenReady }",
		"@EldoUI/Modules/Auction.lua (full scan)"))
	setfenv(chunk, env)
	w.api = chunk()
	local open = assert(loadstring("local Sniper = ...\n" .. OPEN, "@EldoUI/Modules/Auction.lua (purchase open)"))
	open(Sniper)
	return w
end

-- The answer to the scan: REPLICATE_ITEM_LIST_UPDATE, then the reading.
local function Answer(w)
	w.M:OnReplicateList()
	for _ = 1, 20 do w.Advance(0.01) end
end

do
	local w = NewWorld()
	local M = w.M
	local shop, sniper, compare = M:FullScanButton({}, 130), M:FullScanButton({}, 130), M:FullScanButton({}, 130)
	Check("label: \"Full scan\" to start, on every tab", shop.text == "Full scan" and sniper.text == "Full scan" and compare.text == "Full scan",
		sniper.text)
	w.Advance(120)
	Check("click: nothing asks for a scan by itself", w.replicate == 0)
	-- The tooltip: not the Sniper's scan.
	sniper.hooks.OnEnter(sniper)
	local notSniper = false
	for _, line in ipairs(w.tooltip) do if line:find("Not the Sniper's scan", 1, true) then notSniper = true end end
	Check("tooltip: not the Sniper's scan", notSniper)

	-- One click on the Sniper tab's button: one request.
	sniper:Click()
	Check("click: one request", w.replicate == 1, w.replicate)
	Check("busy: grey while asked for", not shop.enabled and not sniper.enabled and not compare.enabled)
	Check("busy: the Sniper waits while the scan is asked for", w.api.Busy())
	Check("lock: the label shows 15 min at once", sniper.text == "Full scan (15 min)", sniper.text)
	-- 1200 listings: read 500 a frame.
	for index = 1, 1200 do w.listings[index] = { itemID = 2772 + index % 7, buyout = 1000 + index, count = 1 + index % 3 } end
	M:OnReplicateList()
	Check("busy: the Sniper waits while the scan is read", w.api.Busy())
	for _ = 1, 20 do w.Advance(0.01) end
	Check("busy: done, nothing waits", not w.api.Busy())
	Check("busy: the buttons come back", shop.enabled and sniper.enabled and compare.enabled)
	Check("status: on the Sniper tab, its limits follow the usual prices", w.status:find("Sniper's percent limits", 1, true) ~= nil, w.status)
	-- The lock: a click asks for nothing, the minutes follow.
	sniper:Click()
	Check("lock: a click in the lock asks for nothing", w.replicate == 1 and w.status:find("possible again", 1, true) ~= nil, w.status)
	Check("lock: a ticker follows the minutes while the window is open", w.Tickers() == 1, w.Tickers())
	local function Minutes() return 15 * 60 - (w.clock + math.floor(w.now) - w.store.fullScan[MARKET]) end
	w.Advance(10 * 60)
	Check("lock: 5 minutes left, the ticker updated the label", Minutes() == 300 and sniper.text == "Full scan (5 min)", sniper.text)
	w.Advance(5 * 60 + 20)
	Check("lock: over, the label is plain again", sniper.text == "Full scan" and shop.text == "Full scan", sniper.text)
	Check("lock: the ticker stops", w.Tickers() == 0, w.Tickers())
	sniper.hooks.OnEnter(sniper)
	Check("tooltip: no lock line after the lock", (function()
		for _, line in ipairs(w.tooltip) do if line:find("Possible again", 1, true) then return false end end
		return true
	end)())

	-- A Sniper purchase step open: no scan, with the reason.
	w.Sniper.purchase = { state = "confirm" }
	compare:Click()
	Check("purchase: no scan while a price waits for its confirmation", w.replicate == 1 and w.status:find("Sniper purchase", 1, true) ~= nil,
		w.status)
	-- Also while the game is busy: refused at once, nothing waits.
	w.ready = false
	compare:Click()
	Check("purchase: refused at the click, nothing left waiting", not w.api.Busy() and compare.enabled, w.status)
	w.ready = true
	w.Sniper.purchase = nil
	w.Sniper.sent = { { state = "buying" } }
	shop:Click()
	Check("purchase: no scan while a purchase waits for its answer", w.replicate == 1)
	w.Sniper.sent = { { state = "buying", expired = true } }
	Check("purchase: a purchase that ran out no longer counts", not w.Sniper:PurchaseOpen())
	w.Sniper.sent = {}
	-- A purchase that opens while the scan waits for the throttle.
	w.ready = false
	shop:Click()
	Check("throttle: the scan waits for the game", w.replicate == 1 and w.api.Busy())
	w.Sniper.purchase = { state = "quote" }
	w.ready = true
	w.Advance(1)
	Check("purchase: opened meanwhile: no request", w.replicate == 1 and w.status:find("Sniper purchase", 1, true) ~= nil, w.status)
	Check("purchase: the buttons come back", shop.enabled and not w.api.Busy())
	w.Sniper.purchase = nil
	shop:Click()
	Check("click: after the purchase a click asks again", w.replicate == 2, w.replicate)
	Answer(w)
	-- The window closed: no ticker.
	w.shown = false
	M:UpdateScanButton()
	Check("closed: no ticker while the window is closed", w.Tickers() == 0)
end

-- Another click while the scan waits for the throttle (Quick Sell, a
-- Shopping search): neither is dropped, both go in the order of the clicks,
-- one per ready signal.
do
	local w = NewWorld()
	local button = w.M:FullScanButton({}, 130)
	w.ready = false
	button:Click()
	local other = 0
	w.api.WhenReady(function() other = other + 1 end)
	w.ready = true
	w.Advance(0.5)
	Check("queue: the scan, clicked first, goes first", w.replicate == 1 and other == 0, other)
	w.Advance(0.5)
	Check("queue: the other request is not dropped", other == 1)
	Answer(w)
	Check("queue: done, nothing waits", not w.api.Busy() and button.enabled)
end

-- The deadline counts from the click: a scan that never gets sent (the
-- auction house stays busy) ends, so the Sniper and the buttons go on.
do
	local w = NewWorld()
	local button = w.M:FullScanButton({}, 130)
	w.ready = false
	button:Click()
	w.Advance(119)
	Check("deadline: still waiting before it", w.api.Busy() and not button.enabled)
	w.Advance(2)
	Check("deadline: ended after 120 s from the click", not w.api.Busy() and button.enabled and w.replicate == 0, w.status)
	Check("deadline: the reason", w.status:find("could not be sent", 1, true) ~= nil, w.status)
	-- The game turns ready later: the old request sends nothing.
	w.ready = true
	w.Advance(1)
	Check("deadline: the old request sends nothing later", w.replicate == 0)
	-- Sent, no answer: also 120 s from the click.
	button:Click()
	Check("deadline: a new click sends", w.replicate == 1 and w.M:FullScanPending())
	w.Advance(121)
	Check("deadline: no answer, ended", not w.api.Busy() and not w.M:FullScanPending() and w.status:find("got no answer", 1, true) ~= nil, w.status)
end

-- The competition a scan saves: other sellers' units, your own left out.
do
	local w = NewWorld()
	w.M:FullScanButton({}, 130):Click()
	w.listings = { { itemID = 2772, buyout = 1000, count = 2 }, { itemID = 2772, buyout = 900, count = 3, owner = "Me" },
		{ itemID = 2775, buyout = 50, count = 1 } }
	Answer(w)
	Check("units: others' units only", w.units and w.units[2772] == 2 and w.units[2775] == 1, w.units and w.units[2772])
	Check("units: the lowest price still counts every listing", w.saved[2772] == 300, w.saved[2772])
end

do
	local w = NewWorld()
	Check("purchase: none open", not w.Sniper:PurchaseOpen())
	w.Sniper.purchase = { state = "quote" }
	Check("purchase: a quote is open", w.Sniper:PurchaseOpen())
end

-- The queue runs every waiting request: one made pointless by a newer
-- click sends nothing (Load more after a new search), and a refresh of
-- your auctions that already waits stands for the second click.
do
	local w = NewWorld()
	local more, queries = 0, 0
	local shop = { single = true, searching = false, last = { term = "ore" } }
	local owned = {}
	local chunk = assert(loadstring("local WhenReady = ...\n" .. LOAD_MORE .. QUERY, "@EldoUI/Modules/Auction.lua (queue users)"))
	local Shopping, Cancelling = {}, {}
	w.M.Visit = function() return w.visit or 1 end
	setfenv(chunk, setmetatable({ Shopping = Shopping, Cancelling = Cancelling, shop = shop, owned = owned, M = w.M,
		AH = { RequestMoreBrowseResults = function() more = more + 1; return true end,
			QueryOwnedAuctions = function() queries = queries + 1; return true end },
		Call = function(fn, ...) return pcall(fn, ...) end, PriceSorts = function() return {} end,
		L = setmetatable({}, { __index = function(_, key) return key end }) }, { __index = _G }))
	chunk(w.api.WhenReady)
	-- Load more, then a new search before the throttle is ready.
	w.ready = false
	Shopping:LoadMore()
	shop.last = { term = "copper" }
	w.ready = true
	w.Advance(2)
	Check("queue: Load more of the old search sends nothing after a new search", more == 0 and shop.current == nil)
	w.ready = false
	Shopping:LoadMore()
	w.ready = true
	w.Advance(1)
	Check("queue: Load more of the search shown loads", more == 1 and shop.current == shop.last)
	w.ready = false
	Shopping:LoadMore()
	shop.searching = true
	w.ready = true
	w.Advance(1)
	Check("queue: Load more waits out a search that started", more == 1)
	-- Two refreshes while the throttle waits: one query.
	w.ready = false
	Cancelling:Query()
	Cancelling:Query()
	w.ready = true
	w.Advance(2)
	Check("queue: two refreshes, one query", queries == 1, queries)
	Cancelling:Query()
	Check("queue: a later refresh asks again", queries == 2, queries)
	-- A query left waiting when the visit ended sends nothing, and the next visit asks.
	w.ready = false
	Cancelling:Query()
	w.visit = 2
	Cancelling:Query()
	w.ready = true
	w.Advance(2)
	Check("queue: the old visit's query sends nothing, the new one asks", queries == 3, queries)
end

print(("Full scan button: %d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
