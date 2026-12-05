-- EldoUI Quest Starter Drops: which creatures can drop a quest starter
-- or a known item for an active collection objective.
--
--   * Tooltip section "lootStarter" (Tooltip page: Always / Shift / Ctrl /
--     Alt / Never): on a creature, "Quest item: Sealed Letter (starts
--     Message to Ag'tor)  4%". The chance follows the Loot Guide's Drop
--     chances setting.
--   * Nameplates: a small icon on that creature's EldoUI nameplate (plate
--     callbacks of Modules/Nameplates.lua), above the name, left or right
--     of the bar.
--   * Hidden once the quest is done, in your quest log, not for your side,
--     race or class, or the item is in your bags (each can be turned off).
--
--   QD:Hints(npcID)        { { item, quest, chance or observed }, ... } that still matter
--   QD:AllHints(npcID)     every hint of the creature, nothing hidden
--   QD:HintsForUnit(unit)  the same from a unit's GUID; nil for a secret GUID
--   QD:BuildIndex()        the reverse index creature -> starter items, built
--                          once from EldoUI_LootData (items with startsQuest,
--                          quest starters "i<item>", their droppers in
--                          Sources.lua), out of combat only
--
-- Sources come from Classic tables or the client's starter links joined
-- to your own recorded NPC loot. No targeting or combat-data reads.
local _, E = ...
local L = E.L
local LG = E.LootGuide

local QD = E:NewModule("QuestDrops", {
	title = "Quest Starter Drops",
	desc = "Creatures that can drop an item that starts a quest: a line in their tooltip and a small icon on their nameplate.",
	category = LG and LG.category,
	conflicts = { "QuestionableDrops" },
	frames = {},
	movers = {},
	blizzard = {},
	savedKeys = { "profile.modules.QuestDrops" },
	optionsPage = "module:QuestDrops",
	presets = { "Bronze", "Dot", "Exclamation", "Safe", "Scroll" },
	uiAmount = "moderate",
	reload = false,
	defaults = {
		style = "Scroll",
		hideDone = true,      -- quest done or in your log
		hideOwned = true,     -- the item is in your bags
		hideOther = true,     -- quest not for your side, race or class
		minChance = 0,        -- percent; rarer drops are left out
		plates = true,        -- the nameplate icon
		plateSize = 14,
		platePosition = "top", -- top, left, right
		plateLook = "scroll",  -- scroll, exclamation, dot, bronze, safe
	},
})
E.QuestDrops = QD
-- The built-in group list (Core/Config.lua) names this module too, so it
-- keeps its group after the module split.
if E.defaultModuleCategory then E.defaultModuleCategory.QuestDrops = QD.category end

local Secret = E.Secret
local Plain = E.Plain

function QD:Running()
	return self.active and LG and LG.active and true or false
end

---------------------------------------------------------------------------
-- The reverse index
---------------------------------------------------------------------------
local index          -- npcID -> { { item, quest, chance }, ... }
local pendingBuild = false

local function Data()
	return select(3, LG:DataStatus())
end

-- "n100:80,n97:3,+2" -> { [100] = 80, [97] = 3 }
local function Droppers(packed)
	local out = {}
	for npc, chance in tostring(packed or ""):gmatch("n(%d+):(%-?[%d%.]+)") do
		out[tonumber(npc)] = math.abs(tonumber(chance) or 0)
	end
	return out
end

local function AddStarter(byNpc, seen, LD, itemID, questID)
	if not (itemID and questID) or seen[itemID .. ":" .. questID] then return end
	seen[itemID .. ":" .. questID] = true
	local sources = LD.sources and LD.sources[itemID]
	for npc, chance in pairs(Droppers(sources)) do
		byNpc[npc] = byNpc[npc] or {}
		table.insert(byNpc[npc], { item = itemID, quest = questID, chance = chance })
	end
end

function QD:BuildIndex()
	if index then return index end
	if InCombatLockdown() then
		pendingBuild = true
		return nil
	end
	local LD = Data()
	if not LD then return nil end
	local byNpc, seen = {}, {}
	for itemID, packed in pairs(LD.items or {}) do
		if type(packed) == "string" then
			-- Items.lua field 16: startsQuest
			local quest = packed:match("^[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|(%d+)")
			if quest then AddStarter(byNpc, seen, LD, itemID, tonumber(quest)) end
		end
	end
	-- Quests whose starter is an item ("i<item>" in the starts field).
	for _, field in ipairs({ "quests", "journey" }) do
		for questID, packed in pairs(LD[field] or {}) do
			if type(packed) == "string" then
				local starts = LG.Split(packed, "|")[field == "quests" and 12 or 7]
				for item in tostring(starts or ""):gmatch("i(%d+)") do AddStarter(byNpc, seen, LD, tonumber(item), questID) end
			end
		end
	end
	for _, list in pairs(byNpc) do
		table.sort(list, function(a, b)
			if a.chance ~= b.chance then return a.chance > b.chance end
			return a.item < b.item
		end)
	end
	index = byNpc
	pendingBuild = false
	return index
