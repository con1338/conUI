-- Offline test: what My Adventure writes about standings and skills
-- (EldoUI/Modules/LootGuide/Adventure/Chronicle.lua), and the professions
-- the Loot Guide reads (Modules/LootGuide/Player.lua). Run from the
-- repository root:
--   lua5.1 tools/lootguide/test_chronicle.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) and
-- sends the game's events. Checked:
--   * "New standing" is written when a faction's standing rises, once, and
--     not for a reputation gain within a standing, not after the next login,
--     not for a loss and not for a faction seen for the first time; a rise
--     while nothing was written is caught up; the event's own number (the
--     reputation) is never taken for a standing;
--   * the game's skill list leaves out the skills under a closed header:
--     opening one writes none of them as new, closing and opening neither,
--     while a new weapon skill under an open header and a new profession are
--     written, also while another header is closed;
--   * a profession at its cap is still written;
--   * with the Professions header closed the Loot Guide still knows your
--     professions, and reads the other skills from the list.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/lootguide/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
for _, name in ipairs({ "EldoUI_LootData", "EldoUI_Locale_deDE" }) do World.AddAddon(name) end
World.Install()

-- The game's factions and skills.
local factions = {
	{ factionID = 1118, name = "Classic", isHeader = true, reaction = 4 },
	{ factionID = 72, name = "Stormwind", reaction = 5, currentStanding = 3100 },
	{ factionID = 529, name = "Argent Dawn", reaction = 4, currentStanding = 10 },
}
C_Reputation = C_Reputation or {}
C_Reputation.GetNumFactions = function() return #factions end
C_Reputation.GetFactionDataByIndex = function(index) return factions[index] end
C_Reputation.GetFactionDataByID = function(id)
	for _, faction in ipairs(factions) do if faction.factionID == id then return faction end end
end
local WEAPONS, LANGUAGES, PROFESSIONS = 6, 10, 11
local collapsed = { [WEAPONS] = true }
local skillTree = {
	{ id = WEAPONS, name = "Weapon Skills", { 43, "Swords", 100, 100 }, { 95, "Defense", 100, 100 } },
	{ id = LANGUAGES, name = "Languages", { 98, "Language: Common", 300, 300 } },
	{ id = PROFESSIONS, name = "Professions", { 186, "Mining", 70, 75 } },
}
local function Lines()
	local out = {}
	for _, header in ipairs(skillTree) do
		out[#out + 1] = { skillID = header.id, name = header.name, isHeader = true, isCollapsed = collapsed[header.id] or false,
			rank = 0, maxRank = 0, parentSkillLineID = 0, skillLineCategoryID = 0 }
		if not collapsed[header.id] then
			for _, line in ipairs(header) do
				out[#out + 1] = { skillID = line[1], name = line[2], isHeader = false, isCollapsed = false, rank = line[3], maxRank = line[4],
					parentSkillLineID = 0, skillLineCategoryID = header.id }
			end
		end
	end
	return out
