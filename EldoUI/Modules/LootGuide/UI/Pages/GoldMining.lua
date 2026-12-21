-- EldoUI Loot Guide: the Mining view of the Gold farming page (the switch
-- Mobs | Fishing | Mining of UI/Pages/Gold.lua).
--
-- Head: the speed (on foot, the 60 % or the 100 % mount; by default by your
-- level) and the lap length (short, medium, long), kept per character in
-- LG:UI().gold, the prices, and right where the veins come from
-- (GatherMate2's mining database and your own finds; its tooltip says how
-- to import GatherMate2_Data).
--
-- List: the loops LG.Mining ranks (Mining.lua), in the groups "Top spots"
-- and "Good spots", then the rest. One line: the zones the loop crosses
-- (the most gold first), the lap time, the stops and the veins per lap,
-- about gold per hour, the veins of a lap and the notes (the respawn limits
-- the lap, the loop you follow). Buttons: Start (the Waypoints arrow points
-- at the nearest stop of the loop, then at the next one each time you
-- reach one; the loop is on the world map and the minimap) or Stop, and
-- Map (only shows the loop on the maps and opens the world map at its
-- zone). Hover: the sums. Above the list, while a loop is followed or
-- shown: which one, the next stop and Skip, Stop, Hide.
local _, E = ...
local LG = E.LootGuide
local Kit = LG.Kit
local P = LG.PageKit
local L = E.L
local GP = LG.GoldPage

local MV = {}
LG.GoldMine = MV

local ENTRY_HEIGHT = 42
local VEINS_SHOWN = 3      -- vein kinds in a line
local ZONES_SHOWN = 3      -- zone names in a line's title

local function Mining()
	return LG.Mining
end

local function Gold()
	return LG.Gold
end

local function Hex(color)
	return GP.Hex(color)
end

