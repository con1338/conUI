-- Offline test for the Loot filter (EldoUI/Modules/LootFilter.lua): Open
-- containers and Never loot. Run from the repository root:
--   lua5.1 tools/loot/test_loot_filter.lua
-- Asked for in the game (12.12.2026): clams from fishing should open by
-- themselves, as with Angleur, and fish that is worth nothing should never
-- reach the bags, picked in the options, for any loot.
-- This loads the real LootFilter.lua, the real Loot filter defaults of
-- EldoUI/Modules/Loot.lua and the real CVar part of EldoUI/Core/Blizzard.lua
-- (E:SetCVar, E:RestoreCVar, E:CVarSecure; cut between fixed markers, so a
-- renamed part makes the test fail instead of testing a stale copy) into a
-- model of the game: the CVars, the loot (the game's own auto loot takes
-- every slot itself; LootSlot clears a slot a moment later, the loot ends
-- when every slot is gone; Shift flips Auto Loot), the bags with their
-- containers (a container keeps what is left in it), interactions, casts,
-- combat, the timers and the events.
-- Checked, Never loot: the game's Auto Loot is held off only while it can
-- act (switch on, a list or gray items, the player's own Auto Loot on, not
-- a secure setting, out of combat) and comes back when it goes off, the
-- module goes off, or a start finds it held with the switch off; EldoUI
-- then takes every slot but the listed ones and closes the loot when only
-- those remain; money and currencies are taken; a container's contents are
-- taken whole; a roll's slot and the master looter's items are left alone
-- and keep the loot open, as do full bags; Shift lets the game take it
-- all; gray items with their switch; the chat line; the player turning the
-- game's Auto Loot on keeps EldoUI looting. Open containers: one at a time,
-- clams or every container, never locked boxes or the Keep closed list,
-- not in combat, while casting, while looting, at a vendor (interaction or
-- window), without a free slot; after the cast or combat ends it goes on;
-- a container whose contents don't fit (or that shows no loot) waits for
-- a slot more (or, with no loot, one more try later); a stack opens one
-- after another, also when the bags show it late; between two fishing
-- casts a clam opens right after the bobber's loot; a corpse looted during
-- a try is not the clam's; a call blocked as "UNKNOWN()" (as WoW: Forever
-- names it) stops it on that build only. Never loot also: a held setting
-- turned on again without EldoUI is held off again at the start; a slot
-- that can't be read keeps the loot open; a Shift loot before the hold is
-- the player's. The list inputs, the recent loot, the options tab and the
-- Conveniences page rows.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/loot/") or "./"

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

local FILTER = ReadFile("EldoUI/Modules/LootFilter.lua")
local DEFAULTS = Between(ReadFile("EldoUI/Modules/Loot.lua"), "-- Loot filter (Modules/LootFilter.lua)", "-- Rolls",
	"Loot.lua defaults")
local CVARS = Between(ReadFile("EldoUI/Core/Blizzard.lua"), "-- CVars: EldoUI remembers the player's own value",
	"-- Load-on-demand Blizzard addons", "Blizzard.lua CVars")

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end
local function Is(got, want, what)
	Check(got == want, ("%s (got %s, want %s)"):format(what, tostring(got), tostring(want)))
end

local function Link(id, name, color)
	return ("|cff%s|Hitem:%d::::::::20:::::|h[%s]|h|r"):format(color or "ffffff", id, name)
end
local FISH = Link(6303, "Raw Slitherskin Mackerel")
local PEARL = Link(5498, "Small Lustrous Pearl", "1eff00")
local MEAT = Link(5503, "Clam Meat")
local GRAY = Link(4865, "Ruined Pelt", "9d9d9d")
local GREEN = Link(1121, "Feet of the Lynx", "1eff00")

---------------------------------------------------------------------------
-- Model of the game
---------------------------------------------------------------------------
local world
local M, E

local function NewWorld(cvars)
	world = {
		now = 100, combat = false, dead = false, casting = false, channel = false, cursor = false,
		cvars = { autoLootDefault = "1" }, secure = {},
		shift = false, bagsFull = false, master = false, threshold = 2,
		loot = nil, lootCalls = {}, closeCalls = 0, gameLooted = 0,
		bag = {}, free = 10, tooltips = {}, interacting = {}, windows = {},
		uses = {}, blockUse = false, ignoreUse = false,
		timers = {}, handlers = {}, unitHandlers = {}, bagCallbacks = {}, combatQueue = {},
		printed = {}, build = "71346", conveniences = {}, lateBags = nil,
	}
	for name, value in pairs(cvars or {}) do world.cvars[name] = value end
end

local function AddTimer(delay, fn, every)
	local timer = { due = world.now + (delay or 0), fn = fn, every = every }
	function timer:Cancel() self.cancelled = true end
	function timer:IsCancelled() return self.cancelled end
	table.insert(world.timers, timer)
	return timer
end

