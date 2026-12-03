-- Summon requests and the group locations the game reports.
local _, E = ...
local L, Kit = E.L, E.UIKit
local M = E:GetModule("RaidTools")
local Read = E.PlainCall

local REQUESTS = { ["123"] = true, summon = true, ["sum pls"] = true, ["summon pls"] = true,
	["summon please"] = true, ["summon tak"] = true }
local CHAT = { "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER" }
local ROSTER = { "GROUP_ROSTER_UPDATE", "GROUP_JOINED", "GROUP_LEFT", "ZONE_CHANGED_NEW_AREA",
	"UNIT_CONNECTION", "BAG_UPDATE_DELAYED" }
local requestTimes = {}
local owner = {}
local window

local function Text(value)
	value = E.Plain(value)
	if type(value) == "string" and value ~= "" then return value end
end

local function MapID(value)
	value = E.Plain(value)
	if type(value) == "number" and value > 0 and value < math.huge and value % 1 == 0 then return value end
end

-- Resolve submaps and multiple floors to a shared zone or dungeon map.
-- An unavailable map is kept unknown.
local function PartyPlace(unit)
	local api, types = C_Map, Enum and Enum.UIMapType
	if not (api and types) then return end
	local id = MapID(Read(api.GetBestMapForUnit, unit))
	local place, name
	for _ = 1, 8 do
		if not id then return end
		local info = Read(api.GetMapInfo, id)
		if type(info) ~= "table" or (canaccesstable and not canaccesstable(info)) then return end
		local kind = E.Plain(info.mapType)
		if type(kind) ~= "number" then return end
		if kind == types.Zone then
			if place then return place, name end
			return id, Text(info.name)
		end
		if kind == types.Dungeon then place, name = id, Text(info.name) end
		local parent = E.Plain(info.parentMapID)
		if parent == 0 then return place, name end
		id = MapID(parent)
	end
end

local function GroupRoster()
	local group = {}
	if Read(IsInGroup) ~= true then return group end
	local raid = Read(IsInRaid)
	if type(raid) ~= "boolean" then return group end
	local count = Read(raid and GetNumGroupMembers or GetNumSubgroupMembers)
	if type(count) ~= "number" or count < 1 or count > 40 or count % 1 ~= 0 then return group end
	local ownGUID = Text(Read(UnitGUID, "player"))
	if not ownGUID then return group end
	local ownPlace
	if raid then ownPlace = Text(Read(GetRealZoneText)) else ownPlace = PartyPlace("player") end
	for index = 1, count do
		local unit = (raid and "raid" or "party") .. index
		local guid = Text(Read(UnitGUID, unit))
		local name = guid and guid ~= ownGUID and Text(Read(E.DisplayName, E, unit))
		if name then
			local _, class, zone, online
			local place
			if raid then
				_, _, _, _, _, class, zone, online = E.PlainCallEach(GetRaidRosterInfo, index)
				zone = Text(zone)
				place = zone
			else
				_, class = E.PlainCallEach(UnitClass, unit)
				online = Read(UnitIsConnected, unit)
				place, zone = PartyPlace(unit)
			end
			local together
			if ownPlace and place then together = ownPlace == place end
			group[guid] = { name = name, class = Text(class), zone = zone, online = online, together = together }
		end
	end
	return group
end

local function ShowShards()
	local _, class = E.PlainCallEach(UnitClass, "player")
	local power = class == "WARLOCK" and E:GetModule("ClassPower")
	local count = power and Read(C_Item and C_Item.GetItemCount, power.SOUL_SHARD)
	if type(count) ~= "number" or count < 0 or count >= math.huge or count % 1 ~= 0 then return "" end
	local text = L["Soul Shards: %d"]:format(count)
	if count < (tonumber(M.db.summonShardWarning) or 2) then return E:StatusText("bad", text) end
	return text
end

local function ByRequest(a, b)
	if a.requested ~= b.requested then
		if not a.requested then return false end
		if not b.requested then return true end
		return a.requested < b.requested
	end
	return a.name < b.name
end

