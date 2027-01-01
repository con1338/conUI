-- EldoUI Loot Guide: the dungeons WoW: Forever added.
--
-- The loot data has none of these dungeons, and the client's dungeon
-- finder lists one only once it is open to you. So the Journal always
-- knows them from this list: name, level range and zone. Live data wins: a
-- dungeon the dungeon finder lists takes its name, levels and art from the
-- client.
--
-- The level ranges are those of the game's own group finder, the zones the
-- ones the game gave when it announced the nine dungeons. The bosses are not listed here: they come from the
-- client's encounter list (Data/ForeverDungeons.lua). Their loot is what
-- community guides list for each boss (Data/ForeverDungeonLoot.lua: no
-- chances, unconfirmed) and the items you see each boss drop, which
-- confirm the guides' rows.
--
--   key      the Journal's key for the dungeon
--   map      the instance's map ID (GetInstanceInfo's instanceID and the
--            dungeon finder's map), from the client's Map table: matched
--            first, so every client language finds the dungeon
--   name     its English name; the client calls two of them "Excavation
--            Site: Wetlands" and "The Shaper's Terrace", and the dungeon
--            finder's own name wins once it lists the dungeon
--   min/max  the level range of the game's group finder (GroupFinderActivity)
--   zone     the zone's map ID (the client names it in your language)
--   zoneName the zone's English name, where the map lookup can fail
--   aliases  the short forms and name words players type for it
local _, E = ...
local LG = E.LootGuide
if not LG then return end

LG.FOREVER = {
	{ key = "forever:thanes", map = 3065, name = "The Hall of Thanes", min = 13, max = 20, zone = 1426, aliases = { "hot", "thanes" } },
	{ key = "forever:lordaeron", map = 2999, name = "Ruins of Lordaeron", min = 15, max = 22, zone = 1420, aliases = { "rol", "ruins", "lordaeron" } },
	{ key = "forever:excavation", map = 2998, name = "Excavation Site", min = 26, max = 33, zone = 1437, aliases = { "excavation" } },
	{ key = "forever:dalaran", map = 2959, name = "City of Dalaran", min = 28, max = 35, zone = 1416, aliases = { "dalaran" } },
	{ key = "forever:drowned", map = 2970, name = "The Drowned City", min = 35, max = 42, zone = 1434, aliases = { "drowned" } },
	{ key = "forever:kroldok", map = 3039, name = "Krol'dok Stronghold", min = 40, max = 47, zone = 2548, zoneName = "Riverglades", aliases = { "krol", "kroldok" } },
	{ key = "forever:alcaz", map = 2994, name = "Alcaz Prison", min = 48, max = 55, zone = 1445, aliases = { "alcaz" } },
	{ key = "forever:blackmaw", map = 2974, name = "Blackmaw Hold", min = 55, max = 60, zone = 1447, aliases = { "blackmaw" } },
	{ key = "forever:shaper", map = 3001, name = "The Shapers Terrace", min = 58, max = 60, zone = 1449, aliases = { "st", "shaper", "terrace" } },
}

-- WoW: Forever's first raid tier, announced to open on December 9, 2026,
-- together with Onyxia's Lair. Bosses and loot are added from the game once
-- the raids open, like the dungeons above.
LG.FOREVER_RAIDS = {
	{ key = "forever:barrow", name = "Barrow Deeps", min = 60, max = 60, size = 10, zoneName = "Mount Hyjal", aliases = { "bd", "barrow", "deeps" } },
	{ key = "forever:hyjal", name = "Hyjal Summit", min = 60, max = 60, size = 20, zoneName = "Mount Hyjal", aliases = { "hs", "hyjal" } },
}

