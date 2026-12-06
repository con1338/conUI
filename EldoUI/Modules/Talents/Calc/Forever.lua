-- EldoUI Talent Planner: numeric WoW: Forever calculator links.
-- WoW: Forever build 1.60.1.71309.
local _, E = ...
local C = E.Talents.Calc
local L = E.L

-- Published tree order. Each entry holds the node and grid slot.
local CLASS = {
	druid = { treeID = 1089, guild = "11", groups = {
		{
			{104923, 2}, {104924, 3}, {104925, 5},
			{104931, 6}, {104927, 7}, {104929, 8},
			{104926, 9}, {104928, 11}, {104930, 13},
			{104932, 14}, {104933, 15}, {110844, 17},
			{104934, 18}, {104935, 19}, {104936, 22},
			{104937, 26},
		},
		{
			{104938, 2}, {104939, 3}, {104943, 5},
			{104940, 6}, {104941, 7}, {104942, 8},
			{104945, 9}, {104948, 10}, {104944, 11},
			{104946, 12}, {104952, 13}, {104949, 14},
			{104951, 15}, {104947, 16}, {104955, 18},
			{104950, 20}, {104953, 21}, {104954, 24},
			{104956, 26}, {113563, 27},
		},
		{
			{104957, 2}, {104958, 3}, {104922, 5},
			{104920, 6}, {104919, 7}, {104917, 10},
			{104916, 11}, {104918, 12}, {104915, 14},
			{104914, 15}, {104912, 16}, {104921, 17},
			{104911, 18}, {104909, 20}, {104913, 23},
			{104910, 26},
		},
	} },
	hunter = { treeID = 1091, guild = "3", groups = {
		{
			{104960, 2}, {104976, 3}, {104975, 5},
			{104974, 6}, {104972, 7}, {104973, 9},
			{104970, 10}, {104969, 11}, {104968, 13},
			{104967, 15}, {104966, 16}, {104965, 17},
			{104964, 18}, {104963, 20}, {104962, 23},
			{104961, 26},
		},
		{
			{105013, 1}, {105012, 2}, {105011, 3},
			{110870, 5}, {105009, 6}, {105008, 7},
			{105005, 9}, {105006, 10}, {105007, 12},
			{105004, 14}, {105002, 15}, {104999, 17},
			{105001, 19}, {105000, 20}, {104998, 23},
			{104997, 26},
		},
		{
			{104996, 2}, {104995, 3}, {104994, 5},
			{104993, 6}, {104992, 7}, {104990, 8},
			{104991, 9}, {104987, 10}, {104986, 11},
			{104988, 13}, {110861, 14}, {104989, 15},
			{104983, 17}, {104985, 18}, {110860, 19},
			{104981, 20}, {110859, 23}, {104984, 26},
		},
	} },
	mage = { treeID = 1112, guild = "8", groups = {
		{
			{105815, 1}, {105813, 2}, {105802, 3},
			{105812, 5}, {105811, 6}, {105810, 7},
			{105809, 8}, {105808, 9}, {105807, 10},
			{105806, 12}, {105805, 13}, {105804, 14},
			{105803, 15}, {113627, 16}, {105801, 18},
			{105800, 19}, {105799, 23}, {105798, 26},
		},
		{
			{105796, 2}, {105795, 3}, {105794, 5},
			{105793, 6}, {105792, 7}, {105789, 9},
			{105791, 10}, {105790, 11}, {105797, 12},
			{105788, 13}, {105787, 14}, {105786, 15},
			{105785, 16}, {105784, 18}, {105783, 19},
			{105782, 23}, {105781, 26},
		},
		{
			{105780, 1}, {105779, 2}, {105778, 3},
			{105777, 5}, {105774, 6}, {105775, 7},
			{105776, 8}, {105772, 9}, {105771, 10},
			{105767, 11}, {105770, 13}, {105769, 14},
			{105768, 16}, {105765, 17}, {105766, 18},
			{105764, 19}, {105763, 23}, {105762, 26},
		},
	} },
	paladin = { treeID = 1100, guild = "2", groups = {
		{
			{105335, 2}, {113630, 3}, {105333, 5},
			{110871, 6}, {105334, 7}, {105327, 8},
			{105325, 9}, {105329, 10}, {105704, 11},
			{105324, 13}, {110873, 14}, {105330, 15},
			{110872, 17}, {105323, 18}, {113631, 19},
			{105321, 23}, {105320, 26},
		},
		{
			{105332, 2}, {105626, 3}, {105638, 5},
			{105637, 6}, {105632, 8}, {105625, 9},
			{105633, 10}, {110874, 11}, {105630, 12},
			{110878, 13}, {105634, 14}, {105636, 15},
			{105639, 17}, {105628, 18}, {105627, 19},
			{110879, 23}, {110875, 26},
		},
		{
			{105707, 2}, {105706, 3}, {105705, 5},
			{105703, 6}, {105701, 7}, {105702, 9},
			{105331, 10}, {105696, 11}, {105699, 12},
			{105698, 13}, {105700, 14}, {105697, 16},
			{113629, 17}, {105694, 18}, {105693, 19},
			{110882, 23}, {105692, 26},
		},
	} },
	priest = { treeID = 1114, guild = "5", groups = {
		{
			{110853, 1}, {105850, 2}, {105849, 3},
			{105848, 5}, {110852, 6}, {105837, 7},
			{105845, 8}, {105842, 9}, {105844, 10},
			{105846, 11}, {105843, 12}, {105841, 13},
			{105838, 14}, {105839, 15}, {105834, 18},
			{105835, 19}, {105840, 23}, {105836, 26},
		},
		{
			{105867, 1}, {105866, 2}, {110855, 3},
			{105864, 6}, {105863, 7}, {105862, 9},
			{105861, 10}, {105860, 12}, {105859, 13},
			{105858, 14}, {105857, 15}, {105856, 16},
			{105855, 17}, {105854, 18}, {105853, 19},
			{105852, 23}, {105851, 26},
		},
		{
			{110851, 1}, {105832, 2}, {105833, 3},
			{105831, 5}, {105830, 7}, {105829, 8},
			{105828, 10}, {105826, 11}, {105825, 12},
			{105823, 13}, {105820, 14}, {105821, 15},
			{105824, 17}, {105819, 19}, {110854, 21},
			{105818, 23}, {105817, 26},
		},
	} },
	rogue = { treeID = 1111, guild = "4", groups = {
		{
			{105742, 1}, {105723, 2}, {105722, 3},
			{105721, 5}, {105717, 6}, {105739, 8},
			{105720, 9}, {105718, 10}, {105716, 11},
			{105714, 13}, {105715, 14}, {105713, 15},
			{113633, 17}, {105712, 18}, {105711, 19},
			{105710, 23}, {105709, 26},
		},
		{
			{105708, 1}, {105741, 2}, {113398, 3},
			{105719, 5}, {105738, 6}, {105737, 7},
			{105732, 8}, {105736, 9}, {105735, 10},
			{105759, 12}, {105733, 13}, {108100, 14},
			{105726, 15}, {105730, 16}, {113635, 17},
			{105728, 18}, {105727, 19}, {105740, 23},
			{105724, 26},
		},
		{
			{105751, 1}, {105761, 2}, {105760, 3},
			{105745, 5}, {105756, 6}, {105749, 7},
			{105757, 8}, {105755, 9}, {105743, 10},
			{105752, 11}, {105753, 13}, {105754, 14},
			{110867, 16}, {105747, 17}, {105746, 18},
			{105748, 19}, {105750, 23}, {110866, 26},
		},
	} },
	shaman = { treeID = 1082, guild = "7", groups = {
		{
			{104773, 2}, {104772, 3}, {104769, 5},
			{104767, 6}, {104771, 7}, {104770, 8},
			{104768, 9}, {104765, 10}, {104764, 13},
			{104763, 14}, {104762, 16}, {104761, 17},
			{104760, 18}, {104759, 19}, {104766, 23},
			{104758, 26},
		},
		{
			{104757, 1}, {104753, 2}, {104756, 3},
			{104754, 5}, {104755, 6}, {104751, 7},
			{104750, 9}, {104749, 11}, {104748, 12},
			{104746, 13}, {104747, 14}, {104743, 15},
			{104752, 16}, {104745, 17}, {104744, 18},
			{104742, 19}, {104741, 23}, {104740, 26},
		},
		{
			{104739, 2}, {104729, 3}, {104734, 5},
			{104736, 6}, {104735, 7}, {104737, 8},
			{104731, 9}, {104733, 10}, {104732, 11},
			{104738, 13}, {104730, 14}, {104728, 15},
			{104727, 18}, {104726, 19}, {104725, 23},
			{104724, 26},
		},
	} },
	warlock = { treeID = 1116, guild = "9", groups = {
		{
			{105921, 1}, {105925, 2}, {105924, 3},
			{105923, 5}, {105922, 6}, {105920, 7},
			{105919, 9}, {105918, 10}, {105916, 11},
			{105917, 12}, {110876, 13}, {105914, 14},
			{105913, 15}, {105912, 18}, {105911, 19},
			{105910, 23}, {105909, 26},
		},
		{
			{105905, 1}, {105908, 2}, {105907, 3},
			{105906, 4}, {105902, 5}, {105904, 6},
			{105903, 7}, {105899, 8}, {105901, 9},
			{105900, 10}, {105898, 11}, {105897, 13},
			{105895, 15}, {105896, 16}, {105894, 17},
			{105892, 18}, {105893, 19}, {105891, 23},
			{105890, 26},
		},
		{
			{105881, 1}, {105889, 2}, {105888, 3},
			{105885, 5}, {105887, 6}, {105886, 7},
			{105883, 10}, {105884, 11}, {105882, 13},
			{105879, 14}, {105880, 15}, {105878, 17},
			{105876, 18}, {105877, 19}, {105875, 23},
			{105874, 26},
		},
	} },
	warrior = { treeID = 1117, guild = "1", groups = {
		{
			{105958, 1}, {105957, 2}, {105956, 3},
			{105955, 5}, {105954, 6}, {105952, 8},
			{105951, 10}, {105950, 11}, {105949, 13},
			{105948, 14}, {105947, 15}, {110524, 17},
			{105945, 18}, {105944, 19}, {110858, 21},
			{105942, 23}, {105941, 26},
		},
		{
			{105938, 2}, {105939, 3}, {110857, 6},
			{105937, 7}, {105953, 9}, {105935, 10},
			{105934, 11}, {105931, 12}, {105933, 13},
			{113636, 14}, {105932, 16}, {105978, 17},
			{105927, 18}, {113569, 19}, {105926, 20},
			{105977, 21}, {105928, 23}, {105930, 26},
		},
		{
			{105974, 1}, {105976, 2}, {113570, 3},
			{105975, 5}, {105969, 7}, {105972, 8},
			{105970, 9}, {105971, 10}, {105967, 11},
			{110856, 12}, {105968, 13}, {105966, 14},
			{105963, 15}, {105964, 17}, {105965, 18},
			{105961, 19}, {105962, 23}, {105959, 26},
		},
	} },
}

