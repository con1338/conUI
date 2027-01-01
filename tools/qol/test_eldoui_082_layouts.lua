-- Offline test: frames of the current layouts that share a part of the screen
-- keep clear of each other (issue #78). Run from the repository root:
--   lua5.1 tools/qol/test_eldoui_082_layouts.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua), which
-- has no frame geometry of its own: the rectangles are worked out here from
-- the anchors and sizes the addon set. Every layout is applied with its own
-- unit frame style on a 16:9, a 16:10 and a 21:9 screen at the automatic
-- interface scale, and on a 16:10 screen with a scale of the player's own
-- (2304 by 1440), which takes the narrow points.
-- Checked:
--   * The target's debuffs are on the screen and clear of the target of
--     target, the totem bar, the class resource and the cooldown bars, and
--     so is its cast bar.
--   * The focus target is clear of the group frames, the pet bar of the pet
--     frame, the Feed Pet button of the unit frames.
--   * The threat meter and the consumable bar (both off by default), where
--     their layout has room for them.
--   * Vanilla Original shows the target's auras below the frame; another
--     layout takes that back, a side the player picked stays.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/qol/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end
local function Part(what, body)
	local ok, err = pcall(body)
	if not ok then Check(false, what .. ": " .. tostring(err)) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
World.Install()
-- A Shaman has the totem bar.
rawset(_G, "UnitClass", function(unit) if unit == "player" then return "Shaman", "SHAMAN", 7 end end)
rawset(_G, "UnitClassBase", function(unit) if unit == "player" then return "SHAMAN", 7 end end)
World.phase = "load"
World.LoadAddOn("EldoUI")
local E = World.addons.EldoUI.ns
World.phase = "PLAYER_LOGIN"
World.loggedIn = true
World.Fire("PLAYER_LOGIN")
World.Fire("PLAYER_ENTERING_WORLD", true, false)
World.RunTimers(5)
World.phase = "test"

-------------------------------------------------------------------------------
-- Rectangles: { left, bottom, right, top } in units of the screen
-------------------------------------------------------------------------------
local screenW, screenH = 2560, 1440
local rects = {}

local function Number(value) return tonumber(value) or 0 end
local function Scale(frame)
	local scale = 1
	while frame and frame ~= UIParent do
		scale = scale * (rawget(frame, "__scale") or 1)
		frame = rawget(frame, "__parent")
	end
	return scale
end
local function Along(rect, point, low, high, lowName, highName)
	if point:find(lowName) then return rect[low] end
	if point:find(highName) then return rect[high] end
	return (rect[low] + rect[high]) / 2
end
local function Span(low, high, middle, size)
	if low and high then return low, high end
	if low then return low, low + size end
	if high then return high - size, high end
	return middle - size / 2, middle + size / 2
end
local function Rect(frame, depth)
	depth = depth or 0
	if frame == nil or frame == UIParent then return { 0, 0, screenW, screenH } end
	if rects[frame] then return rects[frame] end
	local points = rawget(frame, "__points")
	if depth > 25 or type(points) ~= "table" or #points == 0 then return end
	local scale = Scale(frame)
	local left, right, bottom, top, x, y
	for _, point in ipairs(points) do
		local own, other = point[1], point[2]
		if type(other) == "string" then other = rawget(_G, other) end
		local rect = Rect(other or rawget(frame, "__parent"), depth + 1)
		if not rect then return end
		local toX = Along(rect, point[3] or own, 1, 3, "LEFT", "RIGHT") + Number(point[4]) * scale
		local toY = Along(rect, point[3] or own, 2, 4, "BOTTOM", "TOP") + Number(point[5]) * scale
		if own:find("LEFT") then left = toX elseif own:find("RIGHT") then right = toX else x = toX end
		if own:find("BOTTOM") then bottom = toY elseif own:find("TOP") then top = toY else y = toY end
	end
	left, right = Span(left, right, x, Number(rawget(frame, "__width")) * scale)
	bottom, top = Span(bottom, top, y, Number(rawget(frame, "__height")) * scale)
	rects[frame] = { left, bottom, right, top }
	return rects[frame]
end
local function Text(rect)
	return ("x %d to %d, y %d to %d"):format(rect[1], rect[3], rect[2], rect[4])
end

