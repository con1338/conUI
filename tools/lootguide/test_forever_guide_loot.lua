-- Offline test for the loot community guides list for WoW: Forever's own
-- dungeons (EldoUI/Data/ForeverDungeonLoot.lua) and where the Loot Guide
-- shows it. Run from the repository root:
--   lua5.1 tools/lootguide/test_forever_guide_loot.lua
-- Asked for on 14.12.2026: the Journal showed no loot for Alcaz Prison
-- ("Gefängnis von Alcaz") and the other eight Forever dungeons until you had
-- run them, because the loot data is Classic only.
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) with
-- EldoUI_LootData in German (the user's client). Checked:
--   * the data: all nine dungeons of LG.FOREVER, by their map; every boss an
--     encounter of Data/ForeverDungeons.lua; item IDs positive whole numbers,
--     none twice for a boss; every item names known sites; no chance anywhere
--   * LG:ForeverLoot gives each boss the guides' rows (itemID, guide
--     letters, no chance), in the client's boss order
--   * the Journal: guide rows say "unconfirmed" and name the sites; an item
--     you saw drop keeps "seen x/y" on the guide's row (one row, confirmed),
--     your other characters' count shows on that row too, and a drop the
--     guides do not list still gets its own row
--   * the dungeon map's boss panel: the same rows as the Journal; a Classic
--     boss keeps the data's order (most likely first) while chances are hidden
--   * LG:ForeverItemSources and the tooltip: the boss and dungeon, "per
--     guides, unconfirmed" and never a chance, after the Classic data's
--     drops; with seen counts off only the guides' rows. Only what you saw
--     makes the Loot Guide "know" an item (Mob and Loot Info's own drops
--     step aside), never a guide row
--   * the item page names the boss and opens it in the Journal; the instance
--     says its loot is from the guides; the Wishlist groups a guide item
--     under its dungeon
--   * no Classic loot carried over: no guide item drops in EldoUI_LootData
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/lootguide/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end
local function Is(got, want, what)
	Check(got == want, ("%s (got %s, want %s)"):format(what, tostring(got), tostring(want)))
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "deDE"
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

local function Find(texts, needle)
	for _, text in ipairs(texts) do
		if type(text) == "string" and text:find(needle, 1, true) then return text end
	end
end

