-- Offline test: small fixes taken over by hand from EldoUI 0.8.0004 to
-- 0.8.2000 (issues #77 to #79). Run from the repository root:
--   lua5.1 tools/qol/test_eldoui_082_fixes.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua).
-- Checked:
--   * Action bars: LibActionButton's round icon mask and its own places for
--     the cooldown and the highlights do not come back on a flat button.
--   * Info Bar: the secure buttons over the blocks go with a hidden bar;
--     friends and group members coming online redraw the block; a new level
--     shows at once; the session time is the one of the session rates; done
--     quests; the zone's PvP status; both profession slots; whole faction
--     names; the calendar is asked for; the watched currencies.
--   * Cooldowns that started before the game's 32-bit clock turned over.
--   * Characters on another ruleset are named by it, not by a realm code.
--   * Friends: a friend request where the game has them.
--   * Vendors: guild repairs report what the bank paid, and a bag set to
--     "Ignore for selling junk" is left alone.
--   * Items the game never disenchants have no disenchant value.
--   * Macros and chat: "%" in a macro line, brackets in an address.
--   * Quests that flag you for PvP are not accepted for you.
--   * Micro menu box at the game's own menu size; fishing lures and sound.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/qol/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
World.Install()

World.phase = "load"
World.LoadAddOn("EldoUI")
local E = World.addons.EldoUI.ns
-- The quest handlers, as the Convenience module registers them.
local questEvent
hooksecurefunc(E:GetModule("QoL"), "RegisterEvent", function(_, event, fn)
	if event == "QUEST_DETAIL" then questEvent = fn end
end)
World.phase = "PLAYER_LOGIN"
World.loggedIn = true
World.Fire("PLAYER_LOGIN")
World.phase = "PLAYER_ENTERING_WORLD"
World.Fire("PLAYER_ENTERING_WORLD", true, false)
World.phase = "timers"
World.RunTimers(5)
World.phase = "test"

-- Replaces owner[name] with fn while body runs.
local function With(owner, values, body)
	local old = {}
	for name, value in pairs(values) do
		old[name] = rawget(owner, name)
		rawset(owner, name, value)
	end
	local ok, err = pcall(body)
	for name in pairs(values) do rawset(owner, name, old[name]) end
	if not ok then Check(false, tostring(err)) end
end

