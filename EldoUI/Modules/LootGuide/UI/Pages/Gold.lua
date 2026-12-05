-- EldoUI Loot Guide: the Gold farming page (package 3 of
-- tools/goldguide/BAUPLAN.md).
--
-- Head: the filters (level: yours -4 to +3 or all levels; open world or
-- instances; elites; the disenchant value), kept per character in LG:UI(),
-- and where the prices come from ("Prices: full scan 2 days ago (Horde)").
-- Without a scan a hint says the values are vendor prices; without an
-- enchanter on this realm and faction a line says the disenchant value
-- changes nothing; with a disenchant material of only 1-2 days of prices
-- the note "Disenchant value from 3 days of prices".
--
-- List: the mobs LG.Gold ranks (Gold.lua), in the groups "Top spots" and
-- "Good spots", then the rest (REST_FIRST of them, "Show more" adds
-- REST_MORE). One entry: name, zone (the client's map API, as on the World
-- page), level (colored to yours), gold per kill, about gold per hour
-- (whole gold), the three most valuable parts (items with icon and name
-- from the game, lumps as "green world drops", coins), the age of the
-- prices and the notes (no auction price for 3 of 8, unsure, one item).
-- Hover: the sums (the tooltip). Click: the creature page. Map: the camp
-- the sums use first, then the others, as on the World page.
--
-- The ranking runs through LG.Gold:Rank: a chunk per frame, never in
-- combat; on open, on a filter change and when LG.Gold drops its sums (new
-- prices, data, level; the "gold" message). The page only works it out
-- while it is on screen. Nothing new is saved but the filters.
local _, E = ...
local LG = E.LootGuide
local Kit = LG.Kit
local P = LG.PageKit
local L = E.L

local Key = E.Key
local Secret = E.Secret

local REST_FIRST = 40      -- entries below "Good spots" at first (the rest is far below the best)
local REST_MORE = 100      -- more on each "Show more"
local ENTRY_HEIGHT = 42
local PARTS_SHOWN = 3      -- the most valuable parts in an entry
local TIP_PARTS = 8        -- parts in the tooltip; the rest as one line
local LEVEL_BELOW, LEVEL_ABOVE = 4, 3
local CAMP_MATCH = 100     -- yards: a map camp this close to the sums' camp is that camp
local PROGRESS_GAP = 0.2   -- seconds between two progress texts while ranking

-- The page's own helpers, for the tests.
local GP = {}
LG.GoldPage = GP

local function Gold()
	return LG.Gold
end

---------------------------------------------------------------------------
-- Filters (LG:UI().gold, per character)
---------------------------------------------------------------------------
local function State()
	local ui = LG:UI()
	if type(ui.gold) ~= "table" then ui.gold = {} end
	local s = ui.gold
	if s.scope ~= "all" then s.scope = "level" end
	if s.where ~= "instance" then s.where = "world" end
	if s.elite ~= true then s.elite = false end
	if s.disenchant ~= false then s.disenchant = true end
	return s
end
GP.State = State

local function PlayerLevel()
	local level = LG:Player().level
	return type(level) == "number" and level or 1
end

-- LG.Gold's options from the filters.
local function Options()
	local s = State()
	local level = PlayerLevel()
	return { level = level, lo = level - LEVEL_BELOW, hi = level + LEVEL_ABOVE, allLevels = s.scope == "all",
		where = s.where, elite = s.elite, disenchant = s.disenchant }
end
GP.Options = Options

---------------------------------------------------------------------------
-- Words and numbers
---------------------------------------------------------------------------
local function Hex(color)
	return Kit.Hex(unpack(color))
end

local function Money(copper)
	return E:FormatMoney(math.max(0, copper or 0)) or ""
end

-- Gold per hour, rounded to whole gold (to silver below one gold).
local function PerHour(copper)
	copper = math.max(0, copper or 0)
	if copper >= 10000 then return Money(math.floor(copper / 10000 + 0.5) * 10000) end
	return Money(math.floor(copper / 100 + 0.5) * 100)
end
GP.PerHour = PerHour

local function Decimal(value, digits)
	local text = ("%." .. (digits or 2) .. "f"):format(value or 0)
	text = text:gsub("0+$", ""):gsub("%.$", "")
	return (E:LocalDecimals(text))
end

local function LevelRange(minLevel, maxLevel)
	if not minLevel then return "?" end
	if not maxLevel or maxLevel == minLevel then return tostring(minLevel) end
	return ("%d-%d"):format(minLevel, maxLevel)
end

