-- Public group listings from chat lines shown by the game.
local _, E = ...
local L, Kit = E.L, E.UIKit
local M, Chat = E:GetModule("Social"), E:GetModule("Chat")
local Call = E.PlainCall
local ID, CHAT_ID = "group-finder", "chat-frames"
local MAX_POSTS, MAX_LINES = 120, 256
local MATCH_HIGHLIGHT_SECONDS = 20
local CHANNELS = { [1] = "general", [2] = "trade", [26] = "looking" }
local INSTANCES = E.zoneData.instances
-- The German short forms and names follow EldoUI_GroupBoard/Catalog.lua,
-- so both boards know the same places (players write them whatever
-- language conUI shows).
local ALIASES = {
	ragefire = { "rfc", "flammenschlund" }, wailing = { "wc", "hdw", "wehklagen", "hohlen des wehklagens" },
	deadmines = { "vc", "todesminen" }, shadowfang = { "sfk", "bsf", "schattenfang", "burg schattenfang" },
	blackfathom = { "bfd", "tsg", "tiefschwarze grotte" }, stockade = { "stocks", "stockades", "verlies" },
	gnomeregan = { "gnomer", "gnomeregan" }, kraul = { "rfk", "kral", "kdk" },
	scarlet = { "sm", "sm gy", "sm lib", "sm arm", "sm cath", "kloster", "scharlachrote kloster", "scharlachroten kloster" },
	downs = { "rfd", "hdk" }, uldaman = { "ulda", "uld" },
	zulfarrak = { "zf", "zulfarrak" }, maraudon = { "mara" }, sunken = { "atal hakkar", "tempel von atalhakkar" },
	brd = { "brd", "brt", "schwarzfelstiefen" },
	brs = { "ubrs", "lbrs", "upper blackrock spire", "lower blackrock spire", "schwarzfelsspitze",
		"untere schwarzfelsspitze", "obere schwarzfelsspitze" },
	diremaul = { "dire maul east", "dire maul west", "dire maul north", "db", "dusterbruch" },
	scholomance = { "scholo" }, stratholme = { "strat", "strath" }, mc = { "mc", "geschmolzener kern" },
	onyxia = { "ony", "onyxia", "onyxias hort" }, bwl = { "bwl", "pechschwingenhort" }, zg = { "zg" },
	aq20 = { "aq20", "ruinen von ahnqiraj" }, aq40 = { "aq40", "tempel von ahnqiraj" }, naxx = { "naxx" },
}
-- These words (and "soger gruppe", "suche gruppe" below) read what other
-- players write in chat, in whatever language they write (English, Danish,
-- German). They do not follow the client's or conUI's language, so they
-- stay. Words are folded (E:FoldText: "benötigt" -> "benotigt"). The German
-- ones follow EldoUI_GroupBoard/Parse.lua.
local PAID = { boost = true, boosting = true, gold = true, guld = true, gdkp = true, paid = true }
local QUEST = { quest = true, quests = true, opgave = true, opgaver = true }
local NEED = { need = true, needs = true, mangler = true, brauche = true, brauchen = true, braucht = true,
	benotigt = true, benotigen = true, suche = true, suchen = true, sucht = true, fehlt = true, fehlen = true }
local ROLE = {
	tank = "tank", tanks = "tank", healer = "healer", healers = "healer", heals = "healer", heal = "healer",
	dps = "damage", damage = "damage",
	heiler = "healer", heilerin = "healer", dd = "damage", dds = "damage", schaden = "damage",
}
-- Small words and counts between a need word and the roles ("need a tank",
-- "need 1 tank", "brauchen noch nen Heiler und 2x DD").
local FILLER = { a = true, one = true, ["and"] = true, ["or"] = true, og = true, x = true,
	und = true, oder = true, noch = true, ein = true, einen = true, eine = true, ne = true, nen = true }
local function Filler(token)
	return FILLER[token] or token:match("^%d+x?$") ~= nil