-- A tooltip that keeps its lines: { "left = right" }.
local function Tip()
	local lines = {}
	local tip = setmetatable({ lines = lines }, { __index = function() return function() end end })
	function tip:AddLine(text) lines[#lines + 1] = tostring(text) end
	function tip:AddDoubleLine(left, right) lines[#lines + 1] = tostring(left) .. " = " .. tostring(right) end
	function tip:Text() return table.concat(lines, "\n") end
	return tip
end
local function Plain(text) return (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Has(text, part) return Plain(text):find(part, 1, true) ~= nil end

local now = 50 * 86400
local Game = { GetTime = function() return now end }

---------------------------------------------------------------------------
-- Action bars: the flat look after LibActionButton drew the action
---------------------------------------------------------------------------
do
	local AB = E:GetModule("ActionBars")
	local button = AB.bars[1].buttons[1]
	for _, key in ipairs({ "SlotBackground", "HighlightTexture", "CheckedTexture", "NormalTexture", "IconMask" }) do
		if not rawget(button, key) then rawset(button, key, button:CreateTexture()) end
	end
	rawset(button, "SetNormalAtlas", function() end)
	rawset(button, "GetTexture", function() return 134400 end)
	rawset(button, "MasqueSkinned", false)
	local masked
	rawset(button.icon, "AddMaskTexture", function() masked = true end)
	rawset(button.icon, "RemoveMaskTexture", function() masked = false end)
	AB:StyleButton(button, 48, 48, AB.db.bars[1])
	local placed
	rawset(button.cooldown, "SetAllPoints", function(_, to) placed = to end)
	local ok, err = pcall(button.UpdateAction, button, true)
	Check(ok, "action bars: " .. tostring(err))
	Check(masked == false, "action bars: the round mask does not come back on a flat button")
	Check(placed == button.icon, "action bars: the cooldown covers the icon again")
end

---------------------------------------------------------------------------
-- Info Bar
---------------------------------------------------------------------------
local Bar = E.modules.InfoBar
local Blocks = E.dataTexts
do
	Bar:SyncSecureOverlays()
	local function Clickable()
		for _, overlay in pairs(Bar.overlays) do
			if overlay:IsShown() and overlay.mouseOn then return true end
		end
		return false
	end
	Check(Clickable(), "info bar: a block has its secure button")
	E:SetHidden("EldoUI_InfoBar", true)
	for _ = 1, 20 do Bar:TickHolders(0.1) end
	Check(not Clickable(), "info bar: a hidden bar leaves no secure button behind")
	E:SetHidden("EldoUI_InfoBar", false)
	for _ = 1, 20 do Bar:TickHolders(0.1) end
	Check(Clickable(), "info bar: shown again, the secure button is back")

	local events = {}
	for _, event in ipairs(Blocks.Friends.events) do events[event] = true end
	Check(events.BN_FRIEND_ACCOUNT_ONLINE and events.BN_FRIEND_ACCOUNT_OFFLINE, "info bar: Battle.net friends coming and going redraw the block")
	local unit, every = {}, {}
	local holder = { RegisterUnitEvent = function(_, event, who) unit[event] = who end, RegisterEvent = function(_, event) every[event] = true end }
	if Bar.ListenTo then
		Bar.ListenTo(holder, "UNIT_CONNECTION")
		Bar.ListenTo(holder, "UNIT_AURA")
	end
	Check(every.UNIT_CONNECTION and unit.UNIT_AURA == "player", "info bar: UNIT_CONNECTION is heard for the whole group, the rest for you")

	-- A new level: the block asks again on the next frame.
	local level, seen = 20, {}
	With(_G, { UnitLevel = function() return level end }, function()
		local original = Blocks.Level and Blocks.Level.text
		local bar = Bar.bars[1]
		local asked = bar.buttons[1]
		local name, text = asked.dataName, nil
		local definition = E.dataTexts[name]
		local oldText, oldEvents = definition.text, definition.events
		definition.text = function() text = UnitLevel("player"); seen[#seen + 1] = text; return tostring(text) end
		definition.events = { "PLAYER_LEVEL_UP" }
		asked:Show()
		bar:GetScript("OnEvent")(bar, "PLAYER_LEVEL_UP", 21)
		level = 21
		World.RunTimers(1)
		Check(seen[#seen] == 21, "info bar: the new level shows at once, not the old one (" .. tostring(seen[#seen]) .. ")")
		definition.text, definition.events = oldText, oldEvents
		if original then Check(Blocks.Level.text == original, "info bar: test left the block as it was") end
	end)

	-- Session time and played time.
	With(_G, Game, function()
		local elapsed = E.PlayRates.Elapsed
		E.PlayRates.Elapsed = function() return 7200 end
		Check(Has(Blocks.Played.text(), E:FormatDuration(7200, "long")), "info bar: the session time is the one of the session rates (" .. Plain(Blocks.Played.text()) .. ")")
		E.PlayRates.Elapsed = elapsed
		World.Fire("TIME_PLAYED_MSG", 360000, 7200)
		now = now + 3600
		World.Fire("PLAYER_LEVEL_UP", 21)
		local tip = Tip()
		Blocks.Played.tooltip(tip)
		local zero, total = E:FormatDuration(0, "long"), E:FormatDuration(363600, "long")
		Check(Has(tip:Text(), total) and Has(tip:Text(), "= " .. zero), "info bar: a new level starts its played time at zero, the total goes on:\n" .. Plain(tip:Text()))
	end)

	-- Quests: what is done, and how many more there are.
	local quests = {}
	for index = 1, 23 do quests[index] = { title = "Quest " .. index, questID = index, level = 10 } end
	With(C_QuestLog, { GetNumQuestLogEntries = function() return #quests, #quests end, GetInfo = function(index) return quests[index] end,
		IsComplete = function(id) return id == 2 end }, function()
		local tip = Tip()
		Blocks.Quests.tooltip(tip)
		Check(Has(tip:Text(), "Quest 2 = done") and Has(tip:Text(), "Quest 1 = 10"), "info bar: a finished quest says so")
		Check(Has(tip:Text(), "and 3 more"), "info bar: the list says how many quests it leaves out")
	end)

	-- The zone's PvP status in the game's words.
	With(_G, { FREE_FOR_ALL_TERRITORY = "(PvP Area)", FACTION_CONTROLLED_TERRITORY = "(%s Territory)" }, function()
		local kind, faction = "arena", nil
		With(C_PvP, { GetZonePVPInfo = function() return kind, false, faction end }, function()
			local tip = Tip()
			Blocks.Zone.tooltip(tip)
			Check(Has(tip:Text(), "Status = PvP Area"), "info bar: a free-for-all area in the game's words:\n" .. Plain(tip:Text()))
			kind, faction = "hostile", "Horde"
			tip = Tip()
			Blocks.Zone.tooltip(tip)
			Check(Has(tip:Text(), "Status = Horde Territory"), "info bar: an enemy zone names the faction")
		end)
	end)

	-- Professions: the second slot alone, and none at all.
	local first, second = nil, 7
	With(_G, { GetProfessions = function() return first, second end, GetProfessionInfo = function() return "Skinning", 1, 40, 75 end }, function()
		Check(Has(Blocks.Profession.text(), "Skinning 40/75"), "info bar: a profession in the second slot shows")
		second = nil
		local tip = Tip()
		Blocks.Profession.tooltip(tip)
		Check(Has(tip:Text(), "None learned"), "info bar: no profession is said, not left empty")
	end)

	-- A block's name stands once, in the bar and in the tooltip.
	for _, name in ipairs({ "LootGuide", "Attunements", "Training", "Instances", "Streamer", "Zone" }) do
		local tip = Tip()
		tip.SetText = function(_, text) tip:AddLine(text) end
		Bar.TooltipLines(tip, name, Blocks[name], false)
		Check(tip.lines[1] and Plain(tip.lines[1]) ~= Plain(tip.lines[2] or ""), "info bar: one title in the tooltip of " .. name .. ":\n" .. Plain(tip:Text()))
	end
	local label = Blocks.Rolls.label
	if type(label) == "function" then label = label() end
	Check(label == nil, "info bar: \"No rolls\" stands without the label \"Rolls\"")

	-- The calendar is asked for once, out of combat.
	local Cal, opened = Bar.calendar, 0
	rawset(_G, "C_Calendar", rawget(_G, "C_Calendar") or {})
	With(C_Calendar, { OpenCalendar = function() opened = opened + 1 end }, function()
		if Cal.Request then
			Cal.requested = nil
			With(_G, { InCombatLockdown = function() return true end }, function() Cal.Request() end)
			Check(opened == 0, "info bar: the calendar is not asked for in combat")
			Cal.Request()
			Cal.Request()
		end
		Check(opened == 1, "info bar: the calendar is asked for once (" .. opened .. ")")
	end)
end

---------------------------------------------------------------------------
-- Cooldowns and the 32-bit clock; characters on another ruleset
---------------------------------------------------------------------------
do
	local Store = E.Characters
	With(_G, Game, function()
		local start = now - 3600
		With(C_Item, { GetItemCount = function() return 1 end }, function()
			With(C_Container, { GetItemCooldown = function() return start, 259200, 1 end }, function()
				local function Left()
					Store.Scan.itemCooldowns()
					return Store:Me().cooldowns["item:15846"].readyAt - time()
				end
				local normal = Left()
				Check(math.abs(normal - 255600) <= 2, "cooldowns: three days less an hour (" .. normal .. ")")
				start = start + 2 ^ 32 / 1000
				Check(math.abs(Left() - normal) <= 2, "cooldowns: the same with a start from before the clock turned over (" .. Left() .. ")")
			end)
		end)
	end)

	local me = Store:Me()
	local label = Store.RealmLabel
	Check(label and label({ realm = "Code 1", realmKey = me.realmKey }) == nil, "characters: one on your ruleset needs no name for it")
	Check(label and label({ realm = me.realm, realmKey = "Hardcore" }) == "Hardcore", "characters: another ruleset is named, not the realm code")
end

---------------------------------------------------------------------------
-- Friend requests
---------------------------------------------------------------------------
do
	local sent, added, title, legacy = 0, 0, true, false
	rawset(_G, "C_BattleNet", rawget(_G, "C_BattleNet") or {})
	With(C_BattleNet, { AreTitleFriendsEnabled = function() return title end, SendTitleFriendInviteByName = function() sent = sent + 1 end }, function()
		With(C_FriendList, { AddFriend = function() added = added + 1 end, IsLegacyFriendSystemEnabled = function() return legacy end }, function()
			local Social = E.modules.Social
			local entry = { name = "Ayla" }
			local named = Social.GroupedName
			Social.GroupedName = function(who) return who.name end
			Social:AddGroupedFriend(entry)
			Check(sent == 1 and added == 0, "friends: a friend request where the game has them")
			title, legacy = false, true
			Social:AddGroupedFriend(entry)
			Check(sent == 1 and added == 1, "friends: the old friends list otherwise")
			legacy = false
			Check(Social:AddGroupedFriend(entry) == false and added == 1, "friends: neither of them: the player hears that nothing happened")
			Social.GroupedName = named
		end)
	end)
end

---------------------------------------------------------------------------
-- Vendors
---------------------------------------------------------------------------
do
	local Shop = E.modules.Merchant
	local cost, damage, purse, said, calls = 1000, 1000, 5000, {}, {}
	local limit, held, covers = -1, 400, true
	local print_ = Shop.Print
	Shop.Print = function(_, text) said[#said + 1] = Plain(text) end
	local mode, summary, active = Shop.db.autoRepair, Shop.db.summary, Shop.active
	Shop.db.autoRepair, Shop.db.summary, Shop.active = "guild", true, true
	local noBank, money = E.NoGuildBank, E.EconomyMoney
	E.NoGuildBank = function() return false end
	E.EconomyMoney = function(_, copper) return tostring(copper) end
	With(_G, { IsInGuild = function() return true end, CanGuildBankRepair = function() return true end, CanMerchantRepair = function() return true end,
		GetGuildBankWithdrawMoney = function() return limit end, GetGuildBankMoney = function() return held end, GetMoney = function() return purse end,
		GetRepairAllCost = function() return damage, damage > 0 end,
		RepairAllItems = function(guild)
			calls[#calls + 1] = guild and "guild" or "own"
			if not guild or covers then damage = 0 end
		end }, function()
		local function Visit()
			damage, said, calls = cost, {}, {}
			Shop.guildRepair, Shop.repairPending = nil, nil
			Shop:Repair()
			World.RunTimers(8)
			return table.concat(calls, ","), table.concat(said, " / ")
		end
		local did, text = Visit()
		Check(did == "guild" and text == "Repaired for 400 (guild bank). / Repaired for 600.", "vendors: the bank gives what it has, and the message says so: " .. did .. ": " .. text)
		limit, held = 300, 5000
		did, text = Visit()
		Check(did == "guild" and text == "Repaired for 300 (guild bank). / Repaired for 700.", "vendors: your daily limit counts: " .. did .. ": " .. text)
		limit = 5000
		did, text = Visit()
		Check(did == "guild" and text == "Repaired for 1000 (guild bank).", "vendors: all from the bank: " .. did .. ": " .. text)
		covers = false
		did, text = Visit()
		Check(did == "guild,own" and text == "Repaired for 1000.", "vendors: a bank that pays nothing: own gold, and no word of the bank: " .. did .. ": " .. text)
		limit = 0
		did, text = Visit()
		Check(did == "own", "vendors: no right to repair from the bank: own gold at once")
	end)
	Shop.Print, E.NoGuildBank, E.EconomyMoney = print_, noBank, money
	Shop.db.autoRepair, Shop.db.summary, Shop.active = mode, summary, active

	-- A bag left out of the game's own junk sale.
	local bags = E.BagCache
	local off = {}
	With(Enum, { BagSlotFlags = { ExcludeJunkSell = 64 }, ItemQuality = { Poor = 0 }, ItemClass = { Weapon = 2, Armor = 4 } }, function()
		With(C_Container, { GetBackpackSellJunkDisabled = function() return off[0] or false end, GetBagSlotFlag = function(bag) return off[bag] or false end }, function()
			With(bags, { BagIDs = function() return { 0, 1 } end, NumSlots = function() return 1 end,
				Info = function(_, bag) return { itemID = 100 + bag, quality = 0, hasNoValue = false, hyperlink = "item:" .. (100 + bag), stackCount = 1 } end }, function()
				With(C_Item, { GetItemInfo = function(item) return "Junk", item, 0, 1, 1, "", "", 1, "", 1, 5, 15 end,
					GetItemInfoInstant = function() return 1, "", "", "", 1, 15 end }, function()
					Check(#Shop.JunkSlots(true) == 2, "vendors: gray items in both bags are sold (" .. #Shop.JunkSlots(true) .. ")")
					off[1] = true
					Check(#Shop.JunkSlots(true) == 1, "vendors: a bag ignored for selling junk is left alone")
					off[0] = true
					Check(#Shop.JunkSlots(true) == 0, "vendors: the backpack as well")
				end)
			end)
		end)
	end)

	local Auction = E.modules.Auction
	With(Enum, { ItemClass = { Weapon = 2, Armor = 4 } }, function()
		With(C_Item, { GetItemInfo = function(item) return "Thing", item, 3, 60, 60, "", "", 1, "", 1, 5, 2 end,
			GetItemInfoInstant = function(item) return item end, GetDetailedItemLevelInfo = function() return 60 end }, function()
			Check(Auction:DisenchantResults(2244) ~= nil, "disenchant: a rare weapon has results")
			Check(Auction:DisenchantResults(12185) == nil, "disenchant: one the game never disenchants has none")
		end)
	end)
end

---------------------------------------------------------------------------
-- Macros, chat, quests
---------------------------------------------------------------------------
do
	local Macros = E.Macros
	for _, body in ipairs({ "/cast Foo 20% Bar", "/cast Foo%2 Bar" }) do
		local ok, result = pcall(Macros.Check, Macros, body)
		Check(ok and Has(result.colored[1], body), "macros: \"" .. body .. "\" is checked as it is: " .. tostring(ok and result.colored[1] or result))
	end

	local Chat = E:GetModule("Chat")
	local function Link(text) return Chat.RewriteLine(text):match("|h%[?(.-)%]?|h") end
	Check(Link("see https://en.wikipedia.org/wiki/Mage_(class)") == "https://en.wikipedia.org/wiki/Mage_(class)", "chat: a bracket inside an address belongs to it")
	Check(Link("(see https://a.com/b_(c)).") == "https://a.com/b_(c)", "chat: the one around it does not")
	local right = Chat.db.rightPanel
	Chat.db.rightPanel = true
	Chat:ApplyRightPanel()
	Check(E:IsMoverActive("EldoUI_ChatRight"), "chat: the right window has a box in move mode")
	Chat.db.rightPanel = false
	Chat:ApplyRightPanel()
	-- The offline game runs no scripts when a frame hides.
	local hidden = Chat.rightPanel:GetScript("OnHide")
	if hidden then hidden(Chat.rightPanel) end
	Check(not E:IsMoverActive("EldoUI_ChatRight"), "chat: no box for a right window that is off")
	Chat.db.rightPanel = right

	local QoL = E:GetModule("QoL")
	QoL.db.autoAccept, QoL.db.skipTrivial = true, false
	if not questEvent then QoL:OnDisable(); QoL:OnEnable() end
	local accepted, flags = 0, true
	With(_G, { AcceptQuest = function() accepted = accepted + 1 end, QuestFlagsPVP = function() return flags end, QuestGetAutoAccept = function() return false end,
		UnitIsPlayer = function() return false end, GetQuestID = function() return 5283 end, IsShiftKeyDown = function() return false end }, function()
		if questEvent then questEvent(QoL, "QUEST_DETAIL") end
		Check(accepted == 0, "quests: one that flags you for PvP waits for you")
		flags = false
		if questEvent then questEvent(QoL, "QUEST_DETAIL") end
		Check(accepted == 1, "quests: another one is accepted (" .. accepted .. ")")
	end)
end

---------------------------------------------------------------------------
-- Micro menu and fishing
---------------------------------------------------------------------------
do
	local Micro = E.modules.MicroMenu
	rawset(_G, "MicroMenu", CreateFrame("Frame", nil, UIParent))
	if not Micro.microHolder then Micro:CreateMicroHolder() end
	local holder = Micro.microHolder
	MicroMenu:SetParent(holder)
	do
		local button = CharacterMicroButton or CreateFrame("Button", "CharacterMicroButton", MicroMenu)
		button:SetParent(MicroMenu)
		button:SetSize(32, 40)
		button:Show()
		MicroMenu.GetScale = function() return 1 end
		Micro:PlaceMicroButtons()
		local width = holder:GetWidth()
		MicroMenu.GetScale = function() return 0.7 end
		Micro:PlaceMicroButtons()
		Check(math.abs(holder:GetWidth() - math.max(width * 0.7, 1)) < 0.01 and width > 2, "micro menu: the box follows the game's own menu size (" .. width .. " -> " .. holder:GetWidth() .. ")")
	end

	local Fishing = E.modules.Fishing
	local bonus = {}
	for _, lure in ipairs(Fishing.LURES) do bonus[lure.id] = lure.bonus end
	Check(bonus[291005] == 60 and bonus[268880] == 25, "fishing: the two lures of WoW: Forever")
	local last
	for _, lure in ipairs(Fishing.LURES) do
		Check(not last or lure.bonus <= last, "fishing: the best lure first (" .. lure.id .. ")")
		last = lure.bonus
	end
end

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for index = 1, math.min(#errors, 20) do print("  " .. errors[index]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
