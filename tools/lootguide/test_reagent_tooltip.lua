-- Offline test for "Reagent for" in item tooltips (EldoUI/Modules/LootGuide/
-- Catalogue.lua LG:ReagentUses, Tooltip.lua section lootReagent). Run from
-- the repository root:
--   lua5.1 tools/lootguide/test_reagent_tooltip.lua
-- Asked for on 30.11.2026: which profession and which recipe a crafting
-- material in your bags is for, without looking it up on Wowhead.
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) with
-- EldoUI_LootData. Checked: Linen Cloth names its crafts from the loot data
-- and the ones only WoW: Forever's craft facts know (Bolt of Linen Cloth,
-- Linen Bandage), with the amount each needs, in profession order; a Forever
-- fact that replaced a craft's reagents takes the craft off the old reagent
-- and puts it on the new one; an item no recipe uses gives nothing; a recipe
-- only your profession window showed counts too, and the reagents that
-- window showed count over the loot data's (and go again with it). The
-- tooltip: one row per profession with its recipe count, yours first and in
-- white; with Shift up to eight recipes ("1 for Linen Bandage", yours first,
-- "known" once you know it) and "(+1 more)"; nothing on a comparison tooltip
-- or a non-reagent; Rogue poisons only for rogues; while the section shows,
-- EldoUI's own "Reagent for" (Alts module) steps aside; the section is on
-- the Tooltip page (Always by default); no errors.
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
for _, name in ipairs({ "EldoUI_LootData", "EldoUI_Locale_daDK", "EldoUI_Locale_deDE" }) do World.AddAddon(name) end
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
Check(LG and LG.active, "the Loot Guide runs")
Check(LG:LoadData() and LG:HasData(), "EldoUI_LootData is loaded")
World.RunTimers(3)

local LINEN, SILVERLEAF, PEACEBLOOM, HEARTHSTONE = 2589, 765, 2447, 6948

local function Uses(itemID)
	local list = LG:ReagentUses(itemID)
	local byID = {}
	for _, use in ipairs(list) do byID[use.craft.id] = use end
	return byID, list
end

---------------------------------------------------------------------------
-- LG:ReagentUses
---------------------------------------------------------------------------
local linen, linenList = Uses(LINEN)
Check(linen[2737] and linen[2737].need == 2 and linen[2737].craft.skill == 164,
	"Linen Cloth: a Blacksmithing craft from the loot data (spell 2737), 2 needed")
Check(linen[3276] and linen[3276].need == 2 and linen[3276].craft.skill == 129, "Linen Cloth: Heavy Linen Bandage, 2 needed, First Aid")
Check(linen[2963] and linen[2963].need == 2 and linen[2963].craft.skill == 197,
	"Linen Cloth: Bolt of Linen Cloth, only in Forever's craft facts, 2 needed, Tailoring")
Check(linen[3275] and linen[3275].need == 1 and linen[3275].craft.skill == 129, "Linen Cloth: Linen Bandage (Forever's facts), 1 needed")
Check(linen[3919] and linen[3919].need == 1 and linen[3919].craft.skill == 202,
	"Linen Cloth: Rough Dynamite, a Forever craft fact since EldoUI 0.7.4003, 1 needed, Engineering")
