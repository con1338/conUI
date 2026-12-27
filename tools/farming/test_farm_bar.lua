-- Offline test: the farming bar shows all of its text, moves in Combat mode
-- and goes on after a login (EldoUI/Modules/Farming.lua). Run from the
-- repository root:
--   lua5.1 tools/farming/test_farm_bar.lua
-- The bar was one line of a fixed width: with gold, items and XP the end was
-- cut off with "...". Move mode opens in Combat mode, which left the bar out.
-- And a session paused because you were away stayed paused after a logout or
-- /reload, as the game sends no change of the flag then (from EldoUI's fixes,
-- issues #69 to #73).
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua).
-- Checked: no row of the text is wider than the room beside the buttons and
-- nothing of it is lost, on a narrow and on a wide bar; the bar grows with
-- the rows and shrinks again; the mover is part of Combat mode; a session
-- paused as away runs again at the login, not while you are still away, and
-- one you paused yourself stays paused; no errors.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/farming/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
for _, name in ipairs({ "EldoUI_Locale_deDE" }) do World.AddAddon(name) end
World.Install()

-- As in the game: a text is as high as its rows, and its color codes take no
-- room.
local function Width(text)
	return #tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") * 6
end
local CreateFontString = UIParent.CreateFontString
local CreateFrame = _G.CreateFrame
rawset(_G, "CreateFrame", function(...)
	local frame = CreateFrame(...)
	rawset(frame, "CreateFontString", function(self, ...)
		local text = CreateFontString(self, ...)
		rawset(text, "GetStringWidth", function(t) return Width(t.__text) end)
		rawset(text, "GetStringHeight", function(t)
			local _, breaks = tostring(t.__text or ""):gsub("\n", "")
			return 12 * (breaks + 1)
		end)
		return text
	end)
	return frame
end)
local away = false
rawset(_G, "UnitIsAFK", function() return away end)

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

local M = E.modules.Farming
Check(M and M.active and M.bar ~= nil, "the Farming module runs and has its bar")
E.db.general.moneyStyle = "letters" -- the coin pictures come from the game
M.db.showGold, M.db.showItems, M.db.showXP = true, true, true
M:Start()
M.session.gold, M.session.value, M.session.items, M.session.xp = 1234567, 987654, 321, 45678
M.session.elapsed = 3700

local ROOM = 50 -- the left edge, the two buttons and the gaps
local function Rows()
	local rows = {}
	for row in (tostring(M.bar.text:GetText()) .. "\n"):gmatch("([^\n]*)\n") do rows[#rows + 1] = row end
	return rows
end
local function Fits(width)
	M.db.barWidth = width
	M:Refresh()
	local rows, widest = Rows(), 0
	for _, row in ipairs(rows) do widest = math.max(widest, Width(row)) end
	return widest <= width - ROOM, rows, widest
end
local whole = M:Text()
local parts = select(2, whole:gsub("·", "")) + 1
-- Every part has room for itself on this bar, all of them side by side not.
local ok, rows, widest = Fits(500)
Check(ok, "500 px: every row fits (" .. widest .. " px wide)")
Check(#rows > 1 and #rows <= parts, "500 px: what does not fit goes on another row (" .. #rows .. ")")
Check(table.concat(rows, "  ·  ") == whole, "500 px: nothing of the text is lost")
Check(M.bar:GetHeight() >= #rows * 12, "500 px: the bar is as high as its rows (" .. M.bar:GetHeight() .. ")")
ok, rows = Fits(3000)
Check(ok and #rows == 1 and M.bar:GetHeight() == 20, "a wide bar: one row, the bar's own height (" .. M.bar:GetHeight() .. ")")
M.db.barWidth = 360

-- Move mode opens in Combat mode.
Check(E.movers.EldoUI_FarmBar ~= nil, "the bar has its mover")
Check(E:IsCombatMover("EldoUI_FarmBar") == true, "Combat mode shows the bar's box")

-- Away, then a new login.
away = true
World.Fire("PLAYER_FLAGS_CHANGED", "player")
Check(M.session.paused == "away", "being away pauses the session")
World.Fire("PLAYER_ENTERING_WORLD", true, false)
Check(M.session.paused == "away", "still away at the login: it stays paused")
away = false
World.Fire("PLAYER_ENTERING_WORLD", true, false)
Check(M:Running() and not M.session.paused, "back at the login: the session runs again")
M:Pause()
World.Fire("PLAYER_ENTERING_WORLD", true, false)
Check(not M:Running(), "a session you paused yourself stays paused")

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for index = 1, math.min(#errors, 20) do print("  " .. errors[index]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
