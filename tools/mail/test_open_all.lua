-- Offline test for the mailbox's Open all, Open (n) and Return runs
-- (EldoUI/Modules/Mail.lua: OpenStep, ReturnStep, Waiting, MAIL_FAILED).
-- Run from the repository root:
--   lua5.1 tools/mail/test_open_all.lua
-- Seen in the game (02.12.2026): with a lot of mail, Open all often ended
-- with an error, and the button had to be pressed again.
-- The run went on after a fixed 0.15 s, whether the server had answered or
-- not. A slower answer meant the same gold or item was asked for twice; the
-- server refused the second one (MAIL_FAILED), and the run stopped there.
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) with
-- a small mail server: it answers one action at a time after a delay, and
-- C_Mail.IsCommandPending is true until it has. Asking for gold or an item
-- that is already gone fails with MAIL_FAILED, like the real server; a
-- letter with nothing left and no text goes away; with more than 50 letters
-- the rest come in at the end of the inbox as room is made (Blizzard's
-- InboxGetMoreMail after MAIL_SUCCESS).
-- Checked: Open all with a slow server takes everything in one go (also the
-- letters that came in late, also auction sales that all look the same),
-- never sends an action while one is pending, gets no MAIL_FAILED and
-- prints the right gold; cash on delivery and Blizzard staff letters stay.
-- An item the game refuses (unique) stays, the run goes on and doesn't ask
-- for that item again; refused gold leaves out that one letter, not the
-- ones that look the same; a refusal without MAIL_FAILED counts after a
-- wait. Full bags stop before the last free slot the player keeps; gold and
-- items that fit on a stack in the bags still come out (EldoUI 0.8.0's fix,
-- issue #70). Letters the mailbox holds but doesn't show are asked for and
-- waited for, not forever. Stop and
-- Open all again at once runs one chain of actions, also without
-- C_Mail.IsCommandPending. Open (n) only touches the ticked letters, also
-- when emptied ones go away; Return waits for each answer too; both stop
-- when new letters come in at the top, also look-alikes coming in while a
-- ticked letter goes away, but not once the last ticked letter is done. Without C_Mail.IsCommandPending and
-- MAIL_SUCCESS the inbox itself is waited for. No errors.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/mail/") or "./"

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

-- The game's mailbox frames.
CreateFrame("Frame", "MailFrame", UIParent)
CreateFrame("Frame", "InboxFrame", MailFrame)
CreateFrame("Frame", "SendMailFrame", MailFrame)

---------------------------------------------------------------------------
-- The mail server
---------------------------------------------------------------------------
local INBOX_MAX = 50
local server

local function Reset(options)
	server = { latency = 0.4, letters = {}, hidden = {}, queue = {}, lastAnswer = 0, free = 100, unique = {},
		silent = {}, gold = 0, bag = {}, returned = 0, sent = 0, overlap = 0, failures = {}, nextID = 0,
		noSuccess = false, refuseGoldOnce = false, staleTotal = false,
		stacks = {}, noRefill = false, checkAt = 0, checks = 0 }
	for key, value in pairs(options or {}) do server[key] = value end
end
Reset()

local function Link(id, name)
	return ("|cffffffff|Hitem:%d::::::::|h[%s]|h|r"):format(id, name)
end
local LINEN, WOOL, BAND = 2589, 2592, 5000

-- letter: { sender, subject, money, cod, gm, text, items = { [slot] = { id, name } } }
local function Letter(letter, hidden)
	server.nextID = server.nextID + 1
	letter.id = server.nextID
	letter.money, letter.cod, letter.items = letter.money or 0, letter.cod or 0, letter.items or {}
	table.insert(hidden and server.hidden or server.letters, letter)
	return letter
end

local function ItemCount(letter)
	local n = 0
	for _ in pairs(letter.items) do n = n + 1 end
	return n
end

local function IndexOf(letter)
	for index, other in ipairs(server.letters) do
		if other == letter then return index end
	end
end

-- staleTotal: the count of letters in the mailbox stays as the game first
-- listed it; only new mail changes it, not a letter going or a refill.
rawset(_G, "GetInboxNumItems", function()
	if server.staleTotal then return #server.letters, server.listedTotal or #server.letters + #server.hidden end
	return #server.letters, #server.letters + #server.hidden
end)
rawset(_G, "GetInboxHeaderInfo", function(index)
	local l = server.letters[index]
	if not l then return end
	return "Interface\\Icons\\INV_Letter_15", nil, l.sender, l.subject, l.money, l.cod, 29.5, ItemCount(l), true,
		false, l.text or false, not l.ah, l.gm or false
end)
rawset(_G, "GetInboxItemLink", function(index, slot)
	local l = server.letters[index]
	local item = l and l.items[slot]
	return item and Link(item.id, item.name) or nil
end)
rawset(_G, "GetInboxItem", function(index, slot)
	local l = server.letters[index]
	local item = l and l.items[slot]
	if item then return item.name, item.id, 132889, item.count or 1, 1, true end
end)
rawset(_G, "InboxItemCanDelete", function(index)
	local l = server.letters[index]
	return l and l.ah or false
end)
rawset(_G, "ATTACHMENTS_MAX_RECEIVE", 12)
-- The game's money text, for the gold line.
rawset(_G, "C_CurrencyInfo", { GetCoinTextureString = function(copper) return tostring(copper) .. " copper" end })

local pendingAPI = function() return #server.queue > 0 end
rawset(_G, "C_Mail", { IsCommandPending = function() return pendingAPI() end, SetOpeningAll = function() end,
	CanCheckInbox = function()
		if server.checkAt <= World.clock then return true, 0 end
		return false, server.checkAt - World.clock
	end,
	HasInboxMoney = function(index) local l = server.letters[index]; return l and l.money > 0 or false end })
rawset(_G, "C_Container", setmetatable({
	GetContainerNumFreeSlots = function(bag) if bag == 0 then return server.free, 0 end return 0, 0 end,
	-- The stacks in the bags: { { id, count }, ... }, 20 to a stack.
	GetContainerNumSlots = function(bag) return bag == 0 and #server.stacks or 0 end,
	GetContainerItemInfo = function(bag, slot)
		local stack = bag == 0 and server.stacks[slot]
		return stack and { itemID = stack.id, stackCount = stack.count, isLocked = false } or nil
	end,
}, { __index = C_Container }))

-- Time: C_Timer.After waits its delay; Advance runs the callbacks in order.
local timers, timerSeq = {}, 0
local function At(when, fn)
	timerSeq = timerSeq + 1
	timers[#timers + 1] = { at = when, seq = timerSeq, fn = fn }
end

local function Fire(event, ...) World.Fire(event, ...) end

rawset(C_Item, "GetItemMaxStackSizeByID", function() return 20 end)

local function Refill(asked)
	if #server.hidden == 0 or (server.noRefill and not asked) then return end
	At(World.clock + 0.5, function()
		while #server.hidden > 0 and #server.letters < INBOX_MAX do
			table.insert(server.letters, table.remove(server.hidden, 1))
		end
		Fire("MAIL_INBOX_UPDATE")
	end)
end

rawset(_G, "CheckInbox", function()
	server.checks = server.checks + 1
	Refill(true)
end)

local function Fail(action, itemID)
	server.failures[#server.failures + 1] = action.kind
	Fire("UI_ERROR_MESSAGE", 0, "Internal mail database error.")
	Fire("MAIL_FAILED", itemID)
end

local function Succeed(letter, itemID)
	if letter.money == 0 and next(letter.items) == nil and not letter.text then
		table.remove(server.letters, IndexOf(letter))
	end
	if not server.noSuccess then Fire("MAIL_SUCCESS", itemID) end
	Fire("MAIL_INBOX_UPDATE")
	Refill()
end

-- New mail: it comes in at the top of the inbox.
local function Arrive(letter)
	Letter(letter)
	table.insert(server.letters, 1, table.remove(server.letters))
	server.listedTotal = #server.letters + #server.hidden
	Fire("MAIL_INBOX_UPDATE")
	return letter
end

local function Answer(action)
	table.remove(server.queue, 1)
	local letter = action.letter
	if not IndexOf(letter) then return Fail(action) end
	if server.silent[letter.id] then
		-- Refused without MAIL_FAILED (only the red error text).
		Fire("UI_ERROR_MESSAGE", 0, "You can't do that right now.")
		return
	end
	if action.kind == "money" then
		if letter.money == 0 then return Fail(action) end
		if server.refuseGoldOnce then
			-- A refusal that names no item (a database error).
			server.refuseGoldOnce = false
			return Fail(action)
		end
		server.gold = server.gold + letter.money
		letter.money = 0
		return Succeed(letter)
	elseif action.kind == "item" then
		local item = letter.items[action.slot]
		if not item then return Fail(action) end
		if server.unique[item.id] then return Fail(action, item.id) end
		local onto
		for _, stack in ipairs(server.stacks) do
			if stack.id == item.id and stack.count + (item.count or 1) <= 20 then onto = stack end
		end
		if onto then
			onto.count = onto.count + (item.count or 1)
		elseif server.free == 0 then
			return Fail(action, item.id)
		else
			server.free = server.free - 1
		end
		server.bag[#server.bag + 1] = item.id
		letter.items[action.slot] = nil
		return Succeed(letter, item.id)
	elseif action.kind == "return" then
		table.remove(server.letters, IndexOf(letter))
		server.returned = server.returned + 1
		Fire("MAIL_INBOX_UPDATE")
	end
end

local function Send(kind, index, slot)
	server.sent = server.sent + 1
	if #server.queue > 0 then server.overlap = server.overlap + 1 end
	local action = { kind = kind, letter = server.letters[index], slot = slot }
	if not action.letter then
		action.letter = {}
	end
	server.queue[#server.queue + 1] = action
	local when = math.max(World.clock, server.lastAnswer) + server.latency
	server.lastAnswer = when
	At(when, function() Answer(action) end)
end

rawset(_G, "TakeInboxMoney", function(index) Send("money", index) end)
rawset(_G, "TakeInboxItem", function(index, slot) Send("item", index, slot) end)
rawset(_G, "ReturnInboxItem", function(index) Send("return", index) end)

---------------------------------------------------------------------------
-- EldoUI
---------------------------------------------------------------------------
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

-- From here on C_Timer.After keeps its delay.
rawset(C_Timer, "After", function(delay, fn) At(World.clock + (tonumber(delay) or 0), fn) end)
local function Advance(seconds)
	local stop = World.clock + seconds
	local guard = 0
	while true do
		table.sort(timers, function(a, b)
			if a.at ~= b.at then return a.at < b.at end
			return a.seq < b.seq
		end)
		local nextOne = timers[1]
		if not nextOne or nextOne.at > stop then break end
		table.remove(timers, 1)
		World.clock = math.max(World.clock, nextOne.at)
		local ok, err = pcall(nextOne.fn)
		if not ok then World.Record(err) end
		guard = guard + 1
		if guard > 200000 then error("timers never settle") end
	end
	World.clock = stop
end

local M = E.modules.Mail
Check(M and M.active, "the Mail module runs")

local lines = {}
rawset(M, "Print", function(_, ...)
	local parts = {}
	for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
	lines[#lines + 1] = table.concat(parts, " ")
end)
local function Said(pattern)
	local n = 0
	for _, line in ipairs(lines) do
		if line:find(pattern, 1, true) then n = n + 1 end
	end
	return n
end

local function Fresh(options)
	M:StopRun()
	Advance(10)
	Reset(options)
	wipe(lines)
	wipe(timers)
end

local function Finish(seconds)
	Advance(seconds or 300)
	return #server.queue == 0
end

local function T(key) return E.L[key] or key end
local L = setmetatable({}, { __index = function(_, key) return T(key) end })
local function Collected(gold) return L["Collected %s."]:format(E:EconomyMoney(gold)) end
local REFUSED = L["Some gold or items stayed in the mailbox: the game would not hand them over."]
-- Every reason a run stops early starts so (M:StopRun: bags full, new letters);
-- the English client of this test prints it as it is.
local STOPPED = "Stopped:"

---------------------------------------------------------------------------
-- 1. Lots of mail, a slow server: everything in one go
---------------------------------------------------------------------------
-- The auction sales of one item all bring the same gold, as a bulk seller's
-- do: they look the same in the inbox.
local function LotsOfMail()
	local expected = 0
	for _ = 1, 35 do
		Letter({ sender = "Auction House", subject = "Auction successful: Linen Cloth", money = 1000, ah = true })
		expected = expected + 1000
	end
	for i = 1, 6 do
		Letter({ sender = "Auction House", subject = "Auction won: Wool Cloth", ah = true,
			items = { [1] = { id = WOOL, name = "Wool Cloth" } } })
		Letter({ sender = "Brakka", subject = "Cloth " .. i,
			items = { [1] = { id = LINEN, name = "Linen Cloth" }, [2] = { id = LINEN, name = "Linen Cloth" }, [4] = { id = WOOL, name = "Wool Cloth" } } })
	end
	local cod = Letter({ sender = "Merchant", subject = "Pay first", cod = 5000, items = { [1] = { id = WOOL, name = "Wool Cloth" } } })
	local gm = Letter({ sender = "Blizzard", subject = "Thanks", gm = true, items = { [1] = { id = LINEN, name = "Linen Cloth" } } })
	local note = Letter({ sender = "Brakka", subject = "Hello", money = 500, text = true,
		items = { [1] = { id = LINEN, name = "Linen Cloth" } } })
	expected = expected + 500
	local late = {}
	for i = 1, 12 do
		late[i] = Letter({ sender = "Auction House", subject = "Auction successful: Wool Cloth", money = 2000, ah = true }, true)
		expected = expected + 2000
	end
	return expected, cod, gm, note, late
end

Fresh()
local expected, cod, gm, note, late = LotsOfMail()
Check(#server.letters == INBOX_MAX and #server.hidden == 12, "setup: 50 letters shown, 12 more on the server")
M:Open()
Check(Finish(), "Open all, slow server: the run ends by itself")
Check(#server.failures == 0, "Open all, slow server: no MAIL_FAILED (got " .. #server.failures .. ")")
Check(server.overlap == 0, "Open all, slow server: no action while the last one is pending (got " .. server.overlap .. ")")
Check(server.gold == expected, ("Open all, slow server: all gold taken (%d of %d)"):format(server.gold, expected))
Check(#server.bag == 6 * 4 + 1, "Open all, slow server: every item taken (" .. #server.bag .. " of 25)")
local lateLeft = #server.hidden
for _, letter in ipairs(late) do
	if IndexOf(letter) then lateLeft = lateLeft + 1 end
end
Check(lateLeft == 0, "Open all, slow server: the letters that came in late are opened too (" .. lateLeft .. " left)")
Check(#server.letters == 3 and IndexOf(cod) and IndexOf(gm) and IndexOf(note),
	"Open all, slow server: only cash on delivery, Blizzard staff and the emptied letter with text stay (" .. #server.letters .. ")")
Check(next(cod.items) ~= nil and next(gm.items) ~= nil, "Open all: cash on delivery and staff letters keep their items")
Check(Said(Collected(expected)) == 1, "Open all: one line with all the gold collected")
Check(Said(STOPPED) == 0 and Said(REFUSED) == 0, "Open all, slow server: no error line, no early stop")

-- The same when the game's count of letters in the mailbox stays as it was
-- listed first: MAIL_SUCCESS tells the answer.
Fresh({ staleTotal = true })
expected = LotsOfMail()
server.listedTotal = #server.letters + #server.hidden
M:Open()
Check(Finish(), "count stays as first listed: the run ends by itself")
Check(#server.failures == 0 and server.overlap == 0 and server.gold == expected and #server.letters == 3,
	("count stays as first listed: everything taken, no MAIL_FAILED (%d of %d copper, %d letters left)"):format(server.gold, expected, #server.letters))
Check(Said(Collected(expected)) == 1 and Said(REFUSED) == 0, "count stays as first listed: the right gold, no line about refusals")

---------------------------------------------------------------------------
-- 2. Without C_Mail.IsCommandPending and MAIL_SUCCESS: the inbox itself is
--    waited for
---------------------------------------------------------------------------
Fresh({ noSuccess = true })
pendingAPI = function() return false end
rawset(C_Mail, "IsCommandPending", nil)
expected = LotsOfMail()
M:Open()
Check(Finish(), "no pending API: the run ends by itself")
Check(#server.failures == 0 and server.overlap == 0,
	("no pending API: no MAIL_FAILED, no overlapping actions (%d, %d)"):format(#server.failures, server.overlap))
Check(server.gold == expected and #server.bag == 25 and #server.letters == 3,
	"no pending API: everything taken")
rawset(C_Mail, "IsCommandPending", function() return pendingAPI() end)
pendingAPI = function() return #server.queue > 0 end

---------------------------------------------------------------------------
-- 3. An item the game refuses: it stays, the run goes on
---------------------------------------------------------------------------
Fresh({ unique = { [BAND] = true } })
for i = 1, 3 do
	Letter({ sender = "Brakka", subject = "Ring " .. i, money = 100, items = { [1] = { id = BAND, name = "Band of Unity" } } })
	Letter({ sender = "Auction House", subject = "Auction won: Linen Cloth", ah = true, items = { [1] = { id = LINEN, name = "Linen Cloth" } } })
end
M:Open()
Check(Finish(), "a refused item: the run ends by itself")
Check(#server.failures == 1, "a refused item: the game is asked for it once, not for each copy (" .. #server.failures .. ")")
Check(server.gold == 300 and #server.bag == 3, "a refused item: the gold and the other items are taken")
Check(#server.letters == 3, "a refused item: the three letters with it stay")
Check(Said(Collected(300)) == 1 and Said(REFUSED) == 1, "a refused item: gold collected and one line about what stayed")
Check(Said(STOPPED) == 0, "a refused item: the run does not stop on it")

---------------------------------------------------------------------------
-- 3b. Refused gold among letters that look the same: only that letter stays
---------------------------------------------------------------------------
Fresh({ refuseGoldOnce = true })
for _ = 1, 5 do Letter({ sender = "Auction House", subject = "Auction successful: Linen Cloth", money = 500, ah = true }) end
M:Open()
Check(Finish(), "refused gold: the run ends by itself")
Check(#server.failures == 1 and server.gold == 2000 and #server.letters == 1,
	("refused gold: the other four letters that look the same are taken (%d copper, %d left)"):format(server.gold, #server.letters))
Check(Said(Collected(2000)) == 1 and Said(REFUSED) == 1, "refused gold: not in the sum, one line about it")

---------------------------------------------------------------------------
-- 4. Refused without MAIL_FAILED: counted after a wait, the run goes on
---------------------------------------------------------------------------
Fresh()
local stuck = Letter({ sender = "Auction House", subject = "Auction successful: Wool Cloth", money = 700, ah = true })
server.silent[stuck.id] = true
for i = 1, 3 do Letter({ sender = "Auction House", subject = "Auction successful: Linen Cloth", money = 10 * i, ah = true }) end
M:Open()
Check(Finish(), "a silent refusal: the run ends by itself")
Check(server.sent == 4, "a silent refusal: the letter is asked for once (" .. server.sent .. " actions)")
Check(server.gold == 60 and #server.letters == 1 and server.letters[1] == stuck, "a silent refusal: the rest is taken")
Check(Said(Collected(60)) == 1 and Said(REFUSED) == 1, "a silent refusal: its gold is not counted, one line about it")

---------------------------------------------------------------------------
-- 5. Full bags: stop before the slots the player keeps free
---------------------------------------------------------------------------
Fresh({ free = 3 })
for i = 1, 5 do
	Letter({ sender = "Auction House", subject = "Auction won: Linen Cloth " .. i, ah = true, items = { [1] = { id = LINEN, name = "Linen Cloth" } } })
end
M:Open()
Check(Finish(), "full bags: the run ends")
Check(server.free == M.db.keepFree, ("full bags: %d slot kept free (%d)"):format(M.db.keepFree, server.free))
Check(#server.failures == 0, "full bags: no MAIL_FAILED")
Check(Said(L["Stopped: bags are full."]) == 1, "full bags: says why it stopped")

-- Gold needs no room: it comes out of every letter, also below one whose
-- item stays, and so does an item that fits on a stack.
Fresh({ free = 1, stacks = { { id = LINEN, count = 14 } } })
for i = 1, 3 do Letter({ sender = "Auction House", subject = "Auction successful: Linen Cloth", money = 100 * i, ah = true }) end
local mixed = Letter({ sender = "Brakka", subject = "Cloth and gold", money = 50, text = true, items = {
	[1] = { id = WOOL, name = "Wool Cloth" }, [2] = { id = LINEN, name = "Linen Cloth", count = 5 }, [3] = { id = LINEN, name = "Linen Cloth", count = 4 } } })
Letter({ sender = "Auction House", subject = "Auction won: Wool Cloth", ah = true, items = { [1] = { id = WOOL, name = "Wool Cloth" } } })
M:Open()
Check(Finish(), "full bags, gold left: the run ends")
Check(server.gold == 650, ("full bags, gold left: the gold of every letter is taken (%d of 650)"):format(server.gold))
Check(mixed.items[1] and not mixed.items[2] and mixed.items[3] and server.stacks[1].count == 19,
	"full bags: an item that fits on a stack is taken, the others stay")
Check(server.free == 1 and #server.failures == 0, "full bags, gold left: the free slot stays free, no MAIL_FAILED")
Check(Said(L["Stopped: bags are full."]) == 1 and Said(Collected(650)) == 1, "full bags, gold left: says what was collected and why items stayed")

-- Open (n) the same: the gold of every ticked letter.
Fresh({ free = 1 })
for i = 1, 3 do
	Letter({ sender = "Player" .. i, subject = "Hi", money = 10, text = true, items = { [1] = { id = WOOL, name = "Wool Cloth" } } })
end
M:Open({ 3, 1 })
Check(Finish(), "Open (n), full bags: the run ends")
Check(server.gold == 20 and #server.bag == 0 and Said(L["Stopped: bags are full."]) == 1,
	("Open (n), full bags: the gold of both ticked letters is taken (%d of 20)"):format(server.gold))

---------------------------------------------------------------------------
-- 5b. Letters the mailbox holds but doesn't show: asked for and opened
---------------------------------------------------------------------------
local function Unseen()
	for _ = 1, 2 do Letter({ sender = "Auction House", subject = "Auction successful: Linen Cloth", money = 100, ah = true }) end
	for _ = 1, 3 do Letter({ sender = "Auction House", subject = "Auction successful: Wool Cloth", money = 200, ah = true }, true) end
end
Fresh({ noRefill = true })
Unseen()
M:Open()
Check(Finish(), "letters not shown: the run ends")
Check(server.gold == 800 and #server.letters + #server.hidden == 0,
	("letters not shown: they are asked for and opened (%d of 800)"):format(server.gold))
Check(server.checks == 1 and Said("Waiting up to") == 0, "letters not shown: asked for once, no line about it")

-- The game takes that request only now and then: the run waits for it.
Fresh({ noRefill = true })
server.checkAt = World.clock + 40
Unseen()
M:Open()
Check(Finish(20) and server.checks == 0 and Said("Waiting up to 4") == 1, "letters not shown yet: it waits and says for how long at most")
Check(Finish() and server.gold == 800, ("letters not shown yet: opened once the game hands them over (%d of 800)"):format(server.gold))

-- None shown at all, and a game that never hands them over: it gives up.
Fresh({ noRefill = true, checkAt = math.huge })
Letter({ sender = "Brakka", subject = "Hi", money = 5 }, true)
M:Open()
Finish(70)
wipe(lines)
M:Open() -- starts a run again: the last one has ended
Check(server.checks == 0 and Said("Waiting up to") == 1, "letters never handed over: the run gives up by itself")

---------------------------------------------------------------------------
-- 6. Stop and Open all again at once: one chain of actions
---------------------------------------------------------------------------
Fresh()
expected = 0
for i = 1, 20 do
	Letter({ sender = "Auction House", subject = "Auction successful: Linen Cloth", money = 100 + i, ah = true })
	expected = expected + 100 + i
end
M:Open()
Advance(0.05)
M:Open() -- Stop
M:Open() -- and again
Check(Finish(), "stop and start again: the run ends by itself")
Check(server.overlap == 0 and #server.failures == 0,
	("stop and start again: one chain, no overlapping actions (%d, %d)"):format(server.overlap, #server.failures))
Check(server.gold == expected and #server.letters == 0, "stop and start again: everything taken")

-- The same without C_Mail.IsCommandPending: the new run waits for the
-- action the stopped one sent.
Fresh()
pendingAPI = function() return false end
rawset(C_Mail, "IsCommandPending", nil)
expected = 0
for i = 1, 20 do
	Letter({ sender = "Auction House", subject = "Auction successful: Linen Cloth", money = 100 + i, ah = true })
	expected = expected + 100 + i
end
M:Open()
Advance(0.05)
M:Open() -- Stop
M:Open() -- and again
Check(Finish(), "no pending API, stop and start again: the run ends by itself")
Check(server.overlap == 0 and #server.failures == 0,
	("no pending API, stop and start again: no overlapping actions (%d, %d)"):format(server.overlap, #server.failures))
Check(server.gold == expected and #server.letters == 0, "no pending API, stop and start again: everything taken")
rawset(C_Mail, "IsCommandPending", function() return pendingAPI() end)
pendingAPI = function() return #server.queue > 0 end

---------------------------------------------------------------------------
-- 7. Open (n): only the ticked letters, also when emptied ones go away
---------------------------------------------------------------------------
local function Untouched(letters, indices)
	for _, i in ipairs(indices) do
		local l = letters[i]
		if not IndexOf(l) or l.money ~= l.start or ItemCount(l) ~= l.startItems then return false end
	end
	return true
end
local function Keep(l)
	l.start, l.startItems = l.money, ItemCount(l)
	return l
end

Fresh()
local all = {}
for i = 1, 6 do
	all[i] = Keep(Letter({ sender = "Brakka", subject = "Letter " .. i, money = 10 * i, text = true,
		items = { [1] = { id = LINEN, name = "Linen Cloth" }, [3] = { id = WOOL, name = "Wool Cloth" } } }))
end
M:Open({ 5, 4, 2 })
Check(Finish(), "Open (n): the run ends by itself")
Check(server.overlap == 0 and #server.failures == 0, "Open (n): no overlapping actions, no MAIL_FAILED")
Check(server.gold == 50 + 40 + 20 and #server.bag == 6, "Open (n): gold and items of the three ticked letters")
Check(Untouched(all, { 1, 3, 6 }), "Open (n): the other letters keep their gold and items")

-- Auction letters go away once empty: the next one up moves into the place.
Fresh()
all = {}
for i = 1, 6 do
	all[i] = Keep(Letter({ sender = "Auction House", subject = "Auction successful: Linen Cloth", money = 10 * i, ah = true }))
end
all[7] = Keep(Letter({ sender = "Auction House", subject = "Auction won: Wool Cloth", ah = true,
	items = { [1] = { id = WOOL, name = "Wool Cloth" } } }))
M:Open({ 7, 5, 4, 2 })
Check(Finish(), "Open (n), letters going away: the run ends by itself")
Check(server.gold == 50 + 40 + 20 and #server.bag == 1, ("Open (n), letters going away: only the ticked ones (%d copper)"):format(server.gold))
Check(Untouched(all, { 1, 3, 6 }), "Open (n), letters going away: the letters not ticked keep their gold")

-- New letters come in at the top while it runs: it stops before a tick
-- could point at another letter.
Fresh()
all = {}
for i = 1, 6 do
	all[i] = Keep(Letter({ sender = "Player" .. i, subject = "Gold", money = 10 * i, text = true }))
end
M:Open({ 6, 4, 2 })
Advance(0.2)
Arrive({ sender = "Newcomer", subject = "Hello", money = 999, text = true })
Check(Finish(), "Open (n), new mail: the run ends by itself")
Check(Untouched(all, { 1, 3, 5 }), "Open (n), new mail: the letters not ticked keep their gold")
Check(Said(L["Stopped: new letters came in, so the ticks may point at other letters now."]) == 1,
	"Open (n), new mail: says why it stopped")

-- Auction sales that all look the same, and another one like them comes in
-- while a ticked one goes away: the count of letters in the mailbox is the
-- same again at the next action, so every inbox update is watched.
Fresh()
all = {}
for i = 1, 6 do
	all[i] = Keep(Letter({ sender = "Auction House", subject = "Auction successful: Linen Cloth", money = 1000, ah = true }))
end
M:Open({ 6, 4, 2 })
Advance(0.2)
Arrive({ sender = "Auction House", subject = "Auction successful: Linen Cloth", money = 1000, ah = true })
Check(Finish(), "Open (n), a look-alike comes in: the run ends by itself")
Check(Untouched(all, { 1, 3, 5 }), "Open (n), a look-alike comes in: the letters not ticked keep their gold")
Check(Said(L["Stopped: new letters came in, so the ticks may point at other letters now."]) == 1,
	"Open (n), a look-alike comes in: says why it stopped")

-- New mail while the last ticked letter is taken: the run is done, no stop
-- line.
Fresh()
for i = 1, 3 do Letter({ sender = "Player" .. i, subject = "Gold", money = 10, text = true }) end
M:Open({ 3 })
Advance(0.2)
Arrive({ sender = "Newcomer", subject = "Hello", money = 5, text = true })
Check(Finish(), "Open (n), new mail at the last letter: the run ends by itself")
Check(server.gold == 10 and Said(L["Stopped: new letters came in, so the ticks may point at other letters now."]) == 0,
	"Open (n), new mail at the last letter: done, no stop line")

---------------------------------------------------------------------------
-- 8. Return waits for each answer too
---------------------------------------------------------------------------
Fresh()
for i = 1, 6 do Letter({ sender = "Player" .. i, subject = "Hi", money = 5, text = true }) end
M:Return({ 6, 5, 3, 1 })
Check(Finish(), "Return: the run ends by itself")
Check(server.overlap == 0 and #server.failures == 0, "Return: no overlapping actions, no MAIL_FAILED")
Check(server.returned == 4 and #server.letters == 2, "Return: the four letters went back")
Check(Said(L["Returned %d letters."]:format(4)) == 1, "Return: says how many")

-- New letters come in at the top while it runs: nothing goes back that
-- wasn't ticked.
Fresh()
all = {}
for i = 1, 6 do all[i] = Letter({ sender = "Player" .. i, subject = "Hi", money = 5, text = true }) end
M:Return({ 6, 4, 2 })
Advance(0.2)
Arrive({ sender = "Newcomer", subject = "Hello", money = 999, text = true })
Check(Finish(), "Return, new mail: the run ends by itself")
local wrong = 0
for _, i in ipairs({ 1, 3, 5 }) do
	if not IndexOf(all[i]) then wrong = wrong + 1 end
end
Check(wrong == 0, "Return, new mail: no letter goes back that wasn't ticked (" .. wrong .. ")")
Check(Said(L["Stopped: new letters came in, so the ticks may point at other letters now."]) == 1,
	"Return, new mail: says why it stopped")

-- Letters that look the same (one sender, one subject), and another one
-- like them comes in while a return is still going.
Fresh()
all = {}
for i = 1, 6 do all[i] = Letter({ sender = "Alt", subject = "Linen Cloth", money = i, text = true }) end
M:Return({ 6, 4, 2 })
Advance(0.2)
Arrive({ sender = "Alt", subject = "Linen Cloth", money = 99, text = true })
Check(Finish(), "Return, a look-alike comes in: the run ends by itself")
wrong = 0
for _, i in ipairs({ 1, 3, 5 }) do
	if not IndexOf(all[i]) then wrong = wrong + 1 end
end
Check(wrong == 0, "Return, a look-alike comes in: no letter goes back that wasn't ticked (" .. wrong .. ")")
Check(Said(L["Stopped: new letters came in, so the ticks may point at other letters now."]) == 1,
	"Return, a look-alike comes in: says why it stopped")

---------------------------------------------------------------------------
-- 9. The inbox closes mid-run: the run stops, no more actions
---------------------------------------------------------------------------
Fresh()
for i = 1, 10 do Letter({ sender = "Auction House", subject = "Auction successful", money = 10, ah = true }) end
M:Open()
Advance(1)
InboxFrame:Hide()
local sentBefore = server.sent
Advance(5)
Check(server.sent <= sentBefore, "inbox closed: no more actions")
InboxFrame:Show()
M:Open()
Check(Finish(), "inbox open again: Open all runs")
Check(#server.letters == 0, "inbox open again: the rest is taken")

Check(#World.errors == 0, "no errors")
for _, err in ipairs(World.errors) do print("error (" .. err.phase .. "): " .. err.message) end

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
