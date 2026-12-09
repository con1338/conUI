-- Offline test for the auction house kind of a visit (ReadHouse in
-- EldoUI/Modules/Auction.lua). Run from the repository root:
--   lua5.1 tools/auction/test_read_house.lua
-- The real function is cut out of the module and run with a model of the
-- game's UnitExists and UnitFactionGroup for the "npc" unit.
-- Checked:
--   * the goblin auctioneers of the neutral houses (Booty Bay, Gadgetzan,
--     Everlook) belong to no faction group: the game answers a plain nil,
--     and that is the neutral house (before, it was "Unknown", so the
--     neutral house had no market and the full scan wasn't available)
--   * "Neutral", "Alliance" and "Horde" stay what they are
--   * no "npc" unit, a failed call, a missing function, a secret answer or
--     any other answer is "Unknown"
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/auction/") or "./"

local function ReadFile(path)
	local file = assert(io.open(ROOT .. path, "rb"), "can't open " .. path)
	local text = file:read("*a")
	file:close()
	return (text:gsub("\r\n", "\n"))
end

local function Between(text, first, last, where)
	local from = text:find(first, 1, true)
	assert(from, where .. ": marker not found: " .. first)
	local to = text:find(last, from + #first, true)
	assert(to, where .. ": end marker not found after " .. first .. ": " .. last)
	return text:sub(from, to - 1)
end

local AUCTION = ReadFile("EldoUI/Modules/Auction.lua")
local READ = Between(AUCTION, "local function ReadHouse()", "\nend\n", "read house") .. "\nend\n"

local passed, failed = 0, 0
local function Check(name, ok, detail)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL " .. name .. (detail ~= nil and (": " .. tostring(detail)) or ""))
	end
end

-- A secret answer: a value only the model knows to be secret.
local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
local function issecret(value) return value == SECRET end

-- w.exists: UnitExists("npc"); w.faction: what UnitFactionGroup("npc")
-- answers (a function to raise an error, or w.noFunction for none).
local function ReadHouse(w)
	local E = {}
	function E.PlainCall(fn, ...)
		if type(fn) ~= "function" then return nil end
		local ok, value = pcall(fn, ...)
		if not ok or issecret(value) then return nil end
		return value
	end
	local env = {
		E = E, IsSecret = issecret, type = type, pcall = pcall, error = error,
		UnitExists = function(unit) return unit == "npc" and w.exists or false end,
	}
	if not w.noFunction then
		env.UnitFactionGroup = function(unit)
			if unit ~= "npc" then return "Horde", "Horde" end
			if type(w.faction) == "function" then return w.faction() end
			return w.faction, w.faction
		end
	end
	local chunk = assert(loadstring(READ .. "\nreturn ReadHouse()", "@EldoUI/Modules/Auction.lua (ReadHouse)"))
	setfenv(chunk, env)
	return chunk()
end

Check("goblin auctioneer (nil): the neutral house", ReadHouse({ exists = true, faction = nil }) == "Neutral")
Check("\"Neutral\" stays neutral", ReadHouse({ exists = true, faction = "Neutral" }) == "Neutral")
Check("Alliance auctioneer", ReadHouse({ exists = true, faction = "Alliance" }) == "Alliance")
Check("Horde auctioneer", ReadHouse({ exists = true, faction = "Horde" }) == "Horde")
Check("no npc unit: unknown (also with a nil faction)", ReadHouse({ exists = false, faction = nil }) == "Unknown")
Check("no npc unit: unknown (with a faction)", ReadHouse({ exists = false, faction = "Horde" }) == "Unknown")
Check("a secret answer: unknown", ReadHouse({ exists = true, faction = SECRET }) == "Unknown")
Check("a failed call: unknown", ReadHouse({ exists = true, faction = function() error("no") end }) == "Unknown")
Check("no UnitFactionGroup: unknown", ReadHouse({ exists = true, noFunction = true }) == "Unknown")
Check("another answer: unknown", ReadHouse({ exists = true, faction = "Scourge" }) == "Unknown")
Check("a secret UnitExists answer: unknown", ReadHouse({ exists = SECRET, faction = nil }) == "Unknown")

print(("Auction house kind: %d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
