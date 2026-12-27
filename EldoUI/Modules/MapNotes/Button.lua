-- EldoUI Map Notes: the button on the world map and its menu.
--
-- A small EldoUI box at the top right of the map canvas. Click: a menu with
-- "Show map notes" (every EldoUI pin, Core/MapPins.lua), one tick per
-- group with its count on this map, and "Also on continent maps" with one
-- tick per group that may show there. Shift-click: show or hide everything.
-- The same ticks also go into the world map's own filter menu through
-- Menu.ModifyMenu, Blizzard's public hook for addon menu entries.
--
-- The button is our own frame parented to WorldMapFrame; nothing is added
-- to Blizzard's tables (no AddOverlayFrame, which taints). If another addon
-- already has a button in that corner (HandyNotes plugins do), ours steps
-- left of it.
local _, E = ...
local L = E.L
local M = E.MapNotes

local Try = M.Try
local BUTTON = 26
local WIDE = 220 -- a child wider than this is a part of the map, not a button

---------------------------------------------------------------------------
-- Menu (shared by the button and the map's filter menu)
---------------------------------------------------------------------------
local function ShownMap()
	local map = M.WorldMap and M.WorldMap()
	local id = map and map.GetMapID and map:GetMapID()
	if issecretvalue and issecretvalue(id) then return end
	return id
end

local GROUP_DESCRIPTIONS = {
	user = L["Notes you added with Alt+right-click or /eui mapnote add."],
	classicRares = L["Rare creatures from the Loot Guide's data, with their drops. Needs the Loot Guide and its data; values are Classic's, WoW: Forever may differ."],
	metRares = L["Pins where you stood when you targeted or pointed at a rare creature outdoors. Kept for all your characters. Right-click a pin to forget it."],
	waypoints = L["Pins of the Waypoints module. Its own settings decide which waypoints exist."],
	gathering = L["Pins of the Gathering module. Its own settings decide which nodes it records."],
	entrances = L["The Loot Guide's dungeon and raid entrance pins on the world map."],
	transport = L["Flight masters, boats, zeppelins, the tram and portals from Transport Maps."],
	zonequests = L["Quest givers shown by the Leveling and quests settings."],
	attunements = L["Attunement steps from the Journal."],
	["pack:journal"] = L["Notes you saved in your Journal."],
	["pack:services"] = L["City services on the world map and minimap. Flight masters use the game map when available. Other locations use the Loot Guide's data."],
	handynotes = L["Show HandyNotes' pins (with all its plugins). Off turns HandyNotes off until you check it again."],
}

local function GroupAvailable(layer)
	return not layer.available or E.PlainCall(layer.available)
end

local function GroupLabel(layer, uiMapID)
	local label = E:Translate(layer.title) or layer.id
	if not (layer.count and uiMapID and GroupAvailable(layer) and E:MapPinGroupOnMap(layer.id, uiMapID)) then return label end
	local count = E.PlainCall(layer.count, uiMapID)
	if type(count) == "number" and count > 0 then
		return ("%s  %s%d|r"):format(label, E:TextHex("secondary"), count)
	end
	return label
end

function M:BuildDetailMenu(menu)
	local selected = self:MapDetail()
	for _, detail in ipairs(self.detailModes) do
		menu:CreateRadio(self.detailLabels[detail], function() return selected == detail end, function()
			self:ChangeMapDetail(detail)
		end)
	end
	if self:CanUndoMapDetail() then
		menu:CreateDivider()
		menu:CreateButton(L["Undo"], function() self:ChangeMapDetail("undo") end)
	end
end

function M:UpdateGroupOptions(canvas)
	local uiMapID = ShownMap()
	canvas.detail:SetText(self.detailLabels[self:MapDetail()])
	E.UIKit.RefitButton(canvas.detail)
	for _, layer in ipairs(E:MapPinLayers()) do
		local row = canvas.rows[layer.id]
		if row then
			row.label:SetText(GroupLabel(layer, uiMapID))
			row.switch:SetChecked(E:MapPinGroupConfigured(layer.id))
		end
	end
end

function M:LayoutGroupOptions(canvas, width)
	local Kit = E.UIKit
	-- Tall enough for the switch with its padded hit area, so rows never share clicks.
	local rowHeight = math.max(E.tokens.height.row, Kit.SWITCH_HEIGHT + 6, math.ceil(E.tokens.size.body * E:TextScale()) + 8)
	if not canvas.rows then
		canvas.rows = {}
		canvas.heading = Kit.Text(canvas, E.tokens.size.body, "LEFT")
		canvas.heading:SetText(L["Map detail"])
		canvas.detail = Kit.Button(canvas, { minWidth = 100, onClick = function(button)
			Kit.ContextMenu(button, function(_, root) self:BuildDetailMenu(root) end, { at = "owner" })
		end })
	end
	canvas.heading:SetPoint("TOPLEFT", 0, -6)
	canvas.detail:SetPoint("TOPRIGHT")
	local layers = E:MapPinLayers()
	local visible = {}
	for index, layer in ipairs(layers) do
		local id = layer.id
		local row = canvas.rows[id]
		if not row then
			row = CreateFrame("Frame", nil, canvas)
			canvas.rows[id] = row
			row.label = Kit.Text(row, E.tokens.size.body, "LEFT")
			row.label:SetWordWrap(false)
			row.switch = Kit.Switch(row, {
				tipTitle = E:Translate(layer.title), tip = GROUP_DESCRIPTIONS[id] or E:Translate(layer.desc),
				onChange = function(on)
					E:SetMapPinGroupShown(id, on, true)
					E:RefreshConfig()
				end,
			})
			row.switch:SetPoint("RIGHT", 0, 0)
			row.label:SetPoint("LEFT", 0, 0)
			row.label:SetPoint("RIGHT", row.switch, "LEFT", -8, 0)
		end
		visible[id] = true
		row:SetSize(width, rowHeight)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -(index * rowHeight))
		row:Show()
	end
	for id, row in pairs(canvas.rows) do
		if not visible[id] then row:Hide() end
	end
	self:UpdateGroupOptions(canvas)
	return (#layers + 1) * rowHeight
end

function M:BuildMenu(root, uiMapID, compact)
	if not compact then root:CreateTitle(M.AccentHex() .. L["Map Notes"] .. "|r") end
	root:CreateCheckbox(L["Show map notes"], function() return E:MapPinsShown() end, function()
		M:Toggle(not E:MapPinsShown())
	end)
	self:BuildDetailMenu(root:CreateButton(L["Map detail"]))
	root:CreateDivider()
	for _, layer in ipairs(E:MapPinLayers()) do
		if GroupAvailable(layer) then
			local id = layer.id
			root:CreateCheckbox(GroupLabel(layer, uiMapID), function()
				return E:MapPinGroupConfigured(id)
			end, function()
				E:SetMapPinGroupShown(id, not E:MapPinGroupConfigured(id))
				self:UpdateButton()
				E:RefreshConfig()
			end)
		end
	end
	local continent
	for _, layer in ipairs(E:MapPinLayers()) do
		if GroupAvailable(layer) and E:MapPinGroupWideTick(layer.id) then
			local id = layer.id
			continent = continent or root:CreateButton(L["Also on continent maps"])
			continent:CreateCheckbox(E:Translate(layer.title) or id, function() return E:MapPinGroupOnWideMaps(id) end, function()
				E:SetMapPinGroupOnWideMaps(id, not E:MapPinGroupOnWideMaps(id))
			end)
		end
	end
	root:CreateDivider()
	root:CreateCheckbox(L["On the minimap"], function() return M.db.minimapPins end, function()
		M.db.minimapPins = not M.db.minimapPins
		E:RefreshAllMapPins()
	end)
	root:CreateCheckbox(L["Hide completed"], function() return M.db.hideDone end, function()
		M.db.hideDone = not M.db.hideDone
		E:RefreshAllMapPins()
	end)
	local hidden = M:HiddenCount()
	if hidden > 0 then
		root:CreateButton((L["Show hidden points again (%d)"]):format(hidden), function() M:ResetHidden() end)
	end
	if not compact then
		if M.HandyNotes and M:HandyNotes() then
			root:CreateButton(L["Open HandyNotes settings"], function() M:OpenHandyNotes() end)
		end
	end
end

---------------------------------------------------------------------------
-- Button
---------------------------------------------------------------------------
local button

local function Container(map)
	return map.ScrollContainer or (map.GetCanvasContainer and map:GetCanvasContainer())
end

-- Step left of whatever other addons have in the top right corner: small
-- buttons near it, and wider ones that reach into the button's row.
local function Place()
	local map = M.WorldMap and M.WorldMap()
	if not (button and map) then return end
	local container = Container(map)
	if not container then return end
	local top, right = container:GetTop(), container:GetRight()
	local offset = 4
	if top and right then
		local leftmost = right - offset
		local blockers = {}
		local function Scan(parent)
			for _, child in ipairs({ parent:GetChildren() }) do
				if child ~= button and child.IsShown and child:IsShown() and child.GetTop then
					local ct, cr, cl = child:GetTop(), child:GetRight(), child:GetLeft()
					local w, h = child:GetWidth() or 0, child:GetHeight() or 0
					local small = w <= 48 and h <= 48
					local inRow = ct and ct > top - 4 - BUTTON and ct - h < top - 4
					if ct and cr and cl and w > 0 and cr <= right + 4
						and (small and math.abs(ct - top) <= 40 or w <= WIDE and h <= 48 and inRow) then
						blockers[#blockers + 1] = { left = cl, right = cr }
					end
				end
			end
		end
		Scan(map)
		Scan(container)
		-- From right to left, so each one pushes the button on to the next.
		table.sort(blockers, function(a, b) return a.right > b.right end)
		for _, blocker in ipairs(blockers) do
			if blocker.right > leftmost - 4 - BUTTON then leftmost = math.min(leftmost, blocker.left - 4) end
		end
		offset = right - leftmost
	end
	button:ClearAllPoints()
	button:SetPoint("TOPRIGHT", container, "TOPRIGHT", -offset, -4)
end

function M:UpdateButton()
	if not button then return end
	local show = self.active and self.db.mapButton
	button:SetShown(show and true or false)
	if not show then return end
	local on = E:MapPinsShown()
	button.underline:SetShown(on)
	button.icon:SetDesaturated(not on)
	button.icon:SetAlpha(on and 1 or 0.45)
	local c = E.media.accentColor
	button.underline:SetColorTexture(c[1], c[2], c[3], 1)
end

function M:CreateButton(map)
	if button or not map then return end
	local container = Container(map)
	if not container then return end
	button = CreateFrame("Button", "EldoUI_MapNotesButton", map)
	button:SetSize(BUTTON, BUTTON)
	button:SetFrameStrata("HIGH")
	button:SetFrameLevel((container:GetFrameLevel() or 1) + 60)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	E:SetTemplate(button)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetPoint("TOPLEFT", 3, -3)
	button.icon:SetPoint("BOTTOMRIGHT", -3, 3)
	E:SetClientAtlas(button.icon, "VignetteLoot", "Interface\\Icons\\INV_Misc_Map_01")
	button.underline = button:CreateTexture(nil, "OVERLAY")
	button.underline:SetHeight(2 * (E.pixel or 1))
	button.underline:SetPoint("BOTTOMLEFT", E.pixel or 1, E.pixel or 1)
	button.underline:SetPoint("BOTTOMRIGHT", -(E.pixel or 1), E.pixel or 1)
	button.hover = button:CreateTexture(nil, "HIGHLIGHT")
	button.hover:SetAllPoints()
	button.hover:SetColorTexture(1, 1, 1, E.tokens.hover.control)
	button:SetScript("OnClick", function(owner, mouse)
		if E:IsOptionsLinkClick(owner, mouse) then return end
		if IsShiftKeyDown and IsShiftKeyDown() then
			M:Toggle(not E:MapPinsShown())
			return
		end
		E.UIKit.ContextMenu(owner, function(_, root) M:BuildMenu(root, ShownMap()) end, { at = "owner" })
	end)
	button:SetScript("OnEnter", function(owner)
		GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
		E.UIKit.TipTitle(GameTooltip, L["Map Notes"])
		E.UIKit.TipText(GameTooltip, E:MapPinsShown() and L["Your EldoUI map pins are shown."] or L["Your EldoUI map pins are hidden."])
		E:TooltipHint(GameTooltip, { L["Click"], L["groups and settings"] })
		E:TooltipHint(GameTooltip, { L["Shift-click"], L["show or hide everything"] })
		local key = GetBindingKey and GetBindingKey("ELDOUI_MAPNOTES_TOGGLE")
		if key then E.UIKit.TipText(GameTooltip, (L["Key: %s"]):format(key)) end
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	E:BindOptionsLink(button, { page = "module:MapNotes" })
	map:HookScript("OnShow", function()
		if C_Timer and C_Timer.After then C_Timer.After(0, Place) else Place() end
	end)
	if map.OnMapChanged then hooksecurefunc(map, "OnMapChanged", function()
		if C_Timer and C_Timer.After then C_Timer.After(0, Place) else Place() end
	end) end
	Place()
	self:UpdateButton()
	self:HookFilterMenu()
end

-- The world map's own filter menu (the tag Blizzard's code gives it).
local filterHooked
function M:HookFilterMenu()
	local menu = rawget(_G, "Menu")
	if filterHooked or not (menu and menu.ModifyMenu) then return end
	filterHooked = true
	menu.ModifyMenu("MENU_WORLD_MAP_TRACKING", function(_, root)
		if not (M.active and M.db.filterMenu) then return end
		if E.BlizzardAllowed and not E:BlizzardAllowed("world-map-quest-log", "improve") then return end
		root:CreateDivider()
		root:CreateTitle(L["EldoUI map notes"])
		M:BuildMenu(root, ShownMap(), true)
	end)
end

function M:EnableButton()
	self:UpdateButton()
end

function M:DisableButton()
	if button then button:Hide() end
end

-- Key binding (Core/Bindings.lua calls this).
function M:BindingToggle()
	if not self.active then
		E:Print(E:ModuleOffHint("MapNotes"))
		return
	end
	self:Toggle(not E:MapPinsShown(), true)
end
