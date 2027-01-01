-- Offline test for the unit frames' rows, texts and icons.
-- Run from the repository root:
--   lua5.1 tools/unitframes/test_unit_frames.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) as
-- a hunter with a pet and a target, and fills the aura containers EldoUI
-- asks for with a model of the client's (build 1.60.1.71619): each group
-- takes the auras its filter string lets through, sorted by the client's
-- comparators (AuraUtil), up to its limit. An aura whose caster the game
-- doesn't know passes both the PLAYER and the !PLAYER filter.
-- Checked:
--   * "Yours first" off: time left, name and order gained alone decide, on
--     the unit frames and the buff and debuff rows; on: yours first, also
--     turned around, over several filter groups and by importance;
--   * no aura shows twice with "Yours first"; the gray others still work;
--   * the name keeps to the side it is set to;
--   * the pet's happiness icon sits on its health bar, as tall as it at
--     most, lets clicks through, and the texts make room for hunters;
--   * the Classic style's target rows sit under the frame, clear of the
--     focus and the target of target of the Vanilla layouts; other styles
--     put the rows back and leave the player's own alone; saved profiles
--     with the style follow once;
--   * reading every row of the Effects tab, as the settings search does,
--     changes no unit's preset;
--   * a hunter who feigns death is not dead in the texts, colors and
--     portraits, a dead one is;
--   * the flag for "cast by a player" says so.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/unitframes/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end
local function Same(got, want, what)
	Check(got == want, ("%s: %s, wanted %s"):format(what, tostring(got), tostring(want)))
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
World.Install()

---------------------------------------------------------------------------
-- The game
---------------------------------------------------------------------------
-- Blizzard_CustomAuraContainer's two lists.
rawset(_G, "AuraContainerSortMethod", { Default = 0, BigDefensive = 1, UnitFrameDebuff = 2, ImportantOnly = 3, Expiration = 4,
	ExpirationOnly = 5, Name = 6, NameOnly = 7, AuraInstanceIDOnly = 8 })
