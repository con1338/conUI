-- Offline test for the recipes WoW: Forever moved, replaced or took out
-- (EldoUI/Data/RecipeChanges.lua, read by Modules/LootGuide/Data.lua and
-- Catalogue.lua). Run from the repository root:
--   lua5.1 tools/lootguide/test_recipe_changes.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) with
-- the real EldoUI_LootData. Checked:
--   * the healing potions are First Aid's: on its crafting page, as the
--     potion's only crafted source and among the herbs' uses, with their
--     skill-up ranks; the learn rank is an estimate only where the game data
--     has none; the manuals name their potion;
--   * six mail recipes are Leatherworking's, with its reagents, and no
--     longer on the Blacksmithing page;
--   * recipes nobody can learn are on no page, no item's source and no
--     reagent's use; every other recipe of the data is still there;
--   * the Stormcloth recipes come from WoW: Forever's own patterns, with the
--     skill those ask for, and keep the reference data's reagents.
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

local FIRST_AID, BLACKSMITHING, LEATHERWORKING, ALCHEMY, TAILORING = 129, 164, 165, 171, 197
-- Each profession's crafts as its page lists them: page[skill][spellID].
local page, count = {}, 0
for _, skill in ipairs({ FIRST_AID, BLACKSMITHING, LEATHERWORKING, ALCHEMY, 185, 202, 333, TAILORING, 186, 40 }) do
	page[skill] = {}
	for _, craft in ipairs(LG:ProfessionCrafts(skill)) do
		page[skill][craft.id] = craft
		count = count + 1
	end
