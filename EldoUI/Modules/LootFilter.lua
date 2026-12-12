-- EldoUI Loot, second part: open containers and leave items behind.
-- Settings on the Loot page, tab "Loot filter". Both act for the player,
-- so both are off until the player turns them on. Nothing opens and the
-- game's Auto Loot setting never changes in combat.
--
-- Open containers (openContainers): clams, or every container the game
-- marks "<Right Click to Open>" (openWhat = "all"), are opened from the
-- bags one at a time (C_Container.UseContainerItem). Only out of combat,
-- alive, with no loot open, while not casting or channeling (a fishing
-- cast waits for its end and its loot), with nothing on the cursor, with
-- a free bag slot, and never while a vendor, bank, mailbox, trade,
-- auction house or guild bank is open: there the same call would sell,
-- store, attach or trade the item. Locked boxes and items on the "Keep
-- closed" list stay shut. Between two fishing casts the next clam opens
-- right after the loot closed. A container that is still there after its
-- loot (no room for what is in it) is tried again only once a bag slot
-- more is free or its stack changed; one that showed no loot gets one more
-- try a while later. Should the game block the call, it stops, says so
-- once, and stays off on that client build (openBlocked).
--
-- Never loot (skipLoot): items on the list, and with "Gray items too"
-- every gray item, stay where they are: in the bobber, on the corpse, in
-- the herb or the vein. With the game's Auto Loot the client takes every
-- item itself, before an addon could choose, so while this is on EldoUI
-- switches the game's Auto Loot setting off (E:SetCVar, owner "Loot";
-- the player's own value is kept and comes back when this goes off, the
-- module goes off or another profile has it off; the setting is
-- account-wide, so a "1" found while EldoUI holds it is the player's own,
-- turned on without EldoUI) and does the auto loot itself: on LOOT_OPENED
-- it takes every other slot (LootSlot, one per short tick, as Faster auto
-- loot) and closes the loot once only the items left behind remain.
-- Always taken: money, currencies and what is in a container (a clam
-- keeps what you leave in it, so it would stay in the bags). Never
-- touched: a slot waiting for a roll, a slot that can't be read, and
-- under master loot the items the master looter hands out. Holding the
-- auto loot key (Shift) makes the game take everything itself, the listed
-- items too; looting by hand isn't possible meanwhile. A player who loots
-- by hand (the game's Auto Loot off) gets nothing changed. The loot
-- window, Faster auto loot and the toasts see a normal loot.
--
-- What the loot windows of this session held (M.recentLoot, newest first)
-- fills the option "Add from your recent loot".
--
-- Written for EldoUI; no code from other addons.
local addonName, E = ...
local L = E.L

local M = E:GetModule("Loot")
if not M then return end

local Plain, PlainCall = E.Plain, E.PlainCall

local LOOT_ID = "loot-window"
-- The owner is the module's name, so EldoUI's Game Settings window names it.
local CVAR, CVAR_OWNER = "autoLootDefault", "Loot"
local TICK = 0.03         -- one LootSlot per tick, as Faster auto loot (the server's flood guard)
local OPEN_DELAY = 0.6    -- seconds after a cast ended (its loot may still come) or a window closed
local QUICK_DELAY = 0.25  -- seconds after a loot closed or the bags changed: between two fishing casts
local RETRY = 20          -- seconds before a container that showed no loot gets its one more try
local OPEN_TIMEOUT = 3    -- seconds a container gets to show its loot
local STALE = 30          -- seconds after which an open whose loot never ended is given up
local RECENT_MAX = 20     -- items kept for "Add from your recent loot"

-- The clams of WoW: Forever, all marked "has loot" (client tables of
-- build 1.60.1.71346).
M.CLAMS = {
	[5523] = true,  -- Small Barnacled Clam
	[5524] = true,  -- Thick-shelled Clam
	[7973] = true,  -- Big-mouth Clam
	[15874] = true, -- Soft-shelled Clam
}

-- Containers with a lock (ItemSparse LockID, same build): skipped when the
-- tooltip can't say whether this one is still locked.
M.LOCKABLE = {
	[3746] = true, [4632] = true, [4633] = true, [4634] = true, [4636] = true, [4637] = true,
	[4638] = true, [5758] = true, [5759] = true, [5760] = true, [6354] = true, [6355] = true,
	[7209] = true, [7868] = true, [12033] = true, [13875] = true, [13918] = true, [16882] = true,
	[16883] = true, [16884] = true, [16885] = true, [208838] = true, [227937] = true, [241233] = true,
}

-- Interactions in which C_Container.UseContainerItem does something else
-- with the item than opening it.
local INTERACTIONS = { "Merchant", "Banker", "MailInfo", "Auctioneer", "GuildBanker", "TradePartner",
	"VoidStorageBanker", "AccountBanker", "ItemUpgrade" }
local WINDOWS = { "MerchantFrame", "BankFrame", "MailFrame", "TradeFrame", "AuctionHouseFrame", "AuctionFrame",
	"GuildBankFrame" }

local function ItemIDFromLink(link)
	link = Plain(link)
	if type(link) ~= "string" then return nil end
	return tonumber(link:match("item:(%d+)"))
end

local function ItemName(itemID)
	local name = C_Item and PlainCall(C_Item.GetItemNameByID, itemID)
	if type(name) ~= "string" or name == "" then name = C_Item and PlainCall(C_Item.GetItemInfo, itemID) end
	if type(name) == "string" and name ~= "" then return name end
	return L["Item %d"]:format(itemID)
end

-- An item ID, an item link, or the name of an item the client knows.
function M.ParseLootItem(text)
	text = strtrim(tostring(text or ""))
	if text == "" then return nil end
	local id = tonumber(text) or tonumber(text:match("item:(%d+)"))
	if id then return id end
	id = C_Item and PlainCall(C_Item.GetItemInfoInstant, text)
	return type(id) == "number" and id or nil
end

local function Count(list)
	local count = 0
	for _ in pairs(list or {}) do count = count + 1 end
	return count
end

---------------------------------------------------------------------------
-- The lists: Never loot and Keep closed (option inputs and selects)
---------------------------------------------------------------------------
M.recentLoot = {} -- item IDs from this session's loot windows, newest first

local function AddInput(db, inputKey, list)
	local text = strtrim(tostring(db[inputKey] or ""))
	db[inputKey] = ""
	if text == "" then return end
	local id = M.ParseLootItem(text)
	if id then
		list[id] = true
	else
		M:Print(L["%q is not an item ID, link or known item name."]:format(text))
	end
end

local function RemoveInput(db, inputKey, list)
	local id = tonumber(db[inputKey])
	db[inputKey] = ""
	if id then list[id] = nil end
end

function M:ApplyFilterInputs()
	local db = self.db
	if not db then return end
	if type(db.skipItems) ~= "table" then db.skipItems = {} end
	if type(db.keepClosed) ~= "table" then db.keepClosed = {} end
	AddInput(db, "skipAdd", db.skipItems)
	local recent = tonumber(db.skipRecent)
	db.skipRecent = ""
	if recent then db.skipItems[recent] = true end
	RemoveInput(db, "skipRemove", db.skipItems)
	AddInput(db, "keepClosedAdd", db.keepClosed)
	RemoveInput(db, "keepClosedRemove", db.keepClosed)
end

local function ListValues(list)
	local values = {}
	for id in pairs(list or {}) do values[id] = ItemName(id) end
	return values
end

local function RecordRecent(itemID)
	local list = M.recentLoot
	for index = #list, 1, -1 do
		if list[index] == itemID then table.remove(list, index) end
	end
	table.insert(list, 1, itemID)
	while #list > RECENT_MAX do table.remove(list) end
end

local function RecordLoot()
	local count = PlainCall(GetNumLootItems)
	if type(count) ~= "number" then return end
	for slot = 1, count do
		local id = ItemIDFromLink(PlainCall(GetLootSlotLink, slot))
		if id then RecordRecent(id) end
	end
end

---------------------------------------------------------------------------
-- Never loot: EldoUI does the auto loot while the game's is held off
---------------------------------------------------------------------------
local filterOwner, recentOwner, loginOwner = {}, {}, {}
local take = {}       -- the loot being taken: slot, ticker, ran, fromItem, master, threshold, left
local lootGeneration = 0
local cvarTold = false

-- EldoUI holds the game's Auto Loot off, and the player's own value.
local function Holding()
	local snapshot = E:GetCVarSnapshot()
	local entry = type(snapshot) == "table" and snapshot[CVAR]
	if type(entry) == "table" and entry.owner == CVAR_OWNER and entry.held then return true, entry end
	return false
end
M.LootFilterHolding = Holding

-- Another part of EldoUI changed the game's Auto Loot (the game settings
-- page): Never loot leaves it to that part.
local function OtherOwner()
	local snapshot = E:GetCVarSnapshot()
	local entry = type(snapshot) == "table" and snapshot[CVAR]
	return type(entry) == "table" and entry.owner ~= CVAR_OWNER
end

-- The player's own Auto Loot: the game's setting, or the value EldoUI
-- keeps for them while it holds the setting off.
function M:PlayerAutoLoot()
	local holding, entry = Holding()
	if holding then return entry.value == "1" end
	return C_CVar ~= nil and PlainCall(C_CVar.GetCVar, CVAR) == "1"
end

local function HasRules(db)
	return db ~= nil and (db.skipPoor == true or (type(db.skipItems) == "table" and next(db.skipItems) ~= nil))
end

-- Why Never loot can't work now, or nil.
function M:FilterBlockedReason()
	if not E:BlizzardAllowed(LOOT_ID) then return E:BlizzardNeedsReason(LOOT_ID) end
	if E:CVarSecure(CVAR) then return L["The game keeps its Auto Loot setting from addons on this client."] end
	if OtherOwner() then return L["EldoUI's Game Settings window changed the game's Auto Loot. Restore it there first."] end
	if not self:PlayerAutoLoot() then return L["Needs the game's Auto Loot (game options, Controls)."] end
end

function M:FilterWanted()
	local db = self.db
	return self.active and db and db.skipLoot and HasRules(db) and E:BlizzardAllowed(LOOT_ID)
		and not E:CVarSecure(CVAR) and not OtherOwner() and self:PlayerAutoLoot() and true or false
end

local function StopTake()
	if take.ticker then take.ticker:Cancel() end
	take.ticker, take.slot = nil, nil
end

local function MasterLootOn()
	local party = C_PartyInfo
	if not (party and party.GetLootMethod) then return false end
	local method = PlainCall(party.GetLootMethod)
	local master = Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter or 2
	return method ~= nil and method == master
end

-- One loot slot: "take", "leave", "wait" (a roll, the master looter's
-- item, or a state that can't be read) or nil (empty).
function M:LootVerdict(slot, fromItem, master, threshold)
	local types = Enum and Enum.LootSlotType
	local slotType = PlainCall(GetLootSlotType, slot)
	if slotType == nil then return "wait" end -- unreadable: never closed over it
	if slotType == (types and types.None or 0) then return nil end
	local ok, _, _, _, currencyID, quality, locked = pcall(GetLootSlotInfo, slot)
	if not ok or E:IsSecret(locked) or locked then return "wait" end
	currencyID, quality = Plain(currencyID), Plain(quality)
	if slotType ~= (types and types.Item or 1) or currencyID then return "take" end -- money, currency
	if master and not (type(quality) == "number" and type(threshold) == "number" and quality < threshold) then
		return "wait"
	end
	if fromItem then return "take" end -- a container keeps what is left in it
	local id = ItemIDFromLink(PlainCall(GetLootSlotLink, slot))
	if not id then return "take" end
	local db = self.db
	if type(db.skipItems) == "table" and db.skipItems[id] then return "leave" end
	local poor = Enum and Enum.ItemQuality and Enum.ItemQuality.Poor or 0
	if db.skipPoor and quality == poor then return "leave" end
	return "take"
end

-- Only items left behind remain: the loot closes. Anything still to take
-- (bags full, a Bind on Pickup question) or waiting for a roll keeps it open.
function M:CloseIfOnlyLeft()
	if take.slot or not take.ran then return end
	local count = PlainCall(GetNumLootItems)
	if type(count) ~= "number" or count < 1 then return end
	local left = false
	for slot = 1, count do
		local verdict = self:LootVerdict(slot, take.fromItem, take.master, take.threshold)
		if verdict == "take" or verdict == "wait" then return end
		if verdict == "leave" then left = true end
	end
	if left then CloseLoot() end
end

local function Notice()
	if not (M.db.skipNotice and take.left and #take.left > 0) then return end
	M:Print(L["Left behind: %s"]:format(table.concat(take.left, ", ")))
end

function M:TakeStep()
	while take.slot and take.slot >= 1 do
		local slot = take.slot
		take.slot = slot - 1
		local verdict = self:LootVerdict(slot, take.fromItem, take.master, take.threshold)
		if verdict == "take" then
			LootSlot(slot)
			return
		elseif verdict == "leave" then
			local link = PlainCall(GetLootSlotLink, slot)
			if type(link) == "string" then take.left[#take.left + 1] = link end
		end
	end
	StopTake()
	Notice()
	self:CloseIfOnlyLeft()
end

-- Every slot but the ones left behind: the first now, the rest one per tick.
function M:TakeLoot()
	StopTake()
	local count = PlainCall(GetNumLootItems)
	if type(count) ~= "number" or count < 1 then return end
	take.ran, take.left, take.slot = true, {}, count
	take.master = MasterLootOn()
	local threshold = rawget(_G, "GetLootThreshold")
	take.threshold = take.master and PlainCall(threshold) or nil
	self:TakeStep()
	if take.slot then take.ticker = C_Timer.NewTicker(TICK, function() M:TakeStep() end) end
end

local function OnLootOpened(_, _, autoLoot, fromItem)
	lootGeneration = lootGeneration + 1
	StopTake()
	take.ran = false
	-- true: the game loots itself (the auto loot key was held). Not held
	-- yet (combat delays it): the game still loots, a Shift loot is by hand.
	if Plain(autoLoot) ~= false or not M:FilterWanted() or not Holding() then return end
	-- The game's flag; only a client without it counts the container being opened.
	fromItem = Plain(fromItem)
	if type(fromItem) == "boolean" then take.fromItem = fromItem else take.fromItem = M.openingContainer ~= nil end
	local generation = lootGeneration
	-- On the next frame: the loot windows set up their rows first.
	C_Timer.After(0, function()
		if generation == lootGeneration and M:FilterWanted() and Holding() then M:TakeLoot() end
	end)
end

local function OnSlotCleared()
	if take.ran then M:CloseIfOnlyLeft() end
end

local function OnLootClosed()
	lootGeneration = lootGeneration + 1
	StopTake()
	take.ran, take.left = false, nil
end

-- The player turned the game's Auto Loot on while EldoUI holds it: that
-- is their own value now, and EldoUI keeps looting for them.
local function TellCVar()
	if cvarTold then return end
	cvarTold = true
	M:Print(L["EldoUI loots for you while Never loot is on, so the game's Auto Loot stays off. Turn Never loot off in the Loot settings to give it back."])
end

-- Switched on but waiting: the game's Auto Loot is off, or EldoUI's Game
-- Settings window holds it. A change to it starts Never loot without a
-- reload, a moment later (a restore drops its entry after writing).
local recheck = false
local function Recheck()
	if recheck then return end
	recheck = true
	C_Timer.After(0, function()
		recheck = false
		if not M.active then return end
		local was = Holding()
		M:ApplyNeverLoot()
		if not was and Holding() then TellCVar() end
		E:RefreshConfig()
	end)
end

local function OnCVarUpdate(_, _, name)
	if Plain(name) ~= CVAR then return end
	local holding, entry = Holding()
	if not holding then Recheck() return end
	if PlainCall(C_CVar.GetCVar, CVAR) ~= "1" then return end
	entry.value = "1"
	E:RunOutOfCombat(function()
		if Holding() and M:FilterWanted() then pcall(C_CVar.SetCVar, CVAR, "0") end
	end, "LootFilter:cvar")
	TellCVar()
end

-- Never loot is switched on and could act once the game's Auto Loot allows it.
local function Waiting(self)
	local db = self.db
	return self.active and db and db.skipLoot and HasRules(db) and E:BlizzardAllowed(LOOT_ID)
		and not E:CVarSecure(CVAR) and true or false
end

function M:ApplyNeverLoot()
	if self:FilterWanted() then
		-- Also when held: the setting is account-wide, so it can be on again
		-- (turned on while EldoUI was off, or on a PC without it). The kept
		-- value is the player's "on" either way: EldoUI only holds it then.
		if not Holding() or PlainCall(C_CVar.GetCVar, CVAR) ~= "0" then
			E:RunOutOfCombat(function()
				if M:FilterWanted() then E:SetCVar(CVAR, "0", CVAR_OWNER) end
			end, "LootFilter:cvar")
		end
		E:RegisterEvent("LOOT_OPENED", OnLootOpened, filterOwner)
		E:RegisterEvent("LOOT_SLOT_CLEARED", OnSlotCleared, filterOwner)
		E:RegisterEvent("LOOT_CLOSED", OnLootClosed, filterOwner)
		E:RegisterEvent("CVAR_UPDATE", OnCVarUpdate, filterOwner)
	else
		for _, event in ipairs({ "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "CVAR_UPDATE" }) do
			E:UnregisterEvent(event, filterOwner)
		end
		StopTake()
		take.ran = false
		-- The player's own Auto Loot comes back (out of combat).
		if Holding() then E:RestoreCVar(CVAR, CVAR_OWNER) end
		if Waiting(self) then E:RegisterEvent("CVAR_UPDATE", OnCVarUpdate, filterOwner) end
	end
end

-- After the start: a profile or character with Never loot off (or the
-- Loot module off, so nothing above runs) gets the player's Auto Loot
-- back, and one with it on holds it off again if it was turned on meanwhile.
E:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	if Holding() then M:ApplyNeverLoot() end
end, loginOwner)

---------------------------------------------------------------------------
-- Open containers
---------------------------------------------------------------------------
local openOwner = {}
-- timer (and due), current { bag, slot, id, key, count, free, at, timer, looted, closed },
-- stuck[key] = { free, count, tries, retryAt } for a container that did not open,
-- castEnd and lootAt: when the player's last cast ended and the last loot showed.
local open = { stuck = {}, castEnd = 0, lootAt = 0 }
local calling = false -- inside the UseContainerItem call: a block event then is its answer

local function StackCount(info)
	local count = type(info) == "table" and Plain(info.stackCount)
	return type(count) == "number" and count or nil
end

local function BuildKey()
	local version, build = E.PlainCallEach(GetBuildInfo)
	return tostring(version or "?") .. "." .. tostring(build or "?")
end

function M:OpenBlocked()
	local blocked = self.db and self.db.openBlocked
	return type(blocked) == "string" and blocked ~= "" and blocked == BuildKey()
end

function M:OpenWanted()
	return self.active and self.db and self.db.openContainers and not self:OpenBlocked() and true or false
end

local function FreeSlots()
	local bags = E.BagCache:BagIDs()
	local free = E.BagCache:GeneralSlots(bags)
	return type(free) == "number" and free or 0
end

local function WindowOpen()
	local manager = C_PlayerInteractionManager
	local kinds = Enum and Enum.PlayerInteractionType
	if manager and type(manager.IsInteractingWithNpcOfType) == "function" and kinds then
		for _, name in ipairs(INTERACTIONS) do
			local kind = kinds[name]
			if kind ~= nil and PlainCall(manager.IsInteractingWithNpcOfType, kind) == true then return true end
		end
	end
	for _, name in ipairs(WINDOWS) do
		local frame = rawget(_G, name)
		if type(frame) == "table" and type(frame.IsShown) == "function" and PlainCall(frame.IsShown, frame) == true then
			return true
		end
	end
	return false
end

-- Why no container may open right now, or nil.
function M.OpenBusy()
	if InCombatLockdown() then return "combat" end
	if PlainCall(UnitIsDeadOrGhost, "player") then return "dead" end
	local loot = PlainCall(GetNumLootItems)
	if type(loot) ~= "number" or loot > 0 then return "loot" end
	if PlainCall(UnitCastingInfo, "player") ~= nil or PlainCall(UnitChannelInfo, "player") ~= nil then return "cast" end
	if PlainCall(CursorHasItem) or PlainCall(rawget(_G, "SpellIsTargeting")) then return "cursor" end
	if WindowOpen() then return "window" end
end

-- true: the tooltip says the box is locked; nil: no tooltip to tell.
local function TooltipLocked(bag, slot)
	local tips = C_TooltipInfo
	local locked = rawget(_G, "LOCKED")
	if not (tips and type(tips.GetBagItem) == "function") or type(locked) ~= "string" then return nil end
	local data = PlainCall(tips.GetBagItem, bag, slot)
	if type(data) ~= "table" or (canaccesstable and not canaccesstable(data)) or type(data.lines) ~= "table" then return nil end
	for _, line in ipairs(data.lines) do
		if type(line) == "table" and Plain(line.leftText) == locked then return true end
	end
	return false
end

-- The next container to open: bag, slot, item ID, key, stack count. nil when none.
function M:NextContainer()
	local db = self.db
	local free = FreeSlots()
	local now = GetTime()
	for bag, slot, info in E.BagCache:Items() do
		local id = Plain(info.itemID)
		if type(id) == "number" and not Plain(info.isLocked) and not (db.keepClosed and db.keepClosed[id]) then
			local all = db.openWhat == "all"
			local want = self.CLAMS[id] == true or (all and Plain(info.hasLoot) == true)
			local key = bag .. ":" .. slot .. ":" .. id
			local count = StackCount(info)
			local stuck = open.stuck[key]
			-- Another stack in the slot, or a slot more free: it may open now.
			if stuck and (stuck.count ~= count or free > stuck.free) then open.stuck[key], stuck = nil, nil end
			if stuck and stuck.retryAt and now >= stuck.retryAt then stuck = nil end
			if want and not stuck then
				local locked = false
				if all and not self.CLAMS[id] then
					locked = TooltipLocked(bag, slot)
					if locked == nil then locked = self.LOCKABLE[id] == true end
				end
				if not locked then return bag, slot, id, key, count end
			end
		end
	end
end

-- A slot that no longer holds that stack (its loot came late, it moved,
-- it was used): its mark goes.
local function PruneStuck()
	for key, stuck in pairs(open.stuck) do
		local bag, slot, id = key:match("^(%-?%d+):(%d+):(%d+)$")
		local info = bag and E.BagCache:Info(tonumber(bag), tonumber(slot))
		if not info or Plain(info.itemID) ~= tonumber(id) or StackCount(info) ~= stuck.count then
			open.stuck[key] = nil
		end
	end
end

-- reason: nil (it opened), "full" (its contents did not fit) or "noloot".
-- No loot gets one more try after RETRY seconds; after that, as "full",
-- only a slot more free or another stack tries it again.
local function EndAttempt(reason)
	local current = open.current
	if not current then return end
	if current.timer then current.timer:Cancel() end
	if reason then
		local before = open.stuck[current.key]
		local tries = (before and before.tries or 0) + 1
		local retry = reason == "noloot" and tries < 2
		open.stuck[current.key] = { free = current.free, count = current.count, tries = tries,
			retryAt = retry and GetTime() + RETRY or nil }
		if retry then
			if open.retry then open.retry:Cancel() end
			open.retry = C_Timer.NewTimer(RETRY + 0.05, function()
				open.retry = nil
				M:ScheduleOpen(0)
			end)
		end
	end
	open.current = nil
	M.openingContainer = nil
end

-- No loot within OPEN_TIMEOUT: the container did not open.
local function StartTimeout(current)
	current.timer = C_Timer.NewTimer(OPEN_TIMEOUT, function()
		if open.current == current and not current.looted then EndAttempt("noloot") end
		M:ScheduleOpen()
	end)
end

-- The container's loot ended: gone from its slot, or one fewer in its stack.
local function Opened(current)
	local info = E.BagCache:Info(current.bag, current.slot)
	if not info or Plain(info.itemID) ~= current.id then return true end
	local count = StackCount(info)
	return current.count ~= nil and count ~= nil and count < current.count
end

function M:TryOpen()
	if not self:OpenWanted() then return end
	-- A loot whose end never came (the game can skip LOOT_CLOSED) stops
	-- holding the next container back after a while.
	if open.current and GetTime() - (open.current.at or 0) > STALE then EndAttempt() end
	if open.current then return end
	-- A cast that just ended may still bring its loot (the bobber): wait for
	-- it, unless a loot already showed since.
	local settle = open.castEnd + OPEN_DELAY - GetTime()
	if open.lootAt < open.castEnd and settle > 0.01 then self:ScheduleOpen(settle) return end
	if self.OpenBusy() then return end
	local free = FreeSlots()
	if free < 1 then return end
	local bag, slot, id, key, count = self:NextContainer()
	if not bag then return end
	local use = C_Container and C_Container.UseContainerItem
	if type(use) ~= "function" then return end
	local current = { bag = bag, slot = slot, id = id, key = key, count = count, free = free, at = GetTime() }
	open.current = current
	self.openingContainer = current
	StartTimeout(current)
	calling = true
	local ok = pcall(use, bag, slot)
	calling = false
	if not ok and open.current == current then EndAttempt("noloot") end
end

-- One check a moment after the bags, the loot, a cast or a window settled.
-- A sooner check replaces a later one.
function M:ScheduleOpen(delay)
	if not self:OpenWanted() then return end
	delay = delay or OPEN_DELAY
	local due = GetTime() + delay
	if open.timer then
		if open.due and open.due <= due then return end
		open.timer:Cancel()
	end
	open.due = due
	open.timer = C_Timer.NewTimer(delay, function()
		open.timer, open.due = nil, nil
		M:TryOpen()
	end)
end

local function OnOpenLoot(_, event, _, isFromItem)
	open.lootAt = GetTime()
	local current = open.current
	if not current or current.closed then return end
	-- LOOT_OPENED tells whether the loot comes from an item (a corpse looted
	-- meanwhile does not): see OnOpenLootClosed.
	if event == "LOOT_OPENED" and Plain(isFromItem) == true then current.fromItem = true end
	if not current.looted then
		current.looted = true
		if current.timer then current.timer:Cancel() end
		current.timer = nil
	end
end

-- After the loot of a container closed: it opened when it is gone from
-- its slot or its stack has one fewer, now or with the next bag update;
-- still the same a moment later means its contents did not fit (a loot
-- the game did not mark as the item's counts as no loot).
local function OnOpenLootClosed()
	local current = open.current
	if not (current and current.looted) then M:ScheduleOpen(QUICK_DELAY) return end
	if current.closed then return end -- a second LOOT_CLOSED
	current.closed = true
	if Opened(current) then
		EndAttempt()
		M:ScheduleOpen(QUICK_DELAY)
		return
	end
	current.timer = C_Timer.NewTimer(OPEN_DELAY, function()
		if open.current == current and not Opened(current) then
			EndAttempt(current.fromItem and "full" or "noloot")
		elseif open.current == current then
			EndAttempt()
		end
		M:ScheduleOpen(QUICK_DELAY)
	end)
end

local function OnBagsChanged()
	PruneStuck()
	local current = open.current
	if current and current.closed and Opened(current) then EndAttempt() end
	M:ScheduleOpen(QUICK_DELAY)
end

local function OnCastEnded()
	open.castEnd = GetTime()
	M:ScheduleOpen()
end

-- The game refused the call: Open containers stops on this client build.
-- WoW: Forever names a blocked C_Container call "UNKNOWN()", so a block
-- during the call counts by itself; a later one by the function's name.
local function OnActionBlocked(_, _, blamed, fn)
	if Plain(blamed) ~= addonName then return end
	fn = Plain(fn)
	local named = type(fn) == "string" and fn:find("UseContainerItem", 1, true) ~= nil
	if not (calling or (named and M.openingContainer)) then return end
	EndAttempt()
	M.db.openBlocked = BuildKey()
	M:Print(L["The game does not let addons open containers on this client, so Open containers stopped. Open them yourself; it tries again after the next game update."])
	M:ApplyOpenContainers()
end

local OPEN_EVENTS = {
	"PLAYER_REGEN_ENABLED", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD",
	"UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED",
	"PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "MERCHANT_CLOSED", "BANKFRAME_CLOSED", "MAIL_CLOSED",
	"TRADE_CLOSED", "AUCTION_HOUSE_CLOSED", "GUILDBANKFRAME_CLOSED",
}
local UNIT_EVENT = { UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_STOP = true, UNIT_SPELLCAST_INTERRUPTED = true,
	UNIT_SPELLCAST_FAILED = true }

function M:ApplyOpenContainers()
	if self:OpenWanted() then
		for _, event in ipairs(OPEN_EVENTS) do
			if UNIT_EVENT[event] then
				E:RegisterUnitEvent(event, "player", OnCastEnded, openOwner)
			else
				pcall(E.RegisterEvent, E, event, function() M:ScheduleOpen() end, openOwner)
			end
		end
		E:RegisterEvent("LOOT_READY", OnOpenLoot, openOwner)
		E:RegisterEvent("LOOT_OPENED", OnOpenLoot, openOwner)
		E:RegisterEvent("LOOT_CLOSED", OnOpenLootClosed, openOwner)
		E:RegisterEvent("ADDON_ACTION_BLOCKED", OnActionBlocked, openOwner)
		E:RegisterEvent("ADDON_ACTION_FORBIDDEN", OnActionBlocked, openOwner)
		E.BagCache:RegisterCallback(openOwner, OnBagsChanged)
		self:ScheduleOpen()
	else
		for _, event in ipairs(OPEN_EVENTS) do
			if UNIT_EVENT[event] then
				E:UnregisterUnitEvent(event, "player", openOwner)
			else
				E:UnregisterEvent(event, openOwner)
			end
		end
		for _, event in ipairs({ "LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
			E:UnregisterEvent(event, openOwner)
		end
		E.BagCache:UnregisterCallback(openOwner)
		if open.timer then open.timer:Cancel() end
		if open.retry then open.retry:Cancel() end
		open.timer, open.due, open.retry = nil, nil, nil
		EndAttempt()
	end
end

---------------------------------------------------------------------------
-- Module hooks (Modules/Loot.lua calls these from Apply and OnDisable)
---------------------------------------------------------------------------
function M:ApplyLootFilter()
	self:ApplyFilterInputs()
	self:ApplyNeverLoot()
	self:ApplyOpenContainers()
	if self.active then
		E:RegisterEvent("LOOT_READY", RecordLoot, recentOwner)
		E:RegisterEvent("LOOT_OPENED", RecordLoot, recentOwner)
	else
		E:UnregisterEvent("LOOT_READY", recentOwner)
		E:UnregisterEvent("LOOT_OPENED", recentOwner)
	end
end

-- The lists also take their inputs while the module is off.
M.refreshWhenOff = function(module) module:ApplyFilterInputs() end

---------------------------------------------------------------------------
-- Options: the tab "Loot filter", before "Rolls"
---------------------------------------------------------------------------
-- A list of the settings (skipItems, keepClosed); an empty one before the
-- settings exist.
local function List(key)
	local list = M.db and M.db[key]
	return type(list) == "table" and list or {}
end

local function RecentValues()
	local values = {}
	for _, id in ipairs(M.recentLoot) do
		if not List("skipItems")[id] then values[id] = ItemName(id) end
	end
	return values
end

local function RecentOrder()
	local order = {}
	for _, id in ipairs(M.recentLoot) do
		if not List("skipItems")[id] then order[#order + 1] = id end
	end
	return order
end

local OPTIONS = {
	{ type = "tab", label = "Loot filter" },
	{ type = "header", label = "Open containers" },
	{ type = "description", label = "Opens clams and other containers in your bags one at a time: out of combat, when you are not casting or looting, with a free bag slot, and never while a vendor, bank, mailbox, trade or auction house is open." },
	{ type = "description", tone = "warning", hidden = function() return not M:OpenBlocked() end,
		label = "The game blocked opening containers on this client. EldoUI tries again after the next game update." },
	{ type = "toggle", acts = true, key = "openContainers", label = "Open containers",
		desc = "Acts for you when turned on: opens what you picked below as soon as it is in your bags. Fishing waits until your cast ends. Off by default." },
	{ type = "select", key = "openWhat", label = "Open", dependsOn = "openContainers",
		values = { clams = "Clams", all = "Every container" }, order = { "clams", "all" },
		valueDescs = { clams = E.Key("The four clams you fish up: Small Barnacled, Thick-shelled, Big-mouth and Soft-shelled Clam."),
			all = E.Key("Everything the game marks \"Right Click to Open\": clams, sacks, crates, bottles and boxes you have unlocked. Locked boxes stay shut.") },
		desc = "Clams only, or every container you can open." },
	{ type = "input", key = "keepClosedAdd", label = "Keep closed: add an item", dependsOn = "openContainers",
		desc = "A container that is never opened for you. Type an item ID or name, or paste an item link, and press Enter." },
	{ type = "select", key = "keepClosedRemove", label = "Keep closed: remove", dependsOn = "openContainers",
		values = function() return ListValues(List("keepClosed")) end,
		hidden = function() return next(List("keepClosed")) == nil end,
		desc = "Pick a container to open it for you again." },

	{ type = "header", label = "Never loot",
		status = function()
			local count = Count(List("skipItems"))
			if count > 0 then return E:Plural(count, "%d item", "%d items"):format(count) end
		end },
	{ type = "description", label = "Items on this list stay where they are: in the bobber, on the corpse, in the herb or the vein. Money, currencies and what is in a container are always taken. Hold your auto loot key (Shift) while looting to take everything." },
	{ type = "description", tone = "warning",
		hidden = function() return not (M.db.skipLoot and M:FilterBlockedReason()) end,
		label = function() return M:FilterBlockedReason() or "" end },
	{ type = "toggle", acts = true, key = "skipLoot", label = "Leave these items behind",
		disabled = function()
			-- Turning it off always works; turning it on only when it can act.
			if not M.db.skipLoot then return M:FilterBlockedReason() end
		end,
		desc = "Acts for you when turned on: EldoUI does the auto loot and takes everything except the items on this list. The game's own Auto Loot setting shows off meanwhile and comes back when you turn this off. Looting by hand isn't possible meanwhile: Shift takes everything. A corpse you leave items on can't be skinned. Off by default." },
	{ type = "toggle", key = "skipPoor", label = "Gray items too", dependsOn = "skipLoot",
		desc = "Every gray (Poor) item stays behind too, whatever a vendor would pay for it." },
	{ type = "toggle", key = "skipNotice", label = "Say what stayed behind", dependsOn = "skipLoot",
		desc = "One chat line per loot with the items left behind." },
	{ type = "select", key = "skipRecent", label = "Add from your recent loot",
		values = RecentValues, order = RecentOrder,
		emptyText = "Loot something first: the items of this session's loot windows show here.",
		desc = "The items you saw in a loot window since you logged in or reloaded, newest first. Pick one to put it on the list." },
	{ type = "input", key = "skipAdd", label = "Add an item",
		desc = "Type an item ID or name, or paste an item link, and press Enter." },
	{ type = "select", key = "skipRemove", label = "Remove",
		values = function() return ListValues(List("skipItems")) end,
		hidden = function() return next(List("skipItems")) == nil end,
		desc = "Pick an item to loot it again." },
	{ type = "execute", label = "Clear the list", confirm = true,
		hidden = function() return next(List("skipItems")) == nil end,
		desc = "Every item is looted again.",
		func = function()
			wipe(List("skipItems"))
			M:OnProfileChanged()
			E:RefreshConfig()
		end },
}

do
	local at = #M.options + 1
	for index, option in ipairs(M.options) do
		if option.type == "tab" and option.label == "Rolls" then at = index break end
	end
	for offset, option in ipairs(OPTIONS) do table.insert(M.options, at + offset - 1, option) end
end

-- Both act for the player: listed for the setup's Convenience step and the
-- Conveniences page (Core/Conveniences.lua), off until ticked.
E:RegisterConvenience({ id = "openContainers", module = "Loot", setting = "openContainers", order = 56,
	label = "Open containers",
	desc = "Acts for you: opens the clams you fish up from your bags by themselves. Change this in Loot settings.",
	blocked = function()
		-- Turning it off always works.
		if M.db and M.db.openContainers then return end
		if M:OpenBlocked() then return L["The game blocked opening containers on this client. EldoUI tries again after the next game update."] end
		return E:BlizzardNeedsReason(LOOT_ID)
	end })

E:RegisterConvenience({ id = "neverLoot", module = "Loot", setting = "skipLoot", order = 57,
	label = "Never loot",
	desc = "Acts for you: leaves the items on your Never loot list in the loot, so they never reach your bags. Pick the items in Loot settings.",
	blocked = function()
		-- Turning it off always works.
		if not (M.db and M.db.skipLoot) then return M:FilterBlockedReason() end
	end })
