-- Offline test for click-casting: a spell at a lower rank, and target or
-- menu on a click of one's own.
-- Run from the repository root:
--   lua5.1 tools/clickcast/test_rank_and_target.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) and
-- clicks a frame with a model of the game's unit buttons, which follows
-- SecureUnitButton_OnClick of the client (build 1.60.1.71619):
--   * attributes are looked up with the modifier and the button, then with
--     "*" for either; an empty text counts as none;
--   * the game's own click bindings come first: target and menu of a click
--     they leave empty are dropped, every other action runs;
--   * a unit one can attack or help moves the click to the button its
--     "harmbutton" or "helpbutton" names.
-- Checked: target and menu on Shift + left, the middle button and plain
-- left and right; on a friend, an enemy, a party pet and a unit that is
-- neither; a spell on the same button with another modifier; removing the
-- binding cleans the frame; a group header hands over the same attributes;
-- a typed rank stays and shows, a dragged lower rank is kept, the highest
-- is saved by its name alone.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/clickcast/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end
local function Same(got, want, what)
	Check(got == want, ("%s: %s, wanted %s"):format(what, tostring(got), tostring(want)))
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
World.Install()

-- Healing Wave in three ranks, the third the highest known; Faerie Fire
-- (Feral), a name with brackets of its own.
local SPELLS = {
	[331] = { "Healing Wave", "Rank 1" }, [332] = { "Healing Wave", "Rank 2" }, [547] = { "Healing Wave", "Rank 3" },
	[16857] = { "Faerie Fire (Feral)", "Rank 1" },
}
local HIGHEST = { ["Healing Wave"] = 547, ["Faerie Fire (Feral)"] = 16857 }
rawset(C_Spell, "GetSpellName", function(id) return SPELLS[id] and SPELLS[id][1] end)
rawset(C_Spell, "GetSpellSubtext", function(id) return SPELLS[id] and SPELLS[id][2] end)
rawset(C_Spell, "GetSpellInfo", function(spell)
	if type(spell) == "string" then
		-- By name, without a care for capitals; a rank in the text is found
		-- too, and the answer names the spell without it.
		for name, id in pairs(HIGHEST) do
			if spell:lower():find(name:lower(), 1, true) == 1 then return { name = name, spellID = id, iconID = id } end
		end
	elseif SPELLS[spell] then
		return { name = SPELLS[spell][1], spellID = spell, iconID = spell }
	end
end)
local cursor
rawset(_G, "GetCursorInfo", function() if cursor then return "spell", 1, "spell", cursor end end)
rawset(_G, "ClearCursor", function() cursor = nil end)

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

local M = E.modules.ClickCast
E:SetModuleEnabled("ClickCast", true)
Check(M.active, "the module runs")

---------------------------------------------------------------------------
-- The game's unit button
---------------------------------------------------------------------------
local SUFFIX = { LeftButton = "1", RightButton = "2", MiddleButton = "3", Button4 = "4", Button5 = "5" }
local function Attribute(frame, prefix, name, button)
	local suffix = SUFFIX[button] or ("-" .. button)
	for _, key in ipairs({ prefix .. name .. suffix, "*" .. name .. suffix, prefix .. name .. "*", "*" .. name .. "*", name }) do
		local value = frame:GetAttribute(key)
		if value ~= nil then return value ~= "" and value or nil end
	end
end
-- What a click does: the action and its spell. units: friend, enemy or
-- neither.
local RELATION = { party1 = "friend", partypet1 = "friend", target = "enemy", focus = "neither" }
local function Click(frame, button, prefix)
	prefix = prefix or ""
	-- The game's defaults: plain left targets, plain right opens the menu.
	local bound = prefix == "" and (button == "LeftButton" or button == "RightButton")
	local kind = Attribute(frame, prefix, "type", button)
	if (kind == "target" or kind == "menu" or kind == "togglemenu") and not bound then return nil end
	local unit = Attribute(frame, prefix, "unit", button)
	if RELATION[unit] == "enemy" then
		button = Attribute(frame, prefix, "harmbutton", button) or button
	elseif RELATION[unit] == "friend" then
		button = Attribute(frame, prefix, "helpbutton", button) or button
	end
	return Attribute(frame, prefix, "type", button), Attribute(frame, prefix, "spell", button)
end

local function UnitButton(unit)
	local frame = CreateFrame("Button", nil, UIParent, "SecureUnitButtonTemplate")
	frame:SetAttribute("unit", unit)
	frame:SetAttribute("*type1", "target")
	frame:SetAttribute("*type2", "togglemenu")
	E:RegisterClickCastFrame(frame, "group")
	return frame
end
local friend, enemy, neither, pet = UnitButton("party1"), UnitButton("target"), UnitButton("focus"), UnitButton("partypet1")
local frames = { friend = friend, enemy = enemy, pet = pet }

---------------------------------------------------------------------------
-- Target and menu
---------------------------------------------------------------------------
Same(Click(friend, "LeftButton"), "target", "the game's left click")
Same(Click(friend, "LeftButton", "shift-"), nil, "Shift + left does nothing of its own")