---------------------------------------------------------------------------
-- Options (LG:UI().gold, per character)
---------------------------------------------------------------------------
-- LG.Mining's options from the filters: speed and lap length when chosen
-- (else LG.Mining's defaults: the 60 % mount from level 40, a medium lap).
function MV.Options()
	local s = GP.State()
	local M = Mining()
	return { speed = M.SPEEDS[s.mineSpeed] and s.mineSpeed or nil, length = M.LENGTHS[s.mineLength] and s.mineLength or nil }
end

-- The options as LG.Mining fills them in (the defaults included).
function MV.Resolved()
	return Mining():Options(MV.Options())
end

local SPEED_NAMES = {
	foot = function() return L["On foot"] end,
	mount60 = function() return L["Mount (60 %)"] end,
	mount100 = function() return L["Mount (100 %)"] end,
}

function MV.SpeedName(speed)
	local name = SPEED_NAMES[speed]
	return name and name() or tostring(speed)
end

function MV.LengthName(length)
	local range = Mining().LENGTHS[length]
	if not range then return tostring(length) end
	return (L["Lap %d-%d min"]):format(range[1], range[2])
end

function MV.SpeedMenu(owner, page)
	local M = Mining()
	E.UIKit.ContextMenu(owner, function(_, root)
		for _, speed in ipairs(M.SPEED_ORDER) do
			root:CreateRadio(("%s (%s)"):format(MV.SpeedName(speed), (L["%s yards/s"]):format(GP.Decimal(M.SPEEDS[speed], 1))),
				function() return MV.Resolved().speed == speed end, function() page:SetFilter("mineSpeed", speed) end)
		end
	end, { at = "owner" })
end

function MV.LengthMenu(owner, page)
	local M = Mining()
	local names = {
		short = function() return L["Short lap"] end,
		medium = function() return L["Medium lap"] end,
		long = function() return L["Long lap"] end,
	}
	E.UIKit.ContextMenu(owner, function(_, root)
		for _, length in ipairs(M.LENGTH_ORDER) do
			local range = M.LENGTHS[length]
			root:CreateRadio(("%s (%s)"):format(names[length](), (L["%d-%d min of riding"]):format(range[1], range[2])),
				function() return MV.Resolved().length == length end, function() page:SetFilter("mineLength", length) end)
		end
	end, { at = "owner" })
end

---------------------------------------------------------------------------
-- Words
---------------------------------------------------------------------------
local zoneNames = {}
function MV.ZoneName(mapID)
	local name = zoneNames[mapID]
	if name then return name end
	local info = C_Map and C_Map.GetMapInfo and E.PlainCall(C_Map.GetMapInfo, mapID)
	name = type(info) == "table" and E.Plain(info.name) or nil
	if type(name) ~= "string" or name == "" then name = (L["Map %d"]):format(mapID or 0) end
	zoneNames[mapID] = name
	return name
end

-- "Winterspring  + Felwood": the loop's zones, the most gold first.
function MV.ZonesText(entry, limit)
	local names = {}
	limit = limit or ZONES_SHOWN
	for i, zone in ipairs(entry.zones or {}) do
		if i > limit then
			names[#names + 1] = (L["+%d more"]):format(#entry.zones - limit)
			break
		end
		names[#names + 1] = MV.ZoneName(zone)
	end
	if #names == 0 then return L["Mining route"] end
	local first = table.remove(names, 1)
	if #names == 0 then return first end
	return first .. "  " .. E:TextHex("secondary") .. "+ " .. table.concat(names, " + ") .. "|r"
end

-- "Your skill: 280" (with a bonus: the total and the bonus).
function MV.SkillText()
	local skill = Gold():MineSkill()
	if not skill then return L["Your skill: Mining not learned"] end
	if skill.bonus ~= 0 then
		return (L["Your skill: %d (bonus %s)"]):format(skill.total, ("%+d"):format(skill.bonus))
	end
	return (L["Your skill: %d"]):format(skill.total)
end

-- The head's line about the veins: how many GatherMate2 and you have.
function MV.SourcesText(result)
	local sources = result and result.sources or Mining():Sources()
	if not Mining().GatherMate() then
		return Hex(Kit.WARN) .. (L["Veins: GatherMate2 not loaded · %d of yours"]):format(sources.own or 0) .. "|r"
	end
	return (L["Veins: %d from GatherMate2 · %d of yours"]):format(sources.gatherMate or 0, sources.own or 0)
end

function MV.SourcesTip(result)
	local sources = result and result.sources or Mining():Sources()
	local lines = {
		L["The routes read the mining veins of GatherMate2: its own finds and what was imported into it. GatherMate2_Data brings the veins of every zone: /gathermate, Import, Mining, Merge. Your own ore finds (Gathering) count too. Nothing is written to GatherMate2."],
		(L["GatherMate2 keeps a point for each kind of vein found at a place; points within %d yards are one place, which holds one vein at a time."]):format(Mining().SPOT),
	}
	if not Mining().GatherMate() then
		lines[#lines + 1] = Hex(Kit.WARN) .. L["GatherMate2 is not loaded: only the veins you found yourself count."] .. "|r"
	end
	if result and result.sources then
		local s = result.sources
		local left = {}
		if (s.skill or 0) > 0 then left[#left + 1] = (L["%d above your skill"]):format(s.skill) end
		if (s.low or 0) > 0 then left[#left + 1] = (L["%d worth less than %d %% of your best vein"]):format(s.low, Mining().MIN_SHARE * 100) end
		if (s.duplicate or 0) > 0 then left[#left + 1] = (L["%d of yours already in GatherMate2"]):format(s.duplicate) end
		if (s.place or 0) > 0 then left[#left + 1] = (L["%d on maps without a place in the world"]):format(s.place) end
		if (s.dungeon or 0) > 0 then left[#left + 1] = (L["%d in dungeons and raids"]):format(s.dungeon) end
		lines[#lines + 1] = (L["In the routes: %d places."]):format(s.used or 0)
			.. (#left > 0 and ("\n" .. (L["Left out: %s"]):format(table.concat(left, ", "))) or "")
		if (s.rare or 0) > 0 then
			lines[#lines + 1] = (L["GatherMate2 keeps no Silver, Gold, Truesilver or Dark Iron next to the veins they share their places with; %d places get them back as classic-db has them around."]):format(s.rare)
		end
		if (s.used or 0) > (s.filled or 0) then
			lines[#lines + 1] = (L["%d of them have no classic-db places near: they hold a vein %d %% of the time, classic-db's mean."]):format(
				s.used - (s.filled or 0), math.floor(Mining().FillMean() * 100 + 0.5))
		end
	end
	return table.concat(lines, "\n\n")
end

-- The notes above the list: no scan, GatherMate2 missing or empty.
function MV.Notes(result)
	local G = Gold()
	local notes = {}
	if G:ScanState().state ~= "prices" then notes[#notes + 1] = { G:SourceText("noScan"), Kit.WARN } end
	local sources = result and result.sources
	if not Mining().GatherMate() then
		notes[#notes + 1] = { L["GatherMate2 is not loaded: the routes use only the veins you found yourself. Install GatherMate2 and import GatherMate2_Data (/gathermate, Import, Mining, Merge) for the veins of every zone."], Kit.WARN }
	elseif sources and (sources.gatherMate or 0) == 0 then
		notes[#notes + 1] = { L["GatherMate2 has no mining veins yet: import GatherMate2_Data (/gathermate, Import, Mining, Merge)."], Kit.WARN }
	end
	return notes
end

function MV.ProgressText(done, total)
	if type(total) == "number" and total > 0 then
		return (L["Planning the routes … zone %d of %d"]):format(math.min((done or 0) + 1, total), total)
	end
	return L["Planning the routes …"]
end

---------------------------------------------------------------------------
-- A line
---------------------------------------------------------------------------
local function Values(result)
	local G = Gold()
	return result and G:MineValues(result.options) or nil
end

-- The texts of a line: title (the zones), kill (lap, stops, veins), gph,
-- parts (the veins of a lap), notes.
function MV.Texts(entry)
	local M = Mining()
	local followed = M.Same(M:Active(), entry)
	local stops = #entry.stops + #(entry.pickups or {})
	local texts = {
		title = MV.ZonesText(entry),
		kill = (L["%s/lap · %d stops · %s veins"]):format(GP.Duration(entry.seconds), stops, GP.Decimal(entry.value, 1)),
		gph = (L["≈ %s/h"]):format(GP.PerHour(entry.rate)),
	}
	local bits, notes = {}, {}
	for i, vein in ipairs(entry.veins or {}) do
		if i > VEINS_SHOWN then break end
		bits[#bits + 1] = ("%s %s"):format(M.VeinName(vein.name), GP.Decimal(vein.count, 1))
	end
	if followed then
		notes[#notes + 1] = Kit.Hex(E:TokenColor("accent")) .. L["followed"] .. "|r"
	elseif M.Same(M:Shown(), entry) then
		notes[#notes + 1] = L["on the maps"]
	end
	if entry.short then notes[#notes + 1] = L["shorter lap"] end
	if entry.limit == "respawn" then notes[#notes + 1] = L["the respawn limits it"] end
	texts.parts = table.concat(bits, E:TextHex("secondary") .. "  ·  |r")
	texts.notes = table.concat(notes, "  ·  ")
	return texts
end

-- The tooltip: { { left, right, color } }.
function MV.TipLines(entry, result)
	local M = Mining()
	local G = Gold()
	local values = Values(result)
	local plan = result and result.plan or M.PlanOptions(MV.Resolved())
	local lines = {}
	local function Add(left, right, color) lines[#lines + 1] = { left = left, right = right, color = color } end
	Add((L["%s – how it is worked out"]):format(MV.ZonesText(entry, 6)), nil, "title")
	for _, vein in ipairs(entry.veins or {}) do
		local worth = values and values.veins[vein.name]
		local perNode = worth and worth.perNode or 0
		Add(("%s  %s × %s"):format(M.VeinName(vein.name), GP.Decimal(vein.count, 2), GP.Money(perNode)),
			GP.Money(vein.count * perNode))
	end
	Add((L["= %s per lap"]):format(GP.Money(entry.gold)))
	Add(" ")
	Add((L["Lap: %s riding + %s mining = %s"]):format(GP.Duration(entry.riding), GP.Duration(entry.mining),
		GP.Duration(entry.seconds)))
	Add((L["Ring %d yards through %d stops, %d side stops within %d yards; riding: the yards × %s at %s yards/s"]):format(
		math.floor(entry.length + 0.5), #entry.stops, #(entry.pickups or {}), M.CORRIDOR, GP.Decimal(M.PATH, 1),
		GP.Decimal(plan.speed, 1)), nil, "dim")
	if entry.short then
		Add(L["Shorter than the lap length you chose: the veins within reach make no longer loop, so it takes them all."], nil, "warn")
	end
	local hour = math.max(entry.seconds, M.RESPAWN)
	if entry.limit == "respawn" then
		Add((L["A vein is back %s after you mined it: a lap shorter than that brings the veins of one respawn."]):format(
			GP.Duration(M.RESPAWN)), nil, "warn")
	end
	Add((L["≈ %s per hour: per lap × 3600 / %s"]):format(GP.PerHour(entry.rate), GP.Duration(hour)))
	Add((L["≈ %s veins per hour"]):format(GP.Decimal(entry.veinsPerHour, 0)))
	if #(entry.zones or {}) > 1 and entry.gold > 0 then
		local parts = {}
		for _, zone in ipairs(entry.zones) do
			parts[#parts + 1] = ("%s %d %%"):format(MV.ZoneName(zone), math.floor((entry.zoneGold[zone] or 0) / entry.gold * 100 + 0.5))
		end
		Add((L["Zones by gold: %s"]):format(table.concat(parts, ", ")))
	end
	Add(" ")
	Add((L["A place here holds a vein %d %% of the time, as classic-db's pools fill the places around it; mining one takes %s and %s per open; a vein opens as often as the core lets it at skill %d."]):format(
		math.floor((entry.fill or M.LIVE) * 100 + 0.5), GP.Duration(M.MOUNT), GP.Duration(M.OPEN), result and result.skill or 0), nil, "dim")
	if result and result.liveSkill and result.skill and result.liveSkill ~= result.skill then
		Add((L["Planned for skill %d, the highest need of a vein at your %d: it plans again from the next one."]):format(
			result.skill, result.liveSkill), nil, "dim")
	end
	Add(L["One open is worth its ore, stone and gems at your prices. Heavy Thorium (WoW: Forever): the ore only."], nil, "dim")
	if values and values.noScan then Add(L["No auction scan yet: vendor prices."], nil, "warn") end
	local sources = result and result.sources
	if sources then
		Add((L["Veins: %d from GatherMate2 · %d of yours"]):format(sources.gatherMate or 0, sources.own or 0), nil, "dim")
	end
	Add(L["Classic values; WoW: Forever may differ."], nil, "dim")
	return lines
end

local function ShowTip(row)
	if not row.entry or InCombatLockdown() then return end
	GP.ShowLines(row, MV.TipLines(row.entry, row.result))
end

local function ShowOnMap(entry)
	local M = Mining()
	-- The loop followed: off with a preview of another, so the maps show it again.
	if M.Same(M:Active(), entry) then M:Preview(nil) else M:Preview(entry) end
	if entry.zone then LG:OpenWorldMapAt(entry.zone) end
end
MV.ShowOnMap = ShowOnMap

function MV.CreateEntry(child)
	local row = CreateFrame("Button", nil, child)
	row.hover = row:CreateTexture(nil, "HIGHLIGHT")
	row.hover:SetAllPoints()
	row.hover:SetColorTexture(1, 1, 1, E.tokens.hover.row)
	row.map = Kit.Button(row, L["Map"], 46, 18)
	row.map:SetPoint("TOPRIGHT", -2, -2)
	row.start = Kit.Button(row, L["Start"], 56, 18)
	row.start:SetPoint("RIGHT", row.map, "LEFT", -4, 0)
	row.gph = Kit.Text(row, 13, "RIGHT")
	row.gph:SetPoint("TOPRIGHT", row.start, "TOPLEFT", -8, -2)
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
	row:SetScript("OnEnter", ShowTip)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row.map:SetScript("OnClick", function() if row.entry then ShowOnMap(row.entry) end end)
	Kit.Tooltip(row.map, L["Map"], L["Shows the loop on the world map and the minimap and opens the world map at its zone. Start follows it."])
	row.start:SetScript("OnClick", function()
		local entry = row.entry
		if not entry then return end
		local M = Mining()
		if M.Same(M:Active(), entry) then M:Stop() else M:Start(entry) end
	end)
	return row
end

function MV.Paint(row)
	local entry = row.entry
	local texts = MV.Texts(entry)
	row.texts = texts
	row.title:SetText(texts.title)
	row.kill:SetText(texts.kill)
	row.gph:SetText(texts.gph)
	row.parts:SetText(texts.parts)
	row.notes:SetText(texts.notes)
	local followed = Mining().Same(Mining():Active(), entry)
	row.start:SetText(followed and L["Stop"] or L["Start"])
	Kit.Tooltip(row.start, followed and L["Stop"] or L["Start"], followed and L["Ends the route: the arrow and the loop on the maps go."]
		or L["Follows the loop: the Waypoints arrow points at its nearest stop, then at the next one each time you reach one (within 25 yards); the loop is on the world map and the minimap."])
	row.pending = false
end

function MV.Place(flow, entry, result)
	local row = flow:Take("goldMine", MV.CreateEntry)
	row.top = flow.y
	flow:Place(row, ENTRY_HEIGHT, 0, 2)
	row.entry, row.result, row.pending, row.texts = entry, result, true, nil
	return row
end

---------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------
-- The loop followed or shown, above the list: which one, the next stop,
-- Skip, Stop or Hide.
local function DrawActive(flow)
	local M = Mining()
	local entry, index = M:Active()
	local shown = M:Shown()
	if entry then
		P.FlowLine(flow, (L["Following: %s · stop %d of %d"]):format(MV.ZonesText(entry), index, #entry.stops), nil,
			{ L["Stop"], function() M:Stop() end, L["Stop"], L["Ends the route: the arrow and the loop on the maps go."] })
		P.FlowLine(flow, E:TextHex("secondary") .. M.StopTitle(entry, index) .. "|r", nil,
			{ L["Skip"], function() M:Skip(1) end, L["Skip"], L["The arrow points at the stop after this one."] })
		local W = E.Waypoints
		if not (W and W.active) then
			P.FlowText(flow, Hex(Kit.WARN) .. L["The Waypoints module is off: no arrow; the loop is on the maps."] .. "|r", 11, nil, 0, 4)
		end
		if shown and shown ~= entry then
			P.FlowLine(flow, (L["On the maps: %s"]):format(MV.ZonesText(shown)), nil,
				{ L["Hide"], function() M:Preview(nil) end, L["Hide"], L["Takes the loop off the maps."] })
		end
	elseif shown then
		P.FlowLine(flow, (L["On the maps: %s"]):format(MV.ZonesText(shown)), nil,
			{ L["Hide"], function() M:Preview(nil) end, L["Hide"], L["Takes the loop off the maps."] })
	end
end

function MV.Draw(page, result, keepScroll)
	local G = Gold()
	local flow = page.flow
	if result and (result.noSkill or result.failed) then
		DrawActive(flow)
		P.FlowText(flow, Hex(Kit.WARN) .. (result.failed
			and L["The routes could not be planned: the error is in the error display. It tries again when the page shows next."]
			or L["You have not learned Mining: no route ranks."]) .. "|r", 12)
		flow:Finish()
		LG:UpdatePageEmpty("gold")
		return
	end
	DrawActive(flow)
	local entries = result and result.entries or {}
	local groups = { top = {}, good = {}, rest = {} }
	for _, entry in ipairs(entries) do
		local list = groups[entry.group or "rest"]
		list[#list + 1] = entry
	end
	page.groups = groups
	local function Group(list, caption, note)
		if #list == 0 then return end
		flow:Defer(30, function() P.FlowCaption(flow, caption, note) end)
		for _, entry in ipairs(list) do
			flow:Defer(ENTRY_HEIGHT + 2, function()
				page.drawn[#page.drawn + 1] = MV.Place(flow, entry, result)
			end)
		end
	end
	if #entries == 0 then
		P.FlowText(flow, L["No route: too few veins you can mine that are worth it. More veins come with GatherMate2_Data or as you mine."], 12, "secondary")
	end
	Group(groups.top, G:SourceText("top"), (L["up to %d %% below the best · %d"]):format(G.TOP * 100, #groups.top))
	Group(groups.good, G:SourceText("good"), (L["up to %d %% below the best · %d"]):format(G.GOOD * 100, #groups.good))
	Group(groups.rest, L["Other spots"], tostring(#groups.rest))
	flow:Defer(60, function()
		flow:Space(8)
		P.FlowText(flow, (L["Loops through the veins of GatherMate2 and your own finds, by gold per hour at your prices; a loop may cross into the next zone. A vein is back %s after you mined it; a place holds one as often as classic-db's pools fill the places around it. Hover over a line for the sums."]):format(
			GP.Duration(Mining().RESPAWN)), 11, "dim")
		P.FlowText(flow, L["Classic values; WoW: Forever may differ."], 11, "dim")
	end)
	flow:Finish(keepScroll)
	page:FillVisible()
	LG:UpdatePageEmpty("gold")
end
