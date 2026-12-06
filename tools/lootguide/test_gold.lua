-- Offline test for the gold farm guide's sums (EldoUI/Modules/LootGuide/
-- Gold.lua, package 2 of tools/goldguide/BAUPLAN.md). Run from the
-- repository root:
--   lua5.1 tools/lootguide/test_gold.lua
-- The module runs in a small stand-in of the game (no harness): a stand-in
-- loot data file and price database for the rules, then the real
-- EldoUI_LootData/Gold.lua for the time it takes and for the comparison with
-- the prototype of the plan (tools/goldguide/BAUPLAN.md, section 5).
-- Checked: vendor, auction, grey and bound items; the house cut; "unsure"
-- with its cap; no scan; the lump factor (lower quartile, at least
-- FACTOR_ITEMS items, never below 1); disenchanting (an item bound on pickup
-- only for an enchanter on hand, the skill, the better of auction and
-- disenchant); kills per hour and their limits; Horde and Alliance, elites,
-- the level filter, the groups; dropping the sums on new prices, another
-- market, another level; ranking a chunk per frame and not in combat; the
-- time for every mob; the prototype's top 15 without and with (invented)
-- auction prices.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/lootguide/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end
local function Near(got, want, what, tolerance)
	tolerance = tolerance or 1e-6
	local ok = type(got) == "number" and math.abs(got - want) <= tolerance * math.max(1, math.abs(want))
	Check(ok, ("%s (got %s, want %s)"):format(what, tostring(got), tostring(want)))
end
local function Is(got, want, what)
	Check(got == want, ("%s (got %s, want %s)"):format(what, tostring(got), tostring(want)))
end

