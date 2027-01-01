-- Offline test: the Journal's lists hold what you can get in WoW: Forever.
-- Run from the repository root:
--   lua5.1 tools/lootguide/test_only_forever.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) with
-- the real EldoUI_LootData. Checked:
--   * the PvP page shows your side's battleground rewards only: none of the
--     other side's faction or quartermaster, all of your own, the ones both
--     sell on both sides, and everything with "both sides" on;
--   * class quest chains that run entirely in a raid Forever does not have
--     (the nine of Zul'Gurub) stay out of Attunements unless it shows all
--     content; the other class chains stay;
--   * items the client does not have, or that the game calls deprecated, are
--     in no collection, set, faction or honor list; every other one is;
--   * the best-in-slot chooser leaves out items nothing gives, until you
--     wear one, saw it on sale or saw a dungeon boss drop it.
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
E:SetModuleEnabled("LootGuide", true)
World.RunTimers(3)
local LG = E.LootGuide
assert(LG:LoadData() and LG:HasData(), "EldoUI_LootData is loaded")
local LD = EldoUI_LootData

---------------------------------------------------------------------------
-- PvP rewards of your side
---------------------------------------------------------------------------
-- The quartermasters' names, from the loot data, and the side each serves.
local VENDORS = {
	[13216] = { "Alliance", "av", "Gaelden Hammersmith" }, [13217] = { "Alliance", "av", "Thanthaldis Snowgleam" },
	[13218] = { "Horde", "av", "Grunnda Wolfheart" }, [13219] = { "Horde", "av", "Jekyll Flandring" },
	[14753] = { "Alliance", "wsg", "Illiyana Moonblaze" }, [14754] = { "Horde", "wsg", "Kelm Hargunth" },
	[15126] = { "Horde", "ab", "Rutherford Twing" }, [15127] = { "Alliance", "ab", "Samuel Hawke" },
}
local sellers = {} -- itemID -> { Alliance = true, Horde = true }
for npc, vendor in pairs(VENDORS) do
	Check(LG:Mob(npc) and LG:Mob(npc).name == vendor[3], "quartermaster " .. npc .. " is " .. vendor[3])
	for itemID in pairs(LG:VendorItems(npc) or {}) do
		sellers[itemID] = sellers[itemID] or {}
		sellers[itemID][vendor[1]] = true
	end
end
local FACTIONS = { [729] = "Horde", [730] = "Alliance", [889] = "Horde", [890] = "Alliance", [509] = "Alliance", [510] = "Horde",
	[2798] = "Horde", [2799] = "Alliance" }

local function Groups(side, all)
	UnitFactionGroup = function() return side, side end
	local has, count = {}, 0
	for group, list in pairs(LG:PvPGroups(all and "all" or nil)) do
		if group == "av" or group == "wsg" or group == "ab" or group == "di" then
			for _, itemID in ipairs(list) do has[itemID], count = group, count + 1 end
		end
	end
	return has, count
end
local all, allCount = Groups("Alliance", true)
Check(allCount == 328, "both sides: every battleground reward, got " .. allCount)
for _, side in ipairs({ "Alliance", "Horde" }) do
	local has, count = Groups(side)
	local wrong, lost, shared = 0, 0, 0
	for itemID in pairs(all) do
		local record = LG:ItemRecord(itemID)
		local sold = sellers[itemID]
		local faction = record and FACTIONS[record.repFaction or 0]
		local mine = sold and sold[side] or (not sold and faction == side)
		if has[itemID] and not mine then wrong = wrong + 1 end
		if mine and not has[itemID] then lost = lost + 1 end
		if sold and sold.Alliance and sold.Horde and has[itemID] then shared = shared + 1 end
	end
	Check(wrong == 0, side .. ": no reward only the other side gives, got " .. wrong)
	Check(lost == 0, side .. ": all of your side's rewards, missing " .. lost)
	Check(shared == 29, side .. ": the rewards both sides sell stay, got " .. shared)
	Check(count > 150, side .. ": " .. count .. " rewards")
end
-- Before the game says your side, nothing is left out.
UnitFactionGroup = function() return nil end
local _, unknown = Groups(nil)
Check(unknown == allCount, "side not known yet: every reward")
UnitFactionGroup = function() return "Alliance", "Alliance" end

---------------------------------------------------------------------------
-- Class chains of a raid Forever does not have
---------------------------------------------------------------------------
local A = E.Attunements
A:EnsureBuilt()
A.db.classQuests, A.db.showFaction, A.db.hideDone = "all", "all", false
local function ClassChains(content)
	A.db.showExpansions = content
	local shown, gurub = 0, 0
	for _, key in ipairs(A:List({ group = "class" })) do
		shown = shown + 1
		local inside = true
		for _, questID in ipairs(A:Get(key).quests or {}) do
			if LG:QuestInstance(questID) ~= "zg" then inside = false end
		end
		if inside and #(A:Get(key).quests or {}) > 0 then gurub = gurub + 1 end
	end
	return shown, gurub
end
Check(not LG:Playable(LG:InstanceInfo("zg")), "Zul'Gurub is not in WoW: Forever")
local shown, gurub = ClassChains("forever")
Check(gurub == 0, "Forever's content: no Zul'Gurub class chain, got " .. gurub)
local everything, allGurub = ClassChains("all")
Check(allGurub == 9, "all content: the nine Zul'Gurub chains, got " .. allGurub)
Check(everything - shown >= 9 and shown > 100, "Forever's content: the other class chains stay, got " .. shown)
A.db.showExpansions = "forever"

---------------------------------------------------------------------------
-- Items that are not in the game
---------------------------------------------------------------------------
local index = LG.CatalogueItemIndex()
local listed = {}
for _, name in ipairs({ "honor", "mounts", "pets", "tabards", "legendary", "epics" }) do
	for _, itemID in ipairs(index[name]) do listed[itemID] = name end
end
for _, list in pairs(index.sets) do for _, itemID in ipairs(list) do listed[itemID] = "sets" end end
for _, list in pairs(index.factions) do for _, entry in ipairs(list) do listed[entry.itemID] = "factions" end end
local nameless = 0
for itemID in pairs(listed) do if not LG:ItemRecord(itemID) then nameless = nameless + 1 end end
Check(nameless == 0, "no listed item without a record, got " .. nameless)
for _, itemID in ipairs({ 23051, 12400, 12413, 12423, 15754, 19760 }) do
	Check(LD.items[itemID] ~= nil and not listed[itemID], "item " .. itemID .. " is not in the client and in no list, got " .. tostring(listed[itemID]))
end
Check(LD.items[17802] ~= nil and not listed[17802], "the deprecated Thunderfury is in no list")
Check(listed[19019] == "legendary" and listed[17182] == "legendary" and listed[22589] == "legendary",
	"Thunderfury, Sulfuras and Atiesh are legendary items")
Check(#index.legendary == 21, "21 legendary items, got " .. #index.legendary)

---------------------------------------------------------------------------
-- The best-in-slot chooser
---------------------------------------------------------------------------
local LOCATIONS = { [6] = "INVTYPE_WAIST", [11] = "INVTYPE_FINGER" }
C_Item.GetItemInfoInstant = function(item)
	local itemID = tonumber(item) or tonumber(tostring(item):match("item:(%d+)"))
	local record = itemID and LG:ItemRecord(itemID)
	if record then return itemID, "", "", LOCATIONS[record.invType] or "", 134400, record.class, record.subclass end
end
GetItemInfoInstant = C_Item.GetItemInfoInstant
-- Any score will do: what is in the list counts, not its order.
LG.ScoreItem = function(_, itemID) local record = LG:ItemRecord(itemID) return record and (record.itemLevel or 0) + 1 or 0 end
local function Rings()
	local out, count, unknown = {}, 0, 0
	for _, row in ipairs(LG:BiSFlyoutRows(11, true)) do
		out[row.itemID], count = row, count + 1
		if #(LG:ItemSources(row.itemID) or {}) == 0 then unknown = unknown + 1 end
	end
	return out, count, unknown
end
local TEST_RING, TRUE_RING = 18970, 12548 -- Ring of Critical Testing 2; Magni's Will, a quest reward
Check(LG:ItemRecord(TEST_RING) and #(LG:ItemSources(TEST_RING) or {}) == 0, "the test ring is in the loot data and has no source")
local rows, count, unknownRows = Rings()
Check(count > 50, "the chooser lists rings, got " .. count)
Check(unknownRows == 0, "no ring that nothing gives, got " .. unknownRows)
Check(not rows[TEST_RING], "not the test ring")
Check(rows[TRUE_RING], "Magni's Will stays")
local player = LG:Player()
player.equipped[11] = TEST_RING
rows = Rings()
Check(rows[TEST_RING] and not rows[TEST_RING].onList, "a ring you wear is there, marked as not on your list")
player.equipped[11] = nil
Check(not Rings()[TEST_RING], "and gone again")
local cost = LG.SeenVendorCost
LG.SeenVendorCost = function(self, itemID) if itemID == TEST_RING then return { npc = 1, gold = 1 } end return cost(self, itemID) end
Check(Rings()[TEST_RING], "a ring you saw on sale is there")
LG.SeenVendorCost = cost
local observed = LG.ForeverItemSources
LG.ForeverItemSources = function(self, itemID, ...)
	if itemID == TEST_RING then return { { kind = "observed", dungeon = LG.FOREVER[1], encounter = 1, name = "Boss", count = 1 } } end
	return observed(self, itemID, ...)
end
Check(Rings()[TEST_RING], "a ring you saw a dungeon boss drop is there")
LG.ForeverItemSources = observed

if failed > 0 then
	print(("Only what WoW: Forever has: %d checks passed, %d failed"):format(passed, failed))
	os.exit(1)
end
print(("Only what WoW: Forever has: %d checks passed"):format(passed))
