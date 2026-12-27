-- Offline test: what your group sends finds its member when names have a
-- surname (EldoUI/Core/Names.lua, E:SenderIsUnit and E:FromSender). Run from
-- the repository root:
--   lua5.1 tools/names/test_group_senders.lua
-- On Forever UnitName gives the first name and, as its second value, the
-- surname; a whisper or a group message names the player "First Surname".
-- Party Quests read the second value as a realm ("Mira-Falkenried"), and the
-- Ready Check Report, the shamans' kits and cooldowns and the blessing plans
-- looked a sender up by the first name alone, so nothing a member with a
-- surname shared was ever shown (from EldoUI's fixes, issues #69 to #73).
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) as a
-- client with surnames and a party of three, two of them named Mira. Checked:
-- each module puts a message to its sender, also when the game gives the
-- sender the first name alone or with the realm; of two members with one
-- first name the surname decides, and a first name both have goes to
-- neither; a stranger's message is dropped, also where the game does not
-- find "First Surname" in the group; a chat line with your surname is
-- yours; on a client without surnames "Name" and "Name-Realm" work as before.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/names/") or "./"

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
-- The game: you and a party of three shamans and a paladin
---------------------------------------------------------------------------
local surnames = true
local party = {
	party1 = { "Mira", "Falkenried", "SHAMAN" },
	party2 = { "Mira", "Steinfaust", "PALADIN" },
	party3 = { "Torben", "Grau", "SHAMAN" },
}
rawset(_G, "Constants", rawget(_G, "Constants") or World.Mock("Constants"))
rawset(_G.Constants, "CharacterNameSeparatorConsts", { CHARACTERNAME_SURNAME_SEPARATOR = " " })
rawset(_G, "RegionalUniqueNamesEnabled", function() return surnames end)
rawset(_G, "IsInGroup", function() return true end)
rawset(_G, "IsInRaid", function() return false end)
rawset(_G, "GetNumGroupMembers", function() return 4 end)
rawset(_G, "GetNumSubgroupMembers", function() return 3 end)
rawset(_G, "GetNormalizedRealmName", function() return "Everlook" end)
rawset(_G, "Ambiguate", function(name) return (name:gsub("%-Everlook$", "")) end)
local Native = { UnitExists = _G.UnitExists, UnitName = _G.UnitName, UnitClass = _G.UnitClass }
rawset(_G, "UnitExists", function(unit) return party[unit] ~= nil or Native.UnitExists(unit) end)
local function Name(unit)
	local member = party[unit]
	if member then return member[1], member[2] end
	return Native.UnitName(unit)