-- Runs every timer due in the next `seconds`, in time order.
local function Advance(seconds)
	local stop = world.now + (seconds or 0)
	while true do
		local best
		for _, timer in ipairs(world.timers) do
			if not timer.cancelled and timer.due <= stop and (not best or timer.due < best.due) then best = timer end
		end
		if not best then break end
		if best.due > world.now then world.now = best.due end
		if best.every then best.due = best.due + math.max(best.every, 0.001) else best.cancelled = true end
		best.fn(best)
	end
	world.now = stop
	local live = {}
	for _, timer in ipairs(world.timers) do if not timer.cancelled then live[#live + 1] = timer end end
	world.timers = live
end

local function Fire(event, ...)
	local list = {}
	for owner, handler in pairs(world.handlers[event] or {}) do list[#list + 1] = { owner, handler } end
	for _, entry in ipairs(list) do entry[2](entry[1], event, ...) end
end

local function FireUnit(event, unit)
	local list = {}
	for owner, handler in pairs(world.unitHandlers[event] or {}) do list[#list + 1] = { owner, handler } end
	for _, entry in ipairs(list) do entry[2](entry[1], event, unit) end
end

local function BagsChanged()
	for _, fn in pairs(world.bagCallbacks) do fn() end
end

-- Globals the module reads.
EldoUIDB = {}
function GetTime() return world.now end
function GetBuildInfo() return "1.60.1", world.build, "Dec 1 2026", 16001 end
function InCombatLockdown() return world.combat end
function UnitIsDeadOrGhost() return world.dead end
function UnitCastingInfo() if world.casting then return "Cast" end end
function UnitChannelInfo() if world.channel then return "Fishing" end end
function CursorHasItem() return world.cursor end
function strtrim(text) return (tostring(text):gsub("^%s+", ""):gsub("%s+$", "")) end
function wipe(list) for key in pairs(list) do list[key] = nil end return list end
LOCKED = "Locked"
Enum = {
	LootSlotType = { None = 0, Item = 1, Money = 2, Currency = 3 },
	ItemQuality = { Poor = 0, Common = 1, Uncommon = 2 },
	PlayerInteractionType = { Merchant = 5, Banker = 8, MailInfo = 17, Auctioneer = 21, GuildBanker = 10, TradePartner = 1 },
	LootMethod = { Masterlooter = 2 },
}
C_CVar = {
	GetCVar = function(name) return world.cvars[name] end,
	SetCVar = function(name, value)
		if world.secure[name] then return false end
		world.cvars[name] = tostring(value)
		return true
	end,
	GetCVarInfo = function(name)
		if world.cvars[name] == nil then return nil end
		return world.cvars[name], nil, false, false, false, world.secure[name] and true or false, false
	end,
}
C_Timer = {
	After = function(delay, fn) AddTimer(delay, fn) end,
	NewTimer = function(delay, fn) return AddTimer(delay, fn) end,
	NewTicker = function(delay, fn) return AddTimer(delay, fn, delay) end,
}
C_PartyInfo = { GetLootMethod = function() return world.master and 2 or 0 end }
function GetLootThreshold() return world.threshold end
C_PlayerInteractionManager = {
	IsInteractingWithNpcOfType = function(kind) return world.interacting[kind] == true end,
}
MerchantFrame = { IsShown = function() return world.windows.merchant == true end }
C_Item = {
	GetItemNameByID = function(id) return ({ [6303] = "Raw Slitherskin Mackerel", [5503] = "Clam Meat" })[id] end,
	GetItemInfoInstant = function(text) if text == "Clam Meat" then return 5503 end end,
}
C_TooltipInfo = {
	GetBagItem = function(bag, slot)
		local lines = {}
		for _, text in ipairs(world.tooltips[bag .. ":" .. slot] or {}) do lines[#lines + 1] = { leftText = text } end
		return { lines = lines }
	end,
}

-- The loot. A slot: { kind = "item" | "money" | "currency", link, quality, locked, gone }.
local function Slot(slot)
	local loot = world.loot
	local entry = loot and loot.slots[slot]
	if entry and not entry.gone then return entry end
end

function GetNumLootItems() return world.loot and #world.loot.slots or 0 end
function GetLootSlotType(slot)
	local entry = Slot(slot)
	if not entry then return 0 end
	return entry.kind == "money" and 2 or entry.kind == "currency" and 3 or 1
end
function GetLootSlotInfo(slot)
	local entry = Slot(slot)
	if not entry then return nil end
	return "icon", "name", 1, entry.kind == "currency" and 42 or nil, entry.quality or 1, entry.locked or false, false
end
function GetLootSlotLink(slot)
	local entry = Slot(slot)
	if entry and entry.kind == "item" then return entry.link end
end

local EndLoot

-- The server answers a LootSlot a moment later; the loot ends with its last slot.
local function Clear(slot)
	local loot = world.loot
	local entry = loot.slots[slot]
	entry.gone = true
	AddTimer(0.01, function()
		if world.loot ~= loot then return end
		Fire("LOOT_SLOT_CLEARED", slot)
		for _, other in ipairs(loot.slots) do if not other.gone then return end end
		EndLoot()
	end)
end

function LootSlot(slot)
	table.insert(world.lootCalls, slot)
	local entry = Slot(slot)
	if not entry or entry.locked then return end
	if world.bagsFull and entry.kind == "item" then return end -- "Inventory is full."
	Clear(slot)
end

function CloseLoot()
	world.closeCalls = world.closeCalls + 1
	if world.loot then EndLoot() end
end

function EndLoot()
	local loot = world.loot
	world.loot = nil
	-- A container is gone once it is empty; it keeps what was left in it.
	-- An emptied container leaves its slot, or one leaves its stack; with
	-- lateBags the bags show it that many seconds after the loot closed.
	local container = loot.container
	if container then
		local empty = true
		for _, entry in ipairs(loot.slots) do if not entry.gone then empty = false end end
		if not empty then container = nil end
	end
	local function Emptied()
		local item = world.bag[container]
		if item and (item.count or 1) > 1 then item.count = item.count - 1 else world.bag[container] = nil end
	end
	if container and not world.lateBags then Emptied() end
	Fire("LOOT_CLOSED")
	if container and world.lateBags then
		AddTimer(world.lateBags, function() Emptied() BagsChanged() end)
	elseif container then
		BagsChanged()
	end
end

-- A loot opens: auto loot is the game's setting, flipped by Shift.
local function OpenLoot(slots, container)
	world.loot = { slots = slots, container = container }
	local auto = (world.cvars.autoLootDefault == "1") ~= world.shift
	if auto then
		-- WoW: Forever sends LOOT_READY and no LOOT_OPENED; the game takes every slot itself.
		Fire("LOOT_READY", true)
		for slot, entry in ipairs(slots) do
			if not entry.gone and not entry.locked and not (world.bagsFull and entry.kind == "item") then
				world.gameLooted = world.gameLooted + 1
				Clear(slot)
			end
		end
	else
		Fire("LOOT_READY", false)
		Fire("LOOT_OPENED", false, container ~= nil)
	end
end

local function Item(link, quality, locked) return { kind = "item", link = link, quality = quality or 1, locked = locked } end
local function Money() return { kind = "money" } end

-- The bags: key "bag:slot" -> { itemID, hasLoot, count, contents = function() return slots end }.
C_Container = {
	UseContainerItem = function(bag, slot)
		table.insert(world.uses, bag .. ":" .. slot)
		if world.blockUse then
			-- WoW: Forever names a blocked C_Container call "UNKNOWN()" (review/fehler.md F22, F24).
			Fire("ADDON_ACTION_FORBIDDEN", "EldoUI", "UNKNOWN()")
			return
		end
		if world.ignoreUse then return end
		local key = bag .. ":" .. slot
		local item = world.bag[key]
		if item and item.contents then OpenLoot(item.contents(), key) end
	end,
}

local function PutInBag(bag, slot, itemID, contents, hasLoot, count)
	world.bag[bag .. ":" .. slot] = { itemID = itemID, hasLoot = hasLoot ~= false, contents = contents, count = count or 1 }
end

local function Clam(bag, slot, itemID, count)
	PutInBag(bag, slot, itemID or 5523, function() return { Item(MEAT), Item(PEARL, 2) } end, true, count)
end

---------------------------------------------------------------------------
-- EldoUI's core, as far as the Loot filter uses it
---------------------------------------------------------------------------
local L = setmetatable({}, { __index = function(_, key) return key end })

local function Copy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, inner in pairs(value) do copy[key] = Copy(inner) end
	return copy
end

local function NewAddon(settings)
	EldoUIDB = {}
	E = { L = L }
	function E.Key(text) return text end
	function E.Plain(value) return value end
	function E.PlainCall(fn, ...)
		if type(fn) ~= "function" then return nil end
		local ok, value = pcall(fn, ...)
		if ok then return value end
	end
	function E.PlainCallEach(fn, ...)
		if type(fn) ~= "function" then return end
		local results = { pcall(fn, ...) }
		if not results[1] then return end
		return unpack(results, 2, table.maxn(results))
	end
	function E:IsSecret() return false end
	function E:SafeEquals(a, b) return a == b end
	function E:RunOutOfCombat(fn, key)
		if world.combat then
			world.combatQueue[key or (#world.combatQueue + 1)] = fn
			return false
		end
		fn()
		return true
	end
	function E:RegisterEvent(event, handler, owner)
		world.handlers[event] = world.handlers[event] or {}
		world.handlers[event][owner or self] = handler
	end
	function E:UnregisterEvent(event, owner)
		if world.handlers[event] then world.handlers[event][owner or self] = nil end
	end
	function E:RegisterUnitEvent(event, _, handler, owner)
		world.unitHandlers[event] = world.unitHandlers[event] or {}
		world.unitHandlers[event][owner] = handler
		return true
	end
	function E:UnregisterUnitEvent(event, _, owner)
		if world.unitHandlers[event] then world.unitHandlers[event][owner] = nil end
	end
	function E:BlizzardAllowed() return true end
	function E:BlizzardNeedsReason() return "Turn on the loot window first" end
	function E:Plural(n, one, other) return n == 1 and one or other end
	function E:RefreshConfig() end
	function E:RegisterConvenience(info) world.conveniences[info.id] = info end
	E.BagCache = {
		BagIDs = function() return { 0, 1, 2, 3, 4 } end,
		GeneralSlots = function() return world.free, 20 end,
		ItemID = function(_, bag, slot)
			local item = world.bag[bag .. ":" .. slot]
			return item and item.itemID
		end,
		Items = function()
			local keys = {}
			for key in pairs(world.bag) do keys[#keys + 1] = key end
			table.sort(keys)
			local index = 0
			return function()
				index = index + 1
				local key = keys[index]
				if not key then return nil end
				local bag, slot = key:match("^(%d+):(%d+)$")
				local item = world.bag[key]
				return tonumber(bag), tonumber(slot), { itemID = item.itemID, hasLoot = item.hasLoot, isLocked = false,
					stackCount = item.count or 1 }
			end
		end,
		Info = function(_, bag, slot)
			local item = world.bag[bag .. ":" .. slot]
			return item and { itemID = item.itemID, hasLoot = item.hasLoot, isLocked = false, stackCount = item.count or 1 }
		end,
		RegisterCallback = function(_, owner, fn) world.bagCallbacks[owner] = fn end,
		UnregisterCallback = function(_, owner) world.bagCallbacks[owner] = nil end,
	}
	assert(loadstring("local E = ...\n" .. CVARS, "=Blizzard.lua CVars"))(E)

	M = { name = "Loot", title = "Loot", active = true, options = {
		{ type = "tab", label = "Loot window" }, { type = "toggle", key = "fastLoot", label = "Faster auto loot", desc = "x" },
		{ type = "tab", label = "Rolls" }, { type = "toggle", key = "rollKeep", label = "Keep after rolling", desc = "x" },
	} }
	M.db = Copy(assert(loadstring("return {\n" .. DEFAULTS .. "\n}", "=Loot.lua defaults"))())
	for key, value in pairs(settings or {}) do M.db[key] = Copy(value) end
	function M:Print(text) table.insert(world.printed, text) end
	function M:OnProfileChanged() if self.active then self:ApplyLootFilter() end end
	function E:GetModule(name) if name == "Loot" then return M end end
	assert(loadstring(FILTER, "=LootFilter.lua"))("EldoUI", E)
	M:ApplyLootFilter()
	return M
end

local function Snapshot() return EldoUIDB.cvarSnapshot and EldoUIDB.cvarSnapshot.autoLootDefault end

local function Count(list, value)
	local count = 0
	for _, entry in ipairs(list) do if entry == value then count = count + 1 end end
	return count
end

local function Has(list, value) return Count(list, value) > 0 end

---------------------------------------------------------------------------
-- Defaults and the options tab
---------------------------------------------------------------------------
do
	NewWorld()
	NewAddon()
	Is(M.db.openContainers, false, "Open containers is off by default")
	Is(M.db.skipLoot, false, "Never loot is off by default")
	Is(M.db.openWhat, "clams", "clams by default")
	Is(world.cvars.autoLootDefault, "1", "nothing changes the game's Auto Loot while both are off")
	Is(Snapshot(), nil, "no snapshot entry while off")
	local tab, rolls, acts = nil, nil, {}
	for index, option in ipairs(M.options) do
		if option.type == "tab" and option.label == "Loot filter" then tab = index end
		if option.type == "tab" and option.label == "Rolls" then rolls = index end
		if option.acts then acts[option.key] = true end
		if tab and not rolls and index > tab then
			if option.type ~= "header" and option.type ~= "description" then
				Check(type(option.desc) == "string" and option.desc ~= "", "every row has a desc: " .. tostring(option.key or option.label))
			end
			if option.key then
				Check(M.db[option.key] ~= nil, "every option key has a default: " .. tostring(option.key))
			end
		end
	end
	Check(tab ~= nil and rolls ~= nil and tab < rolls and tab > 1, "the Loot filter tab comes before Rolls")
	Check(acts.openContainers and acts.skipLoot, "both switches say they act for you")
end

---------------------------------------------------------------------------
-- Never loot
---------------------------------------------------------------------------
local LIST = { skipLoot = true, skipItems = { [6303] = true } }

do
	-- The game's Auto Loot is held off, and the player's own value kept.
	NewWorld()
	NewAddon(LIST)
	Is(world.cvars.autoLootDefault, "0", "Never loot holds the game's Auto Loot off")
	local entry = Snapshot()
	Check(entry and entry.owner == "Loot" and entry.value == "1" and entry.held, "the player's own value is kept")
	Is(M:PlayerAutoLoot(), true, "the player's own Auto Loot reads as on")

	-- A fishing catch: the fish stays, the pearl and the money are taken, the loot closes.
	OpenLoot({ Item(FISH), Item(PEARL, 2), Money() })
	Is(#world.lootCalls, 0, "nothing is taken inside LOOT_OPENED")
	Advance(1)
	Check(Has(world.lootCalls, 2) and Has(world.lootCalls, 3), "the pearl and the money are taken")
	Check(not Has(world.lootCalls, 1), "the listed fish is not taken")
	Is(world.closeCalls, 1, "the loot is closed once only the fish is left")
	Is(world.loot, nil, "the loot is over")
	Is(#world.printed, 0, "no chat line by default")

	-- Only listed items: closed at once, nothing taken.
	world.lootCalls, world.closeCalls = {}, 0
	OpenLoot({ Item(FISH) })
	Advance(1)
	Is(#world.lootCalls, 0, "only the fish: nothing taken")
	Is(world.closeCalls, 1, "only the fish: the loot closes")

	-- Shift: the game takes everything itself, EldoUI stands back.
	world.lootCalls, world.closeCalls, world.shift = {}, 0, true
	OpenLoot({ Item(FISH), Item(PEARL, 2) })
	Advance(1)
	Is(world.gameLooted, 2, "with Shift held the game takes everything, the fish too")
	Is(#world.lootCalls, 0, "with Shift held EldoUI takes nothing")
	Is(world.closeCalls, 0, "with Shift held EldoUI closes nothing")
	world.shift = false

	-- A container's contents are taken whole: it keeps what is left in it.
	world.lootCalls, world.closeCalls = {}, 0
	M.db.skipItems[5503] = true
	PutInBag(0, 1, 5523, function() return { Item(MEAT), Item(PEARL, 2) } end)
	OpenLoot(world.bag["0:1"].contents(), "0:1")
	Advance(1)
	Check(Has(world.lootCalls, 1) and Has(world.lootCalls, 2), "a clam's meat is taken although it is on the list")
	Is(world.bag["0:1"], nil, "the emptied clam is gone")
	M.db.skipItems[5503] = nil

	-- A slot waiting for a roll: left alone, and the loot stays open.
	world.lootCalls, world.closeCalls = {}, 0
	OpenLoot({ Item(FISH), Item(GREEN, 2, true) })
	Advance(1)
	Is(#world.lootCalls, 0, "a roll's slot is not taken")
	Is(world.closeCalls, 0, "with a roll in it the loot stays open")
	CloseLoot()

	-- Full bags: what could not be taken keeps the loot open, as with the game's auto loot.
	world.lootCalls, world.closeCalls, world.bagsFull = {}, 0, true
	OpenLoot({ Item(FISH), Item(PEARL, 2) })
	Advance(1)
	Check(Has(world.lootCalls, 2), "full bags: the pearl is tried")
	Is(world.closeCalls, 0, "full bags: the loot stays open")
	world.bagsFull = false
	CloseLoot()

	-- The chat line.
	world.lootCalls, world.closeCalls, M.db.skipNotice = {}, 0, true
	OpenLoot({ Item(FISH), Item(PEARL, 2) })
	Advance(1)
	Check(world.printed[1] and world.printed[1]:find("Raw Slitherskin Mackerel", 1, true) ~= nil,
		"Say what stayed behind names the fish: " .. tostring(world.printed[1]))
	M.db.skipNotice = false

	-- The player turns the game's Auto Loot on: EldoUI keeps looting for them.
	world.printed = {}
	world.cvars.autoLootDefault = "1"
	Fire("CVAR_UPDATE", "autoLootDefault", "1")
	Is(world.cvars.autoLootDefault, "0", "the game's Auto Loot goes back off")
	Is(Snapshot().value, "1", "the player's value stays on")
	Is(#world.printed, 1, "one chat line says why")
	world.cvars.autoLootDefault = "1"
	Fire("CVAR_UPDATE", "autoLootDefault", "1")
	Is(#world.printed, 1, "the line comes once")

	-- Off: the player's Auto Loot comes back.
	M.db.skipLoot = false
	M:OnProfileChanged()
	Is(world.cvars.autoLootDefault, "1", "Never loot off: the game's Auto Loot is back")
	Is(Snapshot(), nil, "Never loot off: no snapshot entry is left")
	world.lootCalls, world.gameLooted = {}, 0
	OpenLoot({ Item(FISH) })
	Advance(1)
	Is(world.gameLooted, 1, "Never loot off: the game takes the fish again")
	Is(#world.lootCalls, 0, "Never loot off: EldoUI takes nothing")
end

do
	-- Gray items with their switch; quality from the loot slot.
	NewWorld()
	NewAddon({ skipLoot = true, skipPoor = true })
	Is(world.cvars.autoLootDefault, "0", "Gray items too alone is enough to act")
	OpenLoot({ Item(GRAY, 0), Item(PEARL, 2) })
	Advance(1)
	Check(Has(world.lootCalls, 2) and not Has(world.lootCalls, 1), "the gray item stays, the pearl is taken")
	Is(world.closeCalls, 1, "and the loot closes")
end

do
	-- Master loot: only items under the threshold are taken; the rest is the master looter's.
	NewWorld()
	NewAddon(LIST)
	world.master, world.threshold = true, 2
	OpenLoot({ Item(GREEN, 2), Item(PEARL, 1), Item(FISH, 1) })
	Advance(1)
	Check(Has(world.lootCalls, 2), "master loot: an item under the threshold is taken")
	Check(not Has(world.lootCalls, 1), "master loot: an item at the threshold is left for the master looter")
	Is(world.closeCalls, 0, "master loot: the loot stays open for the master looter's item")
end

do
	-- Nothing to leave behind: the game's Auto Loot is not touched.
	NewWorld()
	NewAddon({ skipLoot = true })
	Is(world.cvars.autoLootDefault, "1", "an empty list without gray items changes nothing")
	Is(Snapshot(), nil, "an empty list keeps no snapshot")
	-- The first item on the list: now it acts.
	M.db.skipAdd = FISH
	M:OnProfileChanged()
	Check(M.db.skipItems[6303] == true and M.db.skipAdd == "", "an item link adds the item and clears the field")
	Is(world.cvars.autoLootDefault, "0", "the first item on the list holds Auto Loot off")
end

do
	-- A player who loots by hand: nothing changes, and the switch says why.
	NewWorld({ autoLootDefault = "0" })
	NewAddon(LIST)
	Is(world.cvars.autoLootDefault, "0", "Auto Loot off stays off")
	Is(Snapshot(), nil, "no snapshot for a player who loots by hand")
	Check(M:FilterBlockedReason() ~= nil, "the switch names what it needs")
	OpenLoot({ Item(FISH), Item(PEARL, 2) })
	Advance(1)
	Is(#world.lootCalls, 0, "looting by hand: EldoUI takes nothing")
	Is(world.closeCalls, 0, "looting by hand: EldoUI closes nothing")
	-- The player turns the game's Auto Loot on: Never loot starts without a reload.
	world.loot = nil
	world.cvars.autoLootDefault = "1"
	Fire("CVAR_UPDATE", "autoLootDefault", "1")
	Advance(0)
	Is(world.cvars.autoLootDefault, "0", "Auto Loot turned on: Never loot holds it off right away")
	Is(Snapshot() and Snapshot().value, "1", "and keeps the player's value on")
	Is(M:FilterBlockedReason(), nil, "and the switch no longer names a need")
	Is(#world.printed, 1, "one chat line says why the game's Auto Loot shows off")
end

do
	-- EldoUI's Game Settings window changed the game's Auto Loot: Never loot
	-- leaves it to that window until it is restored there.
	NewWorld()
	NewAddon()
	E:SetCVar("autoLootDefault", "0", "cvars")
	M.db.skipLoot, M.db.skipItems = true, { [6303] = true }
	M:OnProfileChanged()
	Is(world.cvars.autoLootDefault, "0", "the window's value stays")
	Is(Snapshot() and Snapshot().owner, "cvars", "the window keeps its entry")
	Check(tostring(M:FilterBlockedReason()):find("Game Settings", 1, true) ~= nil,
		"the switch names the Game Settings window: " .. tostring(M:FilterBlockedReason()))
	Is(M:FilterWanted(), false, "Never loot waits")
	-- Restored there: the player's own value comes back, and Never loot starts.
	E:RestoreCVar("autoLootDefault", "cvars")
	Fire("CVAR_UPDATE", "autoLootDefault", "1")
	Advance(0)
	Is(world.cvars.autoLootDefault, "0", "restored: Never loot holds Auto Loot off")
	Is(Snapshot() and Snapshot().owner, "Loot", "restored: the entry is the Loot module's now (its title names it)")
	Is(Snapshot() and Snapshot().value, "1", "restored: with the player's own value")
	OpenLoot({ Item(FISH), Item(PEARL, 2) })
	Advance(1)
	Check(Has(world.lootCalls, 2) and not Has(world.lootCalls, 1), "restored: the fish stays behind")
	-- Never loot off: the player's value comes back, and nothing watches the setting.
	M.db.skipLoot = false
	M:OnProfileChanged()
	Is(world.cvars.autoLootDefault, "1", "Never loot off: Auto Loot is back")
	Is(world.handlers.CVAR_UPDATE and next(world.handlers.CVAR_UPDATE), nil, "Never loot off: nothing watches the setting")
end

do
	-- A secure setting is never written.
	NewWorld()
	world.secure.autoLootDefault = true
	NewAddon(LIST)
	Is(world.cvars.autoLootDefault, "1", "a secure Auto Loot is left alone")
	Check(M:FilterBlockedReason() ~= nil, "and the switch says so")
end

do
	-- In combat the setting waits for the fight's end.
	NewWorld()
	world.combat = true
	NewAddon(LIST)
	Is(world.cvars.autoLootDefault, "1", "in combat Auto Loot is not changed yet")
	world.combat = false
	for _, fn in pairs(world.combatQueue) do fn() end
	Is(world.cvars.autoLootDefault, "0", "after combat it is held off")
end

do
	-- The module off: the player's Auto Loot comes back.
	NewWorld()
	NewAddon(LIST)
	M.active = false
	M:ApplyLootFilter()
	Is(world.cvars.autoLootDefault, "1", "module off: Auto Loot is back")
	-- A start that finds it held with Never loot off (another profile, or the module off).
	NewWorld()
	NewAddon(LIST)
	M.db.skipLoot = false
	Fire("PLAYER_ENTERING_WORLD")
	Is(world.cvars.autoLootDefault, "1", "a start with Never loot off gives Auto Loot back")
	Is(Snapshot(), nil, "and drops the entry")
end

do
	-- Held, but the player turned Auto Loot on without EldoUI (EldoUI off
	-- for a session, another PC: the setting is account-wide).
	NewWorld()
	NewAddon(LIST)
	Is(world.cvars.autoLootDefault, "0", "held off")
	world.cvars.autoLootDefault = "1" -- no CVAR_UPDATE reaches EldoUI
	Fire("PLAYER_ENTERING_WORLD")
	Is(world.cvars.autoLootDefault, "0", "the start holds it off again")
	Is(Snapshot() and Snapshot().value, "1", "with the player's value on")
	OpenLoot({ Item(FISH), Item(PEARL, 2) })
	Advance(1)
	Check(not Has(world.lootCalls, 1) and Has(world.lootCalls, 2), "and the fish stays behind again")
	-- The same through an option change.
	world.loot = nil
	world.cvars.autoLootDefault = "1"
	M:OnProfileChanged()
	Is(world.cvars.autoLootDefault, "0", "an option change holds it off again too")
	-- With Never loot off the start gives the player's value back.
	world.cvars.autoLootDefault = "1"
	M.db.skipLoot = false
	Fire("PLAYER_ENTERING_WORLD")
	Is(world.cvars.autoLootDefault, "1", "Never loot off: the player's Auto Loot stays on")
	Is(Snapshot(), nil, "Never loot off: no entry is left")
end

do
	-- In combat the hold waits; a Shift loot meanwhile is the player's own.
	NewWorld()
	world.combat = true
	NewAddon(LIST)
	Is(world.cvars.autoLootDefault, "1", "in combat: not held yet")
	world.shift = true
	OpenLoot({ Item(FISH), Item(PEARL, 2) })
	Advance(1)
	Is(#world.lootCalls, 0, "a Shift loot before the hold: EldoUI takes nothing")
	world.shift = false
end

do
	-- A slot whose type can't be read: the loot never closes over it.
	NewWorld()
	NewAddon(LIST)
	local real = GetLootSlotType
	GetLootSlotType = function(slot) if slot == 3 then error("unreadable") end return real(slot) end
	OpenLoot({ Item(FISH), Item(PEARL, 2), Item(Link(2589, "Linen Cloth")) })
	Advance(1)
	GetLootSlotType = real
	Check(not Has(world.lootCalls, 3), "the unreadable slot is not taken blindly")
	Is(world.closeCalls, 0, "and the loot stays open, the item is not lost")
	world.loot = nil
end

do
	-- Listed on the Conveniences page, off until ticked.
	NewWorld()
	NewAddon()
	local rows = world.conveniences
	Check(rows.openContainers and rows.openContainers.module == "Loot" and rows.openContainers.setting == "openContainers",
		"Open containers is a convenience of the Loot module")
	Check(rows.neverLoot and rows.neverLoot.module == "Loot" and rows.neverLoot.setting == "skipLoot",
		"Never loot is a convenience of the Loot module")
	for id, row in pairs(rows) do
		Check(type(row.desc) == "string" and row.desc:find("^Acts for you:") ~= nil, "its desc says it acts for you: " .. id)
		Check(M.db[row.setting] == false, "it is off by default: " .. id)
	end
	-- Turning either off always works on that page.
	NewWorld({ autoLootDefault = "0" })
	NewAddon({ skipLoot = true, skipItems = { [6303] = true }, openContainers = true, openBlocked = "1.60.1.71346" })
	Is(world.conveniences.neverLoot.blocked(), nil, "Never loot on: its row is never grayed")
	Is(world.conveniences.openContainers.blocked(), nil, "Open containers on: its row is never grayed")
	M.db.skipLoot, M.db.openContainers = false, false
	Check(world.conveniences.neverLoot.blocked() ~= nil, "Never loot off and unable to act: its row says why")
	Check(world.conveniences.openContainers.blocked() ~= nil, "Open containers off and blocked: its row says why")
end

---------------------------------------------------------------------------
-- The lists and the recent loot
---------------------------------------------------------------------------
do
	NewWorld()
	NewAddon({ skipLoot = true })
	OpenLoot({ Item(FISH), Item(PEARL, 2) })
	Advance(1)
	Check(M.recentLoot[1] ~= nil, "the loot is remembered for the options")
	local option
	for _, entry in ipairs(M.options) do if entry.key == "skipRecent" then option = entry end end
	local values = option.values()
	Check(values[6303] ~= nil and values[5498] ~= nil, "Add from your recent loot lists both items")
	M.db.skipRecent = 6303
	M:OnProfileChanged()
	Check(M.db.skipItems[6303] == true and M.db.skipRecent == "", "picking a recent item puts it on the list")
	Check(option.values()[6303] == nil, "a listed item leaves the recent choices")
	M.db.skipAdd = "Clam Meat"
	M:OnProfileChanged()
	Check(M.db.skipItems[5503] == true, "a known item name is added")
	M.db.skipAdd = "nonsense"
	M:OnProfileChanged()
	Check(world.printed[#world.printed] and world.printed[#world.printed]:find("nonsense", 1, true) ~= nil,
		"an unknown name says so")
	M.db.skipRemove = 6303
	M:OnProfileChanged()
	Is(M.db.skipItems[6303], nil, "Remove takes an item off the list")
	M.db.keepClosedAdd = "5524"
	M:OnProfileChanged()
	Is(M.db.keepClosed[5524], true, "Keep closed takes an item ID")
	M.db.keepClosedRemove = 5524
	M:OnProfileChanged()
	Is(M.db.keepClosed[5524], nil, "and lets it go again")
end

---------------------------------------------------------------------------
-- Open containers
---------------------------------------------------------------------------
local OPEN = { openContainers = true }

do
	-- Two clams: one at a time, the next after the first one's loot.
	NewWorld()
	Clam(0, 1)
	Clam(0, 2, 7973)
	NewAddon(OPEN)
	Is(#world.uses, 0, "nothing opens at once")
	Advance(0.7)
	Is(#world.uses, 1, "the first clam opens a moment later")
	Is(world.uses[1], "0:1", "the first clam in the bags")
	Is(world.bag["0:1"], nil, "the game's auto loot emptied it")
	Advance(5)
	Is(#world.uses, 2, "the second clam opens after the first one's loot")
	Is(world.uses[2], "0:2", "the second clam")
	Advance(10)
	Is(#world.uses, 2, "nothing more to open")
end

do
	-- Never two at once: a loot that is still open holds the next one back.
	NewWorld({ autoLootDefault = "0" })
	Clam(0, 1)
	Clam(0, 2)
	NewAddon(OPEN)
	Advance(0.7)
	Is(#world.uses, 1, "the first clam opens")
	BagsChanged()
	Advance(5)
	Is(#world.uses, 1, "its loot window is open (looting by hand): the second waits")
	LootSlot(1)
	LootSlot(2)
	Advance(2)
	Is(#world.uses, 2, "after the loot the second clam opens")
end

do
	-- When it must wait.
	NewWorld()
	Clam(0, 1)
	world.combat = true
	NewAddon(OPEN)
	Advance(2)
	Is(#world.uses, 0, "not in combat")
	world.combat = false
	Fire("PLAYER_REGEN_ENABLED")
	Advance(1)
	Is(#world.uses, 1, "after combat it opens")

	NewWorld()
	Clam(0, 1)
	world.channel = true
	NewAddon(OPEN)
	Advance(2)
	Is(#world.uses, 0, "not while fishing (channeling)")
	world.channel = false
	FireUnit("UNIT_SPELLCAST_CHANNEL_STOP", "player")
	Advance(1)
	Is(#world.uses, 1, "after the cast it opens")

	NewWorld()
	Clam(0, 1)
	world.interacting[5] = true
	NewAddon(OPEN)
	Advance(2)
	Is(#world.uses, 0, "not at a vendor: there the call would sell the clam")
	world.interacting[5] = nil
	world.windows.merchant = true
	BagsChanged()
	Advance(2)
	Is(#world.uses, 0, "not while the vendor window shows")
	world.windows.merchant = nil
	Fire("MERCHANT_CLOSED")
	Advance(1)
	Is(#world.uses, 1, "after the vendor it opens")

	NewWorld()
	Clam(0, 1)
	world.free = 0
	NewAddon(OPEN)
	Advance(2)
	Is(#world.uses, 0, "not without a free bag slot")

	NewWorld()
	Clam(0, 1)
	world.loot = { slots = { Item(FISH) } }
	NewAddon(OPEN)
	Advance(2)
	Is(#world.uses, 0, "not while a loot is open")

	NewWorld()
	Clam(0, 1)
	world.dead = true
	NewAddon(OPEN)
	Advance(2)
	Is(#world.uses, 0, "not while dead")
end

do
	-- Clams only, or every container; never a locked box or the Keep closed list.
	local function Bags()
		PutInBag(0, 1, 6307, function() return { Item(FISH) } end)   -- Message in a Bottle
		PutInBag(0, 2, 4632, function() return { Money() } end)      -- Ornate Bronze Lockbox, locked
		world.tooltips["0:2"] = { "Ornate Bronze Lockbox", "Locked" }
		PutInBag(0, 3, 4633, function() return { Money() } end)      -- Heavy Bronze Lockbox, picked
		world.tooltips["0:3"] = { "Heavy Bronze Lockbox" }
		PutInBag(0, 4, 2589, nil, false)                             -- Linen Cloth
		Clam(0, 5, 5524)
	end
	NewWorld()
	Bags()
	NewAddon({ openContainers = true, keepClosed = { [5524] = true } })
	Advance(20)
	Is(#world.uses, 0, "clams only: the bottle and the boxes stay, the clam is kept closed")

	NewWorld()
	Bags()
	NewAddon({ openContainers = true, openWhat = "all" })
	Advance(30)
	Check(Has(world.uses, "0:1"), "every container: the bottle opens")
	Check(not Has(world.uses, "0:2"), "every container: the locked box stays shut")
	Check(Has(world.uses, "0:3"), "every container: the picked box opens")
	Check(not Has(world.uses, "0:4"), "every container: cloth is no container")
	Check(Has(world.uses, "0:5"), "every container: the clam opens")

	-- No tooltip to tell: a box with a lock stays shut.
	NewWorld()
	PutInBag(0, 1, 4633, function() return { Money() } end)
	NewAddon({ openContainers = true, openWhat = "all" })
	local tips = C_TooltipInfo
	C_TooltipInfo = nil
	Advance(10)
	C_TooltipInfo = tips
	Is(#world.uses, 0, "without a tooltip a box with a lock stays shut")
end

do
	-- Its contents don't fit: one more try a while later, then only with a
	-- slot more free. (The game's auto loot sends no LOOT_OPENED, so this
	-- loot counts as one the game did not mark as the clam's.)
	NewWorld()
	Clam(0, 1)
	world.bagsFull = true
	NewAddon(OPEN)
	Advance(2)
	Is(#world.uses, 1, "the clam opens")
	Check(world.loot ~= nil, "nothing fit: the loot stays open, as with the game's auto loot")
	Advance(20)
	Is(#world.uses, 1, "while it is open nothing else opens")
	CloseLoot() -- the player closes it
	Check(world.bag["0:1"] ~= nil, "the clam keeps its contents")
	Advance(5)
	BagsChanged()
	Advance(5)
	Is(#world.uses, 1, "it is not opened again right away")
	Advance(15)
	Is(#world.uses, 2, "one more try a while later, by itself")
	CloseLoot()
	Advance(60)
	BagsChanged()
	Advance(60)
	Is(#world.uses, 2, "then it is not opened again and again")
	world.bagsFull = false
	world.free = 11
	BagsChanged()
	Advance(2)
	Is(#world.uses, 3, "with a slot more free it is tried again")

	-- Under Never loot the game marks the loot as the clam's (LOOT_OPENED):
	-- contents that don't fit wait for a free slot without the extra try.
	NewWorld()
	Clam(0, 1)
	world.bagsFull = true
	NewAddon({ openContainers = true, skipLoot = true, skipItems = { [6303] = true } })
	Advance(2)
	Is(#world.uses, 1, "Never loot: the clam opens")
	CloseLoot()
	Advance(60)
	BagsChanged()
	Advance(60)
	Is(#world.uses, 1, "Never loot: contents that don't fit are not tried again with the same free slots")

	-- The call shows no loot at all: one more try, then not again.
	NewWorld()
	Clam(0, 1)
	world.ignoreUse = true
	NewAddon(OPEN)
	Advance(2)
	Is(#world.uses, 1, "the clam is tried")
	Advance(10)
	Is(#world.uses, 1, "no loot came: not tried again right away")
	Advance(20)
	Is(#world.uses, 2, "one more try a while later")
	Advance(60)
	BagsChanged()
	Advance(60)
	Is(#world.uses, 2, "no loot again: not tried again with the same free slots")
end

do
	-- A stack of clams in one slot: one after another, all of them.
	NewWorld()
	Clam(0, 1, 5523, 3)
	NewAddon(OPEN)
	Advance(1.3)
	Is(#world.uses, 3, "one right after another: a stack with one fewer counts as opened")
	Advance(10)
	Is(#world.uses, 3, "a stack of three opens three times")
	Is(world.bag["0:1"], nil, "and the slot is empty")

	-- The bags show the emptied clam only a second after its loot: no mark
	-- stays, and a new clam in the same slot opens.
	NewWorld()
	world.lateBags = 1
	Clam(0, 1)
	NewAddon(OPEN)
	Advance(3)
	Is(#world.uses, 1, "late bags: the clam opens")
	Is(world.bag["0:1"], nil, "late bags: the slot is empty")
	world.lateBags = nil
	Clam(0, 1)
	BagsChanged()
	Advance(1)
	Is(#world.uses, 2, "late bags: the next clam in the same slot opens")
	-- The same with a stack.
	NewWorld()
	world.lateBags = 1
	Clam(0, 1, 5523, 2)
	NewAddon(OPEN)
	Advance(10)
	Is(#world.uses, 2, "late bags: a stack of two opens twice")
end

do
	-- Between two fishing casts: the clam opens right after the bobber's loot.
	NewWorld()
	Clam(0, 1)
	world.channel = true
	NewAddon(OPEN)
	Advance(2)
	Is(#world.uses, 0, "fishing: the clam waits")
	world.channel = false
	FireUnit("UNIT_SPELLCAST_CHANNEL_STOP", "player")
	OpenLoot({ Item(FISH) }) -- the bobber, taken by the game's auto loot
	Advance(0.4)
	Is(#world.uses, 1, "the clam opens right after the bobber's loot, before the next cast")
	-- A cast that ended without a loot yet: it waits for the bobber a moment.
	NewWorld()
	Clam(0, 1)
	world.channel = true
	NewAddon(OPEN)
	Advance(2)
	world.channel = false
	FireUnit("UNIT_SPELLCAST_CHANNEL_STOP", "player")
	BagsChanged()
	Advance(0.4)
	Is(#world.uses, 0, "right after a cast without its loot the clam waits")
	Advance(0.4)
	Is(#world.uses, 1, "then it opens")
end

do
	-- A corpse looted while a clam is tried: its loot is not the clam's.
	NewWorld()
	Clam(0, 1)
	world.ignoreUse = true -- the clam shows no loot
	NewAddon({ openContainers = true, skipLoot = true, skipItems = { [6303] = true } })
	Advance(1)
	Is(#world.uses, 1, "the clam is tried")
	OpenLoot({ Item(FISH), Item(PEARL, 2) }) -- a corpse, by Never loot
	Advance(1)
	Check(not Has(world.lootCalls, 1), "the corpse's listed fish stays behind")
	Check(Has(world.lootCalls, 2), "the corpse's pearl is taken")
	Advance(2.5)
	Is(#world.uses, 1, "the clam's try ends without loot")
	Advance(25)
	Is(#world.uses, 2, "and gets its one more try, not the mark of a full bag")
end

do
	-- The game blocks the call: it stops, once, on this build only.
	NewWorld()
	Clam(0, 1)
	Clam(0, 2)
	world.blockUse = true
	NewAddon(OPEN)
	Advance(2)
	Is(#world.uses, 1, "one try")
	Check(M:OpenBlocked(), "blocked on this build")
	Is(M.db.openBlocked, "1.60.1.71346", "the build is kept")
	Is(#world.printed, 1, "one chat line says so")
	BagsChanged()
	Advance(30)
	Is(#world.uses, 1, "no more tries")
	world.build = "71400"
	Check(not M:OpenBlocked(), "a new game build tries again")

	-- Another blocked call of EldoUI outside the call changes nothing.
	NewWorld()
	Clam(0, 1)
	world.ignoreUse = true
	NewAddon(OPEN)
	Advance(1)
	Is(#world.uses, 1, "the clam is tried")
	Fire("ADDON_ACTION_FORBIDDEN", "EldoUI", "UNKNOWN()")
	Check(not M:OpenBlocked(), "a block outside the call is not the clam's")
	Fire("ADDON_ACTION_BLOCKED", "OtherAddon", "UseContainerItem()")
	Check(not M:OpenBlocked(), "another addon's block is not EldoUI's")
end

do
	-- Never loot and Open containers together: a clam is emptied whole.
	NewWorld()
	Clam(0, 1)
	NewAddon({ openContainers = true, skipLoot = true, skipItems = { [5503] = true, [6303] = true } })
	Is(world.cvars.autoLootDefault, "0", "Never loot holds Auto Loot off")
	Advance(2)
	Is(#world.uses, 1, "the clam opens")
	Check(Has(world.lootCalls, 1) and Has(world.lootCalls, 2), "EldoUI takes the meat and the pearl")
	Is(world.bag["0:1"], nil, "the clam is gone, not kept with the meat inside")
	-- Off: no events, nothing opens.
	M.db.openContainers = false
	M:OnProfileChanged()
	Clam(0, 2)
	BagsChanged()
	Advance(5)
	Is(#world.uses, 1, "Open containers off: nothing opens")
end

print(("%d checks passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
