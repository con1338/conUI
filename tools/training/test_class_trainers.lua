-- Offline test: the Training module's class trainers and riding. Run from
-- the repository root:
--   lua5.1 tools/training/test_class_trainers.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) with
-- the real EldoUI_LootData. Checked:
--   * the pin "your nearest class trainer" takes no trainer of the other
--     side: in a contested zone the zone says nothing, the trainer's own
--     faction does (Kragg in Grom'gol, Captain Evencane in Theramore). Your
--     side's and neutral ones stay, and a Horde Paladin, whose trainers the
--     Classic data does not know, gets none rather than Theramore's;
--   * riding is free for Paladins and Warlocks: their class mounts bring it
--     (the quest spells teach it), also with a price seen at a riding
--     trainer, and it isn't in the level-up list's trainer spells. Every
--     other class pays what the trainer asks;
--   * an Undead Paladin, whose mount quest the data does not have, gets no
--     made-up place and no riding trainer's text in the tooltip.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/training/") or "./"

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
E:SetModuleEnabled("Training", true)
World.RunTimers(3)
local LG = E.LootGuide
assert(LG:LoadData() and LG:HasData(), "EldoUI_LootData is loaded")
local M = E:GetModule("Training")

-- The game's map bounds of a few zones: { continent, south, east, north, west }.
local BOUNDS = {
	[1434] = { 0, -15422.92, -4160.42, -11168.75, 2220.83 }, -- Stranglethorn Vale
	[1435] = { 0, -11150.0, -4516.67, -9620.83, -2222.92 },  -- Swamp of Sorrows
	[1445] = { 1, -5533.33, -6225.0, -2033.33, -975.0 },     -- Dustwallow Marsh
	[1444] = { 1, -6995.83, -1508.33, -2366.67, 5441.67 },   -- Feralas
	[1450] = { 1, 7691.67, -3689.58, 9229.17, -1381.25 },    -- Moonglade
	[1453] = { 0, -9154.17, -14.58, -7995.83, 1722.92 },     -- Stormwind City
	[1454] = { 1, 1338.46, -5083.21, 2273.88, -3680.6 },     -- Orgrimmar
}
function LG:MapPosition(point)
	for map, b in pairs(BOUNDS) do
		if b[1] == point.map and point.x >= b[2] and point.x <= b[4] and point.y >= b[3] and point.y <= b[5] then
			return map, (b[5] - point.y) / (b[5] - b[3]), (b[4] - point.x) / (b[4] - b[2])
		end
	end
end

local function Player(class, side, race, raceID)
	UnitClass = function() return class, class, 1 end
	UnitFactionGroup = function() return side, side end
	UnitRace = function() return race, race, raceID end
end

---------------------------------------------------------------------------
-- Class trainers
---------------------------------------------------------------------------
local function Trainers(class, side)
	Player(class, side, "Human", 1)
	local out = {}
	for _, trainer in ipairs(M:ClassTrainers()) do out[trainer.names.enUS] = trainer.uiMapID end
	return out
end
local hunter = Trainers("HUNTER", "Alliance")
Check(hunter.Kragg == nil, "Alliance hunter: not Kragg in Grom'gol")
Check(hunter.Ogromm == nil, "Alliance hunter: not Ogromm in Stonard")
Check(hunter["Einris Brightspear"] == 1453, "Alliance hunter: Einris Brightspear in Stormwind")
hunter = Trainers("HUNTER", "Horde")
Check(hunter.Kragg == 1434 and hunter.Ogromm == 1435, "Horde hunter: Kragg and Ogromm stay")
Check(hunter["Einris Brightspear"] == nil, "Horde hunter: nobody in Stormwind")
Check(Trainers("WARRIOR", "Horde")["Captain Evencane"] == nil, "Horde warrior: not Captain Evencane in Theramore")
Check(Trainers("WARRIOR", "Alliance")["Captain Evencane"] == 1445, "Alliance warrior: Captain Evencane stays")
Check(Trainers("DRUID", "Alliance")["Jannos Lighthoof"] == nil, "Alliance druid: not Jannos Lighthoof in Camp Mojache")
Check(Trainers("DRUID", "Alliance").Loganaar == 1450 and Trainers("DRUID", "Horde").Loganaar == 1450,
	"druids: Loganaar in the Moonglade teaches both sides")
Check(Trainers("ROGUE", "Alliance")["Ian Strom"] == 1434 and Trainers("ROGUE", "Horde")["Ian Strom"] == 1434,
	"rogues: Ian Strom in Booty Bay teaches both sides")
Check(next(Trainers("PALADIN", "Horde")) == nil, "Horde paladin: none, not Brother Karman in Theramore")
Check(Trainers("PALADIN", "Alliance")["Brother Karman"] == 1445, "Alliance paladin: Brother Karman stays")

---------------------------------------------------------------------------
-- Riding
---------------------------------------------------------------------------
local function Riding(class, side, race, raceID)
	Player(class, side, race, raceID)
	-- A riding trainer's list is read: the next look builds the list again.
	GetNumTrainerServices = function() return 2 end
	GetTrainerServiceInfo = function(index) return index == 1 and "Apprentice Riding" or "Journeyman Riding" end
	local stamp = 900000 + raceID + #class
	GetTrainerServiceCost = function(index) return index == 1 and stamp or stamp * 10 end
	C_Spell.GetSpellName = function(id) return id == 33388 and "Apprentice Riding" or id == 33391 and "Journeyman Riding" or "Spell " .. id end
	M.ReadRidingCosts()
	local out = {}
	for _, entry in ipairs(M:RidingRanks()) do out[entry.id] = entry end
	return out, stamp
end
local riding, asked = Riding("WARRIOR", "Alliance", "Human", 1)
Check(riding[33388] and riding[33388].cost == asked and not riding[33388].quest, "Warrior: Apprentice Riding costs what the trainer asked")
Check(riding[33391] and riding[33391].cost == asked * 10 and not riding[33391].quest, "Warrior: so does Journeyman Riding")
riding = Riding("PALADIN", "Alliance", "Human", 1)
Check(riding[33388].cost == 0 and riding[33388].quest and riding[33388].quest[1] == 1519,
	"Paladin: Apprentice Riding is free, with the Warhorse quest from Stormwind")
Check(riding[33391].cost == 0 and riding[33391].quest and riding[33391].quest[1] == 1519,
	"Paladin: Journeyman Riding is free, with the Charger quest")
riding = Riding("WARLOCK", "Horde", "Orc", 2)
Check(riding[33388].cost == 0 and riding[33388].quest and riding[33388].quest[1] == 17, "Warlock: Apprentice Riding with the Felsteed quest")
Check(riding[33391].cost == 0 and riding[33391].quest and riding[33391].quest[1] == 46, "Warlock: Journeyman Riding with the Dreadsteed quest")
local level40 = M:SpellsAt(40)
local found
for _, spell in ipairs(level40) do if spell.entry.kind == "riding" then found = true end end
Check(not found, "Warlock: riding is no trainer spell of level 40")
riding = Riding("PALADIN", "Horde", "Scourge", 5)
Check(riding[33388].cost == 0 and riding[33388].quest and riding[33388].quest[1] == nil,
	"Undead Paladin: free too, without a place the data does not have")

if failed > 0 then
	print(("Training, class trainers and riding: %d checks passed, %d failed"):format(passed, failed))
	os.exit(1)
end
print(("Training, class trainers and riding: %d checks passed"):format(passed))