-- WoW: Forever's schedule, as Blizzard announced it. It has no numbered
-- content phases: content opens in steps on announced days. Each step
-- lists the instances that open with it; everything else is open since
-- launch. A step counts as open from its day (UTC; the raids open
-- worldwide at one moment that day).
--   key        the step's key
--   name       what the guide calls it
--   opens      { year, month, day } the announced day (none: open at launch)
--   instances  the Journal keys that open with it
LG.FOREVER_SCHEDULE = {
	{ key = "launch", name = E.Key("Launch content") },
	{ key = "raids1", name = E.Key("December raids"), opens = { year = 2026, month = 12, day = 9 },
		instances = { onyxia = true, ["forever:barrow"] = true, ["forever:hyjal"] = true } },
}
E:TranslateFields(LG.FOREVER_SCHEDULE, "name")

-- Short forms that need more than the instance's own list. Each instance
-- keeps its short forms in `aliases`; these say how to read the hard ones.
--   ambiguous    one short form for several instances: a search lists
--                every match, a reader of chat lines looks at the other
--                words and the poster's level
--   contextOnly  an instance only right after its group word ("sm cath",
--                "strat live"); alone, in a chat line, it means something else
--   moved        a short form WoW: Forever players use for another instance
--                than the loot data does
LG.SHORT_FORMS = {
	ambiguous = { dm = true, st = true, bd = true, hot = true },
	contextOnly = { gy = true, lib = true, arm = true, cath = true, live = true, ud = true },
	moved = { ruins = "forever:lordaeron" },
}

-- The instance's short forms without the ones moved to another instance.
function LG:InstanceAliases(key, aliases)
	local moved = self.SHORT_FORMS.moved
	local list = {}
	for _, alias in ipairs(aliases or {}) do
		if not moved[alias] or moved[alias] == key then list[#list + 1] = alias end
	end
	return list
end

-- Classic raids WoW: Forever has neither opened nor announced, and the
-- Classic world bosses it has not released. Their data stays for the day
-- a version of them opens; until then the guide marks them and leaves them
-- out of suggestions, entrance pins and Best in Slot plans.
LG.NOT_ON_FOREVER = { mc = true, bwl = true, zg = true, aq20 = true, aq40 = true, naxx = true, worldbosses = true }

-- World events of the loot data that WoW: Forever does not run: the
-- Ahn'Qiraj war effort and the Scourge invasion with their stages (tied to
-- raids it has not opened), and the timing steps of other events (the
-- fishing contest's announce and turn-in, the Faire's building stage, the
-- Winter Veil gifts, night time), whose quests the main event lists.
LG.EVENTS_NOT_ON_FOREVER = {
	[14] = true, [17] = true, [21] = true, [22] = true, [27] = true, [28] = true, [34] = true, [89] = true, [99] = true,
	[120] = true, [121] = true, [122] = true, [123] = true, [124] = true, [125] = true, [126] = true, [127] = true,
}

-- What WoW: Forever added to an event, by the loot data's event ID. The
-- fishing contest pays in Extravagant Extravaganza Coins, which Jang in
-- Booty Bay trades for a prize.
LG.FOREVER_EVENT_EXTRAS = {
	[15] = { npc = 15078, items = { 274026, 276272, 276273, 276275 } },
}

-- True when the player can go there now: not announced only, not missing
-- from WoW: Forever.
function LG:Playable(info)
	return type(info) == "table" and info.status ~= "announced" and info.status ~= "notforever"
end

-- The zone's name in the player's language, or the English one from the
-- list; nil when the place is not known yet.
function LG:ForeverZone(def)
	if def.zone and C_Map and C_Map.GetMapInfo then
		local ok, info = pcall(C_Map.GetMapInfo, def.zone)
		local name = ok and type(info) == "table" and info.name
		if type(name) == "string" and not E.Secret(name) and name ~= "" then return name end
	end
	return def.zoneName
end

---------------------------------------------------------------------------
-- What you see: bosses and their loot, from the game
---------------------------------------------------------------------------
-- The game names each boss you defeat (ENCOUNTER_END) and each item a boss
-- drops (personal loot, the group's loot history, the boss's loot window;
-- each item once per kill). Kept per character in the Loot Guide's own
-- saved data, by dungeon key:
--   forever[key] = { bosses = { [encounterID] = { name, order, kills } },
--                    loot = { [encounterID] = { [itemID] = drops } } }
local Secret = E.Secret
local Characters = E.Characters

