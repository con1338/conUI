-- Offline test for EldoUI_LootData format 2 and its readers in the Loot
-- Guide. Run from the repository root:
--   lua5.1 tools/lootguide/test_lootdata_format.lua
-- Format 2 (BAUPLAN.md question 4, 05.12.2026) dropped the fields and tables
-- nothing read: Items.lua field 15 (spells), Creatures.lua's spawnCount,
-- creatureType, the object type and LD.objectLoot, Quests.lua's
-- exclusiveGroup, providedItem and maxRep, World.lua's LD.rareFlags,
-- Events.lua's schedule, phases and role notes, Instances.lua's area and
-- phase, Core.lua's licence and two counts, and Locale/zhCN.lua. The fields
-- after a removed one moved up, so their readers changed.
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) with
-- the real EldoUI_LootData and calls the readers on known records: for every
-- field that moved at least one item, creature or quest with its value (the
-- values are classic-db's at the commit in Core.lua). Checked: the item
-- record (LG:ItemRecord: flags, startsQuest, faction, honor rank, teaches),
-- the catalogue's item index (mounts, honor, factions) and quest reputation
-- index (LG:FactionQuests), the quest drop index (QuestDrops: startsQuest
-- of Items.lua, i<item> starters of Quests.lua), the creature record
-- (tameFamily), object names, the quest record (LG:Quest: every field after
-- activeQuest), LG:QuestReputation, LG:ItemQuests (reqItems), events; and
-- that the reader takes format 2 and not format 1 (status "old").
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/lootguide/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end
local function Is(got, want, what)
	Check(got == want, ("%s (got %s, want %s)"):format(what, tostring(got), tostring(want)))
end
local function Has(list, value)
	for _, v in ipairs(list or {}) do if v == value then return true end end
	return false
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
Check(LG and LG.active, "the Loot Guide runs")
Check(LG:LoadData() and LG:HasData(), "EldoUI_LootData is loaded")
World.RunTimers(3)
local LD = rawget(_G, "EldoUI_LootData")
Is(LD and LD.format, 2, "LD.format")
Is(LD and LD.version, "con-9", "LD.version")
-- con-3 adds Gold.lua, con-4 its chances, con-5 its fishing areas, con-6 and con-7 are classic-db 0be6987 and 9f8848e, con-8
-- adds the veins (LD.goldMine), con-9 is classic-db c68b2b7 with the same records, all with the same attunement data: the
-- guild sync's key stays that of con-2 at be949c5.
Is(LD and LD.attuneVersion, "con-2-be949c5", "LD.attuneVersion")

---------------------------------------------------------------------------
-- Items.lua: fields 15-19 (flags, startsQuest, faction:rank, honorRank,
-- teaches) moved up by one
---------------------------------------------------------------------------
local mount = LG:ItemRecord(1132)       -- Horn of the Timber Wolf: "...|762:75||||M"
Check(mount and mount.mount and mount.skill == 762 and mount.skillRank == 75 and mount.raceMask == 690,
	"item 1132: a mount (flags), with its riding skill and races")
Is(LG:ItemRecord(14156) and LG:ItemRecord(14156).bagSlots, 18, "item 14156 Bottomless Bag: B18 in flags")
local schedule = LG:ItemRecord(1307)    -- Gold Pickup Schedule: "...|U|123"
Check(schedule and schedule.unique, "item 1307: unique (flags)")
Is(schedule and schedule.startsQuest, 123, "item 1307: startsQuest")
local transmute = LG:ItemRecord(13482)  -- Recipe: Transmute Air to Fire: "...|529:5||17559"
Is(transmute and transmute.repFaction, 529, "item 13482: faction")
Is(transmute and transmute.repStanding, 5, "item 13482: standing")
Is(transmute and transmute.teaches, 17559, "item 13482: teaches")
Is(transmute and transmute.skill, 171, "item 13482: skill (field 11, unchanged)")
local sword = LG:ItemRecord(12584)      -- Grand Marshal's Longsword: "...|138-207@2900|||||18"
Is(sword and sword.honorRank, 14, "item 12584: honor rank 18 (rank 14)")
Is(sword and sword.weapon, "138-207@2900", "item 12584: weapon (field 13, unchanged)")
Is(sword and sword.stats.ap, 28, "item 12584: stats (field 12, unchanged)")
Check(sword and not sword.mount and sword.startsQuest == nil and sword.teaches == nil,
	"item 12584: no flags, no quest, no craft")
Is(LG:ItemRecord(728) and LG:ItemRecord(728).teaches, 2543, "item 728 Recipe: Westfall Stew: teaches")
Is(LG:Recipe(728) and LG:Recipe(728).id, 2543, "LG:Recipe(728): the craft it teaches")

local index = LG.CatalogueItemIndex()
Check(Has(index.mounts, 1132), "the catalogue's mounts: item 1132 (flags)")
Check(Has(index.honor, 12584), "the catalogue's honor items: item 12584 (honorRank)")
local inFaction
for _, entry in ipairs(index.factions[529] or {}) do
	if entry.itemID == 13482 then inFaction = entry.standing end
end
Is(inFaction, 5, "the catalogue's faction 529: item 13482 at standing 5 (faction:rank)")

local drops = E.QuestDrops:BuildIndex()
local function Drop(index, npc, item, quest)
	for _, entry in ipairs(index and index[npc] or {}) do
		if entry.item == item and entry.quest == quest then return entry end
	end
end
Check(Drop(drops, 100, 1307, 123) ~= nil, "quest drops: npc 100 drops item 1307, which starts quest 123")
-- In the data every startsQuest item is also an i<item> starter of its
-- quest, so each way gets a record of its own here: an item only its
-- startsQuest (Items.lua field 16) ties to a quest, and an item only a
-- quest's starts (Quests.lua field 12, Journey.lua field 7) names.
LD.items[990001] = "Test Letter|1|12|0|0|1|0|||1|||||U|991001"
LD.items[990002] = "Test Note|1|12|0|0|1|0|||1"
LD.items[990003] = "Test Map|1|12|0|0|1|0|||1"
LD.quests[991002] = "Test Quest|1|1|||12||||||i990002|n100"
LD.journey[991003] = "Test Journey|1|1|||12|i990003|n100"
LD.sources[990001], LD.sources[990002], LD.sources[990003] = "n100:50", "n100:40", "n100:30"
E.QuestDrops:ForgetIndex()
drops = E.QuestDrops:BuildIndex()
Check(Drop(drops, 100, 990001, 991001) ~= nil, "quest drops: an item's startsQuest alone (Items.lua field 16)")
Check(Drop(drops, 100, 990002, 991002) ~= nil, "quest drops: an i<item> starter of LD.quests alone (field 12)")
Check(Drop(drops, 100, 990003, 991003) ~= nil, "quest drops: an i<item> starter of LD.journey alone (field 7)")
LD.items[990001], LD.items[990002], LD.items[990003] = nil, nil, nil
LD.quests[991002], LD.journey[991003] = nil, nil
LD.sources[990001], LD.sources[990002], LD.sources[990003] = nil, nil, nil
E.QuestDrops:ForgetIndex()
LG:ClearDataCaches()

-- A WoW: Forever faction reward whose Classic record names a faction keeps
-- the Classic one (Catalogue.lua reads the Classic faction:rank, field 17).
E.foreverFactions = E.foreverFactions or {}
E.foreverFactions.items = E.foreverFactions.items or {}
local savedForever = { E.foreverFactions.items[13482], E.foreverFactions.items[1132] }
-- "name|quality|class|subclass|slot|itemLevel|reqLevel|classMask|side|set|faction:standing"
E.foreverFactions.items[13482] = "Recipe: Transmute Air to Fire|2|9|6|0|55|0||||999001:5"
E.foreverFactions.items[1132] = "Horn of the Timber Wolf|3|15|0|0|40|40||||999001:6"
LG:ClearCatalogIndexes()
local foreverIndex = LG.CatalogueItemIndex()
local listedForever = {}
for _, entry in ipairs(foreverIndex.factions[999001] or {}) do listedForever[entry.itemID] = entry.standing end
Is(listedForever[1132], 6, "a Forever faction reward whose Classic record has no faction: listed")
Is(listedForever[13482], nil, "a Forever faction reward whose Classic record has one keeps the Classic faction (field 17)")
E.foreverFactions.items[13482], E.foreverFactions.items[1132] = savedForever[1], savedForever[2]
LG:ClearCatalogIndexes()

---------------------------------------------------------------------------
-- Creatures.lua: tameFamily is field 7; objects are only the name
---------------------------------------------------------------------------
local spider = LG:Mob(30)               -- Forest Spider: "Forest Spider|5|6|0||382|3"
Check(spider and spider.tameable and spider.family == 3, "creature 30: a tameable spider (family 3)")
Is(spider and spider.display, 382, "creature 30: displayID")
Check(spider and spider.spawns == nil and spider.creatureType == nil, "creature 30: no spawnCount, no creatureType")
Is(LG:FamilyName(spider and spider.family), "Spider", "creature 30: the family's name")
local noFamily
for npc, packed in pairs(LD.mobs) do
	if select(2, packed:gsub("|", "")) == 5 then noFamily = npc break end
end
Check(noFamily and LG:Mob(noFamily) and not LG:Mob(noFamily).tameable and LG:Mob(noFamily).family == nil,
	"a creature with six fields has no family")
Is(LG:ObjectName(31), "Old Lion Statue", "object 31: the name")

---------------------------------------------------------------------------
-- Quests.lua: fields after activeQuest moved up (exclusiveGroup, providedItem
-- and maxRep are gone)
---------------------------------------------------------------------------
local mightstone = LG:Quest(8418)       -- Forging the Mightstone
Check(mightstone ~= nil, "quest 8418 is there")
if mightstone then
	Is(mightstone.instance, "sunken", "quest 8418: instanceKey (field 7)")
	Check(Has(mightstone.allOf, 8416), "quest 8418: allOf 8416 (field 8)")
	Check(mightstone.starts[1] and mightstone.starts[1].kind == "npc" and mightstone.starts[1].id == 10838,
		"quest 8418: starts n10838 (field 12)")
	Check(mightstone.ends[1] and mightstone.ends[1].id == 10838, "quest 8418: ends n10838 (field 13)")
	Check(mightstone.reqItems[1] and mightstone.reqItems[1].id == 20606 and mightstone.reqItems[1].count == 2,
		"quest 8418: reqItems 20606:2 (field 14)")
	Check(mightstone.choice[1] and mightstone.choice[1].id == 20504, "quest 8418: choiceRewards 20504 (field 16)")
	Check(mightstone.rewards[1] and mightstone.rewards[1].id == 20620, "quest 8418: rewards 20620 (field 17)")
	Is(mightstone.money, 15500, "quest 8418: money (field 18)")
	Is(mightstone.moneyAtMax, 3810, "quest 8418: moneyAtMax (field 19)")
	Check(mightstone.reputation[1] and mightstone.reputation[1].faction == 529 and mightstone.reputation[1].value == 150,
		"quest 8418: reputation 529:150 (field 20)")
	Is(mightstone.type, 81, "quest 8418: type (field 21)")
	Check(mightstone.exclusiveGroup == nil and mightstone.providedItem == nil, "quest 8418: no exclusiveGroup, providedItem")
end
local sharptalon = LG:Quest(2)            -- Sharptalon's Claw: starts i16305, ends n12696
Check(sharptalon and sharptalon.starts[1] and sharptalon.starts[1].kind == "item" and sharptalon.starts[1].id == 16305,
	"quest 2: starts i16305 (field 12)")
Check(sharptalon and sharptalon.ends[1] and sharptalon.ends[1].kind == "npc" and sharptalon.ends[1].id == 12696,
	"quest 2: ends n12696 (field 13)")
Is(LG:Quest(4322) and LG:Quest(4322).nextInChain, 6402, "quest 4322 Jail Break!: nextInChain (field 11)")
local disharmony = LG:Quest(3907)
local target = disharmony and disharmony.reqTargets[1]
Check(target and target.kind == "npc" and target.id == 9017 and target.count == 1,
	"quest 3907 Disharmony of Fire: reqTargets n9017:1 (field 15)")
Is(LG:Quest(972) and LG:Quest(972).activeQuest, 1103, "quest 972 Water Sapta: activeQuest (field 10)")
local tharil = LG:Quest(19)             -- Tharil'zun: "...|1530|72:350|1|2"
Is(tharil and tharil.suggested, 2, "quest 19: suggestedPlayers (field 22)")
Is(tharil and tharil.type, 1, "quest 19: type (field 21)")
Is(tharil and tharil.moneyAtMax, 1530, "quest 19: moneyAtMax (field 19)")
Is(tharil and tharil.money, nil, "quest 19: no money (field 18 empty)")
Is(LG:Quest(768) and LG:Quest(768).skill, 393, "quest 768 Gathering Leather: skill 393 (field 23)")
local crocolisk = LG:Quest(484)         -- Young Crocolisk Skins: "...|47:9000"
Check(crocolisk and crocolisk.minRep and crocolisk.minRep.faction == 47 and crocolisk.minRep.value == 9000,
	"quest 484: minRep 47:9000 (field 24)")
local faction, value = LG:QuestReputation(484)
Check(faction == 47 and value == 9000, "LG:QuestReputation(484): 47, 9000 (field 24)")
local repQuests = {}
for _, list in pairs(LG:FactionQuests(47)) do for _, q in ipairs(list) do repQuests[q] = true end end
Check(repQuests[484], "LG:FactionQuests(47): quest 484 (field 24)")
Is(LG:Quest(164) and LG:Quest(164).breadcrumbFor, 95, "quest 164 Deliveries to Sven: breadcrumbFor (field 25)")
Is(LG:QuestInstance(8418), "sunken", "LG:QuestInstance(8418) (field 7)")
local itemQuests = LG:ItemQuests(20606)
Check(itemQuests and Has(itemQuests.needed, 8418), "LG:ItemQuests(20606): quest 8418 needs it (reqItems, field 14)")
Is(LG:QuestTitle(8418), "Forging the Mightstone", "LG:QuestTitle (field 1)")

---------------------------------------------------------------------------
-- Events.lua, World.lua, Core.lua: removed tables and keys
---------------------------------------------------------------------------
local midsummer = LG:Event(1)
Check(midsummer and midsummer.name == "Midsummer Fire Festival" and midsummer.holiday == 341
	and Has(midsummer.quests, 9319), "event 1: name, holiday, quests")
Check(midsummer and midsummer.every == nil and midsummer.length == nil and midsummer.phase == nil,
	"event 1: no schedule, no phase")
Check(LD.objectLoot == nil and LD.rareFlags == nil and LD.phases == nil and LD.phaseByFaction == nil
	and LD.phaseHonor == nil and LD.roleNotes == nil and LD.license == nil, "the removed tables are gone")
Check(LD.counts.services == nil and LD.counts.worldDrops == nil and LD.counts.items > 0, "LD.counts")
Check(LG.Phases == nil and LG.RoleNote == nil, "no readers of the removed phases and role notes")
local instance = LG:Instance("sunken")
Check(instance and instance.name and instance.area == nil and instance.phase == nil, "an instance without area, phase")
Check(LD.L == nil, "an English client has no LD.L")

---------------------------------------------------------------------------
-- Gold.lua (con-3, chances since con-4): its own format number, records that read back, and every
-- reference, item, name and spawn it names is there
---------------------------------------------------------------------------
Is(LD.goldFormat, 1, "LD.goldFormat")
local goldCount = 0
for _ in pairs(LD.goldMobs or {}) do goldCount = goldCount + 1 end
Check(goldCount > 2800 and goldCount == LD.counts.goldMobs, "LD.counts.goldMobs is the number of LD.goldMobs (" .. goldCount .. ")")
-- Deathstrike Tarantula: level 40-41, no coins, 20 spawns in the Swamp of Sorrows, 375 s, hostile to both sides
Check((LD.goldMobs[769] or ""):find("^40:41:0|0|0:%-10598:%-3581:20:375:17|hh|") ~= nil, "goldMobs[769]")
Check((LD.goldMobs[5615] or ""):find("^43:44:0|236.5|1:") ~= nil, "goldMobs[5615]: coins 236.5")
Check((LD.goldRefs[60139] or ""):find("q2a30:") ~= nil, "goldRefs[60139]: a lump of green armor, band 30")
local badRecord, badRef, badItem, mobs = nil, nil, nil, LD.mobs
local function Drops(text)
	for part in text:gmatch("[^,]+") do
		local ref = part:match("^r(%d+):[%d.e-]+$")
		local itemID = part:match("^(%d+):[%d.e-]+$")
		local lump = part:match("^q[0-5][awoAWO]%d+:[%d.e-]+:[%d.e-]+$")
		local chanceItem, chance = part:match("^c(%d+):([%d.e-]+)$")
		if chanceItem then
			chance = tonumber(chance)
			if not (chance and chance > 0 and chance <= 1) then badRecord = part end
		elseif ref then
			if not LD.goldRefs[tonumber(ref)] then badRef = ref end
		elseif itemID then
			if not (LD.goldItems[tonumber(itemID)] or LD.goldFishItems[tonumber(itemID)]) then badItem = itemID end
		elseif not lump then
			badRecord = part
		end
	end
end
for npc, text in pairs(LD.goldMobs) do
	local head, drops = text:match("^(%d+:%d+:[01]|[%d.]+|%d+:%-?%d+:%-?%d+:[%d.]+:%d+:%d+|[hnf][hnf])|(.*)$")
	if not head then badRecord = npc else Drops(drops) end
end
for _, text in pairs(LD.goldRefs) do Drops(text) end
Is(badRecord, nil, "every goldMobs record and drop has the documented form")
Is(badRef, nil, "every reference a drop names is in goldRefs")
Is(badItem, nil, "every item a drop names is in goldItems or goldFishItems")
-- con-5: the fishing areas: "zone|skill|drops", every drop known; goldFishItems only items no creature gives
local fishCount, badFish = 0, nil
for area, text in pairs(LD.goldFish or {}) do
	fishCount = fishCount + 1
	local zone, drops = text:match("^(%d+)|%-?%d*|(.*)$")
	if not zone or zone == tostring(area) then badFish = area else Drops(drops) end
end
Check(fishCount > 100 and badFish == nil, "goldFish: " .. fishCount .. " areas of the documented form")
Is(badRecord, nil, "goldFish: every drop has the documented form")
Is(badRef, nil, "goldFish: every reference is in goldRefs")
Is(badItem, nil, "goldFish: every item is in goldItems or goldFishItems")
local fishBoth
for item in pairs(LD.goldFishItems or {}) do if LD.goldItems[item] then fishBoth = item end end
Is(fishBoth, nil, "goldFishItems: only items goldItems lacks (the creatures' lump factors stay)")
-- Tanaris (440): skill 205, its own table; Booty Bay (35): Stranglethorn's skill 130, a table of its own;
-- Zul'Gurub (19), a subzone of Stranglethorn: skill 330, Stranglethorn's table
Is(LD.goldFish[440], "0|205|r11009:1,r13755:.1,c13756:.1935", "goldFish[440] Tanaris: with the seasonal fish")
Is(LD.goldRefs[13755], "13755:.4877,13756:.5123", "goldRefs[13755]: Winter Squid and Summer Bass by the share of their seasons")
Is(LD.goldFish[297], "33|205|r13755:.1", "goldFish[297] Jaguero Isle: only the seasonal fish, its own table")
Is(LD.goldFish[300], "8|130|", "goldFish[300] Misty Reed Strand: a table of quest fish only, written empty")
-- Fishing writes every item singly (no lumps: a rare trophy fish keeps WoW: Forever's sell price), so every item
-- of goldFishItems is read and every fish of ForeverGold.lua counts
local fishRead, fishLump = {}, nil
local function FishWalk(text, busy)
	for part in text:gmatch("[^,]+") do
		local ref = part:match("^r(%d+):")
		local itemID = part:match("^(%d+):")
		if part:match("^q") then fishLump = part end
		if itemID then fishRead[tonumber(itemID)] = true end
		if ref and not busy[ref] then
			busy[ref] = true
			FishWalk(LD.goldRefs[tonumber(ref)] or "", busy)
		end
	end
end
for _, text in pairs(LD.goldFish) do FishWalk(text:match("^%d+|%-?%d*|(.*)$"), {}) end
Is(fishLump, nil, "no lump in the fishing areas or their references (no world drop table there)")
local unread, foreverUnread, foreverFish = nil, nil, 0
for item in pairs(LD.goldFishItems) do if not fishRead[item] then unread = item end end
for item in pairs(E.ForeverGold.items or {}) do
	if LD.goldFishItems[item] then
		foreverFish = foreverFish + 1
		if not fishRead[item] then foreverUnread = item end
	end
end
Is(unread, nil, "every item of goldFishItems is read by a fishing area")
Check(foreverFish > 30 and foreverUnread == nil, "every fish of ForeverGold.lua is read (" .. foreverFish .. ")")
Is(LD.goldFish[35], "33|130|r11007:1", "goldFish[35] Booty Bay")
Is(LD.goldFish[19], "33|330|r11006:1", "goldFish[19] Zul'Gurub: the zone's table, its own skill")
Is(LD.goldFish[2717], nil, "goldFish: no dungeon (Molten Core)")
local badName, badSpawn
for npc in pairs(LD.goldNames) do if not LD.goldMobs[npc] or mobs[npc] then badName = npc end end
for npc in pairs(LD.goldSpawns) do if not LD.goldMobs[npc] or LD.spawns[npc] then badSpawn = npc end end
Is(badName, nil, "goldNames: only gold mobs LD.mobs lacks")
Is(badSpawn, nil, "goldSpawns: only gold mobs LD.spawns lacks")
-- con-4: the chance a corpse has loot, below 1 only, for gold mobs
local badLoot, lootCount = nil, 0
for npc, chance in pairs(LD.goldLoot or {}) do
	lootCount = lootCount + 1
	if not LD.goldMobs[npc] or type(chance) ~= "number" or chance <= 0 or chance >= 1 then badLoot = npc end
end
Check(lootCount > 800 and badLoot == nil, "goldLoot: chances below 1 of gold mobs (" .. lootCount .. ")")
Is(LD.goldLoot[769], 0.8598, "goldLoot[769] Deathstrike Tarantula: loot in 86 % of kills")
Is(LD.goldLoot[5615], nil, "goldLoot: a creature with coins always has loot")
Check((LD.goldMobs[2592] or ""):find(",c7912:.2678", 1, true) ~= nil, "goldMobs[2592]: a chance entry")
Check((LD.goldItems[4337] or ""):find("^%d+:1:%d+:o:0$") ~= nil, "goldItems[4337] Thick Spider's Silk: white, unbound")
-- The sums read it in the real game start (no saved prices: vendor prices and the hint).
local gold = LG.Gold and LG.Gold:RankNow({ level = 42 })
Check(gold and #gold.entries > 100 and gold.noScan, "LG.Gold ranks the mobs of level 42 from Gold.lua, without a scan")
Is(LG.Gold and LG.Gold:ScanState().state, "none", "LG.Gold: no saved prices")
Check(E.ForeverGold and type(E.ForeverGold.disenchant) == "table" and #E.ForeverGold.disenchant > 40,
	"Data/ForeverGold.lua: Forever's disenchant bands are loaded")

---------------------------------------------------------------------------
-- The format check: 2 is read, 1 is "old"
---------------------------------------------------------------------------
LG:ForgetData()
LD.format = 1
Check(not LG:LoadData(), "format 1: not loaded")
Is((LG:DataStatus()), "old", "format 1: status old")
Is(LG:ItemRecord(1132), nil, "format 1: no records")
LG:ForgetData()
LD.format = 2
Check(LG:LoadData() and LG:HasData(), "format 2: loaded again")
Is((LG:DataStatus()), "loaded", "format 2: status loaded")
Is(LG:DataStatusText(true), "EldoUI_LootData con-9", "the footer names the version")

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for i = 1, math.min(#errors, 20) do print("  " .. errors[i]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