-- "today", "yesterday", "3 days ago", "2 weeks ago".
local function AgeText(at)
	if type(at) ~= "number" then return nil end
	local days = math.floor(math.max(0, time() - at) / 86400)
	if days < 1 then return L["today"] end
	if days < 2 then return L["yesterday"] end
	if days < 14 then return E:Plural(days, "%d day ago", "%d days ago"):format(days) end
	local weeks = math.floor(days / 7)
	return E:Plural(weeks, "%d week ago", "%d weeks ago"):format(weeks)
end
GP.AgeText = AgeText

local function Duration(seconds)
	seconds = math.floor((seconds or 0) + 0.5)
	if seconds < 60 then return (L["%d s"]):format(seconds) end
	local minutes, rest = math.floor(seconds / 60), seconds % 60
	if rest == 0 then return (L["%d min"]):format(minutes) end
	return (L["%d min %d s"]):format(minutes, rest)
end

local QUALITY_LUMP = {
	[0] = Key("grey world drops"), [1] = Key("white world drops"), [2] = Key("green world drops"),
	[3] = Key("blue world drops"), [4] = Key("epic world drops"), [5] = Key("legendary world drops"),
}

local function LumpName(quality, bound)
	local name = E:Translate(QUALITY_LUMP[quality] or QUALITY_LUMP[2])
	if bound then name = (L["%s (bound)"]):format(name) end
	return name
end

---------------------------------------------------------------------------
-- Items: name and icon from the game, loaded a few at a time
---------------------------------------------------------------------------
local function GoldQuality(id)
	local _, _, LD = LG:DataStatus()
	local text = LD and type(LD.goldItems) == "table" and LD.goldItems[id]
	local quality = type(text) == "string" and text:match("^%d+:(%d+):")
	return tonumber(quality)
end

-- name (nil while the game has not sent it), quality, icon. An item the
-- game does not have yet is asked for (LG:RequestItem: a few per second,
-- the page repaints on the "items" message).
local function ItemInfo(id)
	local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
	if Secret(name) then name, quality, icon = nil, nil, nil end
	if not name then
		local record = LG:ItemRecord(id)
		name = record and record.name or LG:DataName("item", id)
		quality = quality or (record and record.quality)
		LG:RequestItem(id)
	end
	quality = quality or GoldQuality(id)
	if not icon and C_Item.GetItemIconByID then
		icon = C_Item.GetItemIconByID(id)
		if Secret(icon) then icon = nil end
	end
	return name, quality, icon
end
GP.ItemInfo = ItemInfo

local function ItemText(id, iconSize)
	local name, quality, icon = ItemInfo(id)
	local r, g, b = Kit.QualityColor(quality)
	local text = Kit.Hex(r, g, b) .. (name or "…") .. "|r"
	if icon then text = ("|T%s:%d|t "):format(tostring(icon), iconSize or 14) .. text end
	return text
end

---------------------------------------------------------------------------
-- One mob's sums (LG.Gold:Explain), kept while the list stays
---------------------------------------------------------------------------
local explained = {}

local function Explain(npc)
	local info = explained[npc]
	if info == nil then
		info = Gold():Explain(npc, Options()) or false
		explained[npc] = info
	end
	return info or nil
end
GP.Explain = Explain

local function ForgetExplained()
	wipe(explained)
end

