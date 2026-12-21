-- EldoUI Loot Guide: the mining routes of the gold farm guide (the Gold
-- page's switch Mobs | Fishing | Mining).
--
--   LG.Mining:Rank(opts, fn, fresh)  the loops by gold per hour,
--                              fn(result); the plan takes a few
--                              milliseconds per frame and waits in combat,
--                              then the result is kept until the veins, the
--                              prices, the skill planned for or the options
--                              change (fresh: the new veins of GatherMate2
--                              count now); result.failed: the plan failed
--   LG.Mining:RankNow(opts)    the same at once (tests)
--   LG.Mining:Status()         "idle" | "planning" | "combat", zones done, zones
--   LG.Mining:Options(opts)    the planning options with their defaults
--   LG.Mining:Sources()        the counts of the last plan: gatherMate (its
--                              points), gatherMateLoaded, own (your finds),
--                              places, used (the places in the routes),
--                              filled (those classic-db has a fill for),
--                              rare (those given rare kinds back), and why
--                              the others were left out (skill, low,
--                              unknown, duplicate, place, dungeon)
--   LG.Mining:Start(entry)     follow a loop: the Waypoints arrow points at
--                              the next stop, the loop is on the world map
--                              and the minimap (MiningMap.lua)
--   LG.Mining:Stop(), :Skip(step), :Active() -> entry, stop index
--   LG.Mining:Preview(entry)   only show a loop on the maps (nil: none)
--   LG.Mining:Shown()          the loop on the maps (followed or previewed)
--   LG.Mining:Invalidate()     plan again on the next Rank
--
-- Where the veins come from: GatherMate2's mining database (its own finds
-- and what was imported into it, such as GatherMate2_Data: /gathermate,
-- Import, Mining, Merge) through its API (GetNodesForZone with every vein,
-- whatever its own filter shows), and the ore of the Gathering module (your
-- own finds). Nothing is written to either.
--
-- The model (BAUPLAN of the gold guide, mining): GatherMate2 keeps a point
-- per kind of vein found at a place (and no rare kind next to a common
-- one, M.RARE): points within SPOT yards are one place, which holds one
-- vein at a time. A place holds a vein as often as classic-db's pools fill
-- the places around it (LD.goldMineFill: 0.17 in the Eastern Kingdoms,
-- 0.33 in Kalimdor on the mean), each kind by its share there, and gets
-- the rare kinds back that classic-db has there; dungeons and raids are
-- left out. A vein is worth what LG.Gold:MineValues says for the skill
-- planned for (each open at your prices, the opens the core gives; your
-- skill stepped down to the highest need of a vein, M.SkillStep); mining
-- one takes MOUNT seconds (off and on the mount) and OPEN seconds per open.
-- A vein you mined comes back after RESPAWN seconds. Places within MERGE
-- yards are one stop. The loops come from MiningLoops.lua (taken from
-- GatherRoutes, MIT): seeds in each zone, rings through the stops of that
-- zone and of the zones next to it, ranked by gold per hour; the riding is
-- the ring's yards x PATH at your speed. Veins you cannot mine yet (their
-- skill above yours) and veins worth less than MIN_SHARE of your best are
-- left out. The places and stops stay for another speed or lap length; an
-- import or cleanup in GatherMate2 plans again, its new veins as you mine
-- once DRIFT have come in or when the page shows next.
local _, E = ...
local LG = E.LootGuide
local L = E.L

local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt
local unpack = unpack
local EMPTY = {}

local M = {}
LG.Mining = M

