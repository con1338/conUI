-- The AH Comparison tab drawn once offline, in the harness's stand-in for
-- the game. Run from the repository root:
--   lua5.1 tools/harness/load_eldoui.lua --extra tools/auction/compare_page_smoke.lua
-- After the start it builds the page at the neutral auction house with
-- saved prices of both houses, counts the ranking, takes a full scan of
-- this visit as its listings, draws the rows and their tooltips, makes the
-- buy list, keeps a purchase for the other house and shows the Sell here
-- list there. Any error is the harness's error (exit code 1). It can't tell
-- whether the game would draw it right.
local _, E = ...

local ORE, BAR, HELM = 2772, 3575, 7914
local GOLD = 10000

local function Fail(text) error("AH Comparison page smoke: " .. text, 0) end

C_Timer.After(0, function()
	local M = E.modules and E.modules.Auction
	if not (M and M.db and M.pages and M.pages.Compare) then Fail("the Auction module or its AH Comparison page is missing") end
	local Compare = M.pages.Compare
	M.db.moneyStyle = "letters"
	local faction = UnitFactionGroup("player")
	if faction ~= "Alliance" and faction ~= "Horde" then Fail("the harness has no player faction") end
	M.SetHouse("Neutral")
	local markets = Compare.Markets()
	if not (markets and markets.there == M.MarketOf(faction)) then Fail("the other house of the neutral one is not the player's") end
	-- Saved prices: here 1g ore, there 1.6g lowest and 1.5g usual for 7 days.
	local today = math.floor(time() / 86400)
	local function Days(price)
		local d = {}
		for ago = 0, 6 do d[today - ago] = price end
		return d
	end
	local store = M.Store()
	store.prices[markets.here] = {
		[ORE] = { l = GOLD, t = time(), d = Days(GOLD), m = GOLD, n = 30 },
		[BAR] = { l = 3 * GOLD, t = time(), d = Days(3 * GOLD), m = 3 * GOLD },
		[HELM] = { l = 5 * GOLD, t = time(), d = Days(5 * GOLD), m = 5 * GOLD, n = 1 },
	}
	store.prices[markets.there] = {
		[ORE] = { l = 16000, t = time() - 3600, d = Days(15000), m = 15000, n = 120 },
		[BAR] = { l = 2 * GOLD, t = time() - 3600, d = Days(2 * GOLD), m = 2 * GOLD },
		[HELM] = { l = 9 * GOLD, t = time() - 3600, d = Days(9 * GOLD), m = 9 * GOLD },
	}
	store.fullScanInfo = { [markets.there] = { at = time() - 7200, items = 3 } }
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(800, 420)
	Compare:Create(frame)
	Compare.ranking:SetSize(800, 250)
	Compare.bought:SetSize(800, 250)
	Compare.ranking:Layout()
	Compare.bought:Layout()
	frame:Show()
	Compare:OnShow()
	for _ = 1, 20 do if Compare.evaluating then Compare:Evaluate() end end
	if not (Compare.list and #Compare.list >= 1) then Fail("no ranking from the saved prices") end
	if Compare:Usable() then Fail("a buy list from saved prices") end
	if Compare.overviewText:GetText() == "" then Fail("no overview") end
	-- A full scan of this visit: 30 ore at 1g from others (the harness's
	-- game doesn't know the ore is a commodity: the test says so).
	local searchTarget = M.SearchTargetFor
	M.SearchTargetFor = function(itemID)
		local target = searchTarget(itemID)
		if target and itemID == ORE then target.commodity = true end
		return target
	end
	Compare:OnScanDepth(markets.here, { [ORE] = { GOLD, 30 }, [HELM] = { 5 * GOLD, 1 } })
	if Compare:Source(markets.here) ~= "scan" then Fail("the scan is not the source") end
	local ore
	for _, result in ipairs(Compare.list) do if result.item.itemID == ORE then ore = result end end
	if not ore then Fail("the ore is not ranked") end
	Compare:Refresh()
	local first = Compare.ranking.rows[1]
	if not (first and first.item and first.cells[2].text:GetText() ~= nil) then Fail("the ranking drew no row") end
	for _, row in ipairs(Compare.ranking.rows) do
		if row.item then
			local enter = row:GetScript("OnEnter")
			if enter then enter(row) end
			local click = row:GetScript("OnClick")
			if click then click(row, "LeftButton") end
		end
	end
	for _, result in ipairs(Compare.list) do Compare:RowTooltip(result, frame) end
	for name, button in pairs(Compare.viewButtons) do
		button:GetScript("OnClick")(button)
		if Compare.view ~= name then Fail("the view button " .. name .. " did not switch") end
	end
	Compare.viewButtons.buy:GetScript("OnClick")(Compare.viewButtons.buy)
	wipe(Compare.picked)
	if ore.status == "good" and Compare:Usable() then
		Compare:MakeBuyList()
		local list = M:GetBuyList("arbitrage")
		if not list then Fail("the buy list did not reach the Sniper") end
		Compare:RaiseLimit()
		-- The Sniper bought 10 of them: kept for the other house.
		M:OnBuyListBought(list[1], { quantity = 10, total = 10 * GOLD }, true)
	else
		Fail("the ore does not pay: " .. tostring(ore.reason))
	end
	-- At the other house: Sell here.
	M.SetHouse(faction)
	Compare.view = "sell"
	Compare:Refresh()
	local rows = Compare:SellRows()
	if not (rows[1] and rows[1].here and rows[1].plan) then Fail("the purchase is not for this house") end
	Compare.selectedBought = rows[1].entry
	Compare:Refresh()
	for _, row in ipairs(Compare.bought.rows) do
		if row.item then
			local enter = row:GetScript("OnEnter")
			if enter then enter(row) end
		end
	end
	Compare:OpenSell(rows[1])
	Compare:RemoveBought(rows[1].entry)
	if #Compare.Bought() ~= 0 then Fail("Remove left the entry") end
	Compare:OnClosed()
	Compare:Refresh()
	M:SetBuyList("arbitrage", nil)
	M.SetHouse(nil)
	M.SearchTargetFor = searchTarget
	print(("AH comparison page smoke: drawn, %d rows ranked, the ore %s"):format(#Compare.list, ore.status))
end)
