-- Offline test: every open loot roll gets a visible bar, also the second
-- time several items go up for roll (review/fehler.md F32). Run from the
-- repository root:
--   lua5.1 tools/loot/test_roll_bars.lua
-- Seen in the game (01.12.2026): in a dungeon, with several items up for
-- roll, EldoUI's roll bars showed only one of them; a /reload helped until
-- the next drop. LayoutRolls only lays out bars whose anchor it still owns
-- and compared the anchor read back with GetPoint exactly. WoW: Forever
-- reads the offsets back with 32-bit rounding: the second bar, set at
-- (0, -44), reported -44.0000038147 (read in the game with /run). So once a
-- bar had been laid out below the first, every later layout with that bar
-- stopped ("row-owner-changed"): the viewport stayed one row high and the
-- other bars were cut off. After a reload the bars were new, so the first
-- drop still worked.
-- Found while checking the fix with the Test bars (M:TestRolls): no bar
-- showed at all. CreateRollBar anchored the Bind on Pickup line to
-- bar.timer one line before it made the timer, so the line hung on the
-- screen (SetPoint with nil), and the client then refused every point of
-- the bar: "SetPoint would result in anchor family connection". A real roll
-- placed the line again before the layout (UpdateChoices), the preview did
-- not. The layout also kept a refused point as the bar's own, so a failed
-- preview stopped the real roll bars as well.
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua),
-- turns on EldoUI's roll bars (Replace) and gives the frames the client's
-- behavior: GetPoint and the sizes come back one 32-bit step away from the
-- value set (0 stays 0), a region may reach the screen through its anchors
-- one way only, a scroll frame anchors its scroll child. The rolls come
-- from START_LOOT_ROLL and CANCEL_LOOT_ROLL with stand-ins for the roll
-- API. Checked: the preview bars are laid out on new and on used bars; two,
-- three and one-by-one rolls are all shown, also when the bars are used
-- again; a point the client refuses once is set by the next layout; no
-- errors.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/loot/") or "./"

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

---------------------------------------------------------------------------
-- The client's rounding: a number read back from a frame is one 32-bit
-- step away from zero (-44 -> -44.0000038147, as seen in the game).
---------------------------------------------------------------------------
local function ClientRound(value)
	if type(value) ~= "number" or value == 0 or value ~= value or math.abs(value) == math.huge then return value end
	local _, exponent = math.frexp(math.abs(value))
	local step = 2 ^ (exponent - 24)
	return value + (value > 0 and step or -step)
end
Check(ClientRound(-44) ~= -44 and math.abs(ClientRound(-44) + 44.0000038147) < 1e-9,
	"the stand-in rounds like the client (-44 -> -44.0000038147)")

-- A scroll frame's size comes from its two anchors on its parent
-- (Kit.ScrollArea: TOPLEFT and BOTTOMRIGHT with an inset), once the parent
-- itself has a place; before that the client knows no size for it.
local function AnchoredSize(frame)
	local parent = frame:GetParent()
	if not parent or #(parent.__points or {}) == 0 then return 0, 0 end
	local inset = 0
	for _, point in ipairs(frame.__points or {}) do
		if point[1] == "BOTTOMRIGHT" then inset = point[4] or 0 end
	end
	return math.max(0, parent.__width + inset), parent.__height
end

---------------------------------------------------------------------------
-- The client's anchor families: SetPoint(point, nil, relativePoint, ...)
-- hangs a region on the screen itself. A group of regions joined by
-- anchors may reach the screen one way only; the SetPoint that would add
-- a second way fails with an error and sets nothing (seen in the game:
-- a frame whose font string hangs on the screen takes no point, not even
-- on UIParent, and a font string of an anchored frame cannot be hung on
-- the screen). A scroll frame anchors its scroll child to itself.
---------------------------------------------------------------------------
local NativeSetPoint, NativeClearAllPoints = UIParent.SetPoint, UIParent.ClearAllPoints
local NativeSetScrollChild = UIParent.SetScrollChild
local NativeCreateFontString, NativeCreateTexture = UIParent.CreateFontString, UIParent.CreateTexture
local FAMILY_ERROR = "Action[SetPoint] failed because[SetPoint would result in anchor family connection]"

-- Does this region reach the screen through its points?
local function ReachesScreen(object, seen)
	if object == UIParent then return true end
	if type(object) ~= "table" or seen[object] then return false end
	seen[object] = true
	if next(rawget(object, "__screen") or {}) then return true end
	for _, point in ipairs(rawget(object, "__points") or {}) do
		if ReachesScreen(point[2], seen) then return true end
	end
	return false
end

-- Does this region stand on `target` through its points?
local function StandsOn(object, target, seen)
	if object == target then return true end
	if type(object) ~= "table" or seen[object] then return false end
	seen[object] = true
	for _, point in ipairs(rawget(object, "__points") or {}) do
		if not (rawget(object, "__screen") or {})[point[1]] and StandsOn(point[2], target, seen) then return true end
	end
	return false
end