local function Fold(text)
	return (E:FoldText(tostring(text or "")):gsub("^the ", ""):gsub(" ", ""))
end

local function Store()
	local char = LG:Char()
	if not char then return nil end
	if type(char.forever) ~= "table" then char.forever = {} end
	return char.forever
end

-- The two readers share a local account snapshot. Per-character records
-- remain the only saved observations.
local indexedRecords, indexedCharacter, indexedPersonal, observations
local function InvalidateObservedSources()
	observations = nil
	if LG.ClearTooltipCache then LG:ClearTooltipCache() end
end

local function ObservationScopeChanged()
	InvalidateObservedSources()
	LG:Fire("forever")
end

if Characters and Characters.RegisterCallback then
	Characters.RegisterCallback(LG, "Forgotten", ObservationScopeChanged)
	Characters.RegisterCallback(LG, "Updated", function(_, key, part)
		if part == "skip" then
			if key == E.charKey and LG.ClearForeverKills then LG:ClearForeverKills() end
			ObservationScopeChanged()
		end
	end)
end

local function ObservationInteger(value)
	local n = not Secret(value) and tonumber(value)
	if n and n > 0 and n < math.huge and n % 1 == 0 then return n end
end

local function ObservationName(value)
	value = E.Plain(value)
	if type(value) == "string" and value ~= "" then return value end
end

local function SavedGuid(store, key)
	local record = type(store) == "table" and store[key]
	return type(record) == "table" and ObservationName(record.guid) or nil
end

local function ObservationOwner(db, key, record)
	local inventory = SavedGuid(db.inventory, key)
	local journal = SavedGuid(db.journal, key)
	local guid = inventory or journal
	if guid and (not inventory or not journal or inventory == journal) then return "guid:" .. guid end
	return type(record) == "table" and record or key
end

-- Normalize old numeric strings and collapse duplicate records for one
-- character using the highest count that was actually recorded.
local function MergeObservations(bosses, entry)
	if type(entry) ~= "table" or type(entry.bosses) ~= "table" then return end
	local found = {}
	for key, record in pairs(entry.bosses) do
		local id = ObservationInteger(key)
		local name = type(record) == "table" and ObservationName(record.name)
		if id and name then
			local boss = bosses[id] or { name = name, kills = 0, order = math.huge, drops = {} }
			if name < boss.name then boss.name = name end
			boss.kills = math.max(boss.kills, ObservationInteger(record.kills) or 0)
			boss.order = math.min(boss.order, ObservationInteger(record.order) or 99)
			bosses[id], found[id] = boss, boss
		end
	end
	if type(entry.loot) ~= "table" then return end
	for key, drops in pairs(entry.loot) do
		local boss = found[ObservationInteger(key)]
		if boss and type(drops) == "table" then
			for item, value in pairs(drops) do
				local id, count = ObservationInteger(item), ObservationInteger(value)
				if id and count then boss.drops[id] = math.max(boss.drops[id] or 0, count) end
			end
		end
	end
end

local function AddOtherDrops(others, drops)
	for item, count in pairs(drops) do
		local entry = others[item] or { count = 0, characters = 0 }
		entry.count = entry.count + count
		entry.characters = entry.characters + 1
		others[item] = entry
	end
end

local function IndexDungeonObservations(index, dungeon, bosses)
	for id, boss in pairs(bosses) do
		local key = dungeon.key .. ":" .. id
		local function Record(item, count)
			local rows = index[item] or {}
			local row = rows[key] or { kind = "observed", dungeon = dungeon, encounter = id, name = boss.name, count = 0 }
			row.count = row.count + count
			index[item], rows[key] = rows, row
		end
		for item, count in pairs(boss.mine and boss.mine.drops or {}) do Record(item, count) end
		for item, entry in pairs(boss.others) do Record(item, entry.count) end
	end
