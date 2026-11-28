-- conUI: crisp edges and light edges on EldoUI's unit frames (Unit Frames >
-- General > All frames).
--
--   Crisp edges  black lines round the health and power bars, the portrait
--                box and the info panel, so one line runs between health and
--                power, and round the cast bar and its icon. They are n
--                screen pixels thick (Automatic: 1 on screens up to 1600
--                pixels high, 2 on taller ones such as 4K); the bars move
--                in by the same amount, so a frame
--                keeps its size. The lines sit over the frame's own 1-pixel
--                border in the skin's color.
--   Light edges  a light line along the top of the health, power and cast
--                bar fill and a fainter one along its bottom, so the bars
--                look slightly raised. They are lines one screen pixel high
--                (two on tall bars) instead of lines painted into the bar
--                texture: a texture is stretched to the bar's height, so its
--                lines blur on a tall bar and vanish on a thin one.
--
-- Only on frames that draw EldoUI's flat look (Unit-frame graphics Modern,
-- or a skin that leaves the frames flat): the Vanilla and Portrait Bars
-- graphics bring their own edges, the orbs their ring, and High contrast
-- keeps its bright 2-pixel borders.
--
-- Rules: presentation only. Textures on EldoUI's own frames, anchored to the
-- bars and to the bar fill (never measured from a health or power value),
-- created once and reused, so a relayout in combat is safe. No OnUpdate.
--
-- API (M.Edges, for Modules/UnitFrames.lua):
--   Edges.Crisp(frame, db)            crisp edges on this frame?
--   Edges.Pixels()                    the crisp edge in screen pixels (1-3)
--   Edges.Inset(frame, db[, on])      how far the bars sit inside the frame's
--                                     edge, in the units of `on` (default the
--                                     frame): the crisp edge, else E.pixel
--   Edges.Paint(frame, db, healthHeight, powerHeight)   after LayoutBars
--   Edges.Castbar(frame, castbar)     after the cast bar's layout
--   Edges.Ring(frame, color)          the pet's happiness border over the
--                                     crisp edges ({ r, g, b }, or nil)
local _, E = ...
local M = E:GetModule("UnitFrames")
local Edges = {}
M.Edges = Edges

-- color: the crisp lines. glossTop, glossBottom: the light the light edges
-- add (ADD blend, white at this alpha). glossTall: a bar at least this many
-- screen pixels high gets a two-pixel top edge. glossMin: a lower bar gets
-- no light edges. autoTall: screens taller than this (physical pixels) get
-- two-pixel crisp edges on Automatic.
E.tokens.unitEdges = E.tokens.unitEdges or {
	color = { 0, 0, 0, 1 }, glossTop = 0.16, glossBottom = 0.07, glossTall = 24, glossMin = 5, autoTall = 1600,
}
local function Token(key) return E.tokens.unitEdges[key] end

local function Settings()
	local edges = M.db and M.db.edges
	return type(edges) == "table" and edges or {}
end

-- Does this frame draw EldoUI's flat look, where the edges belong?
local function Flat(frame, db)
	if M.IsOrb and M.IsOrb(frame, db) then return false end
	if E.db and E.ArtStyle and E:ArtStyle() == "Contrast" then return false end
	local UG = E.UnitGraphics
	if not (UG and UG.Resolve) then return true end
	return UG:Resolve(frame, db, "unit") == "MODERN"
end

function Edges.Pixels()
	local size = tonumber(Settings().size)
	if size then return math.max(1, math.min(3, math.floor(size))) end
	local _, height = GetPhysicalScreenSize()
	return type(height) == "number" and height > Token("autoTall") and 2 or 1
end

function Edges.Crisp(frame, db)
	return Settings().crisp == true and Flat(frame, db or frame.db)
end

function Edges.Inset(frame, db, on)
	if Edges.Crisp(frame, db) then return Edges.Pixels() * E:PixelFor(on or frame) end
	return E.pixel
end

---------------------------------------------------------------------------
-- Crisp lines: four textures round a region (or inside its edge), on an
-- owner frame of their own so their level can sit over the bars.
---------------------------------------------------------------------------
local SIDES = { "top", "bottom", "left", "right" }
local parts = setmetatable({}, { __mode = "k" }) -- region -> { owner = frame, lines = { side = texture } }

local function Part(target, parent)
	local part = parts[target]
	if not part then
		local owner = CreateFrame("Frame", nil, parent)
		owner:SetAllPoints(parent)
		local lines = {}
		for _, side in ipairs(SIDES) do lines[side] = owner:CreateTexture(nil, "OVERLAY") end
		part = { owner = owner, lines = lines }
		parts[target] = part
	end
	return part
