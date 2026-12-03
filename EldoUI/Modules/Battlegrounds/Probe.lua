-- Battleground Timers: /eui probe bg reads public widget, flag and
-- map data on request. The optional trace records a short sequence
-- of flag positions and event times. No chat contents are read.
local _, E = ...
local L = E.L
local Key = E.Key
local M = E:GetModule("Battlegrounds")
local IsSecret, Read = M.IsSecret, M.Read

local MAX_WIDGETS, MAX_ICONS, MAX_POIS, MAX_FLAGS = 64, 16, 128, 8
local TRACE_SECONDS, MAX_EVENTS = 60, 180
M.PROBE_KEEP = 20

E:RegisterStore("bgProbe", { owner = "Battlegrounds", version = 1, versionKey = "version",
	shape = "dumps: the last probe dumps, oldest first; only the clear command removes them all" })

local function Table(value)
	return not IsSecret(value) and type(value) == "table" and (not canaccesstable or canaccesstable(value))
end

local function Number(value)
	if not IsSecret(value) and type(value) == "number" and value > -math.huge and value < math.huge then return value end
end

-- Keep only numbers, booleans and a marker for an unavailable field.
local function Scalar(value)
	if IsSecret(value) then return "<secret>" end
	if type(value) == "boolean" then return value end
	return Number(value)
end

local function Token(value)
	if not IsSecret(value) and type(value) == "string" and #value <= 96 and value:match("^[%w._%-]+$") then return value end
end

local function Show(value)
	if type(value) == "nil" then return "-" end
	return tostring(value)
end

local function Line(text) E:Print(text) end

local function CopyFields(info, target, fields)
	for _, key in ipairs(fields) do target[key] = Scalar(info[key]) end
end

-- Enum.UIWidgetVisualizationType number -> native getter name.
local function WidgetTypeNames()
	local names = {}
	local enum = Enum and Enum.UIWidgetVisualizationType
	if Table(enum) then
		for name, value in pairs(enum) do
			local kind = Number(value)
			if kind then names[kind] = Token(name) end
		end
	end
	return names
end

local WIDGET_FIELDS = {
	"leftBarValue", "leftBarMax", "rightBarValue", "rightBarMax", "barValue", "barMax", "barMinValue", "barMaxValue",
	"neutralZoneSize", "neutralZoneCenter", "mode", "leadingEdgeType", "dangerFlashType",
	"progressMin", "progressMax", "progressVal", "numSteps", "state", "shownState", "hasTimer", "orderIndex",
}
local ZONE_FIELDS = { "state", "activeState", "fillType", "min", "max", "current", "capturePoint" }

