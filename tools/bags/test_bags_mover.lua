-- Offline test for moving the bag window (EldoUI/Modules/Bags/Core.lua,
-- M:CreateWindow and M:BagsOnMover; EldoUI/Core/Movers.lua, CreateMover's
-- `combat` and `under`). Run from the repository root:
--   lua5.1 tools/bags/test_bags_mover.lua
-- Reported on 29.11.2026: "/conui move" did not move the bag window. The
-- window sits on the Bags mover, but move mode opens in Combat mode, which
-- left that mover out: its box showed only under All frames (as the
-- tooltip's did, C12, and the coordinate box's, F25).
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua).
-- Checked: with EldoUI's bag window, or Blizzard's bags with Move, the Bags
-- mover is part of Combat mode and gets its box when move mode opens; with
-- Blizzard's bags untouched, only skinned, or the module off it stays under
-- All frames; the Bank mover stays under All frames; the bag window hangs
-- from the anchor and the anchor from the mover; the Bags box lies a level
-- under the other boxes (mouse and fill) with its name at its top, comes on
-- top while it is dragged and goes back under after; the Bank box keeps the
-- others' level (the guild bank box shares its corner); a broken combat
-- rule reports its error once and leaves the box under All frames; the
-- Windows tab's "Move the bags" and "Move the bank" open move mode with
-- their box selected and hide while no window sits on the mover; no errors.
-- Found by the independent review: the right chat and Details! cover the
-- middle of the bag box in the layouts, so its name moved to the top.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/bags/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
for _, name in ipairs({ "EldoUI_Locale_daDK", "EldoUI_Locale_deDE" }) do World.AddAddon(name) end
World.Install()

-- The game gives a new frame its parent's level plus one; the offline game
-- leaves every frame at 1. The boxes' layering is checked below, so this
-- test makes frames the game's way (before EldoUI loads and keeps the name).
local MakeFrame = CreateFrame
CreateFrame = function(kind, name, parent, ...)
	local frame = MakeFrame(kind, name, parent, ...)
	if type(parent) == "table" and parent.GetFrameLevel then frame:SetFrameLevel(parent:GetFrameLevel() + 1) end
	return frame
end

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
World.phase = "test"

local M = E.modules.Bags
Check(M and M.active, "the Bags module runs")
local bagsMover, bankMover = E.movers.EldoUI_BagsAnchor, E.movers.EldoUI_BankAnchor
Check(bagsMover ~= nil and bankMover ~= nil, "the Bags and Bank movers exist")

-- The element switches as the Bags page's Mode sets them (SetMode), written
-- straight into the profile: the rule reads them each time it is asked.
local bags = E.db.blizzard["bags-containers"]
local bank = E.db.blizzard.bank
Check(bags ~= nil and bank ~= nil, "the saved settings have the bags' and the bank's elements")
local function BagsSwitches(enabled, replace, skin, move)
	bags.enabled, bags.replace, bags.hide, bags.skin, bags.move = enabled, replace, false, skin, move
end
local function BankSwitches(enabled, replace, skin, move)
	bank.enabled, bank.replace, bank.hide, bank.skin, bank.move = enabled, replace, false, skin, move
end
-- Does a bag window sit on the Bags mover? (nil before the rule existed)
local function OnMover() return M.BagsOnMover ~= nil and M:BagsOnMover() end

