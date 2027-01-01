-- Offline test: which object a catch is remembered under as a fishing pool
-- (EldoUI/Modules/Gathering/Core.lua, M:PoolName). Run from the repository
-- root:
--   lua5.1 tools/fishing/test_pool_names.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) and
-- plays hover, cast and loot. Checked: a mailbox, a herb or a chest you
-- pointed at in the last 90 seconds is no pool, alone or after the pool you
-- hovered before it; every pool of the original game is one, and so are an
-- object with an id of WoW: Forever's own and one whose tooltip carries no
-- id; the pool the loot names counts without hovering it again; the bobber
-- never counts.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/fishing/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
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
E:SetModuleEnabled("Gathering", true)
World.RunTimers(3)
local M = E:GetModule("Gathering")
assert(M and M.active, "the Gathering module runs")

local now = 1000
GetTime = function() return now end
IsFishingLoot = function() return true end
local BOBBER = 35591
local lootSource
GetLootSourceInfo = function() return ("GameObject-0-1-2-3-%d-0000CC"):format(lootSource or BOBBER) end
local recorded
M.Record = function(_, catch) recorded = catch.name end

local function Hover(name, entry)
	M:OnObjectTooltip(GameTooltip, { guid = entry and ("GameObject-0-1-2-3-%d-0000AA"):format(entry) or nil, lines = { { leftText = name } } })
	now = now + 5
end
-- Point at the objects, cast, click the bobber, loot: the pool remembered.
local function Catch(...)
	now = now + 1000
	recorded = nil
	for _, object in ipairs({ ... }) do Hover(object[1], object[2]) end
	now = now + 30
	M:FishingCast(1453, 0.5, 0.5)
	now = now + 15
	Hover("Fishing Bobber", BOBBER)
	now = now - 4
	M:OnLootOpened(false)
	return recorded
end

local POOL = { "Greater Sagefish School", 180684 }
Check(Catch(POOL) == POOL[1], "the pool you pointed at")
Check(Catch() == nil, "open water: nothing")
Check(Catch({ "Mailbox", 32349 }) == nil, "a mailbox is no pool, got " .. tostring(Catch({ "Mailbox", 32349 })))
Check(Catch({ "Peacebloom", 1618 }) == nil, "a herb is no pool")
Check(Catch({ "Battered Chest", 2843 }) == nil, "a chest is no pool")
Check(Catch(POOL, { "Mailbox", 32349 }) == POOL[1], "the pool you pointed at before the mailbox")
Check(Catch({ "Whispering Pool", 451234 }) == "Whispering Pool", "an object of WoW: Forever's own")
Check(Catch({ "Oily Blackmouth School" }) == "Oily Blackmouth School", "an object whose tooltip carries no id")
Check(Catch({ "Fishing Bobber", BOBBER }) == nil, "the bobber of the cast before is no pool")
-- Every pool of the original game (type 25 in classic-db's objects).
for _, entry in ipairs({ 180184, 180248, 180369, 180582, 180655, 180656, 180657, 180658, 180661, 180662, 180663, 180664, 180682, 180683,
	180684, 180685, 180712, 180750, 180751, 180752, 180753, 180900, 180901, 180902 }) do
	Check(Catch({ "Pool " .. entry, entry }) == "Pool " .. entry, "pool " .. entry)
end
lootSource = 452000
Hover("Moonlit Pool", lootSource)
Check(Catch({ "Mailbox", 32349 }) == "Moonlit Pool", "the pool the loot names, hovered long before")

if failed > 0 then
	print(("Fishing pools: %d checks passed, %d failed"):format(passed, failed))
	os.exit(1)
end
print(("Fishing pools: %d checks passed"):format(passed))
