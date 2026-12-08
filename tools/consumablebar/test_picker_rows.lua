-- Offline test: a list sized for N rows shows N rows (the Consumable Bar's picker and every other UIKit list).
-- Run from the repository root:
--   lua5.1 tools/consumablebar/test_picker_rows.lua
-- The picker sets its height for exactly its rows, and the game reports that height a hair short: in game the
-- mount picker's list for two 34-pixel rows measured 67.99998 (2026-12-08). list:Visible() floored 1.99999 to 1,
-- so the second row (the Paladin's warhorse from the collection) sat hidden under a scroll bar.
-- It cuts the real list:Visible out of EldoUI/Core/UIKit.lua (between fixed markers, so a renamed part makes the
-- test fail instead of testing a stale copy) and runs it on a stand-in list.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/consumablebar/") or "./"

local function ReadFile(path)
	local file = assert(io.open(ROOT .. path, "rb"), "can't open " .. path)
	local text = file:read("*a")
	file:close()
	return (text:gsub("\r\n", "\n"))
end

-- The text from `first` up to (not including) `last`.
local function Between(text, first, last, where)
	local from = text:find(first, 1, true)
	assert(from, where .. ": marker not found: " .. first)
	local to = text:find(last, from + #first, true)
	assert(to, where .. ": end marker not found after " .. first .. ": " .. last)
	return text:sub(from, to - 1)
end

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL: " .. what)
	end
end

local uikit = ReadFile("EldoUI/Core/UIKit.lua")
local chunk = assert(loadstring(table.concat({
	"local list = ...",
	Between(uikit, "function list:Visible()", "function list:SetEmpty(", "UIKit.lua"),
}, "\n"), "=UIKit.lua list:Visible"))

local function Rows(height, rowHeight, gap)
	local list = { opts = { gap = gap } }
	function list:GetHeight() return height end
	function list:RowHeight() return rowHeight end
	chunk(list)
	return list:Visible()
end

Check(Rows(67.99997711816, 34) == 2, "two 34-pixel rows in 67.99998 pixels (the mount picker in game): 2 rows")
Check(Rows(68, 34) == 2, "two rows in exactly their height: 2 rows")
Check(Rows(67.4, 34) == 1, "more than half a pixel short of two rows: 1 row")
Check(Rows(271.99996, 34) == 8, "the picker's eight rows before it scrolls: 8 rows")
Check(Rows(0, 34) == 1, "a list with no height yet: 1 row")
Check(Rows(64, 20, 2) == 3, "three 20-pixel rows with 2-pixel gaps in 64 pixels (no gap below the last): 3 rows")
Check(Rows(63, 20, 2) == 2, "a pixel short of three rows with gaps: 2 rows")

print(("%d checks passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