end

local function Hide(target)
	local part = parts[target]
	if not part then return end
	for _, side in ipairs(SIDES) do part.lines[side]:Hide() end
end

-- `size` thick round the outside of `target`, or inside its edge; `only`
-- (a side) shows that one line alone.
local function Place(target, parent, level, size, inside, only)
	local part = Part(target, parent)
	part.owner:SetFrameLevel(math.max(level, 0))
	local lines, c = part.lines, Token("color")
	local top, bottom, left, right = lines.top, lines.bottom, lines.left, lines.right
	for _, side in ipairs(SIDES) do
		lines[side]:ClearAllPoints()
		lines[side]:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
	end
	if inside then
		top:SetPoint("TOPLEFT", target, "TOPLEFT")
		top:SetPoint("TOPRIGHT", target, "TOPRIGHT")
		bottom:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT")
		bottom:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT")
		left:SetPoint("TOPLEFT", target, "TOPLEFT")
		left:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT")
		right:SetPoint("TOPRIGHT", target, "TOPRIGHT")
		right:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT")
	else
		top:SetPoint("BOTTOMLEFT", target, "TOPLEFT", -size, 0)
		top:SetPoint("BOTTOMRIGHT", target, "TOPRIGHT", size, 0)
		bottom:SetPoint("TOPLEFT", target, "BOTTOMLEFT", -size, 0)
		bottom:SetPoint("TOPRIGHT", target, "BOTTOMRIGHT", size, 0)
		left:SetPoint("TOPRIGHT", target, "TOPLEFT")
		left:SetPoint("BOTTOMRIGHT", target, "BOTTOMLEFT")
		right:SetPoint("TOPLEFT", target, "TOPRIGHT")
		right:SetPoint("BOTTOMLEFT", target, "BOTTOMRIGHT")
	end
	top:SetHeight(size)
	bottom:SetHeight(size)
	left:SetWidth(size)
	right:SetWidth(size)
	for _, side in ipairs(SIDES) do lines[side]:SetShown(not only or side == only) end
	return lines
end

---------------------------------------------------------------------------
-- Light edges: two lines on the bar's fill, so they end where the fill
-- ends. The bar height comes from the layout's settings, never from the bar.
---------------------------------------------------------------------------
local glosses = setmetatable({}, { __mode = "k" }) -- bar -> { top = texture, bottom = texture }

local function Gloss(bar, height, px, on)
	local gloss = glosses[bar]
	local pixels = on and type(height) == "number" and px > 0 and height / px or 0
	local fill = pixels >= Token("glossMin") and bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	if not fill then
		if gloss then
			gloss.top:Hide()
			gloss.bottom:Hide()
		end
		return
	end
	if not gloss then
		gloss = { top = bar:CreateTexture(nil, "OVERLAY", nil, -8), bottom = bar:CreateTexture(nil, "OVERLAY", nil, -8) }
		glosses[bar] = gloss
	end
	local top, bottom = gloss.top, gloss.bottom
	top:SetColorTexture(1, 1, 1, Token("glossTop"))
	bottom:SetColorTexture(1, 1, 1, Token("glossBottom"))
	top:SetBlendMode("ADD")
	bottom:SetBlendMode("ADD")
	top:ClearAllPoints()
	top:SetPoint("TOPLEFT", fill, "TOPLEFT")
	top:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
	top:SetHeight((pixels >= Token("glossTall") and 2 or 1) * px)
	bottom:ClearAllPoints()
	bottom:SetPoint("BOTTOMLEFT", fill, "BOTTOMLEFT")
	bottom:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
	bottom:SetHeight(px)
	top:Show()
	bottom:Show()
end

-- The pet frame's happiness border (UpdateHappiness colors the frame's own
-- border, which the crisp lines cover): a ring in that color inside the
-- frame's edge, over the crisp lines. `color` nil: no happiness border.
local rings = setmetatable({}, { __mode = "k" }) -- frame -> { r, g, b } or false

local function PaintRing(frame, crisp, size)
	local color = rings[frame]
	if not (crisp and color) then
		Hide(frame)
		return
	end
	local level = frame:GetFrameLevel() + (M.LEVELS and M.LEVELS.graphics or 10)
	local lines = Place(frame, frame.art, level, size, true)
	for _, side in ipairs(SIDES) do lines[side]:SetColorTexture(color[1], color[2], color[3], 1) end
