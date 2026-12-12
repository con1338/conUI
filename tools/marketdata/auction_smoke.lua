-- Server prices in the Auction module, offline in the harness's stand-in for
-- the game. Run from the repository root:
--   lua5.1 tools/harness/load_eldoui.lua --extra tools/marketdata/auction_smoke.lua
-- After the start (EldoUI_MarketData loaded its empty placeholder) it hands
-- the module a data file for this realm's houses and checks:
--   * the readers see the server's prices: GetPrice, GetPriceInfo (gold farm
--     guide), GetUsualPrice (bags, Sniper limits), HasPrices, the price keys
--     (AH Comparison, item names), the disenchant value
--   * a newer price of your own wins; each day's low is the lower one
--   * pets ("p<species>") and string keys never get server prices
--   * the saved variables stay exactly as they were: nothing of the server
--     is written, no table is made for another house
--   * the option off: only your own prices, as before
--   * the pattern hints: the tooltip rows' texts, this house only, their
--     option and the server option off
--   * the Sniper page: the age line, the bargain list (read over frames)
--   * a file from two days ago and one a day ahead of the PC's clock; a
--     price saved after a merge (SavePrice drops the cached merge); the
--     clock passing a server time that was ahead (merged again)
-- Any error is the harness's error (exit code 1).
local _, E = ...

local function Fail(text) error("Market data smoke: " .. text, 0) end

local function Copy(t)
	local out = {}
	for k, v in pairs(t) do out[k] = type(v) == "table" and Copy(v) or v end
	return out
end
local function Same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