end
-- German lines without an English marker ("Suche Tank für BRD", "Heiler
-- gesucht", "Heiler sucht Gruppe") are group posts only with a place (or
-- quests) and without a guild word: else "Suche Tank Schild" or guild
-- adverts would be listed.
local SEEK = { suche = true, suchen = true }
local GUILD = { guild = true, gilde = true, members = true, mitglieder = true, raidgilde = true, gildenwerbung = true }
local ROLE_LABEL = { tank = "Tank", healer = "Healer", damage = "Damage" }
local ROLE_ATLAS = { tank = "roleicon-tiny-tank", healer = "roleicon-tiny-healer", damage = "roleicon-tiny-dps" }
local ROLE_ORDER = { "tank", "healer", "damage" }
local state, window, Refresh
local eventOwner = {}
local aliases, longest

local function Words(text)
	return strtrim((E:FoldText(text):gsub("[^%w\128-\255]+", " ")))
end

local function InstanceName(key)
	return L[INSTANCES[key].name]
end

local function PrepareAliases()
	aliases, longest = { dm = false, st = false }, 1
	local function Add(name, key)
		local words = Words(name):gsub("^the ", "")
		if words == "" then return end
		if aliases[words] == nil then
			aliases[words] = key
		elseif aliases[words] ~= key then
			aliases[words] = false
		end
		local _, spaces = words:gsub(" ", "")
		longest = math.max(longest, spaces + 1)
	end
	for key, def in pairs(INSTANCES) do
		Add(def.name, key)
		Add(InstanceName(key), key)
		for _, alias in ipairs(ALIASES[key] or {}) do Add(alias, key) end
	end
end