end

function Edges.Ring(frame, color)
	rings[frame] = type(color) == "table" and color or false
	if not frame.db then return end
	PaintRing(frame, Edges.Crisp(frame, frame.db), Edges.Pixels() * E:PixelFor(frame))
end

---------------------------------------------------------------------------
-- The frame's bars, portrait and info panel (after LayoutBars, which moved
-- the bars in by Edges.Inset). Health, portrait and info panel share an
-- owner level under the power bar; the power bar's lines ride on the power
-- bar itself, so they follow it onto its own mover (detached) and over the
-- health bar (inset).
---------------------------------------------------------------------------
function Edges.Paint(frame, db, healthHeight, powerHeight)
	db = db or frame.db
	if not db then return end
	local settings = Settings()
	local flat = Flat(frame, db)
	local crisp = settings.crisp == true and flat
	local px = E:PixelFor(frame)
	local size = Edges.Pixels() * px
	local level = frame:GetFrameLevel() + (M.LEVELS and M.LEVELS.edges or 5)
	PaintRing(frame, crisp, size)

	if crisp then Place(frame.health, frame.art, level, size, false) else Hide(frame.health) end
	local holder = frame.portraitHolder
	local box = db.portrait == "boxLeft" or db.portrait == "boxRight"
	if crisp and frame.portraitShown and db.portrait ~= "overlay" then
		-- A portrait box shares the frame's outer edge: its lines go inside it.
		Place(holder, frame.art, level, size, box)
	else
		Hide(holder)
	end
	if crisp and frame.infoPanel:IsShown() then Place(frame.infoPanel, frame.art, level, size, false) else Hide(frame.infoPanel) end
	-- A detached power bar sits on its own mover, outside the frame's scale:
	-- its screen pixel is measured on the bar.
	local power = frame.power
	local powerPx = E:PixelFor(power)
	if crisp and (db.powerHeight or 0) > 0 then
		Place(power, power, power:GetFrameLevel() + 1, Edges.Pixels() * powerPx, false)
	else
		Hide(power)
	end

	local gloss = settings.gloss == true and flat
	Gloss(frame.health, healthHeight, px, gloss)
	Gloss(power, powerHeight, powerPx, gloss)
end

-- The cast bar: lines round the bar, and inside the icon's box (an icon
-- beside the bar shares the bar's outer edge; an icon inside the bar only
-- needs its line toward the text); the icon picture moves in by the edge.
-- Without crisp edges the picture keeps its one-pixel inset.
local INNER_SIDE = { LEFT = "right", RIGHT = "left" } -- icon position -> its side toward the text
function Edges.Castbar(frame, castbar)
	local settings = Settings()
	local flat = Flat(frame, frame.db)
	local crisp = settings.crisp == true and flat
	local px = E:PixelFor(castbar)
	local size = Edges.Pixels() * px
	local inset = crisp and size or E.pixel
	castbar.icon:ClearAllPoints()
	castbar.icon:SetPoint("TOPLEFT", inset, -inset)
	castbar.icon:SetPoint("BOTTOMRIGHT", -inset, inset)
	if crisp then
		Place(castbar, castbar, castbar:GetFrameLevel() + 1, size, false)
		local icon, cast = castbar.iconFrame, castbar.settings or {}
		local only = cast.iconAttach == "INSIDE" and INNER_SIDE[cast.iconPosition == "RIGHT" and "RIGHT" or "LEFT"] or nil
		Place(icon, icon, icon:GetFrameLevel() + 1, size, true, only)
	else
		Hide(castbar)
		Hide(castbar.iconFrame)
	end
	Gloss(castbar, castbar.barHeight, px, settings.gloss == true and flat)
end

-- A new UI scale or screen size changes how many UI units a screen pixel is:
-- the frames lay out again (the 1-pixel border follows by itself). A new
-- screen size can also change Automatic's thickness while the pixel stays
-- one unit (pixel-perfect scale).
local function Relayout(onlyAuto)
	local settings = Settings()
	if not (M.active and E.RefreshModule) then return end
	if onlyAuto and not (settings.crisp and tonumber(settings.size) == nil) then return end
	if settings.crisp or settings.gloss then E:RefreshModule(M, true) end
end
if E.RegisterPixelCallback then E:RegisterPixelCallback(function() Relayout(false) end) end
E:RegisterEvent("DISPLAY_SIZE_CHANGED", function() Relayout(true) end, Edges)
