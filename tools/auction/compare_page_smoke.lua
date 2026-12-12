-- The AH Comparison tab drawn once offline, in the harness's stand-in for
-- the game. Run from the repository root:
--   lua5.1 tools/harness/load_eldoui.lua --extra tools/auction/compare_page_smoke.lua
-- After the start it builds the page at the neutral auction house with
-- saved prices of both houses, counts the ranking, takes a full scan of
-- this visit as its listings, draws the rows and their tooltips, picks a
-- row under the margin, makes the buy list, keeps a purchase for the other
-- house, shows a saved check that is too old and the Sell here list there. Any error is the harness's error (exit code 1). It can't tell
-- whether the game would draw it right.
local _, E = ...
local L = E.L

local ORE, BAR, HELM, COPPER = 2772, 3575, 7914, 2840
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
		[COPPER] = { l = GOLD, t = time(), d = Days(GOLD), m = GOLD, n = 1 },
	}
	store.prices[markets.there] = {
		[ORE] = { l = 16000, t = time() - 3600, d = Days(15000), m = 15000, n = 120 },
		[BAR] = { l = 2 * GOLD, t = time() - 3600, d = Days(2 * GOLD), m = 2 * GOLD },
		[HELM] = { l = 9 * GOLD, t = time() - 3600, d = Days(9 * GOLD), m = 9 * GOLD },
		[COPPER] = { l = 16000, t = time() - 3600, d = Days(15000), m = 15000, n = 50 },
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
	-- Saved prices only: a buy list of picked rows, so the summary asks for a pick.
	if not Compare:Usable() then Fail("saved prices make no buy list of picks") end
	if not tostring(Compare.summary:GetText()):find(L["click the rows the Sniper should buy"], 1, true) then
		Fail("the summary does not ask for a pick: " .. tostring(Compare.summary:GetText()))
	end
	if Compare.overviewText:GetText() == "" then Fail("no overview") end
	-- A full scan of this visit: 30 ore at 1g from others (the harness's
	-- game doesn't know the ore is a commodity: the test says so).
	local searchTarget = M.SearchTargetFor
	M.SearchTargetFor = function(itemID)
		local target = searchTarget(itemID)
		if target and itemID == ORE then target.commodity = true end
		return target
	end
	-- Copper: one at 1.3g, under the 20 % margin (1.425g net there).
	Compare:OnScanDepth(markets.here, { [ORE] = { GOLD, 30 }, [HELM] = { 5 * GOLD, 1 }, [COPPER] = { 13000, 1 } })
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
	-- The cells round sums to two coins: the ore sells for 1g 42s 50c net
	-- (1.5g less 5 %), shown as 1g 43s.
	local function Plain(text) return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
	local oreRow
	for _, row in ipairs(Compare.ranking.rows) do if row.item == ore then oreRow = row end end
	if not oreRow then Fail("the ore has no row") end
	if Plain(oreRow.cells[4].text:GetText()) ~= "1g 43s" then Fail("Sells net is not short: " .. Plain(oreRow.cells[4].text:GetText())) end
	if Plain(oreRow.cells[3].text:GetText()) ~= "1g" then Fail("Buy each is not short: " .. Plain(oreRow.cells[3].text:GetText())) end
	if not (Compare.ranking.lines and Compare.ranking.lines[2] and Compare.ranking.lines[2]:IsShown()) then Fail("no column lines") end
	if not tostring(Compare.state:GetText()):find("full scan of", 1, true) then Fail("the state names no full scan: " .. tostring(Compare.state:GetText())) end
	-- A row under the margin: picked anyway, its note says so.
	wipe(Compare.picked)
	local copper, copperRow
	for _, result in ipairs(Compare.list) do if result.item.itemID == COPPER then copper = result end end
	if not (copper and copper.reason == "margin") then Fail("the copper is not under the margin: " .. tostring(copper and copper.reason)) end
	Compare:Refresh()
	for _, row in ipairs(Compare.ranking.rows) do if row.item == copper then copperRow = row end end
	if not copperRow then Fail("the copper has no row") end
	copperRow:GetScript("OnClick")(copperRow, "LeftButton")
	if not Compare.picked[COPPER] then Fail("a click did not pick the copper") end
	if Plain(copperRow.cells[9].text:GetText()) ~= L["picked"] then Fail("the note is not picked: " .. Plain(copperRow.cells[9].text:GetText())) end
	if Plain(copperRow.cells[2].text:GetText()) ~= "1" then Fail("Qty does not show the pick's unit: " .. Plain(copperRow.cells[2].text:GetText())) end
	if Plain(copperRow.cells[6].text:GetText()) ~= "12s 50c" then Fail("Profit is not the pick's: " .. Plain(copperRow.cells[6].text:GetText())) end
	Compare:RowTooltip(copper, frame)
	local orders = E.Arbitrage.Orders(Compare.list, Compare.Settings(), Compare.picked, Compare:Already(markets.here))
	if not (#orders == 1 and orders[1].itemID == COPPER and orders[1].maxUnit == 13000) then Fail("the pick's order is not 1.3g at most") end
	copperRow:GetScript("OnClick")(copperRow, "LeftButton")
	if Compare.picked[COPPER] then Fail("a second click did not take the pick back") end
	-- Thresholds (a plain click): its panel on the tab, not the options window.
	local options = Compare.options
	options:GetScript("OnClick")(options, "LeftButton")
	local panel = Compare.panel
	if not panel:IsShown() then Fail("Thresholds did not open its panel") end
	Compare:ThresholdsTooltip(GameTooltip)
	local boxes = panel.boxes
	if boxes.compareMaxQty:GetText() ~= tostring(M.db.compareMaxQty) then Fail("the panel does not show the most units") end
	if boxes.compareCheckAge:GetText() ~= "60" then Fail("the panel does not show the check age: " .. tostring(boxes.compareCheckAge:GetText())) end
	-- A box without a whole number saves nothing and keeps the panel open.
	boxes.compareMaxQty:SetText("")
	Compare:SaveThresholds()
	if not panel:IsShown() or M.db.compareMaxQty ~= 20 then Fail("an empty box was saved") end
	-- Values are kept in the option's range.
	boxes.compareMaxQty:SetText("5")
	boxes.compareMinMargin:SetText("9999")
	Compare:SaveThresholds()
	if panel:IsShown() then Fail("Save left the panel open") end
	if M.db.compareMaxQty ~= 5 or M.db.compareMinMargin ~= 500 then
		Fail(("saved %s units and %s %% margin"):format(tostring(M.db.compareMaxQty), tostring(M.db.compareMinMargin)))
	end
	-- 5 units at 20 %: the ranking is counted again with them.
	options:GetScript("OnClick")(options, "LeftButton")
	boxes.compareMinMargin:SetText("20")
	boxes.compareMaxQty:SetText("5")
	boxes.compareMaxQty:GetScript("OnEnterPressed")(boxes.compareMaxQty)
	for _ = 1, 20 do if Compare.evaluating then Compare:Evaluate() end end
	Compare:Refresh()
	ore = nil
	for _, result in ipairs(Compare.list) do if result.item.itemID == ORE then ore = result end end
	if not (ore and ore.quantity == 5) then Fail("the ranking did not take the new most units: " .. tostring(ore and ore.quantity)) end
	wipe(Compare.picked)
	if ore.status == "good" and Compare:Usable() then
		Compare:MakeBuyList()
		local list = M:GetBuyList("arbitrage")
		if not list then Fail("the buy list did not reach the Sniper") end
		local order
		for _, entry in ipairs(list) do if entry.itemID == ORE then order = entry end end
		if not (order and order.quantity == 5) then Fail("the buy list asks for " .. tostring(order and order.quantity) .. " ore, not 5") end
		Compare:RaiseLimit()
		-- The Sniper bought 5 of them: kept for the other house.
		M:OnBuyListBought(order, { quantity = 5, total = 5 * GOLD }, true)
	else
		Fail("the ore does not pay: " .. tostring(ore.reason))
	end
	-- A saved check two hours old, no scan: shown as too old, no buy list.
	local scanned = Compare.depth
	Compare.depth = nil
	local arb = Compare.Arb()
	arb.checks = arb.checks or {}
	arb.checks[markets.here] = { at = time() - 7200, done = time() - 7100, complete = true, items = { [ORE] = { rows = { { unit = GOLD, quantity = 30 } }, units = 30, offers = 1, lowest = GOLD, at = time() - 7200 } } }
	Compare:Evaluate()
	for _ = 1, 20 do if Compare.evaluating then Compare:Evaluate() end end
	Compare:Refresh()
	if Compare.list.source ~= nil then Fail("a ranking from a check two hours old") end
	if not tostring(Compare.state:GetText()):find("older than 60 min", 1, true) then Fail("the state does not say the check is too old: " .. tostring(Compare.state:GetText())) end
	-- Ten minutes old: it counts.
	arb.checks[markets.here].at = time() - 600
	Compare:Evaluate()
	for _ = 1, 20 do if Compare.evaluating then Compare:Evaluate() end end
	Compare:Refresh()
	if not Compare:Usable() then Fail("no buy list from a check ten minutes old") end
	if not tostring(Compare.state:GetText()):find("check of", 1, true) then Fail("the state names no check: " .. tostring(Compare.state:GetText())) end
	-- It grows too old while the tab is open: the next Refresh counts again.
	arb.checks[markets.here].at = time() - 3601
	local shown = Compare.list
	Compare:Refresh()
	for _ = 1, 20 do if Compare.evaluating then Compare:Evaluate() end end
	Compare:Refresh()
	if Compare.list == shown or Compare.list.source ~= nil then Fail("a ranking whose check grew too old was not counted again") end
	if not tostring(Compare.state:GetText()):find("older than 60 min", 1, true) then Fail("the state does not say the check grew too old: " .. tostring(Compare.state:GetText())) end
	arb.checks[markets.here] = nil
	Compare.depth = scanned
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
	M.db.compareMaxQty, M.db.compareMinMargin = 20, 20
	M.SetHouse(nil)
	M.SearchTargetFor = searchTarget
	print(("AH comparison page smoke: drawn, %d rows ranked, the ore %s"):format(#Compare.list, ore.status))
end)
