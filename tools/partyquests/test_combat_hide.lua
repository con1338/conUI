-- Offline test: the Party Quests panel steps aside in combat and a minimap
-- button shows or hides it (EldoUI/Modules/PartyQuests, review/
-- verbesserungen.md C15). Run from the repository root:
--   lua5.1 tools/partyquests/test_combat_hide.lua
-- Asked for in the game (01.12.2026, German client, "Gruppen Quest Teil
-- Fenster"): the Party Quests panel ("Gruppenquests", with its "Geteilt"
-- cards and "Teilen" buttons) should go away in combat and come back
-- afterwards if it showed before, and the minimap button should turn it on
-- and off.
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) with
-- a party of two and a small quest log, and gives the fight the client's
-- order: PLAYER_REGEN_DISABLED comes while InCombatLockdown() still says
-- false, PLAYER_REGEN_ENABLED when it says false again. Checked: the panel
-- hides at once when a fight starts (no timer), stays hidden through quest
-- progress in the fight without reading cards, and shows at once when it
-- ends, with the progress made in the fight; a panel turned off before the
-- fight stays off; with "Hide in combat" off it stays through the fight;
-- outside a group a fight shows nothing; a title bar drag running when the
-- fight starts ends there with its spot saved; a visibility rule that shows
-- the panel in fights (In combat, In combat or with a target) wins and grays
-- the switch; started in a fight (a reload) or switched on in one, it waits
-- for the end; /eui party in a fight says so; the minimap button is drawn,
-- gathered in the bin right after EldoUI's own and named in "Manage
-- buttons", a click turns the panel off and on (gray icon while off, the
-- tooltip says what the next click does), also in a fight (the choice
-- counts when it ends); a fight lays out no minimap button but writes an
-- open tooltip again; no right-click Hide beside the switch; Ctrl-click
-- opens the setting without a toggle; the
-- button goes with its switch and the modules and comes back; the panel
-- uses nothing secure; no errors.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/partyquests/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
for _, name in ipairs({ "EldoUI_Locale_daDK", "EldoUI_Locale_deDE" }) do World.AddAddon(name) end
World.Install()

---------------------------------------------------------------------------
-- The game: a party of two, a quest log, the combat lockdown
---------------------------------------------------------------------------
local inGroup, lockdown = true, false
rawset(_G, "IsInGroup", function() return inGroup end)
rawset(_G, "IsInRaid", function() return false end)
rawset(_G, "InCombatLockdown", function() return lockdown end)
local UnitExists, UnitName = _G.UnitExists, _G.UnitName
rawset(_G, "UnitExists", function(unit)
	if unit == "party1" then return inGroup end
	return UnitExists(unit)
end)
rawset(_G, "UnitName", function(unit)
	if unit == "party1" and inGroup then return "Mira", nil end
	return UnitName(unit)
end)

-- Two quests: both of you are on the first, only you on the second.
local quests = {
	{ questID = 101, title = "Wolves of the Barrens", level = 18, have = 2, need = 10 },
	{ questID = 102, title = "Plainstrider Beaks", level = 17, have = 0, need = 7 },
}
local function Quest(id)
	for _, quest in ipairs(quests) do
		if quest.questID == id then return quest end
	end
end
rawset(_G, "C_QuestLog", {
	GetNumQuestLogEntries = function() return #quests end,
	GetInfo = function(index)
		local quest = quests[index]
		if quest then return { questID = quest.questID, title = quest.title, level = quest.level } end
	end,
	GetQuestObjectives = function(id)
		local quest = Quest(id)
		if quest then return { { numRequired = quest.need, numFulfilled = quest.have, finished = quest.have >= quest.need } } end
	end,
	IsComplete = function(id)
		local quest = Quest(id)
		return quest and quest.have >= quest.need or false
	end,
	IsUnitOnQuest = function(unit, id) return unit == "party1" and id == 101 end,
	GetLogIndexForQuestID = function(id)
		for index, quest in ipairs(quests) do
			if quest.questID == id then return index end
		end
	end,
	IsPushableQuest = function() return true end,
	GetTitleForQuestID = function(id)
		local quest = Quest(id)
		return quest and quest.title
	end,
	GetSelectedQuest = function() return 0 end,
	SetSelectedQuest = function() end,
})

