-- Offline test for the party and raid frames when members change, go out of
-- view or feign death.
-- Run from the repository root:
--   lua5.1 tools/groupframes/test_members.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) and
-- sets up two group buttons the way a group header makes them. The game's
-- aura containers keep what they read until their unit changes or they are
-- told to read again, as Blizzard's do.
-- Checked:
--   * someone leaves and the next member moves up to the same unit: the
--     containers read again, also in combat and with a GUID the game hides;
--     a roster update without a change leaves them alone;
--   * the mark for a missing buff: on a member in view without the buff,
--     not on one out of view, dead or offline; it follows when the member
--     comes into view or out of it, and stays as it is in combat;
--   * a hunter who feigns death is not "Dead", a dead one is.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/groupframes/") or "./"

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
local SECRET = {}
rawset(_G, "issecretvalue", function(value) return value == SECRET end)
rawset(_G, "DEAD", "Dead")
local combat = false
rawset(_G, "InCombatLockdown", function() return combat end)
local member -- who stands at each unit
local function Member(unit) return member and member[unit] end
rawset(_G, "UnitExists", function(unit) return unit == "player" or Member(unit) ~= nil end)
rawset(_G, "UnitIsPlayer", function(unit) return unit == "player" or Member(unit) ~= nil end)
rawset(_G, "UnitIsUnit", function(a, b) return a == b end)
rawset(_G, "UnitGUID", function(unit) local m = Member(unit) return m and m.guid end)
rawset(_G, "UnitIsConnected", function(unit) local m = Member(unit) return not m or not m.offline end)
rawset(_G, "UnitIsVisible", function(unit) local m = Member(unit) return not m or not m.away end)
rawset(_G, "UnitIsDead", function(unit) local m = Member(unit) return m and m.dead or false end)
rawset(_G, "UnitIsGhost", function() return false end)
rawset(_G, "UnitIsDeadOrGhost", function(unit) return UnitIsDead(unit) end)
rawset(_G, "UnitIsFeignDeath", function(unit) local m = Member(unit) return m and m.feign or false end)
-- The player's buff is on every member; one out of view has no auras.
rawset(C_UnitAuras, "GetAuraDataBySpellName", function(unit, name)
	local m = Member(unit)
	if name == "Test Buff" and not (m and (m.away or m.unbuffed)) then return { name = name } end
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

-- A file local that a function of the module reaches.
local function Local(module, name)
	local queue, seen = {}, {}
	for _, value in pairs(module) do if type(value) == "function" then queue[#queue + 1] = value end end
	local index = 1
	while queue[index] do
		local fn = queue[index]
		index = index + 1
		if not seen[fn] then
			seen[fn] = true
			for up = 1, 60 do
				local key, value = debug.getupvalue(fn, up)
				if not key then break end
				if key == name and value ~= nil then return value end
				if type(value) == "function" then queue[#queue + 1] = value end
			end
		end
	end
end

E:SetModuleEnabled("GroupFrames", true)
local M = E.modules.GroupFrames
Check(M.active, "the module runs")
E.GetGroupBuffRules = function() return { { names = { ["Test Buff"] = true }, icon = 135987 } } end
M.db.party.auras = true
M.db.party.buffs.missing = true

local SetupButton = Local(M, "SetupButton")
assert(SetupButton, "SetupButton not found")
local function Person(guid, more)
	local person = more or {}
	person.guid = guid
	return person
end
member = { party1 = Person("Player-1-A"), party2 = Person("Player-1-B"), party3 = Person("Player-1-C") }

local refreshed = {}
E.AuraWidget.Refresh = function(container) refreshed[container] = (refreshed[container] or 0) + 1 end
local function Button(unit)
	local button = CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate")
	button:SetAttribute("unit", unit)
	SetupButton(button, "party")
	return button
end
local one, two = Button("party1"), Button("party2")
Check(type(one.containers) == "table" and next(one.containers) ~= nil, "the buttons have the game's aura containers")
local function Roster()
	refreshed = {}
	M:OnRosterUpdate()
	local first, second = 0, 0
	for _, container in pairs(one.containers or {}) do first = first + (refreshed[container] or 0) end
	for _, container in pairs(two.containers or {}) do second = second + (refreshed[container] or 0) end
	return first, second
end
local all = 0
for _ in pairs(two.containers or {}) do all = all + 1 end

---------------------------------------------------------------------------
-- Someone leaves
---------------------------------------------------------------------------
local first, second = Roster()
Same(first + second, 0, "a roster update without a change reads nothing again")
member.party2, member.party3 = member.party3, nil
first, second = Roster()
Same(first, 0, "party2 left: party1's containers stay")
Same(second, all, "party2 left, party3 moved up: its containers read again")
first, second = Roster()
Same(first + second, 0, "the next update reads nothing again")
combat = true
member.party2 = Person("Player-1-D")
first, second = Roster()
Same(second, all, "the same in combat")
member.party2 = Person(SECRET)
first, second = Roster()
Same(second, all, "a hidden GUID may be anyone's")
combat = false
member.party2 = Person("Player-1-E")
Roster()

---------------------------------------------------------------------------
-- The missing buff
---------------------------------------------------------------------------
local function Mark() return one.missingBuff:IsShown() and true or false end
local function Event(event) one:GetScript("OnEvent")(one, event, "party1") end
local function Is(person, what, want)
	member.party1 = person
	person.guid = "Player-1-A"
	Roster()
	Same(Mark(), want, what)
end
Is({}, "a member with the buff", false)
Is({ unbuffed = true }, "a member without the buff", true)
Is({ unbuffed = true, away = true }, "a member out of view", false)
Is({ away = true }, "a member with the buff out of view", false)
Is({ unbuffed = true, dead = true }, "a dead member", false)
Is({ unbuffed = true, offline = true }, "an offline member", false)
-- Between roster updates.
for _, event in ipairs({ "UNIT_PHASE", "UNIT_IN_RANGE_UPDATE" }) do
	Is({ unbuffed = true, away = true }, event .. ": out of view", false)
	member.party1.away = nil
	Event(event)
	Same(Mark(), true, event .. ": comes into view without the buff")
	member.party1.away = true
	combat = true
	Event(event)
	Same(Mark(), true, event .. ": in combat the mark stays")
	combat = false
	Event(event)
	Same(Mark(), false, event .. ": out of view again")
end
-- A change of auras alone.
Is({ away = true }, "away", false)
one:GetScript("OnEvent")(one, "UNIT_AURA", "party1", { isFullUpdate = false })
Same(Mark(), false, "auras change on a member out of view")
member.party1 = Person("Player-1-A", { unbuffed = true })
one:GetScript("OnEvent")(one, "UNIT_AURA", "party1", { isFullUpdate = false })
Same(Mark(), true, "the buff runs out on a member in view")

---------------------------------------------------------------------------
-- Feign Death
---------------------------------------------------------------------------
local UnitStatus = Local(M, "UnitStatus")
assert(UnitStatus, "UnitStatus not found")
member.party1 = Person("Player-1-A", { dead = true })
Same(UnitStatus("party1"), "Dead", "a dead hunter")
member.party1 = Person("Player-1-A", { dead = true, feign = true })
Same(UnitStatus("party1"), nil, "a feigning hunter")

for _, err in ipairs(World.errors) do
	failed = failed + 1
	print("FAIL: error at " .. err.phase .. ": " .. err.message)
end
print(("%d of %d checks passed"):format(passed, passed + failed))
os.exit(failed == 0 and 0 or 1)
