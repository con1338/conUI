-- EldoUI Loot Guide: the mining loop on the world map and the minimap
-- (Mining.lua). Only the loop you follow or chose to show is drawn: its
-- ring as a line, its stops as dots, the stop the arrow points at larger,
-- the side stops (short detours) smaller. The world map shows it on every
-- map of its continent (the zone maps it crosses and the continent map);
-- the minimap shows the part within its edge. The map switch of Map Notes
-- hides it with every other EldoUI pin ("Mining route").
local _, E = ...
local LG = E.LootGuide
local M = LG.Mining

local abs, max, min, sqrt = math.abs, math.max, math.min, math.sqrt

local LAYER = "miningRoute"
local RING = { 0.2, 0.85, 1, 0.9 }       -- teal: none of the ore icons has it
local TARGET = { 1, 0.3, 0.9, 1 }        -- magenta: the stop the arrow points at
local SIDE = { 0.2, 0.85, 1, 0.55 }
local WORLD_WIDTH, MINI_WIDTH = 3, 2     -- line width in screen pixels
local WORLD_DOT, MINI_DOT = 7, 5         -- dot size in screen pixels

local function WP()
	return E.Waypoints
end

local function Try(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, value = pcall(fn, ...)
	if ok then return value end
end

---------------------------------------------------------------------------
-- Geometry (pure: the tests use it)
---------------------------------------------------------------------------
-- A map's world rectangle and its inverse: { continent, north0, west0, a,
-- b, c, d, det } with north = north0 + x a + y c, west = west0 + x b + y d.
local rects = {}
function M.MapRect(mapID)
	local rect = rects[mapID]
	if rect ~= nil then return rect or nil end
	rect = false
	local wp = WP()
	if wp and wp.WorldPos and type(mapID) == "number" then
		local c0, n0, w0 = wp.WorldPos(mapID, 0, 0)
		local c1, n1, w1 = wp.WorldPos(mapID, 1, 0)
		local c2, n2, w2 = wp.WorldPos(mapID, 0, 1)
		if c0 and c0 == c1 and c0 == c2 then
			local a, b, c, d = n1 - n0, w1 - w0, n2 - n0, w2 - w0
			local det = a * d - b * c
			if abs(det) > 1e-9 then rect = { c0, n0, w0, a, b, c, d, det } end
		end
	end
	rects[mapID] = rect
	return rect or nil
end

-- A stop's place on a map (0..1 inside it), from its yards (X east, Y north).
function M.MapXY(rect, X, Y)
	local dn, dw = Y - rect[2], -X - rect[3]
	return (dn * rect[7] - rect[6] * dw) / rect[8], (rect[4] * dw - rect[5] * dn) / rect[8]
end

-- The part of the segment (x1,y1)-(x2,y2) inside the square of half width
-- h around 0,0 (Liang-Barsky), or nil.
function M.ClipSquare(x1, y1, x2, y2, h)
	local t0, t1 = 0, 1
	local dx, dy = x2 - x1, y2 - y1
	local function Edge(p, q)
		if p == 0 then return q >= 0 end
		local t = q / p
		if p < 0 then
			if t > t1 then return false end
			if t > t0 then t0 = t end
		else
			if t < t0 then return false end
			if t < t1 then t1 = t end
		end
		return true
	end
	if not (Edge(-dx, x1 + h) and Edge(dx, h - x1) and Edge(-dy, y1 + h) and Edge(dy, h - y1)) then return nil end
	return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
end

-- The part of the segment inside the circle of radius r around 0,0, or nil.
function M.ClipCircle(x1, y1, x2, y2, r)
	local dx, dy = x2 - x1, y2 - y1
	local a = dx * dx + dy * dy
	local c = x1 * x1 + y1 * y1 - r * r
	if a == 0 then
		if c <= 0 then return x1, y1, x2, y2 end
		return nil
	end
	local b = 2 * (x1 * dx + y1 * dy)
	local disc = b * b - 4 * a * c
	if disc < 0 then return nil end
	local s = sqrt(disc)
	local t0, t1 = max(0, (-b - s) / (2 * a)), min(1, (-b + s) / (2 * a))
	if t0 > t1 then return nil end
	return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
end

---------------------------------------------------------------------------
-- Line and dot pools
---------------------------------------------------------------------------
local function Pool(frame)
	frame.lines, frame.dots = frame.lines or {}, frame.dots or {}
	frame.lineCount, frame.dotCount = 0, 0
