-- Offline test: the guides' points land where the thing they name stands.
-- Run from the repository root:
--   lua5.1 tools/eldostar/test_guide_points.lua
-- The guides write points on the original game's zone maps. WoW: Forever
-- shows a larger piece of the world on four of them (Mulgore, Eastern
-- Plaguelands, Redridge Mountains, Stormwind City), so the same percent is
-- another place there and the arrow was 100 to 400 yards off. Eldostar
-- converts those points (M.REFRAMED in Modules/Eldostar/Corrections.lua).
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) with
-- the real guides and loot data. Checked:
--   * points as the guides have them, through M.OwnPoint and today's map
--     bounds (UiMapAssignment, build 1.60.1.71619) to world yards, against
--     the spawn: from EldoUI_LootData where its spawn list has the creature,
--     else from classic-db (trainers, herbs and objects, written here);
--   * every point of the lists is in the guides, so the test follows them;
--   * points that are on today's map already stay: marked `frame = "live"`,
--     in asWritten (against the spawn too), and every entry of asWritten is
--     an unmarked point of a guide;
--   * a point that says `frame = "era"` is converted in any case;
--   * the other original zones and the maps Forever added behave as before;
--   * the place a goal without a name shows is the one on today's map.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/eldostar/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
for _, name in ipairs({ "EldoUI_LootData", "EldoUI_GuideData", "EldoUI_Locale_deDE" }) do World.AddAddon(name) end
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
World.LoadAddOn("EldoUI_GuideData")
local M = E:GetModule("Eldostar")
local raw = assert(rawget(_G, "EldoUI_GuideData"), "EldoUI_GuideData is loaded")

-- Today's map bounds: { south, east, north, west } in world yards.
local BOUNDS = {
	[1412] = { -3835.416, -3675.0, 266.666, 2479.167 },
	[1423] = { 825.0, -6558.333, 3691.667, -2256.25 },
	[1433] = { -10022.916, -3852.083, -8575.0, -1681.25 },
	[1453] = { -9154.170, -14.584, -7995.830, 1722.920 },
}

-- Every point of the guides on these maps: [map]["x:y"] = its marks.
local points = {}
for _, guide in ipairs(raw.guides) do
	for _, step in ipairs(guide.steps or {}) do
		for _, goal in ipairs(step.goals or {}) do
			if BOUNDS[goal.map] and goal.x and goal.y then
				local list = points[goal.map] or {}
				points[goal.map] = list
				local key = ("%g:%g"):format(goal.x, goal.y)
				list[key] = list[key] or {}
				list[key][goal.frame or "none"] = true
			end
		end
	end
end

local function Yards(map, x, y, north, west, frame)
	local point = M.OwnPoint({ map = map, x = x, y = y, frame = frame })
	local b = BOUNDS[map]
	local n, w = b[3] - (b[3] - b[1]) * point.y, b[4] - (b[4] - b[2]) * point.x
	return math.sqrt((n - north) ^ 2 + (w - west) ^ 2)
end

-- { map, x, y, creature id or { north, west }, name, yards it may be off }
local function CheckList(list, what)
	for _, entry in ipairs(list) do
		local map, x, y, spawn, name, limit = entry[1], entry[2], entry[3], entry[4], entry[5], entry[6] or 5
		local marks = points[map] and points[map][("%g:%g"):format(x, y)]
		Check(marks and marks.none, ("%s: an unmarked point %g, %g on map %d is in the guides"):format(name, x, y, map))
		local best
		for _, camp in ipairs(type(spawn) == "number" and LG:SpawnPoints("npc", spawn) or { { x = spawn[1], y = spawn[2] } }) do
			local yards = Yards(map, x, y, camp.x, camp.y)
			if not best or yards < best then best = yards end
		end
		Check(best and best <= limit, ("%s: %s is %.0f yards off"):format(what, name, best or -1))
	end
end

