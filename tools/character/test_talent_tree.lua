-- Offline test for the talent tree with the most points (Core/TalentTree.lua)
-- and everything that reads it.
-- Run from the repository root:
--   lua5.1 tools/character/test_talent_tree.lua
-- WoW: Forever gives each class one specialization of the class's own name,
-- damage for all of them, so the game's specialization calls answer 1,
-- "Warrior" and "DAMAGER" here, whatever the talents. This starts all of
-- EldoUI in the offline game (tools/harness/wow.lua) with a talent tree as
-- the client builds them: three groups of nodes side by side, each node in
-- further groups the display list doesn't name, and the list in an order of
-- its own. Checked:
--   * the tree with the most points, counted from the left, in every class;
--   * without points, with unreadable points and without talents: none;
--   * new points are seen after the game's event, also by a listener of the
--     same event;
--   * the item score's spec, the suggested role, the shaman's cooldown set,
--     the spec names of the Info Bar and the character window, the plate
--     rules' role and talent group, and the Cooldown Manager's label.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/character/") or "./"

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
-- The game's talents
---------------------------------------------------------------------------
local SECRET = {}
rawset(_G, "issecretvalue", function(value) return value == SECRET end)
local class = "WARRIOR"
local points = { 0, 0, 0 } -- per tree, from the left
local groupRole, talentGroup, config = "NONE", 1, 7
local NAMES = { "Left", "Middle", "Right" }

rawset(_G, "UnitClass", function(unit) if unit == "player" then return class:sub(1, 1) .. class:sub(2):lower(), class, 1 end end)
rawset(_G, "UnitGroupRolesAssigned", function() return groupRole end)
rawset(_G, "PlayerUtil", { GetCurrentSpecID = function() return 1491 end })
rawset(_G, "C_SpecializationInfo", {
	GetSpecialization = function() return 1 end,
	GetSpecializationInfo = function() return 1491, (UnitClass("player")), "", 626008, "DAMAGER" end,
	GetActiveSpecGroup = function() return talentGroup end,
})
rawset(_G, "C_ClassTalents", {
	GetActiveConfigID = function() return config end,
	GetTraitTreeForSpec = function(spec) return spec == 1491 and 1117 or nil end,
})
-- Two nodes a tree, the trees at the client's own places (TraitNode: 1020,
-- 5020 and 9080). Groups 11, 12, 13 are the trees; 5 to 8 are others.
rawset(_G, "C_Traits", {
	GetConfigInfo = function() return { treeIDs = { 1117 } } end,
	GetTreeNodes = function() return { 301, 101, 202, 102, 201, 302 } end,
	GetGroupDisplayInfoByTreeID = function()
		return { { groupID = 13, displayName = "Right", icon = 3, orderIndex = 0 }, { groupID = 11, displayName = "Left", icon = 1, orderIndex = 1 },
			{ groupID = 12, displayName = "Middle", icon = 2, orderIndex = 2 } }
	end,
	GetNodeInfo = function(_, node)
		local tree, index = math.floor(node / 100), node % 100
		local spent = points[tree]
		if type(spent) == "number" then spent = index == 1 and math.min(spent, 5) or math.max(spent - 5, 0) end
		return { ID = node, groupIDs = { 5, 10 + tree, 5 + tree }, posX = ({ 1020, 5020, 9080 })[tree] + index * 600, ranksPurchased = spent }
	end,
})

World.phase = "load"
World.LoadAddOn("EldoUI")
local E = World.addons.EldoUI.ns
-- Hears the talent event like any module, and asks right away.
local heard
local listener = {}
E:RegisterEvent("TRAIT_CONFIG_UPDATED", function() if E.TalentTree then heard = E:TalentTree() end end, listener)
World.phase = "PLAYER_LOGIN"
World.loggedIn = true
World.Fire("PLAYER_LOGIN")
World.phase = "PLAYER_ENTERING_WORLD"
World.Fire("PLAYER_ENTERING_WORLD", true, false)
World.phase = "timers"
World.RunTimers(5)
World.phase = "test"