end

function QD:ForgetIndex()
	index = nil
end

function QD:IndexBuilt()
	return index ~= nil
end

---------------------------------------------------------------------------
-- What still matters to you
---------------------------------------------------------------------------
local function OwnsItem(itemID)
	if not (C_Item and C_Item.GetItemCount) then return false end
	local ok, count = pcall(C_Item.GetItemCount, itemID)
	if not ok or Secret(count) then return false end
	return (tonumber(count) or 0) > 0
end

local function NotForYou(questID)
	local quest = LG:JourneyQuest(questID)
	if not quest then return false end
	local player = LG:Player()
	local rMask, cMask = quest.raceMask, quest.classMask
	if rMask and rMask > 0 and (player.raceMask or 0) > 0 and bit.band(rMask, player.raceMask) == 0 then return true end
	if cMask and cMask > 0 and (player.classMask or 0) > 0 and bit.band(cMask, player.classMask) == 0 then return true end
	return false
end

local function AddObserved(npcID, packed)
	local starters = E.ForeverQuestStarters
	if not starters then return packed end
	local observed, corpses = LG:SeenItems(npcID)
	if not observed or not corpses or corpses <= 0 then return packed end
	local seen, rows = {}, {}
	for _, hint in ipairs(packed or {}) do seen[hint.item .. ":" .. hint.quest] = true end
	for id, count in pairs(observed) do
		local itemID, drops = Plain(id), Plain(count)
		local questID = type(itemID) == "number" and Plain(starters[itemID])
		if type(questID) == "number" and questID > 0 and type(drops) == "number" and drops > 0 and not seen[itemID .. ":" .. questID] then
			rows[#rows + 1] = { item = itemID, quest = questID, observed = true }
		end
	end
	if #rows == 0 then return packed end
	table.sort(rows, function(a, b) return a.item < b.item end)
	for _, hint in ipairs(packed or {}) do rows[#rows + 1] = hint end
	return rows
end

function QD:AllHints(npcID, packedOnly)
	npcID = tonumber(Plain(npcID))
	if not npcID then return {} end
	local built = self:BuildIndex()
	local packed = built and built[npcID]
	if packedOnly or InCombatLockdown() then return packed or {} end
	return AddObserved(npcID, packed) or {}
end

function QD:Hints(npcID, packedOnly)
	local db = self.db or self.defaults
	local out = {}
	local minimum = tonumber(db.minChance) or 0
	for _, hint in ipairs(self:AllHints(npcID, packedOnly)) do
		local keep = minimum <= 0 or (hint.chance and hint.chance >= minimum)
		if keep and db.hideDone and (LG:QuestDone(hint.quest) or LG:OnQuest(hint.quest)) then keep = false end
		if keep and db.hideOwned and OwnsItem(hint.item) then keep = false end
		if keep and db.hideOther and NotForYou(hint.quest) then keep = false end
		if keep then out[#out + 1] = hint end
	end
	return out
end

-- npcID from a unit, or nil (players, secret GUIDs).
function QD:UnitNpc(unit)
	if Secret(unit) or type(unit) ~= "string" or E.IdentitySecret(unit) then return nil end
	local guid = E.PlainCall(UnitGUID, unit)
	if type(guid) ~= "string" then return nil end
	return LG.NpcFromGUID and LG.NpcFromGUID(guid) or nil, guid
end

function QD:HintsForUnit(unit)
	local npc = self:UnitNpc(unit)
	if not npc then return nil end
	return self:Hints(npc)
end

---------------------------------------------------------------------------
-- Tooltip section
---------------------------------------------------------------------------
local function ChanceText(chance)
	local mode = LG.db and LG.db.dropRates or "both"
	if mode == "off" or mode == "seen" then return nil end
	local Kit = LG.Kit
	return Kit and Kit.ChanceText(chance) or ("%d%%"):format(chance)
end

function QD:HintLine(hint)
	local record = LG:ItemRecord(hint.item)
	local itemName = record and record.name
	if not itemName and hint.observed and C_Item then itemName = E.PlainCall(C_Item.GetItemNameByID, hint.item) end
	if type(itemName) ~= "string" or itemName == "" then itemName = "#" .. hint.item end
	local quest = LG:JourneyQuest(hint.quest)
	local title = quest and quest.title or LG:QuestTitle(hint.quest) or ("#" .. hint.quest)
	local right = hint.observed and L["Seen by you"] or ChanceText(hint.chance)
	return (L["%s (starts %s)"]):format(itemName, title), right
end

local MAX_LINES = 3

local function UnitSection(_, unit, add, data)
	if not QD:Running() then return end
	local npc, guid = QD:UnitNpc(unit)
	if not npc then return end
	-- The generic tooltip dispatcher can fall back to mouseover. Only add
	-- a personal observation when this tooltip and the unit match exactly.
	local exact = not Secret(data) and type(data) == "table" and (not canaccesstable or canaccesstable(data))
		and Plain(data.guid) == guid
	local hints = QD:Hints(npc, not exact)
	local sr, sg, sb = unpack(E.tokens.text.secondary)
	for i, hint in ipairs(hints) do
		if i > MAX_LINES then
			add((L["and %d more"]):format(#hints - MAX_LINES), nil, sr, sg, sb)
			break
		end
		local text, chance = QD:HintLine(hint)
		local ar, ag, ab = unpack(E.media.accentColor)
		add(L["Quest item"] .. ": " .. text, chance, ar, ag, ab, 1, 1, 1)
	end
end
QD.TooltipUnit = UnitSection

---------------------------------------------------------------------------
-- Active collection objectives
---------------------------------------------------------------------------
local collect
local Read = E.PlainCall

local function CollectionName(row)
	if row.kind ~= "item" or row.done ~= false or type(row.have) ~= "number" or type(row.need) ~= "number"
		or row.have < 0 or row.have >= row.need then return end
	local name, have, need = row.text:match("^(.-)%s*:%s*(%d+)%s*/%s*(%d+)%s*$")
	if tonumber(have) == row.have and tonumber(need) == row.need then return name end
	return row.text
end

local function CollectionItem(items, row, name, names)
	local itemID
	for _, item in ipairs(items) do
		if item.count == row.need then
			local itemName = names[item.id]
			if itemName == nil then
				itemName = C_Item and Read(C_Item.GetItemNameByID, item.id)
				names[item.id] = type(itemName) == "string" and itemName ~= "" and itemName or false
				itemName = names[item.id]
			end
			if not itemName then return end
			if itemName == name then
				if itemID and itemID ~= item.id then return end
				itemID = item.id
			end
		end
	end
	return itemID
end

local function IndexCollection(info, byNpc, byQuest, names)
	local questID, questTitle = Plain(info.questID), Plain(info.title)
	if Plain(info.isHeader) ~= false or type(questID) ~= "number" or type(questTitle) ~= "string" or questTitle == ""
		or byQuest[questID] then return end
	local quest = LG:Quest(questID)
	if not quest or #quest.reqItems == 0 or LG:IsQuestRemoved(questID) then return end
	local rows, found = {}, {}
	for _, live in ipairs(LG:LiveQuestObjectiveRows(questID) or {}) do
		local name = CollectionName(live)
		local id = name and name ~= "" and CollectionItem(quest.reqItems, live, name, names)
		if id then
			if found[id] then found[id] = false
			elseif found[id] == nil then
				local row = { item = id, name = name, title = questTitle, have = live.have, need = live.need, sources = {} }
				found[id] = row
				rows[#rows + 1] = row
			end
		end
	end
	local known = {}
	for _, row in ipairs(rows) do
		if found[row.item] then
			for _, source in ipairs(LG:ItemSources(row.item) or {}) do
				if source.kind == "npc" and type(source.id) == "number" and type(source.chance) == "number" and source.chance > 0 then
					row.sources[#row.sources + 1] = source
					local hints = byNpc[source.id]
					if not hints then hints = {} byNpc[source.id] = hints end
					hints[#hints + 1] = { row = row, source = source }
				end
			end
			if #row.sources > 0 then known[#known + 1] = row end
		end
	end
	byQuest[questID] = known
end

local function CollectionIndex()
	if InCombatLockdown() or not QD:Running() or not LG:HasData() then return end
	if collect then return collect end
	local log = C_QuestLog
	local count = log and Read(log.GetNumQuestLogEntries)
	if type(count) ~= "number" then return end
	local byNpc, byQuest, names = {}, {}, {}
	for questIndex = 1, count do
		local info = Read(log.GetInfo, questIndex)
		if type(info) == "table" then IndexCollection(info, byNpc, byQuest, names) end
	end
	collect = { byNpc = byNpc, byQuest = byQuest, names = names }
	return collect
end

local function CollectionUnit(_, unit, add)
	local npc = QD:UnitNpc(unit)
	local snapshot = npc and CollectionIndex()
	local hints = snapshot and snapshot.byNpc[npc]
	if not hints then return end
	local r, g, b = unpack(E.media.accentColor)
	for i = 1, math.min(MAX_LINES, #hints) do
		local hint = hints[i]
		local row = hint.row
		local line = L["%s for %s (%d/%d)"]:format(row.name, row.title, row.have, row.need)
		add(line, LG.DropChanceText(hint.source, row.item), r, g, b)
	end
end
QD.CollectionUnit = CollectionUnit

local function CollectionQuest(_, questID, add)
	if Secret(questID) or type(questID) ~= "number" then return end
	local snapshot = CollectionIndex()
	local rows = snapshot and snapshot.byQuest[questID]
	if not rows then return end
	for i = 1, math.min(MAX_LINES, #rows) do
		local row = rows[i]
		local names = {}
		for _, source in ipairs(row.sources) do
			if type(source.name) == "string" and source.name ~= "" then
				local chance = LG.DropChanceText(source, row.item)
				names[#names + 1] = chance and (source.name .. " " .. chance) or source.name
				if #names == 2 then break end
			end
		end
		if #names > 0 then
			add(L["Drop sources for %s"]:format(row.name), table.concat(names, ", "))
		end
	end
end
QD.CollectionQuest = CollectionQuest

local sectionDone
function QD:RegisterSection()
	if sectionDone or not E.RegisterTooltipSection then return end
	sectionDone = true
	E:RegisterTooltipSection("lootStarter", { order = 50, title = L["Loot Guide: quest starters"], default = "always",
		desc = L["On a creature that can drop an item that starts a quest: the item, the quest and the drop chance, until you have the item or did the quest."],
		unit = UnitSection })
	E:RegisterTooltipSection("lootCollect", { order = 51, title = L["Loot Guide: quest items"], default = "always",
		module = "QuestDrops", desc = L["Show known item drops and your progress on active collection quests."], unit = CollectionUnit })
	E:RegisterTooltipSection("lootCollectQuest", { order = 52, title = L["Loot Guide: quest item sources"], default = "shift",
		module = "QuestDrops", desc = L["Show known creature sources for unfinished item objectives in quest tooltips."],
		quest = CollectionQuest, questPartyProgress = CollectionQuest })
end

---------------------------------------------------------------------------
-- Upkeep
---------------------------------------------------------------------------
LG:On("questdrops", function(changed)
	if changed.data then QD:ForgetIndex() end
	if changed.data or changed.quests or changed.player then collect = nil end
	if QD.active and (changed.data or changed.quests or changed.bags or changed.player) and QD.RefreshPlates then QD:RefreshPlates() end
end)

local PLATE_LOOKS = { scroll = true, exclamation = true, dot = true, bronze = true, safe = true }
local POSITIONS = { top = true, left = true, right = true }
local function Sanitize(db)
	if not PLATE_LOOKS[db.plateLook] then db.plateLook = "scroll" end
	if not POSITIONS[db.platePosition] then db.platePosition = "top" end
	db.plateSize = math.max(8, math.min(32, tonumber(db.plateSize) or 14))
	db.minChance = math.max(0, math.min(100, tonumber(db.minChance) or 0))
end
QD.Sanitize = Sanitize

function QD:OnEnable()
	Sanitize(self.db)
	self:RegisterSection()
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		if pendingBuild and QD:BuildIndex() and QD.RefreshPlates then QD:RefreshPlates() end
	end)
	self:RegisterEvent("BAG_UPDATE_DELAYED", function() if QD.RefreshPlates then QD:RefreshPlates() end end)
	self:RegisterEvent("LOOT_CLOSED", function()
		if LG:ObservedAvailable() and QD.RefreshPlates then
			E:RunOutOfCombat(function() if QD:Running() then QD:RefreshPlates() end end, "questStarterObservations")
		end
	end)
	self:RegisterEvent("QUEST_LOG_UPDATE", function() collect = nil end)
	self:RegisterEvent("GET_ITEM_INFO_RECEIVED", function(_, _, itemID)
		itemID = Plain(itemID)
		if collect and type(itemID) == "number" and collect.names[itemID] == false then collect = nil end
	end)
	if self.StartPlates then self:StartPlates() end
	-- Build the index a moment after login, out of combat, so the first
	-- tooltip costs nothing.
	C_Timer.After(5, function()
		if QD.active and LG:HasData() and not InCombatLockdown() then QD:BuildIndex() end
	end)
end

function QD:OnDisable()
	collect = nil
	if self.StopPlates then self:StopPlates() end
end

function QD:OnProfileChanged()
	Sanitize(self.db)
	if self.active and self.RefreshPlates then self:RefreshPlates(true) end
end
