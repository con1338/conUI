-- Offline test: the small fixes taken over by hand from EldoUI 0.7.4005 to
-- 0.8.0003 (issues #69 to #73). Run from the repository root:
--   lua5.1 tools/qol/test_eldoui_080_fixes.lua
-- The larger ones have tests of their own (tools/loot, tools/mail,
-- tools/names, tools/windows, tools/farming). This starts all of EldoUI in
-- the offline game (tools/harness/wow.lua). Checked:
--   * Bag bar: Blizzard opens and closes its bar at a vendor or with an item
--     on the cursor and lays the buttons out itself; EldoUI's layout follows.
--   * Finder: "Turn off X" goes the way of "/eui x off", which asks for the
--     reload.
--   * Combat text: "Numbers over targets too" does not ask for a reload that
--     changes nothing (its text says relog).
--   * Details!: a box made before a style was picked takes the new size.
--   * Action bars and cooldown rows: an icon grayed for its cooldown gets its
--     color back when the cooldown runs out; the game sends no event then.
--   * Close Combat: action bar 7 ends below the consumables bar also where
--     the layout shrinks to a lower screen.
--   * Minimap: the button bin leaves a LibDBIcon button alone that another
--     addon's bin holds, and still takes the ones on the map.
--   * Map Notes: the button steps left of every button in the map's corner,
--     in whatever order they come, also of a wide one.
--   * Vendors: repairs and gray items are left to RepairBroker and LootPro
--     while those run, and the player can still pick EldoUI.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/qol/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
for _, name in ipairs({ "EldoUI_Locale_deDE" }) do World.AddAddon(name) end
World.Install()

CreateFrame("Frame", "BagsBar", UIParent)
rawset(_G, "MainMenuBarBagManager", { OnExpandBarChanged = function() end })

World.phase = "load"
World.LoadAddOn("EldoUI")
local E = World.addons.EldoUI.ns
-- LibDBIcon as other addons bring it.
local iconButtons = {}
local LibDBIcon = LibStub:NewLibrary("LibDBIcon-1.0", 1)
function LibDBIcon:GetButtonList()
	local names = {}
	for name in pairs(iconButtons) do names[#names + 1] = name end
	table.sort(names)
	return names
end
function LibDBIcon:GetMinimapButton(name) return iconButtons[name] end
local buttons = E.db.blizzard and E.db.blizzard["minimap-buttons"]
if buttons then buttons.enabled, buttons.replace = true, true end
World.phase = "PLAYER_LOGIN"
World.loggedIn = true
World.Fire("PLAYER_LOGIN")
World.phase = "PLAYER_ENTERING_WORLD"
World.Fire("PLAYER_ENTERING_WORLD", true, false)
World.phase = "timers"
World.RunTimers(5)
World.phase = "test"

-- Calls of owner[name] while fn runs.
local function Calls(owner, name, fn)
	local own, count, last = rawget(owner, name), 0, nil
	owner[name] = function(_, ...) count, last = count + 1, { ... } end
	fn()
	owner[name] = own
	return count, last or {}
end

---------------------------------------------------------------------------
-- Bag bar
---------------------------------------------------------------------------
local Micro = E.modules.MicroMenu
local Allowed = E.BlizzardAllowed
E.BlizzardAllowed = function(self, id, action) return id == "bag-bar" or Allowed(self, id, action) end
Micro.active = true
Micro:HookBags()
local holder = Micro.bagHolder
Micro.bagHolder = CreateFrame("Frame", nil, UIParent)
Micro.bagHolder:Show()
Check(Calls(Micro, "PlaceBagButtons", function() MainMenuBarBagManager:OnExpandBarChanged() end) == 1,
	"bag bar: laid out again after Blizzard opened or closed its bar")
Micro.bagHolder:Hide()
Check(Calls(Micro, "PlaceBagButtons", function() MainMenuBarBagManager:OnExpandBarChanged() end) == 0,
	"bag bar: nothing to lay out while EldoUI's bar is hidden")
Micro.bagHolder, E.BlizzardAllowed = holder, Allowed

---------------------------------------------------------------------------
-- Finder
---------------------------------------------------------------------------
local Finder = E.modules.Finder
local toggle
for _, entry in ipairs(Finder.providers.command.fn("Farming") or {}) do
	if entry.id == "toggle:Farming" then toggle = entry end
end
Check(toggle ~= nil, "finder: finds the Farming module's switch")
if toggle then
	local on = E.modules.Farming.db.enabled
	local asked, reason = Calls(E, "ShowReloadPrompt", function() toggle.open() end)
	Check(E.modules.Farming.db.enabled ~= on, "finder: the switch works")
	Check(asked == 1 and reason[1] ~= nil, "finder: turning a module off asks for the reload (" .. asked .. ")")
	E:SetModuleEnabled("Farming", true)
end

---------------------------------------------------------------------------
-- Combat text
---------------------------------------------------------------------------
local worldFont
local function Walk(list)
	for _, option in ipairs(type(list) == "table" and list or {}) do
		if type(option) == "table" then
			if option.key == "blizzard.worldFont" then worldFont = option end
			Walk(option.options)
			Walk(option.cog)
		end
	end
end
Walk(E.modules.CombatText.options)
Check(worldFont ~= nil and not worldFont.reload, "combat text: the numbers over targets ask for no reload")

---------------------------------------------------------------------------
-- Details!
---------------------------------------------------------------------------
local Integrations = E.modules.Integrations
local IsAddOnLoaded = C_AddOns.IsAddOnLoaded
local other = {}
rawset(C_AddOns, "IsAddOnLoaded", function(name)
	if other[name] then return true, true end
	return IsAddOnLoaded(name)
end)
other.Details = true
local details = Integrations.db.details
Integrations.active = true
details.enabled, details.move, details.size = true, true, true
details.width, details.height = 300, 200
pcall(Integrations.SetupDetails, Integrations)
local box
for name, proxy in pairs(Integrations.proxies) do if name:find("Details") and not name:find("2") then box = proxy end end
Check(box ~= nil and box:GetWidth() == 300, "Details!: its box has the size from the settings")
details.width, details.height = 420, 260
pcall(Integrations.SetupDetails, Integrations)
Check(box ~= nil and box:GetWidth() == 420 and box:GetHeight() == 260, "Details!: a new size shows on the box that is there")
other.Details = nil

---------------------------------------------------------------------------
-- Gray icons
---------------------------------------------------------------------------
local Bars = E.modules.ActionBars
local cooling = true
rawset(_G, "C_ActionBar", rawget(_G, "C_ActionBar") or World.Mock("C_ActionBar"))
rawset(_G.C_ActionBar, "GetActionCooldown", function() return { isActive = cooling, isOnGCD = false } end)
local button = CreateFrame("Button", nil, UIParent)
button.icon = button:CreateTexture()
button.cooldown = CreateFrame("Cooldown", nil, button)
rawset(button, "GetAction", function() return "action", 1 end)
local gray = false
rawset(button.icon, "SetDesaturated", function(_, on) gray = on and true or false end)
Bars.active, Bars.db.desaturateCooldown = true, true
Bars:UpdateDesaturation(button)
Check(gray, "action bars: an icon on cooldown is gray")
local function RunsOut(cooldown)
	local done = cooldown:GetScript("OnCooldownDone")
	if done then done(cooldown) end
	cooling = false
	World.RunTimers(3)
end
RunsOut(button.cooldown)
Check(not gray, "action bars: the color comes back when the cooldown runs out")

-- A row's icon, made by the rows' own code (CreateIcon, a local there).
local function Upvalue(fn, wanted, depth, seen)
	seen = seen or {}
	if type(fn) ~= "function" or seen[fn] or depth < 0 then return nil end
	seen[fn] = true
	for index = 1, 60 do
		local name, value = debug.getupvalue(fn, index)
		if not name then break end
		if name == wanted and value then return value end
		local inner = Upvalue(value, wanted, depth - 1, seen)
		if inner then return inner end
	end
end
local Rows = E.modules.CooldownManager
rawset(C_Spell, "GetSpellCooldown", function() return { isActive = cooling, isOnGCD = false } end)
rawset(C_Spell, "IsSpellUsable", function() return true end)
cooling = true
local CreateIcon = Upvalue(Rows.ApplyRows, "CreateIcon", 4)
local icon = CreateIcon and CreateIcon(CreateFrame("Frame", nil, UIParent))
if icon then
	icon.rowKey, icon.spellID, icon.itemID = "main", 100, nil
	local rowGray
	rawset(icon.icon, "SetDesaturated", function(_, on) rowGray = on and true or false end)
	Rows.active = true
	icon:Show()
	RunsOut(icon.cooldown)
	Check(rowGray == false, "cooldown rows: the state is read again when the cooldown runs out")
else
	Check(false, "cooldown rows: no icon to test")
end

---------------------------------------------------------------------------
-- The Close Combat layout: action bar 7 (two rows of six) under the
-- consumables bar. The spots shrink with the screen's height, the bars don't.
---------------------------------------------------------------------------
local cozy = E.layouts.EldoCozy1000
local barSeven = E.db.modules.ActionBars.bars[7]
local barHeight = math.ceil(barSeven.buttons / barSeven.perRow) * (barSeven.size + barSeven.spacing) - barSeven.spacing
local function Edge(name, side, ratio, height, screen)
	local point = cozy.points[name]
	local y = point[5] * ratio + (point[3] == "BOTTOM" and 0 or screen / 2)
	if point[1] == side then return y end
	return point[1] == "CENTER" and y + (side == "TOP" and height / 2 or -height / 2) or nil
end
for _, screen in ipairs({ 1440, 1200, 1080, 900 }) do
	local ratio = screen / 1440
	local top = Edge("EldoUI_ActionBar7", "TOP", ratio, barHeight, screen)
	local bottom = Edge("EldoUI_ConsumableBar", "BOTTOM", ratio, 0, screen)
	Check(top and bottom and bottom - top >= 4, ("Close Combat, %d units high: action bar 7 ends below the consumables bar (%.1f, %.1f)"):format(screen, top or -1, bottom or -1))
end

---------------------------------------------------------------------------
-- Minimap buttons
---------------------------------------------------------------------------
local Map = E.modules.Minimap
Map.db.binMode = "drawer"
local foreign = CreateFrame("Frame", "OtherAddonBin", UIParent)
-- The stand-in keeps a frame's first children; the game follows SetParent.
rawset(Minimap, "GetChildren", function(self)
	local list = {}
	for _, child in ipairs(self.__children) do if child:GetParent() == self then list[#list + 1] = child end end
	return unpack(list)
end)
iconButtons.Held = CreateFrame("Button", "LibDBIcon10_Held", foreign)
iconButtons.Free = CreateFrame("Button", "LibDBIcon10_Free", Minimap)
Map:OpenBin(true)
Check(iconButtons.Free:GetParent() == Map.bin, "button bin: takes a button from the map")
Check(iconButtons.Held:GetParent() == foreign, "button bin: leaves a button in another addon's bin")
Map:OpenBin(false)
Map:OpenBin(true)
Check(iconButtons.Free:GetParent() == Map.bin, "button bin: keeps its own button")
-- The other addon gathers it later.
iconButtons.Free:SetParent(foreign)
iconButtons.Free:SetPoint("CENTER", foreign, "CENTER", 7, 0)
World.RunTimers(2)
Map:CollectButtons()
Check(iconButtons.Free:GetParent() == foreign, "button bin: lets go of a button another addon's bin took")
iconButtons.Free:SetParent(Minimap)
Map:CollectButtons()
Check(iconButtons.Free:GetParent() == Map.bin, "button bin: takes it again once it is back on the map")
-- EldoUI's icon rail holds them too: that is no other addon.
-- (The map's own frame is not built here: only the rail is laid out.)
local LayoutCorners = Map.LayoutCorners
Map.overlay, Map.LayoutCorners = CreateFrame("Frame", nil, Minimap), Map.LayoutRail
Minimap:SetSize(200, 200)
Map.db.binMode = "rail"
Map:CollectButtons()
local rail = Map.rails[Map.db.railSide == "RIGHT" and "RIGHT" or "LEFT"]
Check(rail ~= nil and iconButtons.Free:GetParent() == rail, "icon rail: the button sits on it")
local function Slots()
	local count = 0
	for _, slot in ipairs(rail.order) do if slot:IsShown() then count = count + 1 end end
	return count
end
local slots = Slots()
Map:CollectButtons()
Check(slots > 0 and Slots() == slots and iconButtons.Free:GetParent() == rail, "icon rail: the button stays on it when the bin is laid out again")
Map.overlay, Map.LayoutCorners = nil, LayoutCorners
Map.db.binMode = "drawer"

---------------------------------------------------------------------------
-- The Map Notes button
---------------------------------------------------------------------------
local Notes = E.modules.MapNotes
local map = CreateFrame("Frame", "TestWorldMap", UIParent)
rawset(map, "GetCanvas", function() return map end)
rawset(map, "OnMapChanged", function() end)
map.ScrollContainer = CreateFrame("Frame", nil, map)
rawset(_G, "WorldMapFrame", map)
local function At(frame, left, top, width, height)
	rawset(frame, "GetLeft", function() return left end)
	rawset(frame, "GetRight", function() return left + width end)
	rawset(frame, "GetTop", function() return top end)
	frame:SetSize(width, height)
	return frame
end
At(map.ScrollContainer, 0, 600, 1000, 600)
-- Found in this order: the far one first, then the one in the corner.
At(CreateFrame("Button", nil, map), 930, 596, 32, 32)
At(CreateFrame("Button", nil, map), 966, 596, 32, 32)
if _G.EldoUI_MapNotesButton then rawset(_G, "EldoUI_MapNotesButton", nil) end
Notes:CreateButton(map)
local notes = _G.EldoUI_MapNotesButton
local function Right() return 1000 + (notes and notes.__points[1] and notes.__points[1][4] or 0) end
Check(notes ~= nil, "map notes: the button is there")
if notes then
	Check(Right() <= 930, "map notes: left of both buttons in the corner (" .. Right() .. ")")
	local wide = At(CreateFrame("Button", nil, map), 780, 598, 140, 24)
	map:GetScript("OnShow")(map)
	World.RunTimers(2)
	Check(Right() <= 780, "map notes: left of a wide button in its row (" .. Right() .. ")")
	wide:Hide()
	-- A bar over the whole width is a part of the map.
	At(CreateFrame("Frame", nil, map), 0, 598, 1000, 30)
	map:GetScript("OnShow")(map)
	World.RunTimers(2)
	Check(Right() > 800 and Right() <= 930, "map notes: a bar over the whole map does not push it away (" .. Right() .. ")")
end

---------------------------------------------------------------------------
-- Vendors
---------------------------------------------------------------------------
Check(not E:StandsBack("Merchant", "repair") and not E:StandsBack("Merchant", "selljunk"), "vendors: EldoUI repairs and sells on its own")
other.RepairBroker, other.LootPro = true, true
Check(E:StandsBack("Merchant", "repair") == true, "vendors: RepairBroker repairs while it runs")
Check(E:StandsBack("Merchant", "selljunk") == true, "vendors: LootPro sells the gray items while it runs")
other.RepairBroker, other.LootPro = nil, nil

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for index = 1, math.min(#errors, 20) do print("  " .. errors[index]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
