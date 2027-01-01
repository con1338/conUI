-- Offline test: setup, styles and move mode, fixed by hand after the
-- EldoUI 0.8.0004 to 0.8.2000 changelogs (issues #77 to #79). Run from the
-- repository root:
--   lua5.1 tools/qol/test_eldoui_082_setup.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua).
-- Checked:
--   * Fanfare: a style picked while the module is off and its list still
--     empty keeps every moment's name and source, and a list that lost them
--     gets them back with the player's changes.
--   * Option previews hold no secure button (the options window could not
--     be closed in combat).
--   * Setup: a module the role or class step switched on stays on at the
--     Modules step; "keep my layout" and Back take the skin back with the
--     layout; a page of the steps before is hidden; the map shows both orbs.
--   * Layouts: a style that stays takes the new layout's look for what it
--     leaves alone, and no value the player changed.
--   * Click-casting suggests a spell once.
--   * Move mode: no box for the power orb, the combat timer, the threat
--     meter, the swing bars and the bag bar while they are not in use; the
--     names of different boxes do not cover each other.
--   * Vendor, mail, auction and trade windows go back on their spot after
--     the window mover scaled them.
--   * UI amount: every module is in exactly one of the two lists, and
--     Moderate is what a new profile has.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/qol/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end
-- A part that stops with an error counts as failed; the others still run.
local function Part(what, body)
	local ok, err = pcall(body)
	if not ok then Check(false, what .. ": " .. tostring(err)) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