end

local function Line(frame, point, x1, y1, x2, y2, width, color)
	frame.lineCount = frame.lineCount + 1
	local line = frame.lines[frame.lineCount]
	if not line then
		line = frame:CreateLine(nil, "ARTWORK")
		frame.lines[frame.lineCount] = line
	end
	line:SetThickness(width)
	line:SetColorTexture(color[1], color[2], color[3], color[4])
	line:SetStartPoint(point, frame, x1, y1)
	line:SetEndPoint(point, frame, x2, y2)
	line:Show()
end

local function Dot(frame, point, x, y, size, color)
	frame.dotCount = frame.dotCount + 1
	local dot = frame.dots[frame.dotCount]
	if not dot then
		dot = frame:CreateTexture(nil, "OVERLAY")
		dot:SetTexture(E.media.flat)
		frame.dots[frame.dotCount] = dot
	end
	dot:SetSize(size, size)
	dot:SetVertexColor(color[1], color[2], color[3], color[4])
	dot:ClearAllPoints()
	dot:SetPoint("CENTER", frame, point, x, y)
	dot:Show()
end

local function HideRest(frame)
	for i = frame.lineCount + 1, #frame.lines do frame.lines[i]:Hide() end
	for i = frame.dotCount + 1, #frame.dots do frame.dots[i]:Hide() end
end

---------------------------------------------------------------------------
-- World map
---------------------------------------------------------------------------
local worldLayer, follower

local function WorldMap()
	local map = _G.WorldMapFrame
	return (type(map) == "table" and map.GetCanvas) and map or nil
end

local function DrawWorld()
	local map = WorldMap()
	if not worldLayer then return end
	Pool(worldLayer)
	local entry = M:Shown()
	local shownMap = map and map:IsShown() and map.GetMapID and Try(map.GetMapID, map)
	if not (entry and shownMap and LG.active and E:MapPinGroupShown(LAYER, "world", shownMap)) then
		HideRest(worldLayer)
		return
	end
	local rect = M.MapRect(shownMap)
	if not (rect and rect[1] == entry.continent) then
		HideRest(worldLayer)
		return
	end
	local canvas = map:GetCanvas()
	-- Under the game's quest and group pins, in EldoUI's order of layers.
	if E.MapPinLevel then
		local level = Try(E.MapPinLevel, E, LAYER, map, canvas)
		if type(level) == "number" and worldLayer.eldoLevel ~= level then
			worldLayer.eldoLevel = level
			worldLayer:SetFrameLevel(level)
		end
	end
	local width, height = canvas:GetSize()
	if not width or width <= 0 then
		HideRest(worldLayer)
		return
	end
	local scale = map.GetCanvasScale and Try(map.GetCanvasScale, map) or 1
	scale = max(scale or 1, 0.01)
	local followed, target = M:Active()
	if followed ~= entry then target = nil end   -- a preview of another loop: no stop of it is the arrow's
	local stops = entry.stops
	local n = #stops
	local function At(stop)
		local x, y = M.MapXY(rect, stop.X, stop.Y)
		return x * width, -y * height
	end
	for i = 1, n do
		local x1, y1 = At(stops[i])
		local x2, y2 = At(stops[i == n and 1 or i + 1])
		Line(worldLayer, "TOPLEFT", x1, y1, x2, y2, WORLD_WIDTH / scale, RING)
	end
	for _, pk in ipairs(entry.pickups or {}) do
		local x, y = At(pk.stop)
		Dot(worldLayer, "TOPLEFT", x, y, WORLD_DOT * 0.7 / scale, SIDE)
	end
	for i = 1, n do
		local x, y = At(stops[i])
		if i == target then
			Dot(worldLayer, "TOPLEFT", x, y, WORLD_DOT * 1.8 / scale, TARGET)
		else
			Dot(worldLayer, "TOPLEFT", x, y, WORLD_DOT / scale, RING)
		end
	end
	HideRest(worldLayer)
end