M.LIVE = 0.25           -- share of the time a place holds a vein without LD.goldMineFill (classic-db's mean: 0.24)
M.SPOT = 10             -- yards: points this close are one place (GatherMate2 keeps one point per kind)
M.FILL_NEAR = 1         -- cells of LD.goldMineFill around a place's own that give its fill
M.RESPAWN = 300         -- seconds until a mined vein is back (classic-db: 300 for veins)
M.MERGE = 25            -- yards: points this close are one stop
M.CORRIDOR = 35         -- yards: a stop this close to the ring is a short detour, not a stop of the ring
M.PATH = 1.2            -- yards ridden per yard of straight line
M.OPEN = 4              -- seconds per open (the cast and the loot)
M.MOUNT = 4             -- seconds per vein: off the mount and on again
M.MIN_SHARE = 0.1       -- a vein counts from this share of your best vein's worth on
M.COUNT = 3             -- loops per zone
M.OVERLAP = 0.3         -- loops may share at most this share of their stops
M.MAX_ENTRIES = 30      -- loops in the list
M.BUDGET = 6            -- milliseconds per frame while planning
M.ADVANCE = 25          -- yards: the arrow moves on to the next stop
M.SPEEDS = { foot = 7, mount60 = 11.2, mount100 = 14 }   -- yards per second
M.SPEED_ORDER = { "foot", "mount60", "mount100" }
M.LENGTHS = { short = { 3, 5 }, medium = { 6, 10 }, long = { 10, 16 } }   -- minutes of riding per lap
M.LENGTH_ORDER = { "short", "medium", "long" }
M.MOUNT_LEVEL = 40      -- from this level the default speed is the 60 % mount

-- GatherMate2's mining node IDs (Constants.lua) -> the English vein name.
M.GM2_VEINS = {
	[201] = "Copper Vein", [202] = "Tin Vein", [203] = "Iron Deposit", [204] = "Silver Vein", [205] = "Gold Vein",
	[206] = "Mithril Deposit", [207] = "Ooze Covered Mithril Deposit", [208] = "Truesilver Deposit",
	[209] = "Ooze Covered Silver Vein", [210] = "Ooze Covered Gold Vein", [211] = "Ooze Covered Truesilver Deposit",
	[212] = "Ooze Covered Rich Thorium Vein", [213] = "Ooze Covered Thorium Vein", [214] = "Small Thorium Vein",
	[215] = "Rich Thorium Vein", [217] = "Dark Iron Deposit", [218] = "Lesser Bloodstone Deposit",
	[219] = "Incendicite Mineral Vein", [220] = "Indurium Mineral Vein", [4201] = "Heavy Thorium Vein",
}

local function Planner()
	return LG.MiningLoops
end

local function Gold()
	return LG.Gold
end

local function WP()
	return E.Waypoints
end

local function Now()
	return (debugprofilestop and debugprofilestop()) or (GetTime and GetTime() * 1000) or 0
end

---------------------------------------------------------------------------
-- Options
---------------------------------------------------------------------------
-- The skill the routes are planned for: the highest need of a vein
-- (E.NodeSkill) at your skill, so a skill-up between two needs plans
-- nothing again (the opens it gives differ by a few hundredths).
function M.SkillStep(skill)
	if type(skill) ~= "number" then return skill end
	local best
	-- byName: Forever's own veins (Heavy Thorium, 300) are only there.
	for _, info in pairs(E.NodeSkill and E.NodeSkill.byName or EMPTY) do
		local need = info.kind == "ore" and info.rank
		if type(need) == "number" and need <= skill and (not best or need > best) then best = need end
	end
	return best or skill
end

-- opts: speed ("foot" | "mount60" | "mount100"; default by your level),
-- length ("short" | "medium" | "long"; default medium), skill (default your
-- live mining skill stepped down by M.SkillStep, liveSkill the live one;
-- nil without Mining), and for tests cut and factors.
function M:Options(opts)
	local out = {}
	for k, v in pairs(opts or {}) do out[k] = v end
	if not M.SPEEDS[out.speed] then
		local level = LG.Player and LG:Player().level
		out.speed = (type(level) == "number" and level >= M.MOUNT_LEVEL) and "mount60" or "foot"
	end
	if not M.LENGTHS[out.length] then out.length = "medium" end
	local live = not tonumber(out.skill)
	local G = Gold()
	if G and G.MineOptions then out = G:MineOptions(out) end
	if live then out.liveSkill, out.skill = out.skill, M.SkillStep(out.skill) end
	return out
end

---------------------------------------------------------------------------
-- Sources: GatherMate2 and your own finds
---------------------------------------------------------------------------
local function GatherMate()
	local gm = rawget(_G, "GatherMate2")
	if type(gm) == "table" and type(gm.GetNodesForZone) == "function" then return gm end
end
M.GatherMate = GatherMate

-- The zones GatherMate2 has mining data for: its base storage and every
-- storage add-on's (GatherMate2:RegisterStorage).
local function GatherMateZones(gm)
	local zones = {}
	local db = type(gm.gmdbs) == "table" and gm.gmdbs["Mining"]
	local function Take(storage)
		if type(storage) ~= "table" then return end
		for zone, nodes in pairs(storage) do
			if type(zone) == "number" and type(nodes) == "table" then zones[zone] = true end
		end
	end
	if type(db) == "table" then
		Take(rawget(db, "__gm2_base_storage"))
		local map = rawget(db, "__gm2_storage_map")
		for _, storage in pairs(type(map) == "table" and map or {}) do Take(storage) end
		if not rawget(db, "__gm2_base_storage") then Take(db) end
	end
	Take(rawget(_G, "GatherMate2MineDB"))
	local list = {}
	for zone in pairs(zones) do list[#list + 1] = zone end
	table.sort(list)
	return list
end

-- GatherMate2's coordinate: floor(x * 10000 + 0.5) * 1000000 + floor(y * 10000 + 0.5) * 100 (+ a level).
function M.DecodeCoord(coord)
	return floor(coord / 1000000) / 10000, floor(coord % 1000000 / 100) / 10000
end

-- Every mining point GatherMate2 has: fn(uiMapID, x, y, englishName, nodeID),
-- zone by zone and each zone's points by their coordinate (the same order
-- every time); checkpoint between two zones. Returns how many.
local function EachGatherMate(fn, checkpoint)
	local gm = GatherMate()
	if not gm then return 0, false end
	local count = 0
	for _, zone in ipairs(GatherMateZones(gm)) do
		local ok, iter, state, first = pcall(gm.GetNodesForZone, gm, zone, "Mining", true)
		if ok and type(iter) == "function" then
			local ok2, problem = pcall(function()
				local coords, ids = {}, {}
				for coord, nodeID in iter, state, first do
					if type(coord) == "number" and M.GM2_VEINS[nodeID] then
						coords[#coords + 1] = coord
						ids[coord] = nodeID
					end
				end
				table.sort(coords)
				for _, coord in ipairs(coords) do
					local x, y = M.DecodeCoord(coord)
					if x > 0 and x < 1 and y > 0 and y < 1 then
						count = count + 1
						fn(zone, x, y, M.GM2_VEINS[ids[coord]], ids[coord])
					end
				end
			end)
			if not ok2 and geterrorhandler then geterrorhandler()(problem) end
		end
		if checkpoint then checkpoint() end
	end
	return count, true
end

-- Your own ore finds (the Gathering module's store): fn(uiMapID, x, y, englishName).
local function EachOwn(fn)
	local store = E.GetGlobal and E:GetGlobal("GatherNodes")
	local maps = type(store) == "table" and type(store.maps) == "table" and store.maps or {}
	local nodes = E.NodeSkill
	local count = 0
	for mapID, list in pairs(maps) do
		if type(mapID) == "number" and type(list) == "table" then
			for _, node in ipairs(list) do
				if type(node) == "table" and node.k == "ore" and type(node.x) == "number" and type(node.y) == "number" then
					local info = nodes and nodes.Find and nodes:Find(node.n)
					if info and info.kind == "ore" then
						count = count + 1
						fn(mapID, node.x, node.y, info.name)
					end
				end
			end
		end
	end
	return count
end

local sources
function M:Sources()
	return sources or { gatherMate = 0, gatherMateLoaded = GatherMate() ~= nil, own = 0, used = 0 }
end

---------------------------------------------------------------------------
-- Points, worth and skill
---------------------------------------------------------------------------
-- The share of the time a place holds a vein: classic-db's places in its
-- cell of LD.goldMineFill and the cells around it (their pools' limits),
-- else the mean of all its places. M.Fill returns the share, whether
-- classic-db has places there, and the share of the time each kind is
-- there ({ [name] = share }; nil without places near).
local fillGrid, fillSource
local function FillGrid()
	local LD = LG.DataStatus and select(3, LG:DataStatus())
	local data = type(LD) == "table" and LD.goldMineFill
	if type(data) ~= "table" then return nil end
	if fillSource == data then return fillGrid end
	local names = type(LD.goldMineKinds) == "table" and LD.goldMineKinds or {}
	local maps, places, held = {}, 0, 0
	for key, text in pairs(data) do
		local m, cx, cy = tostring(key):match("^(%d+):(-?%d+):(-?%d+)$")
		local n, h, kinds = tostring(text):match("^(%d+):(%d+)|?(.*)$")
		if m and n and tonumber(n) > 0 then
			m, n, h = tonumber(m), tonumber(n), tonumber(h) / 100
			local mix
			for index, part in kinds:gmatch("(%d+):(%d+)") do
				local name = names[tonumber(index)]
				if name then
					mix = mix or {}
					mix[name] = (mix[name] or 0) + tonumber(part) / 100
				end
			end
			maps[m] = maps[m] or {}
			maps[m][tonumber(cx) * 4096 + tonumber(cy)] = { n, h, mix }
			places, held = places + n, held + h
		end
	end
	fillSource = data
	fillGrid = { cell = tonumber(LD.goldMineCell) or 200, maps = maps,
		mean = places > 0 and min(1, held / places) or M.LIVE }
	return fillGrid
end

-- The mean of classic-db's places (the share where it has none near).
function M.FillMean()
	local grid = FillGrid()
	return grid and grid.mean or M.LIVE
end

function M.Fill(continent, X, Y)
	local grid = FillGrid()
	if not grid then return M.LIVE, false end
	local cells = grid.maps[continent]
	if cells then
		local size = grid.cell
		local cx, cy = floor(Y / size), floor(-X / size)   -- north and west, as classic-db has them
		local n, h, mix = 0, 0, nil
		for dx = -M.FILL_NEAR, M.FILL_NEAR do
			for dy = -M.FILL_NEAR, M.FILL_NEAR do
				local c = cells[(cx + dx) * 4096 + cy + dy]
				if c then
					n, h = n + c[1], h + c[2]
					for name, share in pairs(c[3] or EMPTY) do
						mix = mix or {}
						mix[name] = (mix[name] or 0) + share
					end
				end
			end
		end
		if n > 0 then
			for name, share in pairs(mix or EMPTY) do mix[name] = share / n end
			return min(1, h / n), true, mix
		end
	end
	return grid.mean, false
end

-- GatherMate2's rare kinds (Constants.lua, rare_spawns): it keeps no point
-- of one next to a point of the kinds it shares its places with, and mining
-- one of those removes it there. rare kind -> those kinds.
M.RARE = {
	["Silver Vein"] = { "Tin Vein", "Iron Deposit" },
	["Gold Vein"] = { "Iron Deposit", "Mithril Deposit" },
	["Truesilver Deposit"] = { "Mithril Deposit", "Small Thorium Vein", "Rich Thorium Vein" },
	["Dark Iron Deposit"] = { "Mithril Deposit", "Small Thorium Vein", "Rich Thorium Vein" },
	["Ooze Covered Silver Vein"] = { "Ooze Covered Rich Thorium Vein", "Ooze Covered Thorium Vein", "Ooze Covered Mithril Deposit" },
	["Ooze Covered Gold Vein"] = { "Ooze Covered Rich Thorium Vein", "Ooze Covered Thorium Vein", "Ooze Covered Mithril Deposit" },
	["Ooze Covered Truesilver Deposit"] = { "Ooze Covered Rich Thorium Vein", "Ooze Covered Thorium Vein",
		"Ooze Covered Mithril Deposit" },
}
local RARE_ORDER = { "Silver Vein", "Gold Vein", "Truesilver Deposit", "Dark Iron Deposit", "Ooze Covered Silver Vein",
	"Ooze Covered Gold Vein", "Ooze Covered Truesilver Deposit" }
local PARTNERS = {}   -- common kind -> the rare kinds of its places, in RARE_ORDER
for _, rare in ipairs(RARE_ORDER) do
	for _, common in ipairs(M.RARE[rare]) do
		PARTNERS[common] = PARTNERS[common] or {}
		table.insert(PARTNERS[common], rare)
	end
end

-- Whether a map is in the open world (the routes leave dungeons and raids
-- out: the arrow does not work there, and classic-db's fill is the open
-- world's): Eastern Kingdoms and Kalimdor, else a zone of the map API.
local openWorld = {}
local function OpenWorld(mapID, continent)
	if continent == 0 or continent == 1 then return true end
	local known = openWorld[mapID]
	if known == nil then
		known = false
		local info = C_Map and C_Map.GetMapInfo and E.PlainCall(C_Map.GetMapInfo, mapID)
		local kind = type(info) == "table" and E.Plain(info.mapType)
		local types = Enum and Enum.UIMapType
		if type(kind) == "number" and types then known = kind == types.Zone or kind == types.Micro end
		openWorld[mapID] = known
	end
	return known
end
M.OpenWorld = OpenWorld

-- { [continent] = { points } }: the places of the veins you can mine that
-- are worth enough (MIN_SHARE), and the counts. GatherMate2 keeps a point
-- per kind found at a place, so points within SPOT yards are one place,
-- which holds one vein at a time; it also keeps no rare kind next to a
-- common one (M.RARE), so a place gets the rare kinds back that classic-db
-- has around it. A place holds a vein as often as M.Fill says, each kind by
-- its share there (a kind classic-db has not near: the mean of the others).
-- A point of the list is a place: p = the share of the time it holds a kind
-- you mine (above your skill or below MIN_SHARE: not mined, no time), g and
-- t those kinds' mean by their shares. A point: X (yards east), Y (yards
-- north), mapID, x, y, name (its best kind), kinds ({ name, g, share }, best
-- first), fill, p, g, t, own (only your finds). checkpoint: the plan's.
local WHY = { unknown = 1, low = 2, skill = 3 }
local CHECK = 128
function M.BuildPoints(values, skill, checkpoint)
	local veins = values and values.veins or {}
	local best = 0
	for _, vein in pairs(veins) do
		if (not vein.need or (skill and skill >= vein.need)) and vein.perNode > best then best = vein.perNode end
	end
	local floorGold = best * M.MIN_SHARE
	local wp = WP()
	local counts = { gatherMate = 0, own = 0, used = 0, skill = 0, low = 0, unknown = 0, duplicate = 0, place = 0,
		places = 0, filled = 0, dungeon = 0, rare = 0 }
	local tick = 0
	local function Tick()
		tick = tick + 1
		if checkpoint and tick >= CHECK then
			tick = 0
			checkpoint()
		end
	end
	local raw = {}
	local function Read(mapID, x, y, name, own)
		raw[#raw + 1] = { mapID = mapID, x = x, y = y, name = name, own = own }
	end
	local gmCount, gmLoaded = EachGatherMate(function(mapID, x, y, name) Read(mapID, x, y, name, false) end, checkpoint)
	counts.gatherMate, counts.gatherMateLoaded = gmCount, gmLoaded
	local mine = {}
	counts.own = EachOwn(function(mapID, x, y, name) mine[#mine + 1] = { mapID = mapID, x = x, y = y, name = name, own = true } end)
	-- Yours after GatherMate2's, in the same order every time (pairs() keeps none).
	table.sort(mine, function(a, b)
		if a.mapID ~= b.mapID then return a.mapID < b.mapID end
		if a.x ~= b.x then return a.x < b.x end
		if a.y ~= b.y then return a.y < b.y end
		return a.name < b.name
	end)
	for _, r in ipairs(mine) do raw[#raw + 1] = r end
	local places, grids = {}, {}
	local cell = M.SPOT
	for _, r in ipairs(raw) do
		Tick()
		local continent, north, west
		if wp and wp.WorldPos then continent, north, west = wp.WorldPos(r.mapID, r.x, r.y) end
		if not continent then
			counts.place = counts.place + 1
		elseif not OpenWorld(r.mapID, continent) then
			counts.dungeon = counts.dungeon + 1
		else
			local X, Y = -west, north
			local grid = grids[continent]
			if not grid then
				grid = {}
				grids[continent] = grid
			end
			local cx, cy = floor(X / cell), floor(Y / cell)
			local place, bestD
			for gx = cx - 1, cx + 1 do
				for gy = cy - 1, cy + 1 do
					for _, other in ipairs(grid[gx * 1000003 + gy] or EMPTY) do
						local dx, dy = other.X - X, other.Y - Y
						local d = dx * dx + dy * dy
						if d <= cell * cell and (not bestD or d < bestD) then place, bestD = other, d end
					end
				end
			end
			if place then
				if place.kinds[r.name] then
					if r.own then counts.duplicate = counts.duplicate + 1 end
				else
					place.kinds[r.name] = true
					place.order[#place.order + 1] = r.name
				end
				if not r.own then place.own = nil end
			else
				place = { X = X, Y = Y, continent = continent, mapID = r.mapID, x = r.x, y = r.y,
					kinds = { [r.name] = true }, order = { r.name }, own = r.own or nil }
				places[#places + 1] = place
				local k = cx * 1000003 + cy
				grid[k] = grid[k] or {}
				table.insert(grid[k], place)
			end
		end
	end
	local continents = {}
	for _, place in ipairs(places) do
		Tick()
		counts.places = counts.places + 1
		local fill, known, mix = M.Fill(place.continent, place.X, place.Y)
		-- The rare kinds GatherMate2 drops, where classic-db has them around.
		local order = place.order
		for i = 1, #place.order do
			for _, rare in ipairs(PARTNERS[place.order[i]] or EMPTY) do
				if not place.kinds[rare] and mix and (mix[rare] or 0) > 0 then
					if order == place.order then order = { unpack(place.order) } end
					place.kinds[rare] = true
					order[#order + 1] = rare
				end
			end
		end
		local gotRare = order ~= place.order
		local weights, sum, seen, other = {}, 0, 0, 0
		for _, name in ipairs(order) do
			local w = mix and mix[name]
			if w and w > 0 then other, seen = other + w, seen + 1 end
		end
		other = seen > 0 and other / seen or 1
		for i, name in ipairs(order) do
			local w = mix and mix[name]
			weights[i] = (w and w > 0) and w or other
			sum = sum + weights[i]
		end
		local good, why, p, sumG, sumOpens = {}, nil, 0, 0, 0
		for i, name in ipairs(order) do
			local vein = veins[name]
			local reason
			if not vein then
				reason = "unknown"
			elseif skill == nil or (vein.need and skill < vein.need) then
				reason = "skill"
			elseif vein.perNode <= 0 or vein.perNode < floorGold then
				reason = "low"
			else
				local share = fill * weights[i] / sum
				good[#good + 1] = { name = name, g = vein.perNode, share = share }
				p, sumG, sumOpens = p + share, sumG + share * vein.perNode, sumOpens + share * vein.opens
			end
			if reason and (not why or WHY[reason] > WHY[why]) then why = reason end
		end
		if #good == 0 or p <= 0 then
			counts[why or "low"] = counts[why or "low"] + 1
		else
			for _, kind in ipairs(good) do kind.share = kind.share / p end
			table.sort(good, function(a, b)
				if a.g ~= b.g then return a.g > b.g end
				return a.name < b.name
			end)
			local point = { X = place.X, Y = place.Y, mapID = place.mapID, x = place.x, y = place.y, name = good[1].name,
				kinds = good, fill = fill, p = p, g = sumG / p, t = M.MOUNT + M.OPEN * sumOpens / p, own = place.own }
			local list = continents[place.continent]
			if not list then
				list = {}
				continents[place.continent] = list
			end
			list[#list + 1] = point
			counts.used = counts.used + 1
			if known then counts.filled = counts.filled + 1 end
			if gotRare then counts.rare = counts.rare + 1 end
		end
	end
	return continents, counts
end

---------------------------------------------------------------------------
-- Planning
---------------------------------------------------------------------------
-- The planner's options for the speed and lap length.
function M.PlanOptions(opts)
	local speed = M.SPEEDS[opts.speed] or M.SPEEDS.mount60
	local length = M.LENGTHS[opts.length] or M.LENGTHS.medium
	return { speed = speed, path = M.PATH, respawn = M.RESPAWN, corridor = M.CORRIDOR, count = M.COUNT,
		overlap = M.OVERLAP, lmin = length[1] * 60 * speed / M.PATH, lmax = length[2] * 60 * speed / M.PATH }
end

-- A loop as the list shows it: the zones by their gold (the first is the
-- loop's zone), the veins per lap by name, the numbers of Loops.Evaluate.
local function Entry(loop, continent, opts)
	local gold, veins = {}, {}
	local fill, places = 0, 0
	local function Add(stop)
		local zone = stop.main and stop.main.mapID
		if zone then gold[zone] = (gold[zone] or 0) + stop.w end
		local sp = 0
		for _, m in ipairs(stop.members) do sp = sp + (m.p or 0) end
		for _, m in ipairs(stop.members) do
			fill, places = fill + (m.fill or 0), places + 1
			if sp > 0 then
				local share = stop.v * (m.p or 0) / sp
				for _, kind in ipairs(m.kinds or { { name = m.name, share = 1 } }) do
					veins[kind.name] = (veins[kind.name] or 0) + share * (kind.share or 0)
				end
			end
		end
	end
	for _, stop in ipairs(loop.stops) do Add(stop) end
	for _, pk in ipairs(loop.pickups) do Add(pk.stop) end
	local zones = {}
	for zone in pairs(gold) do zones[#zones + 1] = zone end
	table.sort(zones, function(a, b)
		if gold[a] ~= gold[b] then return gold[a] > gold[b] end
		return a < b
	end)
	local list = {}
	for name, count in pairs(veins) do list[#list + 1] = { name = name, count = count } end
	table.sort(list, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		return a.name < b.name
	end)
	local first = loop.stops[1] and loop.stops[1].main
	return { continent = continent, zone = zones[1], zones = zones, zoneGold = gold, stops = loop.stops,
		pickups = loop.pickups, length = loop.length, seconds = loop.seconds, riding = loop.riding,
		mining = loop.mining, value = loop.value, gold = loop.gold, rate = loop.rate,
		veinsPerHour = loop.veinsPerHour, limit = loop.limit, short = loop.short, veins = list,
		fill = places > 0 and fill / places or 0, places = places,
		-- The loop's seed (its first stop) and the options: a seed gives another loop at another speed or length.
		id = ("%s:%s:%s"):format(first and ("%d:%d:%.4f:%.4f"):format(continent, first.mapID, first.x, first.y)
			or tostring(continent), tostring(opts and opts.speed), tostring(opts and opts.length)) }
end

-- The ranked list from the loops of every zone: best first, a loop that
-- shares more than OVERLAP of its stops with a better one is left out
-- (the zones next to each other find the same loops; shared stops / the
-- smaller loop's stops, as Loops.Overlap), at most MAX_ENTRIES, in the
-- groups of the mobs.
function M.Finish(loops, out, checkpoint)
	table.sort(loops, function(a, b)
		if a.rate ~= b.rate then return a.rate > b.rate end
		return a.id < b.id
	end)
	local sets = {}   -- entry -> { set of its stops, count }: each made once
	local function Set(entry)
		local known = sets[entry]
		if known then return known end
		local set, n = {}, 0
		for _, stop in ipairs(entry.stops) do
			if not set[stop] then set[stop], n = true, n + 1 end
		end
		for _, pk in ipairs(entry.pickups or EMPTY) do
			if not set[pk.stop] then set[pk.stop], n = true, n + 1 end
		end
		known = { set, n }
		sets[entry] = known
		return known
	end
	local function Overlap(a, b)
		local small, big = Set(a), Set(b)
		if big[2] < small[2] then small, big = big, small end
		if small[2] == 0 then return 0 end
		local shared = 0
		for stop in pairs(small[1]) do
			if big[1][stop] then shared = shared + 1 end
		end
		return shared / small[2]
	end
	local chosen = {}
	for _, entry in ipairs(loops) do
		local ok = true
		for _, other in ipairs(chosen) do
			if other.continent == entry.continent and Overlap(entry, other) > M.OVERLAP then ok = false break end
		end
		if ok then chosen[#chosen + 1] = entry end
		if #chosen >= M.MAX_ENTRIES then break end
		if checkpoint then checkpoint() end
	end
	local G = Gold()
	local best = chosen[1] and chosen[1].rate or 0
	for _, entry in ipairs(chosen) do
		if best > 0 and entry.rate >= best * (1 - G.TOP) then
			entry.group = "top"
		elseif best > 0 and entry.rate >= best * (1 - G.GOOD) then
			entry.group = "good"
		end
	end
	out.entries = chosen
	return out
end

local results = {}        -- key -> result
local job                 -- the plan running now
local dataVersion = 0     -- raised when GatherMate2 or your finds change
local prepared            -- the stops of the last plan's points (Prepare)
local drift = 0           -- GatherMate2's new veins since the points were read (VeinsChanged)
local TICK = "LootGuide:miningPlan"

-- The places and stops of the veins: kept while the veins, the prices and
-- the skill stay (the speed and the lap length change neither), so a
-- change of those plans the loops only.
local function Prepare(values, skill, checkpoint)
	local key = table.concat({ tostring(values.key), tostring(skill), dataVersion }, "|")
	if prepared and prepared.key == key then return prepared end
	local Loops = Planner().Loops
	drift = 0   -- the points are read now: what came in so far counts
	local continents, counts = M.BuildPoints(values, skill, checkpoint)
	local work = {}
	local ids = {}
	for continent in pairs(continents) do ids[#ids + 1] = continent end
	table.sort(ids)
	for _, continent in ipairs(ids) do
		local stops = Loops.MergeStops(continents[continent], M.MERGE, checkpoint)
		local cells = Loops.Grid(stops, checkpoint)
		local byZone, zones = {}, {}
		for index, stop in ipairs(stops) do
			local zone = stop.main and stop.main.mapID
			if zone then
				if not byZone[zone] then
					byZone[zone] = {}
					zones[#zones + 1] = zone
				end
				table.insert(byZone[zone], index)
			end
		end
		table.sort(zones)
		for _, zone in ipairs(zones) do
			work[#work + 1] = { continent = continent, zone = zone, stops = stops, cells = cells, seeds = byZone[zone] }
		end
	end
	prepared = { key = key, counts = counts, work = work }
	return prepared
end

-- The work of one plan, as a function the coroutine runs (or the tests at
-- once). job: { opts, values, done, total }.
local function Work(job, checkpoint)
	local Loops = Planner().Loops
	local opts = job.opts
	local result = { kind = "mine", options = opts, skill = opts.skill, liveSkill = opts.liveSkill,
		noSkill = opts.skill == nil, speed = opts.speed, length = opts.length, noScan = job.values.noScan,
		cut = job.values.cut, at = job.values.at, entries = {} }
	local ready = Prepare(job.values, opts.skill, checkpoint)
	local work = ready.work
	sources = ready.counts
	result.sources = ready.counts
	if result.noSkill then return result end
	local planOpts = M.PlanOptions(opts)
	result.plan = planOpts
	job.total = #work
	local loops = {}
	for i, item in ipairs(work) do
		for _, loop in ipairs(Loops.Plan(item.stops, item.seeds, planOpts, checkpoint, item.cells)) do
			loops[#loops + 1] = Entry(loop, item.continent, opts)
		end
		job.done = i
		if checkpoint then checkpoint() end
	end
	return M.Finish(loops, result, checkpoint)
end

local function Key(opts, values)
	return table.concat({ values.key, tostring(opts.speed), tostring(opts.length), dataVersion }, "|")
end

local function Forget()
	dataVersion = dataVersion + 1
	drift = 0
	prepared = nil
	wipe(results)
end

function M:Invalidate()
	Forget()
	if LG.Fire then LG:Fire("mining") end
end

function M:Status()
	if not job then return "idle" end
	return (InCombatLockdown and InCombatLockdown()) and "combat" or "planning", job.done or 0, job.total or 0
end

local function Values(opts)
	local G = Gold()
	return G and G.MineValues and G:MineValues(opts)
end

function M:RankNow(opts)
	opts = self:Options(opts)
	local values = Values(opts)
	if not values then return nil end
	local key = Key(opts, values)
	if results[key] then
		results[key].liveSkill = opts.liveSkill
		return results[key]
	end
	local result = Work({ opts = opts, values = values })
	result.key = key
	results[key] = result
	return result
end

local function Serve(callbacks, result)
	for _, fn in ipairs(callbacks) do
		local ok, problem = pcall(fn, result)
		if not ok and geterrorhandler then geterrorhandler()(problem) end
	end
end

-- One frame of the plan: resume until the budget is spent; never in combat.
local function Step()
	local current = job
	if not current then
		if E.Ticker then E.Ticker:Unsubscribe(TICK) end
		return
	end
	if InCombatLockdown and InCombatLockdown() then return end
	current.started = Now()
	local ok, problem = coroutine.resume(current.thread)
	if not ok then
		-- The page shows that the plan failed (and the next Rank tries again).
		job = nil
		if E.Ticker then E.Ticker:Unsubscribe(TICK) end
		if geterrorhandler then geterrorhandler()(problem) end
		Serve(current.callbacks, { kind = "mine", failed = true, options = current.opts, skill = current.opts.skill,
			liveSkill = current.opts.liveSkill, entries = {} })
		return
	end
	if coroutine.status(current.thread) == "dead" then
		job = nil
		if E.Ticker then E.Ticker:Unsubscribe(TICK) end
		local result = current.result
		if result then
			result.key = current.key
			results[current.key] = result
		end
		Serve(current.callbacks, result)
	end
end
M.Step = Step

-- The list for opts: at once when known (fn is called before Rank returns
-- and the result is returned too), else planned a few milliseconds per
-- frame; a plan for other options or data is dropped for the new one.
-- fresh (the page shown, a filter changed): the veins GatherMate2 found
-- since the last plan count now, however few (VeinsChanged waits for DRIFT).
function M:Rank(opts, fn, fresh)
	if fresh and drift > 0 then Forget() end
	opts = self:Options(opts)
	local values = Values(opts)
	if not values then return nil end
	local key = Key(opts, values)
	local known = results[key]
	if known then
		known.liveSkill = opts.liveSkill   -- the key holds the skill planned for, not the live one
		if fn then fn(known) end
		return known
	end
	if job and job.key == key then
		if fn then job.callbacks[#job.callbacks + 1] = fn end
		return nil
	end
	local current = { key = key, opts = opts, values = values, callbacks = {}, done = 0, total = 0 }
	if fn then current.callbacks[1] = fn end
	local function checkpoint()
		if Now() - (current.started or 0) >= M.BUDGET then coroutine.yield() end
	end
	current.thread = coroutine.create(function() current.result = Work(current, checkpoint) end)
	job = current
	if E.Ticker then
		E.Ticker:Subscribe(TICK, 0, Step, M)
	else
		local function Next()
			if job ~= current then return end
			Step()
			if job == current then C_Timer.After(0, Next) end
		end
		C_Timer.After(0, Next)
	end
	return nil
end

---------------------------------------------------------------------------
-- Following a loop: the arrow, the maps
---------------------------------------------------------------------------
local active             -- { entry, index, uid }
local preview            -- the loop shown on the maps without the arrow
local FOLLOW = "LootGuide:miningFollow"

function M:Active()
	if active then return active.entry, active.index end
end

-- The loop on the maps: the one previewed, else the one followed.
function M:Shown()
	return preview or (active and active.entry)
end

-- Whether two entries are the same loop (a new plan makes new entries).
function M.Same(a, b)
	return a ~= nil and b ~= nil and (a == b or (a.continent == b.continent and a.id == b.id))
end

local function Redraw()
	if M.Redraw then M:Redraw() end
	if LG.Fire then LG:Fire("miningRoute") end
end

function M:Preview(entry)
	preview = entry
	Redraw()
end

-- A vein's name in the client's language: the loot data's name of one of
-- its object ids (E.NodeSkill), else the English one.
local veinEntries
function M.VeinName(english)
	if not veinEntries then
		veinEntries = {}
		for entry, info in pairs(E.NodeSkill and E.NodeSkill.byEntry or {}) do
			local had = veinEntries[info.name]
			if info.kind == "ore" and (not had or entry < had) then veinEntries[info.name] = entry end
		end
	end
	local entry = veinEntries[english]
	return entry and LG.DataName and LG:DataName("object", entry, english) or english
end

local function StopWorld(stop)
	local main = stop.main
	return main.mapID, main.x, main.y
end

-- The stop's title on the arrow: the vein most likely there and the place in the loop.
function M.StopTitle(entry, index)
	local stop = entry.stops[index]
	local best, bestShare
	local shares = {}
	for _, m in ipairs(stop and stop.members or {}) do
		for _, kind in ipairs(m.kinds or { { name = m.name, g = m.g, share = 1 } }) do
			shares[kind.name] = (shares[kind.name] or 0) + (m.p or 0) * (kind.g or 0) * (kind.share or 0)
		end
	end
	for name, share in pairs(shares) do
		if not bestShare or share > bestShare or (share == bestShare and name < best) then best, bestShare = name, share end
	end
	return (L["Mining %d/%d: %s"]):format(index, #entry.stops, best and M.VeinName(best) or L["vein"])
end

-- A waypoint of the route's own (a waypoint of yours on the same spot is
-- the one the Waypoints module gives back, and it stays when the route moves on).
local function Ours(W, uid)
	local wp = uid and W and W.Get and W:Get(uid)
	return wp ~= nil and wp.source == "mining"
end

local function SetWaypoint()
	if not active then return end
	local W = WP()
	local old = active.uid
	active.uid = nil
	if W and W.active and W.Add then
		local mapID, x, y = StopWorld(active.entry.stops[active.index])
		active.uid = W:Add(mapID, x, y, { title = M.StopTitle(active.entry, active.index), persistent = false,
			silent = true, noSave = true, source = "mining", quiet = true })
		if active.uid then W:SetArrow(active.uid) end
	end
	-- The new one first, so the arrow never points at another waypoint between the two.
	if old and old ~= active.uid and Ours(W, old) then W:Remove(old, true) end
	Redraw()
end

-- The stop of the loop nearest to you (the first when your position is not known).
local function NearestStop(entry)
	local W = WP()
	local _, _, _, continent, north, west
	if W and W.SharedPlayerPos then _, _, _, continent, north, west = W.SharedPlayerPos() end
	if not continent or continent ~= entry.continent then return 1 end
	local X, Y = -west, north
	local best, bestD = 1, nil
	for index, stop in ipairs(entry.stops) do
		local dx, dy = stop.X - X, stop.Y - Y
		local d = dx * dx + dy * dy
		if not bestD or d < bestD then best, bestD = index, d end
	end
	return best
end

local function Distance(stop)
	local W = WP()
	local _, _, _, continent, north, west
	if W and W.SharedPlayerPos then _, _, _, continent, north, west = W.SharedPlayerPos() end
	if not continent or not active or continent ~= active.entry.continent then return nil end
	local dx, dy = stop.X + west, stop.Y - north
	return sqrt(dx * dx + dy * dy)
end
M.Distance = Distance

-- Every FOLLOW tick: on to the next stop within ADVANCE yards; when the
-- waypoint went away (removed by you, or reached first by the Waypoints
-- module) the loop goes on if you are at the stop, else it ends.
local function Follow()
	if not active then return end
	local stop = active.entry.stops[active.index]
	local distance = stop and Distance(stop)
	local W = WP()
	if active.uid and W and W.Get and not W:Get(active.uid) then
		active.uid = nil
		if distance and distance <= M.ADVANCE * 2 then
			M:Skip(1)
		else
			M:Stop()
		end
		return
	end
	if distance and distance <= M.ADVANCE then M:Skip(1) end
end
M.Follow = Follow

function M:Start(entry)
	if type(entry) ~= "table" or type(entry.stops) ~= "table" or #entry.stops == 0 then return false end
	self:Stop(true)
	active = { entry = entry, index = NearestStop(entry) }
	preview = nil
	SetWaypoint()
	if E.Ticker then E.Ticker:Subscribe(FOLLOW, 0.2, Follow, M) end
	return true
end

function M:Skip(step)
	if not active then return end
	local n = #active.entry.stops
	active.index = ((active.index - 1 + (step or 1)) % n) + 1
	SetWaypoint()
end

function M:Stop(quietly)
	if E.Ticker then E.Ticker:Unsubscribe(FOLLOW) end
	local was = active
	active = nil
	local W = WP()
	if was and Ours(W, was.uid) then W:Remove(was.uid, true) end
	if not quietly then Redraw() end
end

---------------------------------------------------------------------------
-- Keeping the list fresh
---------------------------------------------------------------------------
-- GatherMate2 changed: an import, a cleanup, a profile (all = true) plans
-- again a moment later (an import of thousands is one new plan). A vein
-- found or removed (GatherMate2 sends both when you mine a vein it knows:
-- it removes the points there and adds the one you mined) counts by what
-- it adds or takes in each zone, and the list is planned again from DRIFT
-- of them, or when the page shows next (Rank fresh).
M.DRIFT = 20
local pending, pendingAll, net = false, false, {}
local function VeinsChanged(all, zone, step)
	if all then
		pendingAll = true
	else
		local k = tostring(zone)
		net[k] = (net[k] or 0) + (step or 1)
	end
	if pending then return end
	pending = true
	C_Timer.After(2, function()
		pending = false
		local whole = pendingAll
		pendingAll = false
		for _, n in pairs(net) do drift = drift + math.abs(n) end
		wipe(net)
		if whole or drift >= M.DRIFT then M:Invalidate() end
	end)
end
M.VeinsChanged = VeinsChanged
function M.Drift() return drift end

local messages = { "GatherMate2NodeAdded", "GatherMate2NodeDeleted", "GatherMate2ConfigChanged", "GatherMate2Cleanup",
	"GatherMate2DataImport", "GatherMateData2Import" }
local NODE = { GatherMate2NodeAdded = 1, GatherMate2NodeDeleted = -1 }
local listener
local function ListenGatherMate(on)
	local stub = rawget(_G, "LibStub")
	local ace = type(stub) == "table" and stub("AceEvent-3.0", true)
	if not ace then return end
	if not listener then
		listener = {}
		ace:Embed(listener)
	end
	for _, message in ipairs(messages) do
		if on then
			listener:RegisterMessage(message, function(name, zone, nodeType)
				local step = NODE[name]
				if not step then return VeinsChanged(true) end
				if nodeType ~= "Mining" then return end
				VeinsChanged(false, zone, step)
			end)
		else
			listener:UnregisterMessage(message)
		end
	end
end

function LG:OnEnableMining()
	ListenGatherMate(true)
	-- A mining cast of yours (the Gathering module saves the find): your
	-- own veins may have changed.
	self:Listen("UNIT_SPELLCAST_SUCCEEDED", "mining", function(_, unit, _, spellID)
		if unit ~= "player" then return end
		local gathering = E.Gathering
		local kind = gathering and gathering.KindOfSpell and gathering.KindOfSpell(E.Plain(spellID))
		if kind and kind.key == "ore" and not GatherMate() then VeinsChanged(false, "own", 1) end
	end)
	self:On("mining", function(changed)
		if changed.data then wipe(results) end
	end)
end

function LG:OnDisableMining()
	ListenGatherMate(false)
	M:Stop(true)
	preview = nil
	job = nil
	if E.Ticker then E.Ticker:Unsubscribe(TICK) end
	Redraw()
end
