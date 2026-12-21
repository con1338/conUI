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
-- auction prices. Package 5: the chance a corpse has loot (P_beute), your
-- Farming sessions per zone (this character's only), the pace factor (from
-- 3 sessions, the median of the last 10, 0.3 to 2, sessions that count, on
-- the tempo and not the respawn, in the rank key, the switch) and the drop
-- check against Mob and Loot Info (corpses, ratio, binomial tail, expected
-- rate, the chances of the loot data, coins, older data, the module off).
-- Package 6: fishing (the worth of a catch, the core's chance on your skill,
-- your casts per hour, areas under your skill, the key, the callback, the
-- catch log, the real data's time).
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
local LG = { active = true }
local fired = {}          -- LG:Fire messages
function LG:Fire(message) fired[message] = (fired[message] or 0) + 1 end
-- Mob and Loot Info (LG:SeenItems).
local seen = {}
function LG:SeenItems(npc)
	local mob = seen[npc]
	if mob then return mob.i, mob.k, mob.c end
end
function LG:DataStatus() return LD and "loaded" or "pending", nil, LD end
function LG:Player() return { level = 42 } end
function LG:Listen(event, key, fn) events[event] = fn end
function LG:On(key, fn) listeners[key] = fn end
local skills = {}
local characterUpdated   -- the Characters store's "Updated" callback the module registers
local farmCallback       -- the Farming bar's callback the module registers
local E = { LootGuide = LG, modules = {}, charKey = "Me - Realm", global = { FarmSessions = { zones = {} } },
	Farming = { RegisterCallback = function(_, _, fn) farmCallback = fn end,
		UnregisterCallback = function() farmCallback = nil end },
	L = setmetatable({}, { __index = function(_, key) return key end }),
	PlainCall = function(fn, ...) return (fn(...)) end, PlainCallAll = function(fn, ...) return fn(...) end,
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
	-- Package 5: no coins (P_beute from the drops in older data, from LD.goldLoot in con-4)
	LD.goldMobs[17] = "42:42:0|0|0:0:0:10:300:20|hh|1:.5"                  -- half the corpses have loot
	LD.goldMobs[18] = "42:42:0|0|0:0:0:10:300:20|hh|1:.5,q2a45:.5:150"     -- an item and a lump
	LD.goldMobs[19] = "42:42:0|0|0:0:0:10:300:20|hh|r100:2"                -- a reference rolled twice
	LD.goldMobs[20] = "42:42:0|100|0:0:0:10:300:20|hh|4:.3,60:.3,61:.3"    -- armor, a single item, a stack
	LD.goldMobs[21] = "42:42:0|0|0:0:0:10:300:20|hh|1:.001"                -- nearly never loot
	LD.goldItems[60] = "100:1:30:o:0"
	LD.goldItems[61] = "100:1:30:o:0"
	E.ForeverGold = { items = { [50] = "120:0:0" }, disenchant = { { 4, 2, 41, 45, 0 }, { 2, 3, 36, 40, 0 } } }
	E.global.FarmSessions.zones = {}
	wipe(seen)
	wipe(fired)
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
-- Package 5: the chance a corpse has loot (P_beute), older data (the approximation)
---------------------------------------------------------------------------
Fixture()
local function Mob(npc)
	local explained = G:Explain(npc, ALL)
	return explained and explained.mob
end
Near(G.LootChance(LD, Mob(1)), 1, "P_beute: a creature with coins always has loot")
Near(G.LootChance(LD, Mob(20)), 1, "... also when its drops alone would miss (three items at 0.3)")
Near(G.LootChance(LD, Mob(17)), 0.5, "P_beute: no coins, one item at 0.5 per kill")
Near(G.LootChance(LD, Mob(18)), 1 - 0.5 * 0.5, "P_beute: an item and a lump, each on its own")
-- reference 100 = 0.25 of item 1 and a lump of 0.1, rolled twice: 0.5 of item 1, 0.2 of the lump
Near(G.LootChance(LD, Mob(19)), 1 - 0.5 * 0.8, "P_beute: through a reference (its items and lumps)")
Near(G.LootChance(LD, Mob(21)), G.MIN_LOOT_CHANCE, "P_beute: never below MIN_LOOT_CHANCE")
Is(G:Explain(17, ALL).lootChance, 0.5, "Explain gives P_beute")

---------------------------------------------------------------------------
-- Package 5: your sessions and the pace factor
---------------------------------------------------------------------------
-- Mob 1: level 42, 10 in the camp, respawn 300 s, walk 20: the model's tempo
-- 3600 / (20 x 1.25 + 5 + 20 / 7) = 109.57 an hour, under the cap of 120.
local MODEL1 = 3600 / (25 + 5 + 20 / 7)
local stamp = 5000
-- A session with pace f: its corpses took (corpses / P_beute / kph) / f hours.
local function Session(zone, list, opts)
	opts = opts or {}
	local hours = 0
	for npc, count in pairs(list) do
		local mob = Mob(npc)
		if mob then hours = hours + count / G.LootChance(LD, mob) / G.KillsPerHour(mob, opts.lv or 42).kph end
	end
	local total = 0
	for _, count in pairs(list) do total = total + count end
	stamp = stamp + 100
	local record = { t = opts.t or stamp, d = opts.d or (hours / (opts.f or 1) * 3600), g = opts.g or 10000,
		v = opts.v or 5000, k = opts.k or total, c = opts.c or E.charKey, lv = opts.lv or 42, n = list,
		i = 10, x = 0 }
	if opts.old then record.lv, record.n = nil, nil end
	local zones = E.global.FarmSessions.zones
	zones[zone] = zones[zone] or {}
	table.insert(zones[zone], 1, record)
	return record
end
local function Saved()
	farmCallback(nil)
end
Check(type(farmCallback) == "function", "LG.Gold listens for saved Farming sessions (Farming:RegisterCallback)")
Is(G:PaceFactor(), nil, "no session: no pace factor")
Is(G:Options({}).tempo, 1, "no session: the model's pace (tempo 1)")
Session("Swamp", { [1] = 20 }, { f = 0.8 })
Session("Swamp", { [1] = 20 }, { f = 0.6 })
Saved()
local pace = G:Farmed().pace
Check(pace.sessions == 2 and not pace.applies and G:PaceFactor() == nil, "two sessions: the factor does not count yet")
Near(pace.list[1], 0.6, "a session's factor: the model's time for its corpses / its time")
Session("Swamp", { [1] = 20 }, { f = 1.1 })
Saved()
pace = G:Farmed().pace
Check(pace.applies and pace.sessions == 3, "three sessions: the factor counts")
Near(G:PaceFactor(), 0.8, "the factor is the median (0.6, 0.8, 1.1)")
Near(G:Options({}).tempo, 0.8, "the options carry it")
Session("Swamp", { [1] = 20 }, { f = 0.9 })
Saved()
Near(G:PaceFactor(), 0.85, "an even count: the mean of the middle two (0.6, 0.8, 0.9, 1.1)")
-- Sessions that do not count
local before = G:PaceFactor()
Session("Swamp", { [1] = 20 }, { f = 0.1, old = true })
Session("Swamp", { [1] = 9 }, { f = 0.1, k = 9 })
Session("Swamp", { [1] = 20 }, { f = 0.1, c = "Twink - Realm" })
Session("Swamp", { [1] = 15, [999] = 5 }, { f = 0.1 })            -- 25 % unknown
Session("Swamp", { [1] = 20 }, { f = 0.1, k = 26 })                -- 6 of 26 corpses beyond the named creatures
Saved()
Is(G:Farmed().pace.sessions, 4, "an old session (no lv, n), one under 10 corpses, another character's and more than 20 % unknown creatures do not count")
Near(G:PaceFactor(), before, "... and leave the factor as it was")
Is(G:Farmed().pace.list[1] and G:Farmed().pace.list[1] < 0.5, false, "the newest counting session is the 0.9 one")
-- Exactly 20 % unknown still counts (4 of 20); the unknown corpses add no model time.
Session("Swamp", { [1] = 16, [999] = 4 }, { d = 16 / MODEL1 * 3600 / 0.5 })
Saved()
Is(G:Farmed().pace.sessions, 5, "20 % unknown creatures still count")
Near(G:Farmed().pace.list[1], 0.5, "... with the model time of the known ones only")
-- 1 / P_beute: mob 17 (no coins, P 0.5): 20 corpses are 40 kills.
local r17 = Session("Swamp", { [17] = 20 }, { d = 40 / MODEL1 * 3600 })
Near(G.SessionPace(LD, r17), 1, "a creature without coins: each looted corpse counts as 1 / P_beute kills")
Near(G.SessionPace(LD, { n = { [17] = 20 }, lv = 42, d = 20 / MODEL1 * 3600 }), 2, "... (the same time for 20 kills would be twice the pace)")
-- A session in a small camp held back by the respawn: mob 4 (4 in the camp,
-- 600 s: at most 24 an hour) with 24 corpses in an hour is the model's pace.
Near(G.SessionPace(LD, { n = { [4] = 24 }, lv = 42, d = 3600 }), 1, "a session held back by the respawn: factor 1 (the model's kills per hour have the cap)")
-- The session's level: mob 1 at level 40 (two levels above) takes longer.
local at40 = G.SessionPace(LD, { n = { [1] = 20 }, lv = 40, d = 20 / MODEL1 * 3600 })
Check(at40 > 1, ("a session at a lower level: the model's time at that level (%.3f)"):format(at40))

-- Median of the last 10 and the bounds
Fixture()
for _ = 1, 11 do Session("Swamp", { [1] = 20 }, { f = 0.5 }) end
for _ = 1, 10 do Session("Swamp", { [1] = 20 }, { f = 1.5 }) end
Saved()
Is(G:Farmed().pace.sessions, 10, "only the last 10 sessions")
Near(G:PaceFactor(), 1.5, "the median of the last 10 (all 21 would give 0.5)")
Fixture()
for _ = 1, 3 do Session("Swamp", { [1] = 20 }, { f = 0.1 }) end
Saved()
Near(G:PaceFactor(), G.PACE_MIN, "bounded below by 0.3")
Near(G:Farmed().pace.median, 0.1, "... the median itself is kept")
Fixture()
for _ = 1, 3 do Session("Swamp", { [1] = 20 }, { f = 3 }) end
Saved()
Near(G:PaceFactor(), G.PACE_MAX, "bounded above by 2")

-- The factor scales the tempo, not the respawn
Fixture()
r = G:RankNow({ allLevels = true, minCamp = 1, tempo = 2 })
Near(Entry(r, 1).kph, 120, "factor 2: mob 1's tempo doubles, the respawn caps it at 120")
Near(Entry(r, 1).tempo, MODEL1 * 2, "... its tempo is the model's x 2")
Near(Entry(r, 4).kph, 24, "a small camp stays at its respawn cap")
r = G:RankNow({ allLevels = true, minCamp = 1, tempo = 0.5 })
Near(Entry(r, 1).kph, MODEL1 * 0.5, "factor 0.5: half the model's tempo")
Near(Entry(r, 4).cap, 24, "... the respawn cap is the same")
Near(G.KillsPerHour(Mob(1), 42, 0.5).kph, MODEL1 * 0.5, "KillsPerHour takes the factor")

-- The rank key: a new list only when the factor changes; the switch
Fixture()
for _ = 1, 3 do Session("Swamp", { [1] = 20 }, { f = 0.8 }) end
Saved()
wipe(fired)
local listed = G:RankNow({})
Near(Entry(listed, 1).kph, MODEL1 * 0.8, "the list uses your pace")
Session("Swamp", { [1] = 20 }, { f = 0.8 })
Saved()
Is(fired.gold, nil, "a session that leaves the factor: no \"gold\" (the lists stay)")
Is(fired.farm, 1, "... but \"farm\" (the measurements)")
Check(G:RankNow({}) == listed, "... and the same list")
for _ = 1, 5 do Session("Swamp", { [1] = 20 }, { f = 1.2 }) end
Saved()
Is(fired.gold, 1, "a session that changes the factor: \"gold\"")
local relisted = G:RankNow({})
Check(relisted ~= listed and Entry(relisted, 1).kph > Entry(listed, 1).kph, "... and a new list with the new pace")
local model = G:RankNow({ pace = false })
Near(Entry(model, 1).kph, MODEL1, "the switch off: the model")
Check(model ~= relisted, "... a list of its own")
wipe(fired)
LG.active = false
Session("Swamp", { [1] = 20 }, { f = 0.3 })
Saved()
Check(fired.gold == nil and fired.farm == nil, "the Loot Guide off: a saved session tells no one")
LG.active = true
LG:OnDisableGold()
Is(farmCallback, nil, "the Loot Guide turned off stops listening to the Farming bar")

-- A third session with the same median brings the factor: a new list
Fixture()
Session("Swamp", { [1] = 20 }, { f = 0.8 })
Session("Swamp", { [1] = 20 }, { f = 0.8 })
Saved()
wipe(fired)
local early = G:RankNow({})
Session("Swamp", { [1] = 20 }, { f = 0.8 })
Saved()
Is(fired.gold, 1, "the third session (same median) makes the factor apply: \"gold\"")
Check(G:RankNow({}) ~= early, "... and a new list")
-- Changes under 2 % keep the factor in use (and the lists); the lists of
-- an old factor go, the model's (tempo 1) stay.
local model1 = G:RankNow({ pace = false })
local paced = G:RankNow({})
wipe(fired)
Session("Swamp", { [1] = 20 }, { f = 0.81 })
Saved()
Near(G:Farmed().pace.median, 0.8, "four sessions 0.8, 0.8, 0.8, 0.81: the median")
Session("Swamp", { [1] = 20 }, { f = 0.81 })
Session("Swamp", { [1] = 20 }, { f = 0.81 })
Saved()
Near(G:Farmed().pace.median, 0.805, "a median 0.6 % off")
Near(G:PaceFactor(), 0.8, "... the factor in use stays 0.8")
Is(fired.gold, nil, "... no new list")
Check(G:RankNow({}) == paced, "... the same list")
for _ = 1, 6 do Session("Swamp", { [1] = 20 }, { f = 0.9 }) end
Saved()
Near(G:PaceFactor(), G:Farmed().pace.value, "from 2 % on the new median is taken")
Check(G:Farmed().pace.value > 0.82, "(it is " .. G:Farmed().pace.value .. ")")
Is(fired.gold, 1, "... with a new list")
Check(G:RankNow({ pace = false }) == model1, "the model's list (tempo 1) stays")
Check(G:RankNow({}) ~= paced, "a new list with the new factor")
Check(G:RankNow({ tempo = paced.options.tempo }) ~= paced, "the old factor's list is gone (asked again, it is worked out anew)")
-- A damaged session (seconds as text, the same start as another) neither
-- breaks the sums nor counts wrong.
Fixture()
local textual = Session("Swamp", { [1] = 20 }, { f = 0.8, t = 7000 })
textual.d = tostring(textual.d)
Session("Swamp", { [1] = 20 }, { f = 0.8, t = 7000 })
Session("Swamp", { [1] = 20 }, { f = 0.8, t = 7000 })
Saved()
local okFarmed, farmedOut = pcall(G.Farmed, G)
Check(okFarmed and farmedOut.pace.sessions == 3, "seconds written as text: read as a number, no error")
Near(G:PaceFactor(), 0.8, "... and counted")
-- A session without a character (from before the field) is no one's
Fixture()
for _ = 1, 3 do Session("Swamp", { [1] = 20 }, { f = 0.8 }).c = nil end
Saved()
Is(G:Farmed().pace.sessions, 0, "sessions without a character do not count for the factor")
Is(G:ZoneFarmed("Swamp"), nil, "... nor for the zone")
-- Another character logged in: its own sessions; new data: read again
for _ = 1, 3 do Session("Swamp", { [1] = 20 }, { f = 0.8 }) end
Saved()
Is(G:Farmed().pace.sessions, 3, "this character's three sessions")
E.charKey = "Twink - Realm"
Is(G:Farmed().pace.sessions, 0, "another character: none of them")
E.charKey = "Me - Realm"
Is(G:Farmed().pace.sessions, 3, "back: the three")
Session("Swamp", { [1] = 20 }, { f = 0.8 })      -- added without telling LG.Gold
G:Invalidate()
Is(G:Farmed().pace.sessions, 4, "new loot data reads the sessions again")

-- Per zone: this character's sessions only
Fixture()
Session("Swamp", { [1] = 20 }, { d = 1800, g = 20000, v = 10000, k = 40 })
Session("Swamp", { [1] = 20 }, { d = 1800, g = 10000, v = 0, k = 20 })
Session("Swamp", { [1] = 20 }, { d = 3600, g = 99999, v = 0, c = "Twink - Realm" })
Session("Swamp", { [1] = 20 }, { d = 1800, g = 0, v = 0, old = true })
Session("Desert", { [1] = 20 }, { d = 3600, g = 50000, v = 0 })
E.global.FarmSessions.zones.Swamp[1].k = nil       -- an old session without corpses
Saved()
local swamp = G:ZoneFarmed("Swamp")
Is(swamp and swamp.sessions, 3, "the zone: this character's sessions, old ones too, not the twink's")
Near(swamp.gph, (20000 + 10000 + 10000) * 3600 / 5400, "gold per hour: (looted gold + item value) x 3600 / seconds")
Near(swamp.kph, 60 * 3600 / 3600, "corpses per hour from the sessions that have them")
Is(G:ZoneFarmed("Nowhere"), nil, "a zone without sessions")
-- The zone of a camp: the map API's name (as the Farming bar saves it)
LG.MapPosition = function(_, point) return point.map == 0 and 1435 or nil end
LG.MapName = function(_, id) return id == 1435 and "Swamp" or nil end
G:Invalidate()
local explained1 = G:Explain(1, ALL)
Is(explained1.zone, "Swamp", "Explain names the camp's zone (the map API)")
Check(explained1.farmed and explained1.farmed.sessions == 3, "and gives your sessions there")
Check(explained1.pace and explained1.pace.on and explained1.pace.factor == 1 and not explained1.pace.applies,
	"and the pace (on, factor 1 while it does not count)")
LG.MapPosition, LG.MapName = nil, nil

---------------------------------------------------------------------------
-- Package 5: P_beute and chances from the loot data (con-4)
---------------------------------------------------------------------------
Fixture()
LD.goldLoot = { [17] = 0.6, [21] = 0.01 }
G:Invalidate()
Near(G.LootChance(LD, Mob(17)), 0.6, "con-4: P_beute from LD.goldLoot, not the approximation (0.5)")
Near(G.LootChance(LD, Mob(18)), 1, "con-4: a creature LD.goldLoot does not name has loot at every kill")
Near(G.LootChance(LD, Mob(1)), 1, "con-4: coins")
Near(G.LootChance(LD, Mob(21)), G.MIN_LOOT_CHANCE, "con-4: still never below MIN_LOOT_CHANCE")
local parsed = 0
for _ in pairs(G:Explain(1, ALL).parts) do parsed = parsed + 1 end
LD.goldMobs[1] = LD.goldMobs[1] .. ",c1:.9"
G:Invalidate()
local reparsed = 0
for _ in pairs(G:Explain(1, ALL).parts) do reparsed = reparsed + 1 end
Is(reparsed, parsed, "a chance entry adds no part to the sums")
Near(G:Explain(1, ALL).perKill, 100 + 100 + 25, "... and changes no worth")

---------------------------------------------------------------------------
-- Package 5: the drop check against Mob and Loot Info
---------------------------------------------------------------------------
Near(G.BinomialTail(7, 50, 0.05, true), 0.011786447797264, "the binomial tail, exact (7 of 50 at 5 %)", 1e-9)
Near(G.BinomialTail(10, 50, 0.4, false), 0.0021971447572467, "the lower tail (10 of 50 at 40 %)", 1e-9)
Check(G.BinomialTail(2000, 5000, 0.5, true) > 0.4 and G.BinomialTail(100, 5000, 0.5, false) == 0,
	"thousands of corpses neither overflow nor fail")
Fixture()
LD.goldLoot = {}
-- Creature 30: coins 100 (P_beute 1), its drops set per check.
local HEAD30 = "42:42:0|100|0:0:0:10:300:20|hh|"
local function Check30(drops, i, k, c)
	LD.goldMobs[30] = HEAD30 .. drops
	G:Invalidate()
	seen[30] = { i = i, k = k, c = c or 100 * k }
	return G:DropCheck(30)
end
local function Item(check, id)
	for _, item in ipairs(check and check.items or {}) do if item.id == id then return item end end
end
local check = Check30("1:.4", { [1] = 10 }, 49)
Is(Item(check, 1), nil, "49 corpses: no comparison")
Is(check and check.corpses, 49, "... but the corpses are there")
check = Check30("1:.4", { [1] = 10 }, 50)
Check(Item(check, 1) and Item(check, 1).off and check.off, "50 corpses, 20 % instead of 40 % (tail 0.2 %): off")
Is(check.compared, 2, "compared: the item and the coins")
check = Check30("1:.4", { [1] = 12 }, 50)
Check(Item(check, 1) and not Item(check, 1).off and not check.off, "24 % instead of 40 %: under the ratio, not off")
check = Check30("1:.1", { [1] = 38 }, 200)
Check(Item(check, 1) and not Item(check, 1).off, "ratio 1.9: not off")
check = Check30("1:.1", { [1] = 40 }, 200)
Check(Item(check, 1) and Item(check, 1).off, "ratio 2 with a clear tail: off")
check = Check30("1:.05", { [1] = 7 }, 50)
Check(Item(check, 1) and not Item(check, 1).off, ("7 of 50 at 5 %%: the tail 1.18 %% is above 1 %% (%s)"):format(tostring(Item(check, 1) and Item(check, 1).tail)))
check = Check30("1:.05", { [1] = 8 }, 50)
Check(Item(check, 1) and Item(check, 1).off, "8 of 50 at 5 %: the tail 0.32 % is below 1 %")
check = Check30("1:.04", {}, 300)
Is(Item(check, 1), nil, "an expected rate under 5 %: not compared (none in 300 is no alarm)")
Is(check.compared, 1, "... only the coins were compared")
-- The chance of at least one copy (c<item>) wins over the expected copies:
-- an item that comes 1-3 at a time, 0.5 copies a kill in 25 % of the kills.
check = Check30("1:.5,c1:.25", { [1] = 12 }, 50)
Check(Item(check, 1) and math.abs(Item(check, 1).expected - 0.25) < 1e-9 and not Item(check, 1).off,
	"a chance entry: 24 % against 25 % (not against 50 %)")
check = Check30("1:.5", { [1] = 12 }, 50)
Check(Item(check, 1) and Item(check, 1).off, "without it the expected copies are the chance (24 % against 50 %: off)")
-- Items of a reference count with its rolls (reference 100: item 1 at 0.25 a roll, twice a kill)
check = Check30("r100:2,c1:.4375", { [1] = 22 }, 50)
Check(Item(check, 1) and math.abs(Item(check, 1).expected - 0.4375) < 1e-9, "an item of a reference rolled twice: 1 - 0.75²")
-- Stacking does not matter any more: every single item has its chance.
check = Check30("4:.3,60:.3,61:.3", { [4] = 15, [60] = 15, [61] = 15 }, 50)
Check(Item(check, 4) and Item(check, 60) and Item(check, 61), "armor, single and stacking items are all compared")
-- A full list (40 items) may have dropped an item: not compared as 0
local full = {}
for id = 1001, 1040 do full[id] = 1 end
Is(Item(Check30("1:.4", full, 100), 1), nil, "a full list of 40 items: a missing item is not counted as never seen")
-- P_beute: creature 17 (no coins, loot in half the corpses: LD.goldLoot), item 1 at 50 % a kill.
LD.goldLoot[17] = 0.5
G:Invalidate()
seen[17] = { i = { [1] = 50 }, k = 50, c = 0 }
local c17 = G:DropCheck(17)
Check(Item(c17, 1) and math.abs(Item(c17, 1).expected - 1) < 1e-9 and not c17.off,
	"no coins: the expected rate per looted corpse is chance / P_beute (50 % / 0.5), not off")
Near(c17.lootChance, 0.5, "the check names P_beute")
Is(c17.compared, 1, "no coins to compare: only the item")
-- Coins: their mean against the data's
check = Check30("", {}, 50, 50 * 200)
Check(check.coins and check.coins.off and check.off, "coins: twice the data's (200 against 100): off")
Near(check.coins.seen, 200, "coins: the mean per corpse")
Check(not Check30("", {}, 50, 50 * 190).coins.off, "coins: 1.9 times: not off")
Check(Check30("", {}, 50, 50 * 50).coins.off == true, "coins: half: off")
check = Check30("", {}, 49, 49 * 200)
Check(not check.coins.off and check.compared == 0, "coins: 49 corpses: nothing compared")
check = G:Explain(30, ALL)
Check(check.drops and check.drops.corpses == 49, "Explain gives the check")
-- Older loot data (no LD.goldLoot): no chances, so only the coins are compared
LD.goldLoot = nil
check = Check30("1:.4", { [1] = 10 }, 50)
Check(Item(check, 1) == nil and check.compared == 1 and check.coins, "older data: only the coins")
LD.goldLoot = {}
-- Mob and Loot Info off or without the creature
seen[30] = nil
Is(G:DropCheck(30), nil, "no corpses seen: no check")
Is(G:Explain(30, ALL).drops, nil, "... and Explain has none, without an error")
local seenItems = LG.SeenItems
LG.SeenItems = function() return nil end
Is(G:DropCheck(17), nil, "Mob and Loot Info off: no check")
LG.SeenItems = seenItems

---------------------------------------------------------------------------
-- Package 6: fishing. The worth of a catch (scan, unsure, vendor, grey,
-- bound), the core's chance on your skill, your casts per hour (from 2
-- sessions with 30 casts; else 300 as an assumption), areas under your
-- skill, subzone and zone, the key, the callback, chunks and combat
---------------------------------------------------------------------------
local fishSessions, fishCallback, fishSkill = {}, nil, { 140, 300, 10 }
E.Fishing = {
	Sessions = function() return fishSessions end,
	FishingSkill = function() return fishSkill[1], fishSkill[2], fishSkill[3] end,
	RegisterCallback = function(_, _, fn) fishCallback = fn end,
	UnregisterCallback = function() fishCallback = nil end,
}
local fishLog = { zones = {} }
E.GetGlobal = function(_, name) if name == "FishingLog" then return fishLog end end
local AREA = { [1000] = "Seezone", [1001] = "Bucht", [1002] = "Tiefsee", [1003] = "Weiher", [1004] = "Hafen",
	[1005] = "Riff", [1006] = "Ufer", [1007] = "Teich", [1008] = "Klippe" }
C_Map = { GetAreaInfo = function(id) return AREA[id] end }

local function FishFixture()
	Fixture()
	LD.goldFish = {
		[1000] = "0|100|70:1,71:.5",          -- a zone: a white fish (sell 20) and half a grey one (sell 5)
		[1001] = "1000|100|72:1",              -- its subzone, with a fish only fishing gives
		[1002] = "0|300|72:1",                 -- above your skill
		[1003] = "0||70:1",                    -- no skill in the data: the core takes 0
		[1004] = "1000|100|73:.5,74:1,r200:1", -- an item with 2 days of prices, a bound one, a reference
		[1005] = "0|100|q1o0:1:40",            -- a lump
		[1006] = "1000|100|",                  -- a subzone with quest fish only: nothing to sell
		[1007] = "0|100|75:1,76:1,70:.01",     -- the most valuable catch priced lately, the second long ago
		[1008] = "0|200|72:1",                 -- under your skill too, needs less than 1002
	}
	LD.goldRefs[200] = "70:.5"
	LD.goldItems[70] = "20:1:30:o:0"
	LD.goldItems[71] = "5:0:30:o:0"
	LD.goldItems[74] = "50:1:30:o:1"
	LD.goldFishItems = { [72] = "30:1:30:o:0", [73] = "10:1:30:o:0", [75] = "5:1:30:o:0", [76] = "5:1:30:o:0" }
	-- 20 green items only fishing gives, all far above their vendor price: never in the creatures' factor
	for id = 80, 99 do LD.goldFishItems[id] = "100:2:30:a:0" end
	wipe(fishSessions)
	fishLog.zones = {}
	fishSkill = { 140, 300, 10 }
	Load()
	G:SetPriceSource(source)
	LG:OnEnableGold()
end
local function Fish(result, area)
	for _, entry in ipairs(result.entries) do if entry.area == area then return entry end end
	for _, entry in ipairs(result.below or {}) do if entry.area == area then return entry, true end end
end
local FISH = { skill = 150, casts = 300 }

FishFixture()
-- The core's chance (GameObject::Use): skill - need + 5 against a roll of 1-100, nothing below the need.
Is(G.FishChance(99, 100), 0, "chance: one point below the need: 0")
Near(G.FishChance(100, 100), 0.05, "chance: at the need: 5 %")
Near(G.FishChance(101, 100), 0.06, "chance: one above: 6 %")
Near(G.FishChance(194, 100), 0.99, "chance: 94 above: 99 %")
Is(G.FishChance(195, 100), 1, "chance: 95 above: every cast")
Is(G.FishChance(300, 100), 1, "chance: never above 1")
Near(G.FishChance(1, -70), 0.76, "chance: a negative need (Dun Morogh -70) at skill 1: 76 %")
Near(G.FishChance(0, nil), 0.05, "chance: no skill in the data counts as 0")
-- No scan: vendor prices
local fr = G:RankFishNow(FISH)
local f = Fish(fr, 1000)
Near(f.perCatch, 20 + 0.5 * 5, "a catch's worth without a scan: vendor prices")
Near(f.chance, 0.55, "the chance at skill 150 against 100")
Near(f.gph, 22.5 * 0.55 * 300, "gold per hour: worth x chance x casts per hour")
Near(Fish(fr, 1001).perCatch, 30, "a subzone with its own table: its own catch (an item only fishing gives)")
Near(Fish(fr, 1003).chance, 1, "no skill in the data at skill 150: every cast")
Near(Fish(fr, 1005).perCatch, 40, "a lump at vendor value")
local below, isBelow = Fish(fr, 1002)
Check(isBelow and below.chance == 0, "an area above your skill does not rank: it stands below")
Is(#fr.entries + #fr.below + #fr.nothing, 9, "every area is in one of the three lists")
Check(fr.below[1].area == 1008 and fr.below[2].area == 1002, "under your skill: the lowest need first")
Check(#fr.nothing == 1 and fr.nothing[1].area == 1006 and fr.nothing[1].perCatch == 0,
	"an area with nothing to sell (quest fish only) does not rank: a list of its own")
Is(fr.entries[1].area, 1004, "the best area first (65 x 0.55 against 20 x 1)")
Check(fr.noScan and fr.kind == "fish", "the result says there is no scan, and that it is fishing")
-- With a scan: the net median, the vendor floor, grey and bound at the vendor, unsure capped
prices[70] = Price(100, 5)
prices[71] = Price(9999, 5)
prices[72] = Price(10, 5)
prices[73] = Price(9999, 2, 9999)
prices[74] = Price(9999, 5)
G.PricesChanged()
fr = G:RankFishNow(FISH)
Near(Fish(fr, 1000).perCatch, 95 + 2.5, "with a scan: the usual price less the cut; grey at the vendor")
-- The prices' age: the oldest of the three most valuable catches, not just the first
prices[75] = Price(10000, 5)
prices[76] = Price(5000, 5)
prices[76].at = clock - 20 * 86400
G.PricesChanged()
local age = G:ExplainFish(1007, FISH)
Check(age.priceAt == clock - 20 * 86400 and age.priceOld, "the prices' age: the oldest of the three most valuable catches")
prices[75], prices[76] = nil, nil
G.PricesChanged()
Near(Fish(fr, 1001).perCatch, 30, "never below the vendor price")
local fe = G:ExplainFish(1004, FISH)
Near(Part(fe, 74).value, 50, "bound on pickup: the vendor price")
Is(Part(fe, 73).source, "unsure", "1-2 days of prices: unsure")
Check(Part(fe, 73).capped and fe.unsure == 1, "an unsure fish is capped at half the catch")
Near(fe.perCatch, (50 + 0.5 * 95) * 2, "the unsure fish counts as much as the rest of the catch")
Near(Fish(fr, 1004).perCatch, fe.perCatch, "the list and Explain give the same worth")
Near(fe.gph, fe.perCatch * fe.chance * 300, "Explain's gold per hour")
Is(fe.need, 100, "Explain: the need")
Is(fe.skill, 150, "Explain: your skill")
Check(fe.priceAt == clock - 3600 and not fe.priceOld, "Explain: the age of the prices")
-- The creatures' lump factor ignores the items only fishing gives
for id = 80, 99 do prices[id] = Price(100000, 5) end
G.PricesChanged()
local factors = G:RankNow(ALL).factors
Is(factors[2].items, 0, "goldFishItems never count for a creature's lump factor")
-- Your skill: live, with the bonus (pole, lure)
local live = G:FishSkill()
Check(live and live.rank == 140 and live.bonus == 10 and live.total == 150, "your skill: 140 + 10")
Is(G:FishOptions().skill, 150, "the options take your live skill with the bonus")
fishSkill = { 140, 300, -10 }
Is(G:FishSkill().total, 130, "a bonus below 0 lowers the skill")
fishSkill = { 140, 300, -150 }
Is(G:FishSkill().total, 0, "the sum never below 0 (Player::GetSkill)")
fishSkill = { nil }
Is(G:FishSkill(), nil, "no Fishing: no skill")
Is(G:FishOptions().skill, nil, "... and none in the sums")
local unlearned = G:RankFishNow({ casts = 300 })
Check(unlearned.noSkill and #unlearned.entries == 0, "without Fishing nothing ranks (not even a negative need)")
Is(G.FishChance(nil, -70), 0, "no skill: no chance")
fishSkill = { 140, 300, 10 }
-- Casts per hour: an assumption until 2 sessions with 30 casts
local pace = G:FishPace()
Check(pace.value == 300 and not pace.own and pace.missing == 2 and pace.sessions == 0, "no session: 300/h assumed, 2 to go")
local function Session(casts, seconds, catches)
	fishSessions[#fishSessions + 1] = { t = clock, casts = casts, catches = catches or casts, seconds = seconds, zone = "Seezone" }
	if fishCallback then fishCallback(fishSessions[#fishSessions]) end
end
Session(30, 600)          -- 180/h
pace = G:FishPace()
Check(pace.value == 300 and not pace.own and pace.missing == 1 and pace.sessions == 1, "one session: still the assumption")
Session(29, 60)           -- 1740/h, but under 30 casts
pace = G:FishPace()
Check(pace.value == 300 and pace.sessions == 1, "a session of 29 casts does not count")
wipe(fired)
Session(60, 900)          -- 240/h
pace = G:FishPace()
Check(pace.own and pace.sessions == 2 and pace.missing == 0, "two sessions with 30 casts: your own")
Near(pace.value, 210, "the median of 180 and 240")
Is(fired.fish, 1, "a saved session tells the page (fish)")
Is(fired.gold, 1, "a new casts per hour: the lists again (gold)")
Near(G:FishOptions().casts, 210, "the options take your casts per hour")
Session(90, 1080)         -- 300/h
Near(G:FishPace().value, 240, "the median of three")
Near(G:FishPace().catchRate, 1, "the catch rate: catches / casts of every session")
Is(G:FishPace().catchCasts, 30 + 29 + 60 + 90, "... over every saved session")
Session(40, 0)            -- no fishing time: does not count
Near(G:FishPace().value, 240, "a session without fishing time does not count")
-- A new casts per hour drops the lists of the old one (also when asked for again with those casts)
local oldCasts = G:RankFishNow({ skill = 150, casts = G:FishPace().value })
Session(1000, 3600)       -- 1000/h: the median moves to 270
Check(G:RankFishNow({ skill = 150, casts = 240 }) ~= oldCasts, "a new casts per hour drops the old fishing lists")
table.remove(fishSessions)
fishCallback(nil)
Near(G:FishPace().value, 240, "(the session taken back)")
-- A session that changes nothing keeps the lists
fr = G:RankFishNow({ skill = 150 })
wipe(fired)
Session(10, 100)
Is(fired.gold, nil, "a session that changes the casts per hour nothing: no new list")
Is(G:RankFishNow({ skill = 150 }), fr, "... and the list stays")
Session(300, 1800)        -- 600/h: the median moves
Check(G:RankFishNow({ skill = 150 }) ~= fr and fired.gold == 1, "new casts per hour: a new list")
Near(G:FishPace().value, 270, "the median of 180, 240, 300 and 600 (not their mean)")
-- The key: skill, casts, prices
local a = G:RankFishNow(FISH)
Is(G:RankFishNow(FISH), a, "the same options: the kept list")
Check(G:RankFishNow({ skill = 151, casts = 300 }) ~= a, "another skill: another list")
Check(G:RankFishNow({ skill = 150, casts = 301 }) ~= a, "other casts per hour: another list")
G.PricesChanged()
Check(G:RankFishNow(FISH) ~= a, "new prices: another list")
-- A skill change tells an open page
wipe(fired)
fishSkill = { 141, 300, 10 }
events.SKILL_LINES_CHANGED()
Is(fired.gold, 1, "a new fishing skill: the page ranks again")
wipe(fired)
events.SKILL_LINES_CHANGED()
Is(fired.gold, nil, "the same skill: nothing")
-- A pole or a lure (equipment, inventory): the skill is compared there too
wipe(fired)
fishSkill = { 141, 300, 35 }
events.PLAYER_EQUIPMENT_CHANGED()
Is(fired.gold, 1, "a pole put on: the page ranks again")
wipe(fired)
fishSkill = { 141, 300, 10 }
events.UNIT_INVENTORY_CHANGED("UNIT_INVENTORY_CHANGED", "target")
Is(fired.gold, nil, "another unit's inventory: nothing")
events.UNIT_INVENTORY_CHANGED("UNIT_INVENTORY_CHANGED", "player")
Is(fired.gold, 1, "a lure run out (your inventory): the page ranks again")
wipe(fired)
events.UNIT_INVENTORY_CHANGED("UNIT_INVENTORY_CHANGED", "player")
Is(fired.gold, nil, "the same skill: nothing")
-- Chunks and combat
G:Invalidate()
local got
combat = true
Is(G:RankFish(FISH, function(result) got = result end), nil, "RankFish: nothing at once")
Run(5)
Is(got, nil, "in combat nothing is worked out")
combat = false
Run(5)
Check(got and got.kind == "fish" and #got.entries == 6, "after combat: the fishing list")
Is(G:RankFish(FISH), got, "asked again: the kept list at once")
-- Your catches in the catch log: a subzone's spot; a zone without its fishing subzones
fishLog.zones = { Seezone = { catches = 14, spots = { Bucht = { catches = 5 }, Hafen = { catches = 3 },
	Ufer = { catches = 2 }, Seezone = { catches = 4 } } } }
Is(G:FishCatches(1001), 5, "catches in a subzone: its spot")
Is(G:FishCatches(1000), 4, "catches in a zone: without the subzones that are areas of their own (quest fish only too)")
Is(G:FishCatches(1002), 0, "no catches there: 0")
AREA[1003] = nil
Is(G:FishCatches(1003), nil, "an area without a name: unknown")
Is(G:ExplainFish(1001, FISH).catches, 5, "Explain: your catches there")
-- The Loot Guide off: the callback goes
LG:OnDisableGold()
Is(fishCallback, nil, "the Loot Guide off: no listener at the Fishing module")
LG:OnEnableGold()
Check(fishCallback ~= nil, "on again: listening")
E.Fishing = nil
G:Invalidate()
Check(G:FishPace().value == 300 and G:FishSkill() == nil, "without the Fishing module: the assumption, no skill")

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
-- Fishing on the real data (vendor prices with Forever's, no scan): the time, and what a cast brings
E.Fishing = nil
local fishCold = math.huge
for _ = 1, 3 do
	G:Invalidate()
	local t1 = os.clock()
	G:RankFishNow({ skill = 225, casts = 300 })
	fishCold = math.min(fishCold, (os.clock() - t1) * 1000)
end
local fishAt = G:RankFishNow({ skill = 225, casts = 300 })
local top = {}
for i = 1, math.min(5, #fishAt.entries) do
	local entry = fishAt.entries[i]
	top[i] = ("%d %.1f c/cast %.0f%%"):format(entry.area, entry.perCast, entry.chance * 100)
end
print(("fishing: %d areas at skill 225, %d under it, %.1f ms the first time; best at vendor prices: %s"):format(
	#fishAt.entries, #fishAt.below, fishCold, table.concat(top, "; ")))
Check(fishCold <= 100 and #fishAt.entries > 50, "fishing: every area well within 100 ms")
-- Stranglethorn (33, skill 130): Forever's trophy catfish sell for far more than Classic's; the worth comes from them
local stv = G:ExplainFish(33, { skill = 225, casts = 300 })
Near(stv.chance, 1, "Stranglethorn at skill 225: every cast catches")
Check(stv.perCatch > 0, ("Stranglethorn: %.1f copper per catch at vendor prices"):format(stv.perCatch))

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