end
C_SkillInfo = { GetNumSkillLines = function() return #Lines() end, GetSkillLineInfo = function(index) return Lines()[index] end }
GetProfessions = function() return 1, skillTree[3][2] and 2 or nil end
GetProfessionInfo = function(index)
	local line = skillTree[3][index]
	return line[2], 134400, line[3], line[4], 0, 0, line[1]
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
E:SetModuleEnabled("LootGuide", true)
World.RunTimers(3)
local A, J, LG = E.Adventure, E.Journal, E.LootGuide
if not A:Running() then E:SetModuleEnabled("Adventure", true) end
World.RunTimers(20)
Check(J:Recording() and A.Chronicle.Ready(), "My Adventure is recording")

local rows = {}
local Log = J.Log
J.Log = function(self, kind, fields)
	rows[#rows + 1] = kind .. ":" .. tostring(fields.faction or fields.profession) .. ":" .. tostring(fields.standing or fields.rank)
	return Log(self, kind, fields)
end
-- The rows written since the last look.
local function Written()
	local text = table.concat(rows, " ")
	rows = {}
	return text
end
local function Is(text, what)
	local got = Written()
	Check(got == text, what .. ": \"" .. text .. "\", got \"" .. got .. "\"")
end

---------------------------------------------------------------------------
-- Standings
---------------------------------------------------------------------------
local stormwind, dawn = factions[2], factions[3]
local function Gain(faction, value, reaction)
	faction.currentStanding, faction.reaction = value, reaction or faction.reaction
	World.Fire("FACTION_STANDING_CHANGED", faction.factionID, value)
	World.RunTimers(1)
end
Gain(stormwind, 3200)
Is("", "the first reputation after a login, within Friendly")
Gain(stormwind, 9050, 6)
Is("rep:Stormwind:6", "the rise to Honored")
Gain(stormwind, 9100)
Is("", "more reputation within Honored")
Gain(stormwind, 8900, 5)
Is("", "a loss down to Friendly")
local function Login()
	A.Chronicle.Arm()
end
Login()
Gain(stormwind, 8950)
Is("", "the first reputation after the next login")
dawn.reaction = 5
Login()
Gain(dawn, 3050)
Is("rep:Argent Dawn:5", "a rise while nothing was written is caught up")
factions[4] = { factionID = 609, name = "Cenarion Circle", reaction = 4, currentStanding = 0 }
Gain(factions[4], 50)
Is("", "a faction seen for the first time")
Gain(factions[4], 3010, 5)
Is("rep:Cenarion Circle:5", "its first rise")
factions[4].reaction = nil
World.Fire("FACTION_STANDING_CHANGED", 609, 21000)
World.RunTimers(1)
Is("", "a faction without a standing: not its reputation number")
factions[4].reaction = 5

---------------------------------------------------------------------------
-- Skills
---------------------------------------------------------------------------
local function SkillsChanged()
	World.Fire("SKILL_LINES_CHANGED")
	World.RunTimers(1)
end
SkillsChanged()
Is("", "Weapon Skills closed since the login")
collapsed[WEAPONS] = nil
SkillsChanged()
Is("", "opening Weapon Skills")
collapsed[WEAPONS] = true
SkillsChanged()
collapsed[WEAPONS] = nil
SkillsChanged()
Is("", "closing and opening it again")
collapsed[LANGUAGES] = true
SkillsChanged()
table.insert(skillTree[1], { 44, "Axes", 1, 100 })
SkillsChanged()
Is("skill:Axes:1", "a new weapon skill, with Languages closed")
SkillsChanged()
Is("", "only once")
collapsed[LANGUAGES] = nil
SkillsChanged()
Is("", "opening Languages")
collapsed[PROFESSIONS] = true
SkillsChanged()
table.insert(skillTree[3], { 171, "Alchemy", 1, 75 })
SkillsChanged()
Is("profession:Alchemy:nil", "a new profession, with Professions closed")
skillTree[3][1][3] = 75
SkillsChanged()
Is("skill:Mining:75", "Mining at its cap")

---------------------------------------------------------------------------
-- The Loot Guide's professions
---------------------------------------------------------------------------
local function Professions()
	World.Fire("SKILL_LINES_CHANGED")
	World.RunTimers(3)
	return LG:Player().professions
end
local mine = Professions()
Check(mine[186] == 75 and mine[171] == 1, "Professions closed: Mining 75 and Alchemy 1, got " .. tostring(mine[186]) .. " and " .. tostring(mine[171]))
Check(mine[43] == 100, "and the weapon skills from the list, got " .. tostring(mine[43]))
collapsed[PROFESSIONS] = nil
mine = Professions()
Check(mine[186] == 75 and mine[171] == 1 and mine[43] == 100, "Professions open: the same")

if failed > 0 then
	print(("My Adventure, standings and skills: %d checks passed, %d failed"):format(passed, failed))
	os.exit(1)
end
print(("My Adventure, standings and skills: %d checks passed"):format(passed))
