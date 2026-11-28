-- conUI: Dark bars on EldoUI's unit frames (Unit Frames > General > All
-- frames). One look for every class and unit: the health bar of every frame
-- in one dark color, its empty part in a lighter one, so lost health still
-- reads at a glance. The colors move into the texts instead (Colored texts):
-- the name in the class color (players) or the reaction color (NPCs), the
-- health value from green to red by health.
--
-- What stays: the dead, ghost, offline and tapped colors (Effects), the
-- power bar in its power color (General > Colors), the orbs of the Orbs
-- style. A name or health text that already carries a color tag keeps it.
--
-- Rules: presentation only. Colors are fixed settings handed to the bars;
-- the health color of the text comes from the game's own color curve
-- ([healthcolor], Core/Tags.lua), so no health value is read here.
--
-- API (M.Dark, for Modules/UnitFrames.lua and its options page):
--   Dark.Active([frame])     Dark bars on (for this frame)?
--   Dark.FillColor()         r, g, b of the dark health bar
--   Dark.Fill(frame, bar)    paints the dark fill; false when Dark bars are off
--   Dark.Well(frame)         paints the lighter empty part; false when off
--   Dark.Tags(frame)         adds the color tags to frame.tags (name, health)
local _, E = ...
local M = E:GetModule("UnitFrames")
local Dark = {}
M.Dark = Dark

local FILL, WELL = { 0.17, 0.155, 0.24 }, { 0.47, 0.44, 0.5 }

local function Settings()
	local dark = M.db and M.db.dark
	return type(dark) == "table" and dark or {}
end

local function Color(key, fallback)
	local c = Settings()[key]
	if type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number" then return c end
	return fallback
end

function Dark.Active(frame)
	if Settings().enabled ~= true then return false end
	if frame and M.IsOrb and M.IsOrb(frame, frame.db) then return false end
	return true
end

function Dark.FillColor()
	local c = Color("fill", FILL)
	return c[1], c[2], c[3]
end

function Dark.Fill(frame, bar)
	if not (bar and Dark.Active(frame)) then return false end
	bar:SetStatusBarColor(Dark.FillColor())
	return true
end

function Dark.Well(frame)
	if not Dark.Active(frame) then return false end
	local UG = E.UnitGraphics
	if UG and UG.PaintWell then UG:PaintWell(frame.health, "CUSTOM", frame.unit, Color("well", WELL)) end
	return true
end

-- Reaction first, class after it: a player's class color wins over the
-- reaction color, an NPC (no class color) keeps the reaction color.
local NAME_COLOR, HEALTH_COLOR = "[reactioncolor][classcolor]", "[healthcolor]"

function Dark.Tags(frame)
	local tags = frame.tags
	if not (type(tags) == "table" and Dark.Active(frame) and Settings().texts ~= false) then return end
	local name, health = tags.name, tags.health
	if type(name) == "string" and name ~= "" and not name:find("color%]") then tags.name = NAME_COLOR .. name end
	-- [healthcolor] colors the whole text only as the first tag.
	if type(health) == "string" and health ~= "" and not health:find("color%]") then tags.health = HEALTH_COLOR .. health end
end