-- Chat lines EldoUI prints.
local printed = {}
rawset(_G.DEFAULT_CHAT_FRAME, "AddMessage", function(_, line) printed[#printed + 1] = tostring(line) end)
local function PrintedSince(count, text)
	for index = count + 1, #printed do
		if printed[index]:find(text, 1, true) then return true end
	end
	return false
end

-- Tooltip lines.
local tooltip = {}
local tip = _G.GameTooltip
rawset(tip, "SetOwner", function(self, owner) self.__owner = owner for key in pairs(tooltip) do tooltip[key] = nil end end)
rawset(tip, "IsOwned", function(self, owner) return self.__owner == owner end)
rawset(tip, "SetText", function(_, text) tooltip[#tooltip + 1] = tostring(text) end)
rawset(tip, "AddLine", function(_, text) tooltip[#tooltip + 1] = tostring(text) end)
rawset(tip, "NumLines", function() return #tooltip end)
local function TooltipHas(text)
	for _, line in ipairs(tooltip) do
		if line:find(text, 1, true) then return true end
	end
	return false
end

World.phase = "load"
World.LoadAddOn("EldoUI")
local E = World.addons.EldoUI.ns

-- As after the setup: EldoUI may place the minimap buttons (Blizzard UI >
-- Minimap buttons, Replace), so the bin gathers them.
local state = E.db and E.db.blizzard and E.db.blizzard["minimap-buttons"]
Check(state ~= nil, "the saved settings have the minimap buttons' element")
if state then state.enabled, state.replace = true, true end

World.phase = "PLAYER_LOGIN"
World.loggedIn = true
World.Fire("PLAYER_LOGIN")
World.phase = "PLAYER_ENTERING_WORLD"
World.Fire("PLAYER_ENTERING_WORLD", true, false)
World.phase = "timers"
World.RunTimers(5)
World.phase = "test"

local PQ = E.modules.PartyQuests
local minimap = E.modules.Minimap
Check(PQ and PQ.active, "the Party Quests module runs")
Check(minimap and minimap.active, "the Minimap module runs")
local panel = _G.EldoUI_PartyQuests
Check(panel ~= nil and panel == PQ.frame, "the panel is made")
if not (PQ and panel) then
	print(("%d checks passed, %d failed"):format(passed, failed))
	os.exit(1)
end
Check(PQ.db.hideInCombat == true, "\"Hide in combat\" is on by default")
Check(PQ.db.minimapButton == true, "the minimap button is on by default")
-- Nothing secure in the panel, so Hide, Show and SetPoint are allowed in
-- combat. The offline frames never say "protected", so the source is read.
local function Source(path)
	local file = io.open(ROOT .. path, "rb")
	if not file then return "" end
	local text = file:read("*a")
	file:close()
	return text
end
local panelSource = Source("EldoUI/Modules/PartyQuests/Panel.lua")
Check(#panelSource > 0, "Panel.lua is read")
Check(not panelSource:find("Secure%w*Template") and not panelSource:find("secureClick")
	and not panelSource:find("SecureHandler"), "the panel uses no secure template or secure click")

-- Cards read: counted, to see that a hidden panel reads none.
local reads = 0
local Cards = PQ.Cards
PQ.Cards = function(...)
	reads = reads + 1
	return Cards(...)
end

local function Settle() World.RunTimers(5) end
local function FightStarts()
	World.Fire("PLAYER_REGEN_DISABLED")
	lockdown = true
end
local function FightEnds()
	lockdown = false
	World.Fire("PLAYER_REGEN_ENABLED")
end
local function SharedCard(id)
	for _, card in ipairs(PQ.cache and PQ.cache.shared or {}) do
		if card.id == id then return card end
	end
end

Settle()
Check(panel:IsShown(), "in a party the panel shows")
Check(SharedCard(101) ~= nil and SharedCard(101).mine.done == 2, "the shared quest is on a card with your 2/10")

---------------------------------------------------------------------------
-- A fight
---------------------------------------------------------------------------
FightStarts()
Check(not panel:IsShown(), "a fight starts: the panel is gone at once, before any timer")
reads = 0
quests[1].have = 5
World.Fire("UNIT_QUEST_LOG_CHANGED", "player")
World.Fire("QUEST_LOG_UPDATE")
Settle()
Check(not panel:IsShown(), "quest progress in the fight: the panel stays hidden")
Check(reads == 0, "a hidden panel reads no cards in the fight (" .. reads .. ")")
World.Fire("GROUP_ROSTER_UPDATE")
Settle()
Check(not panel:IsShown(), "a roster change in the fight: still hidden")
FightEnds()
Check(panel:IsShown(), "the fight ends: the panel is back at once, before any timer")
Check(SharedCard(101) ~= nil and SharedCard(101).mine.done == 5, "with the progress made in the fight (5/10)")
Settle()
Check(panel:IsShown(), "and it stays")

-- Off before the fight: stays off after it.
PQ:TogglePanel()
Settle()
Check(not panel:IsShown() and PQ.db.panel == false, "/eui party turns the panel off")
FightStarts()
Settle()
FightEnds()
Settle()
Check(not panel:IsShown(), "a panel that was off before the fight stays off after it")
PQ:TogglePanel()
Settle()
Check(panel:IsShown(), "turned on again it shows")

-- "Hide in combat" off: the panel stays in the fight.
PQ.db.hideInCombat = false
PQ:OnProfileChanged()
Settle()
FightStarts()
Settle()
Check(panel:IsShown(), "\"Hide in combat\" off: the panel stays in the fight")
Check(SharedCard(101) ~= nil and SharedCard(101).pushable == false, "and its Share button waits for the end of the fight")
FightEnds()
Settle()
Check(panel:IsShown() and SharedCard(101).pushable == true, "after the fight Share is back")
PQ.db.hideInCombat = true
PQ:OnProfileChanged()
Settle()

-- Outside a group a fight shows nothing.
inGroup = false
World.Fire("GROUP_LEFT")
Settle()
Check(not panel:IsShown(), "out of the group: no panel")
FightStarts()
Settle()
FightEnds()
Settle()
Check(not panel:IsShown(), "a fight out of a group: still no panel")
inGroup = true
World.Fire("GROUP_ROSTER_UPDATE")
Settle()
Check(panel:IsShown(), "in a group again: the panel is back")

-- A title bar drag that runs when the fight starts ends there, its spot
-- saved as a move-mode drag saves it (the lockdown starts after the event).
local stopped, saved = 0, {}
rawset(panel, "StartMoving", function() end)
rawset(panel, "StopMovingOrSizing", function() stopped = stopped + 1 end)
rawset(panel, "GetLeft", function() return 400 end)
rawset(panel, "GetBottom", function() return 500 end)
local SaveMoverFromRect = E.SaveMoverFromRect
E.SaveMoverFromRect = function(self, mover, left, bottom)
	saved[#saved + 1] = { mover = mover, left = left, bottom = bottom }
	return SaveMoverFromRect(self, mover, left, bottom)
end
local handle = panel.dragHandle
Check(handle ~= nil, "the panel has its title bar handle")
if handle then
	handle:GetScript("OnDragStart")(handle)
	Check(panel.dragging == true, "a title bar drag starts")
	FightStarts()
	Check(not panel:IsShown() and not panel.dragging and stopped == 1, "the fight starts mid-drag: the drag ends")
	Check(#saved == 1 and saved[1].mover == E.movers.EldoUI_PartyQuests and type(saved[1].left) == "number",
		"and its spot is saved, not dropped (" .. #saved .. " saves)")
	local point, relativeTo = panel:GetPoint(1)
	Check(point == "CENTER" and relativeTo == E.movers.EldoUI_PartyQuests, "the panel sits on its mover")
	FightEnds()
	Settle()
	Check(panel:IsShown(), "after the fight it shows on its spot")
	-- The title bar's own drag stop saves the same way.
	handle:GetScript("OnDragStart")(handle)
	handle:GetScript("OnDragStop")(handle)
	Check(#saved == 2 and not panel.dragging, "a drag that ends by itself saves its spot too")
end
E.SaveMoverFromRect = SaveMoverFromRect
rawset(panel, "GetLeft", nil)
rawset(panel, "GetBottom", nil)

-- A visibility rule that shows the panel in fights wins over Hide in combat
-- (General > Visibility's HUD preset "Combat only" writes it into every
-- block): otherwise the panel would be gone in and out of combat.
local hideRow
for _, row in ipairs(PQ.options or {}) do
	if row.key == "hideInCombat" then hideRow = row end
end
Check(hideRow ~= nil and type(hideRow.disabled) == "function" and hideRow.disabled() == nil,
	"with Show: Always, \"Hide in combat\" can be changed")
for _, rule in ipairs({ "combat", "combatOrTarget" }) do
	PQ.db.visibility.show = rule
	PQ:OnProfileChanged()
	Settle()
	FightStarts()
	Settle()
	Check(panel:IsShown(), "Show: " .. rule .. ": the panel stays in the fight")
	Check(hideRow and type(hideRow.disabled()) == "string", "Show: " .. rule .. ": the switch is grayed and says why")
	FightEnds()
	Settle()
end
PQ.db.visibility.show = "always"
PQ:OnProfileChanged()
Settle()
FightStarts()
Check(not panel:IsShown(), "Show: Always again: the panel steps aside in the fight")
FightEnds()
Settle()

-- A reload in a fight: the module starts at login while the lockdown is on,
-- and no PLAYER_REGEN_DISABLED comes.
E:SetModuleEnabled("PartyQuests", false)
Settle()
Check(not panel:IsShown(), "module off: no panel")
PQ.db.enabled = true
lockdown = true
E:EnableModules()
Settle()
Check(PQ.active and not panel:IsShown(), "started in a fight (a reload): the panel waits")
FightEnds()
Settle()
Check(panel:IsShown(), "and shows when the fight ends")

-- Switched on from the options in a fight: EldoUI turns the module on when
-- the fight ends (Core/Modules.lua), and the panel shows then.
E:SetModuleEnabled("PartyQuests", false)
Settle()
FightStarts()
E:SetModuleEnabled("PartyQuests", true)
Settle()
Check(not PQ.active and not panel:IsShown(), "switched on in a fight: nothing yet")
FightEnds()
Settle()
Check(PQ.active and panel:IsShown(), "the fight ends: the module runs and the panel shows")

---------------------------------------------------------------------------
-- The minimap button
---------------------------------------------------------------------------
local button = _G.EldoUI_PartyQuestsMinimapButton
Check(button ~= nil and button == PQ.minimapButton, "the minimap button is made")
if button then
	local bin = _G.EldoUI_ButtonBin
	-- A button that registered for clicks takes them, as in the game.
	rawset(button, "IsMouseClickEnabled", function() return true end)
	Check(button:IsShown(), "the button shows")
	Check(button:GetParent() == bin, "the bin gathers it")
	local order = minimap.Bin.Visible()
	Check(order[1] == _G.EldoUI_MinimapButton and order[2] == button, "in the bin right after EldoUI's own button")
	local manage
	for _, option in ipairs(minimap.options or {}) do
		if option.key == "binManage" then manage = option end
	end
	local function ManageNames(text)
		local values = manage and type(manage.values) == "function" and manage.values() or {}
		for _, entry in pairs(values) do
			if type(entry) == "string" and entry:find(text, 1, true) then return true end
			if type(entry) == "table" then
				for _, value in pairs(entry) do
					if type(value) == "string" and value:find(text, 1, true) then return true end
				end
			end
		end
		return false
	end
	Check(ManageNames("Party Quests: in the bin"), "\"Manage buttons\" names it \"Party Quests\"")

	local gray
	rawset(button.icon, "SetDesaturated", function(_, value) gray = value and true or false end)
	local function Click(mouse)
		button:GetScript("OnClick")(button, mouse or "LeftButton")
		local onMouseUp = button:GetScript("OnMouseUp")
		if onMouseUp then onMouseUp(button, mouse or "LeftButton") end
	end

	button:GetScript("OnEnter")(button)
	Check(TooltipHas("Party Quests") and TooltipHas("hide the Party Quests panel"), "the tooltip offers to hide the panel")
	Check(TooltipHas("Ctrl"), "the tooltip names Ctrl-click for the setting")

	Click()
	Settle()
	Check(PQ.db.panel == false and not panel:IsShown(), "a click turns the panel off")
	Check(gray == true, "off, the icon is gray")
	Check(TooltipHas("show the Party Quests panel"), "after the click the tooltip offers to show it")
	Click()
	Settle()
	Check(PQ.db.panel == true and panel:IsShown(), "the next click shows it again")
	Check(gray == false, "on, the icon is in color")

	-- A fight changes nothing on the minimap; an open tooltip is written again.
	local applies = 0
	local ApplyOwnButton = minimap.ApplyOwnButton
	minimap.ApplyOwnButton = function(...)
		applies = applies + 1
		return ApplyOwnButton(...)
	end
	button:GetScript("OnEnter")(button)
	FightStarts()
	Check(TooltipHas("Hidden while you are in combat"), "the tooltip open when a fight starts says the panel is away for it")
	FightEnds()
	Check(not TooltipHas("Hidden while you are in combat"), "and no longer once the fight is over")
	Check(applies == 0, "a fight lays out no minimap button (" .. applies .. ")")
	minimap.ApplyOwnButton = ApplyOwnButton

	-- In a fight: the click is the choice for after the fight.
	FightStarts()
	button:GetScript("OnEnter")(button)
	Check(TooltipHas("Hidden while you are in combat"), "in a fight the tooltip says the panel is away for it")
	Click()
	FightEnds()
	Settle()
	Check(PQ.db.panel == false and not panel:IsShown(), "turned off in a fight: off after it")
	FightStarts()
	Click()
	Check(not panel:IsShown(), "turned on in a fight: still hidden while it lasts")
	FightEnds()
	Settle()
	Check(PQ.db.panel == true and panel:IsShown(), "and shows when it ends")

	-- Out of a group the tooltip says when it shows.
	inGroup = false
	World.Fire("GROUP_LEFT")
	Settle()
	button:GetScript("OnEnter")(button)
	Check(TooltipHas("It shows while you are in a group."), "out of a group the tooltip says when the panel shows")
	inGroup = true
	World.Fire("GROUP_ROSTER_UPDATE")
	Settle()

	-- Its box is in the Group frames group, which no right-click menu hides
	-- (Core/Hideable.lua), so only the switch hides the panel for good.
	Check(E:HideExclusion("EldoUI_PartyQuests") == "group", "the panel has no right-click Hide that the button would not see")

	-- /eui party in a fight says that the panel waits for its end.
	PQ:TogglePanel()
	Settle()
	FightStarts()
	local count = #printed
	_G.SlashCmdList.ELDOUI("party")
	Check(PQ.db.panel == true and PrintedSince(count, "Party Quests panel on"), "/eui party in a fight turns the panel on")
	Check(PrintedSince(count, "Hidden while you are in combat"), "and says it waits for the end of the fight")
	FightEnds()
	Settle()
	Check(panel:IsShown(), "after the fight it shows")

	-- Ctrl-click is the options link, not a toggle.
	local ctrl = _G.IsControlKeyDown
	rawset(_G, "IsControlKeyDown", function() return true end)
	local opened = false
	local open = E.OpenConfigFromLink
	E.OpenConfigFromLink = function() opened = true end
	Click()
	rawset(_G, "IsControlKeyDown", ctrl)
	E.OpenConfigFromLink = open
	Check(PQ.db.panel == true, "Ctrl-click leaves the panel alone")
	Check(opened, "Ctrl-click opens the setting")

	-- The button goes with its switch and the module, and comes back.
	PQ.db.minimapButton = false
	PQ:OnProfileChanged()
	Settle()
	Check(not button:IsShown(), "\"Minimap button\" off: no button")
	Check(panel:IsShown(), "the panel itself stays")
	PQ.db.minimapButton = true
	PQ:OnProfileChanged()
	Settle()
	Check(button:IsShown() and button:GetParent() == bin, "switch on: the button is back in the bin")

	E:SetModuleEnabled("PartyQuests", false)
	Settle()
	Check(not button:IsShown(), "Party Quests module off: no button")
	E:SetModuleEnabled("PartyQuests", true)
	Settle()
	Check(button:IsShown() and button:GetParent() == bin, "Party Quests module on: the button is back in the bin")

	E:SetModuleEnabled("Minimap", false)
	Settle()
	Check(not button:IsShown(), "Minimap module off: no button")
	E:SetModuleEnabled("Minimap", true)
	Settle()
	Check(button:IsShown(), "Minimap module on: the button is back")
end

-- The options page has both switches.
local keys = {}
for _, row in ipairs(PQ.options or {}) do
	if row.key then keys[row.key] = row end
end
Check(keys.hideInCombat ~= nil and keys.hideInCombat.type == "toggle", "the options page has \"Hide in combat\"")
Check(keys.minimapButton ~= nil and keys.minimapButton.type == "toggle", "the options page has \"Minimap button\"")

PQ.Cards = Cards

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for index = 1, math.min(#errors, 20) do print("  " .. errors[index]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