-- Points on the original map.
CheckList({
	{ 1453, 66.3, 62.7, 352, "Dungar Longdrink, the flight master", 8 },
	{ 1453, 38.6, 79.3, 5497, "Jennea Cannon" },
	{ 1453, 20.9, 55.5, 5504, "Sheldras Moontree" },
	{ 1453, 25.3, 78.6, 6122, "Gakin the Darkbinder" },
	{ 1453, 64.5, 7.5, { -8354, 524 }, "the way out of the Deeprun Tram", 15 },
	{ 1423, 36.4, 90.8, 10926, "Pamela Redpath" },
	{ 1423, 27.3, 85.2, { 1600, -3241 }, "the Torn Scroll in the Undercroft" },
	{ 1423, 71.3, 34, { 2923, -4946 }, "the Symbol of Lost Honor" },
	{ 1412, 40, 25.1, { -1131, -5 }, "Komin Winterhoof" },
	{ 1412, 39.3, 23.8, { -1090, 29 }, "Kray" },
	{ 1412, 44.5, 60.7, { -2351, -239 }, "Uthan Stillwater at Stonebull Lake" },
	{ 1412, 71.7, 65, { -2500, -1633 }, "the Moonkin Stone" },
	{ 1412, 61, 38.3, { -1555, -1083 }, "a Copper Vein", 31 },
	{ 1433, 74.8, 71.2, { -9603, -3191 }, "Bruiseweed" },
	{ 1433, 81.4, 50.1, { -9301, -3349 }, "Bruiseweed at the east end", 12 },
	{ 1433, 15.7, 61, { -9460, -1899 }, "Briarthorn in the west", 13 },
	{ 1433, 35.3, 8.6, { -8714, -2328 }, "Earthroot in the north", 18 },
}, "converted")

-- Points that are on today's map without saying so.
CheckList({
	{ 1423, 71.6, 50.1, 11536, "Quartermaster Miranda Breechlock", 11 },
	{ 1423, 71, 52, { 2256, -5338 }, "Duke Nicholas Zverenhoff at Light's Hope Chapel", 62 },
	{ 1423, 41.5, 17.7, { 3233, -4048 }, "Stratholme's service entrance", 50 },
	{ 1423, 26.11, 11.13, { 3393, -3395 }, "Stratholme's main gate", 27 },
	{ 1412, 52, 80.1, 5891, "the Minor Manifestation of Earth", 13 },
}, "as written")
for map, frame in pairs(M.REFRAMED or {}) do
	for key in pairs(frame.asWritten) do
		local marks = points[map] and points[map][key]
		Check(marks and marks.none, ("asWritten: %s on map %d is an unmarked point of a guide"):format(key, map))
		local x, y = key:match("^(.-):(.*)$")
		x, y = tonumber(x), tonumber(y)
		local point = M.OwnPoint({ map = map, x = x, y = y })
		Check(point.x == x / 100 and point.y == y / 100, ("asWritten: %s on map %d stays"):format(key, map))
	end
end
local live = M.OwnPoint({ map = 1453, x = 50.5, y = 47.5, frame = "live" })
Check(live.x == 0.505 and live.y == 0.475, "a point marked live stays")
local era = M.OwnPoint({ map = 1423, x = 71, y = 52, frame = "era" })
Check(math.abs(era.x - 0.6224) < 0.001 and math.abs(era.y - 0.4304) < 0.001,
	("a point marked era is converted in any case (%.4f, %.4f)"):format(era.x, era.y))

-- Everything else as before.
local other = M.OwnPoint({ map = 1429, x = 32, y = 49 })
Check(other.x == 0.32 and other.y == 0.49, "Elwynn Forest kept its map")
Check(M.OwnPoint({ map = 2482, x = 50, y = 50 }) == nil, "a map Forever added has no original frame")
Check(M.OwnPoint({ map = 2482, x = 50, y = 50, frame = "live" }) ~= nil, "a live point on a new map is used")

local text = M.GoalText({ kind = "goto", map = 1453, x = 38.6, y = 79.3 })
Check(type(text) == "string" and text:find("49.5, 85.8", 1, true) ~= nil,
	"a goal without a name shows the place on today's map (" .. tostring(text) .. ")")

if failed > 0 then
	print(("Eldostar guide points: %d checks passed, %d failed"):format(passed, failed))
	os.exit(1)
end
print(("Eldostar guide points: %d checks passed"):format(passed))