end

local function BuildObservations(db, records, current)
	local skip = Characters and Characters:SkipList() or {}
	local excluded, owners = {}, {}
	for key, skipped in pairs(skip) do
		if skipped == true and type(key) == "string" then excluded[ObservationOwner(db, key, records[key])] = true end
	end
	local mine = ObservationOwner(db, current, records[current])
	for key, record in pairs(records) do
		if type(key) == "string" and type(record) == "table" and type(record.forever) == "table" then
			local owner = ObservationOwner(db, key, record)
			if not excluded[owner] then
				local entries = owners[owner] or {}
				entries[record.forever] = true
				owners[owner] = entries
			end
		end
	end
	local result = { items = {}, dungeons = {} }
	for _, dungeon in ipairs(LG.FOREVER) do
		local bosses = {}
		for owner, entries in pairs(owners) do
			local seen = {}
			for saved in pairs(entries) do MergeObservations(seen, saved[dungeon.key]) end
			for id, data in pairs(seen) do
				local row = bosses[id] or { name = data.name, order = data.order, others = {} }
				if data.name < row.name then row.name = data.name end
				row.order = math.min(row.order, data.order)
				if owner == mine then row.mine = data else AddOtherDrops(row.others, data.drops) end
				bosses[id] = row
			end
		end
		IndexDungeonObservations(result.items, dungeon, bosses)
		result.dungeons[dungeon.key] = bosses
	end
	return result
end

local function Observations()
	local db = type(EldoUIDB) == "table" and EldoUIDB
	local records, current = db and db.lootGuide, E.charKey
	if type(records) ~= "table" or type(current) ~= "string" then return end
	local record = records[current]
	local personal = type(record) == "table" and record.forever
	if not observations or indexedRecords ~= records or indexedCharacter ~= current or indexedPersonal ~= personal then
		indexedRecords, indexedCharacter, indexedPersonal = records, current, personal
		observations = BuildObservations(db, records, current)
	end
	return observations
end

local function ObservedItem(itemID)
	local data = Observations()
	return data and data.items[itemID]
end

---------------------------------------------------------------------------
-- What the guides list: each boss's loot, unconfirmed
---------------------------------------------------------------------------
-- Data/ForeverDungeonLoot.lua names the items community guides list for
-- each boss, by map and encounter, with the sites that list them. No
-- chance: a guide row is a possible drop until you see the boss drop it.
local guideItems, guideData -- itemID -> { { dungeon, encounter, sources } }, built from that table

-- The guides' bosses of a dungeon of LG.FOREVER: { [encounterID] = { { itemID, "letters" } } }.
local function GuideBosses(def)
	local data = E.ForeverDungeonLoot
	local dungeon = def and def.map and type(data) == "table" and type(data.dungeons) == "table" and data.dungeons[def.map]
	return type(dungeon) == "table" and type(dungeon.bosses) == "table" and dungeon.bosses or nil
end

-- One row of the file: { itemID, "letters" }; anything else is skipped.
local function GuideItem(item)
	if type(item) ~= "table" or type(item[1]) ~= "number" or type(item[2]) ~= "string" then return end
	return item[1], item[2]
end