local function Positions(entries, grid)
	local positions = {}
	for index, entry in ipairs(entries) do
		positions[grid and entry[2] or index] = entry[1]
	end
	return positions
end

local function AddRanks(digits, slots, limit, ranks)
	if #digits > limit then return false end
	for index = 1, #digits do
		local rank = tonumber(digits:sub(index, index))
		if not rank then return false end
		if rank > 0 then
			local nodeID = slots[index]
			if not nodeID then return false end
			ranks[nodeID] = rank
		end
	end
	return true
end

local function Build(slug, profile, ranks, wowhead)
	return { class = C.SLUGS[slug], trees = {}, game = "forever", ordered = wowhead, read = function(tree)
		if slug == "druid" and ranks[104936] and not wowhead then
			-- These layouts still spend this position on Moonfury.
			return nil, L["This calculator link uses a different talent tree. Make a new WoW: Forever link in the calculator."]
		end
		return C.VerifiedRanks(tree, profile.treeID, nil, ranks)
	end }
end

local function TreeRanks(slug, digits, provider)
	local profile = CLASS[slug]
	if not profile then return nil end
	local trees, ranks = C.SplitTrees(digits), {}
	if #trees > #profile.groups then return nil end
	local grid = provider == "mobalytics"
	for group, part in ipairs(trees) do
		local entries = profile.groups[group]
		local positions = Positions(entries, grid)
		if provider == "seemeta" and slug == "hunter" and group == 2 then
			-- This position is parked outside the native tree. Keep the
			-- ordinal for following ranks, and refuse spending here.
			table.insert(positions, 12, false)
		end
		if not AddRanks(part, positions, grid and 28 or #positions, ranks) then return nil end
	end
	return Build(slug, profile, ranks, provider == "wowhead" or nil)
end

function C.ReadForeverWowhead(path)
	local slug, digits = path:match("^/forever/talent%-calc/([a-z]+)/vgakgd([%d%-]+)_t[0-5]/[0-9A-Za-z]+$")
	if not slug then slug, digits = path:match("^/forever/talent%-calc/([a-z]+)/vgakgd([%d%-]+)_t[0-5]$") end
	return slug and TreeRanks(slug, digits, "wowhead")
end

local function Register(key, site, domain, find)
	C.Register({ key = key, site = site, version = 1, find = function(text)
		local host, path = text:match("^https://([^/]+)(/.*)$")
		if not host or host:lower():gsub("^www%.", "") ~= domain then return nil end
		local found = #path <= 560 and find(path)
		if found then return found end
		return { error = L["EldoUI can't read %s talent links yet. If the site offers a talent string or a talent loadout string of the build, paste that instead."]:format(site) }
	end })
end

Register("mobalytics", "Mobalytics", "mobalytics.gg", function(path)
	local slug, digits = path:match("^/wow%-forever/([a-z]+)%-talent%-calculator%?t=([%d%-]+)$")
	return slug and TreeRanks(slug, digits, "mobalytics")
end)
Register("seemeta", "seemeta", "seemeta.com", function(path)
	local slug, digits = path:match("^/[a-z%-]+/wow%-forever/talent%-calculator/([a-z]+)%?build=([%d%-]+)$")
	return slug and TreeRanks(slug, digits, "seemeta")
end)
Register("guildorder", "Guild Order", "guildorder.com", function(path)
	local slug, classID, digits = path:match("^/games/wow_forever/tools/talents/([a-z]+)%?b=4%.f%.(%d+)%.(%d+)$")
	local profile = slug and CLASS[slug]
	if not profile or classID ~= profile.guild then return nil end
	local flat, ranks = {}, {}
	for _, entries in ipairs(profile.groups) do
		for _, entry in ipairs(entries) do flat[#flat + 1] = entry[1] end
	end
	if not AddRanks(digits, flat, #flat, ranks) then return nil end
	return Build(slug, profile, ranks)
end)