-- What a module's own function reads: the upvalue of that name.
local function Upvalue(fn, name)
	for index = 1, 60 do
		local key, value = debug.getupvalue(fn, index)
		if key == name then return value end
		if not key then return nil end
	end
end

-- The item score keeps the class it read first; a test has several.
local ItemClass = Upvalue(E.ItemScore.IsManualSpec, "Class")
local function ForgetClass()
	for index = 1, 5 do
		if debug.getupvalue(ItemClass, index) == "playerClass" then debug.setupvalue(ItemClass, index, nil) end
	end
end

local function Talents(newClass, a, b, c, role)
	class, points, groupRole = newClass, { a, b, c }, role or "NONE"
	ForgetClass()
	World.clock = World.clock + 60
	World.Fire("TRAIT_CONFIG_UPDATED", config)
end
---------------------------------------------------------------------------
-- The tree, the spec and the role
---------------------------------------------------------------------------
local Tree = E.TalentTree or function() end
Talents("WARRIOR", 0, 0, 0)
Same((Tree(E)), nil, "no points: no tree")
Same((E:DetectRole()), "melee", "no points: the class's role")
Same(select(2, E:DetectRole()), "class", "no points: the role comes from the class")
Same(E.ItemScore:PlayerSpec(), "WARRIOR_ARMS", "no points: the class's first damage tree")

-- Each class: the spec and role of the left, middle and right tree.
local EXPECT = {
	WARRIOR = { "WARRIOR_ARMS", "melee", "WARRIOR_FURY", "melee", "WARRIOR_PROT", "tank" },
	PALADIN = { "PALADIN_HOLY", "healer", "PALADIN_PROT", "tank", "PALADIN_RET", "melee" },
	HUNTER = { "HUNTER_BM", "ranged", "HUNTER_MM", "ranged", "HUNTER_SV", "ranged" },
	ROGUE = { "ROGUE_ASSA", "melee", "ROGUE_COMBAT", "melee", "ROGUE_SUB", "melee" },
	PRIEST = { "PRIEST_DISC", "healer", "PRIEST_HOLY", "healer", "PRIEST_SHADOW", "ranged" },
	SHAMAN = { "SHAMAN_ELE", "ranged", "SHAMAN_ENH", "melee", "SHAMAN_RESTO", "healer" },
	MAGE = { "MAGE_ARCANE", "ranged", "MAGE_FIRE", "ranged", "MAGE_FROST", "ranged" },
	WARLOCK = { "WARLOCK_AFF", "ranged", "WARLOCK_DEMO", "ranged", "WARLOCK_DESTRO", "ranged" },
	DRUID = { "DRUID_BALANCE", "ranged", "DRUID_CAT", "melee", "DRUID_RESTO", "healer" },
}
for token, want in pairs(EXPECT) do
	for tree = 1, 3 do
		Talents(token, tree == 1 and 31 or 3, tree == 2 and 31 or 4, tree == 3 and 31 or 5)
		local index, name, icon, spent = Tree(E)
		Same(index, tree, token .. ": tree")
		Same(name, NAMES[tree], token .. ": the tree's name")
		Same(icon, tree, token .. ": the tree's icon")
		Same(spent, 31, token .. ": its points")
		Same(heard, tree, token .. ": a listener of the same event")
		Same(E.ItemScore:PlayerSpec(), want[tree * 2 - 1], token .. ": spec for the item score")
		local role, source = E:DetectRole()
		Same(role, want[tree * 2], token .. " " .. NAMES[tree] .. ": suggested role")
		Same(source, "spec", token .. ": where the role comes from")
	end
end

