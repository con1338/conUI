-- Offline test: small facts about WoW: Forever that several modules carry.
-- Run from the repository root:
--   lua5.1 tools/qol/test_forever_facts.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) with
-- the real EldoUI_LootData. Checked:
--   * Trivia: every "Which profession makes ...?" agrees with the recipes the
--     Loot Guide has for WoW: Forever (healing potions are First Aid's), and
--     only one profession makes it; no fact names something Forever renamed,
--     took out or gave to two classes, and no question asks for the number
--     of races (the Skyborne count as one or two);
--   * My Adventure: each sound it starts with is in the sound menu, so it
--     has a name there and can be picked again;
--   * XP bonuses: the food reminder stays quiet under each aura that raises
--     the XP you gain, and the XP bar names it with the aura's own percent;
--     without one the reminder comes.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/qol/") or "./"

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
World.RunTimers(3)
local LG = E.LootGuide
assert(LG:LoadData() and LG:HasData(), "EldoUI_LootData is loaded")

---------------------------------------------------------------------------
-- Trivia
---------------------------------------------------------------------------
local sets = {}
for _, set in ipairs(E.FlightGames.TriviaData.sets) do sets[set.key] = set end
local itemByName = {}
for itemID, packed in pairs(EldoUI_LootData.items) do
	local record = LG:ItemRecord(itemID)
	local name = record and record.name or packed:match("^[^|]*")
	itemByName[name] = itemByName[name] or {}
	table.insert(itemByName[name], itemID)
end
local checked, potion = 0, nil
for _, fact in ipairs(sets.craft.facts) do
	local made, agrees, others = fact[1], false, {}
	for _, itemID in ipairs(itemByName[made] or {}) do
		for _, craft in ipairs(LG:CraftsMaking(itemID) or {}) do
			local skill = LG:ProfessionName(craft.skill)
			if skill == fact[2] then agrees = true else others[#others + 1] = skill end
		end
	end
	if agrees or #others > 0 then
		checked = checked + 1
		Check(agrees and #others == 0, ("%s: made by %s, not by %s"):format(made, fact[2], table.concat(others, ", ")))
	end
	if made == "Major Healing Potion" then potion = fact[2] end
	Check(made ~= "Elixir of Giants", "Elixir of Giants is Elixir of Greater Strength in Forever")
end
Check(potion == "First Aid", "Major Healing Potion is made by First Aid, got " .. tostring(potion))
Check(checked > 25, "the recipes agree with " .. checked .. " answers")
for _, set in ipairs(E.FlightGames.TriviaData.sets) do
	for _, fact in ipairs(set.facts or {}) do
		Check(fact[1] ~= "Detect Magic", "Detect Magic is not in Forever")
		Check(not (fact[1] == "Swipe" and fact[2] == "Druid"), "Swipe: hunters' pets learn it too")
	end
	for _, question in ipairs(set.list or {}) do
		Check(not question[1]:find("How many races", 1, true), "no question for the number of races")
	end
end

---------------------------------------------------------------------------
-- My Adventure's sounds
---------------------------------------------------------------------------
local menu = {}
for _, entry in ipairs(E:MediaList("sound")) do menu[entry.id] = entry.name or entry.label or true end
for moment, sound in pairs(E.modules.Adventure.defaults.sounds) do
	if sound ~= "none" then Check(menu[sound], ("the sound for %s is in the menu: %s"):format(moment, sound)) end
end

---------------------------------------------------------------------------
-- XP bonuses
---------------------------------------------------------------------------
local Reminders = E.modules.Reminders
E.AtMaxLevel = function() return false end
InCombatLockdown = function() return false end
local aura
C_UnitAuras.GetPlayerAuraBySpellID = function(spellID)
	if aura and aura.spell == spellID then return { name = aura.name, expirationTime = 0, points = aura.points, icon = 134400 } end
end
local function Reminded()
	local entries = {}
	Reminders:XPFoodEntry(entries)
	return #entries > 0
end
Check(Reminded(), "no bonus: the food reminder comes")
-- The client's auras that raise XP from kills (200) or quests (291).
for _, bonus in ipairs({
	{ spell = 1243969, name = "Well Fed XP Boost", percent = 5 }, { spell = 335924, name = "Winds of Wisdom", percent = 50 },
	{ spell = 436412, name = "Discoverer's Delight", percent = 50 }, { spell = 1328127, name = "Elixir of Endless Experience", percent = 200 },
	{ spell = 430496, name = "WoW Variety Show - The Winds of Inspiration!", percent = 50 },
	{ spell = 429959, name = "Well-Rested", percent = 1 }, { spell = 362859, name = "Adventure Awaits", percent = 100 },
}) do
	aura = bonus
	Check(not Reminded(), bonus.name .. ": the food reminder stays quiet")
	local active = E.XPBonuses()[1]
	local text = active and E.modules.StatusBars.XPBonusText(active)
	Check(text == ("+%d%% (%s)"):format(bonus.percent, bonus.name), ("%s: the XP bar says %s"):format(bonus.name, tostring(text)))
	bonus.points = { 7 }
	active = E.XPBonuses()[1]
	Check(active and active.percent == 7, bonus.name .. ": the aura's own percent counts")
end
aura = { spell = 19705, name = "Well Fed" }
Check(Reminded(), "a food without an XP bonus: the reminder comes")

if failed > 0 then
	print(("Forever facts: %d checks passed, %d failed"):format(passed, failed))
	os.exit(1)
end
print(("Forever facts: %d checks passed"):format(passed))