rawset(_G, "AuraContainerSortDirection", { Normal = 0, Reverse = 1 })
local CreateFrameBase = CreateFrame
rawset(_G, "CreateFrame", function(kind, ...)
	local frame = CreateFrameBase(kind, ...)
	if kind == "AuraContainer" then
		frame.groups = {}
		rawset(frame, "AddAuraGroup", function(self, key, filter, options)
			self.groups[#self.groups + 1] = { key = key, filter = filter, options = options }
		end)
	end
	return frame
end)
rawset(_G, "UnitClass", function(unit) if unit == "player" then return "Hunter", "HUNTER", 3 end end)
rawset(_G, "UnitExists", function(unit) return unit == "player" or unit == "pet" or unit == "target" end)
rawset(_G, "DEAD", "Dead")
local dead, ghost, feigning = false, false, false
rawset(_G, "UnitIsPlayer", function() return true end)
rawset(_G, "UnitIsConnected", function() return true end)
rawset(_G, "UnitIsDead", function() return dead end)
rawset(_G, "UnitIsGhost", function() return ghost end)
rawset(_G, "UnitIsDeadOrGhost", function() return dead or ghost end)
rawset(_G, "UnitIsFeignDeath", function() return feigning end)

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

E:SetModuleEnabled("UnitFrames", true)
E:SetModuleEnabled("Auras", true)
local M, Rows = E.modules.UnitFrames, E.modules.Auras
-- EldoUI's frames stand in for the game's.
for _, id in ipairs({ "player-frame", "target-focus-frames", "pet-frame" }) do
	E:SetBlizzardElement(id, "enabled", true, true)
	E:SetBlizzardElement(id, "hide", true, true)
end
Check(M.active and M.frames.target and M.frames.pet and true or false, "the unit frames run")
local function Refresh() E:RefreshModule(M, true) end

---------------------------------------------------------------------------
-- "Yours first"
---------------------------------------------------------------------------
-- mine: true, false, or nil when the game doesn't know who cast it.
local AURAS = {
	{ id = 1, name = "Echo", left = 50, mine = false },
	{ id = 2, name = "Delta", left = 40, mine = true },
	{ id = 3, name = "Charlie", left = 30, mine = false, apply = true },
	{ id = 4, name = "Bravo", left = 20, important = true },
	{ id = 5, name = "Alpha", left = 10, mine = true },
}
local S = AuraContainerSortMethod
local function ByID(a, b) return a.id < b.id end
local function ByTime(a, b) if a.left ~= b.left then return a.left < b.left end return ByID(a, b) end
local function ByName(a, b) if a.name ~= b.name then return a.name < b.name end return ByID(a, b) end
local function OwnFirst(last)
	return function(a, b)
		local mineA, mineB = a.mine == true, b.mine == true
		if mineA ~= mineB then return mineA end
		if (a.apply or false) ~= (b.apply or false) then return a.apply or false end
		return last(a, b)
	end
end
local COMPARE = {
	[S.Default] = OwnFirst(ByID), [S.Expiration] = OwnFirst(ByTime), [S.Name] = OwnFirst(ByName),
	[S.ExpirationOnly] = ByTime, [S.NameOnly] = ByName, [S.AuraInstanceIDOnly] = ByID,
	[S.ImportantOnly] = function(a, b)
		if (a.important or false) ~= (b.important or false) then return a.important or false end
		return ByID(a, b)
	end,
}
-- "2 5 1 3 4": the auras a container shows, in order.
local function Shown(container, extra)
	if not container then return "no container" end
	local out = {}
	for _, group in ipairs(container.groups) do
		local list = {}
		for _, aura in ipairs(AURAS) do
			local pass = true
			for flag in group.filter:gmatch("[^|]+") do
				if flag == "PLAYER" and aura.mine == false then pass = false end
				if flag == "!PLAYER" and aura.mine == true then pass = false end
				if flag == "RAID" and extra and not extra[aura.id] then pass = false end
				if flag == "CANCELABLE" and extra and extra[aura.id] then pass = false end
			end
			if pass then list[#list + 1] = aura end
		end
		local compare = COMPARE[group.options.sortMethod]
		if not compare then return "unknown sorting " .. tostring(group.options.sortMethod) end
		if group.options.sortDirection == AuraContainerSortDirection.Reverse then
			table.sort(list, function(a, b) return compare(b, a) end)
		else
			table.sort(list, compare)
		end
		for index = 1, math.min(#list, group.options.maxFrameCount) do out[#out + 1] = tostring(list[index].id) end
	end
	return table.concat(out, " ")
end

local block = M.db.units.target.buffs
block.enabled = true
local function UnitRow(settings)
	block.sort, block.sortReverse, block.ownFirst, block.desaturateOthers = "TIME", false, false, false
	for key, value in pairs(settings) do block[key] = value end
	Refresh()
	return Shown(M.frames.target.auras.buffs.container, settings.extra)
end
Same(UnitRow({ sort = "TIME" }), "5 4 3 2 1", "target buffs by time left")
Same(UnitRow({ sort = "NAME" }), "5 4 3 2 1", "target buffs by name")
Same(UnitRow({ sort = "INDEX" }), "1 2 3 4 5", "target buffs as they came")
Same(UnitRow({ sort = "TIME", sortReverse = true }), "1 2 3 4 5", "target buffs by time left, turned around")
Same(UnitRow({ sort = "TIME", ownFirst = true }), "5 2 3 4 1", "target buffs by time left, yours first")
Same(UnitRow({ sort = "INDEX", ownFirst = true }), "2 5 3 1 4", "target buffs as they came, yours first")
local reversed = UnitRow({ sort = "TIME", sortReverse = true, ownFirst = true })
Check(reversed:find("^2 [%d ]*5 ") ~= nil and not reversed:find("^1"), "turned around, yours still first: " .. reversed)
local gray = UnitRow({ sort = "TIME", desaturateOthers = true })
Check(gray:find("^5 ") ~= nil and gray:find("3 1$") ~= nil, "gray others: yours, then theirs by time left: " .. gray)

-- Your own filter groups: each has its order, yours still come first.
local filter = block.filter
block.filter = E:AuraFilterDefaults("HELPFUL", "custom")
block.filter.groups[1].raid, block.filter.groups[1].sort = true, "TIME"
block.filter.groups[2].enabled, block.filter.groups[2].cancelable, block.filter.groups[2].sort = true, true, "TIME"
local RAID = { [1] = true, [2] = true }
Same(UnitRow({ extra = RAID }), "2 1 5 4 3", "two filter groups, yours not first")
local two = UnitRow({ ownFirst = true, extra = RAID })
-- (4, whose caster is unknown, stands in both halves here.)
Check(two:gsub(" 4", "") == "2 5 1 3", "two filter groups, yours first: " .. two)
block.filter = E:AuraFilterDefaults("HELPFUL", "custom")
block.filter.groups[1].sort = "IMPORTANT"
Same(UnitRow({}), "4 1 2 3 5", "by importance")
local important = UnitRow({ ownFirst = true })
Check(important:find("^4 2 5 ") ~= nil, "by importance, yours first: " .. important)
block.filter, block.enabled = filter, false
UnitRow({})

-- The buff and debuff rows by the minimap.
local function AuraRow(kind, settings)
	local db = Rows.db[kind]
	db.sort, db.sortReverse = "TIME", false
	if kind == "buffs" then db.ownFirst, db.desaturateOthers = false, false end
	for key, value in pairs(settings) do db[key] = value end
	E:RefreshModule(Rows, true)
	return Shown(Rows.rows[kind] and Rows.rows[kind].container)
end
Same(AuraRow("buffs", { sort = "TIME" }), "5 4 3 2 1", "your buffs by time left")
Same(AuraRow("buffs", { sort = "INDEX" }), "1 2 3 4 5", "your buffs as they came")
Same(AuraRow("buffs", { sort = "TIME", ownFirst = true }), "5 2 3 4 1", "your buffs, yours first")
Same(AuraRow("debuffs", { sort = "TIME" }), "5 4 3 2 1", "your debuffs by time left")
Same(AuraRow("debuffs", { sort = "NAME" }), "5 4 3 2 1", "your debuffs by name")

---------------------------------------------------------------------------
-- The name's side
---------------------------------------------------------------------------
local target = M.frames.target
rawset(target.nameText, "SetJustifyH", function(self, side) self.side = side end)
for _, case in ipairs({ { "LEFT", "LEFT" }, { "RIGHT", "RIGHT" }, { "CENTER", "CENTER" }, { "TOP", "CENTER" } }) do
	M.db.units.target.nameText = case[1]
	target.nameText.side = nil
	Refresh()
	Same(target.nameText.side or "CENTER", case[2], "name set to " .. case[1])
end
-- In the name panel: in the middle of its room, with and without the panel's own text.
M.db.units.target.nameText = "INFO"
M.db.units.target.infoPanel.enabled = true
for _, case in ipairs({ { "[race]", "CENTER" }, { "", "CENTER" } }) do
	M.db.units.target.infoPanel.tag = case[1]
	target.nameText.side = nil
	Refresh()
	Same(target.nameText.side or "CENTER", case[2], "name in the panel, panel text \"" .. case[1] .. "\"")
end

---------------------------------------------------------------------------
-- The pet's happiness
---------------------------------------------------------------------------
E:ApplyStyle("UnitFrames", "Clean", true)
local pet = M.frames.pet
local icon = pet.happiness
if icon then
	local clicks
	rawset(icon, "EnableMouse", function(_, on) clicks = on end)
	rawset(icon, "SetMouseClickEnabled", function(_, on) clicks = on end)
	M.db.units.pet.happiness = true
	Refresh()
	local point, relative = icon:GetPoint(1)
	Check(point == "RIGHT" and relative == pet.health, "the icon sits at the right end of the pet's health bar")
	-- 26 high: a pixel above, between and below the bars, 4 for the power bar.
	Check(icon:GetHeight() <= 26 - 4 - 2 and icon:GetHeight() >= 14, "no taller than the bar: " .. icon:GetHeight())
	Same(clicks, false, "a click on the icon goes to the frame")
	local narrow = pet.nameText:GetWidth()
	M.db.units.pet.happiness = false
	Refresh()
	Check(pet.nameText:GetWidth() >= narrow + icon:GetWidth(), ("the name makes room: %s with, %s without"):format(narrow, pet.nameText:GetWidth()))
	M.db.units.pet.happiness = true
else
	Check(false, "the pet frame has a happiness icon")
end

---------------------------------------------------------------------------
-- The Classic style
---------------------------------------------------------------------------
local T = M.db.units.target
T.debuffs.size = 31 -- the player's own
E:ApplyStyle("UnitFrames", "Portrait", true)
Same(T.debuffs.size, 31, "from one style to another the player's size stays")
Same(T.debuffs.anchor, "TOP", "Portraits: debuffs above")
T.debuffs.size = 26
E:ApplyStyle("UnitFrames", "Classic", true)
Same(T.debuffs.anchor, "BOTTOM", "Classic: debuffs under the frame")
Same(T.buffs.anchor, "BOTTOM", "Classic: buffs under the debuffs")
Same(T.buffs.attachTo, "DEBUFFS", "Classic: buffs attached to the debuffs")
Same(T.debuffs.growthY, "DOWN", "Classic: further rows go down")
-- The Vanilla layouts: the focus starts 40 under the target, the target of
-- target 10 beside it.
local debuffs = target.auras.debuffs.holder
local point, relative, relativePoint, x, y = debuffs:GetPoint(1)
Check(point == "TOPLEFT" and relative == target and relativePoint == "BOTTOMLEFT", "the row hangs from the frame's lower left corner")
if T.debuffs.anchor == "BOTTOM" then
	Check(y <= -(T.castbar.height - T.castbar.offsetY), "the row starts under the cast bar: " .. tostring(y))
	Check(-y + T.debuffs.size <= 40, ("the row ends above the focus: %s"):format(-y + T.debuffs.size))
end
Check(x + T.debuffs.perRow * (T.debuffs.size + T.debuffs.spacing) - T.debuffs.spacing <= T.width + 10, "a full row ends before the target of target")
if icon then
	point, relative = icon:GetPoint(1)
	Check(point == "LEFT" and relative == pet, "Classic: the pet's bar is too thin, the happiness icon stays beside the frame")
end
E:ApplyStyle("UnitFrames", "Clean", true)
Same(T.debuffs.anchor, "TOP", "back to Clean bars: debuffs above")
Same(T.debuffs.growthY, "UP", "back to Clean bars: further rows go up")
Same(T.debuffs.size, 26, "back to Clean bars: their size")
Same(T.buffs.anchor, "TOP", "back to Clean bars: buffs above")
-- What the player changed on Classic stays, as texts a style did not write do.
E:ApplyStyle("UnitFrames", "Classic", true)
T.debuffs.anchor, T.debuffs.size, T.debuffs.perRow = "RIGHT", 33, 5
E:ApplyStyle("UnitFrames", "Clean", true)
Same(("%s %s %s"):format(T.debuffs.anchor, T.debuffs.size, T.debuffs.perRow), "RIGHT 33 5", "back to Clean bars: a row the player changed stays")
Same(T.buffs.anchor, "TOP", "back to Clean bars: the other row goes back")
T.debuffs.anchor, T.debuffs.size, T.debuffs.perRow = "TOP", 26, 9

-- Saved profiles.
local function Saved(own)
	local profile = { modules = { UnitFrames = own } }
	if M.MigrateClassicAuras then M.MigrateClassicAuras(profile) end
	return E.GetPath(own, "units.target.debuffs.anchor"), E.GetPath(own, "units.target.buffs.anchor")
end
local debuffsAt, buffsAt = Saved({ style = "Classic" })
Same(debuffsAt, "BOTTOM", "a saved Classic profile: debuffs")
Same(buffsAt, "BOTTOM", "a saved Classic profile: buffs")
debuffsAt, buffsAt = Saved({ style = "Classic", units = { target = { debuffs = { anchor = "TOP", size = 26, x = 0 }, buffs = { anchor = "RIGHT" } } } })
Same(debuffsAt, "BOTTOM", "a saved Classic profile with the old values: debuffs")
Same(buffsAt, "RIGHT", "a saved Classic profile: buffs the player moved stay")
debuffsAt = Saved({ style = "Classic", units = { target = { debuffs = { y = 20 } } } })
Same(debuffsAt, nil, "a saved Classic profile: debuffs the player shifted stay")
debuffsAt = Saved({ style = "Clean" })
Same(debuffsAt, nil, "a saved profile with another style stays")
-- The Vanilla Original layout has the target at the top of the screen with
-- every style.
do
	local profile = { general = { layout = "EldoVanilla1000" }, modules = { UnitFrames = { style = "Portrait" } } }
	M.MigrateClassicAuras(profile)
	local row = E.GetPath(profile, "modules.UnitFrames.units.target.debuffs") or {}
	Same(("%s %s %s"):format(tostring(row.anchor), tostring(row.growthY), tostring(row.size)), "BOTTOM DOWN nil", "a saved Vanilla Original profile with another style: the side alone")
	profile = { general = { layout = "EldoVanilla1000" } }
	M.MigrateClassicAuras(profile)
	Same(E.GetPath(profile, "modules.UnitFrames.units.target.buffs.anchor"), "BOTTOM", "a saved Vanilla Original profile without unit frame settings")
	profile = { general = { layout = "EldoVanilla1000" }, movers = { EldoUI_Target = { "CENTER", "UIParent", "CENTER", 0, 0 } } }
	M.MigrateClassicAuras(profile)
	Same(profile.modules, nil, "a saved Vanilla Original profile with a target frame the player moved keeps its rows")
	profile = { general = { layout = "EldoModern2000" } }
	M.MigrateClassicAuras(profile)
	Same(profile.modules, nil, "a saved profile of another layout gets nothing")
end

---------------------------------------------------------------------------
-- The Effects tab and the settings search
---------------------------------------------------------------------------
for _, unit in ipairs({ "player", "target", "pet" }) do
	for _, preset in ipairs({ "off", "subtle", "standard", "vivid" }) do
		M.db.editUnit = unit
		local effects = M.db.units[unit].effects
		E:ApplyUnitFXPreset(effects, preset, M.UFX.Consumer(unit))
		E:NormalizeUnitFX(effects, M.UFX.Consumer(unit))
		local before = effects.preset
		local named = 0
		for _, row in ipairs(M.options) do
			if row.type == "select" and row.label == "Effects preset" then
				local values = row.values()
				if not row.hidden() and type(values) == "table" and values[before] then named = named + 1 end
			end
		end
		Same(effects.preset, before, ("%s, \"%s\": the preset after a search"):format(unit, preset))
		Same(named, 1, ("%s, \"%s\": one shown row names it"):format(unit, preset))
	end
end

---------------------------------------------------------------------------
-- Feign Death
---------------------------------------------------------------------------
local function Look()
	local _, _, _, key = E.FrameFX.StateColor("target", true)
	return tostring(key), tostring((E.Portrait.State("target"))), E:FormatTag("[dead]", "target"), E:FormatTag("[status]", "target"),
		E:FormatTag("[health:status:percent]", "target")
end
for _, case in ipairs({
	{ "alive", false, false, false, "nil", "false", "", "" },
	{ "feigning", true, false, true, "nil", "false", "", "" },
	{ "dead", true, false, false, "dead", "true", "Dead", "Dead" },
	{ "a ghost", false, true, false, "ghost", "true", "Ghost", "Ghost" } }) do
	dead, ghost, feigning = case[2], case[3], case[4]
	local color, portrait, tag, status, health = Look()
	Same(color, case[5], case[1] .. ": the bar's state color")
	Same(portrait, case[6], case[1] .. ": the portrait is gray")
	Same(tag, case[7], case[1] .. ": [dead]")
	Same(status, case[8], case[1] .. ": [status]")
	local asDead = health == "Dead" or health == "Ghost"
	Same(asDead, case[7] ~= "", case[1] .. ": the health text says so (" .. tostring(health) .. ")")
end
dead, ghost, feigning = false, false, false

---------------------------------------------------------------------------
-- The flag
---------------------------------------------------------------------------
for _, flag in ipairs(E.AURA_CANDIDATE_FLAGS) do
	if flag.key == "isFromPlayerOrPlayerPet" then Same(flag.label, "Cast by a player", "the flag covers every player") end
end

for _, err in ipairs(World.errors) do
	failed = failed + 1
	print("FAIL: error at " .. err.phase .. ": " .. err.message)
end
print(("%d of %d checks passed"):format(passed, passed + failed))
os.exit(failed == 0 and 0 or 1)
