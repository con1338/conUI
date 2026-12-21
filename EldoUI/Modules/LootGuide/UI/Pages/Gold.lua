-- EldoUI Loot Guide: the Gold farming page (package 3 of
-- tools/goldguide/BAUPLAN.md).
--
-- Head: the filters (level: yours -4 to +3 or all levels; open world or
-- instances; elites; the disenchant value; your pace), kept per character in
-- LG:UI(), where the prices come from ("Prices: full scan 2 days ago
-- (Horde)") and the pace ("Pace: × 0.82 from your 4 sessions", package 5).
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
-- prices and the notes (your sessions in the zone, drops that differ from
-- what Mob and Loot Info saw, no auction price for 3 of 8, unsure, one item).
-- Hover: the sums (the tooltip). Click: the creature page. Map: the camp
-- the sums use first, then the others, as on the World page.
--
-- The ranking runs through LG.Gold:Rank: a chunk per frame, never in
-- combat; on open, on a filter change and when LG.Gold drops its sums (new
-- prices, data, level, a new pace factor; the "gold" message). A saved
-- Farming session ("farm") only paints the head and the lines on screen
-- again; new corpses in Mob and Loot Info ("seen") fill their lines again. The page only works it out while it is on screen. Nothing new is
-- saved but the filters.
--
-- Fishing (package 6): the switch Mobs | Fishing (kept per character) shows
-- the fishing areas instead (LG.Gold:RankFish): the head has the prices,
-- your casts per hour (from your Fishing sessions, else the assumption)
-- and your skill; a line the area and its zone, the skill it needs, the
-- chance, gold per catch and per hour, the three most valuable catches and
-- the notes; the areas under your skill and those with nothing to sell
-- (quest fish only) in sections of their own; without Fishing learned only
-- a hint. Hover: the sums (LG.Gold:ExplainFish). Map: the World page's zone
-- of the same name (a subzone: its zone), off without one. A saved Fishing
-- session ("fish") paints the casts line again; a new casts per hour comes
-- as "gold".
--
-- Mining (the mining routes): the switch's third view, the loops of
-- LG.Mining through the veins of GatherMate2 and your own finds (its lines,
-- tooltip, Start and Map: UI/Pages/GoldMining.lua, LG.GoldMine). New veins
-- ("mining") plan again; the loop followed or shown ("miningRoute")
-- paints the list again.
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
	if s.pace ~= false then s.pace = true end
	if s.view ~= "fish" and s.view ~= "mine" then s.view = "mobs" end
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
		where = s.where, elite = s.elite, disenchant = s.disenchant, pace = s.pace }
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
GP.Hex, GP.Money = Hex, Money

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
GP.Decimal = Decimal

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
GP.Duration = Duration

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
-- One mob's sums (LG.Gold:Explain)
---------------------------------------------------------------------------
-- The parts of a kill for the list and the tooltip: items one by one,
-- lumps of one quality and binding together (the data splits them by kind
-- and disenchant band; deParts counts the bands worked out as disenchanted),
-- coins as a part of its own. Most valuable first.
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
					factor = part.factor, factorItems = part.factorItems, fixed = part.fixed, bands = 0, deParts = 0 }
				lumps[key] = lump
				out[#out + 1] = lump
			end
			lump.ev, lump.copper, lump.total = lump.ev + part.ev, lump.copper + part.copper, lump.total + part.total
			lump.bands = lump.bands + 1
			if part.disenchant then lump.deParts = lump.deParts + 1 end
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

-- How many single items lack an auction price, of those that could have one
-- (not grey, not bound, known to Gold.lua).
local function NoPrice(info)
	local could = 0
	for _, part in ipairs(info.parts or {}) do
		if part.kind == "item" and part.source ~= "grey" and part.source ~= "bound" and part.source ~= "none" then
			could = could + 1
		end
	end
	return info.noPrice or 0, could
end
GP.NoPrice = NoPrice

-- What a line shows of a mob's sums, kept per mob while the list stays: the
-- PARTS_SHOWN most valuable parts (kind, item or quality), the prices'
-- age and the counts for the notes. Small on purpose: the full parts (up to
-- 137 per mob) are worked out again for the one tooltip shown.
local summaries = {}
local tipInfo            -- { npc, info }: the sums of the tooltip shown last

local function Summary(npc)
	local summary = summaries[npc]
	if summary ~= nil then return summary or nil end
	local info = Gold():Explain(npc, Options())
	if not info then
		summaries[npc] = false
		return nil
	end
	local top = {}
	for _, part in ipairs(Parts(info)) do
		if #top >= PARTS_SHOWN then break end
		top[#top + 1] = { kind = part.kind, id = part.id, quality = part.quality, bound = part.bound }
	end
	local missing, could = NoPrice(info)
	summary = { parts = top, missing = missing, could = could, priceAt = info.priceAt, priceOld = info.priceOld,
		noScan = info.noScan, perKill = info.perKill, dropsOff = info.drops and info.drops.off or nil }
	summaries[npc] = summary
	return summary
end
GP.Summary = Summary

-- The full sums of one mob, for its tooltip (one kept).
local function Explain(npc)
	if tipInfo and tipInfo.npc == npc then return tipInfo.info end
	local info = Gold():Explain(npc, Options())
	tipInfo = { npc = npc, info = info }
	return info
end
GP.Explain = Explain

---------------------------------------------------------------------------
-- Zone and camps
---------------------------------------------------------------------------
-- The zone of the camp the sums use: the client's map API for the open
-- world (as on the World page and as the Farming bar names its sessions),
-- the instance's name inside one (LG.Gold:Zone).
local function ZoneName(mob)
	return Gold():Zone(mob)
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
		if part.deParts > 0 and part.deParts == part.bands then return L["with the disenchant value"] end
		local text
		if part.quality == 0 or part.bound then
			text = G:SourceText("lump")
		elseif part.fixed then
			text = (L["factor %s"]):format(Decimal(part.factor))
		elseif (part.factorItems or 0) >= G.FACTOR_ITEMS then
			text = E:Plural(part.factorItems, "factor from %d item of your scan", "factor from %d items of your scan"):format(part.factorItems)
		elseif (part.factorItems or 0) > 0 then
			text = E:Plural(part.factorItems, "factor 1: only %d item in your scan", "factor 1: only %d items in your scan"):format(part.factorItems)
		else
			text = G:SourceText("lump")
		end
		if part.deParts > 0 then text = text .. ", " .. L["partly with the disenchant value"] end
		return text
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

---------------------------------------------------------------------------
-- Your own farming: the pace, your sessions, Mob and Loot Info
---------------------------------------------------------------------------
local function Percent(rate)
	local value = (rate or 0) * 100
	if value > 0 and value < 1 then return Decimal(value, 1) .. " %" end
	return ("%d %%"):format(math.floor(value + 0.5))
end

-- The head's pace line: the factor from your sessions, or the model (how
-- many sessions it still needs, or the switch is off).
local function PaceText()
	local G = Gold()
	if not State().pace then return L["Pace: model (your pace is off)"] end
	local pace = G:Farmed().pace
	if pace.applies then return (L["Pace: × %s from your %d sessions"]):format(Decimal(pace.used), pace.sessions) end
	return (L["Pace: model (%d of %d sessions with kills to go)"]):format(G.PACE_SESSIONS - pace.sessions, G.PACE_SESSIONS)
end

-- How the pace is worked out and which sessions count (the pace line's
-- tooltip).
local function PaceTip()
	local G = Gold()
	local pace = G:Farmed().pace
	local lines = {
		L["Kills per hour come from a model: fight, rest, looting and walking. Your Farming sessions set your own pace: for each, how long the model takes for the corpses you looted, divided by how long you took. The factor is the median of your last 10 such sessions, held between 0.3 and 2; it applies from 3 sessions on and multiplies the pace, not the respawn limit. A new median less than 2 % off the factor in use does not change the list."],
		L["A session counts when it is this character's, saved with your level (new sessions), with at least 10 corpses looted and at most 20 % of them from creatures the guide does not know. Only corpses with loot fill a loot window: one of a creature with a chance of loot below 1 counts as 1 / that chance. Skinning, mining or herb gathering a corpse is no corpse looted. Walks between camps and to a vendor count too: that is your real pace."],
	}
	if pace.applies and pace.median then
		lines[#lines + 1] = (L["Median %s, the list uses × %s."]):format(Decimal(pace.median), Decimal(pace.used))
	end
	if pace.sessions > 0 then
		local list = {}
		for i, factor in ipairs(pace.list) do list[i] = "× " .. Decimal(factor) end
		lines[#lines + 1] = (L["Your sessions (newest first): %s"]):format(table.concat(list, ", "))
	else
		lines[#lines + 1] = L["No session of this character counts yet."]
	end
	if not State().pace then lines[#lines + 1] = L["The switch \"Your pace\" is off: the list uses the model."] end
	return table.concat(lines, "\n\n")
end

-- Your sessions in the camp's zone (Explain's farmed): { text, color }.
local function FarmLines(info)
	local z = info and info.farmed
	if not z then return {} end
	local text = E:Plural(z.sessions, "%d session: %s/h", "%d sessions: %s/h"):format(z.sessions, PerHour(z.gph))
	if z.kph then text = text .. ", " .. (L["%d corpses looted/h"]):format(math.floor(z.kph + 0.5)) end
	return {
		{ text = (L["Your sessions in %s"]):format(info.zone) },
		{ text = text },
		{ text = L["The Farming bar's numbers: looted gold and its own item value (its price source, before the auction house cut), not the sums above."], color = "dim" },
	}
end

-- What Mob and Loot Info saw (Explain's drops): { text, color }; the same
-- lines on the creature page.
local function ObservedLines(info)
	local d = info and info.drops
	if not d then return {} end
	local G = Gold()
	local out = {}
	local function Add(text, color) out[#out + 1] = { text = text, color = color } end
	local head = (L["Corpses looted: %d"]):format(d.corpses)
	if d.coins and d.coins.expected > 0 then
		head = head .. ", " .. (L["Ø coins %s (expected %s)"]):format(Money(math.floor(d.coins.seen + 0.5)),
			Money(math.floor(d.coins.expected + 0.5)))
	end
	Add(head)
	if d.coins and d.coins.off then
		Add((L["Coins: Ø %s instead of %s"]):format(Money(math.floor(d.coins.seen + 0.5)), Money(math.floor(d.coins.expected + 0.5))), "warn")
	end
	for _, item in ipairs(d.items) do
		if item.off then Add((L["%s: %s instead of %s"]):format(ItemText(item.id, 12), Percent(item.seen), Percent(item.expected)), "warn") end
	end
	if d.corpses < G.CHECK_CORPSES then
		Add((L["The loot is compared with the loot data from %d corpses on."]):format(G.CHECK_CORPSES), "dim")
	elseif d.compared == 0 then
		Add(L["Nothing from this creature can be compared with the loot data yet."], "dim")
	elseif not d.off then
		Add(L["No loot differs clearly from the loot data."], "dim")
	end
	-- The expected rates were divided by P_beute only where items were compared.
	if #d.items > 0 and d.lootChance < 1 then
		Add((L["Only corpses with loot are counted: this creature has loot in about %s of kills, so the data's rates are divided by that."]):format(Percent(d.lootChance)), "dim")
	end
	return out
end
GP.ObservedLines = ObservedLines

-- { { left, right, color } } for a mob; color: "title", "dim", "warn", nil.
-- At most TIP_PARTS parts one by one; the rest (a mob has up to 137 parts,
-- most under a copper a kill) as one line with their sum.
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
	local shown, restSum, restCount = 0, 0, 0
	for _, part in ipairs(Parts(info)) do
		if part.kind ~= "coins" then
			if shown < TIP_PARTS then
				shown = shown + 1
				local how
				if part.kind == "item" then
					how = ("%s × %s"):format(Decimal(part.ev, 4), Money(part.value))
				elseif part.deParts > 0 and part.deParts == part.bands then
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
	local pace = info.pace
	if pace and pace.on and pace.applies then
		if pace.bounded and pace.factor == pace.value then
			Add((L["Pace × %s (bounded; median %s of %d sessions)"]):format(Decimal(pace.factor), Decimal(pace.median),
				pace.sessions), nil, "dim")
		elseif pace.factor ~= pace.value then
			Add((L["Pace × %s (kept: the median %s of %d sessions is less than 2 %% off)"]):format(Decimal(pace.factor),
				Decimal(pace.median), pace.sessions), nil, "dim")
		else
			Add((L["Pace × %s (median of %d sessions)"]):format(Decimal(pace.factor), pace.sessions), nil, "dim")
		end
	elseif pace and pace.on then
		Add(PaceText(), nil, "dim")
	end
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
		Add(L["Limit: the pace (a mob is always there)"], nil, "dim")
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
	local farmLines = FarmLines(info)
	if #farmLines > 0 then
		Add(" ")
		for _, line in ipairs(farmLines) do Add(line.text, nil, line.color) end
	end
	local observed = ObservedLines(info)
	if #observed > 0 then
		Add(" ")
		Add(L["Your observation (Mob and Loot Info)"])
		for _, line in ipairs(observed) do Add(line.text, nil, line.color) end
	end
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
-- The creature page with the list's options, so it shows the same sums.
local function OpenCreature(npc)
	LG:Open("detail", { npc = npc, gold = Options() })
end
GP.OpenCreature = OpenCreature

local buttons = {}       -- npc -> the Map button (camps read once per list)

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

-- The texts of an entry (also for the tests): name, level, gold per kill
-- and per hour from the ranking; zone, parts and notes need `summary`
-- (nil: not worked out yet, those stay empty).
local function EntryTexts(entry, summary)
	local mob = entry.mob
	local gm = Gold():Mob(entry.npc)
	local name = gm and gm.name or (L["NPC %s"]):format(entry.npc)
	local zone = summary and ZoneName(mob)
	local level = Kit.Hex(Kit.LevelColor(math.floor(mob.level + 0.5))) .. LevelRange(mob.minLevel, mob.maxLevel) .. "|r"
	local title = name .. "  " .. (zone and (E:TextHex("secondary") .. zone .. "|r  ") or "") .. level
	if mob.rank == 1 then title = title .. "  " .. Hex(Kit.WARN) .. E:Translate(P.RANK[1]) .. "|r" end
	local texts = { name = name, zone = zone, title = title,
		kill = (L["%s/kill"]):format(Money(entry.perKill)), gph = (L["≈ %s/h"]):format(PerHour(entry.gph)) }
	local bits, notes = {}, {}
	if summary then
		for _, part in ipairs(summary.parts) do bits[#bits + 1] = PartName(part) end
		local farmed = zone and Gold():ZoneFarmed(zone)
		if farmed then notes[#notes + 1] = (L["measured here %s/h"]):format(PerHour(farmed.gph)) end
		if summary.dropsOff then notes[#notes + 1] = Hex(Kit.WARN) .. L["loot differs"] .. "|r" end
		if summary.priceAt then
			local age = (L["prices: %s"]):format(AgeText(summary.priceAt))
			notes[#notes + 1] = summary.priceOld and (Hex(Kit.DIM) .. age .. "|r") or age
		elseif not summary.noScan then
			notes[#notes + 1] = L["vendor prices"]
		end
		if not summary.noScan and summary.missing > 0 then
			notes[#notes + 1] = (L["no auction price: %d of %d"]):format(summary.missing, summary.could)
		end
		if (entry.unsure or 0) > 0 then notes[#notes + 1] = Hex(Kit.WARN) .. L["unsure"] .. "|r" end
		if entry.oneItem then notes[#notes + 1] = Hex(Kit.WARN) .. L["hangs on one item"] .. "|r" end
	end
	texts.parts = table.concat(bits, E:TextHex("secondary") .. "  ·  |r")
	texts.notes = table.concat(notes, "  ·  ")
	return texts
end
GP.EntryTexts = EntryTexts

local function PaintEntry(row, summary)
	local texts = EntryTexts(row.entry, summary)
	row.texts = texts
	row.title:SetText(texts.title)
	row.kill:SetText(texts.kill)
	row.gph:SetText(texts.gph)
	row.parts:SetText(texts.parts)
	row.notes:SetText(texts.notes)
end

-- A line as it is built: the layout reaches every line above the view
-- too, so nothing is painted here; FillVisible paints the lines on screen.
local function FillEntry(row, entry)
	row.npc = entry.npc
	row.entry = entry
	row.pending = true
	row.texts = nil
	row.map:SetScript("OnClick", nil)
	row.map:SetEnabled(false)
end

-- A line on screen: its texts, summary, zone and Map button. While a new
-- list is worked out only the ranking's numbers (the summary would hold
-- the new sums); it stays pending until the new list is drawn.
local function FillFull(row, recomputing)
	local entry = row.entry
	if recomputing then
		PaintEntry(row, summaries[entry.npc] or nil)
		return
	end
	row.pending = false
	PaintEntry(row, Summary(entry.npc))
	local button = buttons[entry.npc]
	if not button then
		button = MapButton(entry.mob, row.texts.name)
		buttons[entry.npc] = button
	end
	row.map:SetScript("OnClick", button[2])
	row.map:SetEnabled(not button[5])
	Kit.Tooltip(row.map, button[3], button[4])
	row.mapButton = button
end

local function PlaceEntry(flow, entry)
	local row = flow:Take("goldEntry", CreateEntry)
	row.top = flow.y
	flow:Place(row, ENTRY_HEIGHT, 0, 2)
	FillEntry(row, entry)
	return row
end

---------------------------------------------------------------------------
-- Head: price state and notes
---------------------------------------------------------------------------
local FACTIONS = { Horde = Key("Horde"), Alliance = Key("Alliance"), Neutral = Key("Neutral") }

-- "Prices: full scan 2 days ago (Horde)", or nil without any price. The
-- faction is the market's (its auction house), else the player's.
local function PriceText(scan)
	if scan.state ~= "prices" then return nil end
	local faction = type(scan.market) == "string" and scan.market:match(" %- (%a+)$")
	if not FACTIONS[faction or ""] then faction = E.PlainCall(UnitFactionGroup, "player") end
	faction = E:Translate(FACTIONS[faction or ""] or FACTIONS.Horde)
	if not scan.at then return (L["Prices: from your searches, no full scan yet (%s)"]):format(faction) end
	if scan.partial then return (L["Prices: full scan %s, not read to the end (%s)"]):format(AgeText(scan.at), faction) end
	return (L["Prices: full scan %s (%s)"]):format(AgeText(scan.at), faction)
end
GP.PriceText = PriceText

-- The lines above the list: { text, color }.
local function Notes()
	local G = Gold()
	local scan = G:ScanState()
	local notes = {}
	if scan.state ~= "prices" then notes[#notes + 1] = { G:SourceText("noScan"), Kit.WARN } end
	if State().disenchant then
		if not G:EnchantingSkills().best then
			notes[#notes + 1] = { L["No character of yours on this realm and faction knows Enchanting: the disenchant value changes nothing."], Kit.SECONDARY }
		elseif scan.deUnsure then
			notes[#notes + 1] = { G:SourceText("deDays"), Kit.WARN }
		end
	end
	return notes
end
GP.Notes = Notes

---------------------------------------------------------------------------
-- Fishing (package 6): the fishing areas by gold per hour
---------------------------------------------------------------------------
-- LG.Gold's fishing options from the filters (your live skill and casts per
-- hour are filled in there).
local function FishOptions()
	return { disenchant = State().disenchant }
end
GP.FishOptions = FishOptions

-- The name of a fishing area and its zone (the map API in the client's
-- language).
local function AreaName(area)
	return Gold():AreaName(area) or (L["Fishing area %d"]):format(area)
end
GP.AreaName = AreaName

-- The head's casts line (short: the rule is in its tooltip): from your
-- sessions, or the assumption and how many sessions it still needs (or that
-- the Fishing module is off and saves none).
local function CastsText(pace)
	if pace.own then return (L["Casts: %d/h from your %d sessions"]):format(math.floor(pace.value + 0.5), pace.sessions) end
	if pace.off then return (L["Casts: %d/h assumed (Fishing is off)"]):format(pace.value) end
	return E:Plural(pace.missing, "Casts: %d/h assumed (%d more session)", "Casts: %d/h assumed (%d more sessions)"):format(
		pace.value, pace.missing)
end
GP.CastsText = CastsText

local function CastsTip(pace)
	local G = Gold()
	local lines = {
		(L["Casts per hour come from your Fishing sessions: the median of those with at least %d casts, from %d of them on; until then %d casts per hour as an assumption. Fishing time is the time between two casts; a gap of more than 2 minutes is a pause (a film, a break) and does not count. A session is the fishing bar's count: it is saved per character when you log out or reload and before /eui fish reset."]):format(
			G.FISH_MIN_CASTS, G.FISH_SESSIONS, G.FISH_CASTS),
	}
	if pace.off then
		lines[#lines + 1] = Hex(Kit.WARN) .. L["The Fishing module is off: it saves no sessions."] .. "|r"
	end
	if #pace.list > 0 then
		local list = {}
		for i, value in ipairs(pace.list) do list[i] = math.floor(value + 0.5) .. "/h" end
		lines[#lines + 1] = (L["Your sessions (newest first): %s"]):format(table.concat(list, ", "))
	else
		lines[#lines + 1] = L["No session of this character counts yet."]
	end
	if pace.catchRate then
		lines[#lines + 1] = (L["Catch rate of your sessions: %s (information only: the sums use the core's chance)"]):format(Percent(pace.catchRate))
	end
	return table.concat(lines, "\n\n")
end
GP.CastsTip = CastsTip

-- "Your skill: 150 (with pole and lure +10)".
local function SkillText()
	local skill = Gold():FishSkill()
	if not skill then return L["Your skill: Fishing not learned"] end
	if skill.bonus ~= 0 then
		return (L["Your skill: %d (bonus %s: pole, lure, gear)"]):format(skill.total, ("%+d"):format(skill.bonus))
	end
	return (L["Your skill: %d"]):format(skill.total)
end
GP.SkillText = SkillText

-- An area any skill fishes in: no need in the data (the server counts 0)
-- or one of 0 or below.
local function AnySkill(need)
	return need == nil or need <= 0
end

-- What a fishing line shows, kept per area while the list stays.
local fishSummaries = {}
local fishTip            -- { area, info }: the sums of the fishing tooltip shown last

local function FishSummary(area)
	local summary = fishSummaries[area]
	if summary ~= nil then return summary or nil end
	local info = Gold():ExplainFish(area, FishOptions())
	if not info then
		fishSummaries[area] = false
		return nil
	end
	local top = {}
	for _, part in ipairs(Parts(info)) do
		if #top >= PARTS_SHOWN then break end
		top[#top + 1] = { kind = part.kind, id = part.id, quality = part.quality, bound = part.bound }
	end
	local missing, could = NoPrice(info)
	summary = { parts = top, missing = missing, could = could, priceAt = info.priceAt, priceOld = info.priceOld,
		noScan = info.noScan }
	fishSummaries[area] = summary
	return summary
end
GP.FishSummary = FishSummary

local function ExplainFish(area)
	if fishTip and fishTip.area == area then return fishTip.info end
	local info = Gold():ExplainFish(area, FishOptions())
	fishTip = { area = area, info = info }
	return info
end
GP.ExplainFish = ExplainFish

-- The texts of a fishing line: name and zone, skill and chance, gold per
-- catch and per hour; parts and notes need `summary`.
local function FishTexts(entry, summary)
	local fish = entry.fish
	local name = AreaName(entry.area)
	local zone = fish.zone ~= 0 and AreaName(fish.zone) or nil
	local title = name .. (zone and ("  " .. E:TextHex("secondary") .. zone .. "|r") or "")
	local chance = entry.chance > 0 and Percent(entry.chance) or (Hex(Kit.WARN) .. "0 %|r")
	local kill = AnySkill(fish.need) and (L["any skill · %s · %s/catch"]):format(chance, Money(entry.perCatch))
		or (L["skill %s · %s · %s/catch"]):format(tostring(fish.need), chance, Money(entry.perCatch))
	local sells = entry.perCatch > 0
	local texts = { name = name, zone = zone, title = title, kill = kill,
		gph = (entry.chance > 0 and sells) and (L["≈ %s/h"]):format(PerHour(entry.gph)) or "" }
	local bits, notes = {}, {}
	if not sells then
		notes[#notes + 1] = Hex(Kit.WARN) .. L["quest fish only"] .. "|r"
	elseif entry.chance <= 0 then
		notes[#notes + 1] = Hex(Kit.WARN) .. (L["needs %s, you have %d"]):format(tostring(fish.need), entry.skill or 0) .. "|r"
	end
	if summary then
		for _, part in ipairs(summary.parts) do bits[#bits + 1] = PartName(part) end
		if summary.priceAt then
			local age = (L["prices: %s"]):format(AgeText(summary.priceAt))
			notes[#notes + 1] = summary.priceOld and (Hex(Kit.DIM) .. age .. "|r") or age
		elseif not summary.noScan then
			notes[#notes + 1] = L["vendor prices"]
		end
		if not summary.noScan and summary.missing > 0 then
			notes[#notes + 1] = (L["no auction price: %d of %d"]):format(summary.missing, summary.could)
		end
		if (entry.unsure or 0) > 0 then notes[#notes + 1] = Hex(Kit.WARN) .. L["unsure"] .. "|r" end
		if entry.oneItem then notes[#notes + 1] = Hex(Kit.WARN) .. L["hangs on one item"] .. "|r" end
	end
	texts.parts = table.concat(bits, E:TextHex("secondary") .. "  ·  |r")
	texts.notes = table.concat(notes, "  ·  ")
	return texts
end
GP.FishTexts = FishTexts

-- The fishing tooltip: { { left, right, color } }.
local function FishTipLines(area)
	local info = ExplainFish(area)
	if not info then return {} end
	local G = Gold()
	local lines = {}
	local function Add(left, right, color) lines[#lines + 1] = { left = left, right = right, color = color } end
	Add((L["%s – how it is worked out"]):format(AreaName(area)), nil, "title")
	local shown, restSum, restCount = 0, 0, 0
	for _, part in ipairs(Parts(info)) do
		if shown < TIP_PARTS then
			shown = shown + 1
			local how
			if part.kind == "item" then
				how = ("%s × %s"):format(Decimal(part.ev, 4), Money(part.value))
			elseif part.deParts > 0 and part.deParts == part.bands then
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
	if restCount > 0 then Add(E:Plural(restCount, "%d more part", "%d more parts"):format(restCount), Money(restSum), "dim") end
	Add((L["= %s per catch"]):format(Money(info.perCatch)))
	if info.perCatch <= 0 then
		Add(L["Nothing to sell here for a player without the quest: only quest fish, or nothing at all."], nil, "warn")
	end
	Add(" ")
	local need = info.need or 0
	if info.chance > 0 and need < 0 then
		Add((L["Chance %s: skill %d + %d + 5 = %d against a roll of 1 to 100"]):format(Percent(info.chance), info.skill,
			-need, info.skill - need + 5))
	elseif info.chance > 0 then
		Add((L["Chance %s: skill %d - %d + 5 = %d against a roll of 1 to 100"]):format(Percent(info.chance), info.skill,
			need, info.skill - need + 5))
	else
		Add((L["Chance 0: your skill %d is below %d; below it nothing is caught."]):format(info.skill or 0, need), nil, "warn")
	end
	if not info.need then
		Add(L["No skill in the loot data for this area: the server counts 0."], nil, "dim")
	elseif info.need <= 0 then
		Add((L["This area needs skill %d: any skill catches here."]):format(info.need), nil, "dim")
	end
	local pace = info.pace
	if pace.own then
		Add((L["Casts per hour: %d (the median of your %d sessions)"]):format(math.floor(pace.value + 0.5), pace.sessions))
	else
		Add((L["Casts per hour: %d, an assumption (%d of %d sessions with at least %d casts)"]):format(pace.value,
			pace.sessions, G.FISH_SESSIONS, G.FISH_MIN_CASTS), nil, "warn")
	end
	if pace.catchRate then
		Add((L["Catch rate of your sessions: %s (information only: the sums use the core's chance)"]):format(Percent(pace.catchRate)), nil, "dim")
	end
	if info.chance > 0 then
		Add((L["≈ %s per hour: per catch × chance × casts per hour"]):format(PerHour(info.gph)))
	end
	local missing, could = NoPrice(info)
	if not info.noScan and missing > 0 then
		Add((L["No auction price: %d of %d items (vendor price)"]):format(missing, could), nil, "warn")
	end
	if (info.unsure or 0) > 0 then
		Add(E:Plural(info.unsure, "Unsure: %d item has only 1-2 days of prices; it counts at most half of a catch.",
			"Unsure: %d items have only 1-2 days of prices; each counts at most half of a catch."):format(info.unsure), nil, "warn")
	end
	if info.oneItem then
		Add((L["Hangs on one item: %d %% of the worth"]):format(math.floor((info.share or 0) * 100 + 0.5)), nil, "warn")
	end
	if info.deUnsure then Add(G:SourceText("deDays"), nil, "warn") end
	if info.noScan then Add(L["No auction scan yet: vendor prices."], nil, "warn") end
	if info.catches then
		Add(" ")
		Add((L["Your catches here (catch log): %d"]):format(info.catches))
	end
	Add(L["Classic values; WoW: Forever may differ."], nil, "dim")
	return lines
end
GP.FishTipLines = FishTipLines

local function ShowLines(owner, lines)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	local r, g, b = unpack(Kit.SECONDARY)
	for _, line in ipairs(lines) do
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
	GameTooltip:Show()
end
GP.ShowLines = ShowLines

local function ShowFishTip(row)
	if not row.area or InCombatLockdown() then return end
	ShowLines(row, FishTipLines(row.area))
end

local function CreateFishEntry(child)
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
	row:SetScript("OnEnter", ShowFishTip)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return row
end

-- The zone of a fishing area on the world map (a subzone: its zone): the
-- World page's zone (LG:WorldZones, uiMapIDs from the map API) whose name is
-- the area's own in the client's language; nil without one that matches
-- (cities and zones without creature camps are not on the World page).
local fishMaps = {}
local function FishMap(area)
	local known = fishMaps[area]
	if known ~= nil then return known or nil end
	local _, _, LD = LG:DataStatus()
	local fish = LD and Gold().FishHeader(LD, area)
	local zone = fish and (fish.zone ~= 0 and fish.zone or area)
	local name = zone and Gold():AreaName(zone)
	local found
	if name and LG.WorldZones then
		for _, z in ipairs(LG:WorldZones().list or {}) do
			if z.name == name then
				found = z.id
				break
			end
		end
	end
	fishMaps[area] = found or false
	return found
end
GP.FishMap = FishMap

local function FillFishMap(row)
	local uiMapID = FishMap(row.area)
	if uiMapID then
		row.map:SetScript("OnClick", function() LG:OpenWorldMapAt(uiMapID) end)
		Kit.Tooltip(row.map, L["Map"], L["Shows the zone on the world map (for a subzone, its zone)."])
	else
		row.map:SetScript("OnClick", nil)
		Kit.Tooltip(row.map, L["Map"], L["The Loot Guide knows no map for this zone."])
	end
	row.map:SetEnabled(uiMapID ~= nil)
	row.mapID = uiMapID
end

local function PaintFish(row, summary)
	local texts = FishTexts(row.entry, summary)
	row.texts = texts
	row.title:SetText(texts.title)
	row.kill:SetText(texts.kill)
	row.gph:SetText(texts.gph)
	row.parts:SetText(texts.parts)
	row.notes:SetText(texts.notes)
end

local function PlaceFish(flow, entry, skill)
	local row = flow:Take("goldFish", CreateFishEntry)
	row.top = flow.y
	flow:Place(row, ENTRY_HEIGHT, 0, 2)
	row.area, row.entry, row.pending, row.texts = entry.area, entry, true, nil
	entry.skill = skill
	return row
end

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
-- What the page worked out for one list: summaries, Map buttons, the
-- tooltip's sums. Dropped with the list and when the page hides.
local function Forget()
	wipe(summaries)
	wipe(buttons)
	wipe(fishSummaries)
	wipe(fishMaps)
	tipInfo, fishTip = nil, nil
end
GP.Forget = Forget

local VIEW_MARGIN = 100   -- pixels above and below the view that count as on screen

local function Create(parent)
	local page = CreateFrame("Frame", nil, parent)
	page:SetAllPoints()
	page.restShown = REST_FIRST
	local header = CreateFrame("Frame", nil, page)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")
	header:SetHeight(42)
	page.header = header
	-- Mobs | Fishing (kept per character)
	page.mobsView = P.Toggle(header, L["Mobs"], function() page:SetView("mobs") end, L["Mobs"],
		L["Creatures by gold per hour: drops at your prices, camps and respawns."])
	page.mobsView:SetPoint("TOPLEFT", 0, 0)
	page.fishView = P.Toggle(header, L["Fishing"], function() page:SetView("fish") end, L["Fishing"],
		L["Fishing areas by gold per hour: what a catch brings at your prices, the chance with your skill and your casts per hour. Without fish schools."])
	page.fishView:SetPoint("LEFT", page.mobsView, "RIGHT", 4, 0)
	page.mineView = P.Toggle(header, L["Mining"], function() page:SetView("mine") end, L["Mining"],
		L["Mining routes by gold per hour: loops through the veins of GatherMate2 and your own finds, at your prices and with your skill, also across into the next zone."])
	page.mineView:SetPoint("LEFT", page.fishView, "RIGHT", 4, 0)
	page.level = P.Toggle(header, "", function(self) LevelMenu(self, page) end, L["Level"],
		L["Creatures from 4 levels below yours to 3 above, or every level."])
	page.level:SetPoint("LEFT", page.mineView, "RIGHT", 12, 0)
	-- Mining: the speed and the lap length.
	page.mineSpeed = P.Toggle(header, "", function(self) LG.GoldMine.SpeedMenu(self, page) end, L["Speed"],
		L["How fast you ride between the veins: on foot, the 60 % or the 100 % mount. By default the 60 % mount from level 40."])
	page.mineSpeed:SetPoint("LEFT", page.mineView, "RIGHT", 12, 0)
	page.mineLength = P.Toggle(header, "", function(self) LG.GoldMine.LengthMenu(self, page) end, L["Lap length"],
		L["The riding time of one lap: short loops stay in one place, long ones take in more veins and the zones next to it."])
	page.mineLength:SetPoint("LEFT", page.mineSpeed, "RIGHT", 6, 0)
	page.where = P.Toggle(header, "", function(self) WhereMenu(self, page) end, L["Where"],
		L["Camps in the open world, or inside dungeons and raids."])
	page.where:SetPoint("LEFT", page.level, "RIGHT", 6, 0)
	page.elite = P.Toggle(header, L["Elite"], function() page:SetFilter("elite", not State().elite) end, L["Elite"],
		L["Elites count too, with three times the fight time. Most of them need a group."])
	page.elite:SetPoint("LEFT", page.where, "RIGHT", 6, 0)
	page.disenchant = P.Toggle(header, L["Disenchant value"], function() page:SetFilter("disenchant", not State().disenchant) end)
	page.disenchant:SetPoint("LEFT", page.elite, "RIGHT", 6, 0)
	page.paceToggle = P.Toggle(header, L["Your pace"], function() page:SetFilter("pace", not State().pace) end)
	page.paceToggle:SetPoint("LEFT", page.disenchant, "RIGHT", 6, 0)
	-- The pace line (a button for its tooltip), right of the prices.
	page.pace = CreateFrame("Button", nil, header)
	page.pace:SetPoint("TOPRIGHT", 0, -24)
	page.pace:SetSize(300, 14)
	page.pace.text = Kit.Text(page.pace, 11, "RIGHT", "secondary")
	page.pace.text:SetAllPoints()
	page.pace.text:SetWordWrap(false)
	page.prices = Kit.Text(header, 11, "LEFT", "secondary")
	page.prices:SetPoint("TOPLEFT", page.mobsView, "BOTTOMLEFT", 0, -6)
	page.prices:SetPoint("RIGHT", page.pace, "LEFT", -12, 0)
	page.prices:SetWordWrap(false)
	-- Virtual: a line is built when the layout reaches it, and filled (its
	-- summary, zone and Map button) only once it is on screen.
	page.flow = P.Flow(page, { virtual = true })
	page.flow:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
	page.flow:SetPoint("BOTTOMRIGHT")
	local fill = page.flow.Fill
	function page.flow.Fill(flow, top)
		fill(flow, top)
		page:FillVisible(top)
	end

	function page:InView(row, top)
		local flow = self.flow
		top = top or flow.bar:GetValue() or 0
		local height = flow.scroll:GetHeight() or 0
		return row.top ~= nil and row.top + ENTRY_HEIGHT >= top - VIEW_MARGIN and row.top <= top + height + VIEW_MARGIN
	end

	-- The lines on screen get painted and their summary.
	function page:FillVisible(top)
		if InCombatLockdown() then return end
		for _, widget in ipairs(self.flow.used) do
			if widget.pending and widget.entry and self:InView(widget, top) then
				if widget.flowKind == "goldEntry" then
					FillFull(widget, self.recomputing)
				elseif widget.flowKind == "goldFish" then
					if self.recomputing then
						PaintFish(widget, fishSummaries[widget.area] or nil)
					else
						widget.pending = false
						PaintFish(widget, FishSummary(widget.area))
						FillFishMap(widget)
					end
				elseif widget.flowKind == "goldMine" then
					LG.GoldMine.Paint(widget)
				end
			end
		end
	end

	function page:SetFilter(key, value)
		State()[key] = value
		self.restShown = REST_FIRST
		self:Compute("filter")
	end

	function page:SetView(view)
		if State().view == view then return end
		State().view = view
		self.result = nil
		self:Compute("filter")
	end

	function page:ShowMore()
		self.restShown = self.restShown + REST_MORE
		self:Draw(true)
	end

	-- The head: filter labels, the disenchant switch's words, the prices.
	function page:DrawHeader()
		local s = State()
		local level = PlayerLevel()
		local fish, mine = s.view == "fish", s.view == "mine"
		local mobs = not (fish or mine)
		self.mobsView:SetOn(mobs)
		self.fishView:SetOn(fish)
		self.mineView:SetOn(mine)
		self.level:SetShown(mobs)
		self.where:SetShown(mobs)
		self.elite:SetShown(mobs)
		self.paceToggle:SetShown(mobs)
		self.disenchant:SetShown(not mine)
		self.mineSpeed:SetShown(mine)
		self.mineLength:SetShown(mine)
		if mine then
			local opts = LG.GoldMine.Resolved()
			self.mineSpeed:SetLabel(LG.GoldMine.SpeedName(opts.speed), true)
			self.mineSpeed:SetOn(s.mineSpeed ~= nil)
			self.mineLength:SetLabel(LG.GoldMine.LengthName(opts.length), true)
			self.mineLength:SetOn(s.mineLength ~= nil)
		end
		self.disenchant:ClearAllPoints()
		self.disenchant:SetPoint("LEFT", fish and self.mineView or self.elite, "RIGHT", fish and 12 or 6, 0)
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
		local text = scan and (PriceText(scan) or L["Prices: vendor prices only"]) or ""
		if self.recomputing then text = text .. "  ·  " .. Hex(Kit.WARN) .. L["working it out again …"] .. "|r" end
		self.prices:SetText(text)
		self:DrawPace()
	end

	-- The pace switch and line (also after a saved Farming session).
	function page:DrawPace()
		local G = Gold()
		local s = State()
		if s.view == "mine" then
			local result = self.result and self.result.kind == "mine" and self.result or nil
			local has = G and G:HasData() and G:HasMine()
			self.pace.text:SetText(has and LG.GoldMine.SourcesText(result) or "")
			self.paceLineTip = has and LG.GoldMine.SourcesTip(result) or nil
			Kit.Tooltip(self.pace, L["Veins"], self.paceLineTip)
			return
		end
		if s.view == "fish" then
			local has = G and G:HasData()
			local pace = has and G:FishPace()
			self.pace.text:SetText(pace and CastsText(pace) or "")
			self.paceLineTip = pace and CastsTip(pace) or nil
			Kit.Tooltip(self.pace, L["Casts per hour"], self.paceLineTip)
			return
		end
		self.paceToggle:SetOn(s.pace)
		local has = G and G:HasData()
		local tip = L["Multiplies the model's pace (kills per hour while a mob is always there) by the factor from your Farming sessions. The respawn limit stays."]
		if has then
			local pace = G:Farmed().pace
			if not pace.applies then
				tip = tip .. "\n\n" .. Hex(Kit.WARN) .. (L["The factor applies from %d sessions with kills; %d so far, so the list uses the model."]):format(G.PACE_SESSIONS, pace.sessions) .. "|r"
			end
		end
		self.paceTip = tip
		Kit.Tooltip(self.paceToggle, L["Your pace"], tip)
		self.pace.text:SetText(has and PaceText() or "")
		self.paceLineTip = has and PaceTip() or nil
		Kit.Tooltip(self.pace, L["Pace"], self.paceLineTip)
	end

	-- A saved or deleted Farming session: the pace line and the notes of the
	-- lines on screen (sessions in their zone) again; nothing is ranked here
	-- (a new pace factor comes as "gold").
	function page:RepaintFarm()
		tipInfo = nil
		self:DrawPace()
		self:Repaint()
	end

	-- A saved Fishing session: the casts line again (a new casts per hour
	-- comes as "gold").
	function page:RepaintFish()
		fishTip = nil
		if State().view == "fish" then self:DrawPace() end
	end

	-- The lines on screen paint again from their summaries; a filled line off
	-- screen is filled again when it comes into view. npcs: only theirs, and
	-- their summaries are worked out again (new corpses in Mob and Loot Info).
	function page:Repaint(npcs)
		if npcs then
			for npc in pairs(npcs) do
				summaries[npc] = nil
				if tipInfo and tipInfo.npc == npc then tipInfo = nil end
			end
		end
		for _, widget in ipairs(self.flow.used) do
			if widget.flowKind == "goldEntry" and widget.entry and not widget.pending and (not npcs or npcs[widget.npc]) then
				if npcs or not self:InView(widget) then
					widget.pending = true
				else
					PaintEntry(widget, summaries[widget.npc] or nil)
				end
			elseif widget.flowKind == "goldFish" and widget.entry and not widget.pending and not npcs then
				if not self:InView(widget) then
					widget.pending = true
				else
					PaintFish(widget, fishSummaries[widget.area] or nil)
				end
			elseif widget.flowKind == "goldMine" and widget.entry and not widget.pending and not npcs then
				if not self:InView(widget) then
					widget.pending = true
				else
					LG.GoldMine.Paint(widget)
				end
			end
		end
		if npcs then self:FillVisible() end
	end

	-- Rank for the filters (now when known, else a chunk per frame).
	--   "filter"   a filter changed: the new list from the top
	--   "show"     the tab or Back: the same list keeps Show more and the
	--              scroll position; another list starts at the top
	--   "refresh"  new prices, data, level: the old list stays (with a note
	--              in the head) until the new one is there, then the same
	--              scroll position
	function page:Compute(mode)
		local G = Gold()
		self.combat = false
		if not (G and G:HasData()) then
			self.result, self.computing, self.recomputing = nil, false, false
			Forget()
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
		local old = self.result
		local view = State().view
		local fish, mine = view == "fish", view == "mine"
		if (fish and not G:HasFish()) or (mine and not (G:HasMine() and LG.Mining)) then
			self.result, self.computing, self.recomputing = nil, false, false
			Forget()
			self:Draw()
			return
		end
		-- The fishing skill as the head shows it now (a lure may have run out
		-- without a skill event): a change tells the bus, the list below uses it.
		if fish then G.FishSkillMaybeChanged() end
		local ask = (mine and function(fn) return LG.Mining:Rank(LG.GoldMine.Options(), fn, mode ~= "refresh") end)
			or (fish and function(fn) return G:RankFish(FishOptions(), fn) end)
			or function(fn) return G:Rank(Options(), fn) end
		ask(function(result)
			if self.token ~= token then return end
			done = true
			local same = result == self.result
			self.result, self.computing, self.recomputing = result, false, false
			if not same then
				Forget()
				if mode == "show" then self.restShown = REST_FIRST end
			end
			self:Draw(mode == "refresh" or (mode == "show" and same))
		end)
		if done then return end
		if mode == "refresh" and old and #old.entries > 0 and not self.computing then
			self.recomputing = true
			self:DrawHeader()
			return
		end
		if mode == "show" then self.restShown = REST_FIRST end
		self.result, self.computing, self.recomputing = nil, true, false
		Forget()
		self:Draw()
		self:Progress(token)
	end

	-- While ranking: the progress line, a few times a second.
	function page:Progress(token)
		C_Timer.After(PROGRESS_GAP, function()
			if self.token ~= token or not self.computing then return end
			if self.progress and self.progress.text then
				if State().view == "mine" then
					local _, done, total = LG.Mining:Status()
					self.progress.text:SetText(LG.GoldMine.ProgressText(done, total))
				else
					local _, done, total = Gold():Status()
					self.progress.text:SetText(self.ProgressText(done, total))
				end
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
		local view = State().view
		local fish, mine = view == "fish", view == "mine"
		local notes = mine and LG.GoldMine.Notes(self.result) or Notes()
		for _, note in ipairs(notes) do P.FlowText(flow, Hex(note[2]) .. note[1] .. "|r", 12, nil, 0, 6) end
		if fish then P.FlowText(flow, SkillText(), 12, "secondary", 0, 6) end
		if mine then P.FlowText(flow, LG.GoldMine.SkillText(), 12, "secondary", 0, 6) end
		if mine and not G:HasMine() then
			P.FlowText(flow, Hex(Kit.WARN) .. L["Mining needs EldoUI_LootData con-8 or newer (the veins). Update it and reload."] .. "|r", 12)
			flow:Finish()
			return
		end
		if fish and not G:HasFish() then
			P.FlowText(flow, Hex(Kit.WARN) .. L["Fishing needs EldoUI_LootData con-5 or newer (the fishing areas). Update it and reload."] .. "|r", 12)
			flow:Finish()
			return
		end
		if self.combat then
			P.FlowText(flow, L["Nothing is worked out in combat; the list follows after the fight."], 12, "secondary")
			flow:Finish()
			return
		end
		if self.computing then
			local _, done, total = (mine and LG.Mining or G):Status()
			local text = mine and LG.GoldMine.ProgressText(done, total) or self.ProgressText(done, total)
			self.progress = P.FlowText(flow, text, 12, "secondary")
			flow:Finish()
			LG:UpdatePageEmpty("gold")
			return
		end
		local result = self.result
		if mine then
			LG.GoldMine.Draw(self, result, keepScroll)
			return
		end
		if fish then
			self:DrawFish(result, keepScroll)
			return
		end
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
		self.restCount = #rest
		Group(rest, L["Other spots"], #groups.rest > #rest and (L["%d of %d"]):format(#rest, #groups.rest) or tostring(#rest))
		if #groups.rest > #rest then
			local more = math.min(REST_MORE, #groups.rest - #rest)
			flow:Defer(24, function()
				P.FlowLine(flow, E:TextHex("secondary") .. E:Plural(#groups.rest - #rest, "%d more spot further down", "%d more spots further down"):format(#groups.rest - #rest) .. "|r",
					nil, { L["Show more"], function() self:ShowMore() end, L["Show more"],
						E:Plural(more, "Shows %d more spot.", "Shows %d more spots."):format(more) })
			end)
		end
		flow:Defer(60, function()
			flow:Space(8)
			P.FlowText(flow, L["Groups instead of places: inside a group the order hangs on the assumptions (fight time, level effect). Hover over a line for the sums."], 11, "dim")
			P.FlowText(flow, L["Classic values; WoW: Forever may differ."], 11, "dim")
		end)
		flow:Finish(keepScroll)
		-- Finish may have moved the view up (a shorter list).
		self:FillVisible()
		LG:UpdatePageEmpty("gold")
	end

	-- The fishing list: the groups, every other area, then the areas under
	-- your skill (they do not rank).
	function page:DrawFish(result, keepScroll)
		local G = Gold()
		local flow = self.flow
		if result and result.noSkill then
			P.FlowText(flow, Hex(Kit.WARN) .. L["You have not learned Fishing: no area ranks."] .. "|r", 12)
			flow:Finish()
			LG:UpdatePageEmpty("gold")
			return
		end
		local entries = result and result.entries or {}
		local below = result and result.below or {}
		local nothing = result and result.nothing or {}
		local skill = result and result.skill or 0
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
					self.drawn[#self.drawn + 1] = PlaceFish(flow, entry, skill)
				end)
			end
		end
		if #entries == 0 then
			P.FlowText(flow, L["No fishing area where your skill catches anything."], 12, "secondary")
		end
		Group(groups.top, G:SourceText("top"), (L["up to %d %% below the best · %d"]):format(G.TOP * 100, #groups.top))
		Group(groups.good, G:SourceText("good"), (L["up to %d %% below the best · %d"]):format(G.GOOD * 100, #groups.good))
		Group(groups.rest, L["Other spots"], tostring(#groups.rest))
		Group(below, L["Below your skill"], (L["no catch below the skill an area needs · %d"]):format(#below))
		Group(nothing, L["Nothing to sell"], (L["you catch only quest fish here · %d"]):format(#nothing))
		flow:Defer(60, function()
			flow:Space(8)
			P.FlowText(flow, L["Fishing areas of the open world from the loot data, without fish schools. Groups instead of places: hover over a line for the sums."], 11, "dim")
			P.FlowText(flow, L["Classic values; WoW: Forever may differ."], 11, "dim")
		end)
		flow:Finish(keepScroll)
		self:FillVisible()
		LG:UpdatePageEmpty("gold")
	end

	-- New item data: the lines on screen paint again (names, icons) from
	-- their summaries; nothing is worked out again.
	function page:RepaintItems()
		self:Repaint()
	end
	return page
end

local function Show(page)
	page:Compute("show")
end

local function Hide()
	Forget()
end

local function Refresh(page, changed)
	local mine = State().view == "mine"
	if changed.gold or changed.data or changed.player or changed.settings or (mine and changed.mining) then
		page:Compute("refresh")
	elseif mine and changed.miningRoute then
		if not page.computing and not page.combat then page:Draw(true) end
	else
		if changed.farm then page:RepaintFarm() end
		if changed.fish then page:RepaintFish() end
		if changed.items or changed.itemnames then page:RepaintItems() end
		if changed.seen then
			local npcs = Gold().seen
			Gold().seen = {}
			page:Repaint(npcs)
		end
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
	if page and page.result and page.result.kind ~= "fish" and page.result.kind ~= "mine" and not page.computing and not page.combat
		and #page.result.entries == 0 then
		local s = State()
		local list = {}
		if s.scope ~= "all" then
			list[#list + 1] = { L["All levels"], function() page:SetFilter("scope", "all") end, L["Shows creatures of every level."] }
		end
		return L["No farming spot for these filters"],
			L["No creature here has a camp of at least 4 expected copies. Try all levels, the other place or elites."], LG.ICON, list
	end
end

-- After combat: what waited is worked out now.
LG:Listen("PLAYER_REGEN_ENABLED", "gold-page", function()
	local def = LG:GetPage("gold")
	local page = def and def.frame
	if page and page.combat and page:IsVisible() then page:Compute("refresh") end
end)

LG:RegisterPage("gold", {
	title = "Gold farming",
	desc = "Which creatures bring the most gold per hour now: drops at your own auction prices, camps and respawns.",
	order = 35,
	command = "gold",
	usage = Key("open Gold farming"),
	create = Create,
	show = Show,
	hide = Hide,
	refresh = Refresh,
	empty = Empty,
})