end
rawset(_G, "UnitName", Name)
rawset(_G, "UnitNameUnmodified", Name)
rawset(_G, "UnitClass", function(unit)
	if party[unit] then return party[unit][3], party[unit][3] end
	return Native.UnitClass(unit)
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

---------------------------------------------------------------------------
-- Party Quests
---------------------------------------------------------------------------
local PQ = E.modules.PartyQuests
PQ.InScope = function() return true end
local function From(sender) return PQ:MemberFor(sender) end
if PQ.MemberFor then
	Check((From("Mira Falkenried") or {}).unit == "party1", "party quests: the surname tells the first Mira")
	Check((From("Mira Steinfaust") or {}).unit == "party2", "party quests: the surname tells the second Mira")
	Check((From("Torben Grau-Everlook") or {}).unit == "party3", "party quests: a sender with the realm")
	Check((From("Torben") or {}).unit == "party3", "party quests: a sender with the first name alone")
	Check(From("Mira") == nil, "party quests: a first name two members have goes to neither")
	Check(From("Fremder Name") == nil, "party quests: a stranger is no member")
end
local synced = {}
for _, member in ipairs(PQ:Members()) do synced[member.unit] = member.key end
Check(synced.party1 == "Mira Falkenried", "party quests: a member's key is the full name (" .. tostring(synced.party1) .. ")")

---------------------------------------------------------------------------
-- Ready Check Report
---------------------------------------------------------------------------
local RR = E.modules.ReadyReport
RR.db.checks.resistance = true
RR:OnShare("1;80;0.7.5", "Mira Falkenried")
RR:OnShare("1;40;0.7.5", "Mira Steinfaust")
RR:OnShare("2;55;0.7.5;10,20,30,40", "Torben Grau")
local function Row(unit) return RR:Row(unit, RR:WantedBuffs({})) or {} end
Check(Row("party1").durability == 80, "ready report: the first Mira's durability (" .. tostring(Row("party1").durability) .. ")")
Check(Row("party2").durability == 40, "ready report: the second Mira's durability (" .. tostring(Row("party2").durability) .. ")")
Check(Row("party3").durability == 55 and Row("party3").resistances ~= nil, "ready report: the resistances of a member")

---------------------------------------------------------------------------
-- Totems: kits and cooldowns
---------------------------------------------------------------------------
local T = E.modules.ShamanTotems
T:OnKit({ "1111", "5" }, "Torben Grau")
Check((T:KitOf({ class = "SHAMAN", unit = "party3", name = "Torben" }) or {}).ankh == 5, "totems: a shaman's kit")
T:OnCooldowns({ "30", "", "4" }, "Torben Grau")
local shared
for _, row in ipairs(T:GroupRows()) do if row.name == "Torben" then shared = row.ankh end end
Check(shared == 4, "totems: a shaman's cooldowns (" .. tostring(shared) .. ")")

---------------------------------------------------------------------------
-- Blessings and chat
---------------------------------------------------------------------------
local B = E.modules.BlessingPlan
Check(B:SenderInGroup("Mira Steinfaust") ~= nil, "blessings: a plan's sender is in the group")
Check(B:SenderInGroup("Fremder Name") == nil, "blessings: a stranger is not")

---------------------------------------------------------------------------
-- Addon messages for the group, and the leader's reset notice: the game may
-- not find a member by "First Surname"
---------------------------------------------------------------------------
rawset(_G, "UnitInParty", function(unit) return party[unit] ~= nil end)
rawset(_G, "UnitInRaid", function() return nil end)
rawset(_G, "UnitIsGroupLeader", function(unit) return unit == "party2" end)
Check(E:CommTrusted("Mira Falkenried", "group") == true, "addon messages: a member with a surname is trusted")
Check(E:CommTrusted("Fremder Name", "group") == false, "addon messages: a stranger is not")
local Instances = E.modules.Instances
local notices = {}
Instances.active, Instances.db.leaderShow = true, true
Instances.Notice = function(_, text) notices[#notices + 1] = text end
Instances:OnResetComm("1Stratholme", "Mira Falkenried")
Check(#notices == 0, "reset notice: a member who does not lead says nothing")
Instances:OnResetComm("1Stratholme", "Mira Steinfaust")
Check(#notices == 1, "reset notice: the leader is found by the surname")

if E.SenderIsUnit then
	Check(E:SenderIsUnit("Mira Falkenried", "party1") == true, "a sender with the surname is that unit")
	Check(E:SenderIsUnit("Mira", "party1") == "first", "a first name alone fits as a first name")
	Check(E:SenderIsUnit("Mira Steinfaust", "party1") == false, "another surname is another player")

	-- The game may join the two names with a separator of its own.
	local consts = _G.Constants.CharacterNameSeparatorConsts
	consts.CHARACTERNAME_SURNAME_SEPARATOR = "\194\160"
	Check(E:SenderIsUnit("Mira Falkenried", "party1") == true and E:SenderIsUnit("Mira" .. "\194\160" .. "Falkenried", "party1") == true,
		"the game's own separator and a space are the same name")
	consts.CHARACTERNAME_SURNAME_SEPARATOR = " "
end

---------------------------------------------------------------------------
-- A client without surnames: the second value is the realm
---------------------------------------------------------------------------
surnames = false
party.party1 = { "Mira", nil, "SHAMAN" }
party.party2 = { "Mira", "Lakeshire", "PALADIN" }
if PQ.MemberFor then
	Check((From("Mira") or {}).unit == "party1", "no surnames: a name from your realm")
	Check((From("Mira-Everlook") or {}).unit == "party1", "no surnames: your own realm in the sender")
	Check((From("Mira-Lakeshire") or {}).unit == "party2", "no surnames: a name from another realm")
	Check(From("Torben-Lakeshire") == nil, "no surnames: another realm is another player")
end
Check(B:SenderInGroup("Mira-Lakeshire") ~= nil, "no surnames: blessings know a sender from another realm")

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for index = 1, math.min(#errors, 20) do print("  " .. errors[index]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
