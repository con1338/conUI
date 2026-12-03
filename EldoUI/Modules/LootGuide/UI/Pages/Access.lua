-- EldoUI Journal: current character's instance access and preparation.
local _, E = ...
local LG = E.LootGuide
local P = LG.PageKit
local L = E.L
local Plain, PlainCall, PlainCallEach = E.Plain, E.PlainCall, E.PlainCallEach

local function PositiveInteger(value)
	return type(value) == "number" and value > 0 and value < math.huge and value == math.floor(value)
end

-- A shared map does not identify a particular wing. The finder may have
-- reused its first ID for every wing. Require an exact name there.
local function FinderRestriction(info)
	local lfg = info.lfg
	local id = lfg and Plain(lfg.id)
	if not PositiveInteger(id) then return end
	if info.parent and E:FoldText(info.name) ~= E:FoldText(lfg.name or "") then return end

	-- Blizzard's first lock row represents the player. Never read the
	-- other rows, even when the player opened the finder as a group.
	local _, reason, _, _, _, message = PlainCallEach(GetLFDLockInfo, id, 1)
	if PositiveInteger(reason) then
		if type(message) == "string" and message ~= "" then return message end
		return L["The Group Finder reports a restriction."]
	end
	local locks = C_LFGInfo and PlainCall(C_LFGInfo.GetLFDLockStates)
	if type(locks) ~= "table" then return end
	for _, entry in ipairs(locks) do
		entry = Plain(entry)
		if type(entry) == "table" and Plain(entry.lfgID) == id
			and Plain(entry.hideEntry) == false and PositiveInteger(Plain(entry.reason)) then
			return L["The Group Finder reports a restriction."]
		end
	end
end

local function ExactLockout(info)
	local map = info.map or (info.forever and info.forever.map)
	if not PositiveInteger(map) or info.parent then return end
	for _, candidate in ipairs(LG:Catalog()) do
		if candidate.key ~= info.key and (candidate.map or (candidate.forever and candidate.forever.map)) == map then return end
	end
	local count = PlainCall(GetNumSavedInstances)
	if not PositiveInteger(count) then return end
	local soonest
	for index = 1, count do
		local _, _, reset, _, locked, extended, _, _, _, _, _, _, _, instanceMap = PlainCallEach(GetSavedInstanceInfo, index)
		if instanceMap == map and (locked == true or extended == true)
			and type(reset) == "number" and reset > 0 and reset < math.huge then
			soonest = math.min(soonest or reset, reset)
		end
	end
	return soonest
end

function P.InstanceAccess(key)
	local info = LG:InstanceInfo(key)
	if not info or info.world then return end
	local nativeLevel = Plain(info.enterLevel)
	local detail = LG:Instance(key)
	local dataLevel = detail and detail.access and detail.access.level
	local data = {
		level = PositiveInteger(nativeLevel) and nativeLevel or (PositiveInteger(dataLevel) and dataLevel or nil),
		nativeLevel = PositiveInteger(nativeLevel),
		restriction = FinderRestriction(info),
		lockout = ExactLockout(info),
		attunements = {}, keys = {}, factions = {},
	}
	local attunements = E:GetModule("Attunements")
	if not (attunements and attunements:Running()) then return data end

	local factions = {}
	for _, entry in ipairs(attunements:AllEntries()) do
		if entry.instance == key and attunements:FactionFits(entry, "mine") then
			if entry.rep then factions[entry.rep.faction] = entry.rep.standing - 1 end
			-- Ready records name relevant factions without making them entry requirements.
			for _, faction in ipairs(entry.ready and entry.ready.factions or {}) do
				if factions[faction] == nil then factions[faction] = false end
			end
			if (entry.subKind or entry.kind) == "key" then
				local item = entry.goalItems and entry.goalItems[1]
				if item then
					data.keys[#data.keys + 1] = { key = entry.key, name = attunements:Name(entry),
						held = attunements:StepState(entry.key, "g" .. item) == "done" }
				end
			elseif entry.kind == "raid" then
				local done, total, _, state = attunements:Progress(entry.key)
				if total > 0 then
					data.attunements[#data.attunements + 1] = { key = entry.key, name = attunements:Name(entry),
						done = done, total = total, state = state }
				end
			end
		end
	end
	for faction, required in pairs(factions) do
		local standing = LG:FactionStanding(faction)
		data.factions[#data.factions + 1] = { id = faction, name = LG:FactionName(faction), required = required,
			standing = standing and standing.standing, toGo = required and LG:StandingToGo(faction, required) }
	end
	table.sort(data.factions, function(a, b) return a.id < b.id end)
	return data
