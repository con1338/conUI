-- Offline test: windows, menus and cards with Large text and long names,
-- fixed by hand after the EldoUI 0.8.0004 to 0.8.2000 changelogs (issues #77
-- to #79). Run from the repository root:
--   lua5.1 tools/qol/test_eldoui_082_windows.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua).
-- Texts get the height of their lines here; a test says how many lines a
-- text wraps to.
-- Checked:
--   * A window that hides while it is dragged lets go of the cursor.
--   * A menu that scrolls shows whole rows and opens at the picked entry.
--   * The options window: the version line wraps and the foot grows, page
--     descriptions have three lines, tabs grow with Large text, previews are
--     as tall as what they show.
--   * The setup reminder waits while another EldoUI window is open.
--   * Input boxes, tab strips and cards grow with Large text.
--   * Setup: long names wrap in the Modules, Addon profiles, Chat and Keys
--     steps.
--   * Restock list, mail log, consumables picker, blessing plan, raid loot,
--     click-casting and Quickdraw windows give long texts the room they need.
--   * The rare card and the summon prompt grow with their text.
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
local function Upvalue(fn, name)
	for index = 1, 200 do
		local key, value = debug.getupvalue(fn, index)
		if not key then return end
		if key == name then return value end
	end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
World.Install()
-- A text is as tall as its lines; `lines` says how many it wraps to.
local Frame = Upvalue(getmetatable(UIParent).__index, "Frame")
function Frame:GetStringHeight()
	local font = rawget(self, "__font")
	return (rawget(self, "lines") or 1) * 1.2 * (type(font) == "table" and tonumber(font[2]) or 12)