---------------------------------------------------------------------------
-- 1. The data
---------------------------------------------------------------------------
local DATA = E.ForeverDungeonLoot
Check(type(DATA) == "table" and type(DATA.dungeons) == "table" and type(DATA.sources) == "table", "ForeverDungeonLoot.lua is loaded")
local sources = DATA.sources
for letter, source in pairs(sources) do
	Check(type(letter) == "string" and #letter == 1, "a source's key is one letter: " .. tostring(letter))
	Check(type(source.site) == "string" and source.site ~= "", letter .. ": the site's name")
	Check(type(source.url) == "string" and source.url:find("^https://") and source.url:find("%s", 1, true), letter .. ": the URL with %s")
	Check(type(source.retrieved) == "string" and source.retrieved:find("^%d%d%d%d%-%d%d%-%d%d$"), letter .. ": the day it was read")
	Check(not (source.url:lower():find("wowhead", 1, true) or source.site:lower():find("wowhead", 1, true)), letter .. ": never Wowhead")
end

local foreverByMap = {}
for _, def in ipairs(LG.FOREVER) do foreverByMap[def.map] = def end
local dungeons, total = 0, 0
for map, dungeon in pairs(DATA.dungeons) do
	dungeons = dungeons + 1
	local def = foreverByMap[map]
	Check(def ~= nil, "map " .. tostring(map) .. " is a dungeon of LG.FOREVER")
	local roster = E.ForeverDungeons and E.ForeverDungeons[map]
	Check(roster ~= nil, "map " .. tostring(map) .. " has the client's boss list")
	local encounters = {}
	for _, row in ipairs(roster and roster.bosses or {}) do encounters[row.id] = true end
	for letter, slug in pairs(dungeon.pages or {}) do
		Check(sources[letter] ~= nil and type(slug) == "string" and slug:find("^[%w%-]+$"), map .. ": the page on " .. tostring(letter))
	end
	for encounter, items in pairs(dungeon.bosses) do
		Check(encounters[encounter], ("map %d: encounter %s is in Data/ForeverDungeons.lua"):format(map, tostring(encounter)))
		Check(#items > 0, ("map %d, encounter %d: has items"):format(map, encounter))
		local seen = {}
		for _, item in ipairs(items) do
			local id, letters = item[1], item[2]
			Check(type(id) == "number" and id > 0 and id % 1 == 0, ("encounter %d: item %s is a positive whole number"):format(encounter, tostring(id)))
			Check(not seen[id], ("encounter %d: item %s only once"):format(encounter, tostring(id)))
			seen[id] = true
			Check(item.chance == nil and item[3] == nil, ("encounter %d, item %d: no chance"):format(encounter, id))
			Check(type(letters) == "string" and letters ~= "", ("encounter %d, item %d: names its sites"):format(encounter, id))
			for letter in tostring(letters):gmatch(".") do
				Check(sources[letter] ~= nil, ("encounter %d, item %d: site %s is known"):format(encounter, id, letter))
				Check(dungeon.pages and dungeon.pages[letter], ("encounter %d, item %d: site %s has the dungeon's page"):format(encounter, id, letter))
			end
			total = total + 1
		end
	end
end
Is(dungeons, 9, "all nine Forever dungeons have guide loot")
for _, def in ipairs(LG.FOREVER) do
	Check(DATA.dungeons[def.map] ~= nil, def.key .. " has guide loot")
	Check(LG:ForeverGuideCount(def.key) > 0, def.key .. ": LG:ForeverGuideCount")
end
Is(total, 197, "boss rows in all")
-- No Classic loot a site carried over: no guide item is a Classic drop.
local classic = 0
for _, dungeon in pairs(DATA.dungeons) do
	for _, items in pairs(dungeon.bosses) do
		for _, item in ipairs(items) do
			for _, source in ipairs(LG:ItemSources(item[1]) or {}) do
				if source.kind == "npc" or source.kind == "object" then
					classic = classic + 1
					print("a Classic drop: " .. item[1])
				end
			end
		end
	end
end
Is(classic, 0, "no guide item drops in the Classic loot data")
Check(#(LG:ItemSources(6641) or {}) > 0, "the check sees a Classic drop (Haunting Blade, Deathsworn Captain)")
Check(not LG:HasForeverGuideSource(6641) and not LG:HasForeverGuideSource(6642), "Haunting Blade and Phantom Armor are not guide loot")
Is(LG:ForeverGuideCount("forever:alcaz"), 19, "Alcaz Prison: 19 items")
Is(LG:ForeverGuideCount("deadmines"), 0, "a Classic dungeon: none")
Is(LG:ForeverGuideSites("mwt"), "Method, wowtbc.gg, timesaver.gg", "the sites by their letters")
Is(LG:ForeverGuideSites("w"), "wowtbc.gg", "one site")

---------------------------------------------------------------------------
-- 2. LG:ForeverLoot: the guides' rows on the client's bosses
---------------------------------------------------------------------------
local WREX, CAZASS, KATERINA, QUESTIONER, BLAZEROAR = 3403, 3410, 3418, 3415, 3409
local WILLCRUSHER, GRIPS, PINKY, KEYRING = 276732, 276733, 276734, 263992
local loot = LG:InstanceLoot("forever:alcaz")
Check(loot.roster == true, "Alcaz Prison: the client's boss list")
Is(#loot.bosses, 5, "Alcaz Prison: five bosses")
local order = {}
for _, boss in ipairs(loot.bosses) do order[#order + 1] = boss.encounter end
Is(table.concat(order, ","), table.concat({ WREX, CAZASS, KATERINA, QUESTIONER, BLAZEROAR }, ","), "in the client's order")
local wrex = loot.bosses[1]
Is(#wrex.loot, 4, "Overseer Wrex: four guide rows")
local byItem = {}
for _, drop in ipairs(wrex.loot) do
	byItem[drop.itemID] = drop
	Check(drop.chance == nil, "a guide row has no chance: " .. drop.itemID)
	Check(type(drop.guide) == "string" and drop.guide ~= "", "a guide row names its sites: " .. drop.itemID)
end
Is(byItem[WILLCRUSHER] and byItem[WILLCRUSHER].guide, "mwt", "Alcaz Willcrusher: all three sites")
Is(byItem[KEYRING] and byItem[KEYRING].guide, "m", "Overseer's Keyring: one site")
Check(wrex.learned == false and wrex.kills == 0, "not killed yet")
local captain
for _, boss in ipairs(LG:InstanceLoot("forever:lordaeron").bosses) do
	if boss.encounter == 3408 then captain = boss end
end
Check(captain and #captain.loot == 0, "Lordaeron Captain: no guide loot (the one site's Classic items stay out)")
local wraith
for _, boss in ipairs(LG:InstanceLoot("forever:dalaran").bosses) do
	if boss.encounter == 3312 then wraith = boss end
end
Check(wraith and #wraith.loot == 0, "Mana Wraith: no guide lists it, no rows")
Is((LG:Confidence("forever:alcaz")), "guide", "Alcaz Prison: loot from the guides")
Is(select(2, LG:Confidence("forever:alcaz")), "Beute laut Guides, unbestätigt", "the label in German")
Is((LG:Confidence("deadmines")), "classic", "a Classic dungeon stays Classic")

---------------------------------------------------------------------------
-- 3. The Journal: guide rows, and what your characters saw on them
---------------------------------------------------------------------------
-- Another character saw Grips of Control and the Keyring once; this one
-- killed Wrex twice and saw the Willcrusher, the Keyring and an item no
-- guide lists once each.
local UNLISTED = 299999
EldoUIDB.lootGuide["Twink - Realm"] = { forever = { ["forever:alcaz"] = {
	bosses = { [WREX] = { name = "Aufseher Wrex", order = 1, kills = 1 } },
	loot = { [WREX] = { [GRIPS] = 1, [KEYRING] = 1 } } } } }
local char = LG:Char()
char.forever = { ["forever:alcaz"] = {
	bosses = { [WREX] = { name = "Aufseher Wrex", order = 1, kills = 2 } },
	loot = { [WREX] = { [WILLCRUSHER] = 1, [KEYRING] = 1, [UNLISTED] = 1 } } } }

local journal = LG:GetPage("journal")
local page = journal.create(UIParent)
local shownRows
local setData = page.loot.list.SetData
page.loot.list.SetData = function(self, rows, ...) shownRows = rows return setData(self, rows, ...) end
local ok, err = pcall(journal.show, page, { key = "forever:alcaz", encounter = WREX })
Check(ok, "the Journal opens Overseer Wrex: " .. tostring(err))
Is(LG:UI().journal.boss, 1, "{ key, encounter } selects the boss")
local rows = {}
for _, row in ipairs(shownRows or {}) do
	if row.itemID then rows[row.itemID] = row end
end
local function Count(itemID)
	local n = 0
	for _, row in ipairs(shownRows or {}) do if row.itemID == itemID then n = n + 1 end end
	return n
end
Is(Count(WILLCRUSHER), 1, "Willcrusher: one row, the guide's and yours")
Is(rows[WILLCRUSHER] and rows[WILLCRUSHER].seen, "gesehen 1/2", "Willcrusher: your count stays on the guide row")
Check(rows[WILLCRUSHER] and rows[WILLCRUSHER].badge:find("Forever", 1, true), "Willcrusher: seen, so tagged Forever")
Check(rows[WILLCRUSHER] and not rows[WILLCRUSHER].badge:find("unbestätigt", 1, true), "Willcrusher: no longer unconfirmed")
Is(rows[WILLCRUSHER] and rows[WILLCRUSHER].sub, "Laut Guides, von Euch gesehen", "Willcrusher: the line under it")
Check(rows[WILLCRUSHER] and rows[WILLCRUSHER].chance == nil, "Willcrusher: no chance")
Is(Count(GRIPS), 1, "Grips: one row")
Is(rows[GRIPS] and rows[GRIPS].sub, "Laut Guides  ·  1-mal auf 1 anderem Charakter gesehen", "Grips: your other character's count on the guide row")
Check(rows[GRIPS] and rows[GRIPS].sub:find("^Laut Guides"), "Grips: still says it is from the guides")
Check(rows[GRIPS] and rows[GRIPS].badge:find("Forever", 1, true), "Grips: seen by your other character, so confirmed")
Check(rows[GRIPS] and rows[GRIPS].seen == nil, "Grips: no count of yours")
Check(rows[PINKY] and rows[PINKY].badge:find("unbestätigt", 1, true), "Pinky Ring: unconfirmed")
Is(rows[PINKY] and rows[PINKY].sub, "Laut Guides, unbestätigt: Method, wowtbc.gg, timesaver.gg", "Pinky Ring: the sites")
Check(rows[PINKY] and rows[PINKY].chance == nil and rows[PINKY].seen == nil, "Pinky Ring: no chance, no count")
-- Seen by you and by your other character: one row with both.
Is(Count(KEYRING), 1, "Keyring: one row")
Is(rows[KEYRING] and rows[KEYRING].seen, "gesehen 1/2", "Keyring: your count on the guide row")
Is(rows[KEYRING] and rows[KEYRING].sub, "Laut Guides  ·  1-mal auf 1 anderem Charakter gesehen", "Keyring: your other character's count too")
Check(rows[KEYRING] and rows[KEYRING].badge:find("Forever", 1, true) and not rows[KEYRING].badge:find("unbestätigt", 1, true), "Keyring: confirmed")
Check(rows[KEYRING] and rows[KEYRING].chance == nil and rows[KEYRING].guide == "m", "Keyring: no chance, still the guide's row")
Is(Count(UNLISTED), 1, "a drop the guides do not list: its own row")
Is(rows[UNLISTED] and rows[UNLISTED].seen, "gesehen 1/2", "the unlisted drop: your count")
Is(#(shownRows or {}), 5, "four guide rows and the unlisted drop")
-- Another boss: only the guides.
ok, err = pcall(journal.show, page, { key = "forever:alcaz", encounter = BLAZEROAR })
Check(ok, "the Journal opens Blazeroar: " .. tostring(err))
Is(LG:UI().journal.boss, 5, "Blazeroar is the fifth boss")
Is(#(shownRows or {}), 4, "Blazeroar: four guide rows")
for _, row in ipairs(shownRows or {}) do
	Check(row.badge and row.badge:find("unbestätigt", 1, true) and row.chance == nil, "Blazeroar: unconfirmed, no chance: " .. tostring(row.itemID))
	if row.itemID == 276890 then Is(row.sub, "Laut Guides, unbestätigt: Method", "Zarla's Journal: one site") end
end

---------------------------------------------------------------------------
-- 3b. The dungeon map's boss panel: the Journal's rows
---------------------------------------------------------------------------
local P = LG.PageKit
local function SidePanel(key, index)
	local items, texts = {}, {}
	local flowItem, flowText = P.FlowItem, P.FlowText
	P.FlowItem = function(flow, data, ...) items[#items + 1] = data return flowItem(flow, data, ...) end
	P.FlowText = function(flow, text, ...) texts[#texts + 1] = text return flowText(flow, text, ...) end
	local fine, problem = pcall(LG.OpenDungeonMap, LG, key, index)
	P.FlowItem, P.FlowText = flowItem, flowText
	Check(fine, "the dungeon map opens " .. key .. ": " .. tostring(problem))
	local window = LG:DungeonMapWindow()
	Check(window and window.side:IsShown(), key .. ": the boss panel shows")
	if window then window:Hide() end
	local byID = {}
	for _, data in ipairs(items) do byID[data.itemID] = data end
	return items, byID, texts
end
local items, mapRows = SidePanel("forever:alcaz", 1)
Is(#items, 5, "dungeon map, Overseer Wrex: four guide rows and the unlisted drop")
Check(mapRows[PINKY] and mapRows[PINKY].badge and mapRows[PINKY].badge:find("unbestätigt", 1, true), "dungeon map, Pinky Ring: unconfirmed")
Is(mapRows[PINKY] and mapRows[PINKY].sub, "Laut Guides, unbestätigt: Method, wowtbc.gg, timesaver.gg", "dungeon map, Pinky Ring: the sites")
Check(mapRows[PINKY] and mapRows[PINKY].chance == nil and mapRows[PINKY].seen == nil, "dungeon map, Pinky Ring: no chance, no count")
Is(mapRows[WILLCRUSHER] and mapRows[WILLCRUSHER].seen, "gesehen 1/2", "dungeon map, Willcrusher: your count confirms the row")
Check(mapRows[WILLCRUSHER] and mapRows[WILLCRUSHER].badge:find("Forever", 1, true) and not mapRows[WILLCRUSHER].badge:find("unbestätigt", 1, true),
	"dungeon map, Willcrusher: confirmed")
Is(mapRows[WILLCRUSHER] and mapRows[WILLCRUSHER].sub, "Laut Guides, von Euch gesehen", "dungeon map, Willcrusher: the line under it")
Is(mapRows[GRIPS] and mapRows[GRIPS].sub, "Laut Guides  ·  1-mal auf 1 anderem Charakter gesehen", "dungeon map, Grips: your other character's count")
Is(mapRows[KEYRING] and mapRows[KEYRING].seen, "gesehen 1/2", "dungeon map, Keyring: your count")
Is(mapRows[UNLISTED] and mapRows[UNLISTED].seen, "gesehen 1/2", "dungeon map, the unlisted drop: its own row")
items = SidePanel("forever:alcaz", 5)
Is(#items, 4, "dungeon map, Blazeroar: four guide rows")
for _, data in ipairs(items) do
	Check(data.badge and data.badge:find("unbestätigt", 1, true) and data.chance == nil, "dungeon map, Blazeroar: unconfirmed, no chance: " .. tostring(data.itemID))
end
local mapTexts
local wraithIndex
for index, boss in ipairs(LG:InstanceLoot("forever:dalaran").bosses) do
	if boss.encounter == 3312 then wraithIndex = index end
end
items, _, mapTexts = SidePanel("forever:dalaran", wraithIndex)
Is(#items, 0, "dungeon map, Mana Wraith: no rows")
Check(Find(mapTexts, "Qualität") ~= nil, "dungeon map, Mana Wraith: the empty line: " .. tostring(mapTexts[1]))
-- A Classic boss keeps the data's order (most likely first) while Drop
-- chances hides the chance, as before the panel used the Journal's rows.
local vanIndex, vanChance
for index, boss in ipairs(LG:InstanceLoot("deadmines").bosses) do
	if boss.npc == 639 then
		vanIndex, vanChance = index, {}
		for _, drop in ipairs(boss.loot) do vanChance[drop.itemID] = drop.chance end
	end
end
Check(vanIndex ~= nil, "dungeon map: Edwin VanCleef in the Deadmines")
local savedRates = LG.db.dropRates
for _, mode in ipairs({ "both", "off" }) do
	LG.db.dropRates = mode
	items = SidePanel("deadmines", vanIndex or 1)
	Check(#items > 1, "dungeon map, VanCleef (" .. mode .. "): rows")
	for index = 2, #items do
		local before, after = vanChance and vanChance[items[index - 1].itemID], vanChance and vanChance[items[index].itemID]
		Check(before and after and P.IsUpgrade(items[index - 1].itemID) == P.IsUpgrade(items[index].itemID)
			and before >= after, ("dungeon map, VanCleef (%s): row %d by the data's chance"):format(mode, index))
	end
end
LG.db.dropRates = savedRates

---------------------------------------------------------------------------
-- 4. Item sources and the tooltip
---------------------------------------------------------------------------
local list = LG:ForeverItemSources(PINKY)
Check(list and #list == 1, "Pinky Ring: one Forever source")
local entry = list and list[1]
Check(entry and entry.kind == "guide" and entry.dungeon.key == "forever:alcaz" and entry.encounter == WREX, "Pinky Ring: a guide row of Overseer Wrex")
Is(entry and entry.name, "Aufseher Wrex", "the boss's name as your characters saw it")
Check(entry and entry.chance == nil and entry.count == 0, "no chance, no count")
list = LG:ForeverItemSources(WILLCRUSHER)
Check(list and #list == 1 and list[1].kind == "observed" and list[1].count == 1 and list[1].guide == "mwt", "Willcrusher: seen and listed, one row")
list = LG:ForeverItemSources(WILLCRUSHER, true)
Check(list and #list == 1 and list[1].kind == "guide", "Willcrusher with seen counts off: the guides' row")
Is(LG:ForeverItemSources(UNLISTED, true), nil, "an item only seen: nothing with seen counts off")
list = LG:ForeverItemSources(276735) -- Tidesong Wand
Is(list and list[1] and list[1].name, "Tidemistress Ca'zass", "a boss nobody saw: the client's name")
Check(LG:HasForeverGuideSource(PINKY) and LG:HasForeverItemSource(PINKY), "Pinky Ring has a Forever source")
Check(not LG:HasForeverGuideSource(UNLISTED) and LG:HasForeverItemSource(UNLISTED), "the unlisted drop: seen only")
Check(not LG:HasForeverItemSource(2589), "Linen Cloth: none")

-- The client names the instance by its map (the offline game says
-- "Elwynn Forest" for every map).
local realZoneText = GetRealZoneText
GetRealZoneText = function(map) if map == 2994 then return "Gefängnis von Alcaz" end return realZoneText(map) end
local section = LG.TooltipSections and LG.TooltipSections.source
Check(type(section) == "function", "the source section is there")
local function Tip(itemID)
	LG:ClearTooltipCache()
	local out = {}
	local tooltip = { GetName = function() return "GameTooltip" end }
	section(tooltip, nil, itemID, function(left, right) out[#out + 1] = { left = left or "", right = right or "" } end, { shift = true })
	return out
end
for _, mode in ipairs({ "both", "seen", "classic", "off" }) do
	LG.db.dropRates = mode
	local tip = Tip(PINKY)
	Check(#tip == 1 and tip[1].left:find("Aufseher Wrex", 1, true) and tip[1].left:find("Gefängnis von Alcaz", 1, true),
		mode .. ": the tooltip names the boss and the dungeon: " .. tostring(tip[1] and tip[1].left))
	Check(tip[1] and tip[1].right:find("laut Guides, unbestätigt", 1, true) and not tip[1].right:find("%", 1, true),
		mode .. ": unconfirmed, no chance: " .. tostring(tip[1] and tip[1].right))
	-- Only what you saw makes the Loot Guide "know" an item, so Mob and
	-- Loot Info's own drops (what you looted; MobInfo asks E:LootGuideKnows)
	-- still show beside a guide row. The offline game has the Blizzard
	-- tooltip switch off, so the source lines count as shown here.
	local sectionShown = E.TooltipSectionShown
	E.TooltipSectionShown = function() return true end
	Check(not LG:ShowsForeverItemSource(PINKY) and not LG:KnowsItem(PINKY) and not E:LootGuideKnows(PINKY),
		mode .. ": a guide row does not hide Mob and Loot Info's drops")
	local seenOn = mode == "both" or mode == "seen"
	Is(LG:KnowsItem(WILLCRUSHER), seenOn, mode .. ": the Willcrusher you saw: known with seen counts on")
	Is(E:LootGuideKnows(WILLCRUSHER), seenOn, mode .. ": E:LootGuideKnows the same")
	E.TooltipSectionShown = sectionShown
end
LG.db.dropRates = "both"
local tip = Tip(WILLCRUSHER)
Check(tip[1] and tip[1].right:find("1 von Euch gesehen", 1, true), "Willcrusher: seen by you: " .. tostring(tip[1] and tip[1].right))
LG.db.dropRates = "classic"
tip = Tip(WILLCRUSHER)
Check(tip[1] and tip[1].right:find("laut Guides", 1, true), "Willcrusher with seen counts off: the guides' row")
Check(not LG:ShowsForeverItemSource(UNLISTED), "seen counts off: the unlisted drop shows no source")
LG.db.dropRates = "both"

-- A guide row comes after the Classic data's drops: a guide that also
-- lists a Classic item (only for this check) does not push its 60 % line
-- into the Shift lines.
local guideData = E.ForeverDungeonLoot
local lordaeron = {}
for field, value in pairs(guideData.dungeons[2999]) do lordaeron[field] = value end
lordaeron.bosses = setmetatable({ [3408] = { { 6641, "w" } } }, { __index = guideData.dungeons[2999].bosses })
E.ForeverDungeonLoot = { sources = guideData.sources, dungeons = setmetatable({ [2999] = lordaeron }, { __index = guideData.dungeons }) }
Check(LG:HasForeverGuideSource(6641), "the test row is read")
tip = Tip(6641)
Check(#tip >= 2, "Haunting Blade: the Classic drop and the guide row")
Check(tip[1] and tip[1].right:find("60", 1, true) and not tip[1].right:find("Guides", 1, true), "Haunting Blade: the Classic 60 % first: " .. tostring(tip[1] and tip[1].right))
Check(tip[#tip] and tip[#tip].right:find("laut Guides, unbestätigt", 1, true), "Haunting Blade: the guide row last: " .. tostring(tip[#tip] and tip[#tip].right))
LG:ClearTooltipCache()
local plain = {}
section({ GetName = function() return "GameTooltip" end }, nil, 6641, function(left, right) plain[#plain + 1] = { left = left or "", right = right or "" } end, { shift = false })
Check(#plain == 1 and plain[1].right:find("60", 1, true), "Haunting Blade without Shift: the Classic line: " .. tostring(plain[1] and plain[1].right))
E.ForeverDungeonLoot = guideData
Check(not LG:HasForeverGuideSource(6641), "the data is back")

---------------------------------------------------------------------------
-- 5. The item page, the route and the Wishlist
---------------------------------------------------------------------------
local itemDef = LG:GetPage("item")
local itemPage = itemDef.create(UIParent)
local pill
local setLabel = itemPage.pill.SetLabel
itemPage.pill.SetLabel = function(self, label, ...) pill = label return setLabel(self, label, ...) end
local opened
local tips = {}
-- The lines a FlowLine's tooltip adds (TipText), without the click hint.
local function TipLines(fn)
	local lines = {}
	local tipText, hint = E.UIKit.TipText, LG.Kit.TooltipHint
	E.UIKit.TipText = function(_, text) lines[#lines + 1] = text end
	LG.Kit.TooltipHint = function() end
	if type(fn) == "function" then pcall(fn, GameTooltip) end
	E.UIKit.TipText, LG.Kit.TooltipHint = tipText, hint
	return lines
end
local function Draw(itemID)
	local texts, clicks = {}, {}
	local flowText, flowLine, flowCaption = P.FlowText, P.FlowLine, P.FlowCaption
	P.FlowText = function(flow, text, ...) texts[#texts + 1] = text return flowText(flow, text, ...) end
	P.FlowLine = function(flow, text, onClick, ...)
		texts[#texts + 1] = text
		clicks[text], tips[text] = onClick, select(3, ...)
		return flowLine(flow, text, onClick, ...)
	end
	P.FlowCaption = function(flow, text, ...) texts[#texts + 1] = text return flowCaption(flow, text, ...) end
	local fine, problem = pcall(itemDef.show, itemPage, itemID)
	P.FlowText, P.FlowLine, P.FlowCaption = flowText, flowLine, flowCaption
	Check(fine, "item page " .. itemID .. " draws: " .. tostring(problem))
	return texts, clicks
end
local texts, clicks = Draw(PINKY)
Check(Find(texts, "In Forever-Dungeons"), "Pinky Ring: the Forever dungeons caption")
local line = Find(texts, "Aufseher Wrex")
Is(line and TipLines(tips[line])[1], "Laut Guides, unbestätigt: Method, wowtbc.gg, timesaver.gg", "Pinky Ring: its tooltip names the sites, unconfirmed")
Check(line and line:find("laut Guides, unbestätigt", 1, true) and not line:find("%", 1, true), "Pinky Ring: the boss, unconfirmed, no chance: " .. tostring(line))
Check(not Find(texts, "Keine bekannte Quelle"), "Pinky Ring: not \"no known source\"")
Is(pill, "Beute aus Dungeon oder Schlachtzug", "Pinky Ring: a dungeon drop")
local open = LG.Open
LG.Open = function(_, key, arg) opened = { key = key, arg = arg } end
if line and clicks[line] then clicks[line]() end
LG.Open = open
Check(opened and opened.key == "journal" and opened.arg.key == "forever:alcaz" and opened.arg.encounter == WREX, "a click opens the boss in the Journal")
local key, arg = LG:ItemRoute(PINKY)
Check(key == "journal" and arg.key == "forever:alcaz" and arg.encounter == WREX, "LG:ItemRoute: the boss in the Journal")
texts = Draw(WILLCRUSHER)
line = Find(texts, "Aufseher Wrex")
Check(line and line:find("1 von Euch gesehen", 1, true), "Willcrusher: seen by you on the item page: " .. tostring(line))
Is(line and TipLines(tips[line])[1], "Laut Guides: Method, wowtbc.gg, timesaver.gg", "Willcrusher: seen, so its tooltip no longer says unconfirmed")

local place = LG:WishPlace(PINKY)
Check(place.kind == "instance" and place.key == "forever:alcaz" and place.encounter == WREX and place.guide == true and place.chance == 0,
	"the Wishlist puts the Pinky Ring under Alcaz Prison, from the guides")
place = LG:WishPlace(WILLCRUSHER)
Check(place.kind == "instance" and place.key == "forever:alcaz" and not place.guide, "the Willcrusher: seen, not only the guides")

-- Every row of the file: its item names that boss of that dungeon, with
-- the same sites, as a guide row without a chance.
local bad, checked = 0, 0
LG.db.dropRates = "both"
for map, dungeon in pairs(DATA.dungeons) do
	for encounter, bossItems in pairs(dungeon.bosses) do
		for _, item in ipairs(bossItems) do
			local found = false
			for _, row in ipairs(LG:ForeverItemSources(item[1], true) or {}) do
				if row.chance ~= nil or row.kind ~= "guide" then bad = bad + 1 end
				if row.dungeon.map == map and row.encounter == encounter and row.guide == item[2] then found = true end
			end
			if not found then
				bad = bad + 1
				print(("item %d: no guide row for encounter %d"):format(item[1], encounter))
			end
			checked = checked + 1
		end
	end
end
Is(checked, 197, "every row of the file checked")
Is(bad, 0, "every guide row: its boss and dungeon, its sites, never a chance")

local errors = World.errors and #World.errors or 0
Is(errors, 0, "no Lua errors")
print(("Forever guide loot: %d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