-- Is a region that stands on this one hung on the screen?
local hung = setmetatable({}, { __mode = "k" })
local function HangsOn(frame)
	for region in pairs(hung) do
		if region ~= frame and StandsOn(region, frame, {}) then return true end
	end
	return false
end

local refuseOnce -- a region whose next point on a frame the client refuses
local function ClientAnchors(object)
	rawset(object, "SetPoint", function(self, point, ...)
		local relative, relativePoint = ...
		if refuseOnce == self and type(relative) == "table" then
			refuseOnce = nil
			error(FAMILY_ERROR, 2)
		end
		local screen = select("#", ...) >= 2 and relative == nil and type(relativePoint) == "string"
		if screen then
			local others = {}
			for _, entry in ipairs(self.__points) do if entry[1] ~= point then others[#others + 1] = entry end end
			for _, entry in ipairs(others) do
				if ReachesScreen(entry[2], {}) then error(FAMILY_ERROR, 2) end
			end
		elseif type(relative) == "table" and ReachesScreen(relative, {}) and HangsOn(self) then
			error(FAMILY_ERROR, 2)
		end
		NativeSetPoint(self, point, ...)
		local points = rawget(self, "__screen") or {}
		points[point] = screen or nil
		rawset(self, "__screen", points)
		hung[self] = next(points) and true or nil
	end)
	rawset(object, "ClearAllPoints", function(self)
		NativeClearAllPoints(self)
		rawset(self, "__screen", {})
		hung[self] = nil
	end)
end

local CreateFrame = _G.CreateFrame
rawset(_G, "CreateFrame", function(kind, ...)
	local frame = CreateFrame(kind, ...)
	ClientAnchors(frame)
	rawset(frame, "CreateFontString", function(self, ...)
		local region = NativeCreateFontString(self, ...)
		ClientAnchors(region)
		return region
	end)
	rawset(frame, "CreateTexture", function(self, ...)
		local region = NativeCreateTexture(self, ...)
		ClientAnchors(region)
		return region
	end)
	if kind == "ScrollFrame" then
		rawset(frame, "SetScrollChild", function(self, child)
			NativeSetScrollChild(self, child)
			if child then child.__points = { { "TOPLEFT", self, "TOPLEFT", 0, 0 } } end
		end)
	end
	local Size = kind == "ScrollFrame" and AnchoredSize or function(self) return self.__width, self.__height end
	rawset(frame, "GetPoint", function(self, index)
		local entry = self.__points[index or 1]
		if not entry then return nil end
		return entry[1], entry[2], entry[3], ClientRound(entry[4]), ClientRound(entry[5])
	end)
	rawset(frame, "GetSize", function(self)
		local width, height = Size(self)
		return ClientRound(width), ClientRound(height)
	end)
	rawset(frame, "GetWidth", function(self) return (select(1, self:GetSize())) end)
	rawset(frame, "GetHeight", function(self) return (select(2, self:GetSize())) end)
	rawset(frame, "GetRect", function(self)
		local width, height = self:GetSize()
		return 0, 0, width, height
	end)
	return frame
end)

---------------------------------------------------------------------------
-- The roll API: open rolls with 60 s left, an item link per roll.
---------------------------------------------------------------------------
local open = {}
rawset(_G, "GetLootRollTimeLeft", function(rollID) return open[rollID] and 60000 or 0 end)
rawset(_G, "GetLootRollItemLink", function(rollID)
	if not open[rollID] then return nil end
	return ("|cff1eff00|Hitem:%d::::::::39:::::|h[Item %d]|h|r"):format(10000 + rollID, rollID)
end)
rawset(_G, "GetLootRollItemInfo", function(rollID)
	if not open[rollID] then return nil end
	-- texture, name, count, quality, bindOnPickUp, canNeed, canGreed, canDisenchant,
	-- reasonNeed, reasonGreed, reasonDisenchant, deSkillRequired, canTransmog
	return 134400, "Item " .. rollID, 1, 2, false, true, true, false, 0, 0, 0, 0, false
end)
rawset(_G, "GetActiveLootRollIDs", function()
	local ids = {}
	for rollID in pairs(open) do ids[#ids + 1] = rollID end
	table.sort(ids)
	return ids
end)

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

local M = E.modules.Loot
Check(M and M.active, "the Loot module runs")
-- No slide animations offline: a bar that slides out hides at once (in the
-- game 0.22 s later) and the layout runs after it.
E.db.general.animations = false
E:SetBlizzardElement("group-loot-rolls", "enabled", true, true)
E:SetBlizzardElement("group-loot-rolls", "replace", true, true)
Check(E:BlizzardAllowed("group-loot-rolls", "replace"), "EldoUI's roll bars are on (Replace)")
World.RunTimers(3)
-- The roll spot stands near the top of the 1920x1080 screen.
if M.rollAnchor then rawset(M.rollAnchor, "GetRect", function() return 800, 780, M.db.rollWidth, M.db.rollHeight end) end

---------------------------------------------------------------------------
-- What the player sees
---------------------------------------------------------------------------
-- The open rolls whose bar stands inside the shown viewport.
local function VisibleRolls()
	local area = M.rollViewport
	if not (area and area:IsShown()) then return 0 end
	local view = area.__height
	local count = 0
	for _, bar in ipairs(M.rollBars) do
		local point = bar.__points[1]
		if bar.rollID and bar:IsShown() and #bar.__points == 1 and point[2] == area.child then
			local top = math.abs(point[5] or 0)
			if top + M.db.rollHeight <= view + 0.01 then count = count + 1 end
		end
	end
	return count
end

local function State()
	local state = M.rollViewportState or {}
	return ("qualified %s, reason %s, view %s"):format(tostring(state.qualified), tostring(state.reason),
		tostring(M.rollViewport and M.rollViewport.__height))
end

local function Start(ids)
	for _, rollID in ipairs(ids) do
		open[rollID] = true
		World.Fire("START_LOOT_ROLL", rollID, 60000)
	end
end
local function EndAll()
	local ids = GetActiveLootRollIDs()
	for _, rollID in ipairs(ids) do
		open[rollID] = nil
		World.Fire("CANCEL_LOOT_ROLL", rollID)
	end
	World.RunTimers(3)
end

-- The preview bars (M:TestRolls, also the test frames of move mode) on new
-- bars right after a reload, then again on the same bars. A real roll
-- places the Bind on Pickup line again before the layout (UpdateChoices);
-- the preview does not, so a line hung on the screen showed here first.
local function PreviewShown()
	local state = M.rollViewportState or {}
	local placed = 0
	for _, bar in ipairs(M.rollBars) do
		if bar.rollPreview and bar:IsShown() and #bar.__points == 1 and bar.__points[1][2] == M.rollViewport.child then
			placed = placed + 1
		end
	end
	return M.rollViewport:IsShown() and state.qualified == true and state.rows == 3 and placed == 3, placed
end
-- In the game a failed layout is a Lua error from M:TestRolls: noted here.
local function Preview(what)
	local ok, problem = pcall(M.TestRolls, M)
	local shown, placed = PreviewShown()
	Check(ok and shown, what .. ": the three preview bars are laid out (" .. placed .. " placed; " .. State()
		.. (ok and "" or "; " .. tostring(problem)) .. ")")
end
Preview("new bars")
Check(ReachesScreen(M.rollViewport.child, {}), "the roll area reaches the screen through its anchors (the family rule applies)")
World.RunTimers(3)
Check(not M.rollViewport:IsShown(), "the preview ends: the roll area is hidden")
Preview("the same bars again")
World.RunTimers(3)

-- The first drop after a reload: new bars.
Start({ 1, 2 })
World.RunTimers(3)
Check(VisibleRolls() == 2, "first drop, two items: both bars are shown (" .. VisibleRolls() .. "; " .. State() .. ")")
EndAll()
Check(not M.rollViewport:IsShown(), "after the rolls the roll area is hidden")

-- The next drop uses the same bars again: the bug showed one of them.
Start({ 3, 4 })
World.RunTimers(3)
Check(VisibleRolls() == 2, "second drop, two items: both bars are shown (" .. VisibleRolls() .. "; " .. State() .. ")")
Check(M.rollViewportState and M.rollViewportState.qualified == true, "second drop: the layout is complete (" .. State() .. ")")
EndAll()

Start({ 5, 6, 7 })
World.RunTimers(3)
Check(VisibleRolls() == 3, "three items at once: three bars are shown (" .. VisibleRolls() .. "; " .. State() .. ")")
EndAll()

-- Rolls that start one by one, a moment apart.
for _, rollID in ipairs({ 8, 9, 10 }) do
	Start({ rollID })
	World.RunTimers(3)
end
Check(VisibleRolls() == 3, "three items one by one: three bars are shown (" .. VisibleRolls() .. "; " .. State() .. ")")
-- One roll ends (the player rolled): the others move up and stay shown.
open[9] = nil
World.Fire("CANCEL_LOOT_ROLL", 9)
World.RunTimers(3)
local waiting = 0
for _, bar in ipairs(M.rollBars) do if bar.waiting then waiting = waiting + 1 end end
Check(VisibleRolls() == 2 and waiting == 0, "one roll ended: the two others are shown (" .. VisibleRolls() .. "; " .. State() .. ")")
EndAll()

-- The client refuses a bar's point once: the next layout places it all the
-- same (the roll is tried again by the check after roll events).
local before = #World.errors
refuseOnce = M.rollBars[1]
Start({ 11 })
World.RunTimers(3)
Check(VisibleRolls() == 1, "a refused point: the roll is shown after the retry (" .. VisibleRolls() .. "; " .. State() .. ")")
Start({ 12 })
World.RunTimers(3)
Check(VisibleRolls() == 2, "a refused point: the next roll shows both (" .. VisibleRolls() .. "; " .. State() .. ")")
local refused = 0
for index = #World.errors, before + 1, -1 do
	if World.errors[index].message:find("anchor family connection", 1, true) then
		refused = refused + 1
		table.remove(World.errors, index)
	end
end
Check(refused == 1 and refuseOnce == nil, "the refused point was the one error of that step (" .. refused .. ")")
EndAll()

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for index = 1, math.min(#errors, 20) do print("  " .. errors[index]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