---------------------------------------------------------------------------
-- The stand-in game
---------------------------------------------------------------------------
local timers, combat, clock = {}, false, 1000000
C_Timer = { After = function(delay, fn) timers[#timers + 1] = { at = clock + delay, fn = fn } end }
function InCombatLockdown() return combat end
function UnitLevel() return 42 end
function UnitFactionGroup() return "Horde" end
function time() return clock end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function geterrorhandler() return function(err) error(err) end end
-- Run the timers due in `seconds` (one pass per "frame").
local function Run(seconds, frames)
	local stop = clock + (seconds or 0)
	for _ = 1, frames or 1000 do
		local due
		for i, t in ipairs(timers) do
			if t.at <= stop and (not due or t.at < timers[due].at) then due = i end
		end
		if not due then break end
		local t = table.remove(timers, due)
		if t.at > clock then clock = t.at end
		t.fn()
	end
	if clock < stop then clock = stop end
end

local LD
local listeners, events = {}, {}
local LG = {}
function LG:DataStatus() return LD and "loaded" or "pending", nil, LD end
function LG:Player() return { level = 42 } end
function LG:Listen(event, key, fn) events[event] = fn end
function LG:On(key, fn) listeners[key] = fn end
local skills = {}
local characterUpdated   -- the Characters store's "Updated" callback the module registers
local E = { LootGuide = LG, modules = {}, charKey = "Me - Realm",
	L = setmetatable({}, { __index = function(_, key) return key end }),
	PlainCall = function(fn, ...) return fn(...) end,
	Characters = { RegisterCallback = function(_, event, fn) if event == "Updated" then characterUpdated = fn end end } }

local G
local function Load()
	G = nil
	assert(loadfile(ROOT .. "EldoUI/Modules/LootGuide/Gold.lua"))("EldoUI", E)
	G = LG.Gold
	function G:EnchantingSkills() return skills end
end

-- A price database: prices[id] = { usual, last, days, at }.
local prices, market, cut = {}, "Realm - Horde", nil
local DE_RESULTS = {}   -- "<quality>:<level>:<w|a>" -> results
local source = {
	info = function(id) return prices[id] end,
	any = function() return next(prices) ~= nil end,
	cut = function() return cut end,
	market = function() return market end,
	lastScan = function() return next(prices) and { at = 999000, items = 1234 } or nil end,
	disenchant = function(q, level, isWeapon) return DE_RESULTS[q .. ":" .. level .. ":" .. (isWeapon and "w" or "a")] end,
	now = function() return clock end,
}
-- A price record: from 3 days on the median of the daily lows (usual) is not the last price (here twice it), so a
-- sum that took the last price would show.
local function Price(usual, days, last)
	return { usual = days >= 3 and usual or nil, last = last or (days >= 3 and usual * 2 or usual), days = days,
		at = clock - 3600 }
end

---------------------------------------------------------------------------
-- The stand-in loot data
---------------------------------------------------------------------------
--   items: 1 white trade good (sell 100), 2 grey (sell 50), 3 bound on pickup
--   (white, sell 200), 4 a green armor (level 42, sell 300), 5 bound green
--   armor (level 42, sell 300), 6 a white item without a price (sell 10),
--   7 a blue weapon (level 40, sell 1000), 8 a white item with 2 days of
--   prices, 9 the disenchant material, 20..39 green items for the factor.
local function Fixture()
	EldoUI_LootData = nil
	LD = { goldFormat = 1, instances = { dm = { map = 36 } } }
	LD.goldMobs = {
		-- a camp of 10 at level 42, 300 s: coins 100, 1 of item 1 and 0.5 of item 2 per kill
		[1] = "42:42:0|100|0:0:0:10:300:20|hh|1:1,2:.5",
		[2] = "42:42:0|0|0:0:0:10:300:20|hh|3:1,4:1,5:1,6:1",      -- bound, green, bound green, no price
		[3] = "42:42:0|0|0:0:0:10:300:20|hh|q2a45:1:300,q2A45:1:300,q0o0:1:7",   -- lumps
		[4] = "42:42:0|0|0:0:0:4:600:20|hf|1:1",                    -- hostile to the Horde, friendly to the Alliance
		[5] = "42:42:1|0|0:0:0:10:300:20|hh|1:1",                   -- elite
		[6] = "50:50:0|0|0:0:0:10:300:20|hh|1:1",                   -- level 50
		[7] = "38:38:0|0|0:0:0:10:300:20|hh|1:1",                   -- level 38: the lowest the default shows
		[8] = "42:42:0|0|36:0:0:10:300:20|hh|1:1",                  -- in an instance
		[9] = "42:42:0|0|0:0:0:3:300:20|hh|1:1",                    -- a camp of 3
		[10] = "42:42:0|10|0:0:0:10:300:20|hh|8:1,r100:2",          -- unsure item, a reference rolled twice
		[11] = "42:42:0|0|0:0:0:10:300:20|hh|7:1",                  -- a blue weapon
		[12] = "42:42:0|0|0:0:0:10:300:20|nh|1:1",                  -- neutral to the Horde
		[13] = "42:42:0|0|0:0:0:10:300:20|hh|8:1",                  -- only an item that may be unsure
		[14] = "42:42:0|0|0:0:0:1:300:0|hh|1:1",                    -- a camp of one spawn
		[15] = "42:42:0|0|0:0:0:10:300:20|hh|1:.01,q2a45:1:300",     -- the lump is nearly all of the kill
		[16] = "42:42:0|0|0:0:0:10:300:20|hh|50:1",                 -- an item Forever made grey
	}
	LD.goldRefs = { [100] = "1:.25,q2a45:.1:30" }
	LD.goldItems = {
		[1] = "100:1:30:o:0", [2] = "50:0:30:o:0", [3] = "200:1:30:o:1", [4] = "300:2:42:a:0", [5] = "300:2:42:a:1",
		[6] = "10:1:30:o:0", [7] = "1000:3:40:w:0", [8] = "100:1:30:o:0", [9] = "1:1:1:o:0",
	}
	for id = 20, 39 do LD.goldItems[id] = "100:2:30:a:0" end
	for id = 40, 49 do LD.goldItems[id] = "100:2:30:a:1" end   -- bound green items: never in a factor
	LD.goldItems[50] = "100:1:30:o:0"
	E.ForeverGold = { items = { [50] = "120:0:0" }, disenchant = { { 4, 2, 41, 45, 0 }, { 2, 3, 36, 40, 0 } } }
	wipe(prices)
	wipe(skills)
	market, cut = "Realm - Horde", nil
	combat = false
	Load()
	G:SetPriceSource(source)
	LG:OnEnableGold()
end

local function Entry(result, npc)
	for _, entry in ipairs(result and result.entries or {}) do
		if entry.npc == npc then return entry end
	end
end
local function Part(explained, id)
	for _, part in ipairs(explained.parts) do
		if part.id == id or part.key == id then return part end
	end
end
local ALL = { allLevels = true, minCamp = 1 }

---------------------------------------------------------------------------
-- No scan: vendor prices only
---------------------------------------------------------------------------
Fixture()
Is(G:ScanState().state, "none", "no prices: scan state none")
local r = G:RankNow(ALL)
Check(r and r.noScan, "no prices: the result says so (the hint)")
Check(G:SourceText("noScan"):find("No auction scan yet") ~= nil, "the hint's words")
Near(Entry(r, 1).perKill, 100 + 1 * 100 + 0.5 * 50, "no scan: coins + vendor prices")
Is(Part(G:Explain(1, ALL), 1).source, "vendor", "no scan: the source is the vendor (no auction price)")
Near(Entry(r, 3).perKill, 300 + 300 + 7, "no scan: lumps at vendor value (factor 1)")

---------------------------------------------------------------------------
-- Auction, the house cut, the vendor floor, grey and bound
---------------------------------------------------------------------------
Fixture()
prices[1] = Price(1000, 5)
prices[2] = Price(9999, 5)        -- grey: the vendor price anyway
prices[3] = Price(9999, 5)        -- bound on pickup: the vendor price anyway
prices[4] = Price(200, 5)         -- below the vendor price after the cut: the vendor price
prices[9] = Price(1, 5)
r = G:RankNow(ALL)
Is(G:ScanState().state, "prices", "prices: scan state")
Is(G:ScanState().at, 999000, "prices: the time of the last full scan")
local p = Part(G:Explain(1, ALL), 1)
Near(p.value, 950, "auction: the usual price less the 5 % cut")
Is(p.source, "usual", "auction: source usual (median of 14 days)")
Near(Part(G:Explain(1, ALL), 2).value, 50, "grey: the vendor price, whatever the auction says")
prices[50] = Price(9999, 5)
G.PricesChanged()
local forever50 = Part(G:Explain(16, ALL), 50)
Check(forever50.value == 120 and forever50.source == "grey", "WoW: Forever's sell price and quality win (grey there: vendor price)")
Is(Part(G:Explain(1, ALL), 2).source, "grey", "grey: its source")
local e2 = G:Explain(2, ALL)
Near(Part(e2, 3).value, 200, "bound on pickup: the vendor price")
Is(Part(e2, 3).source, "bound", "bound: its source")
Near(Part(e2, 4).value, 300, "never below the vendor price (200 x 0.95 < 300)")
Is(Part(e2, 6).source, "vendor", "an item without a price: vendor price")
Is(e2.noPrice, 1, "the count of single items without an auction price (Explain)")
cut = 0.15
G.PricesChanged()
Near(Part(G:Explain(1, ALL), 1).value, 850, "the neutral house's 15 % cut")
cut = nil
G.PricesChanged()
Near(Part(G:Explain(1, ALL, nil), 1).value, 950, "no cut known: the faction house's 5 %")
Near(Part(G:Explain(1, { allLevels = true, minCamp = 1, cut = 0 }), 1).value, 1000, "opts.cut")

---------------------------------------------------------------------------
-- Unsure: 1-2 days of prices, at most half of a kill's worth
---------------------------------------------------------------------------
prices[8] = Price(5000, 2, 5000)  -- last price only
local e10 = G:Explain(10, ALL)
p = Part(e10, 8)
Is(p.source, "unsure", "1-2 days: unsure")
Is(p.days, 2, "unsure: the days")
Is(G:SourceText("unsure"), "auction, unsure", "the words for unsure")
-- the rest: coins 10 + the reference twice (0.25 x 950 + a lump of 30 copper x factor 1) = 10 + 2 x 267.5 = 545
Near(e10.perKill, 545 * 2, "unsure: capped to the rest of the kill (half of the total)")
Near(Entry(G:RankNow(ALL), 10).perKill, 545 * 2, "unsure: the ranking caps it the same way")
Is(Entry(G:RankNow(ALL), 10).unsure, 1, "unsure: the ranking counts it")
Check(p.capped, "unsure: the part says it is capped")
prices[8] = Price(150, 1, 150)
G.PricesChanged()
Near(Part(G:Explain(10, ALL), 8).total, 150 * 0.95, "unsure under the cap: as it is")
prices[8] = Price(5000, 3, 5000)
G.PricesChanged()
Near(Part(G:Explain(10, ALL), 8).total, 4750, "3 days: the usual price, no cap")
prices[8] = Price(5000, 2, 5000)
G.PricesChanged()
Near(G:Explain(13, ALL).perKill, 100, "unsure with nothing else in the kill: capped, but not below the vendor price")
Near(Entry(G:RankNow(ALL), 13).perKill, 100, "unsure: the ranking keeps the vendor price too")
local e15 = G:Explain(15, ALL)
Check(e15.share > 0.9 and Entry(G:RankNow(ALL), 15).oneItem, "a lump that is nearly all of the kill: share and oneItem agree")

---------------------------------------------------------------------------
-- The lump factor: the lower quartile of net auction / vendor, at least 10 items, never below 1
---------------------------------------------------------------------------
Fixture()
-- 12 green items: net/vendor ratios 1.5, 2, 2.5, ..., 7 (vendor 100, cut 5 %)
for i = 0, 11 do prices[20 + i] = Price((1.5 + i * 0.5) * 100 / 0.95, 5) end
local e3 = G:Explain(3, ALL)
local lump = Part(e3, "q2a45")
-- lower quartile of 12 sorted values: position 1 + 11 x 0.25 = 3.75 -> 2.5 + 0.75 x 0.5 = 2.875 (the median is 4.25)
Near(lump.factor, 2.875, "factor: the lower quartile, not the median", 1e-9)
for id = 40, 49 do prices[id] = Price(1, 5) end
G.PricesChanged()
lump = Part(G:Explain(3, ALL), "q2a45")
Near(lump.factor, 2.875, "factor: bound items (even with a price) do not count", 1e-9)
Is(lump.factorItems, 12, "factor: how many items of the scan made it")
Near(lump.total, 300 * 2.875, "lump: vendor value x factor")
Near(Part(e3, "q2A45").total, 300, "a bound lump: vendor value")
Near(Part(e3, "q0o0").total, 7, "a grey lump: vendor value")
for i = 10, 11 do prices[20 + i] = nil end
G.PricesChanged()
-- 10 items (1.5 ... 6): position 1 + 9 x 0.25 = 3.25 -> 2.5 + 0.25 x 0.5 = 2.625
Near(Part(G:Explain(3, ALL), "q2a45").factor, 2.625, "factor: 10 items are enough", 1e-9)
prices[29] = nil
G.PricesChanged()
Near(Part(G:Explain(3, ALL), "q2a45").factor, 1, "factor: 9 items are too few: 1")
for i = 0, 11 do prices[20 + i] = Price(50, 5) end
G.PricesChanged()
Near(Part(G:Explain(3, ALL), "q2a45").factor, 1, "factor: never below 1")
Near(Part(G:Explain(3, { allLevels = true, minCamp = 1, factors = { [2] = 3 } }), "q2a45").factor, 3,
	"opts.factors: a fixed factor for tests")

---------------------------------------------------------------------------
-- Disenchanting
---------------------------------------------------------------------------
Fixture()
prices[9] = Price(1000, 5)                                    -- the material: 950 net
DE_RESULTS["2:42:a"] = { { 9, 1, 2 } }                        -- 2 of material 9: 1900 per item
DE_RESULTS["2:45:a"] = { { 9, 1, 1 } }                        -- 950 per copy in the lumps
DE_RESULTS["3:40:w"] = { { 9, 1, 2 } }
e2 = G:Explain(2, ALL)
Near(Part(e2, 4).value, 300, "disenchant: no enchanter, no disenchant value")
skills.best = 300
G.PricesChanged()
e2 = G:Explain(2, ALL)
Near(Part(e2, 4).value, 1900, "disenchant: an enchanter on this realm: the better of vendor/auction and disenchant")
Is(Part(e2, 4).source, "disenchant", "disenchant: its source")
Near(Part(e2, 5).value, 300, "disenchant: bound on pickup, the enchanter is a twink: vendor price")
e3 = G:Explain(3, ALL)
Near(Part(e3, "q2a45").total, 950, "disenchant: a lump's copies")
Near(Part(e3, "q2A45").total, 300, "disenchant: a bound lump, the twink can't have it")
skills.mine = 300
G.PricesChanged()
Near(Part(G:Explain(2, ALL), 5).value, 1900, "disenchant: bound on pickup, you are the enchanter: it counts")
Near(Part(G:Explain(3, ALL), "q2A45").total, 950, "disenchant: a bound lump for the enchanter on hand")
prices[4] = Price(5000, 5)
G.PricesChanged()
Near(Part(G:Explain(2, ALL), 4).value, 4750, "disenchant: the auction is better: auction")
Is(Part(G:Explain(2, ALL), 4).source, "usual", "disenchant: ... with its source")
prices[4] = nil
E.ForeverGold.disenchant = { { 4, 2, 41, 45, 150 }, { 2, 3, 36, 40, 0 } }
skills.best, skills.mine = 100, nil
G.PricesChanged()
Near(Part(G:Explain(2, ALL), 4).value, 300, "disenchant: the skill is too low for the band: no")
skills.best = 150
G.PricesChanged()
Near(Part(G:Explain(2, ALL), 4).value, 1900, "disenchant: skill enough")
Near(Part(G:Explain(11, ALL), 7).value, 1900, "disenchant: a blue weapon in its band")
E.ForeverGold.disenchant = { { 4, 2, 46, 50, 0 } }
G.PricesChanged()
Near(Part(G:Explain(2, ALL), 4).value, 300, "disenchant: no Forever band for the item level: no")
Near(Part(G:Explain(2, { allLevels = true, minCamp = 1, disenchant = false }), 4).value, 300,
	"disenchant: switched off")
E.ForeverGold.disenchant = { { 4, 2, 41, 45, 0 }, { 2, 3, 36, 40, 0 } }
prices[9] = Price(1000, 2, 1000)                              -- the material with only 2 days of prices
G.PricesChanged()
local e2u = G:Explain(2, ALL)
Near(Part(e2u, 4).value, 300, "disenchant: a material price of 1-2 days counts nothing")
Check(e2u.deUnsure and G:ScanState().deUnsure, "disenchant: Explain and ScanState say so")
Is(G:SourceText("deDays"), "Disenchant value from 3 days of prices", "the words for it")
prices[9] = Price(1000, 3, 9999)
G.PricesChanged()
Near(Part(G:Explain(2, ALL), 4).value, 1900, "disenchant: from 3 days the usual price of the material")
skills.best = 100
Check(Part(G:Explain(2, ALL), 4).value == 1900, "skills are part of the sums' key")
skills.best = nil
Near(Part(G:Explain(2, ALL), 4).value, 300, "a lost skill is seen without any event (the key)")

---------------------------------------------------------------------------
-- Kills per hour and their limits
---------------------------------------------------------------------------
Fixture()
local k = G.KillsPerHour({ level = 42, rank = 0, spawns = 10, respawn = 300, walk = 20 }, 42)
-- fight 20, cycle 20 x 1.25 + 5 + 20 / 7 = 32.857; tempo 109.6; cap 10 x 3600 / 300 = 120
Near(k.cycle, 25 + 5 + 20 / 7, "cycle: fight x 1.25 + 5 s looting + walk / 7 yards/s")
Near(k.kph, 3600 / k.cycle, "kills per hour: the tempo when the respawn keeps up")
Is(k.limit, "tempo", "the limit: tempo")
k = G.KillsPerHour({ level = 42, rank = 0, spawns = 4, respawn = 600, walk = 20 }, 42)
Near(k.kph, 4 * 3600 / 600, "kills per hour: the respawn caps a small camp (4 x 3600 / 600 = 24)")
Is(k.limit, "respawn", "the limit: respawn")
k = G.KillsPerHour({ level = 45, rank = 1, spawns = 10, respawn = 300, walk = 5 }, 42)
Near(k.fight, 20 * 1.24 * 3, "fight: 8 % a level above you, elites x 3")
Near(k.cycle, k.fight * 1.25 + 5 + 10 / 7, "walk: at least 10 yards")
k = G.KillsPerHour({ level = 20, rank = 0, spawns = 10, respawn = 300, walk = 20 }, 42)
Near(k.fight, 10, "fight: never below half")
k = G.KillsPerHour({ level = 42, rank = 0, spawns = 1, respawn = 300, walk = 0 }, 42)
Near(k.walk, 120, "a camp of one spawn: 120 yards between kills (SOLO_WALK)")
Near(k.tempo, 3600 / (25 + 5 + 120 / 7), "... in the cycle")

---------------------------------------------------------------------------
-- Filters and groups
---------------------------------------------------------------------------
Fixture()
r = G:RankNow({ minCamp = 4 })
Check(Entry(r, 1) and Entry(r, 7) and not Entry(r, 6), "level: 38 to 45 at level 42 (38 in, 50 out)")
Check(not Entry(r, 5), "elite: off by default")
Check(Entry(G:RankNow({ elite = true }), 5) ~= nil, "elite: on")
Check(Entry(G:RankNow({ allLevels = true }), 6) ~= nil, "all levels")
Check(Entry(r, 4) and Entry(r, 12), "Horde: a mob hostile or neutral to the Horde")
r = G:RankNow({ side = "Alliance" })
Check(not Entry(r, 4) and Entry(r, 1) and Entry(r, 12), "Alliance: not a mob friendly to it; hostile ones yes")
Check(not Entry(G:RankNow({}), 8) and Entry(G:RankNow({ where = "instance" }), 8) ~= nil,
	"open world or instance (LD.instances' maps)")
Check(not Entry(G:RankNow({}), 9), "a camp of 3 does not rank")
Check(Entry(G:RankNow({ minCamp = 3 }), 9) ~= nil, "minCamp")
prices[1] = Price(1000, 5)
r = G:RankNow({ allLevels = true })
Is(r.entries[1].group, "top", "groups: the best is top")
local groups = {}
for _, entry in ipairs(r.entries) do
	local share = entry.gph / r.entries[1].gph
	local want = share >= 0.85 and "top" or share >= 0.65 and "good" or nil
	if entry.group ~= want then groups.bad = entry.npc end
	groups[entry.group or "rest"] = (groups[entry.group or "rest"] or 0) + 1
end
Is(groups.bad, nil, "groups: top up to 15 % below the best, good up to 35 %")
Check((groups.top or 0) > 0 and (groups.rest or 0) > 0, "groups: some in top and some in none")
Is(G:SourceText("top"), "Top spots", "the words for a group")
for i = 2, #r.entries do
	if r.entries[i].gph > r.entries[i - 1].gph then groups.order = i end
end
Is(groups.order, nil, "sorted by gold per hour")

---------------------------------------------------------------------------
-- Dropping the sums
---------------------------------------------------------------------------
Fixture()
prices[1] = Price(1000, 5)
local before = G:RankNow({})
Check(G:RankNow({}) == before, "the same options: the kept result")
prices[1] = Price(2000, 5)
G.OnPrice()
Check(G:RankNow({}) == before, "new prices are gathered for a few seconds")
Run(5)
local after = G:RankNow({})
Check(after ~= before and Entry(after, 1).perKill > Entry(before, 1).perKill, "new prices: new sums (price listener)")
market = "Realm - Alliance"
local other = G:RankNow({})
Check(other ~= after, "another realm or faction: new sums")
market = "Realm - Horde"
local lvl43 = G:RankNow({ level = 43 })
Check(lvl43 ~= G:RankNow({}) and Entry(lvl43, 1).fight < Entry(G:RankNow({}), 1).fight, "another level: new sums")
local kept = G:RankNow({})
events.PLAYER_LEVEL_UP()
Check(G:RankNow({}) ~= kept, "PLAYER_LEVEL_UP drops the kept lists")
kept = G:RankNow({})
skills.best = 300
events.SKILL_LINES_CHANGED()
Check(G:RankNow({}) ~= kept, "a profession change drops the sums (disenchanting)")
kept = G:RankNow({})
events.SKILL_LINES_CHANGED()
Check(G:RankNow({}) == kept, "a profession event that changes no enchanter keeps the sums")
characterUpdated(nil, "Twink - Realm", "professions")
Check(G:RankNow({}) == kept, "the Characters store saving the same professions keeps the sums")
skills.best = nil
characterUpdated(nil, "Twink - Realm", "professions")
Check(G:RankNow({}) ~= kept, "the Characters store saving professions without the enchanter drops the sums")
skills.best = 300
kept = G:RankNow({})
G:Explain(1, { disenchant = false, allLevels = true })
Check(G:RankNow({}) == kept, "the sums of one mob with other options keep the kept lists")
characterUpdated(nil, "Twink - Realm", "bags")
Check(G:RankNow({}) == kept, "... other saved parts do not")
kept = G:RankNow({})
listeners.gold({ data = true })
Check(G:RankNow({}) ~= kept, "new loot data drops everything")

---------------------------------------------------------------------------
-- A chunk per frame, never in combat
---------------------------------------------------------------------------
Fixture()
for npc = 100, 1099 do LD.goldMobs[npc] = "42:42:0|5|0:0:0:10:300:20|hh|1:1" end
local got
combat = true
Is(G:Rank({}, function(result) got = result end), nil, "Rank: not known yet")
Run(0, 1)
Is(got, nil, "Rank: nothing in combat")
Is(G:Status(), "working", "Rank: working")
Run(3)
Is(got, nil, "Rank: still nothing while combat lasts")
combat = false
Run(2, 1)
Check(got == nil, "Rank: one chunk per frame (" .. G.CHUNK .. " mobs)")
Run(2)
Check(got and #got.entries == #G:RankNow({}).entries, "Rank: done after a few frames, the same as RankNow")
local again
Check(G:Rank({}, function(result) again = result end) == got and again == got, "Rank: the kept result at once")
-- Three different requests and one repeated in the same frame: one chain of timers, at most CHUNK mobs a frame,
-- every callback served with the result for its own options.
G:Invalidate()
local calls, most, frames = {}, 0, 0
for _, level in ipairs({ 40, 41, 42 }) do
	G:Rank({ level = level }, function(result) calls[#calls + 1] = { level, result } end)
end
G:Rank({ level = 41 }, function(result) calls[#calls + 1] = { "41 again", result } end)
while #timers > 0 and frames < 100 do
	most = math.max(most, #timers)
	Run(0, 1)
	frames = frames + 1
end
Is(most, 1, "Rank: never more than one timer waiting")
local count = 0
for _ in pairs(LD.goldMobs) do count = count + 1 end
Check(frames >= 3 * math.ceil(count / G.CHUNK),
	("Rank: three requests take three times the frames of one (%d frames for %d mobs)"):format(frames, count))
Is(#calls, 4, "Rank: every callback is called once")
local ok = true
for _, call in ipairs(calls) do
	local level = call[1] == "41 again" and 41 or call[1]
	if not (call[2] and call[2].options.level == level) then ok = false end
end
Check(ok, "Rank: each callback gets the result for its own options")

---------------------------------------------------------------------------
-- The real data: the time for every mob
---------------------------------------------------------------------------
EldoUI_LootData = {}
assert(loadfile(ROOT .. "EldoUI_LootData/Gold.lua"))("EldoUI_LootData", {})
LD = EldoUI_LootData
LD.instances = {}
assert(loadfile(ROOT .. "EldoUI_LootData/Instances.lua"))("EldoUI_LootData", {})
local forever = {}
assert(loadfile(ROOT .. "EldoUI/Data/ForeverGold.lua"))("EldoUI", forever)
E.ForeverGold = forever.ForeverGold
wipe(prices)
wipe(skills)
combat, market, cut = false, "Realm - Horde", nil
Load()
G:SetPriceSource(source)
local mobs = 0
for _ in pairs(LD.goldMobs) do mobs = mobs + 1 end
-- The best of three cold runs (every sum and decoded record dropped before
-- each): what the code costs, less what else the machine does meanwhile.
local cold, counted, held = math.huge, 0, 0
for _ = 1, 3 do
	G:Invalidate()
	collectgarbage("collect")
	local memory = collectgarbage("count")
	local t0 = os.clock()
	counted = 0
	for _, where in ipairs({ "world", "instance" }) do
		counted = counted + #G:RankNow({ allLevels = true, elite = true, minCamp = 1, where = where }).entries
	end
	cold = math.min(cold, (os.clock() - t0) * 1000)
	collectgarbage("collect")
	held = (collectgarbage("count") - memory) / 1024
end
local t0 = os.clock()
local warm = G:RankNow({ level = 42 })
local warmTime = (os.clock() - t0) * 1000
print(("Gold.lua: %d mobs, %d of them ranked in the world or an instance: %.1f ms the first time (decoding "
	.. "included; best of 3), %.1f ms for level 42 after that, %.1f MB kept"):format(mobs, counted, cold, warmTime, held))
-- The time depends on the machine; the check only catches a real slip (the plan aims at about 100 ms).
Check(cold <= 500, ("every mob well within 500 ms in Lua 5.1 (%.1f ms)"):format(cold))
Check(#warm.entries > 100, "level 42: more than 100 mobs")

---------------------------------------------------------------------------
-- The plan's example (BAUPLAN 5): player 42, mob level 38-48, open world,
-- no elites, camps of 4 or more (expected copies), Horde. The plan's tables
-- were made with these sums after the review of 2026-12-05 (shared spawn
-- points, event spawns, items without a sell price); the first prototype
-- had them within 0.31 %, which checks the transfer of the rules, not the
-- model. Classic values, so WoW: Forever's own prices stay out here.
---------------------------------------------------------------------------
E.ForeverGold = nil
Load()
G:SetPriceSource(source)
local PROTO = { level = 42, lo = 38, hi = 48, side = "Horde", disenchant = false }
-- Variante A, BAUPLAN 5: { npc, gold per hour in copper (rounded to silver) }
local A = { { 769, 125600 }, { 1551, 111400 }, { 5272, 106700 }, { 5268, 104900 }, { 8956, 96100 },
	{ 5615, 95700 }, { 674, 93800 }, { 2592, 93000 }, { 5305, 90100 }, { 5616, 89900 }, { 92, 87200 },
	{ 5617, 86600 }, { 2791, 86600 }, { 5857, 84800 }, { 2246, 84400 } }
local function Compare(result, want, label)
	local worst = 0
	for i, row in ipairs(want) do
		local entry = result.entries[i]
		Is(entry and entry.npc, row[1], ("%s: place %d"):format(label, i))
		if entry then
			local off = math.abs(entry.gph - row[2]) / row[2]
			worst = math.max(worst, off)
			Check(off <= 0.01, ("%s: place %d (%d) %.0f copper an hour, the plan %d (%.2f %%)"):format(
				label, i, row[1], entry.gph, row[2], off * 100))
		end
	end
	print(("%s: top 15 as in the plan, gold per hour at most %.2f %% apart"):format(label, worst * 100))
end
r = G:RankNow(PROTO)
Is(#r.entries, 236, "the plan's 236 candidates")
Compare(r, A, "Variante A (no scan)")
local trolls, berserker
for _, entry in ipairs(r.entries) do
	if entry.npc == 781 then trolls = entry end
	if entry.npc == 783 then berserker = entry end
end
Check(berserker and math.abs(berserker.mob.spawns - 7.67) < 1e-9, "a camp size with decimals reads back (783: 7.67)")
-- Skullsplitter Headhunter: its 14 points are shared with two other trolls, so its camp holds 4 of them in the mean
Check(trolls and math.abs(trolls.mob.spawns - 4) < 0.01 and trolls.limit == "respawn" and math.abs(trolls.kph - 48) < 0.01,
	"a shared spawn point counts 1/n: Skullsplitter Headhunter (781), 4 in the camp, at most 48 kills an hour")

-- Variante B: INVENTED prices (no market data; first in the prototype tools/goldguide/proto/gold_proto.py at
-- 14c123f, since removed), copper per unit; green world drops x 3, blue and better x 4, no cut.
local FAKE = {
	[4306] = 300, [4338] = 600, [14047] = 1200, [10285] = 2500, [4337] = 2000,
	[2772] = 600, [3858] = 1500, [7911] = 5000,
	[1710] = 1500, [3928] = 3000, [6149] = 1500, [13443] = 4000,
	[11137] = 3000, [11176] = 5000, [11135] = 6000, [11174] = 6000, [11139] = 8000, [11177] = 10000,
	[7067] = 2000, [7068] = 3000, [7069] = 2500, [7070] = 2000,
	[7075] = 1500, [7077] = 1500, [7079] = 1500, [7081] = 1500, [7972] = 1500,
	[7076] = 15000, [7078] = 15000, [7080] = 15000, [7082] = 15000,
	[7909] = 4000, [7910] = 10000, [3864] = 3000,
	[8151] = 300, [8152] = 600,
}
-- The prototype priced every unbound green item at vendor x 3 and every blue or better one at x 4, also the
-- single ones; the guide gives a single item without a price its vendor price. As input here they get that
-- price as if scanned.
for id, text in pairs(LD.goldItems) do
	local sell, quality, _, _, bound = text:match("^(%d+):(%d+):(%d+):(%a):(%d)$")
	sell, quality = tonumber(sell), tonumber(quality)
	if FAKE[id] then
		prices[id] = Price(FAKE[id], 5)
	elseif bound == "0" and quality == 2 and sell > 0 then
		prices[id] = Price(sell * 3, 5)
	elseif bound == "0" and quality >= 3 and sell > 0 then
		prices[id] = Price(sell * 4, 5)
	end
end
G.PricesChanged()
local B = { { 769, 204200 }, { 5615, 178000 }, { 2719, 156300 }, { 5616, 155200 }, { 5857, 152900 },
	{ 5844, 151800 }, { 2760, 151000 }, { 674, 149500 }, { 2246, 149200 }, { 5617, 148300 }, { 2592, 146900 },
	{ 5846, 145200 }, { 783, 144000 }, { 4466, 143800 }, { 2686, 141800 } }
local PROTO_B = { level = 42, lo = 38, hi = 48, side = "Horde", disenchant = false, cut = 0,
	factors = { [2] = 3, [3] = 4, [4] = 4, [5] = 4 } }
r = G:RankNow(PROTO_B)
Compare(r, B, "Variante B (invented prices)")
local differ, shares
for i = 1, 60 do
	local entry = r.entries[i]
	local explained = G:Explain(entry.npc, PROTO_B)
	if math.abs(explained.perKill - entry.perKill) > 1e-6 * entry.perKill then differ = entry.npc end
	if (explained.share > G.ONE_ITEM) ~= (entry.oneItem == true) then shares = entry.npc end
end
Is(differ, nil, "Explain gives every ranked mob the ranking's own worth per kill (the first 60, invented prices)")
Is(shares, nil, "Explain's share and the ranking's oneItem agree (the first 60)")

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