-- Feral with the group role tank is a bear; another group role doesn't
-- overrule the talents.
Talents("DRUID", 0, 31, 5, "TANK")
Same((E:DetectRole()), "tank", "feral, tank in the group")
Same(E.ItemScore:PlayerSpec(), "DRUID_BEAR", "feral, tank in the group: spec")
Talents("WARRIOR", 0, 0, 0, "TANK")
Same((E:DetectRole()), "tank", "no points: the group role")
Same(select(2, E:DetectRole()), "group", "no points: the role comes from the group")
-- Unreadable points and a client without talents.
Talents("WARRIOR", SECRET, SECRET, SECRET)
Same((Tree(E)), nil, "unreadable points: no tree")
config = nil
Talents("WARRIOR", 5, 0, 0)
Same((Tree(E)), nil, "no talent configuration: no tree")
config = 7
World.clock = World.clock + 60
Same((Tree(E)), 1, "found again without an event, a while later")

---------------------------------------------------------------------------
-- Who reads it
---------------------------------------------------------------------------
-- The shaman's cooldown set.
local Totems = E.modules.ShamanTotems
Totems.db.cooldowns.roleSet = "auto"
E.db.general.role = "none"
local Known = Totems.Known
Totems.Known = function() return false end
Talents("SHAMAN", 31, 0, 5)
Same(Totems:CooldownRole(), "caster", "Elemental: the caster set")
Talents("SHAMAN", 5, 31, 0)
Same(Totems:CooldownRole(), "melee", "Enhancement: the melee set")
Talents("SHAMAN", 0, 5, 31)
Same(Totems:CooldownRole(), "healer", "Restoration: the healer set")
E.db.general.role = "ranged"
Same(Totems:CooldownRole(), "caster", "the Ranged role picked by hand: the caster set")
E.db.general.role = "none"
Totems.Known = Known

-- The names.
Talents("WARRIOR", 3, 0, 31)
local spec = E.dataTexts and E.dataTexts.Spec
Check(type(spec) == "table", "Info Bar: the spec block is there")
if spec then
	Check(tostring(spec.text()):find("Right", 1, true) ~= nil, "Info Bar: names the tree, got " .. tostring(spec.text()))
	Check(tContains(spec.events, "TRAIT_CONFIG_UPDATED"), "Info Bar: hears new talents")
end
local headerName = Upvalue(E.modules.Character.UpdateHeader, "SpecName")
Same(headerName and headerName(), "Right", "character window: names the tree")
Same(E:AddonSetupKeyLabel("CooldownManager"), "Warrior", "Cooldown Manager: the class once, not \"Warrior Warrior\"")

-- Nameplate rules: role and talent group.
local Context
for _, fn in pairs(E.modules.Nameplates) do
	if type(fn) == "function" and not Context then
		Context = Upvalue(fn, "FilterContext")
		local inner = not Context and Upvalue(fn, "EvaluateFilters")
		if type(inner) == "function" then Context = Upvalue(inner, "FilterContext") end
	end
end
Check(type(Context) == "function", "nameplates: the rules' facts found")
if Context then
	Same(Context().role, "TANK", "nameplates: a protection warrior's role without a group")
	Talents("PRIEST", 0, 31, 0)
	Same(Context().role, "HEALER", "nameplates: a holy priest's role")
	Talents("MAGE", 0, 31, 0)
	Same(Context().role, "DAMAGER", "nameplates: a mage's role")
	Talents("MAGE", 0, 31, 0, "TANK")
	Same(Context().role, "TANK", "nameplates: the group role comes first")
	talentGroup = 2
	Same(Context().spec, 2, "nameplates: the second talent group")
	talentGroup = 1
	Same(Context().spec, 1, "nameplates: the first talent group")
end

for _, err in ipairs(World.errors) do
	failed = failed + 1
	print("FAIL: error at " .. err.phase .. ": " .. err.message)
end
print(("%d of %d checks passed"):format(passed, passed + failed))
os.exit(failed == 0 and 0 or 1)
