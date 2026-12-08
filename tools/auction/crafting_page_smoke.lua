-- The Crafting Profit tab drawn once offline, in the harness's stand-in for
-- the game. Run from the repository root:
--   lua5.1 tools/harness/load_eldoui.lua --extra tools/auction/crafting_page_smoke.lua
-- After the start it builds the page, fills it with a check's listings
-- (known recipes, bars, ore, a vendor's coal, a helm that pays and one that
-- binds), draws the ranking and the materials, shows both tooltips, makes
-- the buy list and raises the Sniper's limit. Any error is the harness's
-- error (exit code 1). It can't tell whether the game would draw it right.
local _, E = ...

local ORE, BAR, COAL, HELM, BOUND = 2772, 3575, 3857, 7914, 7916
local GOLD = 10000

local function Fail(text) error("Crafting page smoke: " .. text, 0) end

C_Timer.After(0, function()
	local M = E.modules and E.modules.Auction
	if not (M and M.db and M.pages and M.pages.Crafting) then Fail("the Auction module or its Crafting page is missing") end
	local Crafting = M.pages.Crafting
	-- The harness's coin textures are stand-ins without text: prices as letters.
	M.db.moneyStyle = "letters"
	local store = M.Store()
	store.known = { [E.charKey] = {
		Blacksmithing = { recipes = {
			[9001] = { name = "Iron Helm", out = HELM, n = 1.5, min = 1, max = 2, r = { { id = BAR, count = 4 }, { id = COAL, count = 1 } } },
			[9002] = { name = "Bound Thing", out = BOUND, n = 1, r = { { id = BAR, count = 2 } } },
		} },
		Mining = { recipes = { [3307] = { name = "Smelt Iron", out = BAR, n = 1, r = { { id = ORE, count = 1 } } } } },
	} }
	if #Crafting:Recipes() ~= 3 then Fail("the known recipes were not read") end
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(800, 420)
	Crafting:Create(frame)
	Crafting.ranking:SetSize(800, 190)
	Crafting.materials:SetSize(800, 100)
	Crafting.ranking:Layout()
	Crafting.materials:Layout()
	frame:Show()
	Crafting:Refresh()
	-- Before any check: the known recipes at once, not current.
	Crafting:OnShow()
	if not (Crafting.list and Crafting.stale) then Fail("no ranking before the first check") end
	Crafting.stale = false
	-- A check's listings, as the searches would have brought them.
	Crafting.results[BAR] = Crafting.Listings({ { price = GOLD, quantity = 9 }, { price = GOLD + 5000, quantity = 100 } }, true)
	Crafting.results[ORE] = Crafting.Listings({ { price = 3000, quantity = 40 }, { price = 2000, quantity = 5, own = true } }, true)
	Crafting.results[HELM] = Crafting.Listings({ { price = 6 * GOLD, quantity = 1 }, { price = 7 * GOLD, quantity = 1 } }, false)
	EldoUIDB.vendorBuy = EldoUIDB.vendorBuy or {}
	EldoUIDB.vendorBuy[COAL] = 500
	Crafting.checked = true
	Crafting:Evaluate()
	if not (Crafting.list and #Crafting.list == 3) then Fail("no ranking") end
	local helm
	for _, entry in ipairs(Crafting.list) do if entry.recipe.id == 9001 then helm = entry end end
	if not helm then Fail("the helm is not ranked") end
	Crafting.selected = helm
	Crafting:Refresh()
	-- The crafts picker: more and fewer.
	Crafting.more:GetScript("OnClick")(Crafting.more)
	Crafting.fewer:GetScript("OnClick")(Crafting.fewer)
	if Crafting.steps:GetText() == "" then Fail("no steps under the materials") end
	local first = Crafting.ranking.rows[1]
	if not (first and first.item and first.cells[2].text:GetText() ~= "") then Fail("the ranking drew no row") end
	local material = Crafting.materials.rows[1]
	if not (material and material.item and material.cells[3].text:GetText() ~= "") then Fail("the materials drew no row") end
	for _, entry in ipairs(Crafting.list) do Crafting:RecipeTooltip(entry, frame) end
	for _, row in ipairs(Crafting.materials.rows) do
		local script = row:GetScript("OnEnter")
		if row.item and script then script(row) end
	end
	for _, row in ipairs(Crafting.ranking.rows) do
		local script = row:GetScript("OnClick")
		if row.item and script then script(row, "LeftButton") end
	end
	Crafting.selected = helm
	if helm.status == "good" then
		Crafting:MakeBuyList(helm)
		if not M:GetBuyList("crafting") then Fail("the buy list did not reach the Sniper") end
		Crafting:RaiseLimit()
		Crafting:Pin(helm)
	end
	-- A check that runs: no buy list, the summary says why.
	Crafting.running, Crafting.index, Crafting.queue = true, 1, { HELM }
	Crafting:Refresh()
	if Crafting:Chosen(helm) then Fail("Make buy list is usable while a check runs") end
	if not Crafting.summary:GetText():find("wait until the check is done", 1, true) then Fail("no reason in the summary while a check runs") end
	Crafting.running = false
	-- The helm's price not checked: its tooltip, no buy list.
	local saved = Crafting.results[HELM]
	Crafting.results[HELM] = nil
	local getPriceInfo = M.GetPriceInfo
	M.GetPriceInfo = function(self, itemID)
		if itemID == HELM then return { usual = 6 * GOLD } end
		return getPriceInfo(self, itemID)
	end
	Crafting:Evaluate()
	M.GetPriceInfo = getPriceInfo
	for _, entry in ipairs(Crafting.list) do if entry.recipe.id == 9001 then helm = entry end end
	if helm.status ~= "unchecked" then Fail("the helm without a search is " .. tostring(helm.status)) end
	Crafting.selected = helm
	Crafting:Refresh()
	Crafting:RecipeTooltip(helm, frame)
	if Crafting:Chosen(helm) then Fail("Make buy list is usable for an unchecked price") end
	Crafting.results[HELM] = saved
	-- Thresholds missed: the reason in the column and Make buy list anyway.
	M.db.craftMinMargin = 500
	Crafting:Evaluate()
	for _, entry in ipairs(Crafting.list) do if entry.recipe.id == 9001 then helm = entry end end
	Crafting.selected = helm
	Crafting:Refresh()
	if helm.status ~= "unprofitable" or not Crafting.ReasonText(helm) then Fail("no reason for the helm") end
	if Crafting.ranking.rows[1].cells[2].text:GetText() == "" then Fail("the reason is not in the column") end
	if helm.anyway then Crafting:MakeBuyList(helm) end
	-- The material menu: buy at a vendor and back.
	for _, row in ipairs(Crafting.materials.rows) do
		local script = row:GetScript("OnClick")
		if row.item and script then script(row, "RightButton") end
	end
	Crafting:ToggleVendor(BAR)
	if not M:IsVendorItem(BAR) then Fail("the vendor mark was not saved") end
	Crafting:ToggleVendor(BAR)
	M.db.craftMinMargin = 20
	-- The Sniper page with a buy list: its rows, the X and the Clear button.
	local Sniper = M.pages.Sniper
	local sniperFrame = CreateFrame("Frame", nil, UIParent)
	sniperFrame:SetSize(800, 420)
	Sniper:Create(sniperFrame)
	Sniper.targets:SetSize(800, 170)
	Sniper.targets:Layout()
	sniperFrame:Show()
	M:SetBuyList("crafting", { { itemID = ORE, quantity = 4, maxUnit = 3000, name = "Iron Ore" } })
	Sniper:Refresh()
	for _, row in ipairs(Sniper.targets.rows) do
		if row.item then
			local enter = row:GetScript("OnEnter")
			if enter then enter(row) end
		end
	end
	-- The name box: suggestions from the known names, a pick opens the editor.
	local edited
	local live, edit = Sniper.Live, Sniper.Edit
	Sniper.Live = function() return true end
	Sniper.Edit = function(_, row) edited = row end
	Sniper.names, Sniper.namesAt = Sniper.NameIndex({ { id = ORE, name = "Iron Ore", quality = 1 }, { id = BAR, name = "Iron Bar", quality = 1 } }), GetTime()
	Sniper.search:SetText("iron")
	Sniper:UpdateSuggest("iron")
	if #(Sniper.suggest.entries or {}) ~= 2 then Fail("no suggestions for iron") end
	Sniper:MoveSuggest(1)
	Sniper:PickSuggestion(Sniper.suggest.entries[Sniper.suggest.selected])
	if not (edited and edited.itemID == ORE) then Fail("a pick did not open the editor") end
	Sniper.Live, Sniper.Edit = live, edit
	Sniper.names = nil
	Sniper:Names()
	Sniper:ClearLists()
	if M:GetBuyList("crafting") then Fail("Clear buy list left the list") end
	-- The bottom tabs' fit runs (the window's size is unknown here: the
	-- full names; the widths and font objects are set without an error).
	local saved = M.tabs
	M.tabs = {}
	for _, name in ipairs({ "Shopping", "Selling", "Cancelling", "Sniper", "Crafting" }) do
		local tab = CreateFrame("Button", nil, UIParent)
		local label = tab:CreateFontString(nil, "OVERLAY")
		tab:SetFontString(label)
		M.tabs[name] = tab
	end
	M:FitTabs()
	M.tabs = saved
	Crafting:Refresh()
	Crafting:OnShow()
	Crafting:OnClosed()
	Crafting:Refresh()
	M:SetBuyList("crafting", nil)
	print(("crafting page smoke: drawn, %d recipes ranked, the helm %s"):format(3, helm.status))
end)
