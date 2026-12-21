-- Offline test for the mining routes of the gold farm guide (EldoUI/Modules/
-- LootGuide/Mining.lua, MiningLoops.lua, MiningMap.lua and the vein sums of
-- Gold.lua). Run from the repository root:
--   lua5.1 tools/lootguide/test_mining.lua
-- A small stand-in of the game: a continent of two zones side by side, a
-- stand-in GatherMate2 with its storage, your own finds, the Waypoints
-- module's position and arrow, prices. Checked: the core's opens of a vein
-- (sure below minSuccessOpens, 0.8 ^ (4 x uses / max) after, the skill's
-- bonus), a vein's worth per open and per vein from the real loot data
-- (con-8), Forever's Heavy Thorium Vein, the skill (veins above yours are
-- left out), the value floor, your finds next to GatherMate2's points,
-- the planner (a loop through a dense pocket, gold weighting, the respawn
-- limit, a loop that crosses into the neighbouring zone, overlap between
-- zones), the plan a few milliseconds per frame and not in combat, the key
-- (prices, skill, speed, lap length, new veins), following a loop (the
-- nearest stop first, on at ADVANCE yards, a waypoint gone), clipping on
-- the minimap and the world map's inverse rectangle, and the real data's
-- time on many points.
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
local ms, msStep = 0, 0.01   -- debugprofilestop: each call moves it by msStep
C_Timer = { After = function(delay, fn) timers[#timers + 1] = { at = clock + delay, fn = fn } end }
function InCombatLockdown() return combat end
function time() return clock end
function GetTime() return clock end
function debugprofilestop() ms = ms + msStep return ms end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function geterrorhandler() return function(err) error(err) end end
local function Run(seconds)
	local stop = clock + (seconds or 0)
	for _ = 1, 100000 do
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

-- The ticker: Frame() calls every subscriber once (one frame).
local subs = {}
local Ticker = {
	Subscribe = function(_, key, _, fn) subs[key] = fn return true end,
	Unsubscribe = function(_, key) local had = subs[key] ~= nil; subs[key] = nil return had end,
	IsSubscribed = function(_, key) return subs[key] ~= nil end,
}
local function Frame()
	local list = {}
	for key, fn in pairs(subs) do list[#list + 1] = { key, fn } end
	table.sort(list, function(a, b) return tostring(a[1]) < tostring(b[1]) end)
	for _, item in ipairs(list) do
		if subs[item[1]] == item[2] then item[2](0.2) end
	end
end

-- Two zones of 4000 x 4000 yards side by side on continent 1: zone 10 west,
-- zone 11 east of it (x grows to the east, y to the south, as on the maps).
-- Zone 12 is a dungeon (its own instance map, 389), zone 13 a zone of the
-- map API on another continent (530).
local ZONES = { [10] = { west = 0 }, [11] = { west = -4000 }, [12] = { west = 0, continent = 389 },
	[13] = { west = 0, continent = 530 } }
local function WorldPos(mapID, x, y)
	local zone = ZONES[mapID]
	if not zone then return nil end
	return zone.continent or 1, 4000 - y * 4000, zone.west - x * 4000
end
Enum = { UIMapType = { Continent = 2, Zone = 3, Dungeon = 4, Micro = 5 } }
C_Map = { GetMapInfo = function(mapID) return { mapType = mapID == 13 and 3 or mapID == 12 and 4 or nil } end }

-- The player (map, x, y) and the Waypoints module.
local player = { 10, 0.5, 0.5 }
local W = { active = true, points = {}, nextUid = 0 }
function W.WorldPos(mapID, x, y) return WorldPos(mapID, x, y) end
function W.SharedPlayerPos()
	local continent, north, west = WorldPos(player[1], player[2], player[3])
	return player[1], player[2], player[3], continent, north, west
end
function W:Add(mapID, x, y, opts)
	self.nextUid = self.nextUid + 1
	self.points[self.nextUid] = { mapID = mapID, x = x, y = y, opts = opts, source = opts.source }
	self.arrow = self.nextUid
	return self.nextUid
end
function W:SetArrow(uid) self.arrow = uid end
function W:Get(uid) return self.points[uid] end
function W:Remove(uid) self.points[uid] = nil end
local function Count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

-- GatherMate2 with a base storage and one storage add-on (zone 11).
local gmBase, gmExtra = {}, {}
local function Encode(x, y) return math.floor(x * 10000 + 0.5) * 1000000 + math.floor(y * 10000 + 0.5) * 100 end
local mining = setmetatable({ __gm2_base_storage = gmBase, __gm2_storage_map = { X = gmExtra } }, {
	__index = function(_, zone) return gmExtra[zone] or gmBase[zone] end })
GatherMate2 = { gmdbs = { Mining = mining } }
function GatherMate2:GetNodesForZone(zone, nodeType, ignoreFilter)
	assert(nodeType == "Mining" and ignoreFilter == true, "every vein, whatever GatherMate2's filter shows")
	return pairs(self.gmdbs[nodeType][zone] or {})
end
local function GM(zone, x, y, nodeID)
	local store = zone == 11 and gmExtra or gmBase
	store[zone] = store[zone] or {}
	store[zone][Encode(x, y)] = nodeID
end

-- Your mining skill (GetProfessions / GetProfessionInfo).
local skill = { 280, 0 }
function GetProfessions() return 1 end
function GetProfessionInfo() return "Mining", 0, skill[1], 300, 0, 0, 186, skill[2] end

local own = { maps = {} }
local LG = { active = true }
local fired = {}
function LG:Fire(message) fired[message] = (fired[message] or 0) + 1 end
local LD
function LG:DataStatus() return LD and "loaded" or "pending", nil, LD end
function LG:Player() return { level = 60 } end
function LG:Listen() end
function LG:On() end
function LG:DataName(_, _, english) return english end
local E = { LootGuide = LG, modules = {}, charKey = "Me - Realm", Ticker = Ticker, Waypoints = W,
	L = setmetatable({}, { __index = function(_, key) return key end }),
	-- As EldoUI/Core/Safe.lua: PlainCall gives the first result only, PlainCallAll all of them.
	PlainCall = function(fn, ...) return (fn(...)) end, PlainCallAll = function(fn, ...) return fn(...) end,
	Plain = function(v) return v end,
}
E.media = { flat = "flat" }
function E:MapPinGroupShown() return true end
-- E.NodeSkill: the real Gathering/Skill.lua (the skills each vein needs).
local learned = { ["Thoriumvorkommen"] = "Small Thorium Vein" }   -- a German name the account saw once
E.Gathering, E.UIKit = {}, {}
function E:RegisterGlobal() end
function E:SetMinimapUpdater() end
E.GetGlobal = function(_, name)
	if name == "GatherNodes" then return own end
	if name == "gatherNodeNames" then return learned end
end
assert(loadfile(ROOT .. "EldoUI/Modules/Gathering/Skill.lua"))("EldoUI", E)
Is(E.NodeSkill.byName["Rich Thorium Vein"].rank, 275, "the stand-in reads the skills of Skill.lua")
Is(E.NodeSkill.byName["Peacebloom"].kind, "herb", "... herbs are herbs")
Is(E.NodeSkill.byName["Heavy Thorium Vein"].rank, 300, "... and Forever's own vein")

EldoUI_LootData = {}
assert(loadfile(ROOT .. "EldoUI_LootData/Gold.lua"))("EldoUI_LootData", {})
LD = EldoUI_LootData
local forever = {}
assert(loadfile(ROOT .. "EldoUI/Data/ForeverGold.lua"))("EldoUI", forever)
E.ForeverGold = forever.ForeverGold
assert(loadfile(ROOT .. "EldoUI/Modules/LootGuide/Gold.lua"))("EldoUI", E)
local G = LG.Gold
function G:EnchantingSkills() return {} end
assert(loadfile(ROOT .. "EldoUI/Modules/LootGuide/MiningLoops.lua"))("EldoUI", E)
assert(loadfile(ROOT .. "EldoUI/Modules/LootGuide/Mining.lua"))("EldoUI", E)
local M = LG.Mining
local P = LG.MiningLoops

-- Prices: none at first (vendor prices).
local prices = {}
G:SetPriceSource({
	info = function(id) return prices[id] end,
	any = function() return next(prices) ~= nil end,
	cut = function() return 0.05 end,
	market = function() return "Realm - Horde" end,
	now = function() return clock end,
})

---------------------------------------------------------------------------
-- The opens of one vein (Loot::Release)
---------------------------------------------------------------------------
Is(G.MineOpens(2, 4, nil, 175), 1 + 1 + 0.64 + 0.64 * 0.512, "2-4 opens: 2 sure, then 64 % and 51.2 %")
Near(G.MineOpens(1, 2, nil, 245), 1.64, "1-2 opens (Small Thorium): 1 sure, then 64 %")
Near(G.MineOpens(2, 3, nil, 75), 2 + 0.8 ^ (8 / 3), "2-3 opens (Lesser Bloodstone): 2 sure, then 0.8^(8/3)")
Near(G.MineOpens(1, 2, 270, 245), 1 + 0.64 + 270 / 270 / 100, "the skill adds skill / (need + 25) percent")
Is(G.MineOpens(3, 3, 300, 1), 1, "min = max: one open (not a vein)")
Is(G.MineOpens(0, 2, 300, 1), 1, "no min uses: one open (not a vein)")
Near(G.MineOpens(2, 4, 300, nil), 1 + 1 + (0.64 + 0.015) + (0.64 + 0.015) * (0.512 + 0.015),
	"no need known: the core's 175")

---------------------------------------------------------------------------
-- What a vein is worth (real loot data, vendor prices)
---------------------------------------------------------------------------
Check(G:HasMine(), "the loot data has the veins (con-8)")
local values = G:MineValues({ skill = 280 })
local rich = values.veins["Rich Thorium Vein"]
Check(rich ~= nil, "Rich Thorium Vein has a worth")
-- 1 Thorium Ore (25s at the vendor) and 0.8 Dense Stone (2.5s) per open; the gems
local perOpen = 250 + 0.8 * 250 + 0.008 * 5000 + 0.008 * 7000 + 0.029 * 2000 + 0.008 * 10000 + 0.008 * 7000 + 0.007 * 10000
Near(rich.perOpen, perOpen, "Rich Thorium: vendor copper per open")
Near(rich.opens, G.MineOpens(2, 4, 280, 275), "Rich Thorium: the opens on skill 280 (need 275)")
Near(rich.perNode, perOpen * rich.opens, "Rich Thorium: per vein = per open x opens")
Is(rich.need, 275, "the need comes from E.NodeSkill")
local heavy = values.veins["Heavy Thorium Vein"]
Check(heavy and heavy.forever, "Forever's Heavy Thorium Vein, which the loot data lacks")
Near(heavy and heavy.perOpen, 375, "... one Heavy Thorium Ore per open at Forever's 375 copper")
Is(values.veins["Copper Vein"].need, 1, "Copper Vein needs 1")
Check(values.veins["Truesilver Deposit"].perOpen >= 500, "Truesilver: at least its ore (5s) per open")
Is(G:MineValues({ skill = 280 }), values, "kept while nothing changes")
Check(G:MineValues({ skill = 281 }) ~= values, "another skill: worked out again")
local explain = G:ExplainMine("Rich Thorium Vein", { skill = 280 })
Is(explain.parts[1].id, 10620, "the tooltip's parts: Thorium Ore first")
Is(explain.low .. ":" .. explain.high, "2:4", "... with the vein's opens")
-- An auction price for Thorium Ore: per open grows by the net price over the vendor price.
prices[10620] = { usual = 1000, last = 1000, days = 5, at = clock - 60 }
G.PricesChanged()
local priced = G:MineValues({ skill = 280 }).veins["Rich Thorium Vein"]
Near(priced.perOpen - perOpen, 1000 * 0.95 - 250, "Thorium Ore at 10s: per open +7s at the net price")
prices = {}
G.PricesChanged()

---------------------------------------------------------------------------
-- The points: skill, value floor, your finds, GatherMate2's storage
---------------------------------------------------------------------------
-- Zone 10: a pocket of 8 Rich Thorium points around (0.2, 0.5) and a ring of
-- 10 Small Thorium points far away; zone 11 continues the pocket at its
-- west edge (x 0.02 of zone 11 is 80 yards east of zone 10's edge).
local function Ring(zone, cx, cy, n, radius, nodeID)
	for i = 1, n do
		local a = 2 * math.pi * i / n
		GM(zone, cx + radius * math.cos(a), cy + radius * math.sin(a), nodeID)
	end
end
Ring(10, 0.9, 0.5, 8, 0.05, 215)          -- Rich Thorium at zone 10's east edge
Ring(11, 0.08, 0.5, 8, 0.05, 215)         -- and just across the border in zone 11
Ring(10, 0.2, 0.2, 10, 0.08, 214)         -- Small Thorium far away
GM(10, 0.5, 0.9, 4201)                    -- one Heavy Thorium Vein (needs 300)
GM(10, 0.6, 0.9, 999)                     -- a node GatherMate2 does not know: left out
own.maps[10] = {
	{ x = 0.9 + 0.05, y = 0.5, n = "Rich Thorium Vein", k = "ore" },     -- on a GatherMate2 point: the same vein
	{ x = 0.3, y = 0.3, n = "Thoriumvorkommen", k = "ore" },             -- a German name of yours: Small Thorium
	{ x = 0.31, y = 0.3, n = "Peacebloom", k = "herb" },                 -- a herb: not a vein
}
-- The real data's fill (con-8): "map:cx:cy" = "places:held|kind:held,...", both continents.
do
	local maps, places, held, bad, kinds = {}, 0, 0, 0, {}
	for key, text in pairs(LD.goldMineFill or {}) do
		local m = key:match("^(%d+):%-?%d+:%-?%d+$")
		local n, h, rest = text:match("^(%d+):(%d+)|?(.*)$")
		if not (m and n) or tonumber(h) > 100 * tonumber(n) then bad = bad + 1 end
		local sum, parts = 0, 0
		for index, part in (rest or ""):gmatch("(%d+):(%d+)") do
			if not LD.goldMineKinds[tonumber(index)] then bad = bad + 1 end
			kinds[LD.goldMineKinds[tonumber(index)] or "?"] = true
			sum, parts = sum + tonumber(part), parts + 1
		end
		if n and math.abs(sum - tonumber(h)) > parts then bad = bad + 1 end
		maps[tonumber(m) or -1] = true
		places, held = places + (tonumber(n) or 0), held + (tonumber(h) or 0) / 100
	end
	Is(LD.goldMineCell, 200, "the real data: cells of 200 yards")
	Is(bad, 0, "... every cell reads, none holds more veins than places, its kinds add up to it")
	Check(kinds["Rich Thorium Vein"] and kinds["Truesilver Deposit"] and kinds["Copper Vein"], "... kinds by name")
	Check(maps[0] and maps[1] and places > 2000, "... the Eastern Kingdoms and Kalimdor, " .. places .. " places")
	Near(M.FillMean(), held / places, "... FillMean is their mean")
	Check(M.FillMean() > 0.15 and M.FillMean() < 0.35, "... a share between 0.15 and 0.35: " .. M.FillMean())
end
-- classic-db's fill (LD.goldMineFill, cells of 200 yards by north and west):
-- the cell of the pocket in zone 10 (north 2000, west -3600) holds half of
-- its places at once, a far cell a tenth; the mean of all is 6 / 20.
LD.goldMineCell = 200
LD.goldMineKinds = { "Rich Thorium Vein", "Truesilver Deposit", "Small Thorium Vein" }
LD.goldMineFill = { ["1:10:-18"] = "10:500", ["1:0:0"] = "10:100", ["1:bad"] = "1:1", ["1:5:5"] = "0:0",
	["1:15:-18"] = "10:300|1:240,2:60,9:30" }   -- a cell with its kinds (9: no such kind, left out)
Near(M.Fill(1, 3600, 2000), 0.5, "Fill: the share of the place's cell")
Near(M.Fill(1, 3600 + 190, 2000 - 190), 0.5, "... and of the cells around it (the next cell north-east)")
local fill, known = M.Fill(1, 4400, 2000)
Near(fill, 0.3, "two cells away: the mean of classic-db's places")
Is(known, false, "... and no place of classic-db near")
Near(M.Fill(0, 3600, 2000), 0.3, "another continent: the mean")
Near(M.FillMean(), 0.3, "FillMean: every place of the data (a bad key and an empty cell left out)")
do
	local share, near, mix = M.Fill(1, 3600, 3000)    -- north 3000: cell 15, west -3600: cell -18
	Near(share, 0.3, "a cell with its kinds: the share of all")
	Is(near, true, "... classic-db has places there")
	Near(mix and mix["Rich Thorium Vein"], 0.24, "... Rich Thorium 4 of its 5 veins")
	Near(mix and mix["Truesilver Deposit"], 0.06, "... Truesilver 1 of them")
	Is(mix and mix["Small Thorium Vein"], nil, "... no kind it does not name")
	local _, _, none = M.Fill(1, 3600, 2000)
	Is(none, nil, "a cell without kinds: no mix")
end
local continents, counts = M.BuildPoints(G:MineValues({ skill = 280 }), 280)
Is(counts.gatherMate, 27, "GatherMate2: every point it knows a vein for, base and storage add-on")
Is(counts.skill, 1, "Heavy Thorium (300) is above skill 280: left out")
Is(counts.own, 2, "your two ore finds")
Is(counts.duplicate, 1, "your find on a GatherMate2 point of the same vein is that point")
Is(counts.places, 28, "places: GatherMate2's 27 and your find away from them")
Is(#continents[1], 28 - 1, "places on the continent: all but the one above your skill")
Is(counts.filled, 8, "classic-db has a fill for the pocket in zone 10 only")
local inPocket, across
for _, point in ipairs(continents[1]) do
	if point.mapID == 10 and point.name == "Rich Thorium Vein" then inPocket = point end
	if point.mapID == 11 then across = point end
end
Near(inPocket and inPocket.p, 0.5, "a place in the pocket holds a vein as often as classic-db fills its cell")
Near(across and across.p, 0.3, "a place classic-db has nothing near: the mean")
Check(inPocket and inPocket.t > M.MOUNT, "mining a vein takes the mount and the opens")
-- A place of two kinds: GatherMate2 keeps a point for each.
do
	local rich, small, heavy = values.veins["Rich Thorium Vein"], values.veins["Small Thorium Vein"],
		values.veins["Heavy Thorium Vein"]
	GM(10, 0.9, 0.42, 214)                 -- 120 yards south of the pocket's ring: Small Thorium ...
	GM(10, 0.9005, 0.4205, 215)            -- ... and Rich Thorium 3 yards from it: one place
	GM(10, 0.8502, 0.5, 4201)              -- Heavy Thorium a yard from the ring's Rich Thorium at (0.85, 0.5)
	local all, c = M.BuildPoints(G:MineValues({ skill = 280 }), 280)
	Is(c.places, 29, "two points 3 yards apart are one place, the Heavy Thorium on a place is that place")
	local mixed, withHeavy
	for _, point in ipairs(all[1]) do
		if #point.kinds == 2 then mixed = point end
		if point.mapID == 10 and math.abs(point.x - 0.85) < 1e-6 and math.abs(point.y - 0.5) < 1e-6 then withHeavy = point end
	end
	Near(mixed and mixed.p, 0.5, "a place holds one vein at a time: its fill, not one per kind")
	Near(mixed and mixed.g, (rich.perNode + small.perNode) / 2, "... worth the mean of its kinds")
	Is(mixed and mixed.name, "Rich Thorium Vein", "... named by its best kind")
	Is(mixed and mixed.kinds[2].name, "Small Thorium Vein", "... its kinds best first")
	Near(mixed and mixed.t, M.MOUNT + M.OPEN * (rich.opens + small.opens) / 2, "... the mean opens")
	Near(withHeavy and withHeavy.p, 0.5 * 1 / 2, "a kind above your skill: the place holds one you mine half of the time")
	Near(withHeavy and withHeavy.g, rich.perNode, "... worth the kind you mine")
	Is(#(withHeavy and withHeavy.kinds or {}), 1, "... only the kinds you mine")
	local _, c300 = M.BuildPoints(G:MineValues({ skill = 300 }), 300)
	Is(c300.skill, 0, "at 300: no place above your skill")
	Check(heavy and heavy.need == 300, "Heavy Thorium needs 300")
	-- The stop's title names the most likely gold of its kinds.
	Is(M.StopTitle({ stops = { { members = { mixed } } } }, 1), "Mining 1/1: Rich Thorium Vein", "StopTitle: the best kind's share")
	gmBase[10][Encode(0.9, 0.42)], gmBase[10][Encode(0.9005, 0.4205)], gmBase[10][Encode(0.8502, 0.5)] = nil, nil, nil
end
-- GatherMate2 keeps no Truesilver next to Rich Thorium (rare_spawns): a
-- place gets the rare kinds back that classic-db's cell names, by its shares.
do
	local rich, truesilver = values.veins["Rich Thorium Vein"], values.veins["Truesilver Deposit"]
	GM(10, 0.9, 0.25, 215)                  -- Rich Thorium at north 3000, west -3600: the cell with its kinds
	GM(10, 0.3, 0.75, 214)                  -- Small Thorium in a cell without kinds: nothing to add
	local all, c = M.BuildPoints(G:MineValues({ skill = 280 }), 280)
	Is(c.rare, 1, "one place gets GatherMate2's rare kind back")
	local place
	for _, point in ipairs(all[1]) do
		if point.mapID == 10 and math.abs(point.y - 0.25) < 1e-6 then place = point end
	end
	Is(#(place and place.kinds or {}), 2, "... Rich Thorium and Truesilver")
	Near(place and place.p, 0.3, "... the cell's fill, both kinds")
	local share = {}
	for _, kind in ipairs(place and place.kinds or {}) do share[kind.name] = kind.share end
	Near(share["Rich Thorium Vein"], 0.8, "... Rich Thorium by its share of the cell")
	Near(share["Truesilver Deposit"], 0.2, "... Truesilver by its share")
	Near(place and place.g, 0.8 * rich.perNode + 0.2 * truesilver.perNode, "... worth both by their shares")
	gmBase[10][Encode(0.9, 0.25)], gmBase[10][Encode(0.3, 0.75)] = nil, nil
end
-- Dungeons and raids are left out; a zone of the map API on another continent is in.
do
	GM(12, 0.5, 0.5, 215)
	GM(13, 0.5, 0.5, 215)
	local all, c = M.BuildPoints(G:MineValues({ skill = 280 }), 280)
	Is(c.dungeon, 1, "a vein in a dungeon: left out")
	Is(#(all[530] or {}), 1, "a vein in a zone of another continent: in")
	Is(M.OpenWorld(12, 389), false, "OpenWorld: a dungeon is not")
	Is(M.OpenWorld(10, 1), true, "... Kalimdor is")
	gmBase[12], gmBase[13] = nil, nil
end
-- The value floor: with Thorium at its vendor price Copper is worth far below 10 %.
GM(10, 0.5, 0.5, 201)
local _, low = M.BuildPoints(G:MineValues({ skill = 280 }), 280)
Is(low.low, 1, "Copper Vein below MIN_SHARE of the best vein: left out")
gmBase[10][Encode(0.5, 0.5)] = nil

---------------------------------------------------------------------------
-- Planning
---------------------------------------------------------------------------
-- The planner alone: a ring of 10 stops with gold, one far stop.
do
	local pts = {}
	for i = 1, 10 do
		local a = 2 * math.pi * i / 10
		pts[#pts + 1] = { X = 300 * math.cos(a), Y = 300 * math.sin(a), p = 0.3, g = 1000, t = 10 }
	end
	pts[#pts + 1] = { X = 5000, Y = 0, p = 0.3, g = 1000, t = 10 }
	pts[#pts + 1] = { X = 310, Y = 5, p = 0.3, g = 1000, t = 10 }   -- 11 yards from the ring's point at (300, 0)
	local stops = P.Loops.MergeStops(pts, 25)
	Is(#stops, 11, "MergeStops: points within 25 yards are one stop")
	local merged
	for _, s in ipairs(stops) do if #s.members == 2 then merged = s end end
	Near(merged and merged.v, 0.6, "a stop of two places: the veins they hold on the mean")
	Near(merged and merged.w, 0.6 * 1000, "... its gold per lap")
	local seeds = {}
	for i = 1, #stops do seeds[i] = i end
	local opts = { lmin = 1000, lmax = 2500, speed = 11.2, path = 1.2, respawn = 300, corridor = 35, count = 3,
		overlap = 0.3 }
	local loops = P.Loops.Plan(stops, seeds, opts)
	Check(#loops >= 1, "a loop through the ring")
	local best = loops[1]
	local far = false
	for _, s in ipairs(best.stops) do if s.X > 4000 then far = true end end
	for _, pk in ipairs(best.pickups) do if pk.stop.X > 4000 then far = true end end
	Check(not far, "the far stop is not on the loop")
	Check(best.length >= 1000 and best.length <= 2500 * 1.01, "the ring's length within lmin and lmax")
	local hour = math.max(best.seconds, 300)
	Near(best.rate, best.gold * 3600 / hour, "gold per hour = gold per lap x 3600 / max(lap, respawn)")
	Near(best.seconds, best.riding + best.mining, "a lap: riding and mining")
	-- A short lap: the respawn limits it.
	opts.speed = 1000
	P.Loops.Evaluate(best, opts)
	Is(best.limit, "respawn", "a lap shorter than the respawn: the respawn limits")
	Near(best.rate, best.gold * 12, "... gold per hour = 12 laps of 300 s")
end

-- Clipping on the minimap
assert(loadfile(ROOT .. "EldoUI/Modules/LootGuide/MiningMap.lua"))("EldoUI", E)
do
	local a, b, c, d = M.ClipSquare(-100, 0, 100, 0, 50)
	Is(("%g %g %g %g"):format(a, b, c, d), "-50 0 50 0", "square: a line through the middle ends at the edges")
	Is(M.ClipSquare(60, 60, 100, 100, 50), nil, "square: a line outside is nil")
	a, b, c, d = M.ClipSquare(10, 10, 20, 20, 50)
	Is(("%g %g %g %g"):format(a, b, c, d), "10 10 20 20", "square: a line inside stays")
	a, b, c, d = M.ClipCircle(-100, 0, 100, 0, 50)
	Is(("%g %g %g %g"):format(a, b, c, d), "-50 0 50 0", "circle: through the middle")
	Is(M.ClipCircle(40, 40, 100, 40, 50), nil, "circle: past the edge (40, 40 is outside r 50)")
	a = M.ClipCircle(0, 0, 0, 0, 50)
	Is(a, 0, "circle: a point inside")
	local rect = M.MapRect(11)
	local x, y = M.MapXY(rect, -(-4000 - 0.25 * 4000), 4000 - 0.75 * 4000)
	Near(x, 0.25, "the world map's inverse rectangle: x")
	Near(y, 0.75, "... and y")
end

-- The whole plan on the stand-in zones.
local opts = { speed = "mount60", length = "short", skill = 280 }
local result = M:RankNow(opts)
Check(result and #result.entries >= 1, "loops on the stand-in continent")
local top = result.entries[1]
local zones = {}
for _, z in ipairs(top.zones) do zones[z] = true end
Check(zones[10] and zones[11], "the best loop crosses into the neighbouring zone (the Rich Thorium on both sides)")
Is(top.veins[1].name, "Rich Thorium Vein", "its veins: Rich Thorium first")
Is(top.group, "top", "the best loop is a top spot")
Check(top.rate > 0 and top.veinsPerHour > 0, "gold and veins per hour")
local kinds = 0
for _, vein in ipairs(top.veins) do kinds = kinds + vein.count end
Near(kinds, top.value, "its veins by kind add up to the veins per lap")
Check(top.fill > 0.3 and top.fill < 0.5, "its fill: the mean of its places (the pocket 0.5, across the border 0.3)")
Is(top.places, #top.stops + #top.pickups, "... one place per stop here")
for i = 2, #result.entries do
	Check(P.Loops.Overlap(result.entries[i], top) <= M.OVERLAP, "loop " .. i .. " shares at most OVERLAP with the best")
end
Is(M:RankNow(opts), result, "the same options: the same list")
Check(M:RankNow({ speed = "foot", length = "short", skill = 280 }) ~= result, "another speed: planned again")
Check(M:RankNow({ speed = "mount60", length = "long", skill = 280 }) ~= result, "another lap length: planned again")
M:Invalidate()
Check(M:RankNow(opts) ~= result, "new veins: planned again")
Is(fired.mining, 1, "... and the page hears of it")
local professions = GetProfessions
GetProfessions = function() return nil end
local noSkill = M:RankNow({ speed = "mount60", length = "short" })
GetProfessions = professions
Check(noSkill and noSkill.noSkill and #noSkill.entries == 0, "without Mining: nothing ranks")
Is(noSkill and noSkill.sources.skill, 28, "... every place, GatherMate2's and yours, needs a skill you lack")

-- A few milliseconds per frame, and not in combat.
M:Invalidate()
msStep = 1                -- a millisecond per checkpoint: the budget ends after a few
local got
Is(M:Rank(opts, function(r) got = r end), nil, "a new plan: not at once")
Is(M:Status(), "planning", "... planning")
combat = true
Frame()
Is(M:Status(), "combat", "in combat: it waits")
combat = false
local frames = 0
while not got and frames < 100000 do
	Frame()
	frames = frames + 1
end
Check(got ~= nil, "the plan ends")
Check(frames > 1, "over more than one frame (" .. frames .. ")")
Is(M:Status(), "idle", "then idle")
Is(subs["LootGuide:miningPlan"], nil, "and its tick ends")
msStep = 0.01
local again
Is(M:Rank(opts, function(r) again = r end), got, "asked again: at once")
Is(again, got, "... with the callback")

-- Your live skill is planned for at the highest need of a vein at it: a
-- skill-up between two needs plans nothing again.
do
	Is(M.SkillStep(280), 275, "SkillStep: 280 plans for Rich Thorium's 275")
	Is(M.SkillStep(274), 245, "... 274 for Small Thorium's 245")
	Is(M.SkillStep(nil), nil, "... no skill: none")
	Is(M.SkillStep(305), 300, "... 305 for Forever's Heavy Thorium (300)")
	skill[1] = 300
	local _, at300 = M.BuildPoints(G:MineValues(M:Options({})), M:Options({}).skill)
	Is(M:Options({}).skill, 300, "live 300: planned for 300")
	Is(at300.skill, 0, "... Heavy Thorium is in")
	skill[1] = 281
	local o = M:Options({ speed = "mount60", length = "short" })
	Is(o.skill, 275, "Options: the live skill stepped down")
	Is(o.liveSkill, 281, "... and the live one")
	local at281 = M:RankNow({ speed = "mount60", length = "short" })
	skill[1] = 283
	Is(M:RankNow({ speed = "mount60", length = "short" }), at281, "a skill-up below the next need: the same list")
	Is(at281.liveSkill, 283, "... the result knows the live skill of now")
	Is(M:Options({ skill = 281 }).skill, 281, "a skill asked for is taken as it is")
	skill[1] = 280
end

-- The places and stops stay for another speed or lap length; new veins make them again.
do
	local builds = 0
	local build = M.BuildPoints
	M.BuildPoints = function(...) builds = builds + 1 return build(...) end
	M:Invalidate()
	M:RankNow({ speed = "mount60", length = "short", skill = 280 })
	M:RankNow({ speed = "foot", length = "long", skill = 280 })
	Is(builds, 1, "another speed and length: the same places")
	M:RankNow({ speed = "foot", length = "long", skill = 260 })
	Is(builds, 2, "another skill: the places again")
	M:Invalidate()
	M:RankNow({ speed = "foot", length = "long", skill = 260 })
	Is(builds, 3, "new veins: the places again")
	M.BuildPoints = build
end

-- A plan that fails: the page hears of it (and the next Rank tries again).
do
	local build, handler = M.BuildPoints, geterrorhandler
	local problems = 0
	geterrorhandler = function() return function() problems = problems + 1 end end
	M.BuildPoints = function() error("broken") end
	M:Invalidate()
	local failed
	Is(M:Rank(opts, function(r) failed = r end), nil, "a plan that will fail: not at once")
	Frame()
	Check(failed and failed.failed and #failed.entries == 0, "it fails: the callback gets a failed result")
	Is(problems, 1, "... the error goes to the error handler")
	Is(M:Status(), "idle", "... and nothing plans")
	M.BuildPoints, geterrorhandler = build, handler
	local fine
	M:Rank(opts, function(r) fine = r end)
	for _ = 1, 100000 do if fine then break end Frame() end
	Check(fine and not fine.failed, "the next Rank plans again")
end

-- Without the Ticker the plan runs a step per C_Timer frame (in combat it waits).
do
	local ticker = E.Ticker
	E.Ticker = nil
	M:Invalidate()
	local done
	M:Rank(opts, function(r) done = r end)
	combat = true
	Run(0)
	Is(done, nil, "C_Timer, in combat: it waits")
	combat = false
	Run(0)
	Check(done ~= nil, "C_Timer: then the plan ends")
	E.Ticker = ticker
end

---------------------------------------------------------------------------
-- Following a loop
---------------------------------------------------------------------------
local entry = got.entries[1]
-- You stand at the loop's third stop.
local third = entry.stops[3]
player = { third.main.mapID, third.main.x, third.main.y }
Check(M:Start(entry), "start following")
local e, index = M:Active()
Is(e, entry, "the loop followed")
Is(index, 3, "the nearest stop first")
local uid = W.arrow
Check(W.points[uid] and W.points[uid].opts.quiet and W.points[uid].opts.persistent == false, "a quiet waypoint, not saved")
Is(M:Shown(), entry, "the loop is on the maps")
Frame()   -- within ADVANCE: on to the next stop
local _, after = M:Active()
Is(after, 4, "at the stop: on to the next one")
Is(Count(W.points), 1, "one waypoint at a time (the old one is gone)")
-- Far away: nothing moves.
player = { 10, 0.5, 0.1 }
Frame()
local _, still = M:Active()
Is(still, 4, "far from the stop: the arrow stays")
M:Skip(#entry.stops - 3)
local _, wrapped = M:Active()
Is(wrapped, 1, "the loop goes round")
-- The waypoint removed by you while far away: the loop ends.
W.points[W.arrow] = nil
Frame()
Is(M:Active(), nil, "your waypoint removed: the loop ends")
Is(subs["LootGuide:miningFollow"], nil, "... and its tick")
M:Preview(entry)
Is(M:Shown(), entry, "a preview shows the loop without the arrow")
Is(M:Active(), nil, "... and follows nothing")
M:Preview(nil)
do
	local other = got.entries[2]
	M:Start(entry)
	M:Preview(other)
	Is(M:Shown(), other, "following one and previewing another: the maps show the preview")
	M:Preview(nil)
	Is(M:Shown(), entry, "... the preview gone: the one followed")
	M:Stop()
	local copy = {}
	for k, v in pairs(entry) do copy[k] = v end
	Check(M.Same(entry, copy), "Same: a new plan's entry of the same loop")
	Check(not M.Same(entry, other), "... not another loop")
	local sameSeed = 0
	for _, e in ipairs(M:RankNow({ speed = "mount60", length = "long", skill = 280 }).entries) do
		if M.Same(entry, e) then sameSeed = sameSeed + 1 end
	end
	Is(sameSeed, 0, "... nor a loop of another lap length from the same seed")
	Check(not M.Same(entry, nil), "... nor none")
end

---------------------------------------------------------------------------
-- Drawing: the minimap and the world map (stand-in frames)
---------------------------------------------------------------------------
do
	local function Region(kind)
		local r = { kind = kind, shown = false }
		function r:Show() self.shown = true end
		function r:Hide() self.shown = false end
		function r:SetThickness(w) self.width = w end
		function r:SetColorTexture(...) self.color = { ... } end
		function r:SetStartPoint(_, _, x, y) self.x1, self.y1 = x, y end
		function r:SetEndPoint(_, _, x, y) self.x2, self.y2 = x, y end
		function r:SetTexture() end
		function r:SetSize(w) self.size = w end
		function r:SetVertexColor(...) self.color = { ... } end
		function r:ClearAllPoints() end
		function r:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
		return r
	end
	local function Frame()
		local f = { level = 1, lines = nil, dots = nil, made = {} }
		function f:SetAllPoints() end
		function f:SetFrameLevel(level) self.level = level end
		function f:GetFrameLevel() return self.level end
		function f:CreateLine() local r = Region("line") self.made[#self.made + 1] = r return r end
		function f:CreateTexture() local r = Region("dot") self.made[#self.made + 1] = r return r end
		return f
	end
	local function Shown(frame, kind)
		local list = {}
		for _, r in ipairs(frame.made) do if r.kind == kind and r.shown then list[#list + 1] = r end end
		return list
	end
	local made = {}
	CreateFrame = function() local f = Frame() made[#made + 1] = f return f end
	Minimap = Frame()
	local updater
	function E:SetMinimapUpdater(_, want, fn) updater = want and fn or nil end
	function E:CurrentMinimapView(north, west, _, into)
		local view = into or {}
		view.north, view.west, view.half, view.radius, view.square, view.same = north, west, 70, 400, false, false
		return view
	end
	function E:MinimapOffset(view, north, west, clamp)
		local px, py = (view.west - west) / view.radius * view.half, (north - view.north) / view.radius * view.half
		local m = math.sqrt(px * px + py * py)
		local outside = m > view.half
		if outside and clamp then px, py = px * view.half / m, py * view.half / m end
		return px, py, outside
	end
	local canvas = Frame()
	function canvas:GetSize() return 1000, 800 end
	local follower
	WorldMapFrame = { GetCanvas = function() return canvas end, IsShown = function() return true end,
		GetMapID = function() return 10 end, GetCanvasScale = function() return 2 end }
	function E:FollowMap(_, f) follower = f f.RefreshAllData() return true end
	local loop = got.entries[1]
	player = { loop.stops[1].main.mapID, loop.stops[1].main.x, loop.stops[1].main.y }
	M:Start(loop)
	Check(follower ~= nil, "the world map: followed once a loop shows")
	Check(updater ~= nil, "the minimap: an updater while a loop shows")
	-- The world map at zone 10: the ring as lines, the stops and side stops as dots.
	local layer = made[1]
	follower.OnMapChanged()
	local lines, dots = Shown(layer, "line"), Shown(layer, "dot")
	Is(#lines, #loop.stops, "the world map: one line per ring segment")
	Is(#dots, #loop.stops + #loop.pickups, "... a dot per stop and side stop")
	local rect = M.MapRect(10)
	local x, y = M.MapXY(rect, loop.stops[1].X, loop.stops[1].Y)
	Near(lines[1].x1, x * 1000, "... the first stop's place on the canvas: x")
	Near(lines[1].y1, -y * 800, "... and y (down from the top)")
	Near(lines[1].width, 3 / 2, "... lines as wide on screen at any zoom (width / canvas scale)")
	local big = 0
	for _, d in ipairs(dots) do if d.size > big then big = d.size end end
	Near(big, 7 * 1.8 / 2, "... the stop the arrow points at is the larger dot")
	-- Following one and previewing another: the preview's stops show, none of them as the arrow's.
	M:Preview(got.entries[2])
	follower.OnMapChanged()
	local biggest = 0
	for _, d in ipairs(Shown(layer, "dot")) do if d.size > biggest then biggest = d.size end end
	Near(biggest, 7 / 2, "a preview while following: no stop of it is the arrow's")
	M:Preview(nil)
	follower.OnMapChanged()
	-- Another continent's map: nothing.
	WorldMapFrame.GetMapID = function() return 999 end
	follower.OnMapChanged()
	Is(#Shown(layer, "line"), 0, "the world map elsewhere: no lines")
	WorldMapFrame.GetMapID = function() return 10 end
	-- The minimap: what lies within its edge.
	local continent, north, west = WorldPos(player[1], player[2], player[3])
	updater({ continent = continent, north = north, west = west, view = {}, hybrid = false })
	local mini
	for _, f in ipairs(made) do if f ~= layer and #f.made > 0 then mini = f end end
	Check(mini ~= nil, "the minimap: a layer of its own")
	local inside = true
	for _, line in ipairs(Shown(mini, "line")) do
		for _, p in ipairs({ { line.x1, line.y1 }, { line.x2, line.y2 } }) do
			if math.sqrt(p[1] * p[1] + p[2] * p[2]) > 70 + 1e-6 then inside = false end
		end
	end
	Check(#Shown(mini, "line") >= 1 and inside, "the minimap: the ring's lines, cut at its round edge")
	-- Another continent: nothing on the minimap.
	updater({ continent = 2, north = 0, west = 0, view = {}, hybrid = false })
	Is(#Shown(mini, "line"), 0, "the minimap on another continent: no lines")
	M:Stop()
	Is(updater, nil, "no loop shown: the minimap updater goes")
	Is(#Shown(layer, "line"), 0, "... and the world map's lines")
	WorldMapFrame, Minimap, CreateFrame = nil, nil, nil
end

---------------------------------------------------------------------------
-- GatherMate2's messages
---------------------------------------------------------------------------
do
	local handlers = {}
	local ace = { Embed = function(_, target)
		function target:RegisterMessage(message, fn) handlers[message] = fn end
		function target:UnregisterMessage(message) handlers[message] = nil end
	end }
	LibStub = setmetatable({}, { __call = function(_, name) return name == "AceEvent-3.0" and ace or nil end })
	LG:OnEnableMining()
	Check(handlers.GatherMate2NodeAdded and handlers.GatherMate2ConfigChanged and handlers.GatherMate2Cleanup,
		"listens to GatherMate2's finds, its imports and cleanups")
	Is(handlers.GatherMate2Cleared, nil, "... and not to a message it does not send")
	local function Send(message, ...) handlers[message](message, ...) end
	M:Invalidate()
	local before = M:RankNow(opts)
	local heard = fired.mining
	-- You mine a vein it knows: it removes the points there and adds the one you mined.
	Send("GatherMate2NodeDeleted", 10, "Mining", 1, "Rich Thorium Vein")
	Send("GatherMate2NodeAdded", 10, "Mining", 2, "Rich Thorium Vein")
	Send("GatherMate2NodeAdded", 10, "Herb Gathering", 3, "Peacebloom")
	Run(2)
	Is(M.Drift(), 0, "a vein mined again, a herb: nothing changes")
	Is(M:RankNow(opts), before, "... the same list")
	Send("GatherMate2NodeAdded", 10, "Mining", 4, "Rich Thorium Vein")
	Run(2)
	Is(M.Drift(), 1, "a new vein: it counts")
	Is(fired.mining, heard, "... and waits for more")
	Is(M:RankNow(opts), before, "... the list stays")
	local fresh
	M:Rank(opts, function(r) fresh = r end, true)
	for _ = 1, 100000 do if fresh then break end Frame() end
	Check(fresh ~= nil and fresh ~= before, "the page shown: planned with it")
	Is(M.Drift(), 0, "... and nothing waits")
	for i = 1, M.DRIFT do Send("GatherMate2NodeAdded", 11, "Mining", 100 + i, "Rich Thorium Vein") end
	Run(2)
	Is(fired.mining, heard + 1, "DRIFT new veins: planned again")
	Send("GatherMate2ConfigChanged")
	Send("GatherMate2Cleanup")
	Run(2)
	Is(fired.mining, heard + 2, "an import or a cleanup: planned again, once")
	LG:OnDisableMining()
	Is(handlers.GatherMate2NodeAdded, nil, "off: it stops listening")
	LibStub = nil
end

---------------------------------------------------------------------------
-- The real data's time: many points, the plan in pieces
---------------------------------------------------------------------------
gmBase[10], gmExtra[11] = {}, {}
math.randomseed(7)
for zone = 10, 11 do
	for _ = 1, 600 do
		local id = ({ 214, 215, 208, 206, 217 })[math.random(5)]
		GM(zone, math.random() * 0.98 + 0.01, math.random() * 0.98 + 0.01, id)
	end
end
M:Invalidate()
local t0 = os.clock()
local big = M:RankNow({ speed = "mount60", length = "medium", skill = 300 })
local took = (os.clock() - t0) * 1000
Check(big and #big.entries >= 3, "1200 points: loops in both zones")
print(("plan of 1200 points in two zones: %.0f ms (%d loops)"):format(took, big and #big.entries or 0))
Check(took < 20000, "the plan stays within 20 s of CPU offline")

print(("%d checks passed, %d failed"):format(passed, failed))
if not PROFILE then os.exit(failed == 0 and 0 or 1) end