local function HookWorld()
	local map = WorldMap()
	if not map or follower then return end
	worldLayer = CreateFrame("Frame", nil, map:GetCanvas())
	worldLayer:SetAllPoints(map:GetCanvas())
	worldLayer:SetFrameLevel((map:GetCanvas():GetFrameLevel() or 1) + 30)
	follower = {}
	follower.RefreshAllData = DrawWorld
	follower.OnMapChanged = DrawWorld
	follower.OnCanvasScaleChanged = DrawWorld
	follower.OnCanvasSizeChanged = DrawWorld
	follower.OnShow = DrawWorld
	E:FollowMap(map, follower)
end

---------------------------------------------------------------------------
-- Minimap
---------------------------------------------------------------------------
local MINI = "LootGuide:miningRoute"
local miniLayer, miniView
local miniDirty = true

local function DrawMini(sample)
	local minimap = _G.Minimap
	if not minimap then return end
	if not miniLayer then
		miniLayer = CreateFrame("Frame", nil, minimap)
		miniLayer:SetAllPoints(minimap)
		miniLayer:SetFrameLevel((minimap:GetFrameLevel() or 1) + 4)
	end
	local entry = M:Shown()
	-- Not on the hybrid minimap (its own map texture: the offsets do not fit), as the map notes.
	local view = entry and sample and sample.hybrid == false and sample.continent == entry.continent
		and E:MapPinGroupShown(LAYER, "minimap") and E:CurrentMinimapView(sample.north, sample.west, minimap, miniView, sample)
	if view then miniView = view end
	if view and view.same and not miniDirty and not sample.force then return end
	miniDirty = false
	Pool(miniLayer)
	if not view then
		HideRest(miniLayer)
		return
	end
	local half = view.half
	local clip = view.square and M.ClipSquare or M.ClipCircle
	local followed, target = M:Active()
	if followed ~= entry then target = nil end   -- a preview of another loop: no stop of it is the arrow's
	local stops = entry.stops
	local n = #stops
	local function At(stop)
		local px, py = E:MinimapOffset(view, stop.Y, -stop.X)
		return px, py
	end
	for i = 1, n do
		local x1, y1 = At(stops[i])
		local x2, y2 = At(stops[i == n and 1 or i + 1])
		local a, b, c, d = clip(x1, y1, x2, y2, half)
		if a then Line(miniLayer, "CENTER", a, b, c, d, MINI_WIDTH, RING) end
	end
	for _, pk in ipairs(entry.pickups or {}) do
		local x, y, outside = E:MinimapOffset(view, pk.stop.Y, -pk.stop.X)
		if not outside then Dot(miniLayer, "CENTER", x, y, MINI_DOT * 0.7, SIDE) end
	end
	for i = 1, n do
		local x, y, outside = E:MinimapOffset(view, stops[i].Y, -stops[i].X, i == target)
		if i == target then
			Dot(miniLayer, "CENTER", x, y, MINI_DOT * 1.8, TARGET)
		elseif not outside then
			Dot(miniLayer, "CENTER", x, y, MINI_DOT, RING)
		end
	end
	HideRest(miniLayer)
end

-- The minimap now (its updater runs only when you move or it zooms).
local function MiniNow()
	local minimap, W = _G.Minimap, WP()
	if not (minimap and minimap.IsVisible and minimap:IsVisible() and W and W.SharedPlayerPos) then return end
	local mapID, _, _, continent, north, west = W.SharedPlayerPos()
	local view = continent and E.MinimapView and E:MinimapView(north, west, minimap)
	if not view then return end
	local hybrid = E.ReadMinimapHybrid and E:ReadMinimapHybrid()
	DrawMini({ mapID = mapID, continent = continent, north = north, west = west, view = view, hybrid = hybrid, force = true })
end

function M:Redraw()
	if not follower then HookWorld() end
	DrawWorld()
	miniDirty = true
	local want = LG.active and M:Shown() ~= nil
	E:SetMinimapUpdater(MINI, want, DrawMini)
	if want then
		MiniNow()
	elseif miniLayer then
		Pool(miniLayer)
		HideRest(miniLayer)
	end
end

if E.RegisterMapPinLayer then
	E:RegisterMapPinLayer(LAYER, {
		title = "Mining route", order = 72, continent = true,
		available = function() return LG.active and M:Shown() ~= nil end,
		count = function() return M:Shown() and #M:Shown().stops or 0 end,
		refresh = function() M:Redraw() end,
	})
end

if E.OnBlizzardAddOn then
	E:OnBlizzardAddOn("Blizzard_WorldMap", function()
		if M:Shown() then M:Redraw() end
	end)
end
