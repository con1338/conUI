-- Offline test for the item page's line about the sources it does not
-- list. Run from the repository root:
--   lua5.1 tools/lootguide/test_more_sources.lua
-- EldoUI_LootData's Sources.lua names the best 8 drops of an item by
-- chance (on a tie by id) and counts the rest as "+<n>". The page used to
-- say "%d more sources with small chances are not listed." for any count,
-- which was wrong when a hidden drop was as good as a listed one:
-- Robo-mechanical Guts (9309, Gnomeregan) lists one creature at 100 % and
-- seven at 80 %, and hides four more at 80 % and three at 5 %.
-- LG:MoreDrops finds the hidden creatures in LD.loot; the page lists those
-- tied with the weakest listed drop and names how many are left with the
-- best chance any of them can have.
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua)
-- with the real EldoUI_LootData in German (the user's client), draws the
-- item page and reads the texts it writes.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/lootguide/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end
local function Is(got, want, what)
	Check(got == want, ("%s (got %s, want %s)"):format(what, tostring(got), tostring(want)))
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "deDE"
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
Check(LG and LG.active, "the Loot Guide runs")
Check(LG:LoadData() and LG:HasData(), "EldoUI_LootData is loaded")
World.RunTimers(3)

local function Ids(list)
	local out = {}
	for _, entry in ipairs(list or {}) do out[#out + 1] = tostring(entry.id) end
	return table.concat(out, ",")
end

-- Draw the item page and keep every text it writes.
local P = LG.PageKit
local def = LG:GetPage("item")
local page = def.create(UIParent)
local function Draw(itemID)
	local texts = {}
	local flowText, flowLine = P.FlowText, P.FlowLine
	P.FlowText = function(flow, text, ...) texts[#texts + 1] = text return flowText(flow, text, ...) end
	P.FlowLine = function(flow, text, ...) texts[#texts + 1] = text return flowLine(flow, text, ...) end
	local ok, err = pcall(def.show, page, itemID)
	P.FlowText, P.FlowLine = flowText, flowLine
	Check(ok, "item page " .. itemID .. " draws: " .. tostring(err))
	return texts
end
local function Find(texts, needle)
	for _, text in ipairs(texts) do
		if type(text) == "string" and text:find(needle, 1, true) then return text end
	end
end
local function Count(texts, needle)
	local n = 0
	for _, text in ipairs(texts) do
		if type(text) == "string" and text:find(needle, 1, true) then n = n + 1 end
	end
	return n
end
local OLD = "mit geringer Chance"

---------------------------------------------------------------------------
-- 1. Robo-mechanical Guts: four hidden drops tie with the weakest listed
--    one (80 %), three are at 5 %.
---------------------------------------------------------------------------
local list, more = LG:ItemSources(9309)
Is(more, 7, "9309: LootData hides 7 drops")
Is(#list, 8, "9309: LootData lists 8 drops")
local ties, rest, best = LG:MoreDrops(9309)
Is(Ids(ties), "6227,6232,6233,6234", "9309: the hidden drops at 80 % (by id)")
Check(ties and ties[1] and ties[1].chance == 80 and ties[1].questOnly == true, "9309: a tie keeps its chance and the quest mark")
Check(ties and ties[2] and ties[2].instance == "gnomeregan", "9309: a tie carries its instance (In dungeons and raids)")
Is(rest, 3, "9309: three left after the ties")
Is(best, 5, "9309: the best of the rest")
local texts = Draw(9309)
Is(Find(texts, "weitere Quelle"), "3 weitere Quellen mit je höchstens 5% Chance sind nicht aufgeführt.", "9309: the line under the sources")
Check(not Find(texts, OLD), "9309: no \"small chance\" sentence")
-- The listed 8 and the 4 ties: 12 lines, each a quest drop at 80 % or
-- 100 % (the offline game has no instance info, so they land under
-- "Drops from"; in the game they are under "In dungeons and raids").
Is(Count(texts, "auf der Quest"), 12, "9309: 12 sources listed")
Is(Count(texts, "80%"), 11, "9309: 11 of them at 80 %")
local nullifier = LG:Mob(6232)
Check(nullifier and Find(texts, nullifier.name), "9309: Arcane Nullifier X-21 (6232) is listed")

---------------------------------------------------------------------------
-- 2. Only weaker drops hidden: Small Venom Sac (2925) lists eight
--    creatures at 80 % and hides two at 50 %.
---------------------------------------------------------------------------
ties, rest, best = LG:MoreDrops(2925)
Is(ties and #ties, 0, "2925: no hidden drop ties")
Is(rest, 2, "2925: two hidden")
Is(best, 50, "2925: the best hidden chance")
texts = Draw(2925)
Is(Find(texts, "weitere Quelle"), "2 weitere Quellen mit je höchstens 50% Chance sind nicht aufgeführt.", "2925: the line under the sources")

---------------------------------------------------------------------------
-- 3. Hidden objects: LD.loot does not know them, so the bound is the
--    weakest listed chance (1206 Moss Agate: 16 hidden, all objects).
---------------------------------------------------------------------------
ties, rest, best = LG:MoreDrops(1206)
Is(ties and #ties, 0, "1206: no hidden creature")
Is(rest, 16, "1206: 16 hidden")
Is(best, 1.5, "1206: at most the weakest listed chance")
texts = Draw(1206)
Is(Find(texts, "weitere Quelle"), "16 weitere Quellen mit je höchstens 1.5% Chance sind nicht aufgeführt.", "1206: the line under the sources")

---------------------------------------------------------------------------
-- 4. One hidden source (singular) and nothing hidden
---------------------------------------------------------------------------
Is(P.MoreDropsText(1, 5), "1 weitere Quelle mit höchstens 5% Chance ist nicht aufgeführt.", "singular")
Is(P.MoreDropsText(2, nil), "2 weitere Quellen sind nicht aufgeführt.", "no known bound")
Is(LG:MoreDrops(4859), nil, "an item without hidden drops")

---------------------------------------------------------------------------
-- 5. Every item with hidden drops: the line is true. The ties are as good
--    as the weakest listed drop, the rest are not better than `best`, and
--    no hidden creature is lost.
---------------------------------------------------------------------------
local LD = rawget(_G, "EldoUI_LootData")
local droppers = {}
for npc, packed in pairs(LD.loot) do
	for part in packed:gmatch("[^,]+") do
		local item, chance = part:match("^(%d+):(.+)$")
		item = tonumber(item)
		droppers[item] = droppers[item] or {}
		droppers[item][npc] = math.abs(tonumber(chance))
	end
end
local items, wrong = 0, 0
for itemID, packed in pairs(LD.sources) do
	if packed:find("+", 1, true) then
		items = items + 1
		local listed, weakest = {}, nil
		for kind, id, chance in packed:gmatch("([no])(%d+):([%-%d%.]+)") do
			chance = math.abs(tonumber(chance))
			if kind == "n" then listed[tonumber(id)] = true end
			weakest = weakest and math.min(weakest, chance) or chance
		end
		local t, r, b = LG:MoreDrops(itemID)
		local shown = {}
		for _, entry in ipairs(t or {}) do
			shown[entry.id] = true
			if entry.chance ~= weakest then wrong = wrong + 1 end
		end
		for npc, chance in pairs(droppers[itemID] or {}) do
			if not listed[npc] and not shown[npc] and (not b or chance > b or chance >= weakest) then wrong = wrong + 1 end
		end
		if r > 0 and not (b and b <= weakest) then wrong = wrong + 1 end
	end
end
Check(items > 700, "items with hidden drops: " .. items)
Is(wrong, 0, "items whose line or ties are wrong")

print(("more sources: %d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
