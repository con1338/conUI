-- EldoUI Social: filters and Player Notes marks on the group
-- finder's browse page. Part of the "Improve" action of the
-- group-finder element (Modules/Social/GroupFinder.lua).
--
--   Filters  Activity, class in the group, leader level, role needed,
--            Level fits me, Not full, Friends or guild, leader or activity
--            text, and dismissed listings. Nonmatching listings are dimmed.
--   Marks    your Player Notes mark (Good / Avoid) on the leader and the
--            members of a listing.
--
-- Everything reads the search result info Blizzard's page already has
-- (C_LFGList.GetSearchResultInfo and friends). Nothing is searched,
-- requested, applied for or invited for the player; a refresh is always
-- Blizzard's own button. The listing comment is a protected string the game
-- does not let addons read, so the text filter matches the leader and the
-- activity names only.
--
-- Hooks are post-hooks only: LFGBrowseSearchEntry_Update (a row was drawn;
-- from client 1.60.2 on LFGBrowseSearchEntryMixin.Update) and
-- LFGBrowseUtil_SortSearchResults (the list was sorted, only counted).
-- Listings that don't match are dimmed, never taken out: the group finder
-- is a secure Blizzard addon, and writing into its result list would taint it.
-- Written from scratch for EldoUI.
local _, E = ...
local L = E.L

local M = E:GetModule("Social")
local K = M.kit
local Usable, Try, Secret = K.Usable, K.Try, K.Secret
local Kit = E.UIKit

local ID = "group-finder"
local DISMISS_SECONDS = 30 * 60
local SOLO_LEVEL_RANGE = 5
local LEVEL_CAP = 60
local DISMISS_SIZE, EDGE_INSET = 14, 5
local TAG_INSET = EDGE_INSET + DISMISS_SIZE + 3 -- the dismiss button's padded hit area
local NEWCOMER_GAP = 4

