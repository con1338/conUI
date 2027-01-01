-- Offline test for nameplates whose unit or whose fight is known late.
-- Run from the repository root:
--   lua5.1 tools/nameplates/test_late_state.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua)
-- with an enemy's plate on the screen.
-- Checked:
--   * a style rule by name reaches a plate whose name arrives after it, and
--     leaves it again with another name; a rule by NPC ID needs no name;
--   * "Enemy plates only in combat": off out of combat, on in one, also
--     after a reload in a fight, when the lockdown is not up yet; the end of
--     the fight hides the plates again.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/nameplates/") or "./"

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
local lockdown, fighting, name = false, false, nil
rawset(_G, "InCombatLockdown", function() return lockdown end)
rawset(_G, "UnitAffectingCombat", function() return fighting end)
rawset(_G, "IsInInstance", function() return false, "none" end)
rawset(_G, "UnitExists", function(unit) return unit == "player" or unit == "nameplate1" end)
rawset(_G, "UnitIsPlayer", function(unit) return unit == "player" end)
rawset(_G, "UnitIsGameObject", function() return false end)
rawset(_G, "UnitReaction", function() return 2 end)
rawset(_G, "UnitCanAttack", function() return true end)
rawset(_G, "UnitIsUnit", function(a, b) return a == b end)
rawset(_G, "UnitGUID", function(unit) return unit == "nameplate1" and "Creature-0-1-0-1-448-0000000001" or "Player-1-A" end)
rawset(_G, "UnitName", function(unit) if unit == "nameplate1" then return name end return "Tester" end)
local nameplate = CreateFrame("Frame")
nameplate.UnitFrame = CreateFrame("Button", nil, nameplate)
rawset(C_NamePlate, "GetNamePlateForUnit", function(unit) return unit == "nameplate1" and nameplate or nil end)
rawset(C_NamePlate, "GetNamePlates", function() return { nameplate } end)
local cvars = { nameplateShowEnemies = "1" }
rawset(C_CVar, "GetCVar", function(key) return cvars[key] end)
rawset(C_CVar, "SetCVar", function(key, value) cvars[key] = tostring(value) return true end)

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

E:SetModuleEnabled("Nameplates", true)
for _, key in ipairs({ "enabled", "replace", "hide" }) do E:SetBlizzardElement("nameplates", key, true, true) end
local M = E.modules.Nameplates
Check(M.active, "the module runs")

---------------------------------------------------------------------------
-- The rule by name
---------------------------------------------------------------------------
local plates = M.internal.plates
local function Rule(names)
	M.db.styleFilters.enabled = true
	M.db.styleFilters.rules = { M.NewRule and M.NewRule() or {} }
	local rule = M.db.styleFilters.rules[1]
	for key, value in pairs({ enabled = true, name = "Hogger", reaction = "any", unitType = "any", classification = "any",
		target = "any", focus = "any", mouseover = "any", playerCombat = "any", unitCombat = "any", quest = "any",
		behindCamera = "any", creature = "any", role = "any", spec = 0, instance = "any", levelMin = 0, levelMax = 0,
		names = names, casting = "any", castImportant = "any", executeZone = "any", executeLower = 20, healthColorOn = true,
		healthColor = { 1, 0, 1 }, texture = "", scale = 1, alpha = 0, glow = "none", threatBorder = "keep", execute = "keep",
		sizeWidth = 0, sizeHeight = 0 }) do rule[key] = value end
end
local function Matched()
	local plate = plates.nameplate1
	return plate and plate.filter and plate.filter.matched[1] or nil
end
local function Name(text)
	name = text
	local plate = plates.nameplate1
	for frame in pairs(World.events.UNIT_NAME_UPDATE or {}) do
		if frame.plate == plate then frame:GetScript("OnEvent")(frame, "UNIT_NAME_UPDATE", "nameplate1") end
	end
end
Rule("hogger")
World.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
Check(plates.nameplate1 ~= nil, "the plate is EldoUI's")
Same(Matched(), nil, "no name yet: the rule waits")
Name("Hogger")
Same(Matched(), "Hogger", "the name arrives: the rule takes the plate")
Name("Princess")
Same(Matched(), nil, "another name: the rule lets go")
World.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
name = nil
Rule("448")
World.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
Same(Matched(), "Hogger", "a rule by NPC ID needs no name")

---------------------------------------------------------------------------
-- Enemy plates only in combat
---------------------------------------------------------------------------
local function Apply()
	M:ApplyCVars()
	return cvars.nameplateShowEnemies
end
M.db.cvars.enemiesInCombatOnly = true
Same(Apply(), "0", "out of combat: off")
fighting, lockdown = true, true
cvars.nameplateShowEnemies = "1"
Same(Apply(), "1", "a reload in a fight, lockdown up: they stay")
lockdown = false
Same(Apply(), "1", "a reload in a fight, lockdown late: they stay")
fighting = false
World.Fire("PLAYER_REGEN_ENABLED")
Same(cvars.nameplateShowEnemies, "0", "the fight ends: off")
World.Fire("PLAYER_REGEN_DISABLED")
Same(cvars.nameplateShowEnemies, "1", "a fight starts: on")
-- The end of a fight with work waiting for it, while the game still counts
-- the player as fighting for a moment.
fighting, lockdown = true, true
M:ApplyCVars()
lockdown = false
World.Fire("PLAYER_REGEN_ENABLED")
Same(cvars.nameplateShowEnemies, "0", "the fight ends with a change waiting: off")

for _, err in ipairs(World.errors) do
	failed = failed + 1
	print("FAIL: error at " .. err.phase .. ": " .. err.message)
end
print(("%d of %d checks passed"):format(passed, passed + failed))
os.exit(failed == 0 and 0 or 1)
