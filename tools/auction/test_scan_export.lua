-- Offline test for the website export of full scans (EldoUI/Modules/Auction.lua,
-- section "Website export"). Run from the repository root:
--   lua5.1 tools/auction/test_scan_export.lua
-- The real code is cut out between fixed markers, as in
-- test_full_scan_button.lua: the throttle and the item price search, and the
-- full scan with its export ("-- Full scan: one click" up to the Shopping
-- List). The auction house is a model; its answer is read in steps.
-- Checked:
--   * the switch is off by default, and off keeps nothing and asks for no reload
--   * on, a whole scan keeps one JSON text per house in EldoUIAuctionExport:
--     every item once, sorted, with its name, quality, lowest unit buyout,
--     units and listings (yours count too), a newer scan of the same house
--     replaces it, another house gets its own
--   * the text is valid JSON (quotes, backslashes and control characters in
--     names escaped, no raw line break), prices above 2^31 copper stay whole,
--     an unknown name is null, caged battle pets are left out
--   * a scan stopped half way (the window closed) keeps no export
--   * after a kept scan the reload question comes (the secure /reload button)
--   * rows without a name get one from the client's cache or conUI's loot data
--     (German names on a German client, English on an English one); the rest
--     is asked from the game, and names that arrive before the reload go in
--   * logout drops the export when the switch or the module is off
--   * the TOC and .luacheckrc name the saved variable, the option exists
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
local LOGOUT = Between(AUCTION, "function M.PackAtLogout()", "\nend\n", "logout") .. "\nend\n"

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
-- A small JSON reader (objects, arrays, strings, numbers, null, booleans):
-- errors on anything else, so a broken text fails the test.
---------------------------------------------------------------------------
local NULL = setmetatable({}, { __tostring = function() return "null" end })
local function DecodeJSON(text)
	local pos = 1
	local function Space() pos = text:find("[^ \t\r\n]", pos) or #text + 1 end
	local Value
	local function String()
		assert(text:sub(pos, pos) == '"', "string expected at " .. pos)
		pos = pos + 1
		local out = {}
		while true do
			local c = text:sub(pos, pos)
			assert(c ~= "", "unfinished string")
			assert(c:byte() >= 32, "raw control character in a string at " .. pos)
			if c == '"' then pos = pos + 1; break end
			if c == "\\" then
				local e = text:sub(pos + 1, pos + 1)
				local simple = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
				if simple[e] then
					out[#out + 1] = simple[e]
					pos = pos + 2
				elseif e == "u" then
					local hex = text:sub(pos + 2, pos + 5)
					assert(hex:match("^%x%x%x%x$"), "bad \\u escape")
					local code = tonumber(hex, 16)
					assert(code < 128, "only ASCII \\u escapes in this test")
					out[#out + 1] = string.char(code)
					pos = pos + 6
				else
					error("bad escape \\" .. e)
				end
			else
				out[#out + 1] = c
				pos = pos + 1
			end
		end
		return table.concat(out)
	end
	function Value()
		Space()
		local c = text:sub(pos, pos)
		if c == "{" then
			pos = pos + 1
			local object = {}
			Space()
			if text:sub(pos, pos) == "}" then pos = pos + 1; return object end
			while true do
				Space()
				local key = String()
				Space()
				assert(text:sub(pos, pos) == ":", ": expected at " .. pos)
				pos = pos + 1
				object[key] = Value()
				Space()
				local sep = text:sub(pos, pos)
				pos = pos + 1
				if sep == "}" then return object end
				assert(sep == ",", ", or } expected at " .. (pos - 1))
			end
		elseif c == "[" then
			pos = pos + 1
			local array = {}
			Space()
			if text:sub(pos, pos) == "]" then pos = pos + 1; return array end
			while true do
				array[#array + 1] = Value()
				Space()
				local sep = text:sub(pos, pos)
				pos = pos + 1
				if sep == "]" then return array end
				assert(sep == ",", ", or ] expected at " .. (pos - 1))
			end
		elseif c == '"' then
			return String()
		elseif text:sub(pos, pos + 3) == "null" then
			pos = pos + 4
			return NULL
		elseif text:sub(pos, pos + 3) == "true" then
			pos = pos + 4
			return true
		elseif text:sub(pos, pos + 4) == "false" then
			pos = pos + 5
			return false
		end
		local number = text:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
		assert(number and number ~= "", "value expected at " .. pos)
		pos = pos + #number
		return assert(tonumber(number))
	end
	local value = Value()
	Space()
	assert(pos == #text + 1, "text after the value at " .. pos)
	return value
end

---------------------------------------------------------------------------
-- Static checks
---------------------------------------------------------------------------
do
	local toc = ReadFile("EldoUI/EldoUI.toc")
	Check("static: the TOC saves EldoUIAuctionExport", (toc:match("## SavedVariables:([^\n]*)") or ""):find("EldoUIAuctionExport", 1, true) ~= nil)
	Check("static: .luacheckrc allows the global", ReadFile(".luacheckrc"):find('"EldoUIAuctionExport"', 1, true) ~= nil)
	Check("static: the switch is off by default", AUCTION:find("\t\texportScans = false,", 1, true) ~= nil)
	Check("static: the option has the switch", AUCTION:find('{ type = "toggle", key = "exportScans", label = "Save full scans for a website",', 1, true) ~= nil)
	Check("static: the store is registered", AUCTION:find('E:RegisterStore("EldoUIAuctionExport", { savedVariable = "EldoUIAuctionExport"', 1, true) ~= nil)
	-- Only the player's click reloads: the export never calls ReloadUI.
	local export = Between(AUCTION, "-- Website export", "-- Saves what a scan read", "export")
	Check("static: no ReloadUI() in the export", not export:find("ReloadUI(", 1, true))
	Check("static: the reload question is the secure prompt", export:find("E:ShowReloadPrompt(", 1, true) ~= nil)
	Check("static: both item answers reach the export", select(2, AUCTION:gsub("Compare:OnItemInfo%(itemID%); M%.OnExportItemInfo%(itemID%)", "")) == 2)
	Check("static: logout writes the waiting names", LOGOUT:find("M.WriteWaitingExports()", 1, true) ~= nil)
	Check("static: only a whole scan is exported", Between(AUCTION, "local function FinishScan(scan, partial)", "\nend\n", "finish"):find(
		"if not partial then", 1, true) ~= nil)
end

---------------------------------------------------------------------------
-- The model
---------------------------------------------------------------------------
local function NewWorld(market, on)
	local w = { now = 0, clock = 1796842371, timers = {}, replicate = 0, ready = true, listings = {}, prompts = {},
		cache = {}, asked = {}, locale = "deDE" }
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
	local AH = {
		IsThrottledMessageSystemReady = function() return w.ready end,
		ReplicateItems = function() w.replicate = w.replicate + 1 end,
		GetNumReplicateItems = function() return #w.listings end,
		GetReplicateItemInfo = function(index)
			local l = w.listings[index + 1]
			return l.name, 1, l.count, l.quality, true, 1, nil, 0, 0, l.buyout, 0, nil, nil, l.owner, nil, nil, l.itemID
		end,
		GetReplicateItemLink = function(index)
			local l = w.listings[index + 1]
			return l.link
		end,
	}
	local function Button()
		local button = { scripts = {} }
		function button.SetText() end
		function button.SetEnabled() end
		function button.SetScript(self, kind, fn) self.scripts[kind] = fn end
		function button.HookScript() end
		function button.Click(self) self.scripts.OnClick(self) end
		return button
	end
	local M = { current = "Shopping", db = { exportScans = on }, active = true }
	-- Without server prices the read-only view is the saved prices.
	M.Server = { View = function() return {} end }
	function M.SetStatus(_, text) w.status = text end
	w.M = M
	w.store = {}
	local Deals = {
		Whole = function(value, lowest)
			return type(value) == "number" and value >= lowest and value < math.huge and math.floor(value) == value
		end,
		NewResults = function() return { rows = {} } end,
		FinishResults = function() end,
		WatchTargets = function() return {} end,
		Usual = function() return nil end,
	}
	local env
	env = setmetatable({
		M = M, Sniper = { sent = {}, PurchaseOpen = function() return false end },
		Compare = { DepthKeys = function() return nil end, OnScanDepth = function() end }, Deals = Deals,
		AH = AH, Button = Button, GameTooltip = {}, GameTooltip_Hide = function() end, Kit = { TEXT = { 1, 1, 1 } },
		E = { Plain = function(v) return v end, PlainCall = function(fn, ...) if type(fn) == "function" then return (fn(...)) end end,
			TokenColor = function() return 1, 1, 1 end,
			ShowReloadPrompt = function(_, reason) w.prompts[#w.prompts + 1] = reason end },
		L = setmetatable({}, { __index = function(_, key) return key end }),
		C_Timer = { After = function(seconds, fn) Timer(seconds, fn, false) end, NewTicker = function(seconds, fn) return Timer(seconds, fn, true) end },
		AuctionHouseFrame = { IsShown = function() return true end },
		AHReady = function() return w.ready end,
		Call =function(fn, ...) if type(fn) ~= "function" then return false end return pcall(fn, ...) end,
		Get = function(fn, ...) if type(fn) == "function" then return fn(...) end end,
		IsSecret = function() return false end,
		Store = function() return w.store end,
		RealmKey = function() return w.market end,
		PriceDB = function() return {} end,
		PackHouse = function() end,
		QueueBatch = function(batch) w.saved = batch end,
		DBKeyFromLink = function(link, itemID)
			local species = type(link) == "string" and link:match("battlepet:(%d+)")
			if species then return "p" .. species end
			return itemID
		end,
		Abbreviate = function(n) return tostring(n) end,
		UnitName = function() return "Me" end,
		floor = math.floor, max = math.max, min = math.min,
		time = function() return w.clock + math.floor(w.now) end,
		wipe = function(t) for key in pairs(t) do t[key] = nil end return t end,
		GetTime = function() return w.now end,
		-- The client's item cache: w.cache[id] = { name, quality }; asking for
		-- an item notes it in w.asked.
		C_Item = {
			GetItemInfo = function(id) local c = w.cache[id]; if c then return c[1], nil, c[2] end end,
			RequestLoadItemDataByID = function(id) w.asked[#w.asked + 1] = id end,
		},
		GetLocale = function() return w.locale end,
	}, { __index = _G })
	rawset(env, "_G", env) -- rawget(_G, "EldoUI_LootData") sees what a test puts into env
	w.env = env
	w.market = market
	local chunk = assert(loadstring(SEARCH .. "\n" .. SCAN .. "\n" .. LOGOUT, "@EldoUI/Modules/Auction.lua (full scan, export)"))
	setfenv(chunk, env)
	chunk()
	w.button = M:FullScanButton({}, 130)
	return w
end

-- One full scan: the click, the answer, the reading (500 rows a frame).
local function Scan(w)
	w.button:Click()
	w.M:OnReplicateList()
	for _ = 1, 40 do w.Advance(0.01) end
end

local NEUTRAL = "Region-PvE - Neutral"
local HORDE = "Region-PvE - Horde"

local function Listings()
	return {
		-- Linen Cloth: three listings, one of them yours; the lowest unit
		-- price is 40 copper (200 for 5).
		{ itemID = 2589, name = "Leinenstoff", quality = 1, buyout = 300, count = 5 },
		{ itemID = 2589, name = "Leinenstoff", quality = 1, buyout = 200, count = 5, owner = "Me" },
		{ itemID = 2589, name = "Leinenstoff", quality = 1, buyout = 1000, count = 20 },
		-- A name with a quote, a backslash and a tab; the first row has no name yet.
		{ itemID = 9999, name = nil, quality = nil, buyout = 5000, count = 1 },
		{ itemID = 9999, name = 'Odd "Name"\\\tX', quality = 3, buyout = 4800, count = 1 },
		-- A price above 2^31 copper (about 300,000 gold).
		{ itemID = 19019, name = "Donnerzorn", quality = 5, buyout = 3000000000, count = 1 },
		-- A caged battle pet: left out.
		{ itemID = 82800, name = "Haustierkäfig", quality = 1, buyout = 100000, count = 1, link = "|Hbattlepet:39:1|h[Pet]|h" },
		-- No buyout (bid only): left out, as in the saved prices.
		{ itemID = 4306, name = "Seidenstoff", quality = 1, buyout = 0, count = 10 },
		-- Only one listing with a name nobody else has: an item with umlauts.
		{ itemID = 3820, name = "Würgetang", quality = 1, buyout = 75, count = 1 },
	}
end

-- Off (the default): nothing is kept, nothing asked.
do
	local w = NewWorld(NEUTRAL, false)
	w.listings = Listings()
	Scan(w)
	Check("off: the scan saved its prices", w.saved and w.saved[2589] == 40, w.saved and w.saved[2589])
	Check("off: no export", w.env.EldoUIAuctionExport == nil)
	Check("off: no reload question", #w.prompts == 0, #w.prompts)
end

-- On: one JSON text per house.
do
	local w = NewWorld(NEUTRAL, true)
	w.listings = Listings()
	Scan(w)
	local export = w.env.EldoUIAuctionExport
	Check("on: the export exists", type(export) == "table" and type(export[NEUTRAL]) == "string")
	local text = export and export[NEUTRAL] or ""
	Check("json: one line", not text:find("\n", 1, true))
	local ok, data = pcall(DecodeJSON, text)
	Check("json: valid", ok, data)
	if ok then
		Check("json: version 1", data.v == 1, data.v)
		Check("json: the house", data.house == NEUTRAL and data.kind == "Neutral", tostring(data.house) .. " / " .. tostring(data.kind))
		Check("json: the time of the scan", data.at == w.clock, data.at)
		Check("json: the listings read", data.listings == #w.listings, data.listings)
		local ids = {}
		for i, row in ipairs(data.items) do ids[i] = row[1] end
		Check("json: every item once, sorted, pets and bids left out", table.concat(ids, ",") == "2589,3820,9999,19019", table.concat(ids, ","))
		local byId = {}
		for _, row in ipairs(data.items) do byId[row[1]] = row end
		local cloth = byId[2589]
		Check("json: name and quality", cloth and cloth[2] == "Leinenstoff" and cloth[3] == 1, cloth and cloth[2])
		Check("json: the lowest unit buyout", cloth and cloth[4] == 40, cloth and cloth[4])
		Check("json: units count every seller, you too", cloth and cloth[5] == 30, cloth and cloth[5])
		Check("json: the listings of the item", cloth and cloth[6] == 3, cloth and cloth[6])
		local odd = byId[9999]
		Check("json: quotes, backslash and tab come back", odd and odd[2] == 'Odd "Name"\\\tX', odd and odd[2])
		Check("json: the first name seen counts, its quality with it", odd and odd[3] == 3 and odd[4] == 4800 and odd[6] == 2, odd and odd[3])
		local big = byId[19019]
		Check("json: a price above 2^31 stays whole", big and big[4] == 3000000000, big and string.format("%.0f", big[4]))
		Check("json: umlauts as they are (UTF-8)", byId[3820] and byId[3820][2] == "Würgetang", byId[3820] and byId[3820][2])
	end
	Check("prompt: the reload question once", #w.prompts == 1 and w.prompts[1]:find("reload now", 1, true) ~= nil, w.prompts[1])

	-- An item without any name: null.
	local w2 = NewWorld(NEUTRAL, true)
	w2.listings = { { itemID = 1234, buyout = 10, count = 1 } }
	Scan(w2)
	local ok2, data2 = pcall(DecodeJSON, w2.env.EldoUIAuctionExport[NEUTRAL])
	Check("json: an unknown name is null", ok2 and data2.items[1][2] == NULL and data2.items[1][3] == NULL, ok2 and tostring(data2.items[1][2]) or data2)
	Check("names: an unknown item is asked from the game", #w2.asked == 1 and w2.asked[1] == 1234, table.concat(w2.asked, ","))
	-- Its name arrives before the reload: the reload writes the text again with it.
	local before = w2.env.EldoUIAuctionExport[NEUTRAL]
	w2.M.OnExportItemInfo(4321) -- an answer nobody waits for changes nothing
	w2.cache[1234] = { "Kupfererz", 1 }
	w2.M.OnExportItemInfo(1234)
	Check("names: the text waits for the reload", w2.env.EldoUIAuctionExport[NEUTRAL] == before)
	w2.M.PackAtLogout()
	local named = DecodeJSON(w2.env.EldoUIAuctionExport[NEUTRAL])
	Check("names: the reload writes the name that came", named.items[1][2] == "Kupfererz" and named.items[1][3] == 1
		and named.at == data2.at and named.items[1][4] == 10, tostring(named.items[1][2]))
	w2.cache[1234] = nil
	w2.M.PackAtLogout()
	Check("names: a second logout keeps the text", DecodeJSON(w2.env.EldoUIAuctionExport[NEUTRAL]).items[1][2] == "Kupfererz")

	-- No answer before the reload: the text stays as it was (null).
	local w3 = NewWorld(NEUTRAL, true)
	w3.listings = { { itemID = 1234, buyout = 10, count = 1 } }
	Scan(w3)
	local kept = w3.env.EldoUIAuctionExport[NEUTRAL]
	w3.M.PackAtLogout()
	Check("names: no answer, the same text", w3.env.EldoUIAuctionExport[NEUTRAL] == kept)

	-- The client's cache and conUI's loot data name rows that came without:
	-- the cache first, then the loot data's German name, its quality from
	-- the loot record; on an English client the loot data's English name.
	local w4 = NewWorld(NEUTRAL, true)
	w4.cache[2770] = { "Kupfererz", 1 }
	w4.env.EldoUI_LootData = {
		items = { [2770] = "Copper Ore|1|1", [10002] = "Shadoweave Pants|2|4|1|7", [6948] = "Hearthstone|1|1" },
		L = { items = { [2770] = "Kupfererz (Beute)", [10002] = "Schattenzwirnhose" } },
	}
	w4.listings = {
		{ itemID = 2770, buyout = 20, count = 1 },
		{ itemID = 10002, buyout = 90000, count = 1 },
		{ itemID = 6948, buyout = 1, count = 1 },
	}
	Scan(w4)
	local rows = {}
	for _, row in ipairs(DecodeJSON(w4.env.EldoUIAuctionExport[NEUTRAL]).items) do rows[row[1]] = row end
	Check("names: the client's cache first", rows[2770][2] == "Kupfererz" and rows[2770][3] == 1, tostring(rows[2770][2]))
	Check("names: the loot data's German name and quality", rows[10002][2] == "Schattenzwirnhose" and rows[10002][3] == 2, tostring(rows[10002][2]))
	Check("names: no English name on a German client", rows[6948][2] == NULL, tostring(rows[6948][2]))
	Check("names: only the unnamed item is asked", #w4.asked == 1 and w4.asked[1] == 6948, table.concat(w4.asked, ","))
	local w5 = NewWorld(NEUTRAL, true)
	w5.locale = "enGB"
	w5.env.EldoUI_LootData = { items = { [6948] = "Hearthstone|1|1" } }
	w5.listings = { { itemID = 6948, buyout = 1, count = 1 } }
	Scan(w5)
	local en = DecodeJSON(w5.env.EldoUIAuctionExport[NEUTRAL]).items[1]
	Check("names: the loot data's English name on an English client", en[2] == "Hearthstone" and en[3] == 1, tostring(en[2]))

	-- A newer scan of the same house replaces it; another house gets its own.
	w.Advance(16 * 60)
	w.listings = { { itemID = 2589, name = "Leinenstoff", quality = 1, buyout = 35, count = 1 } }
	Scan(w)
	local again = DecodeJSON(w.env.EldoUIAuctionExport[NEUTRAL])
	Check("replace: the newer scan of the house", #again.items == 1 and again.items[1][4] == 35 and again.at > data.at, #again.items)
	w.market = HORDE
	w.listings = { { itemID = 2589, name = "Leinenstoff", quality = 1, buyout = 110, count = 2 } }
	Scan(w)
	local horde = w.env.EldoUIAuctionExport[HORDE] and DecodeJSON(w.env.EldoUIAuctionExport[HORDE])
	Check("houses: each house its own text", horde and horde.kind == "Horde" and horde.items[1][4] == 55
		and w.env.EldoUIAuctionExport[NEUTRAL] ~= nil, horde and horde.kind)
	Check("prompt: one question per kept scan", #w.prompts == 3, #w.prompts)

	-- Logout: kept while the switch is on, dropped when it is off.
	w.M.PackAtLogout()
	Check("logout: kept while on", w.env.EldoUIAuctionExport ~= nil)
	w.M.db.exportScans = false
	w.M.PackAtLogout()
	Check("logout: dropped when off", w.env.EldoUIAuctionExport == nil)
	w.M.db.exportScans = true
	w.env.EldoUIAuctionExport = { x = "y" }
	w.M.active = false
	w.M.PackAtLogout()
	Check("logout: dropped with the module off", w.env.EldoUIAuctionExport == nil)
end

-- A scan stopped half way (the auction house closed): its prices are
-- saved, but no export and no question.
do
	local w = NewWorld(NEUTRAL, true)
	for index = 1, 1200 do w.listings[index] = { itemID = 2000 + index % 50, name = "X", quality = 1, buyout = 100 + index, count = 1 } end
	w.button:Click()
	w.M:OnReplicateList() -- reads the first 500 rows; the rest would follow frame by frame
	w.M:StopFullScan()
	Check("partial: prices saved", w.saved ~= nil)
	Check("partial: no export", w.env.EldoUIAuctionExport == nil)
	Check("partial: no reload question", #w.prompts == 0, #w.prompts)
end

-- A large scan: 7000 items, 3 listings each, read in steps; the text stays
-- compact (under 60 bytes an item with short names).
do
	local w = NewWorld(HORDE, true)
	for index = 1, 21000 do
		local id = 1000 + index % 7000
		w.listings[index] = { itemID = id, name = "Item " .. id, quality = 2, buyout = 1000 + index, count = 1 + index % 4 }
	end
	w.button:Click()
	w.M:OnReplicateList()
	for _ = 1, 60 do w.Advance(0.01) end
	local text = w.env.EldoUIAuctionExport and w.env.EldoUIAuctionExport[HORDE]
	local ok, data = pcall(DecodeJSON, text or "")
	Check("large: all 7000 items", ok and #data.items == 7000, ok and #data.items or data)
	Check("large: compact", text and #text < 7000 * 60, text and #text)
end

print(("Scan export: %d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
