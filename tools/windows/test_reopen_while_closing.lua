-- Offline test: a window opened again while it still closes stays open
-- (EldoUI/Core/Animation.lua, E:StaysOpen). Run from the repository root:
--   lua5.1 tools/windows/test_reopen_while_closing.lua
-- EldoUI's windows slide out for 0.22 s and hide after that, and are "shown"
-- until then. A key pressed twice, or a vendor closed and the next one
-- opened, asked IsShown: the open found the window shown and did nothing, or
-- the toggle closed it once more, and the window vanished (from EldoUI's
-- fixes, issues #69 to #73).
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) with
-- animations that run until the test ends them. Checked for the kit's window
-- and tool window, the error window, the trade log, the summon list, the
-- Loot Guide, the bag window, the bank window, the
-- minimap's button bin and the AFK screen: open, close and open again before
-- the slide ends leaves the window open, a toggle in that moment opens it,
-- and a close after that still closes it; a kit window that slides out as a
-- fight starts is gone at once and does not come back after it; no errors.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/windows/") or "./"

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

---------------------------------------------------------------------------
-- Animations that take time: Play starts one, FinishAnimations ends all and
-- runs their OnFinished (the slide-out hides the frame there).
---------------------------------------------------------------------------
local playing = {}
local NativeGroup = UIParent.CreateAnimationGroup
local CreateFrame = _G.CreateFrame
local function Timed(frame)
	rawset(frame, "CreateAnimationGroup", function(self, ...)
		local group = NativeGroup(self, ...)
		rawset(group, "Play", function(g) playing[g] = true end)
		rawset(group, "Stop", function(g) playing[g] = nil end)
		rawset(group, "IsPlaying", function(g) return playing[g] == true end)
		return group
	end)
	return frame
