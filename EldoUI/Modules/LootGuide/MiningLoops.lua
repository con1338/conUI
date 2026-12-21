--[[
	EldoUI Loot Guide: the loop planner of the mining routes (Mining.lua).
	Pure Lua 5.1, no game API, so the tests run it offline.

	Taken from GatherRoutes 0.2.0 (Tour.lua and Loops.lua, commit e857bb9,
	https://github.com/noobskies/GatherRoutes) under the MIT License:

	  MIT License

	  Copyright (c) 2026 noobskies

	  Permission is hereby granted, free of charge, to any person obtaining a copy
	  of this software and associated documentation files (the "Software"), to deal
	  in the Software without restriction, including without limitation the rights
	  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
	  copies of the Software, and to permit persons to whom the Software is
	  furnished to do so, subject to the following conditions:

	  The above copyright notice and this permission notice shall be included in all
	  copies or substantial portions of the Software.

	  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
	  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
	  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
	  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
	  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
	  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
	  SOFTWARE.

	conUI's changes (Apache-2.0 like the rest of conUI, THIRD_PARTY_NOTICES.md):
	  * gold instead of ores: a point has p (the share of the time a vein is
	    there), g (what a vein there is worth) and t (seconds to mine it); a
	    stop has v (expected veins per lap), w (expected gold per lap) and tt
	    (expected seconds mining per lap); a loop grows by the yards per gold
	    and ranks by gold per hour, not ores per minute;
	  * the respawn: a vein mined comes back after `respawn` seconds, so a
	    lap shorter than that brings the veins of one respawn, not of one lap
	    (gold per hour = gold per lap x 3600 / max(lap, respawn));
	  * `path`: the yards ridden per yard of straight line (hills, trees);
	  * a stop's veins are the sum of its members' (GatherRoutes takes the
	    chance at least one holds a node): Mining.lua makes the points of
	    one place (one per kind in GatherMate2) one member first, so the
	    members of a stop are places that can each hold a vein;
	  * the neighbouring zones: the stops are on one continent and in yards,
	    a plan takes its seeds from one zone's stops and grows through every
	    stop within reach (half the longest ring plus the corridor), so a
	    loop crosses into the next zone when the veins are there;
	  * a grid of the stops (Loops.Grid, Loops.Near) gives the stops within
	    reach of a seed, nearest first, so growth seldom finds a closer
	    candidate later; WholeZone is gone (the reach is the zone);
	  * a ring that never reaches lmin is kept as a short loop of every stop
	    within reach (`short`), when it has MIN_RING stops;
	  * a stop worth nothing still costs its yards (MIN_GOLD), and fewer
	    seeds and rings per plan (MAX_SEEDS 24, not 60; REFINE_MAX 8, not 12)
	    for a plan of every zone in a few milliseconds per frame;
	  * FinishStop keeps no x, y, id or nodeID of a member (Mining.lua's
	    points carry their own);
	  * no coroutine of its own: `checkpoint` is the caller's, and
	    MergeStops, Grid, AssignPickups and the sort of the stops within
	    reach call it too.

	Loops.MergeStops(points, mergeYards, checkpoint) -> stops
	    point: { X, Y (yards on the continent), p, g, t, ... (kept) }
	    stop:  { X, Y, members = { points }, v, w, tt, main (the member
	             nearest the middle) }
	Loops.Grid(stops, checkpoint) -> cells; Loops.Near(cells, centre, radius)
	    -> the stops within radius
	Loops.Plan(stops, seeds, opts, checkpoint, cells) -> up to opts.count
	    loops, best first; seeds: indexes into stops; cells: Loops.Grid(stops)
	    opts: { lmin, lmax (ring yards), speed (yards per second), path,
	            respawn (seconds), corridor (yards), count, overlap }
	    loop: { stops = { ring stops in order }, pickups = { { stop, detour,
	            seg } }, length (ring yards), value (veins per lap), gold
	            (per lap), seconds (one lap), rate (gold per hour), veinsPerHour,
	            short (true: the stops within reach make no ring of lmin, so
	            the loop takes them all) }
	Loops.Evaluate(loop, opts)   works length, value, gold, seconds and rate out again
	Tour.Solve(X, Y, checkpoint) -> order, length (a closed loop through every point)
]]
local _, E = ...

local sqrt, floor, max = math.sqrt, math.floor, math.max
local huge = math.huge
local EPS = 1e-6

---------------------------------------------------------------------------
-- Tour: nearest neighbour, then 2-opt and Or-opt until neither helps
---------------------------------------------------------------------------
local CHECK_EVERY = 256 -- inner steps between two checkpoint calls
local MAX_ROUNDS = 50

local Tour = {}

local function dist(X, Y, a, b)
	local dx, dy = X[a] - X[b], Y[a] - Y[b]
	return sqrt(dx * dx + dy * dy)
end

function Tour.Length(X, Y, order)
	local n = #order
	if n < 2 then return 0 end
	local total = 0
	for i = 1, n - 1 do
		total = total + dist(X, Y, order[i], order[i + 1])
	end
	return total + dist(X, Y, order[n], order[1])
end

-- Always on to the closest point not yet visited.
function Tour.NearestNeighbour(X, Y, start, checkpoint)
	local n = #X
	local visited, order = {}, {}
	local cur = start or 1
	visited[cur] = true
	order[1] = cur
	local tick = 0
	for k = 2, n do
		local best, bestD = nil, huge
		for j = 1, n do
			if not visited[j] then
				local d = dist(X, Y, cur, j)
				if d < bestD then best, bestD = j, d end
			end
			tick = tick + 1
			if checkpoint and tick >= CHECK_EVERY then tick = 0; checkpoint() end
		end
		visited[best] = true
		order[k] = best
		cur = best
	end
	return order
end

local function reverse(order, i, j)
	while i < j do
		order[i], order[j] = order[j], order[i]
		i, j = i + 1, j - 1
	end
end

-- One 2-opt sweep: edges (a,b)+(c,d) crossed become (a,c)+(b,d). True when it helped.
function Tour.TwoOptPass(X, Y, order, checkpoint)
	local n = #order
	local improved = false
	local tick = 0
	for i = 1, n - 2 do
		local a, b = order[i], order[i + 1]
		local dab = dist(X, Y, a, b)
		-- with i == 1, j == n pairs edge (1,2) with the closing edge (n,1): neighbours, skipped
		local jmax = (i == 1) and (n - 1) or n
		for j = i + 2, jmax do
			local c = order[j]
			local d = order[j == n and 1 or j + 1]
			local delta = dist(X, Y, a, c) + dist(X, Y, b, d) - dab - dist(X, Y, c, d)
			if delta < -EPS then
				reverse(order, i + 1, j)
				improved = true
				b = order[i + 1]
				dab = dist(X, Y, a, b)
			end
			tick = tick + 1
			if checkpoint and tick >= CHECK_EVERY then tick = 0; checkpoint() end
		end
	end
	return improved
end

-- Move order[i..i+len-1] between order[j] and the point after it, reversed if asked.
local function moveSegment(order, i, len, j, reversed)
	local n = #order
	local seg = {}
	for k = 0, len - 1 do seg[k + 1] = order[i + k] end
	if reversed then
		for k = 1, floor(len / 2) do
			seg[k], seg[len - k + 1] = seg[len - k + 1], seg[k]
		end
	end
	local out = {}
	for k = 1, n do
		if k < i or k >= i + len then
			out[#out + 1] = order[k]
			if k == j then
				for s = 1, len do out[#out + 1] = seg[s] end
			end
		end
	end
	for k = 1, n do order[k] = out[k] end
end

-- One Or-opt sweep: runs of 1 to 3 points move to a cheaper place. True when it helped.
function Tour.OrOptPass(X, Y, order, checkpoint)
	local n = #order
	local improved = false
	local tick = 0
	for len = 1, 3 do
		if n < len + 3 then break end
		local i = 2
		while i <= n - len + 1 do
			local s1, s2 = order[i], order[i + len - 1]
			local prev = order[i - 1]
			local nextIdx = i + len
			local nxt = order[nextIdx > n and 1 or nextIdx]
			local gain = dist(X, Y, prev, s1) + dist(X, Y, s2, nxt) - dist(X, Y, prev, nxt)
			local moved = false
			if gain > EPS then
				for j = 1, n do
					-- edge (order[j], order[j+1]) must not touch the run or its joins
					if j < i - 1 or j > i + len - 1 then
						local p = order[j]
						local q = order[j == n and 1 or j + 1]
						local dpq = dist(X, Y, p, q)
						local fwd = dist(X, Y, p, s1) + dist(X, Y, s2, q) - dpq
						local rev = dist(X, Y, p, s2) + dist(X, Y, s1, q) - dpq
						if fwd < gain - EPS or rev < gain - EPS then
							moveSegment(order, i, len, j, rev < fwd)
							improved, moved = true, true
							break
						end
					end
					tick = tick + 1
					if checkpoint and tick >= CHECK_EVERY then tick = 0; checkpoint() end
				end
			end
			if not moved then i = i + 1 end
		end
	end
	return improved
end

function Tour.Solve(X, Y, checkpoint)
	local n = #X
	if n == 0 then return {}, 0 end
	if n <= 3 then
		local order = {}
		for k = 1, n do order[k] = k end
		return order, Tour.Length(X, Y, order)
	end
	local order = Tour.NearestNeighbour(X, Y, 1, checkpoint)
	for _ = 1, MAX_ROUNDS do
		local a = Tour.TwoOptPass(X, Y, order, checkpoint)
		local b = Tour.OrOptPass(X, Y, order, checkpoint)
		if not (a or b) then break end
	end
	return order, Tour.Length(X, Y, order)
end

---------------------------------------------------------------------------
-- Loops
---------------------------------------------------------------------------
local NEAR = 12        -- insertion candidates per growth step
local MAX_SEEDS = 24   -- seed stops tried per plan
local REFINE_MAX = 8   -- distinct rings refined per plan
local MIN_RING = 4     -- a loop keeps at least this many ring stops
local MIN_GOLD = 1e-3  -- a stop worth nothing still costs its yards
local GRID = 200       -- yards per cell of the stop grid

local Loops = { MIN_RING = MIN_RING, MAX_SEEDS = MAX_SEEDS }

local function sdist(a, b)
	local dx, dy = a.X - b.X, a.Y - b.Y
	return sqrt(dx * dx + dy * dy)
end

-- The distance from p to the segment a-b.
local function segDist(p, a, b)
	local vx, vy = b.X - a.X, b.Y - a.Y
	local wx, wy = p.X - a.X, p.Y - a.Y
	local l2 = vx * vx + vy * vy
	local t = 0
	if l2 > 0 then t = (wx * vx + wy * vy) / l2 end
	if t < 0 then t = 0 elseif t > 1 then t = 1 end
	local dx, dy = wx - t * vx, wy - t * vy
	return sqrt(dx * dx + dy * dy)
end
Loops.SegDist = segDist

-- A stop's middle, its value (the veins its members hold on the mean: a
-- member is a place, so two of them can both hold one), its gold and its
-- mining seconds (both per lap), and the member nearest its middle.
function Loops.FinishStop(s)
	local n = #s.members
	if n == 0 then
		s.v, s.w, s.tt = 0, 0, 0
		return s
	end
	local sx, sy, sp, spg, spt = 0, 0, 0, 0, 0
	for _, m in ipairs(s.members) do
		local p = m.p or 0
		sx, sy = sx + m.X, sy + m.Y
		sp, spg, spt = sp + p, spg + p * (m.g or 0), spt + p * (m.t or 0)
	end
	s.X, s.Y = sx / n, sy / n
	s.v, s.w, s.tt = sp, spg, spt
	local best, bestD
	for _, m in ipairs(s.members) do
		local d = sdist(m, s)
		if not bestD or d < bestD then best, bestD = m, d end
	end
	s.main = best
	return s
end

-- Each point joins the nearest stop within `merge` yards, else starts one.
function Loops.MergeStops(points, merge, checkpoint)
	local stops, grid = {}, {}
	local function key(cx, cy) return cx * 1000003 + cy end
	local tick = 0
	for _, pt in ipairs(points) do
		tick = tick + 1
		if checkpoint and tick >= CHECK_EVERY then tick = 0; checkpoint() end
		local cx, cy = floor(pt.X / merge), floor(pt.Y / merge)
		local best, bestD
		for gx = cx - 1, cx + 1 do
			for gy = cy - 1, cy + 1 do
				local list = grid[key(gx, gy)]
				if list then
					for _, s in ipairs(list) do
						local dx, dy = s.X - pt.X, s.Y - pt.Y
						local d = dx * dx + dy * dy
						if d <= merge * merge and (not bestD or d < bestD) then best, bestD = s, d end
					end
				end
			end
		end
		if best then
			local m = #best.members
			best.members[m + 1] = pt
			best.X, best.Y = (best.X * m + pt.X) / (m + 1), (best.Y * m + pt.Y) / (m + 1)
		else
			local s = { X = pt.X, Y = pt.Y, members = { pt } }
			stops[#stops + 1] = s
			local k = key(cx, cy)
			grid[k] = grid[k] or {}
			table.insert(grid[k], s)
		end
	end
	for _, s in ipairs(stops) do Loops.FinishStop(s) end
	return stops
end

-- A grid over the stops: Loops.Near(grid, stop, radius) -> the stops within radius.
function Loops.Grid(stops, checkpoint)
	local cells = {}
	local tick = 0
	for _, s in ipairs(stops) do
		tick = tick + 1
		if checkpoint and tick >= CHECK_EVERY then tick = 0; checkpoint() end
		local k = floor(s.X / GRID) * 1000003 + floor(s.Y / GRID)
		local list = cells[k]
		if not list then
			list = {}
			cells[k] = list
		end
		list[#list + 1] = s
	end
	return cells
end

function Loops.Near(cells, centre, radius, out)
	out = out or {}
	local r2 = radius * radius
	local cx, cy = floor(centre.X / GRID), floor(centre.Y / GRID)
	local span = floor(radius / GRID) + 1
	for gx = cx - span, cx + span do
		for gy = cy - span, cy + span do
			local list = cells[gx * 1000003 + gy]
			if list then
				for _, s in ipairs(list) do
					local dx, dy = s.X - centre.X, s.Y - centre.Y
					if dx * dx + dy * dy <= r2 then out[#out + 1] = s end
				end
			end
		end
	end
	return out
end

-- Growth: the cheapest yards per gold, the best gold-per-yard ring of a
-- length in [lmin, lmax]; when the stops within reach never make lmin, the
-- whole ring grown (short = true: every stop the lap could take). stops:
-- the stops within reach of the seed (seed among them at index `seed`).
local function grow(stops, seed, opts, checkpoint)
	local n = #stops
	local ring, inRing, near = { seed }, { [seed] = true }, {}
	for i = 1, n do near[i] = sdist(stops[i], stops[seed]) end
	local L, W = 0, stops[seed].w
	local best
	local cand = {}
	while true do
		-- the NEAR closest stops not on the ring (sorted by their distance to it)
		local nc = 0
		for i = 1, n do
			if not inRing[i] then
				local d = near[i]
				if nc < NEAR then
					nc = nc + 1
					cand[nc] = i
				elseif d < near[cand[nc]] then
					cand[nc] = i
				else
					d = nil
				end
				if d then
					local k = nc
					while k > 1 and near[cand[k]] < near[cand[k - 1]] do
						cand[k], cand[k - 1] = cand[k - 1], cand[k]
						k = k - 1
					end
				end
			end
		end
		if nc == 0 then break end
		local m = #ring
		local bc, bpos, bcost, bscore
		for ci = 1, nc do
			local c = cand[ci]
			local sc = stops[c]
			local cost, pos
			if m == 1 then
				cost, pos = 2 * sdist(stops[ring[1]], sc), 2
			else
				for j = 1, m do
					local a, b = stops[ring[j]], stops[ring[j == m and 1 or j + 1]]
					local d = sdist(a, sc) + sdist(sc, b) - sdist(a, b)
					if not cost or d < cost then cost, pos = d, j + 1 end
				end
			end
			local score = cost / max(sc.w, MIN_GOLD)
			if not bscore or score < bscore then bc, bpos, bcost, bscore = c, pos, cost, score end
		end
		if L + bcost > opts.lmax then break end
		table.insert(ring, bpos, bc)
		inRing[bc] = true
		L, W = L + bcost, W + stops[bc].w
		local sb = stops[bc]
		for i = 1, n do
			if not inRing[i] then
				local d = sdist(stops[i], sb)
				if d < near[i] then near[i] = d end
			end
		end
		if L >= opts.lmin then
			local s = W / L
			if not best or s > best.score then
				local copy = {}
				for k = 1, #ring do copy[k] = stops[ring[k]] end
				best = { score = s, ring = copy, L = L }
			end
		end
		if checkpoint then checkpoint() end
	end
	if not best and #ring >= MIN_RING and L > 0 then
		local copy = {}
		for k = 1, #ring do copy[k] = stops[ring[k]] end
		best = { score = W / L, ring = copy, L = L, short = true }
	end
	return best
end

-- Lap seconds = (ring + expected detours) x path / speed + the mining of
-- the veins there; gold per hour with the respawn limit.
function Loops.Evaluate(c, opts)
	local ring, m = c.stops, #c.stops
	local L = 0
	for j = 1, m do L = L + sdist(ring[j], ring[j == m and 1 or j + 1]) end
	local V, W, T, detour = 0, 0, 0, 0
	for j = 1, m do
		V, W, T = V + ring[j].v, W + ring[j].w, T + ring[j].tt
	end
	for _, pk in ipairs(c.pickups) do
		local s = pk.stop
		V, W, T = V + s.v, W + s.w, T + s.tt
		detour = detour + s.v * 2 * pk.detour
	end
	c.length, c.value, c.gold, c.mining = L, V, W, T
	c.riding = (L + detour) * (opts.path or 1) / opts.speed
	c.seconds = c.riding + T
	local hour = max(c.seconds, opts.respawn or 0)
	c.limit = (opts.respawn or 0) > c.seconds and "respawn" or "lap"
	c.rate = hour > 0 and W * 3600 / hour or 0
	c.veinsPerHour = hour > 0 and V * 3600 / hour or 0
	return c
end

-- Side stops: every stop off the ring within `corridor` yards of a ring segment.
function Loops.AssignPickups(c, allStops, opts, checkpoint)
	local ring, m = c.stops, #c.stops
	local onRing = {}
	for j = 1, m do onRing[ring[j]] = true end
	local pickups = {}
	local tick = 0
	for _, s in ipairs(allStops) do
		tick = tick + m
		if checkpoint and tick >= CHECK_EVERY then tick = 0; checkpoint() end
		if not onRing[s] and m >= 2 then
			local bestD, bestJ
			for j = 1, m do
				local d = segDist(s, ring[j], ring[j == m and 1 or j + 1])
				if not bestD or d < bestD then bestD, bestJ = d, j end
			end
			if bestD <= opts.corridor then
				pickups[#pickups + 1] = { stop = s, detour = bestD, seg = bestJ }
			end
		end
	end
	c.pickups = pickups
	return c
end

local function refine(ringStops, allStops, opts, checkpoint)
	local X, Y = {}, {}
	for k, s in ipairs(ringStops) do X[k], Y[k] = s.X, s.Y end
	local order = Tour.Solve(X, Y, checkpoint)
	local ring = {}
	for k, o in ipairs(order) do ring[k] = ringStops[o] end
	-- Straighten: a ring stop becomes a side stop when riding past saves
	-- more yards than the expected detours cost: its own (value x 2 x the
	-- distance to the new segment) and the change for side stops already on
	-- the two segments merged. Every side stop stays within the corridor.
	local demoted = {} -- { stop, a, b (the segment's ends), dd }
	local changed = true
	while changed and #ring > MIN_RING do
		changed = false
		local m = #ring
		for j = 1, m do
			local a = ring[j == 1 and m or j - 1]
			local b = ring[j]
			local c = ring[j == m and 1 or j + 1]
			local dd = segDist(b, a, c)
			if dd <= opts.corridor then
				local cost = 2 * b.v * dd
				local ok = true
				for _, k in ipairs(demoted) do
					if (k.a == a and k.b == b) or (k.a == b and k.b == c) then
						local nd = segDist(k.stop, a, c)
						if nd > opts.corridor then ok = false break end
						cost = cost + 2 * k.stop.v * (nd - k.dd)
					end
				end
				local save = sdist(a, b) + sdist(b, c) - sdist(a, c)
				if ok and save > cost + EPS then
					for _, k in ipairs(demoted) do
						if (k.a == a and k.b == b) or (k.a == b and k.b == c) then
							k.a, k.b, k.dd = a, c, segDist(k.stop, a, c)
						end
					end
					demoted[#demoted + 1] = { stop = b, a = a, b = c, dd = dd }
					table.remove(ring, j)
					changed = true
					break
				end
			end
		end
		if checkpoint then checkpoint() end
	end
	local cand = { stops = ring, pickups = {} }
	Loops.AssignPickups(cand, allStops, opts, checkpoint)
	return Loops.Evaluate(cand, opts)
end

local function stopSet(c)
	local set, n = {}, 0
	for _, s in ipairs(c.stops) do set[s] = true; n = n + 1 end
	for _, pk in ipairs(c.pickups) do
		if not set[pk.stop] then set[pk.stop] = true; n = n + 1 end
	end
	return set, n
end

-- Shared stops / the smaller loop's stops.
function Loops.Overlap(a, b)
	local sa, na = stopSet(a)
	local sb, nb = stopSet(b)
	local shared = 0
	for s in pairs(sa) do if sb[s] then shared = shared + 1 end end
	local small = na < nb and na or nb
	return small > 0 and shared / small or 0
end

local function ringOverlap(ringA, ringB)
	local set = {}
	for _, s in ipairs(ringB) do set[s] = true end
	local shared = 0
	for _, s in ipairs(ringA) do if set[s] then shared = shared + 1 end end
	local small = #ringA < #ringB and #ringA or #ringB
	return small > 0 and shared / small or 0
end

-- The best loops whose seeds are stops[seeds[i]]; cells: Loops.Grid(stops).
function Loops.Plan(stops, seeds, opts, checkpoint, cells)
	if #stops < MIN_RING or #seeds == 0 then return {} end
	cells = cells or Loops.Grid(stops)
	local reach = opts.lmax / 2 + opts.corridor
	local step = max(1, #seeds / MAX_SEEDS)
	local snaps = {}
	local at = 1
	while at <= #seeds do
		local seedStop = stops[seeds[floor(at)]]
		local near = Loops.Near(cells, seedStop, reach)
		if #near >= MIN_RING then
			-- Nearest the seed first: growth then seldom finds a closer
			-- candidate later in its scan (the grid gives them by cell, far
			-- ones first on one side), and the seed is near[1].
			local d, rank = {}, {}
			for i, s in ipairs(near) do d[s], rank[s] = sdist(s, seedStop), i end
			table.sort(near, function(a, b)
				if d[a] ~= d[b] then return d[a] < d[b] end
				if a == seedStop or b == seedStop then return a == seedStop end
				return rank[a] < rank[b]
			end)
			if checkpoint then checkpoint() end
			local b = near[1] == seedStop and grow(near, 1, opts, checkpoint)
			if b then
				b.near = near
				snaps[#snaps + 1] = b
			end
		end
		at = at + step
	end
	table.sort(snaps, function(a, b) return a.score > b.score end)
	local refined, taken = {}, {}
	for _, sn in ipairs(snaps) do
		if #refined >= REFINE_MAX then break end
		local distinct = true
		for _, r in ipairs(taken) do
			if ringOverlap(sn.ring, r) > 0.6 then distinct = false break end
		end
		if distinct then
			taken[#taken + 1] = sn.ring
			local c = refine(sn.ring, sn.near, opts, checkpoint)
			c.short = sn.short
			refined[#refined + 1] = c
		end
	end
	table.sort(refined, function(a, b) return a.rate > b.rate end)
	local chosen = {}
	for _, c in ipairs(refined) do
		local ok = #c.stops >= MIN_RING
		for _, o in ipairs(chosen) do
			if Loops.Overlap(c, o) > opts.overlap then ok = false break end
		end
		if ok then chosen[#chosen + 1] = c end
		if #chosen >= opts.count then break end
	end
	return chosen
end

local planner = { Tour = Tour, Loops = Loops }
local LG = type(E) == "table" and E.LootGuide or nil
if LG then LG.MiningLoops = planner end
return planner