end
-- The spells an item is crafted with.
local function CraftedWith(itemID)
	local out = {}
	for _, source in ipairs(LG:ItemSources(itemID) or {}) do
		if source.kind == "crafted" then out[#out + 1] = source.id end
	end
	return table.concat(out, ",")
end
local function Reagents(craft)
	local out = {}
	for _, reagent in ipairs(craft and craft.reagents or {}) do out[#out + 1] = reagent.id .. "x" .. reagent.count end
	return table.concat(out, " ")
end
local function Uses(itemID, spellID)
	for _, use in ipairs(LG:ReagentUses(itemID)) do
		if use.craft.id == spellID then return use.need end
	end
end

---------------------------------------------------------------------------
-- Healing potions
---------------------------------------------------------------------------
-- spell, item, old Alchemy spell, learn rank, yellow, gray, reagents, manual
for _, p in ipairs({
	{ 1244431, 118, nil, 1, 55, 95, "2447x1 2678x1 3371x1" },
	{ 1244432, 858, 2337, 55, 85, 125, "2450x1 2678x2 3371x1" },
	{ 1244433, 929, 3447, 110, 135, 175, "2453x1 2692x1 3372x1" },
	{ 1244434, 1710, 7181, 155, 175, 215, "2692x3 3357x1 3372x1", 255723 },
	{ 1244435, 3928, 11457, 215, 230, 270, "3713x1 8838x1 8925x1", 255725 },
	{ 1244436, 13446, 17556, 275, 290, 330, "3713x3 8925x1 13464x1", 255729 },
}) do
	local spell, item, old, rank, yellow, grey, reagents, manual = unpack(p, 1, 8)
	local craft = page[FIRST_AID][spell]
	local what = "potion " .. item
	Check(craft and craft.result == item and craft.count == 1, what .. ": on the First Aid page")
	Check(CraftedWith(item) == tostring(spell), what .. ": crafted by First Aid only, got " .. CraftedWith(item))
	Check(Reagents(craft) == reagents, what .. ": its reagents, got " .. Reagents(craft))
	if craft then
		local at = LG:SkillThresholds(craft)
		Check(at.orange == rank and at.yellow == yellow and at.grey == grey, what .. ": its skill ranks")
		Check(at.learnConfirmed == (manual ~= nil), what .. ": the learn rank is an estimate only without a manual")
	end
	if old then
		Check(not LG:Craft(old) and not page[ALCHEMY][old], what .. ": not on the Alchemy page")
	end
	if manual then
		local taught = LG:Recipe(manual)
		Check(taught and taught.id == spell, what .. ": its manual teaches it")
		local sources = craft and LG:RecipeSources(craft)
		Check(sources and sources.recipes[1] and sources.recipes[1].itemID == manual, what .. ": the recipe is its manual")
	end
end
Check(Uses(2453, 1244433) == 1 and not Uses(2453, 3447), "Bruiseweed: for First Aid's Healing Potion, not Alchemy's")

---------------------------------------------------------------------------
-- Blacksmithing to Leatherworking
---------------------------------------------------------------------------
for _, m in ipairs({
	{ 16650, 12624, 245, "8153x4 8170x40 12364x1 12803x4 12810x2 14341x1", 12691 },
	{ 16661, 12632, 270, "7080x4 8170x20 12361x4 12810x4 14341x1", 12703 },
	{ 16728, 12636, 290, "8168x60 8170x40 12364x2 12799x6 12810x4 14341x1", 12716 },
	{ 16746, 12641, 295, "12364x6 12800x6 12810x30 14341x2 249427x20 249429x10", 12728 },
	{ 23628, 19043, 265, "7076x3 8170x12 12803x3 14341x1", 19202 },
	{ 23629, 19048, 295, "7076x6 8170x20 12803x6 14341x1", 19204 },
}) do
	local spell, item, rank, reagents, pattern = unpack(m)
	local craft = page[LEATHERWORKING][spell]
	Check(craft and craft.skill == LEATHERWORKING and craft.rank == rank, "recipe " .. spell .. ": on the Leatherworking page, skill " .. rank)
	Check(not page[BLACKSMITHING][spell], "recipe " .. spell .. ": not on the Blacksmithing page")
	Check(Reagents(craft) == reagents, "recipe " .. spell .. ": its reagents, got " .. Reagents(craft))
	Check(craft and craft.recipes[1] == pattern, "recipe " .. spell .. ": keeps its pattern")
	local source = LG:ItemSources(item) and LG:ItemSources(item)[1]
	Check(source and source.kind == "crafted" and source.skill == LEATHERWORKING, "item " .. item .. ": made by Leatherworking")
end
Check(Uses(8170, 16650) == 40, "Rugged Leather: 40 for Wildthorn Mail")
Check(not Uses(12359, 16650), "Thorium Bar: none for Wildthorn Mail any more")

---------------------------------------------------------------------------
-- Recipes nobody can learn
---------------------------------------------------------------------------
for _, g in ipairs({ { 6619, 5632 }, { 2336, 2460 }, { 5701, 5510 }, { 3964, 3034 }, { 6651, 5654 }, { 10844, 8546 }, { 30047, 23683 } }) do
	local spell, item = unpack(g)
	Check(LG:Craft(spell) == nil, "recipe " .. spell .. ": no craft")
	Check(CraftedWith(item) == "", "item " .. item .. ": not crafted, got " .. CraftedWith(item))
	for skill, crafts in pairs(page) do Check(not crafts[spell], "recipe " .. spell .. ": not on page " .. skill) end
end
Check(Uses(8150, 10844) == nil and Uses(8150, 30047) == nil, "Deeprock Salt: for no recipe that is gone")
-- Nothing else went missing: every recipe of the data that is not gone.
local lost = 0
for spellID, packed in pairs(EldoUI_LootData.crafts) do
	local skill = tonumber(packed:match("^[^|]*|[^|]*|(%d+):"))
	local found = false
	for _, crafts in pairs(page) do found = found or crafts[spellID] ~= nil end
	if skill and page[skill] and not found and LG:Craft(spellID) then lost = lost + 1 end
end
Check(lost == 0, "every other recipe is still on a page, lost " .. lost)
Check(count > 2000, "the pages list " .. count .. " recipes")

---------------------------------------------------------------------------
-- Stormcloth
---------------------------------------------------------------------------
for _, s in ipairs({
	{ 12062, 254681, 185, 200, 230, "4339x4 7079x2 8343x2", "Pants" },
	{ 12063, 254682, 185, 200, 230, "4339x3 7079x2 8343x2", "Gloves" },
	{ 12068, 254683, 190, 205, 235, "4339x5 7079x3 8343x2", "Vest" },
	{ 12083, 254684, 200, 215, 245, "4339x4 7079x4 8343x2", "Headband" },
	{ 12087, 254685, 200, 215, 245, "4339x5 7079x6 8343x3", "Shoulders" },
	{ 12090, 254686, 205, 220, 250, "4339x6 7079x6 8343x3 4304x2", "Boots" },
}) do
	local spell, pattern, rank, yellow, grey, reagents, name = unpack(s)
	local craft = page[TAILORING][spell]
	Check(craft and #craft.recipes == 1 and craft.recipes[1] == pattern, "Stormcloth " .. name .. ": WoW: Forever's pattern")
	Check(craft and craft.rank == rank, "Stormcloth " .. name .. ": needs Tailoring " .. rank)
	local at = craft and LG:SkillThresholds(craft)
	Check(at and at.yellow == yellow and at.grey == grey and at.learnConfirmed, "Stormcloth " .. name .. ": its skill ranks")
	Check(Reagents(craft) == reagents, "Stormcloth " .. name .. ": its reagents, got " .. Reagents(craft))
	local taught = LG:Recipe(pattern)
	Check(taught and taught.id == spell, "Stormcloth " .. name .. ": the pattern's tooltip knows the recipe")
end

if failed > 0 then
	print(("Recipe changes: %d checks passed, %d failed"):format(passed, failed))
	os.exit(1)
end
print(("Recipe changes: %d checks passed"):format(passed))
