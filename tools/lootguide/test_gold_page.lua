-- Offline test for the Gold farming page (EldoUI/Modules/LootGuide/UI/
-- Pages/Gold.lua, package 3 of tools/goldguide/BAUPLAN.md) and the ways it
-- needs: the camps of a creature only Gold.lua knows (LD.goldSpawns), the
-- creature page for it (LD.goldNames) and the Map button that pins the
-- sums' camp first. Run from the repository root:
--   lua5.1 tools/lootguide/test_gold_page.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua)
-- with the real EldoUI_LootData in German (the user's client) as a level 42
-- Horde character, a stand-in price database (LG.Gold:SetPriceSource) and a
-- stand-in map API, draws the page and reads the texts it writes.
-- Checked: without a scan (the hint, vendor values) and with one (the price
-- line); the groups; the filters (level 38-45 at 42, all levels, instances,
-- elites) and that they are kept; the disenchant notes (no enchanter, 1-2
-- days of material prices); the tooltip of a known mob (Deathstrike
-- Tarantula 769: coins 0, a camp of 20, respawn 375 s); the Map button and
-- the creature page for a mob in LD.mobs and one only in LD.goldNames;
-- nothing worked out in combat; the empty state and loot data too old;
-- LG:Mob unchanged; the time to rank, to draw and to load item names.
-- Package 5: the Farming bar's new fields (lv, n) over a /reload, corpses
-- looted in combat, old sessions still read, the zone name, the pace line
-- and switch, a new list only for a new pace factor, the notes and the two
-- tooltip blocks, the drop check on the creature page. Package 6: the
-- Mobs | Fishing switch, the fishing head, lines, tooltip, the section under
-- your skill, sessions, combat, older loot data and the time to open.
-- Mining: the third view (speed, lap length, the veins line, loops from a
-- stand-in GatherMate2 across two zones, a line and its tooltip, Start and
-- Stop with the arrow, Map, new veins, without GatherMate2 or Mining, older
-- loot data).
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/lootguide/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end
local function Is(got, want, what)
	Check(got == want, ("%s (got %s, want %s)"):format(what, tostring(got), tostring(want)))
end
local function Near(got, want, what, tolerance)
	tolerance = tolerance or 0.01
	local ok = type(got) == "number" and math.abs(got - want) <= tolerance * math.max(1, math.abs(want))
	Check(ok, ("%s (got %s, want %s)"):format(what, tostring(got), tostring(want)))
end
local function Plain(text)
	return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T[^|]*|t ?", ""))
end

---------------------------------------------------------------------------
-- The offline game: a level 42 Horde character on a German client
---------------------------------------------------------------------------
local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "deDE"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
for _, name in ipairs({ "EldoUI_LootData", "EldoUI_Locale_deDE" }) do World.AddAddon(name) end
World.Install()

local level = 42
UnitLevel = function(unit) return unit == "player" and level or 0 end
UnitFactionGroup = function(unit) if unit == "player" then return "Horde", "Horde" end end
local combat = false
InCombatLockdown = function() return combat end

-- The map API: the Swamp of Sorrows for the tarantulas' camp, a test zone
-- elsewhere (enough to see that the zone comes from the map API).
local mapAsked = 0
CreateVector2D = function(x, y)
	return { x = x, y = y, SetXY = function(self, nx, ny) self.x, self.y = nx, ny end }
end
local SWAMP = 1435
C_Map = setmetatable({
	GetMapPosFromWorldPos = function(continent, vector)
		mapAsked = mapAsked + 1
		if continent == 0 and math.abs(vector.x + 10598) < 1 and math.abs(vector.y + 3581) < 1 then
			return SWAMP, { x = 0.5, y = 0.5 }
		end
		return continent == 0 and 1400 or 1401, { x = (vector.x % 10000) / 10000, y = (vector.y % 10000) / 10000 }
	end,
	GetMapInfo = function(id)
		if id == SWAMP then return { name = "Sümpfe des Elends" } end
		return { name = "Testzone " .. id }
	end,
	GetBestMapForUnit = function() return nil end,
}, { __index = function() return function() end end })

-- Item names from the game: none at first, as for items the client has
-- not seen; LG:RequestItem is counted.
local itemNames = {}
C_Item = setmetatable({
	GetItemInfo = function(id)
		local name = itemNames[tonumber(id)]
		if name then return name, nil, 1, nil, nil, nil, nil, nil, nil, "icon" .. id end
	end,
	GetItemIconByID = function(id) return "icon" .. id end,
	GetItemQualityColor = function() return 1, 1, 1 end,
	IsItemDataCachedByID = function(id) return itemNames[tonumber(id)] ~= nil end,
	GetItemInfoInstant = function() end,
}, { __index = function() return function() end end })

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
World.Fire("PLAYER_LEVEL_UP", level)
World.RunTimers(1)
Is(LG:Player().level, 42, "the player is level 42")
E.db.general.moneyStyle = "letters"
local LD = rawget(_G, "EldoUI_LootData")
local G = LG.Gold
Check(G and G:HasData(), "Gold.lua is there in format 1")

local requested = {}
local requestItem = LG.RequestItem
LG.RequestItem = function(self, id, ...)
	requested[#requested + 1] = id
	return requestItem(self, id, ...)
end

-- No enchanter unless a check says so.
local skills = {}
G.EnchantingSkills = function() return skills end

---------------------------------------------------------------------------
-- A stand-in price database (the Auction module's answers)
---------------------------------------------------------------------------
local prices, lastScan, deResults = {}, nil, nil
local NOW = time()
local function Price(usual, days, last)
	return { usual = days >= 3 and usual or nil, last = last or usual, days = days, at = NOW - 2 * 86400 }
end
G:SetPriceSource({
	info = function(id) return prices[id] end,
	any = function() return next(prices) ~= nil end,
	cut = function() return 0.05 end,
	market = function() return "Realm - Horde" end,
	lastScan = function() return lastScan end,
	disenchant = function() return deResults end,
	now = function() return NOW end,
})

---------------------------------------------------------------------------
-- The page, drawn with every text it writes kept
---------------------------------------------------------------------------
local P = LG.PageKit
local GP = LG.GoldPage
local def = LG:GetPage("gold")
Check(def and def.title == "Gold farming" and def.command == "gold" and not def.hidden, "the page has a tab and /eui gold")
Check(LG:IsPageOn("gold"), "the page is on by default")
local texts = {}
do
	local flowText, flowLine, flowCaption = P.FlowText, P.FlowLine, P.FlowCaption
	P.FlowText = function(flow, text, ...) texts[#texts + 1] = Plain(text) return flowText(flow, text, ...) end
	P.FlowLine = function(flow, text, ...) texts[#texts + 1] = Plain(text) return flowLine(flow, text, ...) end
	P.FlowCaption = function(flow, text, note, ...)
		texts[#texts + 1] = "# " .. Plain(E:Translate(text)) .. " | " .. Plain(note)
		return flowCaption(flow, text, note, ...)
	end
end
local function Find(needle, list)
	for _, text in ipairs(list or texts) do
		if type(text) == "string" and text:find(needle, 1, true) then return text end
	end
end
local function Captions()
	local out = {}
	for _, text in ipairs(texts) do
		local caption = text:match("^# ([^|]+) |")
		if caption then out[#out + 1] = caption end
	end
	return table.concat(out, ",")
end

-- A large window so the virtual flow builds every queued entry.
local page = def.create(UIParent)
page.flow.scroll.GetHeight = function() return 100000 end
page.flow.scroll.GetWidth = function() return 800 end

local calls = { rank = 0, rankNow = 0, explain = 0 }
do
	local rank, rankNow, explain = G.Rank, G.RankNow, G.Explain
	G.Rank = function(...) calls.rank = calls.rank + 1 return rank(...) end
	G.RankNow = function(...) calls.rankNow = calls.rankNow + 1 return rankNow(...) end
	G.Explain = function(...) calls.explain = calls.explain + 1 return explain(...) end
end

local function Show()
	wipe(texts)
	local started = os.clock()
	def.show(page)
	World.RunTimers(30)
	return os.clock() - started
end
local function Refresh(changed)
	wipe(texts)
	def.refresh(page, changed)
	World.RunTimers(30)
end
local function EntryOf(npc)
	for _, entry in ipairs(page.result and page.result.entries or {}) do
		if entry.npc == npc then return entry end
	end
end
local function TipText(npc)
	local out = {}
	for _, line in ipairs(GP.TipLines(npc)) do
		out[#out + 1] = Plain(line.left) .. (line.right and ("  =>  " .. Plain(line.right)) or "")
	end
	return out
end

---------------------------------------------------------------------------
-- 1. The filters' defaults: level 38-45 at 42, open world, no elites,
--    disenchant value on
---------------------------------------------------------------------------
local opts = GP.Options()
Is(opts.lo .. "-" .. opts.hi, "38-45", "level filter at 42")
Check(not opts.allLevels and opts.where == "world" and opts.elite == false and opts.disenchant == true,
	"defaults: your level, open world, no elites, disenchant value on")

---------------------------------------------------------------------------
-- 2. No scan: the hint, vendor values, the groups
---------------------------------------------------------------------------
local drawTime = Show()
Check(page.result ~= nil and not page.computing, "the list is worked out")
Is(Plain(page.level.text:GetText()), "Stufe 38-45", "the level filter's label")
Is(Plain(page.where.text:GetText()), "Offene Welt", "the place filter's label")
Check(Find("Noch kein Auktionsscan: Die Werte sind Händlerpreise. Ein Vollscan im Auktionshaus macht sie genauer."),
	"without a scan the hint is there")
Is(page.prices:GetText(), "Preise: nur Händlerpreise", "the price line without a scan")
Is(Captions(), "Spitze,Gut,Weitere", "the groups in order")
local entries = page.result.entries
local best = entries[1].gph
local groupsRight = true
for _, entry in ipairs(page.groups.top) do
	if entry.gph < best * (1 - G.TOP) - 1e-6 then groupsRight = false end
end
for _, entry in ipairs(page.groups.good) do
	if entry.gph >= best * (1 - G.TOP) or entry.gph < best * (1 - G.GOOD) - 1e-6 then groupsRight = false end
end
for _, entry in ipairs(page.groups.rest) do
	if entry.gph >= best * (1 - G.GOOD) then groupsRight = false end
end
Check(groupsRight and #page.groups.top > 0 and #page.groups.good > 0, "Top spots up to 15 %, Good spots up to 35 % below the best")
Is(#page.groups.top + #page.groups.good + #page.groups.rest, #entries, "every entry in one group")
Is(Find("# Spitze"), ("# Spitze | bis 15 %% unter dem Besten · %d"):format(#page.groups.top), "the caption of the top group")
local tarantula = EntryOf(769)
Check(tarantula and tarantula.group == "top", "Deathstrike Tarantula (769) is a top spot")
Is(entries[1].npc, 769, "and the best at level 42 without a scan (BAUPLAN 5, variant A)")
Near(tarantula and tarantula.perKill, 1027, "769: 10 s 27 per kill at vendor prices")
Near(tarantula and tarantula.gph, 125600, "769: 12 g 56 per hour")
local row769
for _, row in ipairs(page.drawn) do if row.npc == 769 then row769 = row end end
Check(row769 ~= nil, "769 has a line")
local t769 = row769 and row769.texts or {}
Is(Plain(t769.title), "Todesstoßtarantel  Sümpfe des Elends  40-41", "769: name, zone from the map API, level")
Is(Plain(t769.kill), "10s 27c/Kill", "769: gold per kill")
Is(Plain(t769.gph), "≈ 13g/h", "769: about gold per hour, whole gold")
Check(Plain(t769.parts):find("graue Weltbeute") ~= nil, "769: a lump in the most valuable parts reads \"graue Weltbeute\"")
Is(Plain(t769.notes), "", "769: no notes without a scan")
local _, separators = Plain(t769.parts):gsub("  ·  ", "")
Is(separators + 1, 3, "769: the three most valuable parts")
Is(Plain(t769.title):find("Elite", 1, true), nil, "769: no elite mark on a normal mob")
Check(not Find("ohne Auktionspreis"), "no \"no auction price\" note without a scan")

---------------------------------------------------------------------------
-- 3. The tooltip of 769: the sums
---------------------------------------------------------------------------
local tip = TipText(769)
Is(tip[1], "Todesstoßtarantel – die Rechnung", "tooltip: the title")
Is(tip[2], "Münzen  =>  0c", "tooltip: coins 0")
Check(Find("× ", tip) and Find("(grau: Händlerpreis)", tip), "tooltip: items with amount × value and their source")
Check(Find("graue Weltbeute  Händler ", tip) and Find("(Händlerpreis)", tip), "tooltip: the lumps with vendor × factor")
Is(Find("pro Kill", tip), "= 10s 27c pro Kill", "tooltip: the sum per kill")
Is(Find("Kills/h", tip), "Kills/h ≈ 122", "tooltip: kills per hour")
Is(Find("Kampf", tip), "Kampf 18 s (Stufe 40-41 gegen 42), Rast 25 %, Plündern 5 s, Weg 17 Meter", "tooltip: fight, rest, loot, walk")
Is(Find("Lager:", tip), "Lager: 20 erwartete Exemplare, Respawn 6 Min. 15 s → höchstens 192/h", "tooltip: camp of 20, respawn 375 s")
Is(Find("Grenze", tip), "Grenze: das Tempo (es ist immer ein Mob da)", "tooltip: which limit holds")
Is(Find("pro Stunde", tip), "≈ 13g pro Stunde", "tooltip: about gold per hour")
Is(tip[#tip], "Classic-Werte; WoW: Forever kann abweichen.", "tooltip: the Classic note last")
Is(Find("Ohne Auktionspreis", tip), nil, "tooltip: no \"no auction price\" line without a scan")
do
	local lines, doubles = 0, 0
	local addLine, addDouble = GameTooltip.AddLine, GameTooltip.AddDoubleLine
	GameTooltip.AddLine = function(...) lines = lines + 1 return addLine(...) end
	GameTooltip.AddDoubleLine = function(...) doubles = doubles + 1 return addDouble(...) end
	row769:GetScript("OnEnter")(row769)
	GameTooltip.AddLine, GameTooltip.AddDoubleLine = addLine, addDouble
	Check(doubles >= 8 and lines >= 5, ("hovering a line shows the sums (%d pairs, %d lines)"):format(doubles, lines))
end

---------------------------------------------------------------------------
-- 4. Item names from the game: asked for, painted when they come
---------------------------------------------------------------------------
Check(#requested > 0, "items the game has not sent are asked for (LG:RequestItem)")
local id769 = { 4337, 5637, 12205, 10285, 4585, 1074 }
local loadStart = os.clock()
for _, id in ipairs(requested) do itemNames[id] = "Gegenstand " .. id end
for _, id in ipairs(id769) do itemNames[id] = "Gegenstand " .. id end
-- The game says each has come (the loader frees them).
for _, id in ipairs(requested) do World.Fire("GET_ITEM_INFO_RECEIVED", id, true) end
local before = #page.flow.used
Refresh({ items = true })
local loadTime = os.clock() - loadStart
Is(#page.flow.used, before, "new item names repaint the lines, they do not draw the list again")
Check(Plain(row769.texts.parts):find("Gegenstand %d+") ~= nil, "769: the part names come from the game")
Check(Find("Gegenstand", TipText(769)) ~= nil, "the tooltip names the items from the game")

---------------------------------------------------------------------------
-- 5. With a scan: the price line, auction values, the notes
---------------------------------------------------------------------------
prices[4337] = Price(2000, 5)       -- Thick Spider's Silk, 5 days
prices[10285] = Price(2500, 2)      -- Shadow Silk, 2 days: unsure
prices[4306] = Price(300, 5)
lastScan = { at = NOW - 2 * 86400, items = 1234 }
G.PricesChanged()
World.RunTimers(1)
Show()
Is(page.prices:GetText(), "Preise: Vollscan vor 2 Tagen (Horde)", "the price line with a full scan")
Check(not Find("Noch kein Auktionsscan"), "with a scan the hint goes")
tip = TipText(769)
Check(Find("(Auktion, Median aus 14 Tagen, -5 %)", tip) ~= nil, "tooltip: an auction price with its source and the cut")
Check(Find("(Auktion, unsicher, 2 Tage", tip) ~= nil, "tooltip: an unsure price with its days")
Check(Find("Ohne Auktionspreis:", tip) ~= nil, "tooltip: how many items lack an auction price")
for _, row in ipairs(page.drawn) do if row.npc == 769 then row769 = row end end
t769 = row769.texts
Check(Plain(t769.notes):find("Preise: vor 2 Tagen") ~= nil, "769: the age of the prices")
Check(Plain(t769.notes):find("ohne Auktionspreis: %d+ von %d+") ~= nil, "769: no auction price for some of its items")
Check(Plain(t769.notes):find("unsicher") ~= nil, "769: unsure (Shadow Silk has 2 days)")
Check(Find("Unsicher: 1 Gegenstand hat erst 1-2 Tage Preise", tip) ~= nil, "tooltip: the unsure line")
lastScan = nil
Is(GP.PriceText(G:ScanState()), "Preise: aus Euren Suchen, noch kein Vollscan (Horde)", "prices from searches only")
do
	local side = UnitFactionGroup
	UnitFactionGroup = function(unit) if unit == "player" then return "Alliance", "Alliance" end end
	Is(GP.PriceText({ state = "prices", market = "?", at = NOW }), "Preise: Vollscan heute (Allianz)",
		"a market without a readable faction names the player's")
	UnitFactionGroup = side
end
lastScan = { at = NOW - 2 * 86400, items = 1234 }

---------------------------------------------------------------------------
-- 6. Disenchanting: no enchanter, then material prices of 1-2 days
---------------------------------------------------------------------------
local NO_DE = "Kein Charakter von Euch auf diesem Realm und dieser Fraktion beherrscht Verzauberkunst: Der Entzauberungswert ändert nichts."
Check(Find(NO_DE), "without an enchanter the line says the switch changes nothing")
Check(page.disenchantTip:find("bewirkt der Schalter nichts", 1, true) ~= nil, "and the switch's tooltip says why")
skills = { best = 300, mine = 300 }
deResults = { { 10940, 1, 2 } }        -- Strange Dust
prices[10940] = Price(200, 1)         -- one day only
G.PricesChanged()
World.RunTimers(1)
Show()
Check(not Find(NO_DE), "with an enchanter that line goes")
Check(G:ScanState().deUnsure == true, "a material of one day leaves the disenchant value out")
Check(Find("Entzauberungswert ab 3 Tagen Preisen"), "the page says the disenchant value waits for 3 days of prices")
skills, deResults, prices[10940] = {}, nil, nil
G.PricesChanged()

---------------------------------------------------------------------------
-- 7. Filters: all levels, instances, elites; kept per character
---------------------------------------------------------------------------
local levelCount = #entries
wipe(texts)
page:SetFilter("scope", "all")
World.RunTimers(60)
Check(page.result and #page.result.entries > levelCount * 4, "all levels: many more entries (" .. (page.result and #page.result.entries or 0) .. ")")
Is(Plain(page.level.text:GetText()), "Alle Stufen", "the level filter reads all levels")
Check(Find("# Weitere | 40 von"), "the rest shows 40 at first")
Check(Find("weitere Plätze weiter unten"), "and a line to show more")
local saved = EldoUIDB.lootGuide[E.charKey].ui.gold
Is(saved and saved.scope, "all", "the level filter is saved per character (LG:UI)")
local elites = 0
page:SetFilter("elite", true)
World.RunTimers(60)
for _, entry in ipairs(page.result.entries) do if entry.mob.rank == 1 then elites = elites + 1 end end
Check(elites > 0, "elites on: elite entries (" .. elites .. ")")
Is(saved.elite, true, "the elite switch is saved")
page:SetFilter("where", "instance")
World.RunTimers(60)
local open = 0
for _, entry in ipairs(page.result.entries) do if entry.mob.map == 0 or entry.mob.map == 1 then open = open + 1 end end
Check(#page.result.entries > 0 and open == 0, "instances: only camps inside instances (" .. #page.result.entries .. ")")
Is(saved.where, "instance", "the place filter is saved")
-- A new session: the same choices (the page reads them from LG:UI again).
local page2 = def.create(UIParent)
page2.flow.scroll.GetHeight = function() return 100000 end
def.show(page2)
World.RunTimers(60)
local o2 = GP.Options()
Check(o2.allLevels and o2.elite and o2.where == "instance", "the filters come back on a new page (kept over sessions)")
page2:Hide()
page:SetFilter("disenchant", false)
Is(saved.disenchant, false, "the disenchant switch is saved")
saved.scope, saved.where, saved.elite, saved.disenchant = nil, nil, nil, nil
local o3 = GP.Options()
Check(not o3.allLevels and o3.where == "world" and not o3.elite and o3.disenchant, "a cleared record means the defaults")

---------------------------------------------------------------------------
-- 8. The Map button: a mob in LD.mobs and one only in Gold.lua
---------------------------------------------------------------------------
local pinned = {}
local setWaypoint = LG.SetWaypoint
LG.SetWaypoint = function(_, point, title) pinned[#pinned + 1] = { point = point, title = title } return false end
local mob769 = G:Explain(769, GP.Options()).mob
local button = GP.MapButton(mob769, "Todesstoßtarantel")
Check(button[2] ~= nil and not button[5], "769: the Map button works")
button[2]()
Check(pinned[1] and pinned[1].title == "Todesstoßtarantel (1/3)", "769: the first click pins the first of 3 camps (" .. tostring(pinned[1] and pinned[1].title) .. ")")
Is(LD.spawns[40], nil, "Kobold Miner (40) has no LD.spawns record")
local camps40 = LG:SpawnPoints("npc", 40)
Is(#camps40, 3, "40: LG:SpawnPoints reads LD.goldSpawns")
Check(camps40[1] and camps40[1].x == -9782 and camps40[1].count == 22, "40: the biggest camp first")
local mob40 = G:Explain(40, { level = 5, lo = 1, hi = 10 }).mob
button = GP.MapButton(mob40, "Koboldminenarbeiter")
Check(button[2] ~= nil and not button[5], "40: the Map button works")
-- A mob whose sums use a later map camp (the camp with the most expected
-- copies is not the one with the most spawn points): that camp first.
local later
for npc in pairs(LD.goldMobs) do
	local m = G:Explain(npc, { level = 42 }).mob
	local index = GP.CampIndex(m, LG:SpawnPoints("npc", npc))
	if index and index > 1 and (m.map == 0 or m.map == 1) and (not later or npc < later.npc) then later = { npc = npc, mob = m, index = index } end
end
Check(later ~= nil, "a mob whose sums' camp is a later map camp")
if later then
	wipe(pinned)
	LG:ClearWaypoint()
	button = GP.MapButton(later.mob, "X")
	button[2]()
	local camp = LG:SpawnPoints("npc", later.npc)[later.index]
	local want = LG:PointFor(camp)
	Check(pinned[1] and want and pinned[1].point.x == want.x and pinned[1].point.y == want.y,
		later.npc .. ": the first click pins the sums' camp (map camp " .. later.index .. ")")
end
LG.SetWaypoint = setWaypoint
Is(GP.CampIndex(mob769, LG:SpawnPoints("npc", 769)), 1, "769: the sums' camp is the biggest map camp")

---------------------------------------------------------------------------
-- 9. The creature page: from LD.mobs and from LD.goldNames
---------------------------------------------------------------------------
local detail = LG:GetPage("detail")
local detailFrame = detail.create(UIParent)
local function Detail(arg)
	wipe(texts)
	local ok, err = pcall(detail.show, detailFrame, arg)
	Check(ok, "the creature page draws: " .. tostring(err))
	return texts
end
Detail({ npc = 769, gold = true })
Check(Find("Todesstoßtarantel"), "769: the creature page names it")
Check(Find("# Gold pro Kill | Werte, keine Chancen"), "769: values per kill, labeled as such")
Check(Find("= 10s 27c pro Kill") or Find("pro Kill"), "769: the sum per kill")
Check((LD.loot[769] ~= nil) == (Find("# Beute") ~= nil), "769: and the drops the loot data knows, with chances, when it has them")
local name40 = G:Mob(40)
Check(name40 and name40.name and name40.name ~= "Kobold Miner" and name40.name ~= "", "40: a German name from the language pack (" .. tostring(name40 and name40.name) .. ")")
Detail({ npc = 40, gold = true })
Check(Find(name40.name), "40: the creature page names it")
Check(not Find("NPC 40"), "40: not \"NPC 40\"")
Check(Find("Stufe 6-7"), "40: its levels")
Check(Find("# Gold pro Kill | Werte, keine Chancen"), "40: values per kill")
Check(not Find("Keine Beute für diese Kreatur bekannt"), "40: no empty drop list under the values")
Detail({ npc = 40 })
Check(not Find("Gold pro Kill"), "40 opened elsewhere: no gold values (other routes stay as they were)")
Show()
for _, row in ipairs(page.drawn) do if row.npc == 769 then row769 = row end end
if row769 then
	local opened
	local open = LG.Open
	LG.Open = function(_, key, arg) opened = { key, arg } end
	row769:GetScript("OnClick")(row769)
	LG.Open = open
	Check(opened and opened[1] == "detail" and opened[2].npc == 769 and type(opened[2].gold) == "table" and opened[2].gold.lo == 38, "a click on a line opens the creature page")
end

---------------------------------------------------------------------------
-- 10. LG:Mob is unchanged for its readers
---------------------------------------------------------------------------
Is(LG:Mob(40), nil, "LG:Mob does not know a creature only Gold.lua has")
local m = LG:Mob(769)
Check(m and m.name == "Todesstoßtarantel" and m.minLevel == 40 and m.maxLevel == 41 and m.rank == 0 and m.gold == nil,
	"LG:Mob(769) as LD.mobs has it")
local leaks, known = 0, 0
for npc in pairs(LD.goldNames) do if LG:Mob(npc) then leaks = leaks + 1 end end
for npc in pairs(LD.mobs) do
	local record = LG:Mob(npc)
	if record and record.gold == nil then known = known + 1 end
end
Is(leaks, 0, "LG:Mob for the creatures of LD.goldNames")
local mobCount = 0
for _ in pairs(LD.mobs) do mobCount = mobCount + 1 end
Is(known, mobCount, "LG:Mob for every creature of LD.mobs, without gold fields")

---------------------------------------------------------------------------
-- 11. Nothing is worked out in combat
---------------------------------------------------------------------------
G.PricesChanged()
World.RunTimers(60)
def.frame = page      -- as the window keeps it
Check(G:Status() ~= "working", "no ranking waits before combat")
calls.rank, calls.rankNow, calls.explain = 0, 0, 0
combat = true
Show()
Is(calls.rank + calls.rankNow + calls.explain, 0, "in combat the page asks LG.Gold for nothing")
Check(Find("Im Kampf wird nichts berechnet"), "in combat the page says the list follows after the fight")
Is(page.drawn and #page.drawn or 0, 0, "and draws no entries")
local status = G:Status()
Check(status ~= "working", "no ranking runs in combat")
row769.npc = 769
local tipShown = 0
local setOwner = GameTooltip.SetOwner
GameTooltip.SetOwner = function(...) tipShown = tipShown + 1 return setOwner(...) end
row769:GetScript("OnEnter")(row769)
GameTooltip.SetOwner = setOwner
Is(tipShown + calls.explain, 0, "no tooltip sums in combat")
combat = false
World.Fire("PLAYER_REGEN_ENABLED")
World.RunTimers(30)
Check(calls.rank > 0 and page.result ~= nil and not page.combat, "after combat the list is worked out")

---------------------------------------------------------------------------
-- 12. New prices while the page is open: the list again
---------------------------------------------------------------------------
LG:Open("gold")
World.RunTimers(30)
Is(LG:CurrentPage(), "gold", "LG:Open(\"gold\") shows the page")
local live = LG:GetPage("gold").frame
live.flow.scroll.GetHeight = function() return 100000 end
local oldResult = live.result
prices[4337] = Price(9000, 5)
G.PricesChanged()     -- what the Auction module's price listener ends in (5 s later)
World.RunTimers(30)
Check(live.result ~= nil and live.result ~= oldResult, "new prices: the open page ranks again")
local e769 = nil
for _, entry in ipairs(live.result.entries) do if entry.npc == 769 then e769 = entry end end
Check(e769 and e769.perKill > tarantula.perKill, "769 is worth more with the new silk price")
LG:Close()

---------------------------------------------------------------------------
-- 13. Empty state and loot data too old
---------------------------------------------------------------------------
level = 70
World.Fire("PLAYER_LEVEL_UP", level)
World.RunTimers(1)
Show()
Is(#page.result.entries, 0, "level 70: no farming spot in the open world")
local title, text, _, buttons = def.empty(page)
Is(title, "Kein Farmplatz für diese Filter", "the empty state's title")
Check(text and text:find("4 erwarteten Exemplaren", 1, true) and buttons and buttons[1], "the empty state explains and offers all levels")
level = 42
World.Fire("PLAYER_LEVEL_UP", level)
World.RunTimers(1)
LD.goldFormat = 0
G:Invalidate()
Show()
title = def.empty(page)
Is(title, "Beutedaten zu alt", "Gold.lua in another format: loot data too old")
Is(page.drawn and #page.drawn or 0, 0, "and no list")
LD.goldFormat = 1
G:Invalidate()
local hasData = LG.HasData
LG.HasData = function() return false end
title = def.empty(page)
LG.HasData = hasData
Is(title, "„Gold farmen“ braucht die Beutedaten", "without the loot data: the usual hint")
Show()
Check(def.empty(page) == nil and #page.result.entries > 0, "back to a list")

---------------------------------------------------------------------------
-- 15. The creature page uses the list's options (a twink with Enchanting,
--     the disenchant value off) and keeps the list
---------------------------------------------------------------------------
skills = { best = 300 }          -- an enchanting twink, none on hand
deResults = { { 10940, 1, 2 } }    -- a material at 30 s, 5 days of prices
prices[10940] = Price(3000, 5)
G.PricesChanged()
World.RunTimers(1)
page.flow.scroll.GetHeight = function() return 100000 end
page:SetFilter("disenchant", false)
World.RunTimers(60)
local e2592 = EntryOf(2592)
Check(e2592 ~= nil, "Rumbling Exile (2592) is in the list at 42")
local kept = page.result
Check(G:Explain(2592, { level = 42 }).perKill > e2592.perKill + 1, "2592 is worth more with the disenchant value on (the review's case)")
G:Explain(2592, { level = 42, cut = 0.07 })    -- a price state no one asked for before
Check(G:Rank(GP.Options()) == kept, "the sums of another option keep the list")
local openedArg
do
	local open = LG.Open
	LG.Open = function(_, key, arg) if key == "detail" then openedArg = arg end end
	GP.OpenCreature(2592)
	LG.Open = open
end
Check(type(openedArg) == "table" and type(openedArg.gold) == "table" and openedArg.gold.disenchant == false,
	"the creature page gets the list's options")
Detail(openedArg)
Is(Find("= ", texts), ("= %s pro Kill"):format(Plain(E:FormatMoney(e2592.perKill))), "2592: the creature page's sum is the line's")
Is(Plain(GP.EntryTexts(e2592).kill), Plain(E:FormatMoney(e2592.perKill)) .. "/Kill", "2592: the line's gold per kill")
local again = G:Rank(GP.Options())
Check(again ~= nil and again == kept, "after the creature page the list is still kept (not worked out again)")
saved.disenchant = nil
skills, deResults, prices[10940] = {}, nil, nil
G.PricesChanged()
World.RunTimers(1)

---------------------------------------------------------------------------
-- 16. Back from the creature page: the Gold page, Show more and the place
--     in the list kept
---------------------------------------------------------------------------
LG:Open("gold")
World.RunTimers(60)
local live = LG:GetPage("gold").frame
live.flow.scroll.GetHeight = function() return 600 end
saved.scope = "all"
live:SetFilter("scope", "all")
World.RunTimers(60)
local function MoreButton(flowPage)
	for _, widget in ipairs(flowPage.flow.used) do
		if widget.flowKind == "line" and widget.button and widget.button:IsShown() and widget.button:GetScript("OnClick") then return widget.button end
	end
end
local function ScrollTo(flowPage, value)
	flowPage.flow.bar:SetValue(value)
	flowPage.flow.bar:GetScript("OnValueChanged")(flowPage.flow.bar, value)
end
-- The Show more line is at the end: scroll there, then click it.
ScrollTo(live, 999999)
local _, maxScroll = live.flow.bar:GetMinMaxValues()
ScrollTo(live, maxScroll)
local more = MoreButton(live)
Check(more ~= nil, "a Show more button under the first 40")
local restBefore = live.restCount
if more then more:GetScript("OnClick")(more) end
Is(live.restCount, restBefore + 100, "Show more adds 100 lines")
Is(live.restShown, 140, "and remembers it")
ScrollTo(live, 1500)
Is(live.flow.bar:GetValue(), 1500, "scrolled to 1500")
local clicked
for _, row in ipairs(live.drawn) do
	if live:InView(row) and not clicked then clicked = row end
end
Check(clicked ~= nil, "a line on screen")
clicked:GetScript("OnClick")(clicked)
World.RunTimers(3)
Is(LG:CurrentPage(), "detail", "a click opens the creature page")
local detailPage = LG:GetPage("detail").frame
Is(Plain(detailPage.back.text:GetText()), "Zurück zu „Gold farmen“", "Back names the Gold page")
detailPage.back:GetScript("OnClick")(detailPage.back)
World.RunTimers(3)
Is(LG:CurrentPage(), "gold", "Back goes to the Gold page")
Is(live.restShown, 140, "Show more is kept")
Is(live.restCount, 140, "the same lines are shown")
Is(live.flow.bar:GetValue(), 1500, "the scroll position is kept")

---------------------------------------------------------------------------
-- 17. Worked out again in the background: the list stays, then the same
--     place; a profession event that changes no enchanter changes nothing
---------------------------------------------------------------------------
local before17 = live.result
prices[4306] = Price(900, 5)
G.PricesChanged()
World.RunTimers(1)         -- the bus: the page asks for the new list
Check(live.recomputing == true, "new prices: the page works the list out again in the background")
Check(live.result == before17 and #live.drawn > 0, "the old list stays meanwhile")
Check(Plain(live.prices:GetText()):find("wird neu berechnet", 1, true) ~= nil, "the head says it is working")
Is(live.flow.bar:GetValue(), 1500, "the view stays where it was while working")
World.RunTimers(60)
Check(not live.recomputing and live.result ~= before17, "the new list is there")
Is(live.flow.bar:GetValue(), 1500, "the view is where it was after the new list")
Is(Plain(live.prices:GetText()):find("wird neu berechnet", 1, true), nil, "the working note goes")
skills = { best = 300, mine = 300 }
saved.disenchant = true
live:Compute("refresh")
World.RunTimers(60)
local withEnchanter = live.result
World.Fire("SKILL_LINES_CHANGED")
World.RunTimers(10)
Check(live.result == withEnchanter and not live.recomputing and G:Rank(GP.Options()) == withEnchanter,
	"a profession event with the same enchanters keeps the list")
skills = {}
World.Fire("SKILL_LINES_CHANGED")
World.RunTimers(60)
Check(live.result ~= withEnchanter, "the enchanter gone: the list is worked out again")

---------------------------------------------------------------------------
-- 18. An item the game never sends: asked once, painted at most once more
---------------------------------------------------------------------------
ScrollTo(live, 0)
local LOST = 4585        -- Dripping Spider Mandible, 769's most valuable part
-- Every other item is there, so the only answer is the one for LOST.
for id in pairs(LD.goldItems) do itemNames[id] = itemNames[id] or ("Gegenstand " .. id) end
itemNames[LOST] = nil
local sent, repaints = 0, 0
local requestLoad = C_Item.RequestLoadItemDataByID
C_Item.RequestLoadItemDataByID = function(id) if id == LOST then sent = sent + 1 end end
local repaint = live.RepaintItems
live.RepaintItems = function(...) repaints = repaints + 1 return repaint(...) end
saved.scope = nil
live:SetFilter("scope", "level")
World.RunTimers(30)
Check(not live.computing, "the list is there")
repaints = 0
Check(sent == 1, "the lost item is asked for (" .. sent .. ")")
World.Fire("ITEM_DATA_LOAD_RESULT", LOST, false)
World.RunTimers(60)
Is(sent, 1, "after the game said no it is not asked for again")
Check(repaints <= 1, "and the lines are painted at most once more (" .. repaints .. ")")
live.RepaintItems = repaint
C_Item.RequestLoadItemDataByID = requestLoad
itemNames[LOST] = "Gegenstand " .. LOST

---------------------------------------------------------------------------
-- 19. More of the review's points
---------------------------------------------------------------------------
-- How many items could have an auction price: not grey, not bound, known.
local missingN, couldN = GP.NoPrice({ noPrice = 1, parts = { { kind = "item", source = "vendor" },
	{ kind = "item", source = "usual" }, { kind = "item", source = "grey" }, { kind = "item", source = "bound" },
	{ kind = "item", source = "none" }, { kind = "lump" } } })
Is(missingN .. " of " .. couldN, "1 of 2", "\"no auction price: 1 of 2\" counts only items that could have one")
-- Objects never read LD.goldSpawns.
Is(#LG:SpawnPoints("object", 40), 0, "an object with the id of a gold creature has no camps from LD.goldSpawns")
-- The sums' camp is a map camp only within 100 yards.
Is(GP.CampIndex({ map = 0, x = 0, y = 0 }, { { map = 0, x = 150, y = 0 } }), nil, "a map camp 150 yards away is not the sums' camp")
Is(GP.CampIndex({ map = 0, x = 0, y = 0 }, { { map = 1, x = 0, y = 0 }, { map = 0, x = 60, y = 0 } }), 2, "one 60 yards away on the same map is")
-- Elites carry their mark; instances their zone.
local eliteEntry, instEntry
for _, entry in ipairs(G:RankNow({ level = 42, allLevels = true, elite = true }).entries) do
	if entry.mob.rank == 1 and not eliteEntry then eliteEntry = entry end
end
Check(eliteEntry and Plain(GP.EntryTexts(eliteEntry).title):find("Elite", 1, true), "an elite line carries the mark")
for _, entry in ipairs(G:RankNow({ level = 42, allLevels = true, where = "instance", elite = true }).entries) do
	if not instEntry then instEntry = entry end
end
local instName = instEntry and LG:InstanceName(LG:InstanceForMap(instEntry.mob.map))
Check(instName and GP.ZoneName(instEntry.mob) == instName, "a camp in an instance is named after it (" .. tostring(instName) .. ")")
-- A line and its tooltip say when one item makes the kill.
local oneEntry
for _, entry in ipairs(G:RankNow({ level = 42, allLevels = true }).entries) do
	if entry.oneItem and not oneEntry then oneEntry = entry end
end
Check(oneEntry ~= nil, "a mob whose kill hangs on one item")
if oneEntry then
	GP.Forget()
	Check(Plain(GP.EntryTexts(oneEntry, GP.Summary(oneEntry.npc)).notes):find("hängt an einem Gegenstand", 1, true), "its line says so")
	Check(Find("Hängt an einem Gegenstand:", TipText(oneEntry.npc)), "its tooltip says so")
end
-- Old prices are dimmed.
prices[4337] = { usual = 2000, last = 2000, days = 5, at = NOW - 20 * 86400 }
G.PricesChanged()
GP.Forget()
local old769 = GP.Summary(769)
Check(old769 and old769.priceOld, "a price of 20 days is old")
local dim = LG.Kit.Hex(unpack(LG.Kit.DIM))
Check(GP.EntryTexts(G:RankNow({ level = 42 }).entries[1], old769).notes:find(dim .. "Preise:", 1, true) ~= nil, "and its age is dimmed")
prices[4337] = Price(2000, 5)
G.PricesChanged()
-- Lumps with some bands disenchanted say "partly".
-- The material's price lies between the vendor prices of 2592's green
-- bands per copy, so some bands count disenchanted and some not.
skills = { best = 300, mine = 300 }
local sells = {}
for _, part in ipairs(G:Explain(2592, { level = 42 }).parts) do
	if part.kind == "lump" and part.quality == 2 and not part.bound and part.band > 0 and part.ev > 0 then
		sells[#sells + 1] = part.copper / part.ev
	end
end
table.sort(sells)
deResults = { { 10940, 1, 1 } }
prices[10940] = Price(math.floor((sells[1] + sells[#sells]) / 2 / 0.95), 5)
G.PricesChanged()
GP.Forget()
local partly = Find("teils mit Entzauberungswert", TipText(2592)) and 2592
Check(partly ~= nil, "a lump with some bands disenchanted reads \"teils mit Entzauberungswert\"")
skills, deResults, prices[10940] = {}, nil, nil
G.PricesChanged()
GP.Forget()
-- The Map step of the Gold page and of the creature page are their own.
if later then
	local pinned2 = {}
	local setWaypoint2, markAlive = LG.SetWaypoint, LG.MarkAlive
	-- A pin that stays (as in the game until it is reached or cleared).
	LG.SetWaypoint = function(_, point, title)
		pinned2[#pinned2 + 1] = { point = point, title = title }
		LG.ownWaypoint = {}
		return true
	end
	LG.MarkAlive = function() return true end
	LG:ClearWaypoint()
	GP.MapButton(later.mob, "X")[2]()
	P.MapButton("npc", later.npc, "X")[2]()
	LG.SetWaypoint, LG.MarkAlive = setWaypoint2, markAlive
	LG.ownWaypoint = nil
	local camp1 = LG:PointFor(LG:SpawnPoints("npc", later.npc)[1])
	Check(pinned2[2] and pinned2[2].title:find("(1/", 1, true) and pinned2[2].point.x == camp1.x,
		"after the Gold page's Map the creature page's Map starts at its first camp (" .. tostring(pinned2[2] and pinned2[2].title) .. ")")
end
-- A ranking asked for before a filter change never draws.
do
	local drawnAll = false
	local draw = live.Draw
	live.Draw = function(self, ...)
		if self.result and self.result.options.allLevels then drawnAll = true end
		return draw(self, ...)
	end
	G:Invalidate()
	saved.scope = "all"
	live:Compute("filter")
	saved.scope = nil
	live:SetFilter("scope", "level")
	World.RunTimers(60)
	live.Draw = draw
	Check(not drawnAll and live.result and not live.result.options.allLevels, "the list of the old filter is never drawn")
end
-- The empty state comes when the list is worked out after the page opened.
level = 70
World.Fire("PLAYER_LEVEL_UP", level)
G:Invalidate()
World.RunTimers(1)
LG:Close()
LG:Open("gold")
Check(live.computing, "level 70 from cold: worked out after the page opened")
World.RunTimers(60)
Check(LG:WindowFrame().empty:IsShown(), "then the empty state shows")
level = 42
World.Fire("PLAYER_LEVEL_UP", level)
World.RunTimers(60)
LG:Close()
World.RunTimers(3)

---------------------------------------------------------------------------
-- 20. Package 5: the Farming bar's sessions, your pace, Mob and Loot Info
---------------------------------------------------------------------------
do
	local F = E.Farming
	Check(F and F.active, "the Farming bar runs")
	local MI = E:GetModule("MobInfo")
	Check(MI and MI:IsEnabled() and LG:ObservedAvailable(), "Mob and Loot Info runs")
	local SWAMP_NAME = "Sümpfe des Elends"
	C_Map.GetBestMapForUnit = function(unit) if unit == "player" then return SWAMP end end
	-- The loot window: one slot per corpse.
	local lootGuids = {}
	GetNumLootItems = function() return #lootGuids end
	GetLootSourceInfo = function(slot) return lootGuids[slot], 1 end
	IsInInstance = function() return false end
	local spawn = 0
	local function Guid(npc)
		spawn = spawn + 1
		return ("Creature-0-4170-0-12-%d-%010X"):format(npc, spawn)
	end
	local function Loot(npc, count)
		for _ = 1, count do
			lootGuids = { Guid(npc) }
			F:OnLootWindow()
		end
		lootGuids = {}
	end
	local store = F:Store()
	local function Wipe()
		for zone in pairs(store.zones) do store.zones[zone] = nil end
		F:Reset()
	end
	Wipe()
	-- 769's model at 42 (P_beute 0.86, no coins): hours for its corpses at pace f.
	local m769 = G:Explain(769, { level = 42 }).mob
	local P769 = G.LootChance(LD, m769)
	local KPH769 = G.KillsPerHour(m769, 42).kph
	Check(P769 > 0.8 and P769 < 0.9, ("769 has loot in %.0f %% of kills (no coins)"):format(P769 * 100))
	local function Farm(corpses, f, others)
		Loot(769, corpses)
		for npc = 1, others or 0 do Loot(900000 + npc, 1) end
		local s = F.session
		s.elapsed = corpses / P769 / KPH769 / f * 3600
		s.gold = 5000
		return F:Stop()
	end

	-- Corpses looted in combat count (looting between two mobs).
	combat = true
	Loot(769, 1)
	combat = false
	Check(F.session and F.session.kills == 1, "a corpse looted in combat counts")
	if not F.session then Loot(769, 1) end    -- the rest goes on (out of combat) when that check failed
	Is(F.session and F.session.level, 42, "the session keeps the level at its start")
	Is(F.session and F.session.zone, SWAMP_NAME, "the Farming bar's zone: the map's name")
	Is(G:Explain(769, GP.Options()).zone, SWAMP_NAME, "the page's zone of 769's camp is the Farming bar's name for it")
	Is(GP.ZoneName(m769), SWAMP_NAME, "... the zone on the line too")
	-- 99 more of 769 and 24 creatures Gold.lua lacks, one corpse each: 24 of 124 are unknown (19 %).
	Loot(769, 99)
	for npc = 1, 24 do Loot(900000 + npc, 1) end
	Is(F.session.kills, 124, "124 corpses looted")
	-- A /reload mid-session at a new level: the level and the corpses stay.
	F:SaveSession()
	local kept = E:GetPrivate("Farming").session
	Check(kept and kept.level == 42 and kept.kills == 124, "the saved session keeps level and corpses")
	F.session = nil
	level = 43
	F:RestoreSession()
	level = 42
	Check(F.session and F.session.level == 42 and F.session.kills == 124, "after /reload: the level at the start and the corpses")
	Loot(769, 1)
	Is(F.session.kills, 125, "the same corpse list goes on")
	-- Skinning: a corpse looted before and skinned after counts once; an empty
	-- corpse that is only skinned does not count (the skinning loot window
	-- has the same creature GUID).
	local guid = next(F.session.corpses)      -- a corpse looted before
	lootGuids = { guid }
	F:OnLootWindow()
	World.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 8613)
	F:OnLootWindow()
	World.Fire("LOOT_CLOSED")
	World.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 1240952)    -- Forever's own Skinning
	lootGuids = { Guid(769) }
	F:OnLootWindow()
	Check(E:LootFromGathering(), "the loot window after your Skinning is marked")
	World.Fire("LOOT_CLOSED")
	Check(not E:LootFromGathering(), "... until it closes")
	World.Fire("UNIT_SPELLCAST_SUCCEEDED", "target", "Cast-3", 8613)
	Check(not E:LootFromGathering(), "someone else's Skinning marks nothing")
	lootGuids = {}
	Is(F.session.kills, 125, "skinning a looted corpse or an empty one adds no corpse")
	-- Mob and Loot Info: a skinning window is no corpse and no drop; a corpse
	-- looted tells its listeners.
	local mobInfo = E:GetModule("MobInfo")
	local slotType, slotLink, slotInfo = GetLootSlotType, GetLootSlotLink, GetLootSlotInfo
	GetLootSlotType = function() return Enum and Enum.LootSlotType and Enum.LootSlotType.Item or 1 end
	GetLootSlotLink = function() return "|cffffffff|Hitem:2318::::::::|h[Leichtes Leder]|h|r" end
	GetLootSlotInfo = function() return nil, "" end
	local heard
	local listener = {}
	mobInfo:RegisterCallback(listener, function(npcs) heard = npcs end)
	EldoUIDB.mobInfo.mobs[769] = nil
	World.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", 8613)
	lootGuids = { Guid(769) }
	mobInfo:ScanLoot()
	World.Fire("LOOT_CLOSED")
	Check(EldoUIDB.mobInfo.mobs[769] == nil and heard == nil, "Mob and Loot Info: a skinning window records no corpse and no leather")
	lootGuids = { Guid(769) }
	mobInfo:ScanLoot()
	local seen769 = EldoUIDB.mobInfo.mobs[769]
	Check(seen769 and seen769.k == 1 and heard and heard[769], "a corpse looted is recorded and its listeners hear of it")
	mobInfo:UnregisterCallback(listener)
	EldoUIDB.mobInfo.mobs[769] = nil
	GetLootSlotType, GetLootSlotLink, GetLootSlotInfo = slotType, slotLink, slotInfo
	lootGuids = {}
	G.seen = {}
	F.session.elapsed = 101 / P769 / KPH769 / 0.9 * 3600
	F.session.gold = 5000
	-- A listener that fails does not stop the others (LG.Gold) nor the save.
	local reported, handler = 0, geterrorhandler
	geterrorhandler = function() return function() reported = reported + 1 end end
	local broken = {}
	F:RegisterCallback(broken, function() error("a broken listener") end)
	level = 43     -- a level-up during the session: lv stays the level at its start
	local farmedBefore = G:Farmed()
	local record = F:Stop()
	level = 42
	F:UnregisterCallback(broken)
	geterrorhandler = handler
	Is(reported, 1, "a failing listener is reported")
	Check(G:Farmed() ~= farmedBefore, "... and LG.Gold still heard of the session")
	Check(record and record.lv == 42 and record.k == 125, "the saved session has lv and k")
	local named = 0
	for _ in pairs(record and record.n or {}) do named = named + 1 end
	Is(named, F.MAX_NPCS, "n names at most 20 creatures")
	Check(record.n[769] == 101 and record.n[900001] == 1 and record.n[900019] == 1 and record.n[900020] == nil,
		"... the most looted, ties by the lower ID")
	-- An old session without lv and n, from before package 5.
	local old = { t = record.t - 86400, d = 600, g = 1000, v = 500, x = 0, i = 3, c = E.charKey }
	table.insert(store.zones[SWAMP_NAME], old)
	local rows = F:HistoryRows(SWAMP_NAME)
	Check(#rows == 2 and rows[1].kills == 125 and rows[2].kills == nil, "the history shows the new and the old session")
	Is(F:HistoryTotals(rows).sessions, 2, "the totals count both")
	Is(#F:JournalRows(E.charKey, 0, math.huge), 2, "the journal reads both")
	Is(F:JournalFacts(E.charKey).farmSessions, 2, "... and its facts")
	-- Another character's session in the same zone: not yours.
	table.insert(store.zones[SWAMP_NAME], { t = record.t - 100, d = 600, g = 900000, v = 0, x = 0, i = 1, c = "Andere - Realm",
		lv = 42, n = { [769] = 50 }, k = 50 })
	G.OnFarm()     -- as after a saved session (the two rows above came in by hand)

	-- The page: the pace line, the switch, a new list only for a new factor
	LG:Open("gold")
	World.RunTimers(30)
	local live = LG:GetPage("gold").frame
	live.flow.scroll.GetHeight = function() return 100000 end
	World.RunTimers(30)
	Is(Plain(live.pace.text:GetText()), "Tempo: Modell (noch 2 von 3 Sitzungen mit Kills)", "the pace line: the model, 2 sessions to go")
	Check(live.paceLineTip and live.paceLineTip:find("Median Eurer letzten 10", 1, true) and live.paceLineTip:find("× 0,9", 1, true),
		"its tooltip: how it is worked out and your sessions")
	Check(live.paceTip and live.paceTip:find("Der Faktor gilt ab 3 Sitzungen", 1, true), "the switch's tooltip says what is missing")
	local zoneFarm = G:ZoneFarmed(SWAMP_NAME)
	Is(zoneFarm and zoneFarm.sessions, 2, "your sessions in the zone, not the other character's")
	local function Row(npc)
		for _, row in ipairs(live.drawn) do if row.npc == npc then return row end end
	end
	local before = live.result
	local ranks = calls.rank
	Farm(40, 0.9)
	World.RunTimers(30)
	Check(live.result == before, "a second session: the factor does not count yet, the same list")
	Farm(40, 0.9)
	World.RunTimers(30)
	Check(live.result ~= before, "the third session brings the factor: the list again")
	Is(Plain(live.pace.text:GetText()), "Tempo: × 0,9 aus Euren 3 Sitzungen", "the pace line: × 0,9 from your 3 sessions")
	local e769 = EntryOf(769)
	Near(e769 and e769.kph, KPH769 * 0.9, "769: the model's kills per hour × 0,9")
	before, ranks = live.result, calls.rank
	Check(Find("4 Sitzungen:", TipText(769)), "the tooltip before the next session: 4 sessions in the zone")
	local rowBefore = Row(769)
	local notesBefore = rowBefore and rowBefore.texts and rowBefore.texts.notes
	-- A line filled before, now off screen (a 600 px view at the top): filled again when it comes back.
	live.flow.scroll.GetHeight = function() return 600 end
	local far
	for _, r in ipairs(live.drawn) do
		if not r.pending and r.texts and r.top and r.top > 1500 then far = r end
	end
	Farm(40, 0.9)
	World.RunTimers(30)
	Check(live.result == before and calls.rank == ranks, "a session that leaves the factor: no new list")
	Check(far and far.pending, "a filled line off screen is filled again when it comes into view")
	live.flow.scroll.GetHeight = function() return 100000 end
	live:FillVisible()
	Is(Plain(live.pace.text:GetText()), "Tempo: × 0,9 aus Euren 4 Sitzungen", "... the pace line counts it")
	-- The line: your sessions in the zone
	local row = Row(769)
	local measured = "gemessen hier " .. Plain(GP.PerHour(G:ZoneFarmed(SWAMP_NAME).gph)) .. "/h"
	Check(row and Plain(row.texts.notes):find(measured, 1, true) == 1, "769's line: " .. measured .. " (" .. Plain(row and row.texts.notes) .. ")")
	Check(row and row.texts.notes ~= notesBefore, "... painted again after the session")
	local tipLines = TipText(769)
	Check(Find("Tempo × 0,9 (Median aus 4 Sitzungen)", tipLines), "tooltip: the pace in the kills' sums")
	Check(Find("Eure Sitzungen in Sümpfe des Elends", tipLines), "tooltip: your sessions in the zone")
	Check(Find("5 Sitzungen:", tipLines) and Find("geplünderte Leichen/h", tipLines), "tooltip: sessions, gold and corpses per hour")
	Check(Find("Zahlen der Farmleiste", tipLines), "tooltip: labeled as the Farming bar's numbers")
	-- The switch, kept per character
	live:SetFilter("pace", false)
	World.RunTimers(30)
	local savedUI = EldoUIDB.lootGuide[E.charKey].ui.gold
	Is(savedUI.pace, false, "the switch is saved per character")
	Is(Plain(live.pace.text:GetText()), "Tempo: Modell (Euer Tempo ist aus)", "switched off: the model")
	Near(EntryOf(769).kph, KPH769, "... 769 at the model's pace")
	Is(GP.Options().pace, false, "the options say so")
	savedUI.pace = nil
	Is(GP.Options().pace, true, "a cleared record: on")
	live:SetFilter("pace", true)
	World.RunTimers(30)

	-- Mob and Loot Info: 49 corpses of 769 are too few for a note; with 120,
	-- Thick Spider's Silk (20.1 % a kill, P_beute 0.86) in 5 of them is off.
	-- New corpses come through Mob and Loot Info's callback ("seen").
	EldoUIDB.mobInfo.mobs[769] = { n = "Todesstoßtarantel", k = 49, c = 0, i = { [4337] = 2, [4585] = 30 } }
	G.OnSeen({ [769] = true })
	World.RunTimers(3)
	row = Row(769)
	Check(row and not Plain(row.texts.notes):find("Beute weicht ab", 1, true), "49 corpses: no note")
	-- the other drops about as the data expects (P_beute 0.86): only the silk is off
	EldoUIDB.mobInfo.mobs[769] = { n = "Todesstoßtarantel", k = 120, c = 0,
		i = { [4337] = 5, [4585] = 68, [12205] = 66, [1074] = 20, [10285] = 13, [5637] = 9 } }
	G.OnSeen({ [769] = true })
	World.RunTimers(3)
	row = Row(769)
	Check(row and Plain(row.texts.notes):find("Beute weicht ab", 1, true), "new corpses in Mob and Loot Info: the line says the loot differs")
	tipLines = TipText(769)
	Check(Find("Eure Beobachtung (Gegner- und Beuteinfo)", tipLines), "tooltip: your observation")
	Check(Find("Geplünderte Leichen: 120", tipLines), "tooltip: the corpses")
	local silk = Find("statt", tipLines)
	Check(silk and silk:find("4 %% statt 23 %%"), "tooltip: the silk, seen against expected (" .. tostring(silk) .. ")")
	Check(Find("Nur Leichen mit Beute werden gezählt", tipLines), "tooltip: why the rates are divided by P_beute")
	local detailFrame2 = LG:GetPage("detail").create(UIParent)
	wipe(texts)
	local raw = {}
	local flowText = P.FlowText
	P.FlowText = function(flow, text, ...) raw[#raw + 1] = text return flowText(flow, text, ...) end
	LG:GetPage("detail").show(detailFrame2, { npc = 769, gold = GP.Options() })
	P.FlowText = flowText
	Is(Find("statt"), silk, "the creature page shows the same line")
	local warnHex = LG.Kit.Hex(unpack(LG.Kit.WARN))
	local warned
	for _, text in ipairs(raw) do if text:find("statt", 1, true) and text:find(warnHex, 1, true) then warned = true end end
	Check(warned, "... in the warning color")
	Check(Find("# Eure Beobachtung (Gegner- und Beuteinfo) | 120"), "... under its own caption")
	-- Nothing compared: an honest line, no P_beute note.
	local nothing = GP.ObservedLines({ drops = { corpses = 60, compared = 0, items = {}, lootChance = 0.5 } })
	local nothingText = {}
	for _, line in ipairs(nothing) do nothingText[#nothingText + 1] = line.text end
	nothingText = table.concat(nothingText, " / ")
	Check(nothingText:find("Von dieser Kreatur lässt sich noch nichts", 1, true) and not nothingText:find("Kein", 1, true)
		and not nothingText:find("Nur Leichen mit Beute", 1, true), "nothing compared: says so (" .. nothingText .. ")")
	-- LG:SeenItems gives the coins of the corpses.
	local coinMob
	for _, entry in ipairs(live.result.entries) do
		if entry.mob.coins > 0 and not coinMob then coinMob = entry end
	end
	Check(coinMob ~= nil, "a creature with coins in the list")
	EldoUIDB.mobInfo.mobs[coinMob.npc] = { k = 60, c = 60 * math.floor(coinMob.mob.coins * 3), i = {} }
	local coinCheck = G:DropCheck(coinMob.npc)
	Check(coinCheck and coinCheck.coins and math.abs(coinCheck.coins.seen - math.floor(coinMob.mob.coins * 3)) < 1e-9
		and coinCheck.coins.off, "LG:SeenItems gives the coins: three times the data's mean is off")
	GP.Forget()
	local coinTip = TipText(coinMob.npc)
	Check(Find("Münzen: Ø", coinTip), "the tooltip names the coins that differ")
	Is(Find("Nur Leichen mit Beute", coinTip), nil, "a creature with coins: no P_beute note")
	EldoUIDB.mobInfo.mobs[coinMob.npc] = nil
	-- Mob and Loot Info off: no note, no error
	E:SetModuleEnabled("MobInfo", false)
	GP.Forget()
	live:Draw(true)
	row = Row(769)
	Check(row and not Plain(row.texts.notes):find("Beute weicht ab", 1, true), "Mob and Loot Info off: no note")
	Is(Find("Eure Beobachtung", TipText(769)), nil, "... and no block in the tooltip")
	E:SetModuleEnabled("MobInfo", true)
	EldoUIDB.mobInfo.mobs[769] = nil
	-- Leave the store as it was: no sessions, no factor (the last one deleted
	-- through the Farming bar, which tells LG.Gold).
	local last = store.zones[SWAMP_NAME][1]
	Wipe()
	store.zones[SWAMP_NAME] = { last }
	F:DeleteSession(SWAMP_NAME, last)
	World.RunTimers(1)
	Is(store.zones[SWAMP_NAME], nil, "the last session deleted")
	LG:Close()
	World.RunTimers(30)
	Is(G:PaceFactor(), nil, "sessions gone: no factor")
	-- A median above 2 is bounded, and the tooltip says so.
	for _ = 1, 3 do Farm(40, 3) end
	World.RunTimers(3)
	Near(G:PaceFactor(), 2, "a median of 3: the factor is bounded to 2")
	GP.Forget()
	Check(Find("Tempo × 2 (begrenzt; Median 3 aus 3 Sitzungen)", TipText(769)), "the tooltip: bounded, with the median")
	Wipe()
	G.OnFarm()
end

---------------------------------------------------------------------------
-- 14. Time (machine-dependent; printed, failing only far off)
---------------------------------------------------------------------------
local function Best(fn)
	local bestTime = math.huge
	for _ = 1, 3 do
		G:Invalidate()
		local started = os.clock()
		fn()
		bestTime = math.min(bestTime, os.clock() - started)
	end
	return bestTime
end
local rank42 = Best(function() G:RankNow({ level = 42 }) end)
local rankAll = Best(function() G:RankNow({ level = 42, allLevels = true }) end)
-- With the records decoded (as after the first list of a session), new
-- prices: the sums again.
local function Warm(opts)
	local bestTime = math.huge
	for _ = 1, 3 do
		G.PricesChanged()
		local started = os.clock()
		G:RankNow(opts)
		bestTime = math.min(bestTime, os.clock() - started)
	end
	return bestTime
end
G:RankNow({ level = 42, allLevels = true })
local warm42 = Warm({ level = 42 })
local warmAll = Warm({ level = 42, allLevels = true })
G:Invalidate()
World.RunTimers(1)
saved.scope = nil
Show()
local drawStart = os.clock()
page:Draw()
local redraw = os.clock() - drawStart
-- All levels from cold: the page asks and returns; LG.Gold ranks a chunk
-- per frame (one timer step), never more than CHUNK mobs.
saved.scope = "all"
G:Invalidate()
page:Compute()
local _, doneNow = G:Status()
Check(page.computing and doneNow == 0, "opening all levels ranks nothing in the same frame")
local most, steps = 0, 0
while G:Status() == "working" and steps < 100 do
	local _, before = G:Status()
	World.RunTimers(1)
	local state, after = G:Status()
	if state == "working" then most = math.max(most, after - before) end
	steps = steps + 1
end
saved.scope = nil
Check(most > 0 and most <= G.CHUNK, ("at most %d mobs per frame (%d)"):format(G.CHUNK, most))
print(("time: rank level 42 %.0f ms, all levels %.0f ms (cold, decoding included); with decoded records %.0f and %.0f ms; "
	.. "page open at 42 %.0f ms, draw %.1f ms, item names %.1f ms; all levels in %d frames")
	:format(rank42 * 1000, rankAll * 1000, warm42 * 1000, warmAll * 1000, drawTime * 1000, redraw * 1000, loadTime * 1000, steps))
Check(rank42 < 0.5 and rankAll < 1 and redraw < 0.25, "ranking and drawing take well under a second")

---------------------------------------------------------------------------
-- 15b. Frames and memory with every level shown and Show more to the end
--      (a 600 px view; machine-dependent: printed, failing only far off)
---------------------------------------------------------------------------
do
	for id in pairs(LD.goldItems) do itemNames[id] = itemNames[id] or ("Gegenstand " .. id) end
	-- Package 5 on every line: 20 sessions of yours (the pace factor counts)
	-- and Mob and Loot Info with 100 corpses of every creature.
	local farmZones = E.Farming:Store().zones
	farmZones["Testzone 1400"] = {}
	for i = 1, 20 do
		table.insert(farmZones["Testzone 1400"], { t = 1000 + i, d = 1800, g = 20000, v = 10000, x = 0, i = 5, k = 60,
			c = E.charKey, lv = 42, n = { [769] = 60 } })
	end
	G.OnFarm()
	local mobStore = EldoUIDB.mobInfo.mobs
	for npc in pairs(LD.goldMobs) do mobStore[npc] = { k = 100, c = 5000, i = { [4337] = 10 } } end
	Check(G:PaceFactor() ~= nil, "frames: with your pace factor")
	local function Ms(fn)
		collectgarbage("collect")
		local started = os.clock()
		fn()
		return (os.clock() - started) * 1000
	end
	local function Best3(fn) return math.min(Ms(fn), Ms(fn), Ms(fn)) end
	LG:Open("gold")
	World.RunTimers(30)
	local view = def.frame
	view.flow.scroll.GetHeight = function() return 600 end
	saved.scope = "all"
	G:Invalidate()
	local openFrames = { Ms(function() view:SetFilter("scope", "all") end) }
	for _ = 1, 40 do openFrames[#openFrames + 1] = Ms(function() World.RunTimers(1) end) end
	local openMax = math.max(unpack(openFrames))
	local function Scroll(value)
		view.flow.bar:SetValue(value)
		view.flow.bar:GetScript("OnValueChanged")(view.flow.bar, value)
	end
	Scroll(999999)
	local _, bottom = view.flow.bar:GetMinMaxValues()
	Scroll(bottom)
	local moreTime = Ms(function() view:ShowMore() end)
	view.restShown = 100000
	local expand = Ms(function() view:Draw(true) end)
	collectgarbage("collect")
	local memBefore = collectgarbage("count")
	local steps, value = {}, 0
	_, bottom = view.flow.bar:GetMinMaxValues()
	while value <= bottom do
		steps[#steps + 1] = Ms(function() Scroll(value) end)
		value = value + 600
	end
	Scroll(bottom)
	table.sort(steps)
	local filled = 0
	for _, row in ipairs(view.drawn) do if not row.pending then filled = filled + 1 end end
	Is(#view.drawn, #view.result.entries, "every line of all levels laid out")
	Check(filled >= #view.drawn * 0.9, ("scrolling through fills the lines on screen (%d of %d)"):format(filled, #view.drawn))
	collectgarbage("collect")
	local kept = collectgarbage("count")
	GP.Forget()
	collectgarbage("collect")
	local caches = (kept - collectgarbage("count")) / 1024
	Scroll(bottom)
	-- New item names paint the lines on screen only.
	view:Draw(false)
	view:RepaintItems()
	local paintedOff = 0
	for _, row in ipairs(view.drawn) do
		if row.texts and not view:InView(row) then paintedOff = paintedOff + 1 end
	end
	Is(paintedOff, 0, "lines off screen are not painted")
	Scroll(bottom)
	local repaintTime = Best3(function() view:RepaintItems() end)
	local refreshTime = Best3(function() def.refresh(view, { settings = true }) end)
	local redrawTime = Best3(function() view:Draw(true) end)
	print(("frames, all %d lines: open (largest frame) %.0f ms, Show more %.0f ms, all shown %.0f ms, scroll steps median %.0f ms "
		.. "(largest %.0f), repaint for item names %.1f ms, refresh from the kept list %.0f ms, redraw %.0f ms; "
		.. "the page's own caches after scrolling through everything %.2f MB (heap growth while scrolling %.1f MB)")
		:format(#view.drawn, openMax, moreTime, expand, steps[math.ceil(#steps / 2)], steps[#steps], repaintTime, refreshTime,
			redrawTime, caches, (kept - memBefore) / 1024))
	Check(caches < 5, "the page's caches stay under 5 MB")
	Check(openMax < 100 and moreTime < 100 and repaintTime < 100 and refreshTime < 100 and redrawTime < 100
		and steps[math.ceil(#steps / 2)] < 50, "no frame of the page near a tenth of a second")
	local farmRepaint = Best3(function() view:RepaintFarm() end)
	print(("frames with sessions and Mob and Loot Info on every line: a saved session repaints in %.1f ms"):format(farmRepaint))
	Check(farmRepaint < 100, "a saved session repaints quickly")
	farmZones["Testzone 1400"] = nil
	for npc in pairs(LD.goldMobs) do mobStore[npc] = nil end
	G.OnFarm()
	saved.scope = nil
	LG:Close()
	World.RunTimers(3)
end

---------------------------------------------------------------------------
-- 22. Package 6: fishing. The switch (kept per character), the head (prices,
--     casts, your skill), lines, the tooltip, the areas under your skill,
--     sessions, combat, older loot data, frames; the mob view unchanged
---------------------------------------------------------------------------
do
	local AREAS = { [1] = "Dun Morogh", [8] = "Testzone 1400", [33] = "Schlingendorntal", [35] = "Beutebucht",
		[300] = "Nebelschilfstrand", [440] = "Tanaris", [1377] = "Silithus" }
	C_Map.GetAreaInfo = function(id) return AREAS[id] end
	local fishing = E.Fishing
	local fishingSkill = fishing.FishingSkill
	fishing.FishingSkill = function() return 140, 225, 10 end
	G.FishSkillMaybeChanged()
	local sessions = fishing:Sessions()
	wipe(sessions)
	G:Invalidate()
	GP.Forget()
	page.flow.scroll.GetHeight = function() return 100000 end
	local mobsBefore = Show() and page.result and #page.result.entries
	local rankFish = 0
	local realRankFish = G.RankFish
	G.RankFish = function(...) rankFish = rankFish + 1 return realRankFish(...) end
	-- The switch
	Check(page.mobsView.on and not page.fishView.on, "the switch: Mobs at first")
	wipe(texts)
	page.fishView:GetScript("OnClick")(page.fishView)
	World.RunTimers(30)
	Is(LG:UI().gold.view, "fish", "the switch is kept per character")
	Check(page.fishView.on and not page.mobsView.on, "the switch shows Fishing")
	Check(not page.level:IsShown() and not page.elite:IsShown() and page.disenchant:IsShown(), "the mob filters hide, disenchanting stays")
	local result = page.result
	Check(result and result.kind == "fish" and #result.entries > 30 and #result.below > 10,
		"the fishing list: areas you can fish and areas under your skill (" .. (result and #result.entries or 0) .. ", "
		.. (result and #result.below or 0) .. ")")
	Is(result and result.skill, 150, "the sums use your skill with the bonus")
	-- The head: the Fishing module off saves no sessions; on, the assumption and what it still needs
	local paceWidth = page.pace:GetWidth()
	local function Fits(what)
		local width = page.pace.text:GetStringWidth()
		Check(width <= paceWidth, ("%s fits its %d px (%d px in the harness)"):format(what, paceWidth, width))
	end
	Is(Plain(page.pace.text:GetText()), "Würfe: 300/h angenommen (Angeln ist aus)", "the casts line with the Fishing module off")
	Fits("the casts line, Fishing off")
	Check(Plain(page.paceLineTip or ""):find("Das Modul Angeln ist aus: Es speichert keine Sitzungen.", 1, true) ~= nil,
		"its tooltip says no sessions are saved")
	fishing.active = true
	G:Invalidate()
	Show()
	Is(Plain(page.pace.text:GetText()), "Würfe: 300/h angenommen (noch 2 Sitzungen)", "the casts line: the assumption, short")
	Fits("the casts line, the assumption")
	Check(Plain(page.paceLineTip or ""):find("mindestens 30 Würfen", 1, true) ~= nil, "the rest of the rule in its tooltip")
	Check(Find("Eure Fertigkeit: 150 (Bonus +10: Rute, Köder, Ausrüstung)"), "the skill line with its bonus")
	result = page.result
	Check(Plain(page.prices:GetText()):find("^Preise") ~= nil, "the price line as for the mobs")
	Check(Captions():find("Unter Eurer Fertigkeit", 1, true) ~= nil, "a section for the areas under your skill: " .. Captions())
	Check(Find("Angelgebiete der offenen Welt aus den Beutedaten, ohne Fischschwärme."), "the note at the end")
	-- Lines
	local function Row(area)
		for _, row in ipairs(page.drawn) do if row.area == area then return row end end
	end
	local booty = Row(35)
	Check(booty and booty.texts, "Booty Bay is drawn and painted")
	local bootyInfo = G:ExplainFish(35, GP.FishOptions())
	if booty and booty.texts then
		Is(Plain(booty.texts.title), "Beutebucht  Schlingendorntal", "a line: the area and its zone")
		Is(Plain(booty.texts.kill), "Fertigkeit 130 · 25 % · " .. Plain(E:FormatMoney(bootyInfo.perCatch)) .. "/Fang",
			"a line: the skill it needs, the chance, the worth per catch (Explain's)")
		Is(Plain(booty.texts.gph), "≈ " .. Plain(GP.PerHour(bootyInfo.gph)) .. "/h", "a line: gold per hour (Explain's)")
		Near(bootyInfo.gph, bootyInfo.perCatch * 0.25 * 300, "gold per hour = per catch x chance x casts")
		Check(Plain(booty.texts.parts) ~= "", "a line: the most valuable catches")
		Check(booty.mapID == nil, "Map: Stranglethorn is no World page zone here, so no map")
	end
	-- A negative need: any skill, with the plus in the formula
	local dun = Row(1)
	Check(dun and dun.texts and Plain(dun.texts.kill):find("^jede Fertigkeit · 100 %% · ") ~= nil,
		"a negative need: \"jede Fertigkeit\": " .. Plain(dun and dun.texts and dun.texts.kill))
	local dunTip = {}
	for _, line in ipairs(GP.FishTipLines(1)) do dunTip[#dunTip + 1] = Plain(line.left) end
	Check(Find("Erfolgschance 100 %: Fertigkeit 150 + 70 + 5 = 225 gegen einen Wurf von 1 bis 100", dunTip), "the formula with a plus")
	Check(Find("Dieses Gebiet braucht Fertigkeit -70: Hier fängt jede Fertigkeit.", dunTip), "the area's own value in the tooltip")
	-- Quest fish only: a section of its own; the Map button of a subzone shows its zone
	Check(Captions():find("Nichts Verkaufbares", 1, true) ~= nil, "a section for the areas with nothing to sell")
	local misty = Row(300)
	Check(misty and misty.texts and Plain(misty.texts.notes):find("nur Questfische", 1, true) ~= nil and misty.texts.gph == "",
		"quest fish only: the note, no gold per hour")
	-- (The World page's zones in this offline game are the stand-in map's "Testzone 1400" and "1401"; here the
	-- Swamp of Sorrows, 8, has that name.)
	Check(misty and misty.mapID == 1400, "Map: a subzone shows its zone (8, a World page zone by its name)")
	local opened
	local openMap = LG.OpenWorldMapAt
	LG.OpenWorldMapAt = function(_, id) opened = id end
	if misty then misty.map:GetScript("OnClick")(misty.map) end
	LG.OpenWorldMapAt = openMap
	Is(opened, 1400, "Map opens the world map on the zone")
	local tanaris = Row(440)
	Check(tanaris and tanaris.texts and Plain(tanaris.texts.notes):find("nötig 205, Ihr habt 150", 1, true) ~= nil
		and tanaris.texts.gph == "", "an area under your skill: the note, no gold per hour")
	-- The tooltip
	local log = E:GetGlobal("FishingLog")
	log.zones.Schlingendorntal = { catches = 9, spots = { Beutebucht = { catches = 7 } } }
	GP.Forget()
	local tip = {}
	for _, line in ipairs(GP.FishTipLines(35)) do tip[#tip + 1] = Plain(line.left) .. (line.right and ("  =>  " .. Plain(line.right)) or "") end
	Check(Find("Beutebucht – die Rechnung", tip), "the tooltip's title")
	Check(Find("pro Fang", tip), "the tooltip: worth per catch")
	Check(Find("Erfolgschance 25 %: Fertigkeit 150 − 130 + 5 = 25 gegen einen Wurf von 1 bis 100", tip), "the tooltip: the chance with the formula")
	Check(Find("Würfe pro Stunde: 300, eine Annahme (0 von 2 Sitzungen mit mindestens 30 Würfen)", tip), "the tooltip: casts and their source")
	Check(Find("pro Stunde: pro Fang × Erfolgschance × Würfe pro Stunde", tip), "the tooltip: gold per hour")
	Check(Find("Eure Fänge hier (Fanglog): 7", tip), "the tooltip: your catches there")
	Check(Find("Classic-Werte; WoW: Forever kann abweichen.", tip), "the tooltip: Classic values")
	local below = {}
	for _, line in ipairs(GP.FishTipLines(440)) do below[#below + 1] = Plain(line.left) end
	Check(Find("Erfolgschance 0: Eure Fertigkeit 150 liegt unter 205; darunter fangt Ihr nichts.", below), "the tooltip under your skill")
	-- An unsure price in the fishing tooltip (Raw Spotted Yellowtail, Booty Bay's main catch, with 2 days)
	prices[4603] = Price(5000, 2, 5000)
	G.PricesChanged()
	GP.Forget()
	local unsure = {}
	for _, line in ipairs(GP.FishTipLines(35)) do unsure[#unsure + 1] = Plain(line.left) end
	Check(Find("Unsicher: 1 Gegenstand hat erst 1-2 Tage Preise; er zählt höchstens die Hälfte eines Fangs.", unsure),
		"the tooltip: unsure prices")
	prices[4603] = nil
	G.PricesChanged()
	GP.Forget()
	-- Sessions: your own casts per hour from 2 sessions with 30 casts
	for _, s in ipairs({ { 60, 1200, 40 }, { 30, 600, 20 } }) do
		fishing.session = fishing:NewSession()
		fishing.session.casts, fishing.session.seconds, fishing.session.catches = s[1], s[2], s[3]
		fishing:SaveSession()
	end
	World.RunTimers(1)
	Refresh({ fish = true, gold = true })
	Is(Plain(page.pace.text:GetText()), "Würfe: 180/h aus Euren 2 Sitzungen", "the casts line from your sessions")
	Fits("the casts line from your sessions")
	Is(page.result and page.result.casts, 180, "the list uses your casts per hour")
	Check(Plain(page.paceLineTip or ""):find("Fangquote Eurer Sitzungen: 67 %", 1, true) ~= nil, "the casts tooltip: the catch rate as information")
	-- A session that leaves the casts per hour as they are ("fish" only): the casts line and its tooltip again
	fishing.session = fishing:NewSession()
	fishing.session.casts, fishing.session.seconds, fishing.session.catches = 10, 100, 0
	fishing:SaveSession()
	World.RunTimers(1)
	Refresh({ fish = true })
	Check(Plain(page.paceLineTip or ""):find("Fangquote Eurer Sitzungen: 60 %", 1, true) ~= nil, "a session repaints the casts tooltip")
	-- Combat: nothing worked out
	combat = true
	rankFish = 0
	Refresh({ gold = true })
	Check(page.combat and rankFish == 0 and Find("Im Kampf wird nichts berechnet"), "in combat nothing is worked out")
	Is(#GP.FishTipLines(35) > 0 and 1 or 0, 1, "(the tooltip's own guard is ShowFishTip's)")
	combat = false
	page:Compute("refresh")
	World.RunTimers(30)
	Check(not page.combat and page.result and page.result.kind == "fish", "after combat: the list")
	-- Frames: open the fishing view cold
	G:Invalidate()
	GP.Forget()
	local fishTime = Show()
	print(("fishing view: %d areas, %d under your skill, opened cold in %.1f ms"):format(#page.result.entries,
		#page.result.below, fishTime * 1000))
	Check(fishTime < 0.05, "the fishing view opens within 50 ms")
	-- A lure put on without a skill event: showing the fishing view compares the skill and tells the bus
	local fire, said = LG.Fire, false
	LG.Fire = function(self, message, ...)
		if message == "gold" then said = true end
		return fire(self, message, ...)
	end
	fishing.FishingSkill = function() return 140, 225, 35 end
	def.show(page)
	LG.Fire = fire
	World.RunTimers(30)
	Check(said and page.result.skill == 175, "showing the fishing view compares the skill (a lure without a skill event)")
	-- Without Fishing learned: nothing ranks, the head says so
	fishing.FishingSkill = function() return nil end
	G:Invalidate()
	Show()
	Check(Find("Eure Fertigkeit: Angeln nicht gelernt") and Find("Ihr habt Angeln nicht gelernt: Kein Gebiet rankt.")
		and page.result.noSkill and #page.drawn == 0, "without Fishing: the hint, no list")
	fishing.FishingSkill = function() return 140, 225, 10 end
	-- Older loot data without the fishing areas
	local goldFish = LD.goldFish
	LD.goldFish = nil
	G:Invalidate()
	Show()
	Check(Find("Angeln braucht EldoUI_LootData con-5 oder neuer"), "older loot data: the note")
	LD.goldFish = goldFish
	G:Invalidate()
	-- Back to the mobs: the same list as before
	page.mobsView:GetScript("OnClick")(page.mobsView)
	World.RunTimers(30)
	Is(LG:UI().gold.view, "mobs", "back to the mobs: kept")
	Check(page.result and page.result.kind == nil and #page.result.entries == mobsBefore, "the mob view is as before")
	G.RankFish = realRankFish
	fishing.FishingSkill = fishingSkill
	fishing.active = false
	wipe(sessions)
	log.zones.Schlingendorntal = nil
end

---------------------------------------------------------------------------
-- 23. Mining: the third view. The switch, the head (speed, lap length, the
--     veins line), the loops from a stand-in GatherMate2 across two zones,
--     a line and its tooltip, Start and Stop (the arrow, the line above the
--     list), Map, the filters kept, without GatherMate2, without Mining,
--     older loot data; the mob view unchanged
---------------------------------------------------------------------------
do
	local M = LG.Mining
	-- Two zones of 4000 x 4000 yards side by side on continent 1 (1500 west of 1501).
	local ZONES = { [1500] = 0, [1501] = -4000 }
	C_Map.GetWorldPosFromMapPos = function(mapID, vector)
		local west = ZONES[mapID]
		if not west then return nil end
		local north, westPos = 4000 - vector.y * 4000, west - vector.x * 4000
		return 1, { GetXY = function() return north, westPos end }
	end
	-- Mining 280.
	local professions, professionInfo = GetProfessions, GetProfessionInfo
	local hasMining = true
	GetProfessions = function() if hasMining then return 1 end end
	GetProfessionInfo = function() return "Bergbau", 0, 280, 300, 0, 0, 186, 0 end
	-- GatherMate2: Rich Thorium on both sides of the border, Small Thorium far away.
	local nodes = { [1500] = {}, [1501] = {} }
	local function Node(zone, x, y, id)
		nodes[zone][math.floor(x * 10000 + 0.5) * 1000000 + math.floor(y * 10000 + 0.5) * 100] = id
	end
	local function Ring(zone, cx, cy, n, r, id)
		for i = 1, n do Node(zone, cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n), id) end
	end
	Ring(1500, 0.9, 0.5, 8, 0.05, 215)
	Ring(1501, 0.08, 0.5, 8, 0.05, 215)
	Ring(1500, 0.2, 0.2, 10, 0.08, 214)
	local gatherMate = { gmdbs = { Mining = { __gm2_base_storage = nodes } } }
	function gatherMate:GetNodesForZone(zone, nodeType) return pairs(nodeType == "Mining" and nodes[zone] or {}) end
	GatherMate2 = gatherMate
	local opened
	local openWorldMapAt = LG.OpenWorldMapAt
	LG.OpenWorldMapAt = function(_, mapID) opened = mapID return true end
	local function Plan()
		for _ = 1, 100000 do
			if M:Status() == "idle" then break end
			M.Step()
		end
		World.RunTimers(30)
	end
	M:Invalidate()
	G:Invalidate()
	GP.Forget()
	World.RunTimers(30)
	page.flow.scroll.GetHeight = function() return 100000 end
	local mobsBefore = Show() and page.result and #page.result.entries
	-- The switch
	wipe(texts)
	page.mineView:GetScript("OnClick")(page.mineView)
	World.RunTimers(30)
	Is(LG:UI().gold.view, "mine", "the switch is kept per character")
	Check(page.mineView.on and not page.mobsView.on and not page.fishView.on, "the switch shows Mining")
	Check(not page.level:IsShown() and not page.elite:IsShown() and not page.disenchant:IsShown()
		and not page.paceToggle:IsShown(), "the mob filters and disenchanting hide")
	Check(page.mineSpeed:IsShown() and page.mineLength:IsShown(), "speed and lap length show")
	Is(Plain(page.mineSpeed.text:GetText()), "Reittier (60 %)", "level 42: the 60 % mount")
	Is(Plain(page.mineLength.text:GetText()), "Runde 6–10 Min.", "a medium lap by default")
	Check(page.computing and Find("Die Routen werden geplant"), "planning: the progress line")
	Plan()
	local result = page.result
	Check(result and result.kind == "mine" and #result.entries >= 1, "the loops (" .. (result and #result.entries or 0) .. ")")
	Is(result and result.skill, 275, "your mining skill 280, planned for Rich Thorium's 275")
	Is(result and result.liveSkill, 280, "... and the live one")
	Is(Plain(page.pace.text:GetText()), "Vorkommen: 26 aus GatherMate2 · 0 eigene", "the veins line")
	Check(Find("Eure Fertigkeit: 280") ~= nil, "the skill line")
	local row = page.drawn[1]
	Check(row and row.texts and row.texts.title:find("Testzone 1500", 1, true) and row.texts.title:find("+ Testzone 1501", 1, true),
		"the best loop crosses into the next zone: " .. Plain(row and row.texts and row.texts.title or "?"))
	Check(row and row.texts.kill:find("/Runde · %d+ Stationen · [%d,]+ Vorkommen") ~= nil, "the line: lap, stops, veins: " .. Plain(row and row.texts.kill or "?"))
	Check(row and Plain(row.texts.gph):find("^≈ .+/h$") ~= nil, "the line: gold per hour")
	Check(row and Plain(row.texts.parts):find("Thorium") ~= nil, "the line: the veins of a lap: " .. Plain(row and row.texts.parts or "?"))
	Is(Plain(row and row.start:GetText()), "Start", "the Start button")
	local tip = {}
	for _, line in ipairs(LG.GoldMine.TipLines(row.entry, result)) do tip[#tip + 1] = Plain(line.left) .. (line.right and ("  =>  " .. Plain(line.right)) or "") end
	local tipText = table.concat(tip, "\n")
	Check(tipText:find("– die Rechnung", 1, true) and tipText:find("pro Runde", 1, true) and tipText:find("Rundweg", 1, true)
		and tipText:find("Zonen nach Gold", 1, true) and tipText:find("Classic-Werte", 1, true), "the tooltip:\n" .. tipText)
	Check(tipText:find("Geplant für Fertigkeit 275, die höchste Anforderung eines Vorkommens bei Eurer 280", 1, true) ~= nil,
		"the tooltip: the skill planned for and yours")
	-- Start: the arrow, the line above the list
	local W = E.Waypoints
	-- (the list draws again: its lines are taken from the pool anew)
	local best = row.entry
	row.start:GetScript("OnClick")(row.start)
	World.RunTimers(30)
	Check(M:Active() == best, "Start follows the loop")
	local _, index = M:Active()
	Check(Find("Aktiv: Testzone 1500") ~= nil, "the line above the list names the loop")
	Check(Find(("Bergbau %d/%d: "):format(index or 0, #best.stops)) ~= nil, "... and the next stop")
	local arrowUid = W and W.active and W.arrowUid
	if W and W.active then
		local point = arrowUid and W:Get(arrowUid)
		Check(point and tostring(point.title or ""):find("^Bergbau ") ~= nil and point.persistent == false and point.quiet,
			"the arrow points at the stop: a quiet waypoint, not saved")
	else
		Check(Find("Das Modul Wegpunkte ist aus") ~= nil, "the Waypoints module off: the note")
	end
	local again = page.drawn[1]
	Check(again and again.entry == best, "the followed loop is still first")
	Is(Plain(again and again.start:GetText()), "Stopp", "the followed loop's button stops it")
	Check(again and Plain(again.texts.notes):find("aktiv", 1, true) ~= nil, "... and its note says so")
	wipe(texts)
	again.start:GetScript("OnClick")(again.start)
	World.RunTimers(30)
	Is(M:Active(), nil, "Stop ends it")
	Check(not arrowUid or W:Get(arrowUid) == nil, "... and takes its waypoint away")
	Check(not Find("Aktiv: "), "the line above the list goes")
	-- Map: shown on the maps, the world map at its zone
	wipe(texts)
	local first = page.drawn[1]
	local shown = first.entry
	first.map:GetScript("OnClick")(first.map)
	World.RunTimers(30)
	Check(M:Shown() == shown and M:Active() == nil, "Map shows the loop without following it")
	Is(opened, 1500, "... and opens the world map at its zone")
	Check(Find("Auf den Karten: Testzone 1500") ~= nil, "the line above the list: on the maps")
	M:Preview(nil)
	World.RunTimers(30)
	-- Following one loop and showing another: the line to hide it; Map on the followed one shows it again
	local other = page.drawn[2]
	if other then
		M:Start(shown)
		World.RunTimers(30)
		wipe(texts)
		local otherRow = page.drawn[2]
		local otherEntry = otherRow.entry   -- (the rows are taken anew when the list draws again)
		otherRow.map:GetScript("OnClick")(otherRow.map)
		World.RunTimers(30)
		Check(M:Shown() == otherEntry and M.Same(M:Active(), shown), "following one, Map on another: that one on the maps")
		Check(Find("Aktiv: ") ~= nil and Find("Auf den Karten: ") ~= nil, "... both lines above the list (Hide for the other)")
		local followedRow
		for _, row in ipairs(page.drawn) do if M.Same(row.entry, shown) then followedRow = row end end
		followedRow.map:GetScript("OnClick")(followedRow.map)
		World.RunTimers(30)
		Check(M.Same(M:Shown(), shown), "Map on the followed loop: it is on the maps again")
		M:Stop()
		World.RunTimers(30)
	end
	-- The filters: kept, a new plan
	page:SetFilter("mineSpeed", "foot")
	World.RunTimers(30)
	Plan()
	Is(LG:UI().gold.mineSpeed, "foot", "the speed is kept per character")
	Is(Plain(page.mineSpeed.text:GetText()), "Zu Fuß", "the speed's label")
	Check(page.result and page.result.speed == "foot" and page.result ~= result, "on foot: a new plan")
	page:SetFilter("mineSpeed", nil)
	World.RunTimers(30)
	Plan()
	-- A new vein in GatherMate2 (its message): it waits for more, or for the page shown next
	local before = page.result
	Node(1500, 0.5, 0.5, 215)
	M.VeinsChanged(false, 1500, 1)
	World.RunTimers(30)
	Plan()
	Is(page.result, before, "a new vein in GatherMate2: the list stays")
	Show()
	Plan()
	Check(page.result and page.result ~= before and page.result.sources.gatherMate == 27, "... the page shown: planned with it")
	-- An import into GatherMate2: planned again at once
	before = page.result
	Node(1500, 0.52, 0.5, 215)
	M.VeinsChanged(true)
	World.RunTimers(30)
	Plan()
	Check(page.result and page.result ~= before and page.result.sources.gatherMate == 28, "an import: planned again")
	-- Without GatherMate2
	GatherMate2 = nil
	M:Invalidate()
	World.RunTimers(30)
	Plan()
	Check(Find("GatherMate2 ist nicht geladen") ~= nil and Find("Keine Route") ~= nil, "without GatherMate2: the note, no route")
	Is(Plain(page.pace.text:GetText()), "Vorkommen: GatherMate2 nicht geladen · 0 eigene", "... and the veins line")
	GatherMate2 = gatherMate
	-- Without Mining
	hasMining = false
	Show()
	Plan()
	Check(page.result and page.result.noSkill and Find("Ihr habt Bergbau nicht gelernt") ~= nil, "without Mining: the hint")
	hasMining = true
	-- Older loot data without the veins
	local goldMine = LD.goldMine
	LD.goldMine = nil
	Show()
	Check(Find("Bergbau braucht EldoUI_LootData con-8") ~= nil, "older loot data: the hint")
	LD.goldMine = goldMine
	G:Invalidate()
	-- Back to the mobs
	page.mobsView:GetScript("OnClick")(page.mobsView)
	World.RunTimers(30)
	Is(LG:UI().gold.view, "mobs", "back to the mobs: kept")
	Check(page.result and page.result.kind == nil and #page.result.entries == mobsBefore, "the mob view is as before")
	Check(page.disenchant:IsShown() and not page.mineSpeed:IsShown(), "the mob filters again")
	GatherMate2 = nil
	GetProfessions, GetProfessionInfo = professions, professionInfo
	LG.OpenWorldMapAt = openWorldMapAt
	C_Map.GetWorldPosFromMapPos = nil
end

Is(#World.errors, 0, "no Lua errors in the offline game")
for i = 1, math.min(#World.errors, 5) do print("  error: " .. World.errors[i].message) end

print(("gold page: %d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