---------------------------------------------------------------------------
-- Combat mode, the view move mode opens in
---------------------------------------------------------------------------
-- EldoUI window (the player's own setup).
BagsSwitches(true, true, false, false)
BankSwitches(true, true, false, false)
Check(OnMover(), "EldoUI window: the bag window sits on the Bags mover")
Check(E:IsCombatMover("EldoUI_BagsAnchor"), "EldoUI window: the Bags mover is part of Combat mode")
Check(not E:IsCombatMover("EldoUI_BankAnchor"), "the Bank mover stays out of Combat mode")

E:ToggleMoveMode(true)
Check(E:IsMoveMode() and E:GetMoveView() == "combat", "move mode opens in Combat mode")
Check(E:MoverInMoveView(bagsMover) and bagsMover.overlay:IsShown(), "move mode's first view shows the Bags box")
Check(not bankMover.overlay:IsShown(), "Combat mode leaves the Bank box out")
E:SetMoveView("all")
Check(bagsMover.overlay:IsShown() and bankMover.overlay:IsShown(), "All frames shows both boxes")
E:ToggleMoveMode(false)
Check(not bagsMover.overlay:IsShown(), "the box goes with move mode")

-- Blizzard's bags with Skin and Move: they sit on the mover too.
BagsSwitches(true, false, true, true)
Check(OnMover() and E:IsCombatMover(bagsMover), "Blizzard's bags with Move: the Bags mover is part of Combat mode")
-- Skin without Move, and Blizzard's bags untouched: the mover holds nothing.
BagsSwitches(true, false, true, false)
Check(not OnMover() and not E:IsCombatMover(bagsMover), "Blizzard's bags without Move: the Bags mover stays out of Combat mode")
BagsSwitches(false, true, false, false)
Check(not OnMover() and not E:IsCombatMover(bagsMover), "Blizzard's bags untouched: the Bags mover stays out of Combat mode")
-- Hide without Replace: no window at all.
BagsSwitches(true, false, false, true)
bags.hide = true
Check(not OnMover(), "Blizzard's bags hidden: no window on the Bags mover")
BagsSwitches(true, true, false, false)
M.active = false
Check(not E:IsCombatMover(bagsMover), "the Bags module off: the Bags mover stays out of Combat mode")
M.active = true

---------------------------------------------------------------------------
-- The window follows the mover
---------------------------------------------------------------------------
local window, anchor = M.frame, _G.EldoUI_BagsAnchor
local _, windowTo = window:GetPoint(1)
local _, anchorTo = anchor:GetPoint(1)
Check(windowTo == anchor, "the bag window hangs from its anchor")
Check(bagsMover.frame == anchor and anchorTo == bagsMover, "the anchor sits on the Bags mover")

---------------------------------------------------------------------------
-- The bag box lies under the others
---------------------------------------------------------------------------
local other = E.movers.EldoUI_Tooltip or E.movers.EldoUI_Minimap
Check(other ~= nil, "another mover to compare with")
local function Under(mover)
	return mover:GetFrameLevel() < other:GetFrameLevel() and mover.overlay:GetFrameLevel() < other.overlay:GetFrameLevel()
end
local function OnTop(mover)
	return mover:GetFrameLevel() > other:GetFrameLevel() and mover.overlay:GetFrameLevel() > other.overlay:GetFrameLevel()
end
if other then
	Check(Under(bagsMover), "the Bags box (the mouse and its fill) is under the other boxes")
	Check(bagsMover:GetFrameLevel() >= 0, "the Bags box: a valid frame level")
	Check(bagsMover:GetFrameStrata() == other:GetFrameStrata(), "the Bags box: the same layer as the other boxes")
	Check(select(1, bagsMover.overlay.text:GetPoint(1)) == "TOP", "the Bags box has its name at its top")
	Check(select(1, other.overlay.text:GetPoint(1)) == "CENTER", "the other boxes keep their name in the middle")
	Check(bankMover:GetFrameLevel() == other:GetFrameLevel() and bankMover.overlay:GetFrameLevel() == other.overlay:GetFrameLevel(),
		"the Bank box keeps the other boxes' level")

	-- Dragged, it comes on top; dropped, it goes back under.
	E:ToggleMoveMode(true)
	local DragStart = bagsMover:GetScript("OnDragStart")
	DragStart(bagsMover)
	Check(bagsMover.dragging and OnTop(bagsMover), "the Bags box comes on top while it is dragged")
	E:EndMoverDrag(bagsMover)
	Check(not bagsMover.dragging and Under(bagsMover), "dropped, the Bags box goes back under the others")
	E:SetMoverLocked("EldoUI_BagsAnchor", true)
	DragStart(bagsMover)
	Check(not bagsMover.dragging and Under(bagsMover), "locked, the Bags box stays under")
	E:SetMoverLocked("EldoUI_BagsAnchor", false)
	E:ToggleMoveMode(false)
end

---------------------------------------------------------------------------
-- A rule that breaks
---------------------------------------------------------------------------
local holder = CreateFrame("Frame", "EldoUI_TestBrokenRule", UIParent)
holder:SetSize(40, 40)
E:CreateMover(holder, "EldoUI_TestBrokenRule", "Broken rule", { "CENTER", "UIParent", "CENTER", 0, 0 },
	{ combat = function() error("broken rule") end })
local before = #World.errors
Check(not E:IsCombatMover("EldoUI_TestBrokenRule"), "a broken combat rule leaves the box under All frames")
local reported = #World.errors > before and World.errors[#World.errors].message:find("broken rule", 1, true)
Check(reported, "a broken combat rule reports its error")
E:IsCombatMover("EldoUI_TestBrokenRule")
E:IsCombatMover("EldoUI_TestBrokenRule")
Check(#World.errors == before + 1, "a broken combat rule reports its error once (" .. (#World.errors - before) .. ")")
for index = #World.errors, before + 1, -1 do table.remove(World.errors, index) end
E.movers.EldoUI_TestBrokenRule = nil
E:CreateMover(CreateFrame("Frame", nil, UIParent), "EldoUI_TestPlainRule", "Plain rule", { "CENTER", "UIParent", "CENTER", 0, 0 }, { combat = true })
Check(E.movers.EldoUI_TestPlainRule.combat == true and E:IsCombatMover("EldoUI_TestPlainRule"), "combat = true stays a plain switch")
E.movers.EldoUI_TestPlainRule = nil

---------------------------------------------------------------------------
-- The Windows tab's Move rows
---------------------------------------------------------------------------
local rows = {}
for _, option in ipairs(M.options) do
	if option.type == "execute" and (option.label == "Move the bags" or option.label == "Move the bank") then rows[option.label] = option end
end
Check(rows["Move the bags"] ~= nil and rows["Move the bank"] ~= nil, "the Windows tab has Move the bags and Move the bank")
local selected
local Select = E.SelectMover
E.SelectMover = function(self, mover) selected = mover; return Select(self, mover) end
local bagsRow, bankRow = rows["Move the bags"], rows["Move the bank"]
if bagsRow and bankRow then
	BagsSwitches(false, true, false, false)
	BankSwitches(false, true, false, false)
	Check(bagsRow.hidden() and bankRow.hidden(), "Blizzard's windows untouched: no Move rows")
	BagsSwitches(true, true, false, false)
	BankSwitches(true, false, true, true)
	Check(not bagsRow.hidden() and not bankRow.hidden(), "EldoUI's bags and Blizzard's bank with Move: both Move rows")

	bagsRow.func()
	Check(E:IsMoveMode() and E:GetMoveView() == "combat", "Move the bags opens move mode in Combat mode")
	Check(selected == bagsMover and bagsMover.overlay:IsShown(), "Move the bags selects the Bags box")
	E:ToggleMoveMode(false)

	selected = nil
	bankRow.func()
	Check(E:IsMoveMode() and E:MoverInMoveView(bankMover), "Move the bank opens move mode in a view with the Bank box")
	Check(selected == bankMover and bankMover.overlay:IsShown(), "Move the bank selects the Bank box")
	E:ToggleMoveMode(false)
end
E.SelectMover = Select

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for index = 1, math.min(#errors, 20) do print("  " .. errors[index]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