C_Timer.After(0, function()
	local M = E.modules and E.modules.Auction
	local MD = E.MarketData
	if not (M and M.db and MD) then Fail("the Auction module or MarketData is missing") end
	if MD.Status() ~= "empty" then Fail("the shipped placeholder should read as empty, got " .. tostring(MD.Status())) end
	local market = M.RealmKey()
	if not market then Fail("no market in the harness") end
	local other = market:gsub(" %- %a+$", " - Neutral")
	local now = time()
	local today = math.floor(now / 86400)
	local at = now - 2 * 3600
	-- 2589 linen: your own price is older; 2592 wool: yours is newer; 14047
	-- runecloth: server only and a bargain; 10940 strange dust for the
	-- disenchant value.
	local data = table.concat({
		"2589,120,500,12,110,130,125,120,118",
		"2592,400,50,5,380,390,400,410,420",
		"14047,30000,4,2,29000,40000,42000,41000,40000,39000",
		"10940,700,200,8,700,720,710,690,705",
		"82800,5000,1,1,5000,5000,5000",
	}, "\n") .. "\n"
	EldoUI_MarketData = { version = 1, made = at + 300, days = 14, houses = {
		{ key = market, at = at, day = math.floor(at / 86400), items = 5, data = data },
		{ key = other, at = at, day = math.floor(at / 86400), items = 1, data = "2589,150,40,2,150,160,155\n" },
	}, hints = {
		-- Runecloth: buy Tuesday, sell Saturday (strong, 1g 27s 37c); buy
		-- here, sell in the neutral house (medium). Linen only in the other house.
		{ key = market, run = now - 3600, data = "14047,1,2,6,1,12737\n14047,3,3,85,2,\n" },
		{ key = other, run = now - 3600, data = "2589,2,5,20,1,\n" },
	} }
	MD.Reset()
	M:LoadMarketData()
	if MD.Status() ~= "ok" then Fail("the data were not taken: " .. tostring(MD.Status())) end

	local store = M.Store()
	store.prices[market] = store.prices[market] or {}
	store.prices[market][2589] = { l = 100, t = at - 86400, d = { [today - 1] = 100 }, m = 100 }
	store.prices[market][2592] = { l = 999, t = now - 60, d = { [today] = 999 }, m = 999 }
	store.prices[market]["p1234"] = { l = 5000, t = now - 60, d = { [today] = 5000 }, m = 5000 }
	-- The price parts of the saved variables (the Sniper page's full scan
	-- button keeps its own state in `fullScan`).
	local PARTS = { "prices", "posted", "history", "packed", "watch" }
	local function Prices()
		local out = {}
		for _, part in ipairs(PARTS) do out[part] = Copy(EldoUIDB.auction[part] or {}) end
		return out
	end
	local before = Prices()

	local price, record = M:GetPrice(2589)
	if price ~= 120 or not record.server then Fail("the server's newer price should win: " .. tostring(price)) end
	if record.d[today - 1] ~= 100 then Fail("your lower low of yesterday should stay") end
	price = M:GetPrice(2592)
	if price ~= 999 then Fail("your newer price should win: " .. tostring(price)) end
	price = M:GetPrice(14047)
	if price ~= 30000 then Fail("server-only price missing: " .. tostring(price)) end
	local info = M:GetPriceInfo(14047)
	if not (info and info.usual == 40000 and info.days == 6 and info.at == at) then Fail("GetPriceInfo from the server") end
	if M:GetUsualPrice(nil, 14047) ~= 40000 then Fail("GetUsualPrice from the server") end
	if M:GetPrice("p1234") ~= 5000 then Fail("a pet keeps your own price") end
	if M:GetPrice(82800) ~= nil then Fail("the pet cage item got a server price") end
	if not M:HasPrices() then Fail("HasPrices") end
	local keys, seen = M.PriceKeys(market), {}
	for _, key in ipairs(keys) do seen[key] = true end
	if not (seen[2589] and seen[14047] and seen[10940] and seen["p1234"]) or seen[82800] then Fail("PriceKeys") end
	if not M.ServerHouse() or M.ServerLowest(14047) ~= 30000 then Fail("ServerLowest") end
	local text, old = M.MarketDataText()
	if not text or old then Fail("the age line (2 h old should not warn): " .. tostring(text)) end
	-- Pattern hints: text for the tooltip's Pattern rows, this house only.
	local L = E.L
	local hints = M.Server.Hints(14047)
	if not (hints and #hints == 2) then Fail("hints: two for runecloth, got " .. tostring(hints and #hints)) end
	-- (The harness's money text is empty: a stand-in for the profit.)
	local realMoney = E.TooltipMoney
	E.TooltipMoney = function(_, copper) return copper .. "c" end
	local first = M.Server.HintText(hints[1])
	E.TooltipMoney = realMoney
	local want = L["buy on %s, sell on %s"]:format(L["Tuesday"], L["Saturday"]) .. " · " .. L["rated strong"] .. " · "
		.. L["on average %s profit per unit"]:format("12737c")
	if first ~= want then Fail("hints: weekday text: " .. tostring(first)) end
	want = L["buy here, sell in the neutral auction house (%d %% of the days)"]:format(85) .. " · " .. L["rated medium"]
	if M.Server.HintText(hints[2]) ~= want then Fail("hints: house text: " .. tostring(M.Server.HintText(hints[2]))) end
	for _, case in ipairs({
		{ { kind = 2, a = 5, b = 20, verdict = 1 }, L["buy around %d:00, sell around %d:00 (Berlin time)"]:format(5, 20) },
		{ { kind = 4, a = 70, b = 24, verdict = 2 }, L["buy under %d %% of the usual price, sell %d h later"]:format(70, 24) },
		{ { kind = 5, a = 22, b = 24, verdict = 2 }, L["most sales between %d:00 and %d:00 (Berlin time)"]:format(22, 0) },
	}) do
		local got = M.Server.HintText(case[1])
		if not (got and got:find(case[2], 1, true) == 1) then Fail("hints: kind " .. case[1].kind .. ": " .. tostring(got)) end
	end
	if M.Server.HintText({ kind = 9, a = 1, b = 1, verdict = 1 }) ~= nil then Fail("hints: an unknown kind has a text") end
	if M.Server.Hints(2589) ~= nil then Fail("hints: the other house's hint shows here") end
	if M.Server.Hints("p1234") ~= nil or M.Server.Hints(nil) ~= nil then Fail("hints: a key that isn't an item ID") end
	M.db.tooltipHints = false
	if M.Server.Hints(14047) ~= nil then Fail("hints: shown with the option off") end
	M.db.tooltipHints = true
	-- The other house (AH Comparison reads it through the same view).
	local view = M.PriceView(other)
	if not (view[2589] and view[2589].l == 150) then Fail("the other house's server price") end
	local ok, err = pcall(function() view[2589] = {} end)
	if ok then Fail("the view should be read-only") end

	-- The Sniper page: age line and bargains.
	local Sniper = M.pages.Sniper
	-- The harness's coin textures are stand-ins without text: prices as letters.
	M.db.moneyStyle = "letters"
	M.db.serverDealPercent = 80      -- runecloth at 75 % of its usual price
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(800, 420)
	Sniper:Create(frame)
	frame:Show()
	Sniper:Refresh()
	Sniper:ShowBargains(true)
	C_Timer.After(0.5, function()
		local list = Sniper.bargains and Sniper.bargains.list
		if not list then Fail("the bargain list was not read") end
		if #list ~= 1 or list[1].itemID ~= 14047 then Fail("bargains: expected runecloth only, got " .. #list) end
		Sniper:Refresh()
		Sniper:ShowBargains(false)

		-- Nothing of the server's in the saved variables.
		local after = Prices()
		for _, part in ipairs(PARTS) do
			if not Same(before[part], after[part]) then Fail("the saved variables changed: " .. part) end
		end
		if store.prices[other] ~= nil then Fail("a table was made for the other house") end

		-- Off: your own prices only.
		M.db.marketData = false
		if M:GetPrice(2589) ~= 100 then Fail("off: your own price") end
		if M:GetPrice(14047) ~= nil then Fail("off: no server price") end
		if M:GetUsualPrice(nil, 14047) ~= nil then Fail("off: no usual price") end
		if M.MarketDataText() ~= nil then Fail("off: no age line") end
		if M.Server.Hints(14047) ~= nil then Fail("off: no pattern hints") end
		M.db.marketData = true
		if M:GetPrice(14047) ~= 30000 then Fail("on again") end
		-- Old data warn.
		MD.House(market).at = now - 5 * 3600
		local _, isOld = M.MarketDataText()
		if not isOld then Fail("5 h old data should warn") end
		-- A file from the day before yesterday (the uploader didn't run):
		-- its days stay on their own UTC days (d0 is that day, with the
		-- scan's lower price in it), the 14 days count from today.
		local function Swap(houseAt, line)
			EldoUI_MarketData = { version = 1, made = houseAt, days = 14, houses = {
				{ key = market, at = houseAt, day = math.floor(houseAt / 86400), items = 1, data = line .. "\n" } } }
			MD.Reset()
			M:LoadMarketData()
			if MD.Status() ~= "ok" then Fail("swap: " .. tostring(MD.Status())) end
		end
		local lows = {}
		for k = 1, 14 do lows[k] = tostring(40000 + k) end
		Swap(now - 2 * 86400, "14047,30000,4,2," .. table.concat(lows, ","))
		local old = M:GetPriceInfo(14047)
		if not (old and old.days == 12) then Fail("2 days old: 12 of the 14 days should count, got " .. tostring(old and old.days)) end
		if M:GetPrice(14047) ~= 30000 then Fail("2 days old: the last price") end
		_, record = M:GetPrice(14047)
		if record.d[today - 2] ~= 30000 or record.d[today - 3] ~= 40002 or record.d[today - 15] ~= 40014 then
			local got = {}
			for day, low in pairs(record.d) do got[#got + 1] = (day - today) .. "=" .. low end
			Fail("2 days old: the days moved: " .. table.concat(got, " "))
		end

		-- A file a day ahead of this PC's clock: your own price stays, the
		-- future day doesn't count for usual, the tooltip and the Sniper tab
		-- say the clocks disagree.
		local ahead = now + 86400
		store.prices[market][2589] = { l = 100, t = now - 60, d = { [today] = 100, [today - 1] = 100, [today - 2] = 100 }, m = 100 }
		Swap(ahead, "2589,5,1,1,5,1,1,1")
		price, record = M:GetPrice(2589)
		if price ~= 100 or record.server then Fail("ahead: the server's price pushed out your own: " .. tostring(price)) end
		info = M:GetPriceInfo(2589)
		if not (info and info.days == 3 and info.usual == 1) then
			-- today .. today-2 have the server's 1 (lower than your 100), the future day 5 doesn't count
			Fail(("ahead: usual %s over %s days"):format(tostring(info and info.usual), tostring(info and info.days)))
		end
		local merged = M.PriceView(market)[2589]
		if merged.d[today + 1] ~= 5 or merged.m ~= 1 then Fail("ahead: tomorrow's low kept but not lowest") end
		-- A price of your own saved now reaches the readers at once: SavePrice
		-- drops the merged record it changed.
		M.SavePrice(2589, 77, market)
		price = M:GetPrice(2589)
		if price ~= 77 then Fail("SavePrice: the merged record is stale: " .. tostring(price)) end
		-- The PC's clock passes the server's scan time: the merge is made
		-- again and the server's price, now the newer one, wins.
		local realTime = time
		time = function() return realTime() + 2 * 86400 end
		local okClock, errClock = pcall(function()
			price, record = M:GetPrice(2589)
			if price ~= 5 or not record.server then Fail("clock caught up: the server's newer price should win now: " .. tostring(price)) end
		end)
		time = realTime
		if not okClock then error(errClock, 0) end
		price = M:GetPrice(2589)
		if price ~= 77 then Fail("clock back: your own price again: " .. tostring(price)) end
		price, record = M:GetPrice(14047)
		if price ~= nil then Fail("ahead: 14047 is not in this file") end
		Swap(ahead, "14047,30000,4,2,29000,40000,42000")
		price, record = M:GetPrice(14047)
		local age = M.PriceAge(record)
		if not (record.server and age:find(E.L["server, ahead of your clock"], 1, true)) then Fail("ahead: tooltip age: " .. age) end
		local line, warn = M.MarketDataText()
		if not (line and line == E.L["Server data: as of %s (ahead of your clock)"]:format(E:When(ahead)) and warn) then Fail("ahead: age line: " .. tostring(line)) end
		if M:GetPriceInfo(14047).days ~= 2 then Fail("ahead: only today and yesterday count") end
		Sniper:Refresh()
		print("market data smoke: server prices read, own prices kept, nothing saved, bargains listed, other days and clocks")
	end)
end)
