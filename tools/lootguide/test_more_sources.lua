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
-- tied with the weakest listed drop (from 1 %, at most 8, open-world ones
-- first) and names how many are left with the best chance any of them can
-- have (rounded up, with the German decimal comma), "the same chance" when
-- all of them are ties left out, "under 0.1%" below that. The source pill
-- and LG:ItemRoute read the list with the ties.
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
local pillLabel
local setLabel = page.pill.SetLabel
page.pill.SetLabel = function(self, label, ...) pillLabel = label return setLabel(self, label, ...) end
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
Is(Find(texts, "weitere Quelle"), "16 weitere Quellen mit je höchstens 1,5% Chance sind nicht aufgeführt.", "1206: the line under the sources")
Check(Find(texts, "1,5%|r") and not Find(texts, "1.5%"), "1206: the chances in the lines with a decimal comma")

---------------------------------------------------------------------------
-- 4. The limit: ties from 1 %, at most 8 lines
---------------------------------------------------------------------------
local same
-- 11446: 52 ties at 25 %: 8 listed, 44 left, all at the same chance.
ties, rest, best, same = LG:MoreDrops(11446)
Is(ties and #ties, 8, "11446: 8 of 52 ties listed")
Is(rest, 44, "11446: 44 left")
Check(best == 25 and same == true, "11446: the rest all at 25 %")
texts = Draw(11446)
Is(Find(texts, "weitere Quelle"), "44 weitere Quellen mit derselben Chance (25%) sind nicht aufgeführt.", "11446: the line")
-- 18744: 32 ties under 0.1 %: none listed.
ties, rest, best, same = LG:MoreDrops(18744)
Is(ties and #ties, 0, "18744: no tie under 1 % listed")
Check(rest == 32 and same == true, "18744: all 32 left, at the same chance")
Is(Find(Draw(18744), "weitere Quelle"), "32 weitere Quellen mit derselben Chance (<0,1%) sind nicht aufgeführt.", "18744: the line")
-- 1357: two ties at exactly 1 %: listed.
ties, rest = LG:MoreDrops(1357)
Check(ties and #ties == 2 and ties[1].chance == 1 and rest == 0, "1357: ties at 1 % are listed, none left")
Is(Find(Draw(1357), "weitere Quelle"), nil, "1357: no line when nothing is left")
-- 11468: 16 ties at 80 %, two of them in the open world: those two first.
ties = LG:MoreDrops(11468)
Check(ties and #ties == 8 and ties[1].id == 9439 and ties[2].id == 9541 and not ties[1].instance and ties[3].instance == "brd",
	"11468: the open-world ties come first")

---------------------------------------------------------------------------
-- 5. The bound: under 0.1 %, rounded up, never rounded down
---------------------------------------------------------------------------
ties, rest, best, same = LG:MoreDrops(2879)
Check(best and best < 0.1 and not same, "2879: hidden drops under 0.1 %")
Is(Find(Draw(2879), "weitere Quelle"), "6 weitere Quellen mit je unter 0,1% Chance sind nicht aufgeführt.", "2879: the line")
Is(Find(Draw(22375), "weitere Quelle"), "22 weitere Quellen mit je höchstens 18,1% Chance sind nicht aufgeführt.", "22375: 18.1 is not 18%")
Is(Find(Draw(7078), "weitere Quelle"), "15 weitere Quellen mit je höchstens 11,4% Chance sind nicht aufgeführt.", "7078: 11.4 is not 11%")
Is(P.BoundText(18.14), "18,2%", "a bound is rounded up")
Is(P.BoundText(25), "25%", "a whole bound")
Is(P.BoundText(0.15), "0,2%", "a small bound")
Is(LG.Kit.ChanceText(18.14), "18%", "a chance from 10 % is whole")
Is(LG.Kit.ChanceText(0.05), "<0,1%", "under 0.1 % with a comma")

---------------------------------------------------------------------------
-- 6. The source pill and LG:ItemRoute read the list with the ties
---------------------------------------------------------------------------
Draw(11446)
Is(pillLabel, "Seltene Beute", "11446: a rare tie makes it a rare drop")
Draw(11468)
Is(pillLabel, "Offene Welt", "11468: open-world ties make it open world")
for _, itemID in ipairs({ 9523, 11468, 21982 }) do
	Is(LG:ItemRoute(itemID), "item", itemID .. ": with open-world ties it opens the item page, not the Journal")
end
Draw(22375)
Is(pillLabel, "Beute aus Dungeon oder Schlachtzug", "22375: no tie listed, a dungeon drop")
Is(LG:ItemRoute(22375), "journal", "22375: opens the Journal")

---------------------------------------------------------------------------
-- 7. One hidden source (singular) and nothing hidden
---------------------------------------------------------------------------
Is(P.MoreDropsText(1, 5), "1 weitere Quelle mit höchstens 5% Chance ist nicht aufgeführt.", "singular")
Is(P.MoreDropsText(1, 25, true), "1 weitere Quelle mit derselben Chance (25%) ist nicht aufgeführt.", "singular, same chance")
Is(P.MoreDropsText(1, 0.05), "1 weitere Quelle mit unter 0,1% Chance ist nicht aufgeführt.", "singular, under 0.1 %")
Is(P.MoreDropsText(2, nil), "2 weitere Quellen sind nicht aufgeführt.", "no known bound")
Is(LG:MoreDrops(4859), nil, "an item without hidden drops")

---------------------------------------------------------------------------
-- 8. Every item with hidden drops: the line is true. A listed tie is as
--    good as the weakest listed drop (from 1 %, at most 8); every hidden
--    creature that is not listed is no better than `best`; with `same`
--    all of the rest are known creatures at `best`.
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
local items, wrong, withTies, lines = 0, 0, 0, 0
for itemID, packed in pairs(LD.sources) do
	if packed:find("+", 1, true) then
		items = items + 1
		local listed, weakest = {}, nil
		for kind, id, chance in packed:gmatch("([no])(%d+):([%-%d%.]+)") do
			chance = math.abs(tonumber(chance))
			if kind == "n" then listed[tonumber(id)] = true end
			weakest = weakest and math.min(weakest, chance) or chance
		end
		local more = tonumber(packed:match("%+(%d+)"))
		local t, r, b, sm = LG:MoreDrops(itemID)
		local shown = {}
		if #t > 0 then withTies, lines = withTies + 1, lines + #t end
		if #t > 8 or (#t > 0 and weakest < 1) then wrong = wrong + 1 end
		for _, entry in ipairs(t) do
			shown[entry.id] = true
			if entry.chance ~= weakest then wrong = wrong + 1 end
		end
		local known = 0
		for npc, chance in pairs(droppers[itemID] or {}) do
			if not listed[npc] and not shown[npc] then
				known = known + 1
				if not b or chance > b or (sm and chance ~= b) then wrong = wrong + 1 end
			end
		end
		if r ~= more - #t or (r > 0 and not (b and b <= weakest)) or (sm and known ~= r) then wrong = wrong + 1 end
	end
end
Check(items > 700, "items with hidden drops: " .. items)
Is(wrong, 0, "items whose line or ties are wrong")
Is(withTies .. " items, " .. lines .. " lines", "155 items, 654 lines", "the ties listed in all")

print(("more sources: %d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