-- The parts of a kill for the list and the tooltip: items one by one,
-- lumps of one quality and binding together (the data splits them by kind
-- and disenchant band), coins as a part of its own. Most valuable first.
local function Parts(info)
	local out, lumps = {}, {}
	for _, part in ipairs(info.parts or {}) do
		if part.kind == "item" then
			out[#out + 1] = part
		else
			local key = part.quality .. (part.bound and "b" or "")
			local lump = lumps[key]
			if not lump then
				lump = { kind = "lump", quality = part.quality, bound = part.bound, ev = 0, copper = 0, total = 0,
					factor = part.factor, factorItems = part.factorItems, fixed = part.fixed }
				lumps[key] = lump
				out[#out + 1] = lump
			end
			lump.ev, lump.copper, lump.total = lump.ev + part.ev, lump.copper + part.copper, lump.total + part.total
			if part.disenchant then lump.disenchant = true end
		end
	end
	if (info.coins or 0) > 0 then out[#out + 1] = { kind = "coins", total = info.coins } end
	table.sort(out, function(a, b)
		if a.total ~= b.total then return a.total > b.total end
		return tostring(a.id or a.quality or "") < tostring(b.id or b.quality or "")
	end)
	return out
end
GP.Parts = Parts

local function PartName(part, iconSize)
	if part.kind == "item" then return ItemText(part.id, iconSize) end
	if part.kind == "coins" then return L["Coins"] end
	local r, g, b = Kit.QualityColor(part.quality)
	return Kit.Hex(r, g, b) .. LumpName(part.quality, part.bound) .. "|r"
end

-- How many single items lack an auction price, of those that could have one.
local function NoPrice(info)
	local could = 0
	for _, part in ipairs(info.parts or {}) do
		if part.kind == "item" and part.source ~= "grey" and part.source ~= "bound" and part.source ~= "none" then
			could = could + 1
		end
	end
	return info.noPrice or 0, could
end

---------------------------------------------------------------------------
-- Zone and camps
---------------------------------------------------------------------------
local zones = {}

-- The zone of the camp the sums use: the client's map API for the open
-- world (as on the World page), the instance's name inside one.
local function ZoneName(mob)
	local known = zones[mob.npc]
	if known ~= nil then return known or nil end
	local name
	if mob.map == 0 or mob.map == 1 then
		local uiMapID = LG:MapPosition({ map = mob.map, x = mob.x, y = mob.y })
		name = uiMapID and LG:MapName(uiMapID)
		-- The map API may fail for a moment: asked again on the next draw.
		if not name then return nil end
	else
		local key = LG:InstanceForMap(mob.map)
		name = key and LG:InstanceName(key)
	end
	zones[mob.npc] = name or false
	return name
end
GP.ZoneName = ZoneName

-- The map camp that is the sums' camp: its index in LG:SpawnPoints, or nil
-- when no map camp lies within CAMP_MATCH yards of it. The sums take the
-- camp with the most expected copies; the map lists camps by spawn points,
-- so the two can differ (shared points count by their chance).
local function CampIndex(mob, camps)
	local best, index
	for i, camp in ipairs(camps) do
		if camp.map == mob.map then
			local d = (camp.x - mob.x) ^ 2 + (camp.y - mob.y) ^ 2
			if not best or d < best then best, index = d, i end
		end
	end
	if best and best <= CAMP_MATCH * CAMP_MATCH then return index end
end
GP.CampIndex = CampIndex

-- A Map button ({ label, fn, tipTitle, tipText, disabled }) that pins the
-- sums' camp first, then the other camps, one per click.
local function MapButton(mob, name)
	local camps = LG:SpawnPoints("npc", mob.npc)
	local point = camps[1] and LG:PointFor(camps[1])
	if not point then
		return { L["Map"], nil, L["Map"], L["The loot data has no place on your map for this."], true }
	end
	local first = CampIndex(mob, camps)
	local tip
	if #camps == 1 then
		tip = L["Pins the place on your map and turns on the arrow. Click again to take the pin away."]
	elseif first then
		tip = E:Plural(#camps, "Pins the camp the sums use first, then the next of %d camps on each click; after the last the pin goes away.",
			"Pins the camp the sums use first, then the next of %d camps on each click; after the last the pin goes away."):format(#camps)
	else
		tip = E:Plural(#camps, "The sums use a camp the map does not list as one. Pins the biggest of %d camps by spawn points; click again for the next one, after the last the pin goes away.",
			"The sums use a camp the map does not list as one. Pins the biggest of %d camps by spawn points; click again for the next one, after the last the pin goes away."):format(#camps)
	end
	return { L["Map"], function() LG:CycleCamps("npc", mob.npc, name, first) end, L["Map"], tip }, first
end
GP.MapButton = MapButton

---------------------------------------------------------------------------
-- The tooltip: the sums
---------------------------------------------------------------------------
local function SourceText(part, cut)
	local G = Gold()
	if part.kind == "lump" then
		if part.disenchant then return L["with the disenchant value"] end
		if part.quality == 0 or part.bound then return G:SourceText("lump") end
		if part.fixed then return (L["factor %s"]):format(Decimal(part.factor)) end
		if (part.factorItems or 0) >= G.FACTOR_ITEMS then
			return E:Plural(part.factorItems, "factor from %d item of your scan", "factor from %d items of your scan"):format(part.factorItems)
		end
		if (part.factorItems or 0) > 0 then
			return E:Plural(part.factorItems, "factor 1: only %d item in your scan", "factor 1: only %d items in your scan"):format(part.factorItems)
		end
		return G:SourceText("lump")
	end
	local text = G:SourceText(part.source) or ""
	if part.source == "usual" or part.source == "unsure" then
		if part.source == "unsure" and part.days then
			text = text .. ", " .. E:Plural(part.days, "%d day", "%d days"):format(part.days)
		end
		if (cut or 0) > 0 then text = text .. ", " .. ("-%d %%"):format(math.floor(cut * 100 + 0.5)) end
	end
	if part.capped then text = text .. ", " .. L["capped at half the kill"] end
	return text
end

-- { { left, right, color } } for a mob; color: "title", "dim", "warn", nil.
local function TipLines(npc)
	local info = Explain(npc)
	if not info then return {} end
	local mob = info.mob
	local G = Gold()
	local gm = G:Mob(npc)
	local name = gm and gm.name or (L["NPC %s"]):format(npc)
	local lines = {}
	local function Add(left, right, color) lines[#lines + 1] = { left = left, right = right, color = color } end
	Add((L["%s – how it is worked out"]):format(name), nil, "title")
	Add(L["Coins"], Money(info.coins))
	local parts, shown, restSum, restCount = Parts(info), 0, 0, 0
	for _, part in ipairs(parts) do
		if part.kind ~= "coins" then
			if shown < TIP_PARTS then
				shown = shown + 1
				local how
				if part.kind == "item" then
					how = ("%s × %s"):format(Decimal(part.ev, 4), Money(part.value))
				elseif part.disenchant then
					how = (L["%s copies"]):format(Decimal(part.ev, 4))
				else
					how = (L["vendor %s × %s"]):format(Money(part.copper), Decimal(part.factor))
				end
				Add(("%s  %s  %s(%s)|r"):format(PartName(part, 12), how, E:TextHex("secondary"), SourceText(part, info.cut)),
					Money(part.total))
			else
				restSum, restCount = restSum + part.total, restCount + 1
			end
		end
	end
	if restCount > 0 then
		Add(E:Plural(restCount, "%d more part", "%d more parts"):format(restCount), Money(restSum), "dim")
	end
	Add((L["= %s per kill"]):format(Money(info.perKill)), nil)
	Add(" ")
	Add((L["Kills/h ≈ %d"]):format(math.floor(info.kph + 0.5)))
	local model = info.model or {}
	local fight = (L["Fight %s (level %s against %d)"]):format(Duration(info.fight), LevelRange(mob.minLevel, mob.maxLevel),
		PlayerLevel())
	if model.elite then fight = fight .. ", " .. (L["elite × %d"]):format(model.elite) end
	Add(("%s, %s, %s, %s"):format(fight, (L["rest %d %%"]):format(math.floor((model.rest or 0) * 100 + 0.5)),
		(L["loot %s"]):format(Duration(model.loot)),
		(mob.spawns > 1 and L["walk %d yards"] or L["walk %d yards (a camp of one spawn)"]):format(
			math.floor(math.max(G.MIN_WALK, info.walk or 0) + 0.5))), nil, "dim")
	if info.cap and info.cap < math.huge then
		Add((L["Camp: %s expected copies, respawn %s → at most %d/h"]):format(Decimal(mob.spawns), Duration(mob.respawn),
			math.floor(info.cap + 0.5)), nil, "dim")
	else
		Add((L["Camp: %s expected copies, no respawn time"]):format(Decimal(mob.spawns)), nil, "dim")
	end
	if info.limit == "respawn" then
		Add((L["Limit: the respawn (you could kill %d/h)"]):format(math.floor(info.tempo + 0.5)), nil, "dim")
	else
		Add(L["Limit: your pace (a mob is always there)"], nil, "dim")
	end
	Add((L["≈ %s per hour"]):format(PerHour(info.gph)))
	local missing, could = NoPrice(info)
	if not info.noScan and missing > 0 then
		Add((L["No auction price: %d of %d items (vendor price)"]):format(missing, could), nil, "warn")
	end
	if (info.unsure or 0) > 0 then
		Add(E:Plural(info.unsure, "Unsure: %d item has only 1-2 days of prices; it counts at most half of a kill.",
			"Unsure: %d items have only 1-2 days of prices; each counts at most half of a kill."):format(info.unsure), nil, "warn")
	end
	if info.oneItem then
		Add((L["Hangs on one item: %d %% of the worth"]):format(math.floor((info.share or 0) * 100 + 0.5)), nil, "warn")
	end
	if info.deUnsure then Add(G:SourceText("deDays"), nil, "warn") end
	if info.noScan then Add(L["No auction scan yet: vendor prices."], nil, "warn") end
	Add(L["Classic values; WoW: Forever may differ."], nil, "dim")
	return lines
end
GP.TipLines = TipLines

local function ShowTip(row)
	if not row.npc then return end
	if InCombatLockdown() then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	local r, g, b = unpack(Kit.SECONDARY)
	for _, line in ipairs(TipLines(row.npc)) do
		if line.color == "title" then
			E.UIKit.TipTitle(GameTooltip, line.left)
		elseif line.right then
			GameTooltip:AddDoubleLine(line.left, line.right, 1, 1, 1, 1, 1, 1)
		elseif line.color == "dim" then
			GameTooltip:AddLine(line.left, r, g, b, true)
		elseif line.color == "warn" then
			local wr, wg, wb = unpack(Kit.WARN)
			GameTooltip:AddLine(line.left, wr, wg, wb, true)
		else
			GameTooltip:AddLine(line.left, 1, 1, 1, true)
		end
	end
	GameTooltip:AddLine(" ")
	E:TooltipHint(GameTooltip, { L["Click"], L["creature page"] })
	GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Entries
---------------------------------------------------------------------------
local function OpenCreature(npc)
	LG:Open("detail", { npc = npc, gold = true })
end
GP.OpenCreature = OpenCreature

local function CreateEntry(child)
	local row = CreateFrame("Button", nil, child)
	row.hover = row:CreateTexture(nil, "HIGHLIGHT")
	row.hover:SetAllPoints()
	row.hover:SetColorTexture(1, 1, 1, E.tokens.hover.row)
	row.map = Kit.Button(row, L["Map"], 46, 18)
	row.map:SetPoint("TOPRIGHT", -2, -2)
	row.gph = Kit.Text(row, 13, "RIGHT")
	row.gph:SetPoint("TOPRIGHT", row.map, "TOPLEFT", -8, -2)
	row.kill = Kit.Text(row, 11, "RIGHT", "secondary")
	row.kill:SetPoint("RIGHT", row.gph, "LEFT", -10, 0)
	row.title = Kit.Text(row, 12, "LEFT")
	row.title:SetPoint("TOPLEFT", 4, -4)
	row.title:SetPoint("RIGHT", row.kill, "LEFT", -8, 0)
	row.title:SetWordWrap(false)
	row.notes = Kit.Text(row, 10, "RIGHT", "secondary")
	row.notes:SetPoint("TOPRIGHT", row.map, "BOTTOMRIGHT", 0, -5)
	row.notes:SetWordWrap(false)
	row.parts = Kit.Text(row, 11, "LEFT", "secondary")
	row.parts:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -5)
	row.parts:SetPoint("RIGHT", row.notes, "LEFT", -8, 0)
	row.parts:SetWordWrap(false)
	row:RegisterForClicks("LeftButtonUp")
	row:SetScript("OnClick", function(self) if self.npc then OpenCreature(self.npc) end end)
	row:SetScript("OnEnter", ShowTip)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return row
end

-- The texts of an entry: title, kill, gph, parts, notes (also for the tests).
local function EntryTexts(entry)
	local info = Explain(entry.npc)
	local mob = entry.mob
	local gm = Gold():Mob(entry.npc)
	local name = gm and gm.name or (L["NPC %s"]):format(entry.npc)
	local zone = ZoneName(mob)
	local level = Kit.Hex(Kit.LevelColor(math.floor(mob.level + 0.5))) .. LevelRange(mob.minLevel, mob.maxLevel) .. "|r"
	local title = name .. "  " .. (zone and (E:TextHex("secondary") .. zone .. "|r  ") or "") .. level
	if mob.rank == 1 then title = title .. "  " .. Hex(Kit.WARN) .. E:Translate(P.RANK[1]) .. "|r" end
	local texts = { name = name, zone = zone, title = title,
		kill = (L["%s/kill"]):format(Money(entry.perKill)), gph = (L["≈ %s/h"]):format(PerHour(entry.gph)) }
	local bits = {}
	if info then
		for _, part in ipairs(Parts(info)) do
			if #bits >= PARTS_SHOWN then break end
			bits[#bits + 1] = PartName(part)
		end
	end
	texts.parts = table.concat(bits, E:TextHex("secondary") .. "  ·  |r")
	local notes = {}
	if info then
		if info.priceAt then
			local age = (L["prices: %s"]):format(AgeText(info.priceAt))
			notes[#notes + 1] = info.priceOld and (Hex(Kit.DIM) .. age .. "|r") or age
		elseif not info.noScan then
			notes[#notes + 1] = L["vendor prices"]
		end
		local missing, could = NoPrice(info)
		if not info.noScan and missing > 0 then
			notes[#notes + 1] = (L["no auction price: %d of %d"]):format(missing, could)
		end
		if (entry.unsure or 0) > 0 then notes[#notes + 1] = Hex(Kit.WARN) .. L["unsure"] .. "|r" end
		if entry.oneItem then notes[#notes + 1] = Hex(Kit.WARN) .. L["hangs on one item"] .. "|r" end
	end
	texts.notes = table.concat(notes, "  ·  ")
	return texts
end
GP.EntryTexts = EntryTexts

local function FillEntry(row, entry)
	row.npc = entry.npc
	row.entry = entry
	local texts = EntryTexts(entry)
	row.texts = texts
	row.title:SetText(texts.title)
	row.kill:SetText(texts.kill)
	row.gph:SetText(texts.gph)
	row.parts:SetText(texts.parts)
	row.notes:SetText(texts.notes)
	local button = MapButton(entry.mob, texts.name)
	row.map:SetScript("OnClick", button[2])
	row.map:SetEnabled(not button[5])
	Kit.Tooltip(row.map, button[3], button[4])
	row.mapButton = button
end

local function PlaceEntry(flow, entry)
	local row = flow:Take("goldEntry", CreateEntry)
	flow:Place(row, ENTRY_HEIGHT, 0, 2)
	FillEntry(row, entry)
	return row
end

---------------------------------------------------------------------------
-- Head: price state and notes
---------------------------------------------------------------------------
local FACTIONS = { Horde = Key("Horde"), Alliance = Key("Alliance"), Neutral = Key("Neutral") }

-- "Prices: full scan 2 days ago (Horde)", or nil without any price.
local function PriceText(scan)
	if scan.state ~= "prices" then return nil end
	local faction = type(scan.market) == "string" and scan.market:match(" %- (%a+)$")
	faction = faction and FACTIONS[faction] and E:Translate(FACTIONS[faction]) or E:Translate(FACTIONS.Horde)
	if not scan.at then return (L["Prices: from your searches, no full scan yet (%s)"]):format(faction) end
	if scan.partial then return (L["Prices: full scan %s, not read to the end (%s)"]):format(AgeText(scan.at), faction) end
	return (L["Prices: full scan %s (%s)"]):format(AgeText(scan.at), faction)
end
GP.PriceText = PriceText

-- The lines above the list: { text, color }.
local function Notes(result)
	local G = Gold()
	local s = State()
	local scan = G:ScanState()
	local notes = {}
	if scan.state ~= "prices" then notes[#notes + 1] = { G:SourceText("noScan"), Kit.WARN } end
	if s.disenchant then
		local skills = G:EnchantingSkills()
		if not skills.best then
			notes[#notes + 1] = { L["No character of yours on this realm and faction knows Enchanting: the disenchant value changes nothing."], Kit.SECONDARY }
		elseif scan.deUnsure or (result and result.deUnsure) then
			notes[#notes + 1] = { G:SourceText("deDays"), Kit.WARN }
		end
	end
	return notes
end
GP.Notes = Notes

---------------------------------------------------------------------------
-- Filter menus
---------------------------------------------------------------------------
local function LevelMenu(owner, page)
	local level = PlayerLevel()
	E.UIKit.ContextMenu(owner, function(_, root)
		root:CreateRadio((L["Your level (%d-%d)"]):format(level - LEVEL_BELOW, level + LEVEL_ABOVE), function() return State().scope == "level" end,
			function() page:SetFilter("scope", "level") end)
		root:CreateRadio(L["All levels"], function() return State().scope == "all" end, function() page:SetFilter("scope", "all") end)
	end, { at = "owner" })
end

local function WhereMenu(owner, page)
	E.UIKit.ContextMenu(owner, function(_, root)
		root:CreateRadio(L["Open world"], function() return State().where == "world" end, function() page:SetFilter("where", "world") end)
		root:CreateRadio(L["Instances"], function() return State().where == "instance" end, function() page:SetFilter("where", "instance") end)
	end, { at = "owner" })
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
local function Create(parent)
	local page = CreateFrame("Frame", nil, parent)
	page:SetAllPoints()
	page.restShown = REST_FIRST
	local header = CreateFrame("Frame", nil, page)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")
	header:SetHeight(42)
	page.header = header
	page.level = P.Toggle(header, "", function(self) LevelMenu(self, page) end, L["Level"],
		L["Creatures from 4 levels below yours to 3 above, or every level."])
	page.level:SetPoint("TOPLEFT", 0, 0)
	page.where = P.Toggle(header, "", function(self) WhereMenu(self, page) end, L["Where"],
		L["Camps in the open world, or inside dungeons and raids."])
	page.where:SetPoint("LEFT", page.level, "RIGHT", 6, 0)
	page.elite = P.Toggle(header, L["Elite"], function() page:SetFilter("elite", not State().elite) end, L["Elite"],
		L["Elites count too, with three times the fight time. Most of them need a group."])
	page.elite:SetPoint("LEFT", page.where, "RIGHT", 6, 0)
	page.disenchant = P.Toggle(header, L["Disenchant value"], function() page:SetFilter("disenchant", not State().disenchant) end)
	page.disenchant:SetPoint("LEFT", page.elite, "RIGHT", 6, 0)
	page.prices = Kit.Text(header, 11, "LEFT", "secondary")
	page.prices:SetPoint("TOPLEFT", page.level, "BOTTOMLEFT", 0, -6)
	page.prices:SetPoint("RIGHT")
	page.prices:SetWordWrap(false)
	-- Virtual: an entry is built when it scrolls into view.
	page.flow = P.Flow(page, { virtual = true })
	page.flow:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
	page.flow:SetPoint("BOTTOMRIGHT")

	function page:SetFilter(key, value)
		State()[key] = value
		self.restShown = REST_FIRST
		self:Compute()
	end

	-- The head: filter labels, the disenchant switch's words, the prices.
	function page:DrawHeader()
		local s = State()
		local level = PlayerLevel()
		self.level:SetLabel(s.scope == "all" and L["All levels"] or (L["Level %d-%d"]):format(level - LEVEL_BELOW, level + LEVEL_ABOVE), true)
		self.level:SetOn(s.scope == "all")
		self.where:SetLabel(s.where == "instance" and L["Instances"] or L["Open world"], true)
		self.where:SetOn(s.where == "instance")
		self.elite:SetOn(s.elite)
		self.disenchant:SetOn(s.disenchant)
		local G = Gold()
		local tip = L["Green, blue and purple armor and weapons count with what disenchanting them gives, when that is more: the materials at their prices of at least 3 days in your scan. Needs a character of yours with Enchanting on this realm and faction."]
		if G and G:HasData() and not G:EnchantingSkills().best then
			tip = tip .. "\n\n" .. Hex(Kit.WARN) .. L["None of your characters on this realm and faction knows Enchanting, so the switch changes nothing."] .. "|r"
		end
		self.disenchantTip = tip
		Kit.Tooltip(self.disenchant, L["Disenchant value"], tip)
		local scan = G and G:HasData() and G:ScanState()
		self.prices:SetText(scan and (PriceText(scan) or L["Prices: vendor prices only"]) or "")
	end

	-- Rank for the filters (now when known, else a chunk per frame).
	function page:Compute(keepScroll)
		local G = Gold()
		self.combat = false
		if not (G and G:HasData()) then
			self.result, self.computing = nil, false
			self:Draw()
			return
		end
		if InCombatLockdown() then
			-- Nothing is worked out in combat; the list follows after it.
			self.combat = true
			self:Draw()
			return
		end
		local token = {}
		self.token = token
		local done = false
		G:Rank(Options(), function(result)
			if self.token ~= token then return end
			done = true
			self.result, self.computing = result, false
			ForgetExplained()
			self:Draw(keepScroll)
		end)
		if done then return end
		self.result, self.computing = nil, true
		ForgetExplained()
		self:Draw()
		self:Progress(token)
	end

	-- While ranking: the progress line, a few times a second.
	function page:Progress(token)
		C_Timer.After(PROGRESS_GAP, function()
			if self.token ~= token or not self.computing then return end
			if self.progress and self.progress.text then
				local _, done, total = Gold():Status()
				self.progress.text:SetText(self.ProgressText(done, total))
			end
			if self:IsVisible() then self:Progress(token) end
		end)
	end

	function page.ProgressText(done, total)
		if type(total) == "number" and total > 0 then
			return (L["Working it out … %d of %d creatures"]):format(done or 0, total)
		end
		return L["Working it out …"]
	end

	function page:Draw(keepScroll)
		self:DrawHeader()
		local flow = self.flow
		flow:Begin()
		self.progress, self.drawn = nil, {}
		local G = Gold()
		if not (G and G:HasData()) then
			flow:Finish()
			LG:UpdatePageEmpty("gold")
			return
		end
		for _, note in ipairs(Notes(self.result)) do P.FlowText(flow, Hex(note[2]) .. note[1] .. "|r", 12, nil, 0, 6) end
		if self.combat then
			P.FlowText(flow, L["Nothing is worked out in combat; the list follows after the fight."], 12, "secondary")
			flow:Finish()
			return
		end
		if self.computing then
			local _, done, total = G:Status()
			self.progress = P.FlowText(flow, self.ProgressText(done, total), 12, "secondary")
			flow:Finish()
			LG:UpdatePageEmpty("gold")
			return
		end
		local result = self.result
		local entries = result and result.entries or {}
		if #entries == 0 then
			flow:Finish()
			LG:UpdatePageEmpty("gold")
			return
		end
		local groups = { top = {}, good = {}, rest = {} }
		for _, entry in ipairs(entries) do
			local list = groups[entry.group or "rest"]
			list[#list + 1] = entry
		end
		self.groups = groups
		local function Group(list, caption, note)
			if #list == 0 then return end
			flow:Defer(30, function() P.FlowCaption(flow, caption, note) end)
			for _, entry in ipairs(list) do
				flow:Defer(ENTRY_HEIGHT + 2, function()
					local row = PlaceEntry(flow, entry)
					self.drawn[#self.drawn + 1] = row
				end)
			end
		end
		Group(groups.top, G:SourceText("top"), (L["up to %d %% below the best · %d"]):format(G.TOP * 100, #groups.top))
		Group(groups.good, G:SourceText("good"), (L["up to %d %% below the best · %d"]):format(G.GOOD * 100, #groups.good))
		local rest = {}
		for i = 1, math.min(#groups.rest, self.restShown) do rest[i] = groups.rest[i] end
		Group(rest, L["Other spots"], #groups.rest > #rest and (L["%d of %d"]):format(#rest, #groups.rest) or tostring(#rest))
		if #groups.rest > #rest then
			local more = math.min(REST_MORE, #groups.rest - #rest)
			flow:Defer(24, function()
				P.FlowLine(flow, E:TextHex("secondary") .. E:Plural(#groups.rest - #rest, "%d more spot further down", "%d more spots further down"):format(#groups.rest - #rest) .. "|r",
					nil, { L["Show more"], function()
						self.restShown = self.restShown + REST_MORE
						self:Draw(true)
					end, L["Show more"], E:Plural(more, "Shows %d more spot.", "Shows %d more spots."):format(more) })
			end)
		end
		flow:Defer(60, function()
			flow:Space(8)
			P.FlowText(flow, L["Groups instead of places: inside a group the order hangs on the assumptions (fight time, level effect). Hover over a line for the sums."], 11, "dim")
			P.FlowText(flow, L["Classic values; WoW: Forever may differ."], 11, "dim")
		end)
		flow:Finish(keepScroll)
		LG:UpdatePageEmpty("gold")
	end

	-- New item data: the entries on screen paint again (names, icons).
	function page:RepaintItems()
		for _, widget in ipairs(self.flow.used) do
			if widget.flowKind == "goldEntry" and widget.entry then FillEntry(widget, widget.entry) end
		end
	end
	return page
end

local function Show(page)
	page.restShown = REST_FIRST
	page:Compute()
end

local function Refresh(page, changed)
	if changed.gold or changed.data or changed.player or changed.settings then
		page:Compute(true)
	elseif changed.items or changed.itemnames then
		page:RepaintItems()
	end
end

local function Empty(page)
	local G = Gold()
	if not LG:HasData() then
		return L["Gold farming needs the loot data"],
			L["Creatures, drops and camps come from EldoUI_LootData. Install it next to EldoUI and reload."], LG.ICON, {
				{ L["Show data status"], function() LG:PrintDataStatus() end, L["Prints where the loot data comes from (same as /lg data)."] },
			}
	end
	if not (G and G:HasData()) then
		return L["Loot data too old"],
			L["The gold farm guide needs EldoUI_LootData con-3 or newer (Gold.lua). Update it and reload."], LG.ICON, {
				{ L["Show data status"], function() LG:PrintDataStatus() end, L["Prints where the loot data comes from (same as /lg data)."] },
			}
	end
	if page and page.result and not page.computing and not page.combat and #page.result.entries == 0 then
		local s = State()
		local buttons = {}
		if s.scope ~= "all" then
			buttons[#buttons + 1] = { L["All levels"], function() page:SetFilter("scope", "all") end, L["Shows creatures of every level."] }
		end
		return L["No farming spot for these filters"],
			L["No creature here has a camp of at least 4 expected copies. Try all levels, the other place or elites."], LG.ICON, buttons
	end
end

-- After combat: what waited is worked out now.
LG:Listen("PLAYER_REGEN_ENABLED", "gold-page", function()
	local def = LG:GetPage("gold")
	local page = def and def.frame
	if page and page.combat and page:IsVisible() then page:Compute(true) end
end)

LG:RegisterPage("gold", {
	title = "Gold farming",
	desc = "Which creatures bring the most gold per hour now: drops at your own auction prices, camps and respawns.",
	order = 35,
	command = "gold",
	usage = Key("open Gold farming"),
	create = Create,
	show = Show,
	refresh = Refresh,
	empty = Empty,
})
