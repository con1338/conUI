-- EldoUI Gathering: node pins on the world map and the minimap.
--
-- Like the Waypoints pins these are EldoUI's own frames: on the world map's
-- canvas (a data provider only tells us when the map changes) and on the
-- minimap at each node's offset from you, scaled by the minimap's view
-- radius. The minimap shows the nodes of the zone you are in.
local _, E = ...
local L = E.L
local M = E.Gathering
local WP = E.Waypoints
local Kit = E.UIKit

local max, abs = math.max, math.abs

local function Try(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if ok then return a, b, c end
end

local Clean = E.Plain

local function PinSources()
	return { M:Store().maps, M.db.rememberSeen and M:SeenMaps() or nil }
end

local function PinAlpha(seen)
	return M.db.pinAlpha * (seen and 0.6 or 1)
end

---------------------------------------------------------------------------
-- Pins
---------------------------------------------------------------------------
local function StylePin(pin, node)
	local kind = M.kindByKey[node.k]
	local size = M.db.pinSize * (pin.seen and 0.72 or 1)
	pin:SetSize(size, size)
	pin:SetAlpha(PinAlpha(pin.seen))
	local style = M.db.iconStyle
	if style == "dots" or style == "contrast" then
		-- Contrast: a larger dot on a white ring (dots: a thin dark edge).
		local dot = style == "contrast" and size * 0.75 or size * 0.6
		local ring = style == "contrast" and 3 or 2
		pin.icon:SetTexture(E.media.flat)
		pin.icon:SetVertexColor(unpack(kind.color))
		pin.icon:SetSize(dot, dot)
		pin.icon:SetTexCoord(0, 1, 0, 1)
		pin.edge:SetSize(dot + ring, dot + ring)
		if style == "contrast" then
			pin.edge:SetVertexColor(1, 1, 1, 1)
		else
			pin.edge:SetVertexColor(0, 0, 0, 0.9)
		end
		pin.edge:Show()
	else
		pin.icon:SetTexture(M.KindIcon(kind))
		pin.icon:SetVertexColor(1, 1, 1)
		pin.icon:SetSize(size, size)
		E:TrimIcon(pin.icon)
		pin.edge:Hide()
	end
end

local function PinTooltip(pin)
	local node = pin.node
	if not node then return end
	local kind = M.kindByKey[node.k]
	local sr, sg, sb = unpack(Kit.SECONDARY)
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	Kit.TipTitle(GameTooltip, node.n)
	if kind then
		GameTooltip:AddLine(L[kind.label], unpack(kind.color))
	end
	local skill, r, g, b = M:SkillLine(node)
	if skill then GameTooltip:AddLine(skill, r, g, b) end
	if pin.seen then
		GameTooltip:AddLine(L["Seen on the minimap, not gathered yet"], sr, sg, sb)
	else
		GameTooltip:AddDoubleLine(L["Gathered"], tostring(node.c or 1), sr, sg, sb, 1, 1, 1)
	end
	if node.t then GameTooltip:AddDoubleLine(L["Last"], E:ShortDate(node.t), sr, sg, sb, 1, 1, 1) end
	if node.s then GameTooltip:AddLine(L["From an import"], sr, sg, sb) end
	if pin.mapID and pin.mapID ~= pin.hereMapID and WP.MapName then
		GameTooltip:AddLine(WP.MapName(pin.mapID), sr, sg, sb)
	end
	E:TooltipHint(GameTooltip, { L["Right-click"], L["options"] })
	GameTooltip:Show()
end

local function PinMenu(pin)
	local node, mapID = pin.node, pin.mapID
	if not node then return end
	E.UIKit.ContextMenu(pin, function(_, root)
		root:CreateTitle(node.n)
		if E.Waypoints and E.Waypoints.active then
			root:CreateButton(L["Set a waypoint here"], function() E.Waypoints:Add(mapID, node.x, node.y, { title = node.n }) end)
		end
		root:CreateButton(L["Hide every %s"]:format(node.n), function() M:HideName(node.n) end)
		local seen = pin.seen
		root:CreateButton(L["Forget this node"], function() M:RemoveNode(mapID, node, seen) end)
	end)
end

local function CreatePin(parent)
	local pin = CreateFrame("Button", nil, parent)
	pin:RegisterForClicks("RightButtonUp")
	pin.edge = pin:CreateTexture(nil, "BACKGROUND")
	pin.edge:SetPoint("CENTER")
	pin.edge:SetTexture(E.media.flat)
	pin.edge:SetVertexColor(0, 0, 0, 0.9)
	pin.icon = pin:CreateTexture(nil, "ARTWORK")
	pin.icon:SetPoint("CENTER")
	pin:SetScript("OnEnter", PinTooltip)
	pin:SetScript("OnLeave", GameTooltip_Hide)
	pin:SetScript("OnClick", function(p, button) if button == "RightButton" then PinMenu(p) end end)
	return pin
end

---------------------------------------------------------------------------
-- World map
---------------------------------------------------------------------------
local worldPins = {}
local provider

local function WorldMap()
	local map = _G.WorldMapFrame
	return (type(map) == "table" and map.GetCanvas) and map or nil
end

function M:RefreshWorldPins()
	local map = WorldMap()
	for _, pin in ipairs(worldPins) do pin:Hide() pin.node = nil end
	self.worldPinCount = 0
	-- Nothing to draw while the map is closed: opening it redraws.
	if not (map and map:IsShown() and self.active and self.db.worldPins and E:MapPinGroupShown("gathering", "world")) then return end
	local canvas = map:GetCanvas()
	local shownMap = map.GetMapID and map:GetMapID()
	if not (canvas and shownMap) then return end
	-- Continent and world maps: only when "Also on continent maps" is ticked.
	if not E:MapPinGroupOnMap("gathering", shownMap) then return end
	local width, height = canvas:GetSize()
	if not width or width <= 0 then return end
	local scale = map.GetCanvasScale and Try(map.GetCanvasScale, map) or 1
	local i = 0
	for source, maps in ipairs(PinSources()) do
		for _, node in ipairs(maps[shownMap] or {}) do
			if self:Shows(node) then
				i = i + 1
				local pin = worldPins[i]
				if not pin then
					pin = CreatePin(canvas)
					worldPins[i] = pin
				end
				pin.node, pin.mapID, pin.hereMapID, pin.seen = node, shownMap, shownMap, source == 2
				E:PlaceMapPin(pin, "gathering", map, canvas)
				pin:SetScale(1 / max(scale or 1, 0.01))
				StylePin(pin, node)
				pin.mapX, pin.mapY = node.x, node.y
				pin:ClearAllPoints()
				pin:SetPoint("CENTER", canvas, "TOPLEFT", node.x * width * (scale or 1), -node.y * height * (scale or 1))
				pin:Show()
			end
		end
	end
	self.worldPinCount = i
end

local function CreateProvider()
	local p = {}
	function p:RemoveAllData() for _, pin in ipairs(worldPins) do pin:Hide() end end
	function p:RefreshAllData() M:RefreshWorldPins() end
	function p:OnMapChanged() M:RefreshWorldPins() end
	function p:OnCanvasScaleChanged()
		if not E:RescaleMapPins(WorldMap(), worldPins, M.worldPinCount) then M:RefreshWorldPins() end
	end
	function p:OnCanvasSizeChanged() M:RefreshWorldPins() end
	function p:OnShow() M:RefreshWorldPins() end
	function p:OnHide() for _, pin in ipairs(worldPins) do pin:Hide() pin.node = nil end end
	return p
end

function M:HookWorldMap()
	local map = WorldMap()
	if not map or self.worldHooked then return end
	self.worldHooked = true
	provider = provider or CreateProvider()
	E:FollowMap(map, provider)
end

---------------------------------------------------------------------------
-- Minimap
---------------------------------------------------------------------------
local miniPins = {}
local worldCache = setmetatable({}, { __mode = "k" }) -- node -> { continent, north, west }

local function NodeWorld(mapID, node)
	local cached = worldCache[node]
	if cached and cached.x == node.x and cached.y == node.y then return cached[1], cached[2], cached[3] end
	local continent, north, west = WP.WorldPos(mapID, node.x, node.y)
	worldCache[node] = { continent, north, west, x = node.x, y = node.y }
	return continent, north, west
end

-- The continent of a map's nodes (from its first node), cached.
local mapContinent = {}
local function MapContinent(mapID, list)
	local continent = mapContinent[mapID]
	if continent == nil and list[1] then
		continent = NodeWorld(mapID, list[1])
		if continent then mapContinent[mapID] = continent end
	end
	return continent
end

-- The minimap shows the nodes of the zone you are in (far ones on the edge
-- when minimapEdge is on) and, near a border, the nodes of the zones next
-- door that are in range (never on the edge).
--
-- The nodes that can show are picked once into a candidate list: the
-- zone's own and those within twice the minimap's reach. The list is
-- picked again on every refresh from outside the ticker (new nodes,
-- filters, options), on another zone or a wider zoom, and once you have
-- moved further than the reach from where it was picked, so every node in
-- reach is always on it. The ticker leaves the pins alone while nothing
-- that places them changed, and a pin is restyled only for another node
-- or after a refresh from outside.
local tickView = {}
local minimapDirty
local candidates = {}
local picked = { reach = 0 }
local styleEpoch = 0

local function PickCandidates(mapID, continent, north, west, reach)
	wipe(candidates)
	picked.mapID, picked.continent, picked.north, picked.west, picked.reach = mapID, continent, north, west, reach
	local edge, wide = M.db.minimapEdge, reach * 2
	for source, maps in ipairs(PinSources()) do
		for listMap, list in pairs(maps) do
			local here = listMap == mapID
			if here or MapContinent(listMap, list) == continent then
				local onEdge = here and edge
				for _, node in ipairs(list) do
					local c, n, w = NodeWorld(listMap, node)
					if c == continent and (onEdge or (abs(w - west) <= wide and abs(n - north) <= wide)) and M:Shows(node) then
						candidates[#candidates + 1] = { node = node, mapID = listMap, n = n, w = w, edge = onEdge, seen = source == 2 }
					end
				end
			end
		end
	end
	M.candidatePicks = (M.candidatePicks or 0) + 1
end

-- fromTick: the shared ticker (the only caller that may skip work).
function M:RefreshMinimapPins(fromTick, sample)
	local minimap = _G.Minimap
	if not minimap or not minimap:IsVisible() then
		minimapDirty = true
		for _, pin in ipairs(miniPins) do pin:Hide() pin.node = nil end
		self.miniPinCount = 0
		return
	end
	if minimapDirty then fromTick, minimapDirty = nil, nil end
	local mapID, _, _, continent, north, west
	if sample then
		mapID, continent, north, west = sample.mapID, sample.continent, sample.north, sample.west
	elseif fromTick then
		mapID, _, _, continent, north, west = WP.SharedPlayerPos()
	else
		mapID, _, _, continent, north, west = WP.PlayerPos()
	end
	local view = self.active and self.db.minimapPins and E:MapPinGroupShown("gathering", "minimap") and minimap and continent
		and E:CurrentMinimapView(north, west, minimap, tickView, sample)
	-- A tick that hid the pins forgets the view, so the next one shows them.
	if not view then wipe(tickView) end
	if fromTick and view and view.same and picked.mapID == mapID then
		self.minimapSkips = (self.minimapSkips or 0) + 1
		return
	end
	if not fromTick then styleEpoch = styleEpoch + 1 end
	local i = 0
	if view then
		local reach = view.radius * 1.5
		if not fromTick or picked.mapID ~= mapID or picked.continent ~= continent or reach > picked.reach
			or abs(north - picked.north) > picked.reach or abs(west - picked.west) > picked.reach then
			PickCandidates(mapID, continent, north, west, reach)
		end
		for _, entry in ipairs(candidates) do
			local n, w = entry.n, entry.w
			if entry.edge or (abs(w - west) <= reach and abs(n - north) <= reach) then
				local px, py, outside = E:MinimapOffset(view, n, w, true)
				if not outside or entry.edge then
					i = i + 1
					local pin = miniPins[i]
					if not pin then
						pin = CreatePin(minimap)
						miniPins[i] = pin
					end
					E:PlaceMinimapPin(pin, "gathering", minimap)
					if pin.node ~= entry.node or pin.epoch ~= styleEpoch or pin.colors ~= E.colorsVersion then
						pin.node, pin.mapID, pin.colors, pin.seen = entry.node, entry.mapID, E.colorsVersion, entry.seen
						StylePin(pin, entry.node)
						local size = pin:GetWidth() * 0.85
						pin:SetSize(size, size)
						pin.epoch, pin.outside = styleEpoch, nil
						self.minimapStyles = (self.minimapStyles or 0) + 1
					end
					pin.hereMapID = mapID
					outside = outside and true or false
					if pin.outside ~= outside then
						pin.outside = outside
						pin:SetAlpha(PinAlpha(entry.seen) * (outside and 0.5 or 1))
					end
					pin:ClearAllPoints()
					pin:SetPoint("CENTER", minimap, "CENTER", px, py)
					pin:Show()
				end
			end
		end
	else
		picked.mapID = nil
	end
	for j = i + 1, #miniPins do miniPins[j]:Hide() miniPins[j].node = nil end
	self.miniPinCount = i
end

-- The shared minimap driver calls this layer while known nodes can show.
local MINIMAP_TICK = "EldoUI.Gathering.minimap"

local function MinimapTick(sample)
	M:RefreshMinimapPins(true, sample)
end

function M:WatchMinimap()
	local want = false
	if self.active and self.db.minimapPins and _G.Minimap then
		for _, maps in ipairs(PinSources()) do
			if next(maps) then want = true break end
		end
	end
	E:SetMinimapUpdater(MINIMAP_TICK, want, MinimapTick)
end

---------------------------------------------------------------------------
-- Minimap sightings
---------------------------------------------------------------------------
local function Number(value)
	return not E.Secret(value) and type(value) == "number" and value == value and abs(value) < math.huge
end

local function ReadableTable(value)
	return not E.Secret(value) and type(value) == "table" and (not canaccesstable or canaccesstable(value))
end

local function CursorMapPosition(minimap)
	if E:ReadMinimapHybrid() ~= false or not E.RectReady(minimap) then return end
	local scale = E.PlainCall(minimap.GetEffectiveScale, minimap)
	local cx, cy = E.PlainCallEach(minimap.GetCenter, minimap)
	local sx, sy = E.PlainCallEach(GetCursorPosition)
	if not (Number(scale) and scale > 0 and Number(cx) and Number(cy) and Number(sx) and Number(sy)) then return end
	local mapID, _, _, continent, north, west = E.PlainCallEach(WP.SharedPlayerPos)
	if not (Number(mapID) and mapID > 0 and Number(continent) and Number(north) and Number(west)) then return end
	local view = E:MinimapView(north, west, minimap)
	if not (view and Number(view.half) and view.half > 0 and view.height == view.half * 2 and Number(view.radius)
		and view.radius > 0 and view.facingKnown and Number(view.co) and Number(view.si)) then return end
	local px, py = sx / scale - cx, sy / scale - cy
	if not (Number(px) and Number(py)) or abs(px) > view.half or abs(py) > view.half then return end
	if not view.square and px * px + py * py > view.half * view.half then return end
	local east, up = px / view.half * view.radius, py / view.half * view.radius
	if view.rotate then
		east, up = east * view.co + up * view.si, up * view.co - east * view.si
	end
	local vector = E.PlainCall(CreateVector2D, north + up, west - east)
	if not vector then return end
	local returnedMap, point = E.PlainCallEach(C_Map and C_Map.GetMapPosFromWorldPos, continent, vector, mapID)
	if returnedMap ~= mapID or not ReadableTable(point) then return end
	local x, y = E.PlainCallEach(point.GetXY, point)
	if Number(x) and x >= 0 and x <= 1 and Number(y) and y >= 0 and y <= 1 then return mapID, x, y end
end

local lastAttempt
function M:OnMinimapTooltip(tooltip, data)
	if not (self.active and self.db.rememberSeen) or E.Secret(tooltip) or tooltip ~= GameTooltip then return end
	local now = GetTime()
	if lastAttempt and now - lastAttempt < 0.25 then return end
	local minimap = _G.Minimap
	local types = Enum and Enum.TooltipDataType
	if not (minimap and types and types.MinimapMouseover and ReadableTable(data)
		and Clean(rawget(data, "type")) == types.MinimapMouseover
		and E.PlainCall(tooltip.GetOwner, tooltip) == UIParent
		and not E.FrameCheck(minimap, "IsForbidden")
		and E.PlainCall(minimap.IsMouseOver, minimap) == true) then return end
	local primary = E.PlainCall(tooltip.GetPrimaryTooltipInfo, tooltip)
	if not ReadableTable(primary) or Clean(rawget(primary, "getterName")) ~= "GetMinimapMouseover"
		or primary ~= E.PlainCall(tooltip.GetProcessingTooltipInfo, tooltip) or Clean(rawget(primary, "tooltipData")) ~= data then return end
	local lines = rawget(data, "lines")
	if not ReadableTable(lines) or next(lines) ~= 1 or next(lines, 1) ~= nil then return end
	local line = rawget(lines, 1)
	if not ReadableTable(line) then return end
	local name, right = Clean(rawget(line, "leftText")), rawget(line, "rightText")
	if type(name) ~= "string" or E.Secret(right) or (right ~= nil and right ~= "") then return end
	local node = E.NodeSkill and E.NodeSkill:Find(name)
	if not node then return end
	lastAttempt = now
	local mapID, x, y = CursorMapPosition(minimap)
	if mapID and self:RememberSeen(mapID, x, y, name, node.kind) then
		C_Timer.After(0, function() M:RefreshPins() end)
	end
end

local seenHooked
local function HookSeenTooltips()
	if seenHooked or not M.db.rememberSeen then return end
	local processor = rawget(_G, "TooltipDataProcessor")
	local types = Enum and Enum.TooltipDataType
	if not (processor and processor.AddTooltipPostCall and types and types.MinimapMouseover
		and C_TooltipInfo and type(C_TooltipInfo.GetMinimapMouseover) == "function") then return end
	processor.AddTooltipPostCall(types.MinimapMouseover, function(tooltip, data) M:OnMinimapTooltip(tooltip, data) end)
	seenHooked = true
end

---------------------------------------------------------------------------
-- Hooks into Core.lua
---------------------------------------------------------------------------
function M:RefreshPins()
	if not self.active then return end
	HookSeenTooltips()
	self:RefreshWorldPins()
	self:RefreshMinimapPins()
	self:WatchMinimap()
end

function M:EnableMap()
	self:HookWorldMap()
	if not self.worldHooked then
		E:OnBlizzardAddOn("Blizzard_WorldMap", function() if M.active then M:HookWorldMap() M:RefreshWorldPins() end end)
	end
	self:RefreshPins()
end

function M:DisableMap()
	E:SetMinimapUpdater(MINIMAP_TICK, false)
	E.Ticker:UnsubscribeOwner(self)
	for _, pin in ipairs(worldPins) do pin:Hide() end
	for _, pin in ipairs(miniPins) do pin:Hide() end
end

-- The map switch (Core/MapPins.lua): the Map Notes button and keybind hide
-- these pins with every other EldoUI pin.
E:RegisterMapPinLayer("gathering", {
	title = "Gathering nodes", order = 70, continent = false,
	available = function() return M.active and (M.db.worldPins or M.db.minimapPins) and true or false end,
	count = function(uiMapID)
		local n = 0
		for _, maps in ipairs(PinSources()) do
			for _, node in ipairs(maps[uiMapID] or {}) do
				if M:Shows(node) then n = n + 1 end
			end
		end
		return n
	end,
	refresh = function() if M.active then M:RefreshPins() end end,
})
