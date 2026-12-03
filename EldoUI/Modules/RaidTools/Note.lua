-- Raid notes are written and sent by the group leader or an assistant.
local _, E = ...
local L, Kit, Read = E.L, E.UIKit, E.PlainCall
local M = E:GetModule("RaidTools")
local PREFIX, MAX_BYTES, MAX_LINES = "EUI_RAIDNOTE", 224, 12
local MAX_AGE, CLOCK_SLOP = 120, 5
local INSTANCE_GROUP = _G.LE_PARTY_CATEGORY_INSTANCE
local EVENTS = { "GROUP_JOINED", "GROUP_LEFT", "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED" }
local owner = {}
local viewer, editor, note, pending
local generation, joinedAt, sequence = 0, 0, 0
local latestBySender = {}

local function Text(value)
	value = E.Plain(value)
	if type(value) == "string" and value ~= "" then return value end
end

local function Time()
	local now = Read(GetServerTime)
	if type(now) == "number" and now > 0 and now < math.huge then return math.floor(now) end
end

local function Authority(unit, raid)
	local leader = Read(UnitIsGroupLeader, unit)
	if leader == true or not raid then return leader end
	local assistant = Read(UnitIsGroupAssistant, unit)
	if assistant == true or leader == false then return assistant end
end

-- In an instance group the unit tokens and the ordinary group chat can
-- refer to different rosters. Use only an unambiguous party or raid.
local function Group()
	if Read(IsInGroup) ~= true or (INSTANCE_GROUP and Read(IsInGroup, INSTANCE_GROUP) ~= false) then return end
	local raid = Read(IsInRaid)
	if type(raid) ~= "boolean" then return end
	local count = Read(raid and GetNumGroupMembers or GetNumSubgroupMembers)
	if type(count) ~= "number" or count < 1 or count > (raid and 40 or 4) or count % 1 ~= 0 then return end
	local units = {}
	if not raid then units[1] = "player" end
	for index = 1, count do units[#units + 1] = (raid and "raid" or "party") .. index end
	local members, ids = {}, {}
	for _, unit in ipairs(units) do
		local guid = Text(Read(UnitGUID, unit))
		if not guid or members[guid] then return end
		members[guid] = unit
		ids[#ids + 1] = guid
	end
	local player = Text(Read(UnitGUID, "player"))
	if not player or not members[player] or #ids < 2 then return end
	table.sort(ids)
	local channel = raid and "RAID" or "PARTY"
	return { raid = raid, channel = channel, player = player, members = members,
		signature = channel .. ":" .. table.concat(ids, ",") }
end

local function Realm(name)
	return name and name:gsub("%s+", ""):lower()
end

-- Addon chat supplies a transport sender name, not a GUID. Resolve the
-- full name against the whole current roster before trusting a role.
local function MemberForSender(group, sender)
	sender = Text(sender)
	if not sender or #sender > 100 then return end
	local name, realm = sender:match("^([^%-]+)%-(.+)$")
	name, realm = (name or sender):lower(), Realm(realm)
	local unitMatch, guidMatch
	for guid, unit in pairs(group.members) do
		local first, server = E.PlainCallEach(E.UnitNameRealm, E, unit, true)
		first, server = Text(first), Realm(Text(server))
		if not first then return end
		local sameRealm = _G.LE_REALM_RELATION_SAME
		if not server and sameRealm and Read(UnitRealmRelationship, unit) == sameRealm then
			server = Realm(Text(Read(GetNormalizedRealmName)))
		end
		local full = Text(Read(E.UnitWhisperName, E, unit))
		if first:lower() == name or (full and full:lower() == name) then
			if realm and not server then return end
			if not realm or realm == server then
				if unitMatch then return end
				unitMatch, guidMatch = unit, guid
			end
		end
	end
	return unitMatch, guidMatch
end

local function CleanNote(value)
	value = Text(value)
	if not value or #value > MAX_BYTES then return end
	value = strtrim((value:gsub("\r\n", "\n"):gsub("\r", "\n"):gsub("\t", " ")))
	if value == "" or value:find("[%z\001-\008\011-\031\127]") then return end
	local _, breaks = value:gsub("\n", "")
	if breaks >= MAX_LINES then return end
	return value
end

local RAID_ICONS = { star = 1, circle = 2, diamond = 3, triangle = 4, moon = 5, square = 6, cross = 7, skull = 8 }
local function NoteMarkup(text)
	local literal = text:gsub("|", "||")
	return (literal:gsub("{([a-z]+)}", function(mark)
		local icon = RAID_ICONS[mark]
		if icon then return ("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_%d:16:16|t"):format(icon) end
		if mark == "tank" then return L["Tank"] end
		if mark == "healer" then return L["Healer"] end
	end))
end

local function Fit()
	if not viewer then return end
	local area = viewer.area
	area:Update()
	area.child:SetHeight(math.max(1, math.ceil(viewer.note:GetStringHeight()) + 8))
	area:Update()
end

local function Refresh()
	if not viewer or not viewer:IsShown() then return end
	local group = Group()
	local ownCanWrite = group and Authority("player", group.raid) == true
	viewer.write:SetShown(ownCanWrite and true or false)
	local showing = group and note and note.generation == generation and note.channel == group.channel
	viewer.note:SetText(showing and NoteMarkup(note.text) or L["No raid note has been shared in this group."])
	local unit = showing and group.members[note.guid]
	local name = unit and Text(Read(E.DisplayName, E, unit))
	viewer.footerText:SetText(name and L["Note from %s"]:format(name) or "")
	Fit()
end

local function ResetGroup()
	generation = generation + 1
	joinedAt = Time() or 0
	note, pending = nil, nil
	wipe(latestBySender)
	if editor then editor:Hide(); editor.edit:SetText("") end
	Refresh()
end

local function Receive(payload, sender, channel)
	if not M.active or type(payload) ~= "string" or #payload > 254 then return end
	local group = Group()
	if not group or channel ~= group.channel then return end
	local unit, guid = MemberForSender(group, sender)
	if not unit or guid == group.player or Authority(unit, group.raid) ~= true then return end
	local stamp, order, value = payload:match("^N1 (%d+) (%d+)\n(.+)$")
	if not stamp or #stamp > 11 or #order > 5 then return end
	stamp, order, value = tonumber(stamp), tonumber(order), CleanNote(value)
	local now = Time()
	if not now or not value or order < 1 or stamp < joinedAt or stamp < now - MAX_AGE or stamp > now + CLOCK_SLOP then return end
	local previous = latestBySender[guid]
	if previous and (stamp < previous.stamp or stamp == previous.stamp and order <= previous.order) then return end
	if note and stamp < note.stamp then return end
	for id in pairs(latestBySender) do if not group.members[id] then latestBySender[id] = nil end end
	latestBySender[guid] = { stamp = stamp, order = order }
	note = { text = value, guid = guid, stamp = stamp, generation = generation, channel = channel }
	Refresh()
end

local function Send(dialog)
	local group, stamp = Group(), Time()
	if not M.active or not group or Authority("player", group.raid) ~= true then
		dialog:SetText(L["Only the group leader or an assist can do this."])
		return
	end
	local value = CleanNote(dialog.edit:GetText())
	if not value or not stamp then
		dialog:SetText(L["Enter a note of up to %d bytes and %d lines."]:format(MAX_BYTES, MAX_LINES)) -- no-plural
		return
	end
	if pending then return end
	sequence = sequence % 99999 + 1
	local payload = ("N1 %d %d\n%s"):format(stamp, sequence, value)
	local scope, expires = generation, GetTime() + MAX_AGE
	local ticket = {}
	local function CanSend()
		if pending ~= ticket or not M.active or scope ~= generation or GetTime() > expires then return false end
		local current = Group()
		return current and current.signature == group.signature and current.player == group.player
			and Authority("player", current.raid) == true
	end
	local function Finished(status)
		if pending ~= ticket then return end
		pending = nil
		if status == "ok" then
			note = { text = value, guid = group.player, stamp = stamp, generation = scope, channel = group.channel }
			dialog:Hide()
			Refresh()
		elseif dialog:IsShown() then
			dialog:SetText(L["The raid note was not sent. Check your group and try again."])
			dialog.buttons[1]:Enable()
		end
	end
	local queued = E:SendComm(PREFIX, payload, group.channel, nil, { canSend = CanSend, done = Finished })
	if queued then
		pending = ticket
		dialog.buttons[1]:Disable()
		dialog:SetText(L["Waiting to send your raid note."])
	else
		dialog:SetText(L["The raid note was not sent. Check your group and try again."])
	end
end

local function Write()
	local group = Group()
	if not group or Authority("player", group.raid) ~= true then return end
	if not editor then
		editor = Kit.CreateDialog("EldoUI_RaidNoteEditor", {
			width = 500, title = L["Raid note"], closeButton = true, edit = { multiline = true, height = 150, maxLetters = MAX_BYTES },
		})
		editor:SetButtons({ { L["Send to group"], Send, keepOpen = true }, { L["Cancel"] } })
		editor:HookScript("OnHide", function() pending = nil end)
	end
	editor:SetText(pending and L["Waiting to send your raid note."] or L["Enter a note of up to %d bytes and %d lines."]:format(MAX_BYTES, MAX_LINES)) -- no-plural
	editor.buttons[1]:SetEnabled(not pending)
	editor:Show()
end

local function OpenViewer()
	local win = Kit.CreateToolWindow("EldoUI_RaidNote", {
		width = 460, height = 330, footer = 40, title = L["Raid note"], strata = "DIALOG",
	})
	win.area = Kit.ScrollArea(win.content)
	win.area:SetAllPoints()
	win.note = Kit.Text(win.area.child, E.tokens.size.body)
	win.note:SetPoint("TOPLEFT", 4, -4)
	win.note:SetPoint("RIGHT", -4, 0)
	win.note:SetWordWrap(true)
	win.write = Kit.Button(win.footer, L["Write raid note"], 144, 28, Write)
	win.write:SetPoint("RIGHT", -18, 0)
	Kit.FitButton(win.write, 144)
	win.footerText:SetPoint("RIGHT", win.write, "LEFT", -8, 0)
	win.area:HookScript("OnSizeChanged", Fit)
	win:HookScript("OnShow", Refresh)
	return win
end

function M:ToggleRaidNote()
	if not self.active then return E:Print(E:ModuleOffHint("RaidTools")) end
	viewer = viewer or OpenViewer()
	viewer:SetShown(not viewer:IsShown())
end

function M:EnableRaidNote()
	E:RegisterComm(PREFIX, Receive, { self = true, single = true })
	for _, event in ipairs(EVENTS) do
		E:RegisterEvent(event, function(_, name)
			if name == "GROUP_JOINED" or name == "GROUP_LEFT" or Read(IsInGroup) == false then ResetGroup() end
			local group = Group()
			-- An unreadable roster or role must not cancel a note that is
			-- waiting for readable authority at dispatch.
			if editor and group and Authority("player", group.raid) == false then editor:Hide() end
			Refresh()
		end, owner)
	end
end

function M:DisableRaidNote()
	E:UnregisterComm(PREFIX)
	for _, event in ipairs(EVENTS) do E:UnregisterEvent(event, owner) end
	ResetGroup()
	if viewer then viewer:Hide() end
end

E:OnThemeChanged("raidNote", function()
	if viewer then Kit.FitButton(viewer.write, 144); Refresh() end
end)
E:AddCommand("raidnote", "open the raid note", function() M:ToggleRaidNote() end, "Tools")