end
function Frame:SetWordWrap(on) self.wraps = on and true or false end
function Frame:SetMaxLines(count) self.maxLines = count end
local create = CreateFrame
rawset(_G, "CreateFrame", function(kind, ...)
	local frame = create(kind, ...)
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
local Kit, M = E.UIKit, E.modules

local function Lines(text, count) rawset(text, "lines", count) end
-- The offsets of one of a frame's anchors, by its name.
local function Offset(frame, point)
	local name, _, _, x, y = frame:GetPointByName(point)
	return name and x, name and y
end
local function Run(frame, script)
	local fn = frame:GetScript(script)
	if fn then fn(frame) end
end
local function TextSize(scale)
	E.db.general.textScale = scale
	E:RefreshTheme()
	World.RunTimers(1)
end
local function Use(name)
	E:SetModuleFromCommand(name, true)
	World.RunTimers(1)
	M[name].active = true
end

---------------------------------------------------------------------------
-- Windows let go of the cursor
---------------------------------------------------------------------------
local function LetsGo(window)
	local stopped = 0
	rawset(window, "StopMovingOrSizing", function() stopped = stopped + 1 end)
	for _, child in ipairs(window.__children) do
		if child.__kind == "Frame" and child:GetScript("OnHide") then pcall(child:GetScript("OnHide"), child) end
	end
	rawset(window, "StopMovingOrSizing", nil)
	return stopped > 0
end
Part("let go", function()
	local tool = Kit.CreateToolWindow("EldoUI_TestLetGo", { title = "Test", width = 300, height = 200 })
	Check(LetsGo(tool), "let go: a tool window that hides stops moving")
	local window = Upvalue(Upvalue(M.Messages.OpenConversation, "GetWindow") or error("no GetWindow"), "CreateWindow")("w:Testa", "Testa")
	Check(LetsGo(window), "let go: a conversation window")
	local protected = CreateFrame("Frame", nil, UIParent)
	if E.LetGoOnHide then E:LetGoOnHide(protected) end
	rawset(protected, "IsProtected", function() return true end)
	local combat = InCombatLockdown
	rawset(_G, "InCombatLockdown", function() return true end)
	local stopped = LetsGo(protected)
	rawset(_G, "InCombatLockdown", combat)
	Check(E.LetGoOnHide and not stopped, "let go: a protected window is left alone in combat")
	Check(LetsGo(protected), "let go: and lets go out of combat")
end)

---------------------------------------------------------------------------
-- Menus
---------------------------------------------------------------------------
Part("menus", function()
	local owner = CreateFrame("Button", nil, UIParent)
	owner:SetSize(200, 24)
	Kit.ContextMenu(owner, function(_, root) root:CreateButton("x", function() end) end, { at = "owner" })
	local menu = Kit.GetMenu()
	Kit.CloseMenu()
	local offset = 0
	rawset(menu.area.scroll, "SetVerticalScroll", function(_, value) offset = value end)
	rawset(menu.area.scroll, "GetVerticalScroll", function() return offset end)
	local function Open(picked)
		offset = 0
		Kit.ContextMenu(owner, function(_, root)
			root:SetScrollMode(360)
			for index = 1, 60 do
				root:CreateRadio("Choice " .. index, function() return index == picked end, function() end)
			end
		end, { at = "owner" })
		local rows = (menu:GetHeight() - 8) / Kit.MENU_ROW
		Kit.CloseMenu()
		return rows, offset / Kit.MENU_ROW
	end
	local rows, first = Open(45)
	Check(rows == math.floor(rows) and rows >= 10, "menu: a list that scrolls ends at a whole row, got " .. rows)
	Check(first == math.floor(first) and first < 44 and first + rows > 45, "menu: it opens with the picked entry in view, got " .. first)
	Check(select(2, Open(nil)) == 0, "menu: without a pick it opens at the top")
	Check(select(2, Open(3)) == 0, "menu: and so does one with an early pick")
end)

---------------------------------------------------------------------------
-- Large text in the kit
---------------------------------------------------------------------------
Part("kit", function()
	local strip = Kit.TabStrip(UIParent, { { key = "a", label = "Customize" }, { key = "b", label = "Style" } }, function() end)
	local input = Kit.Input(UIParent, { width = 200, height = 20, hint = "Search" })
	local before = strip.tabs[1]:GetHeight()
	Check(before == E.tokens.height.tab and input:GetHeight() == 20, "kit: the usual heights at 100 %")
	TextSize(1.6)
	local line = E.tokens.size.body * 1.2 * 1.6
	Check(strip.tabs[1]:GetHeight() >= line + 4, "kit: a tab grows with Large text, got " .. strip.tabs[1]:GetHeight())
	Check(input:GetHeight() >= E.tokens.size.label * 1.2 * 1.6, "kit: an input box grows with Large text, got " .. input:GetHeight())
	TextSize(1)
	Check(strip.tabs[1]:GetHeight() == before and input:GetHeight() == 20, "kit: and both go back")
	-- The game may give a height back a hair off.
	local exact = input.GetHeight
	rawset(input, "GetHeight", function(self) return exact(self) - 1e-6 end)
	TextSize(1.6)
	TextSize(1)
	Check(math.abs(input:GetHeight() - 20) < 0.01, "kit: an input box goes back with inexact heights too, got " .. input:GetHeight())
	input:SetHeight(24)
	TextSize(1.6)
	TextSize(1)
	Check(math.abs(input:GetHeight() - 24) < 0.01, "kit: a height set later is the box's own, got " .. input:GetHeight())
	-- A card's title wraps, and the card grows with it.
	local card = E.WindowKit.Choice(UIParent, 200, 40, "A long title", "What it does", function() end)
	local height = card:GetHeight()
	Lines(card.title, 2)
	card:FitHeight()
	Check(card.title.wraps and card:GetHeight() > height, "kit: a card's long title wraps and the card grows")
end)

---------------------------------------------------------------------------
-- The options window
---------------------------------------------------------------------------
Part("options window", function()
	E:OpenConfigFromGameMenu()
	World.RunTimers(1)
	local window = _G.EldoUIConfig
	window:Show()
	Check(window.subtitle.maxLines == 3, "options: a page description has three lines")
	local foot = window.foot
	foot.Update()
	local height = foot:GetHeight()
	Lines(foot.stats, 2)
	foot.Update()
	Check(foot.stats.wraps and foot:GetHeight() > height, "options: the version line wraps and the foot grows")
	Lines(foot.stats, 1)
	foot.Update()
	Check(foot:GetHeight() == height, "options: and it goes back")
	window:Hide()
end)

-- The height the options page gives a preview's canvas.
local function CanvasHeight(option, canvas)
	if type(option.height) == "function" then return option.height(canvas, 560) end
	return option.height - 16
end
local function Preview(module, label)
	for _, option in ipairs(module.options) do
		if option.type == "preview" and option.label == label then
			local holder = CreateFrame("Frame", nil, UIParent)
			local canvas = CreateFrame("Frame", nil, holder)
			canvas:SetSize(560, 100)
			canvas.kitKeyOrder, canvas.kitKeyControls = {}, {}
			option.create(canvas, { target = function() return module.db end, module = module })
			return option, canvas
		end
	end
end
Part("previews", function()
	local option, canvas = Preview(M.InfoBar, "Dashboard preview")
	Check(CanvasHeight(option, canvas) >= 5 * 22 + 8, "previews: the dashboard's five rows fit")
	local view, holder
	for name, module in pairs(M) do
		if not view and type(module.options) == "table" then view, holder = Preview(module, "Flight view preview") end
	end
	for _, scale in ipairs({ 1, 1.6 }) do
		TextSize(scale)
		local height = CanvasHeight(view, holder)
		Check(holder.flightPanel and height >= holder.flightPanel:GetHeight(), "previews: the flight view fits at text size " .. scale)
	end
	Check(holder.flightPanel:GetHeight() > 132, "previews: and its panel grows with Large text")
	TextSize(1)
	option, canvas = Preview(M.EncounterTimeline, "Preview")
	Lines(canvas.status, 6)
	Check(CanvasHeight(option, canvas) >= canvas.status:GetStringHeight() + 16, "previews: the encounter timeline's text fits")
end)

---------------------------------------------------------------------------
-- The setup reminder
---------------------------------------------------------------------------
Part("reminder", function()
	local Entry = Upvalue(E.ShowInstaller, "Entry")
	local needs, on, top, push = Entry.NeedsInstall, Entry.RemindOn, Kit.TopWindow, E.PushAlert
	local alerts, open = 0, true
	Entry.NeedsInstall, Entry.RemindOn = function() return true end, function() return true end
	Kit.TopWindow = function() return open and UIParent or nil end
	rawset(E, "PushAlert", function(_, alert) if alert.key == Entry.REMIND_KEY then alerts = alerts + 1 end end)
	Entry.LoginState().later = nil
	local setup = Upvalue(Entry.FlushRemind, "window")
	if setup then setup:Hide() end
	Entry.Remind()
	World.RunTimers(3)
	Check(alerts == 0, "reminder: it waits while an EldoUI window is open")
	open = false
	World.RunTimers(3)
	Check(alerts == 1, "reminder: and comes once the window is closed, got " .. alerts)
	Entry.NeedsInstall, Entry.RemindOn, Kit.TopWindow = needs, on, top
	rawset(E, "PushAlert", push)
end)

---------------------------------------------------------------------------
-- Setup steps
---------------------------------------------------------------------------
Part("setup", function()
	E:ShowInstaller()
	World.RunTimers(1)
	local steps = {}
	for _, step in ipairs(Upvalue(E.Installer.Update, "steps")) do steps[step.key] = step end
	local function Page(key)
		E:ShowInstaller(key)
		World.RunTimers(1)
		return steps[key].frame, steps[key]
	end
	local frame, step = Page("modules")
	local first, second
	for index, check in ipairs(frame.checks) do
		local column, next = Offset(check, "TOPLEFT"), frame.checks[index + 1]
		if not first and next and Offset(next, "TOPLEFT") == column then first, second = check, next end
	end
	local function Gap() return select(2, Offset(first, "TOPLEFT")) - select(2, Offset(second, "TOPLEFT")) end
	local gap = Gap()
	Lines(first.label, 2)
	step.Refresh(frame)
	Check(first.label.wraps and first.label:GetWidth() <= 236, "setup: a module's name keeps to its column")
	Check(gap == 24 and Gap() > gap, "setup: and a name on two lines gets a taller row")
	frame, step = Page("addons")
	local rows = {}
	for _, check in ipairs(frame.rows) do if check:IsShown() then rows[#rows + 1] = check end end
	Check(#rows > 0 and rows[1].status.wraps and rows[1].status:GetWidth() + 300 <= 832, "setup: an addon's status ends at the page")
	local _, note = Offset(frame.note, "TOPLEFT")
	Lines(rows[1].status, 4)
	step.Refresh(frame)
	Check(select(2, Offset(frame.note, "TOPLEFT")) < note, "setup: and a status on four lines gets a taller row")
	frame, step = Page("chat")
	local keep = frame.sizes[1]
	rawset(keep.title, "GetStringWidth", function() return 90 end)
	step.Refresh(frame)
	Check(keep:GetWidth() >= 106 and Offset(frame.sizes[2], "TOPLEFT") >= Offset(keep, "TOPLEFT") + keep:GetWidth(),
		"setup: Keep on the chat step is as wide as its word")
end)

---------------------------------------------------------------------------
-- Tool windows
---------------------------------------------------------------------------
Part("restock list", function()
	M.Merchant:CreateEditor()
	local editor = M.Merchant.editor
	local height, top = editor:GetHeight(), nil
	for _, row in ipairs(editor.rows) do top = top or row:GetHeight() end
	TextSize(1.6)
	Check(editor.rows[1]:GetHeight() > top and editor:GetHeight() > height, "restock list: rows and window grow with Large text")
	Check(editor.rows[1].name.wraps == false and Offset(editor.rows[1].name, "RIGHT"), "restock list: a long name ends before the amount")
	TextSize(1)
	Check(editor:GetHeight() == height, "restock list: back to its height at 100 %, got " .. editor:GetHeight())
	editor:SetHeight(height + 200) -- the player made it taller
	TextSize(1.6)
	TextSize(1)
	Check(editor:GetHeight() == height + 200, "restock list: a height the player gave it stays, got " .. editor:GetHeight())
	editor:SetHeight(height)
end)

Part("mail log", function()
	rawset(_G, "MailFrame", CreateFrame("Frame", "MailFrame", UIParent))
	M.Mail:CreateLog()
	local log = M.Mail.logFrame
	M.Mail:LayoutLog()
	local _, body = Offset(log.body, "TOPLEFT")
	local _, bottom = Offset(log.body, "BOTTOMRIGHT")
	Check(log.hint.wraps and Offset(log.hint, "BOTTOMRIGHT"), "mail log: the line at the bottom ends before Clear log")
	Lines(log.hint, 3)
	TextSize(1.6)
	M.Mail:LayoutLog()
	Check(select(2, Offset(log.search, "TOPLEFT")) <= -(E.tokens.size.dialogTitle * 1.2 * 1.6 + 6), "mail log: the search is below the title")
	Check(select(2, Offset(log.body, "TOPLEFT")) < body and select(2, Offset(log.body, "BOTTOMRIGHT")) > bottom,
		"mail log: the list gives way to the texts above and below")
	TextSize(1)
end)

Part("consumables picker", function()
	M.Reminders:ShowPicker()
	local picker = M.Reminders.picker
	picker:Show()
	M.Reminders:RefreshPicker()
	Check(picker.empty.wraps and Offset(picker.empty, "LEFT") and Offset(picker.empty, "RIGHT"), "consumables picker: the empty text wraps in the list")
	local area = picker.area or picker.empty:GetParent()
	local footer = picker.footerText
	if footer then Lines(footer, 5) end
	M.Reminders:RefreshPicker()
	Check(footer and select(2, Offset(area, "BOTTOMRIGHT")) > footer:GetStringHeight(), "consumables picker: the list ends above its help")
	picker:Hide()
end)

Part("blessing plan", function()
	Use("BlessingPlan")
	M.BlessingPlan:Open()
	local window = _G.EldoUI_BlessingPlan
	window:Show()
	M.BlessingPlan:Refresh()
	local height = window:GetHeight()
	Lines(window.footerText, 4)
	M.BlessingPlan:Refresh()
	Check(window.footerText.wraps and window:GetHeight() > height and window.footer:GetHeight() >= window.footerText:GetStringHeight(),
		"blessing plan: the footer grows with its text")
	window:Hide()
end)

Part("raid loot", function()
	Use("RaidLoot")
	M.RaidLoot:OpenWindow("ledger")
	World.RunTimers(1)
	local ledger
	for _, frame in ipairs(World.frames) do
		if rawget(frame, "payout") and rawget(frame, "note") and rawget(frame, "totals") then ledger = frame end
	end
	local _, bottom = Offset(ledger.sales, "BOTTOMRIGHT")
	Check(ledger.note.wraps and Offset(ledger.item, "RIGHT"), "raid loot: the note wraps and the item field takes the room left")
	Lines(ledger.note, 3)
	M.RaidLoot:OpenWindow("reserves")
	M.RaidLoot:OpenWindow("ledger")
	World.RunTimers(1)
	local _, now = Offset(ledger.sales, "BOTTOMRIGHT")
	Check(now > bottom and now >= ledger.note:GetStringHeight() + ledger.totals:GetStringHeight(), "raid loot: the tables end above the note")
end)

Part("click-casting", function()
	local window = M.ClickCast.window or M.ClickCast:CreateWindow()
	rawset(window, "GetTop", function() return 1000 end)
	for _, text in ipairs(World.frames) do
		if text.__parent == window and type(text.__text) == "string" and text.__text:find("^Drag a spell or macro") then
			rawset(text, "GetBottom", function() return 400 end)
		end
	end
	if window.help then rawset(window.help, "GetBottom", function() return 400 end) end
	window:Show()
	Run(window, "OnShow")
	Check(window:GetHeight() >= 600 + 20, "click-casting: the window ends below its help, got " .. window:GetHeight())
	window:Hide()
end)

Part("quickdraw", function()
	local editor = M.Quickdraw:CreateEditor() or M.Quickdraw.editor or _G.EldoUI_QuickdrawEditor
	M.Quickdraw:RefreshEditor()
	local height
	Check(editor.combat.wraps and Offset(editor.combat, "BOTTOMRIGHT"), "quickdraw: the combat line wraps inside the window")
	Lines(editor.hint, 20)
	M.Quickdraw:RefreshEditor()
	height = editor:GetHeight()
	Lines(editor.combat, 3)
	M.Quickdraw:RefreshEditor()
	Check(editor:GetHeight() > height, "quickdraw: and the window grows by what it takes")
	editor:Hide()
end)

---------------------------------------------------------------------------
-- The rare card and the summon prompt
---------------------------------------------------------------------------
Part("rare card", function()
	local RS = M.RareScanner
	RS:BuildCards()
	local card = _G.EldoUI_RareAlertButton1
	local function Row(text) return -select(2, Offset(text, "TOPLEFT")) end
	RS:LayoutCard(card)
	local set = RS.db.height
	Check(card:GetHeight() == set, "rare card: the height the player set at 100 %")
	local under = card:GetHeight() - Row(card.zone)
	E.db.general.textScale = 1.6
	RS:StyleCard(card)
	RS:LayoutCard(card)
	local size = (RS.db.fontSize - 2) * 1.6
	Check(Row(card.sub) - Row(card.name) >= (RS.db.fontSize + 1) * 1.6 and Row(card.zone) - Row(card.sub) >= size,
		"rare card: the lines stand apart with Large text")
	Check(card.zone:IsShown() and card:GetHeight() - Row(card.zone) >= under, "rare card: and the card grows by as much")
	E.db.general.textScale = 1
	RS:StyleCard(card)
	RS:LayoutCard(card)
	Check(card:GetHeight() == set, "rare card: and it goes back")
end)

Part("summon prompt", function()
	local function Ask()
		M.QoL:ShowPrompt("Summon", "Somebody wants to summon you to a far place.", function() return 90 end, function() end, function() end, "test")
		return M.QoL.prompt:GetHeight()
	end
	Check(Ask() == 96, "summon prompt: the usual height for one line")
	local prompt = M.QoL.prompt
	Lines(prompt.text, 3)
	Check(prompt.text.wraps and Ask() >= 96 + 30, "summon prompt: it grows with its text")
	M.QoL:HidePrompt()
end)

for _, entry in ipairs(World.errors) do Check(false, "error: " .. tostring(entry.message)) end
print(("EldoUI 0.8.2 windows: %d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