World.Install()
-- The game's bag bar and its backpack button.
CreateFrame("Frame", "BagsBar", UIParent)
CreateFrame("Button", "MainMenuBarBackpackButton", UIParent)
-- The class with a module of its own that the role step switches on.
rawset(_G, "UnitClass", function(unit) if unit == "player" then return "Shaman", "SHAMAN", 7 end end)
rawset(_G, "UnitClassBase", function(unit) if unit == "player" then return "SHAMAN", 7 end end)
-- Every template a frame is made from, while `templates` is a table, and a
-- slider's thumb, which the offline game does not keep.
local templates
local create = CreateFrame
rawset(_G, "CreateFrame", function(kind, name, parent, template, ...)
	if templates and template then templates[#templates + 1] = template end
	local frame = create(kind, name, parent, template, ...)
	if kind == "Slider" then
		local thumb
		rawset(frame, "SetThumbTexture", function(self, texture) thumb = type(texture) == "table" and texture or self:CreateTexture() end)
		rawset(frame, "GetThumbTexture", function(self)
			thumb = thumb or self:CreateTexture()
			return thumb
		end)
	end
	return frame
end)

World.phase = "load"
World.LoadAddOn("EldoUI")
local E = World.addons.EldoUI.ns
World.phase = "PLAYER_LOGIN"
World.loggedIn = true
World.Fire("PLAYER_LOGIN")
World.phase = "PLAYER_ENTERING_WORLD"
World.Fire("PLAYER_ENTERING_WORLD", true, false)
World.phase = "timers"
World.RunTimers(5)
World.phase = "test"

local function Upvalue(fn, name)
	for index = 1, 200 do
		local key, value = debug.getupvalue(fn, index)
		if not key then return end
		if key == name then return value end
	end
end

---------------------------------------------------------------------------
-- UI amount (first: the profile is a new one here)
---------------------------------------------------------------------------
Part("ui amount", function()
	local listed = {}
	for _, row in ipairs(E.uiAmountModules) do
		Check(E.modules[row.module] ~= nil and not listed[row.module], "ui amount: " .. row.module .. " is a module and listed once")
		listed[row.module] = true
		local module = E.modules[row.module]
		Check(module and (module.defaults.enabled and true or false) == row.moderate, "ui amount: Moderate is the default of " .. row.module)
		Check(not (row.essential and not row.moderate) and not (row.moderate and not row.full), "ui amount: no level has less than the one before (" .. row.module .. ")")
	end
	local neither, both = {}, {}
	for name in pairs(E.modules) do
		if not listed[name] and not E.uiAmountNever[name] then neither[#neither + 1] = name end
		if listed[name] and E.uiAmountNever[name] then both[#both + 1] = name end
	end
	table.sort(neither)
	Check(#neither == 0, "ui amount: every module is in a list (missing: " .. table.concat(neither, ", ") .. ")")
	Check(#both == 0, "ui amount: no module is in both lists (" .. table.concat(both, ", ") .. ")")
	for name in pairs(E.uiAmountNever) do Check(E.modules[name] ~= nil, "ui amount: " .. name .. " is a module") end
	Check(E:UIAmountMatch() == "moderate" and #E:UIAmountPlan("moderate") == 0, "ui amount: a new profile is Moderate")
end)

---------------------------------------------------------------------------
-- Setup: the map of the Layout step
---------------------------------------------------------------------------
local I = E.Installer
Part("setup map", function()
	local function Rects(layout, styles)
		local rects = {}
		for _, entry in ipairs(I.LayoutMap(layout, 2560, 1440, styles)) do rects[entry.part.name] = entry.rect end
		return rects
	end
	local orbs = Rects("EldoSanctum2000", { UnitFrames = "Orbs" })
	local health, power, bars = orbs.EldoUI_Player, orbs.EldoUI_PlayerFramePower, orbs.EldoUI_ActionBar1
	Check(health and power and bars and health[1] < bars[1] and power[1] > bars[1] and power[3] > bars[3],
		"setup map: the health orb left and the power orb right of the action bar")
	Check(Rects("EldoCenter1000", { UnitFrames = "Clean" }).EldoUI_PlayerFramePower == nil, "setup map: no power orb where the style has none")
end)

---------------------------------------------------------------------------
-- Setup: the steps
---------------------------------------------------------------------------
Part("setup steps", function()
	E:ShowInstaller("layout")
	local shown
	for _, step in ipairs(Upvalue(I.Update, "steps")) do if step.key == "layout" then shown = step.frame end end
	Check(shown and shown:IsShown(), "setup: the Layout step shows")
	I.GetWindow():Hide()
	I.ShowAlt()
	Check(select(2, I.GetStep()) ~= "layout" and not shown:IsShown(), "setup: the page of the steps before is gone from another character's setup")
	I.GetWindow():Hide()
end)

Part("setup skin", function()
	local function State()
		local general = E.db.general
		return table.concat({ general.layout, general.artStyle, tostring(general.accentFromArt), general.accent }, " ")
	end
	local before = State()
	E:ShowInstaller()
	I.Customize()
	local function Go(key)
		for index = 1, 40 do
			I.Go(index)
			if select(2, I.GetStep()) == key then return true end
		end
	end
	Check(Go("layout"), "setup: the Layout step is there")
	I.PreviewLayout("EldoSanctum2000")
	World.RunTimers(2)
	Check(E.db.general.layout == "EldoSanctum2000" and E.db.general.artStyle == E:LayoutSkin("EldoSanctum2000"), "setup: a previewed layout brings its skin")
	I.PreviewLayout(nil)
	World.RunTimers(2)
	Check(State() == before, "setup: Keep my layout takes the skin back too (" .. State() .. " for " .. before .. ")")
	I.PreviewLayout("EldoSanctum2000")
	World.RunTimers(2)
	I.Back()
	World.RunTimers(2)
	Check(State() == before, "setup: Back takes the skin back too (" .. State() .. " for " .. before .. ")")
	-- A skin of the player's own: a layout's full look makes the skin follow
	-- the layouts, and "Keep my layout" takes that back with the skin.
	E:SetSkin("Modern")
	World.RunTimers(2)
	before = State()
	Check(E.db.general.skinFollow == false, "setup: a skin the player picked follows no layout")
	Go("layout")
	I.PreviewLayout("EldoSanctum2000")
	World.RunTimers(2)
	I.ApplyFullLook(E:LayoutSkin("EldoSanctum2000"), "EldoSanctum2000", nil, true)
	World.RunTimers(2)
	I.PreviewLayout("EldoHeritage2000")
	World.RunTimers(2)
	I.PreviewLayout(nil)
	World.RunTimers(2)
	Check(E.db.general.artStyle == "Modern" and E.db.general.skinFollow == false, ("setup: Keep my layout after a full look: the player's skin, following no layout (%s, %s)")
		:format(tostring(E.db.general.artStyle), tostring(E.db.general.skinFollow)))
end)

Part("setup modules", function()
	local function On(name) return E.modules[name]:IsEnabled() and true or false end
	E:SetModuleEnabled("ShamanTotems", false)
	E:ShowInstaller()
	I.Customize()
	local afterRole, afterModules
	for _ = 1, 40 do
		local session = I.GetSession()
		if not session or session.finished then break end
		local _, key = I.GetStep()
		-- A tick the player takes away stays away.
		if key == "modules" then session.modules.states.Counters = false end
		I.Primary()
		World.RunTimers(3)
		if key == "role" then afterRole = On("ShamanTotems") end
		if key == "modules" then afterModules = On("ShamanTotems") break end
	end
	Check(afterRole == true, "setup: the role step switches the totem bar on for a shaman")
	Check(afterModules == true, "setup: the Modules step leaves it on")
	Check(not On("Counters"), "setup: a module the player unticked goes off")
	E:SetModuleEnabled("Counters", true)
	I.GetWindow():Hide()
end)

---------------------------------------------------------------------------
-- A style that stays on a new layout
---------------------------------------------------------------------------
Part("layout with your style", function()
	local units = E.modules.UnitFrames.db.units
	local function Look(unit)
		local db = units[unit]
		return table.concat({ db.width, db.height, tostring(db.portrait), tostring(db.nameText), tostring(db.healthText) }, " ")
	end
	local function Apply(layout, look) E:ApplySetup({ layout = layout, look = look, silent = true, undo = false }) World.RunTimers(2) end
	Apply("EldoModern2000", "layout")
	E:ApplyStyle("UnitFrames", "Clean", true)
	local want = { pet = Look("pet"), focus = Look("focus"), targettarget = Look("targettarget") }
	Apply("EldoVanilla1000", "layout")
	E:ApplyStyle("UnitFrames", "Clean", true)
	local vanilla = Look("pet")
	Check(vanilla ~= want.pet, "layout: the two layouts give the pet frame another look (" .. vanilla .. ")")
	units.pet.nameSize = 17 -- the player's own value
	Apply("EldoModern2000", "keep")
	Check(E.modules.UnitFrames.db.style == "Clean", "layout: your style stays")
	for unit, look in pairs(want) do Check(Look(unit) == look, ("layout: %s looks like the new layout (%s for %s)"):format(unit, Look(unit), look)) end
	Check(units.pet.nameSize == 17, "layout: a size you set yourself stays")
	-- Undo takes all of it back.
	Apply("EldoVanilla1000", "layout")
	E:ApplyStyle("UnitFrames", "Clean", true)
	units.pet.nameSize = 17
	E:ApplySetup({ layout = "EldoModern2000", look = "keep", silent = true, undo = true })
	World.RunTimers(2)
	Check(Look("pet") == want.pet, "layout: applied with an undo step")
	E:UndoSetup()
	World.RunTimers(2)
	Check(Look("pet") == vanilla and units.pet.nameSize == 17, "layout: Undo brings the look of before back (" .. Look("pet") .. ")")
end)

---------------------------------------------------------------------------
-- Move mode boxes of frames that are not in use
---------------------------------------------------------------------------
-- The offline game runs no OnShow and OnHide: the holders' own are run here.
local function Follow()
	for _, mover in pairs(E.movers) do
		if mover.followShown then
			local script = mover.frame:GetScript(mover.frame:IsShown() and "OnShow" or "OnHide")
			if script then script(mover.frame) end
		end
	end
end
local function Active(name)
	Follow()
	return E:IsMoverActive(name)
end

Part("move mode: power orb", function()
	E:ApplyStyle("UnitFrames", "Orbs", true)
	World.RunTimers(2)
	Check(Active("EldoUI_PlayerFramePower"), "move mode: the power orb has its box")
	E:ApplyStyle("UnitFrames", "Clean", true)
	World.RunTimers(2)
	Check(not Active("EldoUI_PlayerFramePower"), "move mode: no box once the power bar is back on the frame")
end)

Part("move mode: combat displays", function()
	local M = E.modules.CombatHUD
	local features = { "combattimer", "swingbars", "threat" }
	local function Switch(on)
		for _, key in ipairs(features) do M.db[key].enabled = on end
		E:RefreshModule(M, true)
		World.RunTimers(3)
	end
	local names = { "EldoUI_CombatTimer", "EldoUI_ThreatMeter", "EldoUI_SwingMainHand", "EldoUI_SwingOffHand", "EldoUI_SwingRanged" }
	Switch(true)
	for _, name in ipairs(names) do Check(Active(name), "move mode: " .. name .. " has its box while it is on") end
	M.db.swingbars.ranged = false
	E:RefreshModule(M, true)
	World.RunTimers(3)
	Check(not Active("EldoUI_SwingRanged") and Active("EldoUI_SwingMainHand"), "move mode: no box for a swing bar that is switched off alone")
	M.db.swingbars.ranged = true
	Switch(false)
	for _, name in ipairs(names) do Check(not Active(name), "move mode: no box for " .. name .. " while it is off") end
	Switch(true)
	for _, name in ipairs(names) do Check(Active(name), "move mode: " .. name .. " has its box again") end
	Switch(false)
end)

Part("move mode: bag bar", function()
	local M = E.modules.MicroMenu
	local function Set(key, on) E:SetBlizzardElement("bag-bar", key, on, true) World.RunTimers(1) end
	M:ApplyBags()
	Set("enabled", true)
	Set("move", true)
	Check(M.bagHolder and Active("EldoUI_BagBar"), "move mode: the bag bar has its box")
	Set("hide", true)
	Check(not Active("EldoUI_BagBar"), "move mode: no box for a hidden bag bar")
	Set("hide", false)
	Check(Active("EldoUI_BagBar"), "move mode: the box is back with the bag bar")
	rawset(M, "docked", true)
	M:UpdateBagVisibility()
	Check(not Active("EldoUI_BagBar"), "move mode: no box while the bag bar sits on the bag window")
	rawset(M, "docked", nil)
	Set("enabled", false)
end)

-- The offline game has no frame geometry: these boxes say where they are, and
-- the rectangle of a name is worked out from its anchor.
Part("move mode: names", function()
	local spots = {
		Mail = { 20, 896, 338, 424, "Mailbox window" }, Vendor = { 20, 873, 336, 447, "Vendor window" }, Trade = { 20, 880, 336, 440, "Trading window" },
		IconA = { 1000, 700, 30, 30, "Trinket cooldowns" }, IconB = { 1034, 700, 30, 30, "Potion cooldowns" }, IconC = { 1068, 700, 30, 30, "Racial cooldowns" },
		Corner = { 1600, 1410, 30, 30, "Corner cooldowns" }, Edge = { 2530, 700, 30, 30, "Border cooldowns" },
	}
	local boxes = {}
	local screenW, screenH = UIParent:GetSize()
	UIParent:SetSize(2560, 1440)
	for name, spot in pairs(spots) do
		local frame = CreateFrame("Frame", "NameTest" .. name, UIParent)
		frame:SetSize(spot[3], spot[4])
		local mover = E:CreateMover(frame, "EldoUI_NameTest" .. name, spot[5], { "CENTER", "UIParent", "CENTER", 0, 0 })
		rawset(mover, "GetRect", function() return spot[1], spot[2], spot[3], spot[4] end)
		rawset(mover, "GetTop", function() return spot[2] + spot[4] end)
		boxes[name] = mover
	end
	-- Left, bottom, right and top of the name a box shows.
	local function NameRect(name)
		local mover, spot = boxes[name], spots[name]
		local text, tab = mover.overlay.text, mover.overlay.tab
		local holder = text:IsShown() and text or tab
		local width = holder == text and text:GetStringWidth() or tab:GetWidth()
		local height = holder == text and text:GetStringHeight() or tab:GetHeight()
		local points = rawget(holder, "__points")
		local point = points and points[#points] or { "CENTER" }
		local own, to, x, y = point[1], point[3], point[4] or 0, point[5] or 0
		if type(point[2]) == "number" then to, x, y = own, point[2], point[3] or 0 end
		to = to or own
		local function Share(at, low, high) return at:find(low) and 0 or at:find(high) and 1 or 0.5 end
		local left = spot[1] + spot[3] * Share(to, "LEFT", "RIGHT") + x - width * Share(own, "LEFT", "RIGHT")
		local bottom = spot[2] + spot[4] * Share(to, "BOTTOM", "TOP") + y - height * Share(own, "BOTTOM", "TOP")
		return { left, bottom, left + width, bottom + height }
	end
	local function Apart(names, what)
		local clear, inside = true, true
		for index, name in ipairs(names) do
			local a = NameRect(name)
			if a[1] < 0 or a[2] < 0 or a[3] > 2560 or a[4] > 1440 then inside = false end
			for other = index + 1, #names do
				local b = NameRect(names[other])
				if a[1] < b[3] and a[3] > b[1] and a[2] < b[4] and a[4] > b[2] then clear = false end
			end
		end
		Check(clear, "move mode: " .. what .. " do not cover each other")
		Check(inside, "move mode: " .. what .. " are on the screen")
	end
	E:ToggleMoveMode(true, function(mover) return rawget(mover, "GetRect") ~= nil end)
	World.RunTimers(1)
	Apart({ "Mail", "Vendor", "Trade" }, "the names of windows on one corner")
	Apart({ "IconA", "IconB", "IconC" }, "the names beside small boxes")
	Apart({ "Corner", "Edge" }, "names at the edge of the screen")
	local before = NameRect("IconB")
	boxes.IconB:GetScript("OnEnter")(boxes.IconB)
	boxes.IconB:GetScript("OnLeave")(boxes.IconB)
	local after = NameRect("IconB")
	Check(before[1] == after[1] and before[2] == after[2], "move mode: a name keeps its spot under the mouse")
	-- Alone again, the name goes back to the usual spot.
	spots.IconA[1], spots.IconC[1] = 300, 700
	E:SetMoverTitle("EldoUI_NameTestIconB", "Potion timers of mine")
	World.RunTimers(1)
	local alone = NameRect("IconB")
	Check(alone[1] == 1034 and alone[2] == 731, "move mode: a name with room around it sits above the left end of its box")
	E:ToggleMoveMode(false)
	for _, mover in pairs(boxes) do mover.frame:Hide(); mover:Hide() end
	UIParent:SetSize(screenW, screenH)
end)

---------------------------------------------------------------------------
-- Vendor window: back on its spot after the window mover scaled it
---------------------------------------------------------------------------
Part("vendor window", function()
	local frame = CreateFrame("Frame", "MerchantFrame", UIParent)
	rawset(_G, "MerchantFrame", frame)
	frame:SetSize(336, 447)
	frame:Hide()
	E:SetBlizzardElement("merchant", "enabled", true, true)
	E:SetBlizzardElement("merchant", "move", true, true)
	World.RunTimers(1)
	E:WindowMoverApply()
	local window = E.modules.Merchant.window
	window:Apply()
	frame:Show()
	window:Place()
	World.RunTimers(1)
	local function OnAnchor() return select(2, frame:GetPoint(1)) == window.anchor end
	Check(window.anchor ~= nil and OnAnchor(), "windows: the vendor window opens on its spot")
	E.db.windowMover.windows.merchant = { scale = 1.2 }
	E:WindowMoverApply("merchant")
	World.RunTimers(1)
	Check(math.abs(frame:GetScale() - 1.2) < 0.01, "windows: the vendor window is scaled")
	Check(OnAnchor(), "windows: scaled, the vendor window still sits on its spot")
	Check(math.abs(window.anchor:GetWidth() - 336 * 1.2) < 1, "windows: its box has the size it shows")
	-- One the player dragged stays where it was dropped.
	E.db.windowMover.windows.merchant = { scale = 1, pos = { x = 300, y = 700 } }
	E:WindowMoverApply("merchant")
	World.RunTimers(1)
	Check(not OnAnchor(), "windows: a window you dragged stays there")
	frame:Hide()
end)

---------------------------------------------------------------------------
-- Click-casting suggestions
---------------------------------------------------------------------------
Part("click-casting", function()
	local heal = 2050 -- Lesser Heal, rank 1
	local function Known(id) return id == heal end
	local function Swap(name, value)
		for index = 1, 60 do
			local key, old = debug.getupvalue(E.GetRoleClickCast, index)
			if not key then return end
			if key == name then debug.setupvalue(E.GetRoleClickCast, index, value) return old end
		end
	end
	local class, known, spell = Swap("PlayerClass", function() return "PRIEST" end), Swap("SpellKnown", Known), Swap("SpellName", function(id) return "Spell" .. id, 1 end)
	local list = E:GetRoleClickCast()
	local count = 0
	for _, entry in ipairs(list) do if entry.spellID == heal then count = count + 1 end end
	Check(count == 1, "click-casting: one heal known is suggested once (" .. count .. ")")
	Swap("PlayerClass", class) Swap("SpellKnown", known) Swap("SpellName", spell)
end)

---------------------------------------------------------------------------
-- Option previews
---------------------------------------------------------------------------
Part("previews", function()
	-- The game's map button, which a secure button would click.
	local zone = CreateFrame("Button", nil, UIParent)
	local cluster = rawget(_G, "MinimapCluster")
	rawset(_G, "MinimapCluster", setmetatable({ ZoneTextButton = zone }, { __index = type(cluster) == "table" and cluster or nil }))
	Check(E.UIKit.GameButton("worldmap") == zone, "previews: the map button is there")
	local count = 0
	for name, module in E:IterateModules() do
		for _, option in ipairs(type(module.options) == "table" and module.options or {}) do
			if type(option) == "table" and option.type == "preview" and option.create then
				local canvas = CreateFrame("Frame", nil, UIParent)
				canvas:SetSize(560, 200)
				canvas.kitKeyOrder, canvas.kitKeyControls = {}, {}
				templates = {}
				pcall(option.create, canvas, { target = function() return module.db end, module = module })
				local secure
				for _, template in ipairs(templates) do if tostring(template):find("Secure") then secure = template end end
				templates = nil
				count = count + 1
				Check(not secure, ("previews: no secure frame in %s, %s (%s)"):format(name, tostring(option.label), tostring(secure)))
			end
		end
	end
	Check(count > 10, "previews: all of them were built (" .. count .. ")")
	rawset(_G, "MinimapCluster", cluster)
end)

---------------------------------------------------------------------------
-- Fanfare: a style on a list that was not filled yet
---------------------------------------------------------------------------
Part("fanfare", function()
	local M, F = E.modules.Fanfare, E.fanfare
	local function Lost()
		local lost = 0
		for _, id in ipairs(F.builtinOrder) do
			local trigger, data = M.db.triggers[id], F.builtins[id]
			if not trigger or trigger.name ~= data.name or trigger.source ~= data.source or trigger.builtin ~= id then lost = lost + 1 end
		end
		return lost
	end
	E:SetProfile("A new one")
	World.RunTimers(3)
	Check(not M.active, "fanfare: off in a new profile")
	E:ApplyStyle("Fanfare", "Subtle", true)
	E:SetModuleEnabled("Fanfare", true)
	World.RunTimers(2)
	local styled = CopyTable(M.db.triggers.levelup)
	Check(Lost() == 0, "fanfare: every moment keeps its name and source (" .. Lost() .. " lost)")

	-- A list an older version left without them: the style's sparse entries,
	-- filled up with the values of a new trigger.
	local style
	for _, entry in ipairs(F.styles) do if entry.key == "Subtle" then style = entry end end
	local function Fill(target, source)
		for key, value in pairs(source) do
			if target[key] == nil then target[key] = type(value) == "table" and CopyTable(value) or value
			elseif type(value) == "table" and type(target[key]) == "table" then Fill(target[key], value) end
		end
	end
	local broken = {}
	for id, entry in pairs(style.settings.triggers) do
		broken[id] = CopyTable(entry)
		Fill(broken[id], F.triggerDefaults)
	end
	broken.levelup.cooldown = 42 -- the player's own
	M.db.triggers = broken
	M:OnProfileChanged()
	World.RunTimers(1)
	Check(Lost() == 0, "fanfare: a list that lost them gets them back (" .. Lost() .. " left)")
	Check(M.db.triggers.levelup.cooldown == 42, "fanfare: what you changed there stays")
	Check(E.DeepEqual(M.db.triggers.levelup.actions, styled.actions), "fanfare: the style's own settings stay")
end)

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for index = 1, math.min(#errors, 20) do print("  " .. errors[index]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