end

local function OpenAttunement(key)
	return function()
		local module = E:GetModule("Attunements")
		if module and module:Running() then module:Open(key) end
	end
end

local function Draw(flow, key)
	local keepScroll = flow.accessKey == key
	flow.accessKey = key
	flow:Begin()
	local data = P.InstanceAccess(key)
	if not data then flow:Finish() return end

	if data.level then
		P.FlowCaption(flow, L["Entry level"])
		P.FlowText(flow, (data.nativeLevel and L["Level %d in the Group Finder"] or L["Level %d in the instance data"]):format(data.level))
	end
	if data.restriction then
		P.FlowCaption(flow, L["Group Finder"])
		P.FlowText(flow, data.restriction)
	end
	local resets = data.lockout and SecondsToTime(data.lockout)
	if type(resets) == "string" and resets ~= "" then
		P.FlowCaption(flow, L["Instance lockout"])
		P.FlowText(flow, (L["Resets in %s"]):format(resets))
	end
	if #data.attunements > 0 then
		P.FlowCaption(flow, L["Attunements"])
		for _, row in ipairs(data.attunements) do
			local status = row.state == "done" and L["Attuned"] or ("%d / %d"):format(row.done, row.total)
			P.FlowLine(flow, row.name .. "  " .. status, OpenAttunement(row.key))
		end
	end
	if #data.keys > 0 then
		P.FlowCaption(flow, L["Keys"])
		for _, row in ipairs(data.keys) do
			local status = row.held and L["You have this key"] or L["Check key ownership"]
			P.FlowLine(flow, row.name .. "  " .. status, OpenAttunement(row.key))
		end
	end
	if #data.factions > 0 then
		P.FlowCaption(flow, L["Reputation"])
		for _, row in ipairs(data.factions) do
			local name = row.name
			if row.standing ~= nil then name = name .. "  " .. LG:StandingName(row.standing) end
			if row.required then
				name = name .. "  " .. L["Requires %s"]:format(LG:StandingName(row.required))
			end
			local factionID = row.id
			P.FlowLine(flow, name, function() LG:Open("reputation", factionID) end)
			if row.toGo and row.toGo > 0 then
				P.FlowText(flow, L["%s reputation to go"]:format(BreakUpLargeNumbers(row.toGo)), nil, "secondary")
			end
		end
	end
	if flow.y == 0 then
		P.FlowText(flow, L["There are no access details available for this instance."], nil, "secondary")
	end
	flow:Finish(keepScroll)
end

P.AddInstanceMode("access", {
	label = "Access",
	tip = E.Key("Entry level, known keys, attunement progress, reputation, and saved-instance information."),
	order = 25,
	shown = function(key)
		local info = LG:InstanceInfo(key)
		return info and not info.world
	end,
	build = function(parent)
		local flow = P.Flow(parent)
		flow.onResize = function(self)
			if self.accessKey and self:IsShown() then Draw(self, self.accessKey) end
		end
		return flow
	end,
	draw = Draw,
})

for _, event in ipairs({ "LFG_LOCK_INFO_RECEIVED", "UPDATE_INSTANCE_INFO", "UPDATE_FACTION" }) do
	LG:Listen(event, "instanceAccess", function() LG:Fire("instanceAccess") end)
end
