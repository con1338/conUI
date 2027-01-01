-- Offline test: every place that shows a dungeon's levels says the same as
-- the game's own group finder. Run from the repository root:
--   lua5.1 tools/lootguide/test_dungeon_levels.lua
-- The levels below are the client table GroupFinderActivity of WoW: Forever
-- 1.60.1.71619. They are kept in four places, each checked against it:
-- Zone Info (EldoUI/Data/Zones.lua), the loot data (EldoUI_LootData/
-- Instances.lua, from tools/lootdata/overrides/instances.json), the
-- Journal's Forever dungeons (EldoUI/Modules/LootGuide/Forever.lua) and the
-- Group Board (EldoUI_GroupBoard/Catalog.lua). Zone Info lists a dungeon
-- with wings once, from the lowest wing's first to the highest's last level.
-- A dungeon that is in none of them or has no row here fails too.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/lootguide/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
for _, name in ipairs({ "EldoUI_LootData", "EldoUI_Locale_deDE", "EldoUI_GroupBoard" }) do World.AddAddon(name) end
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
World.LoadAddOn("EldoUI_GroupBoard")
local Catalog = World.addons.EldoUI_GroupBoard.ns.Catalog

-- The game's name, min, max, then the keys: Zone Info, loot data, Group
-- Board, Journal ("-" = not in it).
local GAME = {
	{ "Ragefire Chasm", 13, 18, "ragefire", "ragefire", "ragefire", "-" },
	{ "Hall of Thanes", 13, 20, "thanes", "-", "-", "forever:thanes" },
	{ "Wailing Caverns", 15, 24, "wailing", "wailing", "wailing", "-" },
	{ "Ruins of Lordaeron", 15, 22, "lordaeron", "-", "-", "forever:lordaeron" },
	{ "Deadmines", 17, 26, "deadmines", "deadmines", "deadmines", "-" },
	{ "Shadowfang Keep", 20, 30, "shadowfang", "shadowfang", "shadowfang", "-" },
	{ "Blackfathom Deeps", 24, 32, "blackfathom", "blackfathom", "blackfathom", "-" },
	{ "Stormwind Stockades", 24, 32, "stockade", "stockade", "stockade", "-" },
	{ "Excavation Site: Wetlands", 26, 33, "excavation", "-", "-", "forever:excavation" },
	{ "City of Dalaran", 28, 35, "dalaran", "-", "-", "forever:dalaran" },
	{ "Gnomeregan", 29, 38, "gnomeregan", "gnomeregan", "gnomeregan", "-" },
	{ "Razorfen Kraul", 29, 38, "kraul", "kraul", "kraul", "-" },
	{ "Scarlet Monastery", 30, 46, "scarlet", "-", "sm", "-" }, -- all four wings
	{ "Scarlet Monastery - Graveyard", 30, 38, "-", "sm_gy", "sm_gy", "-" },
	{ "Scarlet Monastery - Library", 33, 41, "-", "sm_lib", "sm_lib", "-" },
	{ "Scarlet Monastery - Armory", 36, 44, "-", "sm_arm", "sm_arm", "-" },
	{ "Scarlet Monastery - Cathedral", 38, 46, "-", "sm_cath", "sm_cath", "-" },
	{ "The Drowned City", 35, 42, "drownedcity", "-", "-", "forever:drowned" },
	{ "Razorfen Downs", 37, 46, "downs", "downs", "downs", "-" },
	{ "Krol'dok Stronghold", 40, 47, "kroldok", "-", "-", "forever:kroldok" },
	{ "Uldaman", 41, 51, "uldaman", "uldaman", "uldaman", "-" },
	{ "Zul'Farrak", 44, 54, "zulfarrak", "zulfarrak", "zulfarrak", "-" },
	{ "Maraudon", 46, 55, "maraudon", "maraudon", "maraudon", "-" },
	{ "Alcaz Prison", 48, 55, "alcaz", "-", "-", "forever:alcaz" },
	{ "Sunken Temple", 50, 60, "sunken", "sunken", "sunken", "-" },
	{ "Blackrock Depths", 52, 60, "brd", "brd", "brd", "-" },
	{ "Dire Maul", 54, 60, "diremaul", "-", "diremaul", "-" }, -- all three wings
	{ "Dire Maul (East)", 54, 60, "-", "dm_east", "dm_east", "-" },
	{ "Dire Maul (West)", 56, 60, "-", "dm_west", "dm_west", "-" },
	{ "Dire Maul (North)", 56, 60, "-", "dm_north", "dm_north", "-" },
	{ "Blackrock Spire", 55, 60, "brs", "-", "brs", "-" }, -- both halves
	{ "Lower Blackrock Spire", 55, 60, "-", "lbrs", "lbrs", "-" },
	{ "Upper Blackrock Spire", 59, 60, "-", "ubrs", "ubrs", "-" },
	{ "Blackmaw Hold", 55, 60, "blackmaw", "-", "-", "forever:blackmaw" },
	{ "Scholomance", 58, 60, "scholomance", "scholomance", "scholomance", "-" },
	{ "Stratholme", 58, 60, "stratholme", "-", "strat", "-" },
	{ "Stratholme (Main Gate)", 58, 60, "-", "strat_live", "strat_live", "-" },
	{ "Stratholme (Service Gate)", 58, 60, "-", "strat_ud", "strat_ud", "-" },
	{ "The Shaper's Terrace", 58, 60, "shapersterrace", "-", "-", "forever:shaper" },
}

local journal = {}
for _, dungeon in ipairs(LG.FOREVER) do journal[dungeon.key] = dungeon end
local board = {}
for key, entry in pairs(Catalog.entries) do
	-- The Group Board takes the Forever dungeons' levels from the game.
	if entry.min then board[key] = entry end
end
for column, place in ipairs({
	{ "Zone Info", E.zoneData.instances }, { "loot data", EldoUI_LootData.instances },
	{ "Group Board", board }, { "Journal", journal },
}) do
	local name, rows = place[1], place[2]
	local named = {}
	for _, game in ipairs(GAME) do
		local key = game[3 + column]
		if key ~= "-" then
			named[key] = true
			local row = rows[key]
			Check(row and row.min == game[2] and row.max == game[3], ("%s, %s: %d-%d, got %s-%s"):format(name, game[1], game[2], game[3],
				tostring(row and row.min), tostring(row and row.max)))
		end
	end
	for key, row in pairs(rows) do
		Check(named[key] or row.kind == "raid", ("%s: %s is checked here"):format(name, tostring(key)))
	end
end

if failed > 0 then
	print(("Dungeon levels: %d checks passed, %d failed"):format(passed, failed))
	os.exit(1)
end
print(("Dungeon levels: %d checks passed"):format(passed))
