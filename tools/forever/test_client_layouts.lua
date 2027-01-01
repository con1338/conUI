-- Offline test: EldoUI's hooks and skins on Blizzard's windows work with the
-- live client 1.60.1 and with the next one, 1.60.2 (issue #73).
-- Run from the repository root:
--   lua5.1 tools/forever/test_client_layouts.lua 1.60.1
--   lua5.1 tools/forever/test_client_layouts.lua 1.60.2
-- Client 1.60.2 (test build 1.60.2.71567) rebuilt seven things EldoUI reads
-- or hooks, found by comparing Blizzard's code of both builds:
--   * the group finder's rows draw themselves with a method they copy from
--     LFGBrowseSearchEntryMixin; the global LFGBrowseSearchEntry_Update is
--     gone, so no row would be dimmed or marked any more;
--   * the taxi window's node buttons have their own OnEnter
--     (TaxiButtonMixin); TaxiNodeOnButtonEnter is gone, and with it the
--     flight time in the tooltip. The map picture is TaxiFrame.MapTexture,
--     not InsetBg, so the skin would have blanked the map, and the title
--     sits on the border frame the skin hides;
--   * the bank window lays its slots out in a paged grid
--     (BankPanel.PaginatedContainerGrid): the pools for bag slots and page
--     tabs and the panel's GenerateItemSlotsForSelectedTab are gone, so the
--     slots kept Blizzard's look;
--   * the list of error messages the game itself hides is called
--     BLOCK_LISTED_MESSAGE_TYPES, not BLACK_LISTED_MESSAGE_TYPES. Without
--     it EldoUI switches messages on that the game never shows once the
--     player turns its error filter off again;
--   * the day and night ring and the event button on the minimap cut a gap
--     into the map's edge (MinimapUtil.UpdateInsetForFrame), also while
--     EldoUI hides or has moved them, and the event button goes back to the
--     game's place after each OnShow;
--   * the Legacy level comes from C_LegacySystem.GetCurrentLegacyPoints; the
--     game's own Legacy window no longer reads the faction's renown;
--   * the death messages of Hardcore characters name the class at their end.
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua)
-- next to a model of these windows as the given client has them, written
-- after Blizzard's code of both builds, and uses them like a player: open,
-- point at, turn a page, search again. The checks are the same for both.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/forever/") or "./"
local CLIENT = arg and arg[1] or "1.60.2"
assert(CLIENT == "1.60.1" or CLIENT == "1.60.2", "client 1.60.1 or 1.60.2")
local NEXT = CLIENT == "1.60.2"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL (" .. CLIENT .. "): " .. what) end
end
local function Equal(got, want, what)
	Check(got == want, ("%s: got %s, want %s"):format(what, tostring(got), tostring(want)))
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
World.Install()
local function Set(name, value) rawset(_G, name, value) end
-- What the other client has, this one has not (the harness would answer).
local function Gone(...)
	for _, name in ipairs({ ... }) do Set(name, false) end
end