end
rawset(_G, "CreateFrame", function(...) return Timed(CreateFrame(...)) end)
local function FinishAnimations()
	local list = {}
	for group in pairs(playing) do list[#list + 1] = group end
	for _, group in ipairs(list) do
		if playing[group] then
			playing[group] = nil
			local done = group:GetScript("OnFinished")
			if done then done(group) end
		end
	end
end

local lockdown = false
rawset(_G, "InCombatLockdown", function() return lockdown end)

World.phase = "load"
World.LoadAddOn("EldoUI")
local E = World.addons.EldoUI.ns
-- The minimap's buttons are EldoUI's to place, and the AFK screen is on.
local buttons = E.db.blizzard and E.db.blizzard["minimap-buttons"]
if buttons then buttons.enabled, buttons.replace = true, true end
if E.db.modules.AFK then E.db.modules.AFK.enabled = true end
World.phase = "PLAYER_LOGIN"
World.loggedIn = true
World.Fire("PLAYER_LOGIN")
World.phase = "PLAYER_ENTERING_WORLD"
World.Fire("PLAYER_ENTERING_WORLD", true, false)
World.phase = "timers"
World.RunTimers(5)
World.phase = "test"
E.db.general.animations = true
FinishAnimations()

-- open, close, open again before the slide ends; then the same with the
-- toggle; then a close that is left alone.
local function Try(what, frame, open, close, toggle)
	open()
	Check(frame():IsShown(), what .. ": opens")
	FinishAnimations()
	close()
	Check(frame():IsShown(), what .. ": still shown while it slides out")
	open()
	FinishAnimations()
	Check(frame():IsShown(), what .. ": opened again while it closes, it stays")
	if toggle then
		open()
		FinishAnimations()
		close()
		toggle()
		FinishAnimations()
		Check(frame():IsShown(), what .. ": the toggle opens it again while it closes")
	end
	close()
	FinishAnimations()
	Check(not frame():IsShown(), what .. ": closes")
end

---------------------------------------------------------------------------
-- The window kit
---------------------------------------------------------------------------
local Kit = E.UIKit
local tool = Kit.CreateToolWindow("EldoUI_TestTool", { title = "Test", width = 300, height = 200 })
tool:Hide()
Try("tool window", function() return tool end, function() tool:Open() end, function() tool:Close() end, function() tool:Toggle() end)

-- Most modules open their tool window with Show.
Try("tool window opened with Show", function() return tool end, function() tool:Show() end, function() tool:Close() end)

local win = Kit.CreateTabbedWindow({ name = "EldoUI_TestWindow", title = "Test", store = function() return {} end,
	tabs = { { key = "one", title = "One", create = function(content) return CreateFrame("Frame", nil, content) end } } })
Try("kit window", function() return win.frame end, function() win:Open("one") end, function() win:Close() end, function() win:Toggle() end)

-- A fight starts while the window slides out: closed is closed.
win:Open("one")
FinishAnimations()
win:Close()
lockdown = true
World.Fire("PLAYER_REGEN_DISABLED")
Check(not win.frame:IsShown(), "kit window: a fight hides it at once, also while it slides out")
FinishAnimations()
lockdown = false
World.Fire("PLAYER_REGEN_ENABLED")
Check(not win.frame:IsShown(), "kit window: closed before the fight, it stays closed after it")
win:Open("one")
FinishAnimations()
lockdown = true
World.Fire("PLAYER_REGEN_DISABLED")
Check(not win.frame:IsShown(), "kit window: a fight hides an open one")
lockdown = false
World.Fire("PLAYER_REGEN_ENABLED")
Check(win.frame:IsShown(), "kit window: an open one comes back after the fight")
win:Close()
FinishAnimations()

---------------------------------------------------------------------------
-- The Loot Guide, the bags, the bin and the AFK screen
---------------------------------------------------------------------------
Try("error window", function() return _G.EldoUI_ErrorWindow end, function() E:ToggleErrorWindow(true) end, function() E:ToggleErrorWindow(false) end,
	function() E:ToggleErrorWindow() end)

-- The trade log, closed with its X.
local Trade = E.modules.Trade
Trade.UpdateTradeLog = function() end
Try("trade log", function() return Trade.tradeWindow end, function() Trade:ShowTradeLog() end, function() Trade.tradeWindow:Close() end)

local Raid = E.modules.RaidTools
Raid.active = true
rawset(_G, "IsInGroup", function() return true end)
local function Summons() return _G.EldoUI_SummonRoster end
Try("summon list", Summons, function() if not E:StaysOpen(Summons()) then Raid:ToggleSummonRoster() end end, function() Summons():Close() end,
	function() Raid:ToggleSummonRoster() end)

local LG = E.modules.LootGuide
Check(LG and LG.active, "the Loot Guide runs")
Try("Loot Guide", function() return EldoUILootGuide end, function() LG:Open() end, function() LG:Close() end, function() LG:Toggle() end)

local Bags = E.modules.Bags
Check(Bags and Bags.active and Bags.windows.bank and Bags.windows.bags, "the Bags module runs and has its windows")
Try("bank window", function() return Bags.windows.bank end, function() Bags:ToggleBank() end, function() Bags:ToggleBank() end)

-- The bag window with the game's bags closed and parked.
Bags.OwnBags = function() return true end
Bags.GameBagsParked = function() return true end
Bags.AnyBagOpen = function() return false end
Bags.CloseGameBags = function() end
Try("bag window", function() return Bags.windows.bags end, function() Bags:OpenBags() end, function() Bags:CloseBags() end, function() Bags:ToggleBags() end)

local Map = E.modules.Minimap
Check(Map and Map.active and Map.bin ~= nil, "the minimap's button bin exists")
Map.db.binMode = "drawer"
CreateFrame("Button", "LibDBIcon10_Test", Minimap)
local click = Map.binToggle and Map.binToggle:GetScript("OnClick")
Try("button bin", function() return Map.bin end, function() Map:OpenBin(true) end, function() Map:OpenBin(false) end,
	function() click(Map.binToggle, "LeftButton") end)

local AFK = E.modules.AFK
local away = false
rawset(_G, "UnitIsAFK", function() return away end)
AFK.CanShow = function() return true end
Check(AFK and AFK.active, "the AFK screen runs")
Try("AFK screen", function() return EldoUI_AFKScreen end, function() away = true AFK:Check() end, function() away = false AFK:Check() end)

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for index = 1, math.min(#errors, 20) do print("  " .. errors[index]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
