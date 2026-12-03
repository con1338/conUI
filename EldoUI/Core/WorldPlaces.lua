-- Read public map places from the game and label their source.
local _, E = ...
local L = E.L
local WP = {}
E.WorldPlaces = WP

local Clean = E.Plain
local FACTION = { [0] = "Neutral", [1] = "Horde", [2] = "Alliance" }

function WP:Source(place)
	if place.source == "game" then return L["Flight-master position from the game."] end
	if place.source == "checked" then return L["WoW: Forever position, checked in game."] end
	if place.source == "classic" then return L["Classic position from the Loot Guide's data; WoW: Forever may differ."] end
end

function WP:ServiceSide(factionID)
	factionID = Clean(factionID)
	local sides = E.worldPlaceFactionSides
	return type(factionID) == "number" and sides and sides[factionID] or nil
end

local function Coordinates(position)
	position = Clean(position)
	if type(position) ~= "table" then return end
	local x, y
	local getXY = Clean(position.GetXY)
	if type(getXY) == "function" then
		x, y = E.PlainCallAll(getXY, position)
	else
		x, y = Clean(position.x), Clean(position.y)
	end
	if type(x) == "number" and type(y) == "number" and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
end

-- Discovery data belongs to the current character and can change between reads.
-- A node with no readable coordinates can still be used in a discovery list.
function WP:FlightNodes(uiMapID)
	local places = {}
	uiMapID = Clean(uiMapID)
	if type(uiMapID) ~= "number" then return places end
	local nodes = C_TaxiMap and E.PlainCall(C_TaxiMap.GetTaxiNodesForMap, uiMapID)
	if type(nodes) ~= "table" then return places end
	for _, node in ipairs(nodes) do
		node = Clean(node)
		if type(node) == "table" then
			local id, factionCode = Clean(node.nodeID), Clean(node.faction)
			local faction = FACTION[factionCode]
			if type(id) == "number" and id > 0 and faction then
				local x, y = Coordinates(node.position)
				local name = Clean(node.name)
				places[#places + 1] = {
					key = "f:" .. id, kind = "flight", uiMapID = uiMapID, nodeID = id,
					x = x, y = y, name = type(name) == "string" and name or L["Flight master"],
					faction = faction ~= "Neutral" and faction or nil,
					isUndiscovered = Clean(node.isUndiscovered), atlas = Clean(node.atlasName),
					source = "game", checked = true,
				}
			end
		end
	end
	return places
end

-- Names and coordinates may become readable independently of each other.
function WP:NativeEntrances(uiMapID)
	uiMapID = Clean(uiMapID)
	if type(uiMapID) ~= "number" then return end
	local records = C_EncounterJournal and E.PlainCall(C_EncounterJournal.GetDungeonEntrancesForMap, uiMapID)
	if type(records) ~= "table" then return end
	local places = {}
	for _, entry in ipairs(records) do
		entry = Clean(entry)
		if type(entry) == "table" then
			local name = Clean(entry.name)
			if type(name) ~= "string" or name == "" then name = nil end
			local x, y = Coordinates(entry.position)
			if name or x then places[#places + 1] = { name = name, x = x, y = y } end
		end
	end
	return places
end

local function ContinentMap(uiMapID)
	if not (C_Map and C_Map.GetMapInfo) then return end
	local continentType = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
	local seen = {}
	while type(uiMapID) == "number" and uiMapID > 0 and not seen[uiMapID] do
		seen[uiMapID] = true
		local info = E.PlainCall(C_Map.GetMapInfo, uiMapID)
		if type(info) ~= "table" then return end
		if Clean(info.mapType) == continentType then return uiMapID end
		uiMapID = Clean(info.parentMapID)
	end
end

function WP:NearestFlight(uiMapID, side, continent, north, west, toWorld)
	local best, distance
	local seen = {}
	local function Consider(mapID)
		for _, place in ipairs(self:FlightNodes(mapID) or {}) do
			if place.x and not seen[place.nodeID] and (not place.faction or place.faction == side) then
				local world, y, x = toWorld(mapID, place.x, place.y)
				if world == continent and y and x then
					seen[place.nodeID] = true
					local yardsSquared = (y - north)^2 + (x - west)^2
					if not distance or yardsSquared < distance then
						best, distance = place, yardsSquared
					end
				end
			end
		end
	end

	-- The player's map wins an exact tie. Node IDs link the two map views.
	Consider(uiMapID)
	local parent = ContinentMap(uiMapID)
	if parent and parent ~= uiMapID then Consider(parent) end
	return best
end