Check(M:SetBinding("BUTTON1", "SHIFT-", "target"), "Target on Shift + left is taken")
Check(M:SetBinding("BUTTON3", "", "menu"), "Menu on the middle button is taken")
Check(M:SetBinding("BUTTON3", "CTRL-", "spell", "Healing Wave"), "a spell on Ctrl + middle is taken")
Check(M:SetBinding("BUTTON4", "", "target"), "Target on button 4 is taken")
for name, frame in pairs(frames) do
	Same(Click(frame, "LeftButton", "shift-"), "target", name .. ": Target on Shift + left")
	Same(Click(frame, "MiddleButton"), "togglemenu", name .. ": menu on the middle button")
	Same(Click(frame, "Button4"), "target", name .. ": Target on button 4")
	local kind, spell = Click(frame, "MiddleButton", "ctrl-")
	Same(kind, "spell", name .. ": a spell on Ctrl + middle")
	Same(spell, "Healing Wave", name .. ": and its name")
	Same(Click(frame, "LeftButton"), "target", name .. ": the plain left click stays")
	Same(Click(frame, "RightButton"), "togglemenu", name .. ": the plain right click stays")
end
Same(Click(neither, "LeftButton", "shift-"), nil, "a unit that is neither: nothing, as before")
Same(Click(neither, "MiddleButton", "ctrl-"), "spell", "a unit that is neither: spells work")

-- Plain left and right take another action without the handover.
Check(M:SetBinding("BUTTON1", "", "menu"), "Menu on the plain left click is taken")
Same(Click(friend, "LeftButton"), "togglemenu", "menu on the plain left click")
Same(Click(neither, "LeftButton"), "togglemenu", "menu on the plain left click, on any unit")

-- A group header passes the same attributes to the buttons it makes.
local header = CreateFrame("Frame", nil, UIParent)
E:RegisterClickCastHeader(header)
local made = CreateFrame("Button", nil, UIParent)
made:SetAttribute("unit", "party1")
made:SetAttribute("*type1", "target")
for key, value in tostring(header:GetAttribute("eldo-clickcast") or ""):gmatch("([^\001\002]+)\002([^\001]*)\001") do
	made:SetAttribute(key, value)
end
Same(Click(made, "LeftButton", "shift-"), "target", "a button made in combat: Target on Shift + left")
Same(Click(made, "MiddleButton"), "togglemenu", "a button made in combat: menu on the middle button")

-- Gone again.
while #M:GetBindings() > 0 do M:RemoveBinding(1) end
Same(Click(friend, "LeftButton", "shift-"), nil, "binding removed: Shift + left is free")
Same(Click(friend, "MiddleButton"), nil, "binding removed: the middle button is free")
Same(Click(friend, "LeftButton"), "target", "binding removed: the plain left click targets")
for name, value in pairs(friend.__attributes) do
	Check(not tostring(name):find("eldotarget", 1, true) and not tostring(name):find("eldomenu", 1, true)
		and not tostring(name):find("helpbutton", 1, true), "binding removed: " .. tostring(name) .. " = " .. tostring(value) .. " is gone")
end

---------------------------------------------------------------------------
-- Ranks
---------------------------------------------------------------------------
-- The name the click casts and what the tooltip calls it.
local function Bound(text)
	while #M:GetBindings() > 0 do M:RemoveBinding(1) end
	M:SetBinding("BUTTON3", "SHIFT-", "spell", text)
	local _, spell = Click(friend, "MiddleButton", "shift-")
	local group = M:TooltipGroups()[1]
	return spell, group and group.rows[1] and group.rows[1].name
end
for _, case in ipairs({
	{ "healing wave", "Healing Wave", "Healing Wave" },
	{ "healing wave(Rank 2)", "Healing Wave(Rank 2)", "Healing Wave (Rank 2)" },
	{ "Healing Wave (Rank 1)", "Healing Wave(Rank 1)", "Healing Wave (Rank 1)" },
	{ "Healing Wave (Rang 1)", "Healing Wave(Rang 1)", "Healing Wave (Rang 1)" },
	{ "Faerie Fire (Feral)", "Faerie Fire (Feral)", "Faerie Fire (Feral)" },
	{ "Faerie Fire (Feral)(Rank 1)", "Faerie Fire (Feral)(Rank 1)", "Faerie Fire (Feral) (Rank 1)" },
	{ "Unknown Spell", "Unknown Spell", "Unknown Spell" } }) do
	local spell, shown = Bound(case[1])
	Same(spell, case[2], "typed \"" .. case[1] .. "\": casts")
	Same(shown, case[3], "typed \"" .. case[1] .. "\": shows")
end

-- Dragged from the spellbook onto the window's box.
local bars = E.modules.ActionBars
local HighestKnownRank = bars.HighestKnownRank
bars.HighestKnownRank = function(_, id)
	local top = SPELLS[id] and HIGHEST[SPELLS[id][1]]
	if top and top ~= id then return top, SPELLS[id][1] end
end
M:CreateWindow()
local function Drag(id)
	cursor = id
	M.window.value:GetScript("OnReceiveDrag")(M.window.value)
	return M.window.value:GetText()
end
Same(Drag(332), "Healing Wave(Rank 2)", "a dragged lower rank keeps its rank")
Same(Drag(547), "Healing Wave", "the highest rank is dragged by its name")
Same(Drag(16857), "Faerie Fire (Feral)", "a spell with one rank is dragged by its name")
bars.HighestKnownRank = HighestKnownRank

for _, err in ipairs(World.errors) do
	failed = failed + 1
	print("FAIL: error at " .. err.phase .. ": " .. err.message)
end
print(("%d of %d checks passed"):format(passed, passed + failed))
os.exit(failed == 0 and 0 or 1)