-------------------------------------------------------------------------------
-- Frames
-------------------------------------------------------------------------------
-- Frames the offline game leaves without the size they have in the game, or
-- that are there only once they are turned on. The class resource has the
-- height of a rogue's, the tallest one.
local SIZES = {
	PlayerPower = { 277, 21 },
	ConsumableBar = { 428, 32 }, PetBar = { 336, 30 }, StanceBar = { 200, 30 }, TotemBar = { 230, 40 },
	PetFeed = { 32, 32 }, ExtraAbility = { 256, 120 }, ActionBar7 = { 236, 76 }, CombatTimer = { 70, 22 },
}
for name, size in pairs(SIZES) do
	if not E.movers["EldoUI_" .. name] then
		local frame = CreateFrame("Frame", "LayoutTest" .. name, UIParent)
		frame:SetSize(size[1], size[2])
		E:CreateMover(frame, "EldoUI_" .. name, name, { "CENTER", "UIParent", "CENTER", 0, 0 })
	end
end
local frames = E.modules.UnitFrames
local hud = E.modules.CombatHUD

local function Settle()
	for _ = 1, 2 do
		for name, mover in pairs(E.movers) do
			local frame, size = mover.frame, SIZES[name:sub(8)]
			if size then
				frame:SetSize(size[1], size[2])
				mover:SetSize(size[1], size[2])
			elseif frame and frame.GetSize then
				local scale = mover.scaled and frame:GetScale() or 1
				local width, height = frame:GetSize()
				mover:SetSize(width * scale, height * scale)
			end
		end
		E:RefreshMovers()
		World.RunTimers(1)
	end
	rects = {}
end

local function Use(layout, width, height)
	screenW, screenH = width, height
	UIParent:SetSize(width, height)
	E:ApplySetup({ layout = layout, look = "layout", silent = true, undo = false })
	World.RunTimers(3)
	hud.db.threat.enabled = true
	E:RefreshModule(hud, true)
	frames.db.units.focustarget.enabled = true
	E:RefreshModule(frames, true)
	World.RunTimers(1)
	Settle()
end

-- "debuffs" is the row of the target's debuffs, "cast" its cast bar,
-- anything else a mover.
local function RectOf(name)
	if name == "debuffs" then return Rect(frames.frames.target.auras.debuffs.holder) end
	if name == "cast" then return Rect(frames.frames.target.castbar) end
	local mover = E.movers["EldoUI_" .. name]
	return mover and Rect(mover)
end
local function Clear(where, one, other)
	local a, b = RectOf(one), RectOf(other)
	if not (a and b) then return Check(false, ("%s: %s or %s has no place"):format(where, one, other)) end
	local wide = math.min(a[3], b[3]) - math.max(a[1], b[1])
	local high = math.min(a[4], b[4]) - math.max(a[2], b[2])
	Check(wide <= 1 or high <= 1, ("%s: %s (%s) is clear of %s (%s)"):format(where, one, Text(a), other, Text(b)))
end