Check(#linenList == 10, "Linen Cloth: 10 crafts (got " .. #linenList .. ")")

local order = {}
for index, prof in ipairs(LG.PROFESSIONS) do order[prof.id] = index end
local sorted = true
for index = 2, #linenList do
	local a, b = linenList[index - 1].craft, linenList[index].craft
	if order[a.skill] > order[b.skill] or (a.skill == b.skill and (a.rank or 0) > (b.rank or 0)) then sorted = false end
end
Check(sorted, "the crafts come in profession order, then by the skill they need")

local silverleaf = Uses(SILVERLEAF)
local peacebloom = Uses(PEACEBLOOM)
Check(silverleaf[3230] ~= nil, "Silverleaf: an Alchemy craft from the loot data (spell 3230)")
Check(silverleaf[2331] == nil, "Silverleaf: not Minor Mana Potion, whose reagents a Forever fact replaced")
Check(peacebloom[2331] ~= nil and peacebloom[2331].need == 1, "Peacebloom: Minor Mana Potion, by the Forever fact")
local _, nothing = Uses(HEARTHSTONE)
Check(#nothing == 0, "an item no recipe uses: no crafts")

Check(LG:IsReagent(LINEN) and not LG:IsReagent(HEARTHSTONE), "LG:IsReagent: Linen Cloth is one, the Hearthstone not")

-- What your profession window showed: a recipe the loot data lacks, and
-- the game's reagents for one it has (they count over the loot data's).
local EXTRA = 990002
local char = LG:Char()
char.crafts = char.crafts or { known = {}, band = {} }
char.crafts.known = char.crafts.known or {}
char.crafts.band = char.crafts.band or {}
char.crafts.seen = char.crafts.seen or {}
char.crafts.seen[990001] = { skill = 197, result = 2996, count = 1, reagents = { { id = LINEN, count = 3 } } }
char.crafts.seen[2737] = { skill = 164, result = 2844, count = 1, reagents = { { id = LINEN, count = 5 }, { id = EXTRA, count = 1 } } }
LG:Fire("crafts")
World.RunTimers(2)
linen, linenList = Uses(LINEN)
Check(linen[990001] and linen[990001].need == 3 and linen[990001].craft.skill == 197,
	"a recipe your profession window showed counts too, after the crafts change")
Check(linen[2737] and linen[2737].need == 5, "the window's amount counts over the loot data's (got " .. tostring(linen[2737] and linen[2737].need) .. ")")
local extra = Uses(EXTRA)
Check(extra[2737] and extra[2737].need == 1, "a reagent only the window names finds the recipe")
char.crafts.seen[990001] = nil
char.crafts.seen[2737] = nil
LG:Fire("crafts")
World.RunTimers(2)
linen, linenList = Uses(LINEN)
Check(linen[990001] == nil and #linenList == 10 and linen[2737] and linen[2737].need == 2, "and all goes back when they are gone")
Check(not LG:IsReagent(EXTRA), "the window's extra reagent is no reagent any more")

---------------------------------------------------------------------------
-- The tooltip section
---------------------------------------------------------------------------
local section = LG.TooltipSections and LG.TooltipSections.reagent
Check(type(section) == "function", "the section is there")
local function Professions(list) LG:Player().professions = list end
local function Rows(itemID, shift, name)
	local rows = {}
	local tooltip = { GetName = function() return name or "GameTooltip" end }
	section(tooltip, nil, itemID, function(left, right, r, g, b, rr, rg, rb)
		rows[#rows + 1] = { left = left, right = right, rr = rr }
	end, { shift = shift })
	return rows
end

Professions({})
local rows = Rows(LINEN, false)
Check(#rows == 4, "Linen Cloth: one row per profession, 4 (got " .. #rows .. ")")
Check(rows[1] and rows[1].left == "Reagent for", "the first row says \"Reagent for\"")
Check(rows[1] and rows[1].right == "Blacksmithing · 3 recipes", "Blacksmithing first, 3 recipes (got " .. tostring(rows[1] and rows[1].right) .. ")")
Check(rows[3] and rows[3].right == "Tailoring · 1 recipe", "Tailoring: 1 recipe (got " .. tostring(rows[3] and rows[3].right) .. ")")
Check(rows[4] and rows[4].right == "First Aid · 2 recipes", "First Aid: 2 recipes")
Check(rows[2] and rows[2].left == " ", "the label only on the first row")

Professions({ [129] = 150 })
rows = Rows(LINEN, false)
Check(rows[1] and rows[1].right == "First Aid · 2 recipes", "with First Aid: your profession first (got " .. tostring(rows[1] and rows[1].right) .. ")")
Check(rows[1] and rows[2] and rows[1].rr and rows[2].rr and rows[1].rr > rows[2].rr, "yours in white, the others gray")
Check(rows[1] and rows[2] and rows[1].left == "Reagent for" and rows[2].left == " ", "the label stays on the first row")

local function Find(list, text)
	for index, row in ipairs(list) do
		if type(row.left) == "string" and row.left:find(text, 1, true) then return index, row end
	end
end

-- Both First Aid recipes are gray at 150, so which of the two comes first
-- is the data's order; the test only wants them before the others.
rows = Rows(LINEN, true)
Check(#rows == 12, "with Shift: 4 professions and 8 recipes (got " .. #rows .. ")")
local at, bandage = Find(rows, "1 for Linen Bandage")
Check(at == 5 or at == 6, "with Shift: \"1 for Linen Bandage\" among your profession's recipes (row " .. tostring(at) .. ")")
Check(rows[5] and rows[6] and rows[5].right and rows[6].right and rows[5].right:find("First Aid", 1, true)
	and rows[6].right:find("First Aid", 1, true), "your profession's two recipes first, the profession on the right")
Check(rows[12] and rows[12].left:find("(+2 more)", 1, true) ~= nil, "the ninth and tenth recipes as \"(+2 more)\"")
Check(bandage and bandage.right and not bandage.right:find("known", 1, true), "not \"known\" before you know it")

char.crafts.known[3275] = true
LG:Fire("crafts")
World.RunTimers(2)
Professions({ [129] = 150 })
rows = Rows(LINEN, true)
at, bandage = Find(rows, "1 for Linen Bandage")
Check(bandage and bandage.right and bandage.right:find("known", 1, true) ~= nil, "\"known\" once you know it")
char.crafts.known[3275] = nil

Check(#Rows(HEARTHSTONE, true) == 0, "an item no recipe uses: no rows")
Check(#Rows(LINEN, false, "ShoppingTooltip1") == 0, "a comparison tooltip: no rows")

-- Rogue poisons only for rogues (the harness player is a warrior).
local DUST_OF_DECAY = 2928
local player = LG:Player()
Check(#LG:ReagentUses(DUST_OF_DECAY) == 3, "Dust of Decay: three Rogue poisons crafts")
Check(#Rows(DUST_OF_DECAY, false) == 0, "a warrior sees no Rogue poisons")
local class = player.class
player.class = "ROGUE"
LG:ClearTooltipCache()
rows = Rows(DUST_OF_DECAY, false)
Check(rows[1] and rows[1].right == "Rogue poisons · 3 recipes", "a rogue does (got " .. tostring(rows[1] and rows[1].right) .. ")")
player.class = class
LG:ClearTooltipCache()

-- EldoUI's own "Reagent for" (Alts module, section reagentFor in
-- Modules/Characters/Professions.lua). This section comes first: while it
-- shows, EldoUI's steps aside (03.12.2026: the user's choice; with Alts off,
-- the user's case, EldoUI's never shows anyway).
Professions({})
LG:ClearTooltipCache()
Check(#Rows(LINEN, false) == 4, "Alts off: this section shows")
-- As after the setup: EldoUI may improve Blizzard's tooltips (its sections
-- need that).
local tooltips = E.db.blizzard.tooltips
local saved = { enabled = tooltips.enabled, improve = tooltips.improve }
tooltips.enabled, tooltips.improve = true, true
-- EldoUI's section function, caught when the Alts module registers it.
local eldoReagent
local register = E.RegisterTooltipSection
E.RegisterTooltipSection = function(self, key, def)
	if key == "reagentFor" then eldoReagent = def.item end
	return register(self, key, def)
end
E:SetModuleEnabled("Characters", true)
World.RunTimers(3)
E.RegisterTooltipSection = register
Check(E.modules.Characters.active, "the Alts module runs")
Check(type(eldoReagent) == "function", "EldoUI's section reagentFor is registered")
local function EldoRows(itemID)
	local rows = {}
	if eldoReagent then eldoReagent(nil, nil, itemID, function(left, right) rows[#rows + 1] = { left = left, right = right } end) end
	return rows
end
Check(LG:CraftsUsing(LINEN) ~= nil, "EldoUI's LG:CraftsUsing knows Linen Cloth")
E:SetTooltipSectionMode("reagentFor", "always")
Check(E:TooltipSectionShown("reagentFor") and E:TooltipSectionShown("lootReagent"), "both sections are on (Always)")
Check(LG:ReagentShown(LINEN), "LG:ReagentShown: this section shows on Linen Cloth")
Check(#Rows(LINEN, false) == 4, "Alts on: this section still shows")
Check(#EldoRows(LINEN) == 0, "and EldoUI's steps aside (got " .. #EldoRows(LINEN) .. " rows)")
Check(not LG:ReagentShown(HEARTHSTONE), "LG:ReagentShown: not on an item no recipe uses")
E:SetTooltipSectionMode("lootReagent", "never")
Check(not LG:ReagentShown(LINEN), "this section set to Never: LG:ReagentShown says no")
local eldo = EldoRows(LINEN)
Check(#eldo > 0 and eldo[1].left == "Reagent for", "and EldoUI's section shows instead (got " .. #eldo .. " rows)")
E:SetTooltipSectionMode("lootReagent", "always")
-- Rogue poisons: this section shows nothing to a warrior, so EldoUI's may.
Check(not LG:ReagentShown(DUST_OF_DECAY), "Dust of Decay for a warrior: this section shows nothing")
if LG:CraftsUsing(DUST_OF_DECAY) then
	Check(#EldoRows(DUST_OF_DECAY) > 0, "so EldoUI's section shows on it")
end
E:SetModuleEnabled("Characters", false)
World.RunTimers(3)
Check(#Rows(LINEN, false) == 4, "Alts off again: this section shows")
tooltips.enabled, tooltips.improve = saved.enabled, saved.improve

local listed
for _, entry in ipairs(E:TooltipSections()) do
	if entry.key == "lootReagent" then listed = entry end
end
Check(listed and listed.default == "always", "the section is on the Tooltip page, Always by default")

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for index = 1, math.min(#errors, 20) do print("  " .. errors[index]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
