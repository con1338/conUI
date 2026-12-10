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
--   * the Sniper page: the age line, the bargain list (read over frames)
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
		M.db.marketData = true
		if M:GetPrice(14047) ~= 30000 then Fail("on again") end
		-- Old data warn.
		MD.House(market).at = now - 5 * 3600
		local _, isOld = M.MarketDataText()
		if not isOld then Fail("5 h old data should warn") end
		print("market data smoke: server prices read, own prices kept, nothing saved, bargains listed")
	end)
end)