local function GuideIndex()
	local data = E.ForeverDungeonLoot
	if guideItems and guideData == data then return guideItems end
	guideItems, guideData = {}, data
	for _, def in ipairs(LG.FOREVER) do
		for encounter, items in pairs(GuideBosses(def) or {}) do
			if type(encounter) == "number" and type(items) == "table" then
				for _, item in ipairs(items) do
					local itemID, sources = GuideItem(item)
					if itemID then
						local list = guideItems[itemID] or {}
						list[#list + 1] = { dungeon = def, encounter = encounter, sources = sources }
						guideItems[itemID] = list
					end
				end
			end
		end
	end
	return guideItems
end

-- The guide rows of one boss: { { itemID, guide = "letters" } }.
local function GuideLoot(bosses, encounter)
	local loot = {}
	local items = type(bosses) == "table" and bosses[encounter]
	for _, item in ipairs(type(items) == "table" and items or {}) do
		local itemID, sources = GuideItem(item)
		if itemID then loot[#loot + 1] = { itemID = itemID, guide = sources } end
	end
	return loot
end

-- The sites behind a guide row ("mw" -> "Method, wowtbc.gg"), in the
-- file's order; site names stay as the sites write them.
function LG:ForeverGuideSites(letters)
	local data = E.ForeverDungeonLoot
	local sources = type(data) == "table" and type(data.sources) == "table" and data.sources or {}
	local names = {}
	for letter in tostring(letters or ""):gmatch(".") do
		local source = sources[letter]
		if type(source) == "table" and source.site then names[#names + 1] = source.site end
	end
	return table.concat(names, ", ")
end

-- How many items the guides list for a dungeon's bosses (0 for none).
function LG:ForeverGuideCount(key)
	for _, def in ipairs(self.FOREVER) do
		if def.key == key then
			local count = 0
			for _, items in pairs(GuideBosses(def) or {}) do
				if type(items) == "table" then count = count + #items end
			end
			return count
		end
	end
	return 0
end

-- The boss's name: as your characters saw it in your language, else the
-- client's encounter list (English).
local function BossName(def, encounter)
	local data = Observations()
	local seen = data and data.dungeons[def.key] and data.dungeons[def.key][encounter]
	if seen then return seen.name end
	local roster = E.ForeverDungeons and def.map and E.ForeverDungeons[def.map]
	for _, row in ipairs(roster and roster.bosses or {}) do
		if row.id == encounter then return row.name end
	end
	return tostring(encounter)
end

function LG:HasForeverGuideSource(itemID)
	return GuideIndex()[tonumber(itemID)] ~= nil
end

-- Seen by your characters at a WoW: Forever boss (not only per guides).
function LG:HasForeverSeenSource(itemID)
	itemID = tonumber(itemID)
	return itemID ~= nil and ObservedItem(itemID) ~= nil
end

function LG:HasForeverItemSource(itemID)
	itemID = tonumber(itemID)
	return itemID ~= nil and (ObservedItem(itemID) ~= nil or GuideIndex()[itemID] ~= nil)
end

-- Where an item drops in the Forever dungeons, most seen first:
--   { kind = "observed", dungeon, encounter, name, count, guide }  seen by
--     your characters (count drops); guide: the letters of the sites that
--     list it for that boss too, or nil
--   { kind = "guide", dungeon, encounter, name, count = 0, guide }  only
--     the guides list it: unconfirmed, no chance
-- guideOnly (seen counts off): only the guides' rows, a boss you saw drop
-- it among them as a guide row. nil when there is none.
function LG:ForeverItemSources(itemID, guideOnly)
	itemID = tonumber(itemID)
	local item = itemID and not guideOnly and ObservedItem(itemID)
	local guide = itemID and GuideIndex()[itemID]
	if not item and not guide then return end
	local list, byBoss = {}, {}
	for key, row in pairs(item or {}) do
		local copy = { kind = "observed", dungeon = row.dungeon, encounter = row.encounter, name = row.name, count = row.count }
		list[#list + 1], byBoss[key] = copy, copy
	end
	for _, entry in ipairs(guide or {}) do
		local row = byBoss[entry.dungeon.key .. ":" .. entry.encounter]
		if row then
			row.guide = entry.sources
		else
			list[#list + 1] = { kind = "guide", dungeon = entry.dungeon, encounter = entry.encounter,
				name = BossName(entry.dungeon, entry.encounter), count = 0, guide = entry.sources }
		end
	end
	table.sort(list, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		if a.dungeon ~= b.dungeon then return a.dungeon.key < b.dungeon.key end
		return a.encounter < b.encounter
	end)
	return list
end

function LG:ForeverLearned(key)
	local store = Store()
	local entry = store and store[key]
	return type(entry) == "table" and entry or nil
end

-- The Forever dungeon you are in, or nil.
function LG:ForeverHere()
	local ok, name, kind, _, _, _, _, _, instanceID = pcall(GetInstanceInfo)
	if not ok or Secret(name) or Secret(kind) or Secret(instanceID) or kind ~= "party" then return nil end
	instanceID = tonumber(instanceID)
	for _, def in ipairs(LG.FOREVER) do
		if def.map and def.map == instanceID then return def.key end
	end
	-- By name only for a dungeon without a known map.
	local folded = Fold(name)
	for _, def in ipairs(LG.FOREVER) do
		local info = self:InstanceInfo(def.key)
		if (info and info.map and info.map == instanceID) or Fold(def.name) == folded
			or (info and Fold(info.name) == folded) then
			return def.key
		end
	end
end

local kills = {} -- latest successful kill of each encounter in this visit
local historyQueued = {}
local fight, lastKill

local function HistoryNumber(value)
	if Secret(value) or type(value) ~= "number" or value ~= value or value < 0 or value == math.huge then return nil end
	return value
end

local function HistoryTime()
	local api = C_LootHistory
	return api and HistoryNumber(E.PlainCall(api.GetLootHistoryTime))
end

local function CurrentKill(kill)
	return kill and kills[kill.encounter] == kill and LG.active
		and not (Characters and Characters:IsSkipped()) and LG:Char() == kill.character and LG:ForeverHere() == kill.key
end

local function QueueHistory(kill)
	local api = C_LootHistory
	if not (CurrentKill(kill) and kill.cutoff and api and api.GetSortedDropsForEncounter) then return end
	local encounterID = kill.encounter
	local pending = historyQueued[encounterID]
	if pending and pending.kill == kill then return end
	local read = { kill = kill }
	historyQueued[encounterID] = read
	C_Timer.After(0.2, function()
		if historyQueued[encounterID] ~= read then return end
		historyQueued[encounterID] = nil
		LG:ReadForeverHistory(encounterID, kill)
	end)
end

function LG:ClearForeverKills()
	fight, lastKill = nil, nil
	wipe(kills)
	wipe(historyQueued)
end

local function Entry(key)
	local store = Store()
	if not store then return nil end
	local entry = store[key]
	if type(entry) ~= "table" then
		entry = {}
		store[key] = entry
	end
	if type(entry.bosses) ~= "table" then entry.bosses = {} end
	if type(entry.loot) ~= "table" then entry.loot = {} end
	return entry
end

function LG:LearnForeverBoss(encounterID, name, npc, cutoff)
	if Characters and Characters:IsSkipped() then return end
	encounterID, name = ObservationInteger(encounterID), ObservationName(name)
	if not encounterID or not name then return end
	local key, character = self:ForeverHere(), self:Char()
	local entry = key and character and Entry(key)
	if not entry then return end
	local boss, old = entry.bosses[encounterID], entry.bosses[tostring(encounterID)]
	local legacy = type(old) == "table" and old
	if type(boss) ~= "table" then
		local count = 0
		for _ in pairs(entry.bosses) do count = count + 1 end
		boss = { name = name, order = legacy and ObservationInteger(legacy.order) or count + 1 }
		entry.bosses[encounterID] = boss
	elseif boss.name ~= name then
		boss.name = name
	end
	boss.kills = math.max(ObservationInteger(boss.kills) or 0, legacy and ObservationInteger(legacy.kills) or 0) + 1
	InvalidateObservedSources()
	local kill = { key = key, character = character, encounter = encounterID, npc = npc, cutoff = cutoff, items = {}, history = {} }
	kills[encounterID], lastKill = kill, kill
	self:Fire("forever")
	return kill
end

function LG:LearnForeverLoot(encounterID, itemID)
	encounterID, itemID = ObservationInteger(encounterID), ObservationInteger(itemID)
	if not (encounterID and itemID) then return end
	local kill = kills[encounterID]
	if not CurrentKill(kill) or kill.items[itemID] then return end
	local entry = self:ForeverLearned(kill.key)
	if not entry or type(entry.bosses) ~= "table" or type(entry.bosses[encounterID]) ~= "table" then return end
	-- Personal loot, history and the loot window share one count per kill.
	kill.items[itemID] = true
	local drops = entry.loot[encounterID]
	if type(drops) ~= "table" then
		drops = {}
		entry.loot[encounterID] = drops
	end
	local key, old = tostring(itemID), entry.loot[tostring(encounterID)]
	local legacy = type(old) == "table" and old
	drops[itemID] = math.max(ObservationInteger(drops[itemID]) or 0, ObservationInteger(drops[key]) or 0,
		legacy and ObservationInteger(legacy[itemID]) or 0, legacy and ObservationInteger(legacy[key]) or 0) + 1
	InvalidateObservedSources()
	self:Fire("forever")
end

local function ItemOf(link)
	if type(link) ~= "string" or Secret(link) then return nil end
	return tonumber(link:match("item:(%d+)"))
end

-- The creature ID in a unit GUID, or nil (a secret GUID is never read).
local function NpcOf(guid)
	if type(guid) ~= "string" or Secret(guid) then return nil end
	local kind, _, _, _, _, npc = strsplit("-", guid)
	if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
	return tonumber(npc)
end

-- The boss's creature ID, read while the fight is on its frame.
local function BossNpc()
	local ok, guid = pcall(UnitGUID, "boss1")
	return ok and NpcOf(guid) or nil
end

LG:Listen("ENCOUNTER_START", "forever", function(_, encounterID)
	encounterID = HistoryNumber(encounterID)
	local key = encounterID and LG:ForeverHere()
	fight = key and { encounter = encounterID, key = key, character = LG:Char(), npc = BossNpc(), cutoff = HistoryTime() } or nil
end)
LG:Listen("ENCOUNTER_END", "forever", function(_, encounterID, name, _, _, success)
	local started = fight
	fight = nil
	if Secret(success) or not (success == 1 or success == true) then return end
	encounterID = HistoryNumber(encounterID)
	if not encounterID then return end
	if started and (started.encounter ~= encounterID or started.character ~= LG:Char() or started.key ~= LG:ForeverHere()) then
		started = nil
	end
	lastKill = nil
	local kill = LG:LearnForeverBoss(encounterID, name, BossNpc() or (started and started.npc),
		(started and started.cutoff) or HistoryTime())
	-- A loot-history update can reach us before the encounter ends.
	QueueHistory(kill)
end)
-- Personal loot, the group's loot history, and the boss's own loot window
-- show the same drop in different ways.
LG:Listen("ENCOUNTER_LOOT_RECEIVED", "forever", function(_, encounterID, itemID)
	LG:LearnForeverLoot(encounterID, itemID)
end)

function LG:ReadForeverHistory(encounterID, kill)
	local api = C_LootHistory
	if not (api and api.GetSortedDropsForEncounter and CurrentKill(kill) and kill.cutoff) then return end
	local nextFight = fight and fight.encounter == encounterID and fight.character == kill.character and fight.key == kill.key
	if nextFight and not fight.cutoff then return end
	local upper = nextFight and fight.cutoff
	local drops = E.PlainCall(api.GetSortedDropsForEncounter, encounterID)
	if type(drops) ~= "table" or (canaccesstable and not canaccesstable(drops)) then return end
	for _, drop in ipairs(drops) do
		if not CurrentKill(kill) then return end
		if type(drop) == "table" and not Secret(drop) and (not canaccesstable or canaccesstable(drop)) then
			local key, started = HistoryNumber(drop.lootListKey), HistoryNumber(drop.startTime)
			-- History can contain older rolls and rolls from a fight still in progress.
			if key and started and started >= kill.cutoff and (not upper or started < upper) and kill.history[key] ~= started then
				local itemID = ItemOf(drop.itemHyperlink)
				if itemID then
					kill.history[key] = started
					self:LearnForeverLoot(encounterID, itemID)
				end
			end
		end
	end
end
LG:Listen("LOOT_HISTORY_UPDATE_ENCOUNTER", "forever", function(_, encounterID)
	encounterID = HistoryNumber(encounterID)
	local kill = encounterID and kills[encounterID]
	QueueHistory(kill)
end)
LG:Listen("LOOT_HISTORY_CLEAR_HISTORY", "forever", function()
	wipe(historyQueued)
	local cutoff = HistoryTime()
	if fight then fight.cutoff = cutoff end
	for _, kill in pairs(kills) do
		kill.cutoff = cutoff
		wipe(kill.history)
	end
end)
LG:Listen("PLAYER_ENTERING_WORLD", "forever", function() LG:ClearForeverKills() end)

function LG:ReadForeverLootWindow()
	local kill = lastKill
	if not (CurrentKill(kill) and kill.npc and GetNumLootItems and GetLootSourceInfo and GetLootSlotLink) then return end
	local ok, count = pcall(GetNumLootItems)
	if not ok or Secret(count) or type(count) ~= "number" then return end
	for slot = 1, count do
		local fromBoss = false
		local sources = { pcall(GetLootSourceInfo, slot) }
		if sources[1] then
			for index = 2, #sources, 2 do
				if NpcOf(sources[index]) == kill.npc then fromBoss = true end
			end
		end
		if fromBoss then
			local fine, link = pcall(GetLootSlotLink, slot)
			local itemID = fine and ItemOf(link)
			if itemID then self:LearnForeverLoot(kill.encounter, itemID) end
		end
	end
end
LG:Listen("LOOT_OPENED", "forever", function() LG:ReadForeverLootWindow() end)

-- The roster belongs to the dungeon's map. The encounter ID joins what
-- the player saw and what the guides list to each row while retaining the
-- client's order.
--   loot      the guides' rows { itemID, guide = "letters" }: no chance,
--             unconfirmed (LG:ForeverGuideSites names the sites)
--   seenLoot  { [itemID] = drops } you saw, in `kills` kills
--   otherLoot { [itemID] = { count, characters } } your other characters saw
function LG:ForeverLoot(key)
	local result = { bosses = {}, trash = {} }
	local data = Observations()
	local observed = data and data.dungeons[key] or {}
	local listed, guide = {}, nil
	local function Add(encounter, fallback, boss)
		local mine = boss and boss.mine
		result.bosses[#result.bosses + 1] = {
			encounter = encounter, name = mine and mine.name or fallback, loot = GuideLoot(guide, encounter),
			seenLoot = mine and mine.drops or {}, kills = mine and mine.kills or 0,
			learned = mine ~= nil, otherLoot = boss and boss.others,
		}
		listed[encounter] = true
	end
	for _, dungeon in ipairs(self.FOREVER) do
		if dungeon.key == key then
			guide = GuideBosses(dungeon)
			local reference = E.ForeverDungeons and E.ForeverDungeons[dungeon.map]
			if reference and #reference.bosses > 0 then
				result.roster = true
				for _, row in ipairs(reference.bosses) do
					Add(row.id, row.name, observed[row.id])
				end
			end
			break
		end
	end

	local extra = {}
	for encounter, boss in pairs(observed) do
		if not listed[encounter] then
			extra[#extra + 1] = { encounter = encounter, boss = boss, order = boss.order }
		end
	end
	table.sort(extra, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		if a.boss.name ~= b.boss.name then return a.boss.name < b.boss.name end
		return a.encounter < b.encounter
	end)
	for _, row in ipairs(extra) do
		Add(row.encounter, row.boss.name, row.boss)
	end
	return result
end