-------------------------------------------------------------------------------
-- Layouts
-------------------------------------------------------------------------------
local NARROW = 2304
local SCREENS = { { 2560, 1440 }, { 2560, 1600 }, { NARROW, 1440 }, { 3440, 1440 } }
-- `wide`: pairs that are clear only without the narrow points.
local LAYOUTS = {
	EldoVanilla1000 = { all = { { "debuffs", "Target" }, { "debuffs", "Focus" }, { "debuffs", "FocusTarget" }, { "debuffs", "Counters" },
		{ "PetFeed", "Focus" }, { "PetFeed", "FocusTarget" }, { "PetFeed", "Target" }, { "PetFeed", "Player" }, { "Counters", "FocusTarget" } } },
	EldoCenter1000 = { all = { { "debuffs", "CooldownsBars" }, { "ConsumableBar", "ExtraAbility" }, { "ConsumableBar", "PetBar" }, { "ConsumableBar", "ActionBar3" }, { "ConsumableBar", "ActionBar7" }, { "cast", "ConsumableBar" }, { "cast", "CooldownsBars" } },
		wide = { { "debuffs", "ThreatMeter" } } },
	EldoModern2000 = { all = { { "ConsumableBar", "TotemBar" }, { "ConsumableBar", "ExtraAbility" } } },
	EldoBlizz1000 = { all = { { "debuffs", "ToT" }, { "debuffs", "TotemBar" } }, wide = { { "ConsumableBar", "ActionBar4" } } },
	EldoHeritage2000 = { all = { { "FocusTarget", "Party" }, { "FocusTarget", "Focus" }, { "ConsumableBar", "ExtraAbility" }, { "ConsumableBar", "StanceBar" }, { "ConsumableBar", "TotemBar" }, { "ConsumableBar", "ActionBar7" }, { "cast", "ConsumableBar" } } },
	EldoZen1000 = { all = { { "debuffs", "CooldownsTrinkets" }, { "CooldownsTrinkets", "CooldownsBuffs" }, { "CooldownsTrinkets", "CooldownsMobility" }, { "debuffs", "ThreatMeter" }, { "debuffs", "CombatTimer" } } },
	EldoWide1000 = { all = { { "debuffs", "ToT" }, { "ToT", "Target" }, { "cast", "ToT" }, { "ToT", "ActionBar7" } } },
	EldoCozy1000 = { all = { { "debuffs", "Boss" }, { "ConsumableBar", "ActionBar7" }, { "Boss", "EncounterTimeline" }, { "Boss", "BGTimers" } } },
	EldoHunter1000 = { all = { { "debuffs", "ToT" }, { "ToT", "Target" }, { "cast", "ToT" }, { "cast", "ConsumableBar" }, { "ToT", "ExtraAbility" } }, wide = { { "debuffs", "ThreatMeter" }, { "debuffs", "ConsumableBar" } } },
	EldoPlates2000 = { all = { { "ConsumableBar", "ExtraAbility" }, { "ConsumableBar", "TotemBar" }, { "ConsumableBar", "ActionBar7" },
			{ "cast", "ConsumableBar" }, { "cast", "CombatTimer" }, { "cast", "ThreatMeter" }, { "CombatTimer", "ThreatMeter" } },
		wide = { { "debuffs", "ThreatMeter" }, { "debuffs", "CombatTimer" } } },
	EldoSanctum2000 = { all = { { "debuffs", "PlayerPower" }, { "PetBar", "Pet" }, { "ConsumableBar", "ExtraAbility" }, { "cast", "PlayerPower" }, { "Target", "PlayerPower" },
		{ "PlayerCastbar", "PlayerPower" }, { "ActionBar2", "PlayerPower" }, { "ConsumableBar", "PlayerPower" }, { "cast", "ConsumableBar" } } },
}
local order = {}
for layout in pairs(LAYOUTS) do order[#order + 1] = layout end
table.sort(order)
for _, layout in ipairs(order) do
	local pairsOf = LAYOUTS[layout]
	for _, screen in ipairs(SCREENS) do
		local width, height = screen[1], screen[2]
		Part(("%s at %d by %d"):format(layout, width, height), function()
			Use(layout, width, height)
			local where = ("%s at %d by %d"):format(E.layouts[layout].name or layout, width, height)
			local row = RectOf("debuffs")
			Check(row[1] >= 0 and row[2] >= 0 and row[3] <= screenW and row[4] <= screenH,
				("%s: the target's debuffs are on the screen (%s)"):format(where, Text(row)))
			for _, pair in ipairs(pairsOf.all) do Clear(where, pair[1], pair[2]) end
			for _, pair in ipairs(width ~= NARROW and pairsOf.wide or {}) do Clear(where, pair[1], pair[2]) end
		end)
	end
end

-------------------------------------------------------------------------------
-- The side of the target's auras
-------------------------------------------------------------------------------
Part("aura side", function()
	local function Apply(layout)
		E:ApplySetup({ layout = layout, look = "keep", silent = true, undo = false })
		World.RunTimers(3)
		return frames.db.units.target
	end
	local target = Apply("EldoVanilla1000")
	Check(target.debuffs.anchor == "BOTTOM" and target.buffs.anchor == "BOTTOM", "Vanilla Original shows the target's auras below the frame")
	target = Apply("EldoModern2000")
	Check(target.debuffs.anchor == "TOP" and target.buffs.anchor == "TOP", "the next layout shows them above the frame again")
	target.debuffs.anchor = "LEFT"
	target = Apply("EldoCenter1000")
	Check(target.debuffs.anchor == "LEFT", "a side the player picked stays with a change of layout")
	-- With a style that has its rows under the frame, and one that has them above.
	local function Row()
		local row = frames.db.units.target.debuffs
		return ("%s %s %s"):format(row.anchor, row.growthY, row.size)
	end
	target.debuffs.anchor = "TOP"
	E:ApplyStyle("UnitFrames", "Classic", true)
	Check(Row() == "BOTTOM DOWN 18", "Classic style: under the frame (" .. Row() .. ")")
	Apply("EldoVanilla1000")
	Apply("EldoModern2000")
	Check(Row() == "BOTTOM DOWN 18", "the Classic style keeps its rows after Vanilla Original (" .. Row() .. ")")
	E:ApplyStyle("UnitFrames", "Clean", true)
	Check(Row() == "TOP UP 26", "Clean bars: above the frame again (" .. Row() .. ")")
	Apply("EldoVanilla1000")
	Check(Row() == "BOTTOM DOWN 26", "Clean bars in Vanilla Original: under the frame, further rows go down (" .. Row() .. ")")
end)

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
