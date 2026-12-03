-- EldoUI Loot Guide: Catalog > Crafting.
--
-- Professions across the top (yours first with your skill when "Your
-- professions first" is on), a filter row (search, kind, usable by me,
-- known or not, skill range, skill-ups), the craft rows (result item, skill needed in
-- its color band, a check when you know it, gain and wishlist star like
-- any item) and a detail panel: reagents with how many you own (bags and
-- bank), the recipe item and where it comes from (trainer, vendor with
-- standing, drop, quest), each with a Map button.
--
-- Data: EldoUI_LootData's crafts, trainers and recipe sources; recipes you
-- open in your profession window are cached (read-only), so they show and
-- are marked known even without the loot data. Nothing here crafts, buys
-- or learns anything.
local _, E = ...
local LG = E.LootGuide
local Kit = LG.Kit
local P = LG.PageKit
local L = E.L

local Key = E.Key
local DETAIL_WIDTH = 260
local RECIPE_ART = "Interface\\Icons\\INV_Scroll_03"
local SEARCH_NAME_LIMIT = 16
local KIND_LABEL = E:TranslateValues({
	armor = Key("Armor"), weapon = Key("Weapons"), consumable = Key("Consumables"), camp = Key("Camp recipes"), other = Key("Other"),
})
local RANGES = { { 1, 74 }, { 75, 149 }, { 150, 224 }, { 225, 300 } }
local SKILL_UP_BAND = { orange = Key("Orange"), yellow = Key("Yellow"), green = Key("Green") }

local function State()
	local ui = LG:UI()
	if type(ui.crafting) ~= "table" then ui.crafting = {} end
	local s = ui.crafting
	if s.known ~= "known" and s.known ~= "unknown" then s.known = "all" end
	s.skillUps = s.skillUps == true
	return s
end

local function Kind(record)
	local class = record and record.class
	if class == 4 then return "armor" end
	if class == 2 then return "weapon" end
	if class == 0 then return "consumable" end
	return "other"
end

local function Owned(itemID)
	local count = C_Item.GetItemCount and C_Item.GetItemCount(itemID, true) or 0
	if issecretvalue and issecretvalue(count) then return 0 end
	return tonumber(count) or 0
end

local function BandText(craft, skill)
	local band, estimated, thresholds, observed = LG:SkillBand(craft, skill)
	local color = LG.BAND_COLORS[band or ""] or Kit.SECONDARY
	return Kit.Hex(unpack(color)) .. tostring(craft.rank or "?") .. "|r", band, estimated, thresholds, observed
end

local function ItemName(id, record)
	local name = E.Plain(record and record.name)
	if type(name) == "string" and name ~= "" then return name end
	if not id or id <= 0 or not C_Item then return end
	name = E.PlainCall(C_Item.GetItemNameByID, id)
	return type(name) == "string" and name ~= "" and name or nil
end

local function NameMatches(id, text, names, record)
	if not id or id <= 0 then return false end
	local name = names[id]
	if name == nil then
		local itemName = ItemName(id, record or LG:ItemRecord(id))
		name = itemName and E:FoldText(itemName) or false
		names[id] = name
	end
	return name and name:find(text, 1, true) ~= nil
end

local function SearchMissingName(search, names, id)
	if names[id] ~= false then return end
	search.incomplete = true
	if search.left == 0 or search.requested[id] then return end
	search.requested[id] = true
	search.left = search.left - 1
	LG:RequestItem(id, nil, search.wanted)
end

local function MatchesRecipe(craft, text, names, record, search)
	if NameMatches(craft.result, text, names, record) then return true end
	for _, reagent in ipairs(craft.reagents or {}) do
		if NameMatches(reagent.id, text, names) then return true end
	end
	local spell = C_Spell and E.PlainCall(C_Spell.GetSpellName, craft.id)
	if not spell and craft.result == 0 then spell = "#" .. craft.id end
	if type(spell) == "string" and E:FoldText(spell):find(text, 1, true) then return true end
	if search then
		SearchMissingName(search, names, craft.result)
		for _, reagent in ipairs(craft.reagents or {}) do SearchMissingName(search, names, reagent.id) end
	end
	return false
