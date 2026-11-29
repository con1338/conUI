-- Offline test: the bag window's search box no longer redraws the window in
-- every frame (review/fehler.md F31). Run from the repository root:
--   lua5.1 tools/bags/test_search_redraw_loop.lua
-- Seen in the game (29.11.2026): right-clicks on bag items worked only now
-- and then. A log on the slot buttons showed the press (OnMouseDown) but no
-- click; a log on M:UpdateWindow showed about 40 full redraws a second,
-- each followed by the search box's OnTextChanged (userInput false, text
-- empty). On WoW: Forever an edit box reports a text change when only its
-- text insets are set, and M:UpdateNoMatch set them on every redraw; with a
-- hidden section (the player's keyring) the box's handler redrew the
-- window, which set the insets again. Each redraw hides every slot
-- (HideAll), and a click whose press and release fall into different
-- frames is dropped. The guild bank's search box repainted in the same way.
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) and
-- gives the search boxes the client's behavior: SetText and SetTextInsets
-- queue an OnTextChanged for the next frame. Checked: with a hidden section
-- an idle open window is redrawn no more after the first redraw; typing,
-- clearing and a saved search still search (and redraw when a section is
-- hidden); the insets are set only when they change; the guild bank's box
-- repaints only for a new text; no errors.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/bags/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
for _, name in ipairs({ "EldoUI_Locale_daDK", "EldoUI_Locale_deDE" }) do World.AddAddon(name) end
World.Install()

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

local M = E.modules.Bags
Check(M and M.active, "the Bags module runs")
local window = M.frame
local search = window and window.search
Check(search ~= nil, "the bag window has its search box")

---------------------------------------------------------------------------
-- The client's edit box: SetText and SetTextInsets report a text change
-- (OnTextChanged, userInput false) in the next frame, the insets even when
-- they stay the same.
---------------------------------------------------------------------------
local queued = {}
local insetCalls = 0
local function ClientBox(box)
	local text, insets = "", { 0, 0, 0, 0 }
	rawset(box, "GetText", function() return text end)
	rawset(box, "SetText", function(_, value)
		text = tostring(value or "")
		queued[#queued + 1] = box
	end)
	rawset(box, "GetTextInsets", function() return insets[1], insets[2], insets[3], insets[4] end)
	rawset(box, "SetTextInsets", function(_, l, r, t, b)
		insets = { l, r, t, b }
		insetCalls = insetCalls + 1
		queued[#queued + 1] = box
	end)
end
-- One frame: the changes reported now reach the boxes' handlers.
local function Frame()
	local now = queued
	queued = {}
	for _, box in ipairs(now) do
		local handler = box:GetScript("OnTextChanged")
		if handler then handler(box, false) end
	end
end
local function Frames(count)
	for _ = 1, count do Frame() end
end

-- The offline bags are empty, so the window draws no sections. After each
-- redraw it gets one the player hid, as the keyring stays hidden in the game.
local redraws = 0
local hiddenSection = false
local UpdateWindow = M.UpdateWindow
M.UpdateWindow = function(self, w, ...)
	if w == window and w:IsShown() then redraws = redraws + 1 end
	local results = { UpdateWindow(self, w, ...) }
	if w == window and hiddenSection then
		w.sections = w.sections or {}
		w.sections[#w.sections + 1] = { title = "Keyring", hidden = true, records = {} }
	end
	return unpack(results)
end

if search then
	ClientBox(search)
	window:Show()
	M:UpdateWindow(window)
	Frames(3)
	hiddenSection = true

	---------------------------------------------------------------------------
	-- An idle window with a hidden section
	---------------------------------------------------------------------------
	redraws = 0
	M:UpdateWindow(window)
	Frames(20)
	Check(redraws == 1, "idle with a hidden section: one redraw, not one per frame (" .. redraws .. " in 20 frames)")

	-- The insets are set only when they change.
	local before = insetCalls
	M:UpdateNoMatch(window)
	M:UpdateNoMatch(window)
	Check(insetCalls == before, "the same insets are not set again (" .. (insetCalls - before) .. " calls)")

	---------------------------------------------------------------------------
	-- Searching still works
	---------------------------------------------------------------------------
	redraws = 0
	search:SetText("q:rare")
	Frames(10)
	Check(window.searchText == "q:rare" and window.query ~= nil, "typing searches")
	Check(redraws == 1, "a search with a hidden section redraws once (" .. redraws .. ")")
	redraws = 0
	search:SetText("")
	Frames(10)
	Check(window.searchText == "" and window.query == nil, "clearing the box ends the search")
	Check(redraws == 1, "clearing with a hidden section redraws once (" .. redraws .. ")")

	-- Without a hidden section a search only fades slots (Refilter).
	hiddenSection = false
	window.sections = {}
	local refilters = M.refilters or 0
	redraws = 0
	search:SetText("q:epic")
	Frames(10)
	Check((M.refilters or 0) == refilters + 1 and redraws == 0, "without a hidden section a search refilters once, no redraw")
	search:SetText("")
	Frames(5)
	window:Hide()
	Frames(5)
end
M.UpdateWindow = UpdateWindow

---------------------------------------------------------------------------
-- The guild bank's search box
---------------------------------------------------------------------------
local guild = M.GuildBankWindow and M:GuildBankWindow()
if not guild and M.OpenGuildBank then
	M.db.guildBank = "eldoui"
	pcall(M.OpenGuildBank, M)
	guild = M:GuildBankWindow()
end
Check(guild ~= nil and guild.search ~= nil, "the guild bank window has its search box")
if guild and guild.search then
	ClientBox(guild.search)
	local paints = 0
	local Paint = M.PaintGuildSlots
	M.PaintGuildSlots = function(...)
		paints = paints + 1
		return Paint(...)
	end
	guild:Show()
	guild.search:SetTextInsets(0, 0, 0, 0)
	Frames(10)
	Check(paints == 0, "the guild bank: insets alone repaint nothing (" .. paints .. ")")
	guild.search:SetText("cloth")
	Frames(10)
	Check(paints == 1 and guild.query ~= nil, "the guild bank: a new text repaints once (" .. paints .. ")")
	M.PaintGuildSlots = Paint
	guild:Hide()
end

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for index = 1, math.min(#errors, 20) do print("  " .. errors[index]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