local function FindActivity(tokens, first)
	local key, ambiguous, quest
	local index = first
	while index <= #tokens do
		local token = tokens[index]
		if PAID[token] then return "other" end
		if QUEST[token] then quest = true end
		local matched = 1
		for size = math.min(longest, #tokens - index + 1), 1, -1 do
			local match = aliases[table.concat(tokens, " ", index, index + size - 1)]
			if match ~= nil then
				if match == false or (key and key ~= match) then ambiguous = true end
				if match then key = match end
				matched = size
				break
			end
		end
		index = index + matched
	end
	if ambiguous then return "other" end
	return key or (quest and "quests" or "other")
end

local function FindRoles(tokens, first, recruiting)
	local roles, asking = {}, recruiting and 3 or 0
	for index = first, #tokens do
		local token = tokens[index]
		if NEED[token] and tokens[index - 1] ~= "no" and tokens[index - 1] ~= "longer" then
			asking = 3
		elseif asking > 0 then
			local role = ROLE[token]
			if role then
				roles[role] = true
				asking = asking - 1
			elseif not Filler(token) then
				asking = 0
			end
		end
	end
	return roles
end

local function Parse(body)
	-- Links and color escapes can introduce words that have no visible role in the message.
	if body:find("[|%c]") then return end
	local words = Words(Chat:WithoutAddresses(body))
	local tokens = {}
	for token in words:gmatch("[^ ]+") do tokens[#tokens + 1] = token end
	local marker = tokens[1]
	local recruiting = marker and (marker == "lfm" or marker:match("^lf%d+m$"))
	local first, german, offered
	if recruiting or marker == "lfg" then first = 2
	elseif words:find("^looking for group ") then first = 4
	elseif words:find("^soger gruppe ") or words:find("^suche gruppe ") or words:find("^suche grp ") then first = 3
	elseif marker and SEEK[marker] then
		-- "Suchen (noch einen / 2) Heiler für ...": a group looking for a role.
		local index = 2
		while tokens[index] and Filler(tokens[index]) do index = index + 1 end
		if ROLE[tokens[index] or ""] then recruiting, first, german = true, 2, true end
	else
		-- Roles first: "Heiler gesucht für BRT", "2x DD gesucht", "Heiler sucht Gruppe".
		local index, found = 1, nil
		while tokens[index] and (ROLE[tokens[index]] or Filler(tokens[index])) do
			if ROLE[tokens[index]] then
				found = found or {}
				found[ROLE[tokens[index]]] = true
			end
			index = index + 1
		end
		if found and tokens[index] == "gesucht" then
			recruiting, first, german, offered = true, index + 1, true, found
		elseif found and tokens[index] == "sucht" and (tokens[index + 1] == "gruppe" or tokens[index + 1] == "grp") then
			first, german = index + 2, true
		end
	end
	if not first then return end
	if german then
		for _, token in ipairs(tokens) do
			if GUILD[token] then return end
		end
	end
	if not tokens[first] then return end
	if not aliases then PrepareAliases() end
	local activity = FindActivity(tokens, first)
	if german and activity == "other" then return end
	local roles = activity ~= "other" and FindRoles(tokens, first, recruiting and not offered) or {}
	for role in pairs(offered or {}) do roles[role] = true end
	return activity, roles
end

local function Enabled()
	return M.active and Chat.active and M.db.groupBoard.enabled == true
		and E:BlizzardAllowed(ID, "improve") and E:BlizzardAllowed(CHAT_ID, "improve")
end

local function Current(owned)
	return owned and owned.db == M.db.groupBoard and owned.chat == Chat.db
		and owned.profile == E.db and owned.character == E.charKey
end

local function Expire(owned, now)
	local minutes = tonumber(owned.db.minutes) or 15
	local cutoff = now - math.max(5, math.min(minutes, 60)) * 60
	local posts = owned.posts
	while posts[#posts] and posts[#posts].time <= cutoff do posts[#posts] = nil end
end

local function Clear()
	if state then state.posts = {} end
	if Refresh then Refresh() end
end

local function SetListening(on)
	if on then
		E:RegisterEvent("IGNORELIST_UPDATE", Clear, eventOwner)
		E:RegisterEvent("CHANNEL_UI_UPDATE", Clear, eventOwner)
		E:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", function()
			if not Chat.PublicChatOpen() then Clear() else Refresh() end
		end, eventOwner)
		E:RegisterEvent("PLAYER_LEVEL_UP", function() Refresh() end, eventOwner)
		E:RegisterEvent("PLAYER_REGEN_DISABLED", function()
			if not state then return end
			for _, post in ipairs(state.posts) do post.recentMatch = nil end
			Refresh()
		end, eventOwner)
	else
		E:UnregisterEvent("IGNORELIST_UPDATE", eventOwner)
		E:UnregisterEvent("CHANNEL_UI_UPDATE", eventOwner)
		E:UnregisterEvent("ADDON_RESTRICTION_STATE_CHANGED", eventOwner)
		E:UnregisterEvent("PLAYER_LEVEL_UP", eventOwner)
		E:UnregisterEvent("PLAYER_REGEN_DISABLED", eventOwner)
	end
	local infoBar = E:GetModule("InfoBar")
	if infoBar and infoBar.active and infoBar.RefreshDataText then infoBar:RefreshDataText("PublicGroupBoard") end
end

function M:SyncGroupBoard()
	if not Enabled() then
		if state then
			state = nil
			if window then window:Hide() end
			SetListening(false)
		end
		return
	end
	local listen = not state
	if not Current(state) then
		state = { db = self.db.groupBoard, chat = Chat.db, profile = E.db, character = E.charKey,
			channels = {}, posts = {}, lines = {}, ring = {}, nextLine = 1 }
		if window then window.activities = {} end
	end
	for zone, key in pairs(CHANNELS) do
		local enabled = state.db[key] == true
		if state.channels[zone] ~= enabled then
			state.channels[zone] = enabled
			state.posts = {}
		end
	end
	if listen then SetListening(true) end
	if Refresh then Refresh() end
end

function Chat:WantsGroupBoard()
	return Current(state) and Enabled()
end

local function Group(post)
	return post.own and "own" or post.activity
end

local function Matches(post, level, role, selection)
	if selection and next(selection) and not selection[Group(post)] then return false end
	local range = INSTANCES[post.activity]
	if state.db.fits and not (range and type(level) == "number" and level >= range.min and level <= range.max) then return false end
	return not state.db.role or post.roles[role] == true
end

local function Avoided(post)
	local notes = E.PlayerNotes
	if not (notes and notes.active and not post.own) then return false end
	local key = notes.CharacterKey(post.sender)
	local record = key and notes:Get(key)
	return type(record) == "table" and record.mark == "avoid"
end

local function OutsideCombat()
	if Call(UnitAffectingCombat, "player") ~= false or type(InCombatLockdown) ~= "function" then return false end
	local ok, locked = pcall(InCombatLockdown)
	return ok and not E.Secret(locked) and not locked
end

local function CueMatch(post)
	if not (state.db.matchCue and INSTANCES[post.activity] and not post.own and Chat.PublicChatOpen() and OutsideCombat()) then return end
	if Avoided(post) or not Matches(post, Call(UnitLevel, "player"), E:GetRoleGroup(), window and window.activities) then return end
	post.recentMatch = true
	Chat:PlayChatAlertSound("eldo:Glass")
end

function Chat:ReadGroupLine(text, args, formatter)
	local owned = state
	if not self:WantsGroupBoard() then return end
	local body, sender, shown, guid, zone, channelSlot, lineID, own =
		self:QualifyPublicChannelLine(text, args, formatter, owned.channels, owned.lines, true)
	if not body then return end
	local channel = self.PublicChatChannel(zone, channelSlot)
	if not channel then return end
	local activity, roles = Parse(body)
	if not activity or state ~= owned or not self:WantsGroupBoard() or not owned.channels[zone] then return end
	local slot = owned.nextLine
	local previous = owned.ring[slot]
	if previous then owned.lines[previous] = nil end
	owned.lines[lineID], owned.ring[slot] = true, lineID
	owned.nextLine = slot % MAX_LINES + 1

	local now, posts = GetTime(), owned.posts
	Expire(owned, now)
	local replaced
	for index, post in ipairs(posts) do
		if post.guid == guid then
			table.remove(posts, index)
			replaced = true
			break
		end
	end
	local post = { text = body, sender = sender, shown = shown, guid = guid, zone = zone,
		channel = channel, own = own, activity = activity, roles = roles, time = now }
	table.insert(posts, 1, post)
	if #posts > MAX_POSTS then posts[#posts] = nil end
	if not replaced then CueMatch(post) end
	Refresh()
end

local function ActivityName(key)
	if key == "quests" then return L["Quests"] end
	if key == "other" then return L["Other"] end
	if key == "own" then return L["Your own lines"] end
	return InstanceName(key)
end

local function ShownSender(post)
	local streamer = E:GetModule("Streamer")
	if streamer and streamer.db and streamer.db.chat and streamer.SenderAlias then
		local alias = streamer:SenderAlias(post.sender, post.guid)
		if alias then return alias end
	end
	return Chat:FormatSenderName(post.shown)
end

local function CanWhisper(post)
	if not (post and post.guid and not post.own and Current(state) and Enabled() and Chat.PublicChatOpen()
		and state.channels[post.zone] and not Chat.PublicChatIgnored(post.guid)) then return false end
	if state.db.hideAvoided and Avoided(post) then return false end
	Expire(state, GetTime())
	for _, current in ipairs(state.posts) do
		if post == current then return true end
	end
	return false
end

local function Draft(post)
	if not CanWhisper(post) then return end
	local message = ""
	if state.db.template then
		message = INSTANCES[post.activity] and L["Hi! Are you still looking for players for %s?"]:format(ActivityName(post.activity))
			or L["Hi! Are you still looking for players?"]
	end
	Call(ChatFrameUtil and ChatFrameUtil.SendTellWithMessage, post.sender, message)
end

local function HideTip(row)
	if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end

local function CreateRow(row)
	row:SetScript("OnClick", function(self) Draft(self.item) end)
	row:HookScript("OnEnter", function(self)
		local post = self.item
		if not (post and post.guid and Chat.PublicChatOpen()) then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		Kit.TipTitle(GameTooltip, ActivityName(post.activity))
		local streamer = E:GetModule("Streamer")
		if not (streamer and streamer.db and streamer.db.chat and streamer.db.streaming) then
			Kit.TipText(GameTooltip, post.text)
		end
		if not post.own then Kit.TipText(GameTooltip, L["Click to open a whisper draft."]) end
		GameTooltip:Show()
	end)
	row:HookScript("OnLeave", HideTip)
	row:HookScript("OnHide", HideTip)
end

local function DrawRow(row, post)
	HideTip(row)
	if post.header then
		row:SetRow({ name = ActivityName(post.header) })
		row:SetSelected(false, post.header)
		return
	end
	local roles, atlas = {}
	for _, role in ipairs(ROLE_ORDER) do
		if post.roles[role] then
			roles[#roles + 1] = L[ROLE_LABEL[role]]
			atlas = atlas or ROLE_ATLAS[role]
		end
	end
	if Avoided(post) then
		table.insert(roles, 1, E:StatusText("bad", L["Avoid"]))
	elseif state.db.matchCue and post.recentMatch and GetTime() - post.time < MATCH_HIGHLIGHT_SECONDS and OutsideCombat() then
		table.insert(roles, 1, E:StatusText("good", L["New match"]))
	end
	local age = math.max(0, math.floor((GetTime() - post.time) / 60))
	local _, class = E.PlainCallAll(GetPlayerInfoByGUID, post.guid)
	if type(class) ~= "string" then class = nil end
	row:SetRow({ name = ShownSender(post), class = class,
		sub = ActivityName(post.activity) .. " · " .. post.channel .. " · " .. L["%d min ago"]:format(age),
		statusText = table.concat(roles, ", ") })
	if atlas and Call(C_Texture and C_Texture.GetAtlasInfo, atlas) then row.icon.icon:SetAtlas(atlas) end
	row:SetSelected(false, post.guid)
end

Refresh = function()
	if not (window and window:IsShown() and Current(state) and Enabled()) then return end
	local rows = {}
	if Chat.PublicChatOpen() then
		Expire(state, GetTime())
		local level, role = Call(UnitLevel, "player"), E:GetRoleGroup()
		local sections, order = {}, {}
		for _, post in ipairs(state.posts) do
			if Matches(post, level, role, window.activities) and not (state.db.hideAvoided and Avoided(post)) then
				local key = Group(post)
				if not sections[key] then
					sections[key] = {}
					order[#order + 1] = key
				end
				table.insert(sections[key], post)
			end
		end
		for _, key in ipairs(order) do
			rows[#rows + 1] = { header = key }
			for _, post in ipairs(sections[key]) do rows[#rows + 1] = post end
		end
		window.list:SetEmpty(L["No matching public group listings yet."])
	else
		state.posts = {}
		window.list:SetEmpty(L["Public group listings paused during a chat restriction."])
	end
	window.fits:SetChecked(state.db.fits)
	window.role:SetChecked(state.db.role)
	window.list:SetData(rows)
end

local function ActivityMenu(_, root)
	root:SetScrollMode(340)
	root:CreateButton(L["All activities"], function() window.activities = {} Refresh() end)
	if not (Current(state) and Enabled() and Chat.PublicChatOpen()) then return end
	local keys = {}
	for key in pairs(INSTANCES) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return ActivityName(a) < ActivityName(b) end)
	for _, key in ipairs({ "quests", "other", "own" }) do keys[#keys + 1] = key end
	for _, key in ipairs(keys) do
		root:CreateCheckbox(ActivityName(key), function() return window.activities[key] == true end, function()
			window.activities[key] = not window.activities[key] or nil
			Refresh()
		end)
	end
end

local function CreateWindow()
	local win = Kit.CreateToolWindow("EldoUI_PublicGroupBoard", { title = L["Group board"], width = 630, height = 420, strata = "DIALOG" })
	window, win.activities = win, {}
	E:BindOptionsLink(win, { page = "module:Social", key = "groupBoard.enabled" })
	win.activity = Kit.Button(win, L["Activities"], 124, 24, function(self) Kit.ContextMenu(self, ActivityMenu) end)
	win.activity:SetPoint("TOPLEFT", win.header, "BOTTOMLEFT", 12, -10)
	win.fits = Kit.Switch(win, { label = L["Fits my level"], onChange = function(on)
		if Current(state) then state.db.fits = on Refresh() end
	end })
	win.fits:SetPoint("LEFT", win.activity, "RIGHT", 18, 0)
	win.role = Kit.Switch(win, { label = L["Needs my role"], onChange = function(on)
		if Current(state) then state.db.role = on Refresh() end
	end })
	win.role:SetPoint("LEFT", win.fits.label, "RIGHT", 18, 0)
	win.list = Kit.CreateList(win, Kit.ListRow2Template({ create = CreateRow, update = DrawRow }))
	win.list:SetPoint("TOPLEFT", win.activity, "BOTTOMLEFT", 0, -8)
	win.list:SetPoint("BOTTOMRIGHT", -12, 12)
	win:HookScript("OnShow", function(self)
		Refresh()
		self.expiryTicker = C_Timer.NewTicker(10, Refresh)
	end)
	win:HookScript("OnHide", function(self)
		if self.expiryTicker then self.expiryTicker:Cancel() self.expiryTicker = nil end
		self.list:SetData({})
	end)
	return win
end

function M:ToggleGroupBoard()
	self:SyncGroupBoard()
	if not state then E:Print(L["Turn on the Group board and enable Improve for Chat and Group finder."]) return end
	local win = window or CreateWindow()
	win:SetShown(not win:IsShown())
end

E:OnThemeChanged("publicGroupBoard", Refresh)
if E.PlayerNotes then
	E.PlayerNotes:OnChanged(Refresh)
	hooksecurefunc(E.PlayerNotes, "OnEnable", Refresh)
	hooksecurefunc(E.PlayerNotes, "OnDisable", Refresh)
end
hooksecurefunc(E, "RefreshNames", Refresh)
hooksecurefunc(E, "SetBlizzardElement", function(_, id)
	if id == ID or id == CHAT_ID then M:SyncGroupBoard() end
end)
hooksecurefunc(Chat, "ApplyMessages", function() M:SyncGroupBoard() end)
hooksecurefunc(Chat, "OnDisable", function() M:SyncGroupBoard() end)
hooksecurefunc(Chat, "ResetFilterDecisions", Clear)

E:AddCommand("lfg", "open the Group board", function() M:ToggleGroupBoard() end, "Tools")
E:RegisterDataText("PublicGroupBoard", {
	title = "Group board", collapseEmpty = true,
	text = function() return Enabled() and L["Group board"] or "" end,
	onClick = function() M:ToggleGroupBoard() end,
	hint = { "Click", "open the Group board" },
})

local function BoardDisabled() return E:BlizzardNeedsReason(ID, "improve") or E:BlizzardNeedsReason(CHAT_ID, "improve") end
M:AddOptions({
	{ type = "header", label = "Group board" },
	{ type = "toggle", key = "groupBoard.enabled", label = "Public chat group listings", disabled = BoardDisabled,
		desc = "Read visible group listings from the public channels you choose." },
	{ type = "execute", label = "Open the Group board", disabled = function() return BoardDisabled() or not M.db.groupBoard.enabled end,
		desc = "Browse public group listings now.",
		func = function() M:ToggleGroupBoard() end },
	{ type = "toggle", key = "groupBoard.looking", label = "Looking for group channel",
		desc = "Include visible listings from Looking For Group." },
	{ type = "toggle", key = "groupBoard.trade", label = "Trade channel",
		desc = "Include visible listings from Trade." },
	{ type = "toggle", key = "groupBoard.general", label = "General channel",
		desc = "Include visible listings from General." },
	{ type = "range", key = "groupBoard.minutes", label = "Listing expiry", unit = "min", min = 5, max = 60, step = 5,
		desc = "How long a listing stays on the board." },
	{ type = "toggle", key = "groupBoard.hideAvoided", label = "Hide players marked Avoid",
		desc = "Hide listings from players you marked Avoid in Player Notes." },
	{ type = "toggle", key = "groupBoard.matchCue", label = "New group match cue",
		desc = "Play a soft sound and mark new dungeon and raid listings that match your filters outside combat." },
	{ type = "toggle", key = "groupBoard.template", label = "Fill in a whisper draft",
		desc = "Click a group listing to open a whisper with a suggested message." },
})