-- Defaults (merged into the Social module's lfg table before it loads).
local DEFAULTS = {
	filters = true,        -- the filter bar on the browse page
	filterMode = "dim",    -- only "dim": hiding would write into Blizzard's list
	notes = true,          -- Player Notes marks on listings
	remember = true,       -- keep the filter state across sessions
	dismissFor = "30",     -- "30" minutes | "reload"
	maxAgeMinutes = 30,
	filter = { tank = false, healer = false, dps = false, level = false, notFull = false, friends = false, text = "",
		activity = 0, class = "", minLeader = 0, maxLeader = 0, recent = false, unsaved = false },
}
M.defaults.lfg = M.defaults.lfg or {}
for key, value in pairs(DEFAULTS) do
	if M.defaults.lfg[key] == nil then M.defaults.lfg[key] = type(value) == "table" and CopyTable(value) or value end
end

local GF = {}
M.groupFinderFilters = GF

local session = CopyTable(DEFAULTS.filter) -- the filter state when "remember" is off
local dismissed = {}                       -- leader name -> expiry time (math.huge until /reload)
local rowParts = setmetatable({}, { __mode = "k" }) -- row -> { tag, dismiss, anchors }
local last = { total = 0, matched = 0, rows = {}, activities = {}, lockouts = {} }

local function Level(value)
	if type(value) == "number" and value >= 1 and value <= LEVEL_CAP and value % 1 == 0 then return value end
end

local function Range(state)
	local low, high = Level(state.minLeader), Level(state.maxLeader)
	if low and high and low > high then return nil, nil end
	return low, high
end

local function PositiveID(value)
	if not Secret(value) and type(value) == "number" and value > 0 and value % 1 == 0 then return value end
end

local function GroupClass(value)
	if type(value) == "string" and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[value] then return value end
end

local function DB() return M.db.lfg end

local function On()
	return M.active and E:BlizzardAllowed(ID, "improve") and DB().filters and true or false
end

local function NotesOn()
	local notes = E.PlayerNotes
	return M.active and E:BlizzardAllowed(ID, "improve") and DB().notes and notes and notes.active and true or false
end

function GF:State()
	if DB().remember then
		local saved = DB().filter
		if type(saved) ~= "table" then
			saved = CopyTable(DEFAULTS.filter)
			DB().filter = saved
		end
		return saved
	end
	return session
end

function GF:Active()
	local state = self:State()
	local low, high = Range(state)
	return state.tank or state.healer or state.dps or state.level or state.notFull or state.friends
		or state.recent or state.unsaved
		or PositiveID(state.activity) or GroupClass(state.class)
		or low or high or (type(state.text) == "string" and strtrim(state.text) ~= "")
end

---------------------------------------------------------------------------
-- Reading a listing (all from what the page shows; secret values count as
-- "can't tell", which never hides a listing)
---------------------------------------------------------------------------
local Clean = E.Plain

local function NativeTable(name, ...)
	local value = E.PlainCall(C_LFGList and C_LFGList[name], ...)
	if type(value) == "table" then return value end
end

local function Info(resultID)
	if PositiveID(resultID) then return NativeTable("GetSearchResultInfo", resultID) end
end

local function ReadActivityIDs(info)
	local list = {}
	local ids = Clean(info.activityIDs)
	if type(ids) ~= "table" then return list, false end
	local complete = true
	for _, rawID in ipairs(ids) do
		local id = PositiveID(rawID)
		if id then list[#list + 1] = id else complete = false end
	end
	return list, complete and #list > 0
end

local function ActivityIDs(info, read)
	if not read.ids then
		local ok, ids, complete = pcall(ReadActivityIDs, info)
		read.ids, read.complete = ok and ids or {}, ok and complete
	end
	return read.ids, read.complete
end

local function Activity(id, read)
	local cache = read.activities
	if cache[id] == nil then cache[id] = NativeTable("GetActivityInfoTable", id) or false end
	return cache[id]
end

local function Member(resultID, index)
	return NativeTable("GetSearchResultPlayerInfo", resultID, index)
end

local function Number(value)
	value = Clean(value)
	return type(value) == "number" and value or nil
end

local function ListingAge(info)
	local age = Number(info.age)
	if age and age >= 0 and age < math.huge then return age end
end

local function ReadLockouts(now)
	local lockouts = {}
	local count = PositiveID(E.PlainCall(GetNumSavedInstances)) or 0
	for index = 1, count do
		local _, _, reset, difficulty, locked, extended, _, _, _, _, _, _, _, mapID =
			E.PlainCallEach(GetSavedInstanceInfo, index)
		if PositiveID(mapID) and PositiveID(difficulty) and type(reset) == "number"
			and reset > 0 and reset < math.huge and (locked == true or extended == true) then
			lockouts[mapID] = lockouts[mapID] or {}
			local times = lockouts[mapID]
			times[difficulty] = math.max(times[difficulty] or 0, now + reset)
		end
	end
	return lockouts
end

local function SavedUntil(info, read)
	if read.savedUntil ~= nil then return read.savedUntil or nil end
	read.savedUntil = false
	if not next(read.lockouts) then return end
	local ids, complete = ActivityIDs(info, read)
	if not complete then return end
	local earliest = math.huge
	for _, id in ipairs(ids) do
		local activity = Activity(id, read)
		local mapID = activity and PositiveID(activity.mapID)
		local difficulty = activity and PositiveID(activity.difficultyID)
		local times = mapID and read.lockouts[mapID]
		local resetAt = times and difficulty and times[difficulty]
		if not resetAt or resetAt <= GetTime() then return end
		earliest = math.min(earliest, resetAt)
	end
	read.savedUntil = earliest
	return earliest
end

local function Counts(resultID, read)
	if read.counts == nil then read.counts = NativeTable("GetSearchResultMemberCounts", resultID) or false end
	return read.counts
end

local function Solo(resultID, read)
	if read.solo == nil then read.solo = Member(resultID, 1) or false end
	return read.solo
end

local function LeaderKey(info)
	local name = Clean(info.leaderName)
	if type(name) == "string" and name ~= "" then return name end
end

-- Does a listing pass a filter? true / false, or nil when it can't tell.
local CHECKS = {}

local ROLE_KEYS = { tank = "TANK_REMAINING", healer = "HEALER_REMAINING", dps = "DAMAGER_REMAINING" }

CHECKS.roles = function(resultID, info, state, read)
	if not (state.tank or state.healer or state.dps) then return true end
	local members = Number(info.numMembers)
	if not members then return nil end
	local data
	if members <= 1 then
		local member = Solo(resultID, read)
		data = member and Clean(member.lfgRoles)
	else
		data = Counts(resultID, read)
	end
	if type(data) ~= "table" then return nil end
	local unknown = false
	for role, countKey in pairs(ROLE_KEYS) do
		if state[role] then
			if members <= 1 then
				local available = Clean(data[role])
				if available == true then return true end
				if available ~= false then unknown = true end
			else
				local remaining = Number(data[countKey])
				if remaining and remaining > 0 then return true end
				if not remaining then unknown = true end
			end
		end
	end
	if not unknown then return false end
end

CHECKS.level = function(resultID, info, state, read)
	if not state.level then return true end
	local mine = UnitLevel and Number(UnitLevel("player"))
	if not mine then return nil end
	local members = Number(info.numMembers)
	if not members then return nil end
	if members <= 1 then
		local member = Solo(resultID, read)
		local level = member and Number(member.level)
		if not level then return nil end
		return math.abs(level - mine) <= SOLO_LEVEL_RANGE
	end
	local ids, complete = ActivityIDs(info, read)
	for _, id in ipairs(ids) do
		local activity = Activity(id, read)
		local low = activity and (Number(activity.minLevelSuggestion) or Number(activity.minLevel))
		local high = activity and Number(activity.maxLevelSuggestion)
		if low and high and mine >= low and (high <= 0 or mine <= high) then return true end
		if not (low and high) then complete = false end
	end
	if complete then return false end
end

CHECKS.notFull = function(resultID, info, state, read)
	if not state.notFull then return true end
	local members = Number(info.numMembers)
	if not members then return nil end
	if members <= 1 then return true end
	local ids, complete = ActivityIDs(info, read)
	local most = 0
	for _, id in ipairs(ids) do
		local activity = Activity(id, read)
		local maximum = activity and Number(activity.maxNumPlayers)
		if maximum and maximum > 0 then most = math.max(most, maximum) else complete = false end
	end
	if members < most then return true end
	if complete and most > 0 then return false end
	local counts = Counts(resultID, read)
	if not counts then return nil end
	local tank, healer, dps = Number(counts.TANK_REMAINING), Number(counts.HEALER_REMAINING), Number(counts.DAMAGER_REMAINING)
	if (tank or 0) + (healer or 0) + (dps or 0) > 0 then return true end
	if tank and healer and dps then return false end
end

CHECKS.friends = function(_, info, state)
	if not state.friends then return true end
	local bnet, char, guild = Number(info.numBNetFriends), Number(info.numCharFriends), Number(info.numGuildMates)
	if (bnet or 0) + (char or 0) + (guild or 0) > 0 then return true end
	if bnet and char and guild then return false end
end

CHECKS.text = function(_, info, state, read)
	local query = E:FoldText(type(state.text) == "string" and state.text or "")
	if query == "" then return true end
	local leader = LeaderKey(info)
	if leader and E:FoldText(leader):find(query, 1, true) then return true end
	local ids, complete = ActivityIDs(info, read)
	for _, id in ipairs(ids) do
		local activity = Activity(id, read)
		local full = activity and Clean(activity.fullName)
		local short = activity and Clean(activity.shortName)
		if (type(full) == "string" and E:FoldText(full):find(query, 1, true))
			or (type(short) == "string" and E:FoldText(short):find(query, 1, true)) then return true end
		if type(full) ~= "string" or type(short) ~= "string" then complete = false end
	end
	if leader and complete then return false end
end

CHECKS.activity = function(_, info, state, read)
	local wanted = PositiveID(state.activity)
	if not wanted then return true end
	local ids, complete = ActivityIDs(info, read)
	for _, id in ipairs(ids) do if id == wanted then return true end end
	if complete then return false end
end

CHECKS.class = function(resultID, info, state, read)
	local class = GroupClass(state.class)
	if not class then return true end
	if Number(info.numMembers) == 1 then
		local member = Solo(resultID, read)
		local memberClass = member and GroupClass(Clean(member.classFilename))
		if memberClass then return memberClass == class end
	end
	local counts = Counts(resultID, read)
	local count = counts and Number(counts[class])
	if count and count >= 0 then return count > 0 end
end

CHECKS.leader = function(resultID, info, state, read)
	local low, high = Range(state)
	if not (low or high) then return true end
	local leader
	if Number(info.numMembers) == 1 then
		leader = Solo(resultID, read)
	else
		leader = NativeTable("GetSearchResultLeaderInfo", resultID)
	end
	local level = leader and Level(Number(leader.level))
	if level then return (not low or level >= low) and (not high or level <= high) end
end

CHECKS.recent = function(_, info, state)
	if not state.recent then return true end
	local age = ListingAge(info)
	local cutoff = math.max(5, math.min(90, Number(DB().maxAgeMinutes) or DEFAULTS.maxAgeMinutes))
	if age then return age <= cutoff * 60 end
end

CHECKS.unsaved = function(_, info, state, read)
	return not state.unsaved or not SavedUntil(info, read)
end

local CHECK_ORDER = { "activity", "class", "leader", "recent", "unsaved", "roles", "level", "notFull", "friends", "text" }

function GF:IsDismissed(info)
	local key = info and LeaderKey(info)
	local expiry = key and dismissed[key]
	if not expiry then return false end
	if expiry ~= math.huge and GetTime() >= expiry then
		dismissed[key] = nil
		return false
	end
	return true
end

-- Does a listing pass every filter? Your own listing always does.
function GF:Matches(resultID, info, read)
	if Secret(info) then return true end
	info = info or Info(resultID)
	if not info then return true end
	if Secret(info.hasSelf) or Clean(info.hasSelf) then return true end
	if self:IsDismissed(info) then return false end
	local state = self:State()
	read = read or { activities = {}, lockouts = last.lockouts }
	for _, key in ipairs(CHECK_ORDER) do
		local ok, pass = pcall(CHECKS[key], resultID, info, state, read)
		if ok and pass == false then return false end
	end
	return true
end

function GF:Dismiss(resultID)
	local key = LeaderKey(Info(resultID) or {})
	if not key then return false end
	dismissed[key] = DB().dismissFor == "reload" and math.huge or (GetTime() + DISMISS_SECONDS)
	self:Refresh(true)
	return true
end

function GF:DismissedCount()
	local count, now, nextExpiry = 0, GetTime(), math.huge
	for key, expiry in pairs(dismissed) do
		if now >= expiry then
			dismissed[key] = nil
		else
			count = count + 1
			nextExpiry = math.min(nextExpiry, expiry)
		end
	end
	return count, nextExpiry
end

function GF:BringBack()
	wipe(dismissed)
	self:Refresh(true)
end

---------------------------------------------------------------------------
-- Player Notes marks: the leader's and any marked member's
---------------------------------------------------------------------------
function GF:Marks(resultID, info)
	local notes = E.PlayerNotes
	if not (notes and notes.Get and notes.CharacterKey) then return {} end
	info = info or Info(resultID)
	if not info then return {} end
	local out, seen = {}, {}
	local function Add(name, isLeader)
		if type(name) ~= "string" or Secret(name) or name == "" then return end
		local key = notes.CharacterKey(name)
		if not key or seen[key] then return end
		seen[key] = true
		local record = notes:Get(key)
		local mark = record and record.mark
		if mark == "good" or mark == "avoid" then
			out[#out + 1] = { name = name:match("^[^%-]+") or name, mark = mark, leader = isLeader }
		end
	end
	Add(LeaderKey(info), true)
	local members = Number(info.numMembers) or 0
	for index = 1, math.min(members, 40) do
		local member = Member(resultID, index)
		if member then Add(Clean(member.name), Clean(member.isLeader)) end
	end
	return out
end

local function MarkText(marks)
	if #marks == 0 then return "" end
	local parts = {}
	for index, mark in ipairs(marks) do
		if index > 2 then
			parts[#parts + 1] = L["+%d"]:format(#marks - 2)
			break
		end
		local color = E:TokenHex(mark.mark == "good" and E.tokens.text.good or E.tokens.text.bad)
		parts[#parts + 1] = color .. (mark.mark == "good" and L["Good"] or L["Avoid"]) .. ": " .. mark.name .. "|r"
	end
	return table.concat(parts, "  ")
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function FilterRow(resultID, info, read)
	read = read or { activities = {}, lockouts = last.lockouts }
	return {
		match = not info or GF:Matches(resultID, info, read),
		dismissible = info and not Secret(info.hasSelf) and not Clean(info.hasSelf) and LeaderKey(info) ~= nil,
		age = info and ListingAge(info),
		savedUntil = info and SavedUntil(info, read),
	}
end

local function Parts(row)
	local parts = rowParts[row]
	if parts then return parts end
	parts = {}
	parts.tag = Kit.Text(row, E.tokens.size.small, "RIGHT")
	parts.tag:SetWordWrap(false)
	-- The kit's cross glyph (never a letter), secondary gray, hover and
	-- pressed states and a padded hit rect.
	parts.dismiss = Kit.IconButton(row, DISMISS_SIZE, "cross", function()
		local resultID = PositiveID(row.resultID)
		if resultID then GF:Dismiss(resultID) end
	end,
		L["Dismiss"], L["Dims this listing (by its leader) until you bring it back on the filter bar."])
	parts.dismiss:SetPoint("TOPRIGHT", row, "TOPRIGHT", -EDGE_INSET, -3)
	rowParts[row] = parts
	return parts
end

-- Keep the annotation and the padded dismiss button clear of the game's
-- newcomer icon. The game anchors it after the group name or solo class.
local function NewcomerSpace(row)
	local icon = row.NewPlayerFriendlyIcon
	if Secret(icon) then return 0 end
	if not icon then return math.huge end
	if not Usable(icon) then return 0 end
	local shown = E.PlainCall(icon.IsShown, icon)
	if shown == false then return math.huge end
	if shown ~= true then return 0 end
	if not (E.RectReady(row) and E.RectReady(icon)) then return nil end
	local rowRight, iconRight = E.PlainCall(row.GetRight, row), E.PlainCall(icon.GetRight, icon)
	if type(rowRight) ~= "number" or type(iconRight) ~= "number" then return 0 end
	return math.max(0, math.floor(rowRight - iconRight - NEWCOMER_GAP))
end

local function ContextTip(row, parts, age, savedUntil, marks, labelShown)
	local visible = labelShown and (age ~= nil or savedUntil ~= nil)
	if parts.context and (not visible or parts.age ~= age or parts.savedUntil ~= savedUntil or parts.marks ~= marks)
		and GameTooltip:IsOwned(parts.context) then GameTooltip:Hide() end
	parts.age, parts.savedUntil = age, savedUntil
	parts.marks = marks
	if visible and not parts.context and not InCombatLockdown()
		and row.SetMouseMotionEnabled and row.SetMouseClickEnabled then
		local context = CreateFrame("Frame", nil, row)
		context:SetAllPoints(parts.tag)
		Kit.Tooltip(context, L["Listing details"], function(tooltip)
			if parts.age then Kit.TipText(tooltip, L["Listed %s ago"]:format(E:FormatDuration(parts.age, "long"))) end
			if parts.savedUntil and parts.savedUntil > GetTime() then
				Kit.TipText(tooltip, L["Resets in %s"]:format(E:FormatDuration(parts.savedUntil - GetTime(), "long")))
			end
			if parts.marks ~= "" then Kit.TipText(tooltip, parts.marks) end
		end)
		context:SetScript("OnHide", function(self)
			if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
		end)
		-- After the tooltip handlers, which turn the mouse on: the details
		-- answer hovering only, so a click still reaches the game's row.
		context:SetMouseClickEnabled(false)
		context:SetMouseMotionEnabled(true)
		parts.context = context
	end
	if parts.context then parts.context:SetShown(visible) end
end

function GF:StyleRow(row, afterLayout)
	if not Usable(row) then return end
	local parts = rowParts[row]
	local filters, notes = On(), NotesOn()
	if not (filters or notes) then
		if parts then
			row:SetAlpha(1)
			parts.tag:Hide()
			parts.dismiss:Hide()
			if parts.context then parts.context:Hide() end
		end
		return
	end
	-- Recheck the count and rows on the next native draw after a dismissal expires.
	if filters and last.dismissalExpiry and GetTime() >= last.dismissalExpiry and Usable(_G.LFGBrowseFrame) then
		self:Refresh(true)
	end
	parts = Parts(row)
	local resultID = PositiveID(row.resultID)
	local filtered = resultID and last.rows[resultID]
	local info = (notes or not filtered) and Info(resultID)
	if filters then filtered = filtered or FilterRow(resultID, info) end
	row:SetAlpha((not filters or filtered.match) and 1 or E.tokens.disabledAlpha)

	local space = NewcomerSpace(row)
	if space == nil and not afterLayout and not parts.awaitingLayout then
		parts.awaitingLayout = true
		C_Timer.After(0, function()
			parts.awaitingLayout = nil
			if E.PlainCall(row.IsVisible, row) == true then self:StyleRow(row, true) end
		end)
	end
	space = space or 0
	parts.dismiss:SetShown(space >= TAG_INSET and filters and filtered.dismissible and true or false)
	local inset = space >= TAG_INSET and TAG_INSET or EDGE_INSET
	local available = math.max(0, space - inset)
	local age = filters and filtered.age or nil
	local savedUntil = filters and filtered.savedUntil or nil
	local ageText = age and E:FormatDuration(age, "long")
	local savedText = savedUntil and L["Saved"]
	local marks = notes and info and MarkText(self:Marks(resultID, info)) or ""
	local text = {}
	if savedText then text[#text + 1] = savedText end
	if ageText then text[#text + 1] = ageText end
	if marks ~= "" then text[#text + 1] = marks end
	parts.tag:SetText(table.concat(text, " · "))
	local width = math.ceil(parts.tag:GetUnboundedStringWidth())
	if savedText or ageText then
		width = math.min(112, width)
		if width > available then
			-- A whole status is easier to read in a narrow gap. The hover
			-- still has both values and any Player Notes marks.
			parts.tag:SetText(savedText or ageText)
			width = math.ceil(parts.tag:GetUnboundedStringWidth())
			if width > available and savedText and ageText then
				parts.tag:SetText(ageText)
				width = math.ceil(parts.tag:GetUnboundedStringWidth())
			end
		end
	end
	width = math.min(width, available)
	local shown = width > 0 and (space == math.huge or available >= 12)
	parts.tag:SetPoint("TOPRIGHT", row, "TOPRIGHT", -inset, -4)
	parts.tag:SetWidth(math.max(1, width))
	parts.tag:SetShown(shown)
	ContextTip(row, parts, age, savedUntil, marks, shown)
end

-- Client 1.60.2: a row draws itself with row:Update(), which the game copies
-- from LFGBrowseSearchEntryMixin when it makes the row. The hook on the mixin
-- (Hook, below) reaches the rows made after it; one made before keeps the
-- game's own function and gets the hook itself, once.
local function RowDrawn(row)
	if M.active then Try(GF.StyleRow, GF, row) end
end
local rowHooked = setmetatable({}, { __mode = "k" })
local function HookRow(row)
	local mixin = rawget(_G, "LFGBrowseSearchEntryMixin")
	if rowHooked[row] or not mixin or type(row.Update) ~= "function" or row.Update == mixin.Update then return end
	rowHooked[row] = true
	hooksecurefunc(row, "Update", RowDrawn)
end

local function ForEachRow(fn)
	local browse = _G.LFGBrowseFrame
	local box = Usable(browse) and browse.ScrollBox
	if box and box.ForEachFrame then
		pcall(box.ForEachFrame, box, function(row)
			if row and (PositiveID(row.resultID) or rowParts[row]) then
				Try(HookRow, row)
				Try(fn, row)
			end
		end)
	end
end

---------------------------------------------------------------------------
-- The list: share each filter decision between the count and its row.
---------------------------------------------------------------------------
local function ActivityName(id, read)
	local info = Activity(id, read)
	if not info then return end
	local full, short = Clean(info.fullName), Clean(info.shortName)
	if type(full) == "string" and full ~= "" then return full end
	if type(short) == "string" and short ~= "" then return short end
end

local function ByLabel(a, b)
	if a[2] == b[2] then return a[1] < b[1] end
	return a[2] < b[2]
end

function GF:AfterSort(results)
	if Secret(results) or type(results) ~= "table" then results = {} end
	local matched, rows, choices, seen, labels = 0, {}, {}, {}, {}
	local active = On()
	local activities = {}
	local lockouts = active and ReadLockouts(GetTime()) or {}
	local function AddActivity(id, read)
		if seen[id] then return end
		seen[id] = true
		local name = E.PlainCall(ActivityName, id, read) or L["Activity %d"]:format(id)
		choices[#choices + 1] = { id, name }
		labels[name] = (labels[name] or 0) + 1
	end
	for _, rawID in ipairs(results) do
		local resultID = PositiveID(rawID)
		if active and resultID then
			local info = Info(resultID)
			local read = { activities = activities, lockouts = lockouts }
			local result = FilterRow(resultID, info, read)
			rows[resultID] = result
			if info then
				for _, id in ipairs(ActivityIDs(info, read)) do AddActivity(id, read) end
			end
			if result.match then matched = matched + 1 end
		else
			matched = matched + 1
		end
	end
	local chosen = active and PositiveID(self:State().activity)
	if chosen then AddActivity(chosen, { activities = activities }) end
	table.sort(choices, ByLabel)
	for _, entry in ipairs(choices) do
		if labels[entry[2]] > 1 then entry[2] = ("%s (%d)"):format(entry[2], entry[1]) end
	end
	table.insert(choices, 1, { 0, L["All activities"] })
	last.total, last.matched, last.rows, last.activities = #results, matched, rows, choices
	last.lockouts = lockouts
	local dismissedCount, nextExpiry = self:DismissedCount()
	last.dismissalExpiry = nextExpiry
	self:UpdateBar(dismissedCount)
end

function GF:Counts()
	return last.total, last.matched, 0
end

---------------------------------------------------------------------------
-- The filter bar (under the browse page, or over it near the screen's
-- bottom edge)
---------------------------------------------------------------------------
local bar

local CHIPS = {
	{ "tank", "Tank", "Groups that still need a tank, and players on their own who play one." },
	{ "healer", "Healer", "Groups that still need a healer, and players on their own who play one." },
	{ "dps", "Damage", "Groups that still need damage, and players on their own who deal it." },
	{ "level", "Level fits", "Groups whose activity suits your level, and players on their own within 5 levels of you." },
	{ "notFull", "Not full", "Groups with a free place." },
	{ "friends", "Friends", "Listings with a friend or a guild member in them." },
	{ "recent", E.Key("Recent"), E.Key("Dims listings older than your chosen limit.") },
	{ "unsaved", E.Key("Unsaved"), E.Key("Dims listings where you are saved to every activity.") },
}

local function LayoutBar(width)
	local inset, gap = 8, 4
	local inner = width - inset * 2
	local scale = E:TextScale()
	local chipHeight, rowHeight = math.ceil(18 * scale), math.ceil(22 * scale)
	local left, top = 0, 0
	for _, chip in ipairs(bar.chips.chips) do
		local chipWidth = math.min(inner, math.ceil(chip.text:GetStringWidth()) + 10)
		if left > 0 and left + chipWidth > inner then
			left, top = 0, top + chipHeight + gap
		end
		chip:ClearAllPoints()
		chip:SetPoint("TOPLEFT", bar.chips, "TOPLEFT", left, -top)
		chip:SetSize(chipWidth, chipHeight)
		left = left + chipWidth + gap
	end
	bar.chips:SetSize(inner, top + chipHeight)
	top = top + chipHeight + inset + 6

	local levelWidth = math.ceil(38 * scale)
	local dropdownSpace = inner - (levelWidth + gap) * 2
	local split = scale > 1.25
	local activityWidth = split and inner or math.floor((dropdownSpace - gap) * 0.59)
	bar.activity:ClearAllPoints()
	bar.activity:SetPoint("TOPLEFT", inset, -top)
	bar.activity:SetSize(activityWidth, rowHeight)
	bar.class:ClearAllPoints()
	if split then
		top = top + rowHeight + gap
		bar.class:SetPoint("TOPLEFT", inset, -top)
	else
		bar.class:SetPoint("LEFT", bar.activity, "RIGHT", gap, 0)
	end
	bar.class:SetSize(split and dropdownSpace or dropdownSpace - activityWidth - gap, rowHeight)
	bar.minLeader:SetSize(levelWidth, rowHeight)
	bar.maxLeader:SetSize(levelWidth, rowHeight)

	top = top + rowHeight + 6
	bar.back:ClearAllPoints()
	bar.back:SetPoint("TOPRIGHT", -inset, -top)
	bar.back:SetHeight(rowHeight)
	bar.clear:SetHeight(rowHeight)
	bar.search:ClearAllPoints()
	bar.search:SetPoint("TOPLEFT", inset + 4, -top)
	bar.search:SetPoint("RIGHT", bar.clear, "LEFT", -6, 0)
	bar.search:SetHeight(rowHeight)
	bar:SetHeight(top + rowHeight * 2 + 3)
end

local function Place()
	local browse = _G.LFGBrowseFrame
	if not (bar and Usable(browse)) then return end
	local width = E.PlainCall(browse.GetWidth, browse)
	LayoutBar(type(width) == "number" and width > 200 and width or 384)
	bar:ClearAllPoints()
	local bottom = E.PlainCall(browse.GetBottom, browse)
	if type(bottom) == "number" and bottom < bar:GetHeight() + 8 then
		bar:SetPoint("BOTTOMLEFT", browse, "TOPLEFT", 0, 2)
		bar:SetPoint("BOTTOMRIGHT", browse, "TOPRIGHT", 0, 2)
	else
		bar:SetPoint("TOPLEFT", browse, "BOTTOMLEFT", 0, -2)
		bar:SetPoint("TOPRIGHT", browse, "BOTTOMRIGHT", 0, -2)
	end
end

local function ClassChoices()
	local choices = {}
	for class, name in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do choices[#choices + 1] = { class, name } end
	table.sort(choices, ByLabel)
	table.insert(choices, 1, { "", L["All classes"] })
	return choices
end

local function FilterDropdown(parent, opts)
	local control = Kit.Dropdown(parent, opts)
	control.text:SetWordWrap(false)
	local click = control:GetScript("OnClick")
	control:SetScript("OnClick", function(self, button)
		if not E:IsOptionsLinkClick(self, button) then click(self, button) end
	end)
	E:BindOptionsLink(control, { page = "module:Social", key = "lfg.filters" })
	return control
end

local function LevelInput(parent, key, hint, title, tip)
	local box = Kit.Input(parent, { width = 38, numeric = true, maxLetters = 3, hint = hint, tipTitle = title, tip = tip })
	box:HookScript("OnEditFocusLost", function(self)
		local state = GF:State()
		local text = self:GetText() or ""
		local value = text:match("^%d+$") and tonumber(text)
		if value then
			value = math.max(1, math.min(LEVEL_CAP, value))
			local low, high = Level(state.minLeader), Level(state.maxLeader)
			if key == "minLeader" and high then value = math.min(value, high) end
			if key == "maxLeader" and low then value = math.max(value, low) end
		elseif text == "" then
			value = 0
		end
		if value and value ~= state[key] then
			state[key] = value
			GF:Refresh(true)
		else
			GF:UpdateBar()
		end
	end)
	E:BindOptionsLink(box, { page = "module:Social", key = "lfg.filters" })
	return box
end

local function CreateBar()
	local browse = _G.LFGBrowseFrame
	if bar or not Usable(browse) then return bar end
	bar = CreateFrame("Frame", "EldoUIGroupFinderFilters", browse)
	bar:SetHeight(58 + E.tokens.height.button + 4)
	bar:SetFrameLevel((browse:GetFrameLevel() or 1) + 5)
	E:SetTemplate(bar, M.db.transparent)
	bar.chips = Kit.ChipBar(bar, {
		multi = true,
		chips = CHIPS,
		selected = {},
		onChange = function(selected)
			local state = GF:State()
			for _, chip in ipairs(CHIPS) do state[chip[1]] = selected[chip[1]] == true end
			GF:Refresh(true)
		end,
	})
	bar.chips:SetPoint("TOPLEFT", 8, -7)
	bar.activity = FilterDropdown(bar, { width = 126, values = function() return last.activities end,
		get = function() return PositiveID(GF:State().activity) or 0 end,
		set = function(value)
			GF:State().activity = value
			GF:Refresh(true)
		end,
		tipTitle = L["Activity"],
		tip = L["Find listings for this activity in the current results."] })
	bar.class = FilterDropdown(bar, { width = 88, values = ClassChoices,
		get = function() return GroupClass(GF:State().class) or "" end,
		set = function(value)
			GF:State().class = value
			GF:Refresh(true)
		end,
		tipTitle = L["Class"],
		tip = L["Find groups that have a member of this class."] })
	bar.minLeader = LevelInput(bar, "minLeader", L["Min"], L["Min. level"], L["Minimum group leader level. Leave blank for no minimum."])
	bar.minLeader:SetPoint("LEFT", bar.class, "RIGHT", 4, 0)
	bar.maxLeader = LevelInput(bar, "maxLeader", L["Max"], L["Max. level"], L["Maximum group leader level. Leave blank for no maximum."])
	bar.maxLeader:SetPoint("LEFT", bar.minLeader, "RIGHT", 4, 0)
	bar.search = CreateFrame("EditBox", nil, bar, "SearchBoxTemplate")
	E:SearchHint(bar.search)
	bar.search:SetSize(150, 20)
	bar.search:SetAutoFocus(false)
	E:SkinEditBox(bar.search)
	bar.search:SetScript("OnTextChanged", function(box, user)
		if SearchBoxTemplate_OnTextChanged then pcall(SearchBoxTemplate_OnTextChanged, box) end
		if not user then return end
		GF:State().text = box:GetText() or ""
		GF:Refresh(true)
	end)
	Kit.Tooltip(bar.search, L["Leader or activity"], L["Shows listings whose leader or activity name has this text. The game keeps listing comments from addons, so they can't be searched."])
	bar.clear = Kit.Button(bar, L["Clear"], 60, 20, function(self, button)
		if E:IsOptionsLinkClick(self, button) then return end
		GF:ClearFilters()
	end, L["Clear"], L["Turns every filter off."])
	E:BindOptionsLink(bar.clear, { page = "module:Social" })
	Kit.FitButton(bar.clear, 50)
	bar.back = Kit.Button(bar, L["Bring back"], 80, 20, function() GF:BringBack() end,
		L["Bring back"], L["Shows the listings you dismissed again."])
	Kit.FitButton(bar.back, 70)
	bar.clear:SetPoint("RIGHT", bar.back, "LEFT", -4, 0)
	bar.status = Kit.Text(bar, E.tokens.size.small, "RIGHT", "secondary")
	bar.status:SetPoint("BOTTOMRIGHT", -8, 5)
	bar.status:SetPoint("BOTTOMLEFT", 8, 5)
	bar.status:SetWordWrap(false)
	bar:SetScript("OnShow", Place)
	return bar
end

function GF:Bar() return bar end

function GF:UpdateBar(dismissedCount)
	if not bar then return end
	local state = self:State()
	local selected = {}
	for _, chip in ipairs(CHIPS) do if state[chip[1]] then selected[chip[1]] = true end end
	bar.chips:SetSelected(selected)
	bar.activity:Refresh()
	bar.class:Refresh()
	local low, high = Range(state)
	if not bar.minLeader:HasFocus() then bar.minLeader:SetText(low and tostring(low) or "") end
	if not bar.maxLeader:HasFocus() then bar.maxLeader:SetText(high and tostring(high) or "") end
	if not bar.search:HasFocus() and (bar.search:GetText() or "") ~= (state.text or "") then bar.search:SetText(state.text or "") end
	local count = dismissedCount or self:DismissedCount()
	bar.back:SetText(count > 0 and L["Bring back (%d)"]:format(count) or L["Bring back"])
	Kit.FitButton(bar.back, 70)
	bar.back:SetEnabled(count > 0)
	bar.clear:SetEnabled(self:Active() and true or false)
	local total, matched = self:Counts()
	local text
	if total == 0 then
		text = ""
	elseif matched < total then
		text = E:Plural(total - matched, "%d of %d dimmed", "%d of %d dimmed"):format(total - matched, total)
	else
		text = E:Plural(total, "%d listing", "%d listings"):format(total)
	end
	bar.status:SetText(text)
end

function GF:ClearFilters()
	if bar then
		bar.search:ClearFocus()
		bar.minLeader:ClearFocus()
		bar.maxLeader:ClearFocus()
	end
	local state = self:State()
	for key, value in pairs(DEFAULTS.filter) do state[key] = value end
	self:Refresh(true)
end

---------------------------------------------------------------------------
-- Applying
---------------------------------------------------------------------------
-- After a filter change: recount from the page's list without changing it.
function GF:Refresh(filtersChanged)
	local browse = _G.LFGBrowseFrame
	if filtersChanged and Usable(browse) then
		self:AfterSort(browse.results)
	else
		self:UpdateBar()
	end
	ForEachRow(function(row) GF:StyleRow(row) end)
end

local function ResultsChanged()
	local browse = _G.LFGBrowseFrame
	if not (On() and Usable(browse) and E.PlainCall(browse.IsVisible, browse) == true) then return end
	E:Debounce("GroupFinder:results", 0, function()
		if On() and browse == _G.LFGBrowseFrame and E.PlainCall(browse.IsVisible, browse) == true then GF:Refresh(true) end
	end)
end

local function Listen(wanted)
	if wanted then
		E:RegisterEvent("LFG_LIST_SEARCH_RESULT_UPDATED", ResultsChanged, GF)
		E:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", ResultsChanged, GF)
		E:RegisterEvent("UPDATE_INSTANCE_INFO", ResultsChanged, GF)
	else
		E:UnregisterEvent("LFG_LIST_SEARCH_RESULT_UPDATED", GF)
		E:UnregisterEvent("ADDON_RESTRICTION_STATE_CHANGED", GF)
		E:UnregisterEvent("UPDATE_INSTANCE_INFO", GF)
	end
end

-- Post-hooks, installed again if the page's functions were replaced.
local hookedSort, hookedRow, hookedMixin
local function Hook()
	local sort = rawget(_G, "LFGBrowseUtil_SortSearchResults")
	if type(sort) == "function" and sort ~= hookedSort then
		hooksecurefunc("LFGBrowseUtil_SortSearchResults", function(results)
			if M.active then Try(GF.AfterSort, GF, results) end
		end)
		hookedSort = rawget(_G, "LFGBrowseUtil_SortSearchResults")
	end
	local update = rawget(_G, "LFGBrowseSearchEntry_Update")
	if type(update) == "function" and update ~= hookedRow then
		hooksecurefunc("LFGBrowseSearchEntry_Update", RowDrawn)
		hookedRow = rawget(_G, "LFGBrowseSearchEntry_Update")
	end
	local mixin = rawget(_G, "LFGBrowseSearchEntryMixin")
	if type(mixin) == "table" and type(mixin.Update) == "function" and mixin.Update ~= hookedMixin then
		hooksecurefunc(mixin, "Update", RowDrawn)
		hookedMixin = mixin.Update
	end
end

function GF:Apply()
	Hook()
	local browse = _G.LFGBrowseFrame
	local enabled = On()
	Listen(enabled)
	if enabled then
		CreateBar()
		if bar then
			E:SetTemplate(bar, M.db.transparent)
			bar:Show()
			Place()
		end
	elseif bar then
		bar:Hide()
	end
	if Usable(browse) then self:Refresh(true) end
end

function GF:Undo()
	Listen(false)
	if bar then bar:Hide() end
	ForEachRow(function(row) GF:StyleRow(row) end)
	last.total, last.matched, last.rows, last.activities = 0, 0, {}, {}
	last.lockouts = {}
	last.dismissalExpiry = nil
end

E:OnThemeChanged("groupFinderFilters", function()
	if bar and bar:IsShown() then
		Kit.FitButton(bar.clear, 50)
		GF:Refresh()
		Place()
	end
end)

-- Wrap the group finder part (Modules/Social/GroupFinder.lua).
for _, part in ipairs(M.parts) do
	if part.id == ID then
		local apply, undo = part.apply, part.undo
		part.apply = function(self)
			if apply then apply(self) end
			Try(GF.Apply, GF)
		end
		part.undo = function(self)
			if undo then undo(self) end
			Try(GF.Undo, GF)
		end
	end
end

---------------------------------------------------------------------------
-- Options: after the group finder's own rows
---------------------------------------------------------------------------
local OPTIONS = {
	{ type = "header", label = "Browse filters" },
	{ type = "toggle", disabled = E:BlizzardNeeds(ID, "improve"), key = "lfg.filters", label = "Filter bar",
		desc = "Filter browse results by activity, class, leader level, role, group size, friends or guild, or listing text." },
	{ type = "range", key = "lfg.maxAgeMinutes", label = "Maximum listing age", unit = "min", min = 5, max = 90, step = 5,
		desc = "Use this limit when Recent is on.",
		hidden = function() return not M.db.lfg.filters end },
	{ type = "select", key = "lfg.dismissFor", label = "Dismissed listings stay away", order = { "30", "reload" },
		values = { ["30"] = "For 30 minutes", reload = "Until /reload" },
		desc = "The x on a listing dismisses it (by its leader). Bring back on the filter bar shows them again at any time.",
		hidden = function() return not M.db.lfg.filters end },
	{ type = "toggle", key = "lfg.remember", label = "Remember the filters",
		desc = "The filters you chose are still on next time you log in. Off: they start cleared every session.",
		hidden = function() return not M.db.lfg.filters end },
	{ type = "toggle", key = "lfg.notes", label = "Player Notes marks", disabled = E:BlizzardNeeds(ID, "improve"),
		desc = "Your Good or Avoid mark from Player Notes on the leader and members of a listing. Needs the Player Notes module." },
}

local insertAt
for index, option in ipairs(M.options) do
	if option.key == "lfg.whoLevelColors" then insertAt = index + 1 end
end
for offset, option in ipairs(OPTIONS) do
	if insertAt then table.insert(M.options, insertAt + offset - 1, option) else table.insert(M.options, option) end
end

-- A look preset for the finder (merged into the Social presets).
if E.styles and E.styles.Social then
	table.insert(E.styles.Social, { key = "CompactFinder", title = "Compact finder",
		desc = "The EldoUI look with smaller group finder list text and Player Notes marks on listings.",
		settings = { lfg = { rowSize = 11, notes = true, sideTabs = true, whoSkin = true, whoClassColors = true, whoLevelColors = true } } })
end