local function Refresh(group)
	if not (window and window:IsShown()) then return end
	if not M.active or Read(IsInGroup) ~= true then window:Hide(); return end
	group = group or GroupRoster()
	if not M.db.summonRequests then wipe(requestTimes) end
	for guid in pairs(requestTimes) do
		if not group[guid] or group[guid].together then requestTimes[guid] = nil end
	end
	local rows = {}
	for guid, member in pairs(group) do
		member.requested = requestTimes[guid]
		if member.together == false or member.requested then rows[#rows + 1] = member end
	end
	table.sort(rows, ByRequest)
	window.footerText:SetText(ShowShards())
	window.list:SetData(rows)
end

local function OnRequest(_, _, text, ...)
	-- The 12th argument is the sender GUID. Match an actual member rather
	-- than the display name or guessing a realm from the chat text.
	if not M.db.summonRequests or Read(C_ChatInfo and C_ChatInfo.InChatMessagingLockdown) ~= false then return end
	text = Text(text)
	if not text or #text > 32 or not REQUESTS[strtrim(text):lower():gsub("%s+", " ")] then return end
	local guid = Text(select(11, ...))
	if not guid or requestTimes[guid] then return end
	local group = GroupRoster()
	local member = group[guid]
	if not member or member.together then return end
	requestTimes[guid] = GetTime()
	Refresh(group)
end

local function OnRoster(_, event)
	if event == "GROUP_JOINED" or event == "GROUP_LEFT" then wipe(requestTimes) end
	if event == "GROUP_LEFT" then window:Hide(); return end
	Refresh()
end

local function DrawRow(row, member)
	local zone = member.zone or L["Location unknown"]
	local status
	if member.online == true then status = L["Online"] end
	if member.online == false then status = L["Offline"] end
	local request
	if member.requested then
		local elapsed = math.max(0, math.floor((GetTime() - member.requested) / 60))
		request = L["Requested %d min ago"]:format(elapsed)
	end
	row:SetRow({ name = member.name, class = member.class,
		sub = status and (zone .. " · " .. status) or zone, statusText = request })
end

local function OpenWindow()
	local win = Kit.CreateToolWindow("EldoUI_SummonRoster", {
		title = L["Summon list"], width = 490, height = 380, footer = 30, strata = "DIALOG",
	})
	win.list = Kit.CreateList(win.content, Kit.ListRow2Template({ update = DrawRow }))
	win.list:SetAllPoints()
	win.list:SetEmpty(L["No summon requests or members in a different known location."])
	win:HookScript("OnShow", function(self)
		for _, event in ipairs(CHAT) do E:RegisterEvent(event, OnRequest, owner) end
		for _, event in ipairs(ROSTER) do E:RegisterEvent(event, OnRoster, owner) end
		E:RegisterEvent("PLAYER_LEAVING_WORLD", function() self:Hide() end, owner)
		self.refreshTicker = C_Timer.NewTicker(4, function() Refresh() end)
		Refresh()
	end)
	win:HookScript("OnHide", function(self)
		if self.refreshTicker then self.refreshTicker:Cancel(); self.refreshTicker = nil end
		for _, event in ipairs(CHAT) do E:UnregisterEvent(event, owner) end
		for _, event in ipairs(ROSTER) do E:UnregisterEvent(event, owner) end
		E:UnregisterEvent("PLAYER_LEAVING_WORLD", owner)
		wipe(requestTimes)
		self.list:SetData({})
	end)
	return win
end

function M:CloseSummonRoster()
	if window then window:Hide() end
end

function M:ToggleSummonRoster()
	if not self.active then return E:Print(E:ModuleOffHint("RaidTools")) end
	if Read(IsInGroup) ~= true then return E:Print(L["Join a group to open the summon list."]) end
	window = window or OpenWindow()
	window:SetShown(not window:IsShown())
end

E:OnThemeChanged("summonRoster", function() Refresh() end)
hooksecurefunc(E, "RefreshNames", function() Refresh() end)
E:AddCommand("summon", "open the summon list", function() M:ToggleSummonRoster() end, "Tools")