-- A frame whose regions can be listed and stripped, as the skin does it.
local function Window(name, parent)
	local frame = CreateFrame("Frame", name, parent or UIParent)
	local regions = {}
	rawset(frame, "GetRegions", function() return unpack(regions) end)
	local function Region(key, kind)
		local region = kind == "FontString" and frame:CreateFontString() or frame:CreateTexture()
		rawset(region, "GetDrawLayer", function() return "BACKGROUND" end)
		regions[#regions + 1] = region
		if key then rawset(frame, key, region) end
		return region
	end
	return frame, Region
end
local function Show(frame)
	frame:Show()
	local script = frame:GetScript("OnShow")
	if script then script(frame) end
end
local function Pool(list)
	return { EnumerateActive = function()
		local index = 0
		return function() index = index + 1 return list[index] end
	end }
end

---------------------------------------------------------------------------
-- The taxi window
---------------------------------------------------------------------------
local taxi, TaxiRegion = Window("TaxiFrame")
local nodes = { { "Stormwind", "CURRENT" }, { "Westfall", "REACHABLE" }, { "Darkshire", "REACHABLE" }, { "Booty Bay", "UNREACHABLE" } }
local tooltip = {}
rawset(GameTooltip, "AddLine", function(_, text) tooltip[#tooltip + 1] = tostring(text) end)
Set("NumTaxiNodes", function() return #nodes end)
Set("TaxiNodeGetType", function(index) return nodes[index] and nodes[index][2] or "NONE" end)
Set("TaxiNodeName", function(index) return nodes[index] and nodes[index][1] end)
Set("NUM_TAXI_BUTTONS", 0)
local art, map, title = TaxiRegion(nil)
local function GameEnter(button)
	tooltip = {}
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	GameTooltip:AddLine(TaxiNodeName(button:GetID()))
	GameTooltip:Show()
end
if NEXT then
	map = TaxiRegion("MapTexture")
	Gone("TaxiNodeOnButtonEnter")
	local border, BorderRegion = Window(nil, taxi)
	rawset(taxi, "NineSlice", border)
	rawset(taxi, "InsetBg", false)
	art = BorderRegion("TopEdge")
	title = BorderRegion("Text", "FontString")
	Set("TaxiButtonMixin", { OnEnter = GameEnter })
else
	map = TaxiRegion("InsetBg")
	rawset(taxi, "NineSlice", false)
	rawset(taxi, "MapTexture", false)
	title = TaxiRegion("TitleText", "FontString")
	Gone("TaxiButtonMixin")
	Set("TaxiNodeOnButtonEnter", GameEnter)
end
-- TaxiFrame's OnShow: makes the node buttons it has not got yet.
local function MakeTaxiButtons(count)
	for index = NUM_TAXI_BUTTONS + 1, count do
		local button = CreateFrame("Button", "TaxiButton" .. index, UIParent)
		button:SetID(index)
		if NEXT then
			Mixin(button, TaxiButtonMixin)
			button:SetScript("OnEnter", button.OnEnter)
		else
			button:SetScript("OnEnter", function(self) TaxiNodeOnButtonEnter(self) end)
		end
	end
	Set("NUM_TAXI_BUTTONS", math.max(NUM_TAXI_BUTTONS, count))
end
local function FlightLines(index)
	local button = _G["TaxiButton" .. index]
	button:GetScript("OnEnter")(button)
	local count = 0
	for _, line in ipairs(tooltip) do if line:find("Flight time", 1, true) then count = count + 1 end end
	return count
end
MakeTaxiButtons(2) -- a flight master was open before EldoUI set its hook

---------------------------------------------------------------------------
-- The bank window
---------------------------------------------------------------------------
local SLOTS = { { 11, 1 }, { 11, 2 }, { 12, 1 }, { 12, 2 } }
local items = { ["11:1"] = 4, ["12:2"] = 3 } -- "tab:slot" = quality
rawset(C_Container, "GetContainerItemInfo", function(tab, slot)
	local quality = items[tab .. ":" .. slot]
	return quality and { quality = quality, hyperlink = "item:1", isBound = true } or nil
end)
rawset(C_Container, "GetContainerItemQuestInfo", function() return {} end)
local bank = Window("BankFrame")
bank:Hide()
local panel = Window(nil, bank)
rawset(bank, "BankPanel", panel)
rawset(bank, "TabSystem", false)
rawset(panel, "PurchasePrompt", false)
rawset(panel, "PurchaseTab", false)
rawset(panel, "MoneyFrame", false)
rawset(panel, "AutoDepositFrame", false)
Set("BankFramePurchaseButton", CreateFrame("Button", nil, panel))
local free, slots, bags = {}, {}, {}
local function SlotButton()
	local button = table.remove(free)
	if button then return button end
	button = CreateFrame("ItemButton", nil, panel)
	rawset(button, "Background", button:CreateTexture())
	rawset(button, "GetBankTabID", function(self) return self.tab end)
	rawset(button, "GetContainerSlotID", function(self) return self.slot end)
	rawset(button, "Refresh", function(self)
		-- 1.60.2 tints the background; the color's alpha may be the region's.
		if NEXT then self.Background:SetAlpha(1) end
	end)
	return button
end
local function BagButton()
	local button = CreateFrame("ItemButton", nil, bank)
	rawset(button, "Background", button:CreateTexture())
	return button
end
local function Fill(from, to)
	for _, button in ipairs(slots) do free[#free + 1] = button end
	for index in ipairs(slots) do slots[index] = nil end
	for index = from, to do
		local button = SlotButton()
		button.tab, button.slot = SLOTS[index][1], SLOTS[index][2]
		slots[#slots + 1] = button
		button:Refresh()
	end
end
local Turn -- the game shows the slots from..to
if NEXT then
	local grid = CreateFrame("Frame", nil, panel)
	rawset(panel, "PaginatedContainerGrid", grid)
	rawset(panel, "EnumerateValidItems", function() return Pool(slots).EnumerateActive() end)
	rawset(panel, "RefreshAllItemsForSelectedTab", function() end)
	rawset(panel, "GenerateItemSlotsForSelectedTab", false)
	rawset(panel, "RefreshBankTabs", false)
	rawset(panel, "bankTabPool", false)
	rawset(bank, "RefreshBagButtons", false)
	rawset(bank, "RefreshPageTabs", false)
	rawset(bank, "itemButtonBagPool", false)
	rawset(bank, "bankPageTabPool", false)
	rawset(panel, "TopBackgroundStripHost", CreateFrame("Frame", nil, panel))
	rawset(panel, "BankDivider", panel:CreateTexture())
	rawset(grid, "EnumerateValidHeaders", function() return Pool(bags).EnumerateActive() end)
	rawset(grid, "OnPagedFramesUpdate", function() end)
	Turn = function(from, to)
		if #bags == 0 then bags[1], bags[2] = BagButton(), BagButton() end
		Fill(from, to)
		if grid.registered then grid.registered(grid) end
	end
	-- The grid registers its method when it is shown.
	bank:SetScript("OnShow", function() grid.registered = grid.OnPagedFramesUpdate Turn(1, 2) end)
else
	rawset(panel, "PaginatedContainerGrid", false)
	rawset(panel, "EnumerateValidItems", function() return Pool(slots).EnumerateActive() end)
	rawset(panel, "TopBackgroundStripHost", false)
	rawset(panel, "BankDivider", false)
	rawset(panel, "GenerateItemSlotsForSelectedTab", function(self) Fill(self.from, self.to) end)
	rawset(panel, "RefreshAllItemsForSelectedTab", function() for _, button in ipairs(slots) do button:Refresh() end end)
	rawset(bank, "itemButtonBagPool", Pool(bags))
	rawset(bank, "bankPageTabPool", Pool({}))
	rawset(bank, "RefreshBagButtons", function() if #bags == 0 then bags[1], bags[2] = BagButton(), BagButton() end end)
	Turn = function(from, to)
		panel.from, panel.to = from, to
		panel:GenerateItemSlotsForSelectedTab()
	end
	bank:SetScript("OnShow", function() bank:RefreshBagButtons() Turn(1, 2) end)
end

---------------------------------------------------------------------------
-- The group finder's Browse page
---------------------------------------------------------------------------
CreateFrame("Frame", "LFGParentFrame", UIParent)
local browse = CreateFrame("Frame", "LFGBrowseFrame", LFGParentFrame)
local rows, listings = {}, {}
rawset(browse, "ScrollBox", CreateFrame("Frame", nil, browse))
rawset(browse.ScrollBox, "ForEachFrame", function(_, fn) for _, row in ipairs(rows) do fn(row) end end)
rawset(browse, "results", {})
rawset(C_LFGList, "GetSearchResultInfo", function(id) return listings[id] end)
rawset(C_LFGList, "GetSearchResultPlayerInfo", function() return nil end)
rawset(C_LFGList, "GetActivityInfoTable", function(id)
	return { fullName = "Dungeon " .. id, shortName = "Dungeon " .. id, minLevel = 1, maxLevel = 60, categoryID = 2 }
end)
Set("LFGBrowseUtil_SortSearchResults", function() end)
local drawn = 0
local function DrawRow() drawn = drawn + 1 end
if NEXT then
	Gone("LFGBrowseSearchEntry_Update")
	Set("LFGBrowseSearchEntryMixin", { Update = DrawRow })
else
	Gone("LFGBrowseSearchEntryMixin")
	Set("LFGBrowseSearchEntry_Update", DrawRow)
end
local function MakeRow(id)
	local row = CreateFrame("Button", nil, browse.ScrollBox)
	row.resultID = id
	if NEXT then Mixin(row, LFGBrowseSearchEntryMixin) end
	rows[#rows + 1] = row
	return row
end
local function Draw(row)
	if NEXT then row:Update() else LFGBrowseSearchEntry_Update(row) end
end
for id = 1, 3 do
	listings[id] = { leaderName = "Leader" .. id, numMembers = 1, hasSelf = false, activityIDs = { id }, activityID = id, age = 10 }
end
local early = MakeRow(1) -- a row the page made before EldoUI set its hook

---------------------------------------------------------------------------
-- The game's list of hidden error messages
---------------------------------------------------------------------------
Set("LE_GAME_ERR_SPELL_COOLDOWN", 51)
Set("LE_GAME_ERR_SPELL_NOT_READY_YET", 52)
local hiddenByGame = { [51] = true }
Set("BLACK_LISTED_MESSAGE_TYPES", not NEXT and hiddenByGame or nil)
Set("BLOCK_LISTED_MESSAGE_TYPES", NEXT and hiddenByGame or nil)
rawset(UIErrorsFrame, "SetMessageTypeEnabled", function(_, messageType, enabled) hiddenByGame[messageType] = not enabled end)

---------------------------------------------------------------------------
-- The minimap's day and night ring and event button
---------------------------------------------------------------------------
local container = CreateFrame("Frame", nil, MinimapCluster)
rawset(MinimapCluster, "MinimapContainer", container)
local diel = CreateFrame("Frame", nil, container)
rawset(MinimapCluster, "DielFrame", diel)
local event = CreateFrame("Button", nil, MinimapBackdrop)
rawset(MinimapBackdrop, "ExternalEventURLButton", event)
event:Hide()
for _, frame in ipairs({ event, diel }) do -- no Edit Mode systems: plain methods only
	for _, method in ipairs({ "SetPointBase", "ClearAllPointsBase", "SetScaleBase" }) do rawset(frame, method, false) end
end
local zoom = 0
rawset(Minimap, "GetZoom", function() return zoom end)
rawset(Minimap, "SetZoom", function(_, level) zoom = level end)
local gaps = {} -- id -> true while the map's edge has a gap for it
rawset(MinimapCluster, "ApplyExternalEventURLButtonAnchor", function()
	event:SetScale(1.25)
	event:ClearAllPoints()
	event:SetPoint("TOPLEFT", 11, -22)
end)
if NEXT then
	rawset(C_Minimap, "ClearMinimapInsetInfo", function(id) gaps[id] = nil end)
	rawset(C_Minimap, "SetMinimapInsetInfo", function(id) gaps[id] = true end)
	Set("MinimapUtil", { UpdateInsetForFrame = function(frame, id)
		if frame:IsShown() then C_Minimap.SetMinimapInsetInfo(id) else C_Minimap.ClearMinimapInsetInfo(id) end
	end })
else
	rawset(C_Minimap, "ClearMinimapInsetInfo", false)
	rawset(C_Minimap, "SetMinimapInsetInfo", false)
	Set("MinimapUtil", {})
end
-- diel.lua's SetDielFrameTransform and the event button's UpdateTransform:
-- both run whenever the map's scale changes ("Minimap.OnScaleUpdated").
local function MapScaled()
	MinimapCluster:ApplyExternalEventURLButtonAnchor()
	if not NEXT then return end
	MinimapUtil.UpdateInsetForFrame(diel, "CamelotDielFrame", 0.88, true)
	if event:IsShown() then MinimapUtil.UpdateInsetForFrame(event, "ExternalEventURLMinimapButton", 0.83, true) end
end
-- The event button's Refresh: in 1.60.2 it goes on after the OnShow.
local function EventStarts()
	Show(event)
	if NEXT then
		MinimapCluster:ApplyExternalEventURLButtonAnchor()
		MinimapUtil.UpdateInsetForFrame(event, "ExternalEventURLMinimapButton", 0.83, true)
	end
end
MapScaled() -- the game draws its map before EldoUI loads

---------------------------------------------------------------------------
-- The Legacy level
---------------------------------------------------------------------------
Set("Constants", setmetatable({ LegacyConsts = { LEGACY_REWARD_TRACK_FACTION_ID = 2700 } }, { __index = Constants }))
-- What 1.60.2 still answers to the old question is not known; the model says
-- 0, so a level read the old way shows.
Set("C_MajorFactions", { GetCurrentRenownLevel = function() return NEXT and 0 or 17 end })
Set("C_LegacySystem", NEXT and { GetCurrentLegacyPoints = function() return 17 end } or false)

---------------------------------------------------------------------------
-- The death messages of Hardcore characters (GlobalStrings of both builds)
---------------------------------------------------------------------------
local END_OLD, END_NEXT = "They were level %d", "They were a level %d %s"
for key, text in pairs({
	CREATURE = "has been slain by a %s in %s! ", PVP = "has been slain by %s in %s! ", DUEL = "has been slain in a duel by %s in %s! ",
	DROWNING = "drowned to death in %s! ", FALLING = "fell to their death in %s! ", FATIGUE = "died of fatigue in %s! ",
	FIRE = "was burnt to death by fire in %s! ", LAVA = "was burnt to a crisp by lava in %s! ", SLIME = "was slimed to death in %s! ",
}) do
	Set("HARDCORE_CAUSEOFDEATH_" .. key, "|Hplayer:%s|h[%s]|h " .. text .. (NEXT and END_NEXT or END_OLD))
end
Set("HARDCORE_CAUSEOFDEATH_NONE", "|Hplayer:%s|h[%s]|h " .. (NEXT and "has died as a level %d %s" or "has died at level %d"))
Set("LOCALIZED_CLASS_NAMES_MALE", { WARRIOR = "Krieger", MAGE = "Magier" })
Set("LOCALIZED_CLASS_NAMES_FEMALE", { WARRIOR = "Kriegerin", MAGE = "Magierin" })

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
World.phase = "load"
World.LoadAddOn("EldoUI")
local E = World.addons.EldoUI.ns
World.phase = "PLAYER_LOGIN"
World.loggedIn = true
World.Fire("PLAYER_LOGIN")
World.phase = "PLAYER_ENTERING_WORLD"
World.Fire("PLAYER_ENTERING_WORLD", true, false)
World.phase = "timers"
World.RunTimers(5)
World.phase = "ADDON_LOADED"
-- The game loads the group finder on demand.
World.addons.Blizzard_GroupFinder_VanillaStyle = { name = "Blizzard_GroupFinder_VanillaStyle", meta = {}, files = {}, demand = true }
table.insert(World.addonList, "Blizzard_GroupFinder_VanillaStyle")
World.LoadAddOn("Blizzard_GroupFinder_VanillaStyle")
World.RunTimers(3)
World.phase = "test"

local function Element(id, values)
	for key, value in pairs(values) do E:SetBlizzardElement(id, key, value, true) end
	World.RunTimers(3)
end

-- Taxi window: the flight time once per tooltip, on buttons made before and
-- after the hook, only for places you can fly to; the map stays.
Element("flight-map", { enabled = true, improve = true, skin = true, hide = false })
E.modules.Maps.db.flight.flightTimes = true
E.modules.Maps:RefreshFlight()
MakeTaxiButtons(#nodes)
Equal(FlightLines(2), 1, "a node button made before the hook has one flight time")
Equal(FlightLines(3), 1, "a node button made after the hook has one flight time")
Equal(FlightLines(1), 0, "the place you stand at has no flight time")
Equal(FlightLines(4), 0, "a place out of reach has no flight time")
E.modules.Maps:RefreshFlight()
Equal(FlightLines(2) + FlightLines(3), 2, "applying the settings again adds no second line")
Check(E:GetSkin(taxi, "panel") ~= nil, "the taxi window has the EldoUI look")
Equal(map:GetAlpha(), 1, "the map picture stays")
Equal(art:GetAlpha(), 0, "the window's own art is gone")
Equal(title:GetAlpha(), 1, "the title stays")
if NEXT then Equal(taxi.NineSlice:GetAlpha(), 1, "the frame that carries the title stays") end

-- Bank: every slot has EldoUI's border in its item's color, also after a
-- page turn and a changed item; the bag slots are flat.
Element("bank", { enabled = true, replace = false, hide = false, skin = true, move = false })
local M = E.modules.Bags
Check(M and M.active, "the Bags module runs")
Show(bank)
World.RunTimers(2)
local function Border(index)
	local parts = M.BlizzardSlotParts(slots[index])
	if not (parts and parts.edge:IsShown()) then return "no border" end
	return ("%.2f %.2f %.2f"):format(parts.edge:GetBackdropBorderColor())
end
local function Want(quality)
	local r, g, b
	if quality then r, g, b = M.BorderColor(quality, false) else r, g, b = unpack(E.media.borderColor) end
	return ("%.2f %.2f %.2f"):format(r, g, b)
end
rawset(C_Item, "GetItemQualityColor", function(quality) return quality / 10, 0.5, 1 - quality / 10 end)
Turn(1, 2)
Equal(Border(1), Want(4), "the first slot shows its item's border")
Equal(Border(2), Want(nil), "an empty slot has the plain border")
Equal(slots[1].Background:GetAlpha(), 0, "the slot's own background is gone")
Turn(3, 4)
Equal(Border(1), Want(nil), "after a page turn the empty slot has the plain border")
Equal(Border(2), Want(3), "after a page turn the item's border is right")
items["12:1"], items["12:2"] = 2, nil
for _, button in ipairs(slots) do button:Refresh() end
Equal(Border(1), Want(2), "an item put into the bank gets its border")
Equal(Border(2), Want(nil), "an item taken out leaves the plain border")
Equal(slots[1].Background:GetAlpha(), 0, "a refresh does not bring the background back")
Equal(#bags, 2, "the window has its bag slots")
for index, button in ipairs(bags) do Equal(button.Background:GetAlpha(), 0, "bag slot " .. index .. " is flat") end
if NEXT then
	Equal(panel.TopBackgroundStripHost:GetAlpha(), 0, "the strip behind the search box is gone")
	Equal(panel.BankDivider:GetAlpha(), 0, "the divider is gone")
end
-- More slots than before: the game makes new buttons for them.
Turn(1, 4)
Equal(Border(1), Want(4), "a larger page: slot 1")
Equal(Border(4), Want(nil), "a larger page: slot 4, a button made just now")

-- Group finder: a row is styled each time the game draws it.
Element("group-finder", { enabled = true, improve = true, hide = false })
local styled = {}
local late = MakeRow(2)
for _, row in ipairs(rows) do
	rawset(row, "SetAlpha", function(self, alpha) styled[self] = (styled[self] or 0) + 1 self.__alpha = alpha end)
end
local before = drawn
Draw(early)
Draw(late)
Equal(drawn, before + 2, "the game's own drawing still runs")
Check((styled[early] or 0) >= 1, "a row made before the hook is styled when it is drawn")
Check((styled[late] or 0) >= 1, "a row made after the hook is styled when it is drawn")
styled = {}
Element("group-finder", { improve = true })
styled = {}
Draw(late)
Equal(styled[late], 1, "applying the settings again styles a row once per drawing")

-- Error text: the filter off again leaves the game's own list as it was.
Element("ui-errors", { enabled = true, hide = true })
local N = E.modules.Notifications
N.db.errors.mode = "filter"
N.db.errors.categories.cooldown = true
N:UpdateErrorFilter(false)
Equal(hiddenByGame[51], true, "the filter hides the cooldown message")
Equal(hiddenByGame[52], true, "the filter hides the not-ready message")
N.db.errors.mode = "off"
N:UpdateErrorFilter(false)
Equal(hiddenByGame[51], true, "a message the game hides itself stays hidden")
Equal(hiddenByGame[52], false, "a message the game shows comes back")

-- Minimap: no gap in the edge where EldoUI hides the ring or has moved the
-- event button, whatever the game draws again; the gaps come back with
-- Blizzard's map. 1.60.1 knows no gaps, and nothing may miss them there.
local Map = E.modules.Minimap
Check(Map and Map.active, "the Minimap module runs")
local function Gaps() return (gaps.CamelotDielFrame and "ring " or "") .. (gaps.ExternalEventURLMinimapButton and "event" or "") end
local function Place() local point = event:GetPoint(1) return point .. " " .. event:GetScale() end
Map.db.buttons.event, Map.db.iconScale = "LEFT", 0.9
Element("minimap-buttons", { enabled = true, move = true, hide = true, skin = true })
Element("minimap", { enabled = true, replace = true, hide = false, skin = false, move = false, improve = true })
Equal(Map.mode, "replace", "EldoUI draws the minimap")
Equal(Gaps(), "", "EldoUI's map: no gap after the start")
MapScaled()
Equal(Gaps(), "", "EldoUI's map: no gap after the map was scaled")
EventStarts()
World.RunTimers(1)
Equal(Gaps(), "", "EldoUI's map: no gap when an event starts")
Equal(Place(), "LEFT 0.9", "the event button sits where the player put it")
MapScaled()
World.RunTimers(1)
Equal(Place(), "LEFT 0.9", "the event button stays there after the map was scaled")
Element("minimap", { replace = false, skin = true })
Equal(Map.mode, "keep", "Blizzard's map with EldoUI's border")
MapScaled()
Equal(Gaps(), "", "the border hides the ring: no gap")
Element("minimap", { skin = false })
Equal(Gaps(), NEXT and "ring " or "", "Blizzard's map: the ring has its gap again")
Element("minimap-buttons", { enabled = false })
World.RunTimers(1)
Equal(Gaps(), NEXT and "ring event" or "", "Blizzard's buttons: the event button has its gap again")
MapScaled()
Equal(Gaps(), NEXT and "ring event" or "", "Blizzard's map: the gaps stay")
Equal(Place(), "TOPLEFT 1.25", "the event button is left to the game again")

-- Legacy: the level the game's own window shows.
Equal(E.modules.Legacy:Level(), 17, "the Legacy level")
Equal(E.modules.Legacy:Unlocked(), true, "Legacy is unlocked")

-- Deaths: name, level, zone and killer as before, and the class where the
-- game names it, in the client's language.
local Parse = E.Hardcore.ParseMessage
E.Hardcore.ResetPatterns()
local function Died(text, level, class)
	local line = "|Hplayer:Aldara-Ragefire|h[Aldara]|h " .. text
	if NEXT then return line:gsub("$END", ("They were a level %d %s"):format(level, class)) end
	return line:gsub("$END", ("They were level %d"):format(level))
end
local function Read(line, class, what)
	local death = Parse((line))
	Equal(death.raw, nil, what .. ": the message is understood")
	Equal(death.class, NEXT and class or nil, what .. ": class")
	return death
end
local death = Read(Died("has been slain by a Defias Pillager in Westfall! $END", 14, "Krieger"), "WARRIOR", "slain")
Equal(death.name, "Aldara", "slain: name")
Equal(death.level, 14, "slain: level")
Equal(death.zone, "Westfall", "slain: zone")
Equal(death.killer, "Defias Pillager", "slain: killer")
Equal(death.cause, "CREATURE", "slain: cause")
death = Read(Died("drowned to death in The Great Sea! $END", 60, "Magierin"), "MAGE", "drowned")
Equal(death.level, 60, "drowned: level")
Equal(death.zone, "The Great Sea", "drowned: zone")
death = Read(NEXT and "|Hplayer:Aldara|h[Aldara]|h has died as a level 9 Kriegerin" or "|Hplayer:Aldara|h[Aldara]|h has died at level 9", "WARRIOR", "died")
Equal(death.level, 9, "died: level")
Equal(death.cause, "NONE", "died: cause")
death = Read(Died("fell to their death in Mulgore! $END", 5, "Gaukler"), nil, "an unknown class name")
Equal(death.level, 5, "an unknown class name: level")

for _, entry in ipairs(World.errors) do Check(false, "error in " .. entry.phase .. ": " .. entry.message) end
print(("client %s: %d checks passed, %d failed"):format(CLIENT, passed, failed))
os.exit(failed == 0 and 0 or 1)