end

local function Difficulty(band, estimated, observed)
	local difficulty = E:Translate(SKILL_UP_BAND[band])
	if estimated and not observed then return L["Estimated: %s"]:format(difficulty) end
	return difficulty
end

local function CanRaiseSkill(craft, skill, band, estimated, observed)
	local rank = craft.rank or 0
	return skill and SKILL_UP_BAND[band] and (observed or (rank <= skill and (not estimated or rank > 0)))
end

local function EnchantName(craft)
	return E.PlainCall(C_Spell and C_Spell.GetSpellName, craft.id) or ("#" .. craft.id)
end

local function CraftCell(craft)
	if craft.result ~= 0 then return { itemID = craft.result } end
	return { text = EnchantName(craft), icon = E.PlainCall(C_Spell and C_Spell.GetSpellTexture, craft.id) }
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function Rows(crafts, s, mySkill, capped, text, search)
	local out, names, available = {}, {}, 0
	if s.skillUps and (not mySkill or capped) then return out, available end
	local range = RANGES[s.range]
	local campOnly = s.kind == "camp"
	local resultKind = not campOnly and s.kind
	for _, craft in ipairs(crafts) do
		local band, estimated, _, observed = LG:SkillBand(craft, mySkill)
		local rank = craft.rank or 0
		local eligible = CanRaiseSkill(craft, mySkill, band, estimated, observed)
		if (not campOnly or E.CampData.IsFeatureCraft(craft)) and (not s.skillUps or eligible) then
			available = available + 1
			local record = craft.result ~= 0 and (resultKind or s.usable) and LG:ItemRecord(craft.result)
			if (not resultKind or Kind(record) == resultKind)
				and (not s.usable or not record or LG:CanUseRecord(record, true))
				and (s.known == "all" or (s.known == "known") == LG:CraftKnown(craft.id))
				and (not range or (rank >= range[1] and rank <= range[2]))
				and (LG.db.craftShowGrey or band ~= "grey")
				and (text == "" or MatchesRecipe(craft, text, names, record, search)) then
				out[#out + 1] = craft
			end
		end
	end
	return out, available
end

local function RowCreate(row)
	row.cell = P.ItemCell(row)
	row.cell:SetAllPoints()
	row.select = row:CreateTexture(nil, "BACKGROUND", nil, 2)
	row.select:SetAllPoints()
end

local function RowUpdate(row, craft)
	local section = row.list.section
	local rank, band, estimated, _, observed = BandText(craft, section.mySkill)
	local state = State()
	local known = LG:CraftKnown(craft.id)
	local count = (craft.count or 1) > 1 and (" x" .. craft.count) or ""
	local sub = count ~= "" and (L["makes"] .. count) or nil
	if state.skillUps and SKILL_UP_BAND[band] then
		sub = Kit.Hex(unpack(LG.BAND_COLORS[band])) .. Difficulty(band, estimated, observed) .. "|r"
	end
	if known then
		local stateText = E:StatusText("good", L["known"])
		sub = sub and (stateText .. "  ·  " .. sub) or stateText
	end
	local cell = CraftCell(craft)
	cell.tag, cell.sub = rank, sub
	cell.onClick = function() section:Select(craft.id) end
	P.SetItem(row.cell, cell)
	local r, g, b = Kit.Accent()
	row.select:SetColorTexture(r, g, b, 0.15)
	row.select:SetShown(state.selected == craft.id)
end

---------------------------------------------------------------------------
-- Detail
---------------------------------------------------------------------------
local function SourceButton(kind, id, title)
	return P.MapButton(kind, id, title)
end

local function ResultCard(parent)
	local card = P.ItemCell(parent)
	card.name.kitSize, card.name.kitHeader = E.tokens.size.cardTitle, true
	E:SetWindowFont(card.name, card.name.kitSize, true)
	card.name:SetWordWrap(true)
	card.name:SetMaxLines(2)
	return card
end

local function DrawDetail(section, craft, keepScroll)
	local flow = section.flow
	section.selectedCraft = craft
	flow:Begin()
	if not craft then
		P.FlowJournalHeading(flow, L["Recipe"], L["Pick a craft to see its reagents and where the recipe comes from."], RECIPE_ART)
		flow:Finish(keepScroll)
		return
	end
	local cell = CraftCell(craft)
	if cell.itemID then cell.onClick = function() P.OpenItem(craft.result) end end
	local result = flow:Take("craftResult", ResultCard)
	flow:Place(result, math.max(44, E.UIKit.TwoLineRowHeight()), 0, 8)
	P.SetItem(result, cell)
	local _, band, estimated, thresholds, observed = BandText(craft, section.mySkill)
	if craft.rank or not estimated then
		local parts = {}
		local hasOrange = thresholds.learnConfirmed and (not craft.acquire or thresholds.orange < thresholds.yellow)
		if hasOrange then
			parts[1] = Kit.Hex(unpack(LG.BAND_COLORS.orange)) .. tostring(thresholds.orange) .. "|r"
		end
		for _, key in ipairs({ "yellow", "green", "grey" }) do
			if not craft.acquire or thresholds[key] >= thresholds.orange then
				parts[#parts + 1] = Kit.Hex(unpack(LG.BAND_COLORS[key])) .. tostring(thresholds[key]) .. "|r"
			end
		end
		if #parts > 0 then
			P.FlowText(flow, LG:ProfessionName(section.skill) .. "   " .. table.concat(parts, " "), 12)
		end
		if estimated then
			P.FlowText(flow, L["Skill-up thresholds are estimated for this recipe."], 10, "dim")
		end
		if thresholds.learnConfirmed and (band == "red" or not hasOrange) then
			P.FlowText(flow, (L["You need %d skill to learn it."]):format(thresholds.orange), 11, "secondary")
		elseif thresholds.learnConfirmed then
			P.FlowText(flow, L["Learn at skill %d."]:format(thresholds.orange), 11, "secondary")
		elseif craft.rank and not thresholds.learnConfirmed then
			P.FlowText(flow, (L["Estimated learn rank: %d."]):format(thresholds.orange), 11, "secondary")
		end
	end
	if not section.capped and CanRaiseSkill(craft, section.mySkill, band, estimated, observed) then
		P.FlowText(flow, Difficulty(band, estimated, observed), 11, "secondary")
	end
	if craft.categoryName then
		P.FlowText(flow, (L["Category: %s"]):format(craft.categoryName), 11, "secondary")
	end
	if craft.stationName then
		P.FlowText(flow, (L["Crafting station: %s"]):format(craft.stationName), 11, "secondary")
	end
	if craft.toolTypeNames then
		P.FlowText(flow, (L["Tool types: %s"]):format(table.concat(craft.toolTypeNames, ", ")), 11, "secondary")
	end
	P.FlowText(flow, LG:CraftKnown(craft.id) and (Kit.Hex(unpack(Kit.GOOD)) .. L["You know this recipe."] .. "|r")
		or L["You do not know this recipe yet."], 11, "secondary")
	-- Guild crafters (Modules/Characters/GuildCrafters.lua).
	local guildLine = E.GuildCraftersLine and E:GuildCraftersLine(craft.id)
	if guildLine then P.FlowText(flow, guildLine, 11, "secondary") end
	-- Lines other modules add (the Profession Planner's Pin): fn(flow, craft, P).
	for _, extra in ipairs(LG.craftDetailExtras or {}) do
		local ok, err = pcall(extra, flow, craft, P)
		if not ok then geterrorhandler()(err) end
	end
	-- Reagents with what you own.
	P.FlowCaption(flow, L["Reagents"])
	for _, reagent in ipairs(craft.reagents or {}) do
		local have = Owned(reagent.id)
		local color = have >= reagent.count and Kit.GOOD or Kit.SECONDARY
		P.FlowItem(flow, { itemID = reagent.id, tag = Kit.Hex(unpack(color)) .. ("%d/%d"):format(have, reagent.count) .. "|r",
			onClick = function() P.OpenItem(reagent.id) end })
	end
	if #(craft.reagents or {}) == 0 then P.FlowText(flow, L["No reagents known."], 11, "secondary") end
	-- Recipe sources.
	P.FlowCaption(flow, L["Recipe"])
	if not LG:HasData() and not craft.acquire then
		P.FlowText(flow, L["Where recipes come from needs EldoUI_LootData. Install it next to EldoUI to see trainers, vendors, drops and quests."], 11, "secondary")
		flow:Finish(keepScroll)
		return
	end
	local sources = LG:RecipeSources(craft)
	local any = sources.auto ~= nil
	if sources.auto then
		P.FlowText(flow, (L["Learned automatically at %d skill."]):format(sources.auto), 12)
	end
	if sources.trainer then
		any = true
		local cost = P.MoneyText(sources.trainer.cost)
		P.FlowText(flow, (L["Trainer: %s %d"]):format(LG:ProfessionName(section.skill), sources.trainer.value or 0)
			.. (cost and ("  ·  " .. cost) or ""), 12)
		for index, npc in ipairs(sources.trainer.npcs or {}) do
			if index > 4 then
				P.FlowText(flow, E:Plural(#sources.trainer.npcs - 4, "and %d more trainer", "and %d more trainers"):format(#sources.trainer.npcs - 4), 11, "secondary", 12)
				break
			end
			local mob = LG:Mob(npc)
			local name = mob and mob.name or L["NPC %s"]:format(npc)
			local camps = LG:SpawnPoints("npc", npc)
			local zone = camps[1] and LG:SpawnZone(camps[1])
			P.FlowLine(flow, name .. (zone and ("  " .. E:TextHex("secondary") .. zone .. "|r") or ""), nil, SourceButton("npc", npc, name), name,
				L["A trainer who teaches this recipe."], 12, true)
		end
	end
	for _, recipe in ipairs(sources.recipes) do
		any = true
		local itemID = recipe.itemID
		local recipeCell = { itemID = itemID }
		if craft.acquire ~= "recipe" or #recipe.vendors + #recipe.drops + #recipe.quests > 0 then
			recipeCell.onClick = function() P.OpenItem(itemID) end
		end
		P.FlowItem(flow, recipeCell)
		for _, vendor in ipairs(recipe.vendors) do
			local camps = LG:SpawnPoints("npc", vendor.id)
			local zone = camps[1] and LG:SpawnZone(camps[1])
			local extra = {}
			if zone then extra[#extra + 1] = zone end
			if vendor.standing then
				extra[#extra + 1] = Kit.Hex(LG:StandingColor(vendor.standing)) .. LG:StandingName(vendor.standing) .. "|r " .. (LG:FactionName(vendor.faction) or "")
			end
			if vendor.limited then extra[#extra + 1] = L["limited stock"] end
			local price = P.MoneyText(vendor.price)
			if vendor.observedRecipe then
				price = P.CostText(nil, { gold = vendor.price, cost = vendor.cost })
				if price and vendor.stack then price = price .. " " .. L["for %d"]:format(vendor.stack) end
				extra[#extra + 1] = L["Seen by you"]
			end
			if price then extra[#extra + 1] = price end
			P.FlowLine(flow, (L["Sold by %s"]):format(vendor.name or L["NPC %s"]:format(vendor.id)) .. "  " .. E:TextHex("secondary") .. table.concat(extra, "  ·  ") .. "|r",
				nil, SourceButton("npc", vendor.id, vendor.name), vendor.name, L["A vendor who sells the recipe."], 12, true)
		end
		for index, drop in ipairs(recipe.drops) do
			if index > 4 then
				P.FlowText(flow, (L["and %d more"]):format(#recipe.drops - 4), 11, "secondary", 12)
				break
			end
			local chance = type(drop.chance) == "number" and ("  " .. Kit.Hex(Kit.ChanceColor(drop.chance)) .. Kit.ChanceText(drop.chance) .. "|r") or ""
			local button = (drop.kind == "npc" or drop.kind == "object") and SourceButton(drop.kind, drop.id, drop.name) or nil
			if drop.instance and LG:InstanceInfo(drop.instance) then
				button = { L["Journal"], function() LG:Open("journal", { key = drop.instance, npc = drop.id }) end, L["Journal"], L["Opens the boss in the Journal."] }
			end
			P.FlowLine(flow, (L["Drop: %s"]):format(P.SourceLine(drop)) .. chance, nil, button, L["Drop"], L["A creature or chest that drops the recipe."], 12, true)
		end
		for _, questID in ipairs(recipe.quests) do
			P.FlowLine(flow, (L["Quest: %s"]):format(LG:QuestTitle(questID) or ("#" .. questID)), function()
				if LG.OpenDatabase and LG:IsPageOn("database") then LG:OpenDatabase("quests", questID) end
			end, nil, L["Quest"], function(tip) E.UIKit.TipText(tip, L["A quest that rewards the recipe."]) Kit.TooltipHint(tip, { L["Click"], L["see the quest"] }) end, 12, true)
		end
	end
	if not any then
		P.FlowText(flow, craft.seen and L["Seen in your profession window; the loot data does not list where it comes from."]
			or L["The loot data does not list where this recipe comes from."], 11, "secondary")
	end
	flow:Finish(keepScroll)
end

---------------------------------------------------------------------------
-- Menus
---------------------------------------------------------------------------
local function Menu(owner, title, entries, get, set)
	E.UIKit.ContextMenu(owner, function(_, root)
		root:CreateTitle(title)
		for _, entry in ipairs(entries) do
			root:CreateRadio(entry[2], function() return get() == entry[1] end, function() set(entry[1]) end)
		end
	end, { at = "owner" })
end

---------------------------------------------------------------------------
-- Section
---------------------------------------------------------------------------
local function Build(parent)
	local section = CreateFrame("Frame", nil, parent)
	section.profs = {}
	section.heading = P.JournalHeading(section)
	section.heading:SetPoint("TOPLEFT")
	section.heading:SetPoint("TOPRIGHT")
	section.strip = CreateFrame("Frame", nil, section)
	section.strip:SetPoint("TOPLEFT", section.heading, "BOTTOMLEFT", 0, -8)
	section.strip:SetPoint("TOPRIGHT", section.heading, "BOTTOMRIGHT", 0, -8)
	section.strip:SetHeight(22)

	local bar = CreateFrame("Frame", nil, section)
	bar:SetPoint("TOPLEFT", section.strip, "BOTTOMLEFT", 0, -6)
	bar:SetPoint("TOPRIGHT", section.strip, "BOTTOMRIGHT", 0, -6)
	bar:SetHeight(20)
	section.bar = bar
	bar.search = CreateFrame("EditBox", nil, bar, "SearchBoxTemplate")
	E:SearchHint(bar.search)
	bar.search:SetSize(150, 20)
	bar.search:SetAutoFocus(false)
	E:SkinEditBox(bar.search)
	Kit.Tooltip(bar.search, L["Search"], L["Search by recipe, crafted item, or reagent name."])
	bar.search:HookScript("OnTextChanged", function(self, typed)
		if not typed then return end
		State().search = self:GetText() or ""
		section:Draw()
	end)
	bar.kind = P.Toggle(bar, "", function(self)
		Menu(self, L["Kind"], { { false, L["All kinds"] }, { "armor", KIND_LABEL.armor }, { "weapon", KIND_LABEL.weapon },
			{ "consumable", KIND_LABEL.consumable }, { "camp", KIND_LABEL.camp }, { "other", KIND_LABEL.other } },
			function() return State().kind or false end, function(v) State().kind = v or nil section:Draw() end)
	end, L["Kind"], L["Choose a result type or show verified camp recipes."])
	bar.usable = P.Toggle(bar, L["Usable by me"], function()
		local s = State()
		s.usable = not s.usable
		section:Draw()
	end, L["Usable by me"], L["Hides results your class cannot use."])
	bar.known = P.Toggle(bar, "", function(self)
		Menu(self, L["Recipes"], { { "all", L["Known and unknown"] }, { "known", L["Known"] }, { "unknown", L["Not known"] } },
			function() return State().known end, function(v) State().known = v section:Draw() end)
	end, L["Recipes"], L["Recipes you know (seen in your profession window) or not."])
	bar.range = P.Toggle(bar, "", function(self)
		local entries = { { false, L["Any skill"] } }
		for index, range in ipairs(RANGES) do entries[#entries + 1] = { index, ("%d-%d"):format(range[1], range[2]) } end
		Menu(self, L["Skill"], entries, function() return State().range or false end, function(v) State().range = v or nil section:Draw() end)
	end, L["Skill"], L["Only crafts learned in this skill range."])
	bar.skillUps = P.Toggle(bar, L["Skill-ups"], function()
		local s = State()
		s.skillUps = not s.skillUps
		section:Draw()
	end, L["Skill-ups"], L["Show recipes that can raise your current skill. Learn any unknown recipe before crafting it."])
	bar.count = Kit.Text(bar, 11, "RIGHT", "secondary")
	local controls = { bar.search, bar.skillUps, bar.kind, bar.usable, bar.known, bar.range }

	section.detail = CreateFrame("Frame", nil, section)
	section.detail:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -6)
	section.detail:SetPoint("BOTTOMRIGHT")
	section.detail:SetWidth(DETAIL_WIDTH)
	E:SetTemplate(section.detail, true)
	section.flow = P.Flow(section.detail)
	section.flow:SetPoint("TOPLEFT", 8, -8)
	section.flow:SetPoint("BOTTOMRIGHT", -4, 8)

	section.list = Kit.CreateList(section, { rowHeight = E.UIKit.TwoLineRowHeight, create = RowCreate, update = RowUpdate, gap = 2 })
	section.list.section = section
	section.list:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -6)
	section.list:SetPoint("BOTTOMRIGHT", section.detail, "BOTTOMLEFT", -8, 0)
	section.empty = Kit.Text(section, 12, "CENTER", "secondary")
	section.empty:SetPoint("TOPLEFT", section.list, "TOPLEFT", 8, -24)
	section.empty:SetPoint("TOPRIGHT", section.list, "TOPRIGHT", -8, -24)
	section.empty:SetWordWrap(true)
	section.empty:SetSpacing(3)

	function section:Select(spellID)
		State().selected = spellID
		self.list:Refresh()
		local craft
		for _, c in ipairs(self.rows or {}) do if c.id == spellID then craft = c end end
		DrawDetail(self, craft)
	end

	function section:DrawStrip()
		local x, y = 0, 0
		local width = self:GetWidth() or 600
		local rowHeight = math.max(E.tokens.height.tab, math.ceil((E.tokens.size.small + 6) * E:TextScale()))
		local list = LG:Professions()
		for index, prof in ipairs(list) do
			local chip = self.profs[index]
			if not chip then
				chip = P.Toggle(self.strip, "", nil, nil, nil)
				chip.icon = chip:CreateTexture(nil, "ARTWORK")
				chip.icon:SetSize(14, 14)
				chip.icon:SetPoint("LEFT", 4, 0)
				E:TrimIcon(chip.icon)
				self.profs[index] = chip
			end
			chip.icon:SetTexture(prof.icon)
			chip:SetLabel(prof.rank and ("%s %d"):format(prof.name, prof.rank) or prof.name)
			chip.text:ClearAllPoints()
			chip.text:SetPoint("LEFT", chip.icon, "RIGHT", 4, 0)
			chip:SetWidth(chip:GetWidth() + 16)
			chip:SetHeight(rowHeight - 4)
			chip:SetOn(prof.id == self.skill)
			chip:SetScript("OnClick", function()
				State().skill = prof.id
				State().selected = nil
				self:Draw()
			end)
			Kit.Tooltip(chip, prof.name, prof.rank and (L["Your skill: %d"]):format(prof.rank) or L["You do not have this profession."])
			if x > 0 and x + chip:GetWidth() > width then x, y = 0, y + rowHeight end
			chip:ClearAllPoints()
			chip:SetPoint("TOPLEFT", x, -y)
			chip:Show()
			x = x + chip:GetWidth() + 4
		end
		self.strip:SetHeight(y + rowHeight - 4)
	end

	function section:LayoutFilters()
		local width = self:GetWidth()
		if width <= 0 then return end
		local chipHeight = P.JournalControlHeight()
		local rowHeight = math.max(20, chipHeight)
		local rowStep = rowHeight + 2
		local x, y = 4, 0
		for _, control in ipairs(controls) do
			local controlWidth = control:GetWidth()
			if x > 4 and x + controlWidth > width - 4 then x, y = 4, y + rowStep end
			local height = control == bar.search and rowHeight or chipHeight
			control:SetHeight(height)
			control:ClearAllPoints()
			control:SetPoint("TOPLEFT", x, -y - (rowHeight - height) / 2)
			x = x + controlWidth + 6
		end
		if x + bar.count:GetStringWidth() > width - 4 then y = y + rowStep end
		bar.count:ClearAllPoints()
		bar.count:SetPoint("RIGHT", bar, "TOPRIGHT", -4, -y - rowHeight / 2)
		bar:SetHeight(y + rowHeight)
		self.detail:SetWidth(math.min(DETAIL_WIDTH, width * 0.48))
	end

	function section:Draw()
		local s = State()
		if not s.skill or not LG:ProfessionInfo(s.skill) then
			local list = LG:Professions()
			s.skill = list[1] and list[1].id
		end
		self.skill = s.skill
		local player = LG:Player()
		local skill = player.professions[s.skill]
		self.mySkill = skill and skill > 0 and skill or nil
		local cap = (player.professionCaps or {})[s.skill]
		local capped = self.mySkill and cap and cap > 0 and self.mySkill >= cap
		self.capped = capped
		local profession = LG:ProfessionInfo(self.skill)
		local rank = self.mySkill and L["Your skill: %d"]:format(self.mySkill) or L["You do not have this profession."]
		self.heading:SetContent(LG:ProfessionName(self.skill), rank, profession and profession.icon)
		self.heading:Fit(self:GetWidth())
		self:DrawStrip()
		bar.skillUps:SetLabel(L["Skill-ups"])
		bar.skillUps:SetOn(s.skillUps == true)
		local kindLabel = s.kind and KIND_LABEL[s.kind] or L["All kinds"]
		bar.kind:SetLabel(kindLabel, true)
		bar.kind:SetOn(s.kind ~= nil)
		bar.usable:SetLabel(L["Usable by me"])
		bar.usable:SetOn(s.usable)
		bar.known:SetLabel((s.known == "known" and L["Known"] or s.known == "unknown" and L["Not known"] or L["Known and unknown"]), true)
		bar.known:SetOn(s.known ~= "all")
		local range = s.range and RANGES[s.range]
		bar.range:SetLabel((range and ("%d-%d"):format(range[1], range[2]) or L["Any skill"]), true)
		bar.range:SetOn(range ~= nil)
		if (bar.search:GetText() or "") ~= (s.search or "") then bar.search:SetText(s.search or "") end
		local all = LG:ProfessionCrafts(s.skill)
		local text = E:FoldText(s.search or "")
		local search = self.searchLoad
		if not self:IsVisible() or text == "" then
			search = nil
		elseif not search or search.state ~= s or search.skill ~= s.skill then
			local load = { state = s, skill = s.skill, left = SEARCH_NAME_LIMIT, requested = {} }
			load.wanted = function()
				return self.searchLoad == load and self:IsVisible() and LG:UI().crafting == load.state
					and s.skill == load.skill and E:FoldText(s.search or "") ~= ""
			end
			search = load
		end
		self.searchLoad = search
		if search then search.incomplete = false end
		local eligible
		self.rows, eligible = Rows(all, s, self.mySkill, capped, text, search)
		self.list:SetData(self.rows)
		local incomplete = search and search.incomplete
		local count = E:Plural(#self.rows, "%d craft", "%d crafts"):format(#self.rows)
		if incomplete and #self.rows > 0 then count = count .. "  ·  " .. L["Partial search results"] end
		bar.count:SetText(count)
		self:LayoutFilters()
		local empty
		if s.skillUps and not self.mySkill then
			empty = L["You do not have this profession."]
		elseif s.skillUps and capped then
			empty = L["You have reached your current skill cap of %d."]:format(cap)
		elseif #all == 0 then
			empty = LG:HasData() and L["The loot data lists no crafts for this profession."]
				or L["Crafts come from EldoUI_LootData. Without it, recipes appear here once you open your profession window."]
		elseif s.skillUps and eligible == 0 then
			empty = L["No listed recipe can raise your current skill."]
		elseif #self.rows == 0 and incomplete then
			empty = L["Some item names are unavailable. Search results may be incomplete."]
		elseif #self.rows == 0 then
			empty = L["No craft matches the filters."]
		end
		self.empty:SetText(empty or "")
		self.empty:SetShown(empty ~= nil)
		local selected
		for _, craft in ipairs(self.rows) do if craft.id == s.selected then selected = craft end end
		DrawDetail(self, selected)
	end
	section:SetScript("OnSizeChanged", function(self)
		if self:IsVisible() then
			self.heading:Fit(self:GetWidth())
			self:DrawStrip()
			self:LayoutFilters()
		end
	end)
	section.flow.onResize = function()
		if section:IsVisible() then DrawDetail(section, section.selectedCraft, true) end
	end
	section:SetScript("OnHide", function(self)
		self.searchLoad = nil
		bar.search:ClearFocus()
	end)

	LG:On("section-crafting", function(changed)
		if section:IsVisible() and (changed.crafts or changed.data or changed.player or changed.bags or changed.settings
			or changed.gear or changed.wishlist or changed.items or changed.recipevendors) then
			section:Draw()
		end
	end)
	return section
end

local function Show(section, arg)
	if tonumber(arg) and LG:ProfessionInfo(tonumber(arg)) then State().skill = tonumber(arg) end
	section:Draw()
	Kit.Tour("crafting", {
		{ target = section.strip, text = L["Your professions come first with your skill. Open your profession window once so known recipes and their colors show."] },
		{ target = section.detail, text = L["Pick a craft: its reagents with what you own and where the recipe comes from, with Map buttons."] },
	})
end

-- "/eui crafting tailoring" -> that profession.
local function FindProfession(text)
	text = E:FoldText(text or "")
	if text == "" then return end
	for _, prof in ipairs(LG.PROFESSIONS) do
		local name = E:FoldText(LG:ProfessionName(prof.id))
		if name == text or E:FoldText(prof.name) == text or (#text >= 3 and (name:find(text, 1, true) or E:FoldText(prof.name):find(text, 1, true))) then
			return prof.id
		end
	end
end

LG:RegisterCatalogueSection("crafting", {
	title = "Crafting",
	icon = "Interface\\Icons\\Trade_BlackSmithing",
	desc = "Every craft per profession: what it makes, the skill it needs, the reagents you own and where the recipe comes from.",
	order = 10,
	command = "crafting",
	usage = Key("open Catalog > Crafting; add a profession (/eui crafting tailoring)"),
	argument = FindProfession,
	build = Build,
	show = Show,
	search = function(text)
		local out = {}
		text = E:FoldText(text)
		for _, prof in ipairs(LG.PROFESSIONS) do
			for _, craft in ipairs(LG:ProfessionCrafts(prof.id)) do
				local itemID = craft.result ~= 0 and craft.result or nil
				local name = itemID and ItemName(itemID, LG:ItemRecord(itemID)) or not itemID and EnchantName(craft)
				if name and E:FoldText(name):find(text, 1, true) then
					out[#out + 1] = { title = name, itemID = itemID, arg = prof.id }
					if #out >= 20 then return out end
				end
			end
		end
		return out
	end,
})