local function IconStates(icons)
	if not Table(icons) then return end
	local states = {}
	for index = 1, math.min(#icons, MAX_ICONS) do
		local icon = icons[index]
		if Table(icon) then states[#states + 1] = { index = index, iconState = Scalar(icon.iconState) } end
	end
	return states
end

function M:ProbeWidgets(record)
	local api = C_UIWidgetManager
	local setID = Number(Read(api and api.GetTopCenterWidgetSetID))
	record.widgetSet, record.widgets = setID, {}
	local list = setID and Read(api.GetAllWidgetsBySetID, setID)
	if not Table(list) then return end
	record.widgetCount = #list
	local names = WidgetTypeNames()
	for index = 1, math.min(#list, MAX_WIDGETS) do
		local widget = list[index]
		if Table(widget) then
			local id, kind = Number(widget.widgetID), Number(widget.widgetType)
			local typeName = kind and names[kind]
			local kept = { widgetID = id, widgetType = kind, type = typeName }
			local getter = typeName and (api["Get" .. typeName .. "WidgetVisualizationInfo"] or api["Get" .. typeName .. "VisualizationInfo"])
			local info = id and Read(getter, id)
			if Table(info) then
				CopyFields(info, kept, WIDGET_FIELDS)
				if typeName == "DoubleStateIconRow" then
					kept.leftIcons, kept.rightIcons = IconStates(info.leftIcons), IconStates(info.rightIcons)
				elseif typeName == "CaptureZone" and Table(info.zoneInfo) then
					kept.zone = {}
					CopyFields(info.zoneInfo, kept.zone, ZONE_FIELDS)
				end
			end
			record.widgets[#record.widgets + 1] = kept
		end
	end
end

function M:ProbePOIs(record)
	local api = C_AreaPoiInfo
	record.pois = {}
	local ids = record.mapID and Read(api and api.GetAreaPOIForMap, record.mapID)
	if not Table(ids) then return end
	record.poiCount = #ids
	for index = 1, math.min(#ids, MAX_POIS) do
		local id = Number(ids[index])
		local info = id and Read(api.GetAreaPOIInfo, record.mapID, id)
		if Table(info) then
			local timed = Read(api.IsAreaPOITimed, id)
			local left = timed == true and Read(api.GetAreaPOISecondsLeft, id) or nil
			local poi = { poiID = id, atlas = Token(info.atlasName), textureIndex = Scalar(info.textureIndex),
				factionID = Scalar(info.factionID), timed = Scalar(timed), secondsLeft = Scalar(left) }
			local position = info.position
			if Table(position) then
				local x, y = E.PlainCallAll(position.GetXY, position)
				poi.x, poi.y = Number(x) or Number(position.x), Number(y) or Number(position.y)
			end
			record.pois[#record.pois + 1] = poi
		end
	end
end

local function ProbeFlags(record, inBattleground, mapID)
	record.flags = {}
	local get = C_PvP and C_PvP.GetBattlefieldFlagPosition
	if not (inBattleground and mapID and type(get) == "function") then return end
	local count = Number(Read(GetNumBattlefieldFlagPositions))
	if not count or count < 0 or count % 1 ~= 0 then return end
	record.flagCount = count
	for index = 1, math.min(count, MAX_FLAGS) do
		local ok, x, y, texture = pcall(get, index, mapID)
		local flag = { index = index, read = ok }
		if ok then flag.x, flag.y, flag.texture = Scalar(x), Scalar(y), Scalar(texture) end
		record.flags[#record.flags + 1] = flag
	end
end

local function Location()
	local inInstance, kind = E.PlainCallEach(IsInInstance)
	local instanceID = select(8, E.PlainCallEach(GetInstanceInfo))
	return Number(Read(C_Map and C_Map.GetBestMapForUnit, "player")), Number(instanceID), Token(kind), inInstance == true
end

local function Snapshot()
	local mapID, instanceID, kind, inInstance = Location()
	local version, build = E.PlainCallEach(GetBuildInfo)
	local pvpType, isSubZone = E.PlainCallEach(C_PvP and C_PvP.GetZonePVPInfo)
	local info = M.MAPS[instanceID]
	local observed = Number(Read(GetTime))
	local record = {
		evidenceVersion = 2, time = Number(Read(time)), observedAtMS = observed and math.floor(observed * 1000 + 0.5),
		gameVersion = Token(version), build = Token(build), locale = Token(Read(GetLocale)),
		mapID = mapID, instanceID = instanceID, instanceType = kind, inInstance = inInstance,
		inBattleground = inInstance and kind == "pvp", map = info and info.key,
		zoneType = Token(pvpType), isSubZonePvP = Scalar(isSubZone),
	}
	M:ProbeWidgets(record)
	M:ProbePOIs(record)
	ProbeFlags(record, record.inBattleground, mapID)
	return record
end

-- A trace or a single dump occupies one of the same 20 slots.
function M:KeepProbe(record)
	if not Table(EldoUIDB) then return end
	local store = Table(EldoUIDB.bgProbe) and EldoUIDB.bgProbe or {}
	store.version = 1
	store.dumps = Table(store.dumps) and store.dumps or {}
	store.dumps[#store.dumps + 1] = record
	while #store.dumps > M.PROBE_KEEP do table.remove(store.dumps, 1) end
	EldoUIDB.bgProbe = store
end

function M:Probe()
	local record = Snapshot()
	Line(L["Battleground probe: %s (instance %s, type %s)"]:format(Show(record.mapID), Show(record.instanceID), Show(record.instanceType)))
	if not record.inBattleground then Line(L["  not in a battleground: widgets and points below may be empty"]) end
	Line(L["Top-center widget set: %s"]:format(Show(record.widgetSet)))
	if #record.widgets == 0 then Line(L["  no widgets"]) end
	for _, widget in ipairs(record.widgets) do
		local parts = { ("  #%s %s (%s)"):format(Show(widget.widgetID), Show(widget.type), Show(widget.widgetType)) }
		for _, field in ipairs(WIDGET_FIELDS) do
			if type(widget[field]) ~= "nil" then parts[#parts + 1] = ("%s=%s"):format(field, Show(widget[field])) end
		end
		Line(table.concat(parts, "  "))
	end
	Line(L["Map %s points of interest:"]:format(Show(record.mapID)))
	if #record.pois == 0 then Line(L["  no points of interest"]) end
	for _, poi in ipairs(record.pois) do
		Line(("  #%s atlas=%s  textureIndex=%s  factionID=%s  timed=%s  secondsLeft=%s"):format(
			Show(poi.poiID), Show(poi.atlas), Show(poi.textureIndex), Show(poi.factionID), Show(poi.timed), Show(poi.secondsLeft)))
	end
	M:KeepProbe(record)
	Line(E:Plural(M.PROBE_KEEP, "Kept in the SavedVariables file after /reload (the last %d dump).", "Kept in the SavedVariables file after /reload (the last %d dumps)."):format(M.PROBE_KEEP))
	return record
end

local trace, watcher
local TRACE_EVENTS = { "UPDATE_UI_WIDGET", "UPDATE_ALL_UI_WIDGETS", "AREA_POIS_UPDATED",
	"CHAT_MSG_BG_SYSTEM_ALLIANCE", "CHAT_MSG_BG_SYSTEM_HORDE", "CHAT_MSG_BG_SYSTEM_NEUTRAL" }

local function Elapsed(current)
	return math.min(TRACE_SECONDS * 1000, math.floor((GetTime() - current.started) * 1000 + 0.5))
end

local function FinishTrace(keep)
	local current = trace
	if not current then return end
	trace = nil
	watcher:UnregisterAllEvents()
	if current.ticker then current.ticker:Cancel() end
	if keep then
		current.data.elapsedMS = Elapsed(current)
		M:KeepProbe(current.record)
		Line(L["Battleground trace saved."])
	end
end

local function SameLocation(record)
	local mapID, instanceID, kind, inInstance = Location()
	return record.mapID == mapID and record.instanceID == instanceID and record.instanceType == kind and record.inInstance == inInstance
end

local function TraceEvent(_, event, widget)
	local current = trace
	if not current then return end
	if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
		if not SameLocation(current.record) then FinishTrace(true) end
		return
	end

	local elapsed = Elapsed(current)
	if elapsed >= TRACE_SECONDS * 1000 then FinishTrace(true); return end
	local kept = { event = event, elapsedMS = elapsed }
	if event == "UPDATE_UI_WIDGET" then
		if not Table(widget) then return end
		local setID = Number(widget.widgetSetID)
		local top = Number(Read(C_UIWidgetManager and C_UIWidgetManager.GetTopCenterWidgetSetID))
		if not setID or setID ~= top then return end
		kept.widgetID, kept.widgetSetID, kept.widgetType = Number(widget.widgetID), setID, Number(widget.widgetType)
	end
	-- The battleground chat events record the event name and time only.
	local data = current.data
	if #data.events < MAX_EVENTS then data.events[#data.events + 1] = kept
	else data.eventsTruncated = true end
end

local function StartTrace()
	if trace then FinishTrace(true) end
	local record = Snapshot()
	if not (record.mapID and (record.inBattleground or not record.inInstance) and C_Timer and C_Timer.NewTicker) then
		Line(L["Battleground trace needs a readable map in the open world or a battleground."])
		return
	end
	if not watcher then
		watcher = CreateFrame("Frame")
		watcher:SetScript("OnEvent", TraceEvent)
	end
	local data = { events = {}, samples = {} }
	record.trace = data
	local current = { record = record, data = data, started = GetTime() }
	trace = current
	for _, event in ipairs(TRACE_EVENTS) do
		if record.inBattleground or not event:match("^CHAT_") then pcall(watcher.RegisterEvent, watcher, event) end
	end
	watcher:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	current.ticker = C_Timer.NewTicker(1, function()
		if trace ~= current then return end
		if not SameLocation(record) then FinishTrace(true); return end
		local sample = { elapsedMS = Elapsed(current) }
		if record.inBattleground then
			ProbeFlags(sample, true, record.mapID)
			data.samples[#data.samples + 1] = sample
		end
		current.ticks = (current.ticks or 0) + 1
		if current.ticks >= TRACE_SECONDS or sample.elapsedMS >= TRACE_SECONDS * 1000 then FinishTrace(true) end
	end, TRACE_SECONDS)
	Line(L["Battleground trace started for 60 seconds."])
end

E:RegisterProbe("bg", Key("[clear | trace | stop]  battleground widgets, flag positions and map points"), function(rest)
	local command = tostring(rest or ""):lower()
	if command == "clear" then
		FinishTrace(false)
		if Table(EldoUIDB) then EldoUIDB.bgProbe = nil end
		Line(L["Battleground probe dumps removed."])
	elseif command == "trace" then
		StartTrace()
	elseif command == "stop" then
		FinishTrace(true)
	else
		M:Probe()
	end
end)
