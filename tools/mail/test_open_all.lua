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
-- letters that came in late), never sends an action while one is pending,
-- gets no MAIL_FAILED and prints the right gold; cash on delivery and
-- Blizzard staff letters stay. An item the game refuses (unique) stays, the
-- run goes on and doesn't ask for that item again; a refusal without
-- MAIL_FAILED counts after a wait. Full bags stop before the last free slot
-- the player keeps. Stop and Open all again at once runs one chain of
-- actions. Open (n) only touches the ticked letters; Return waits for each
-- answer too. Without C_Mail.IsCommandPending the inbox itself is waited
-- for. No errors.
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
for _, name in ipairs({ "EldoUI_Locale_daDK", "EldoUI_Locale_deDE" }) do World.AddAddon(name) end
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
		silent = {}, gold = 0, bag = {}, returned = 0, sent = 0, overlap = 0, failures = {}, nextID = 0 }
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

rawset(_G, "GetInboxNumItems", function() return #server.letters, #server.letters + #server.hidden end)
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
	if item then return item.name, item.id, 132889, 1, 1, true end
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
	HasInboxMoney = function(index) local l = server.letters[index]; return l and l.money > 0 or false end })
rawset(_G, "C_Container", setmetatable({
	GetContainerNumFreeSlots = function(bag) if bag == 0 then return server.free, 0 end return 0, 0 end,
}, { __index = C_Container }))

-- Time: C_Timer.After waits its delay; Advance runs the callbacks in order.
local timers, timerSeq = {}, 0
local function At(when, fn)
	timerSeq = timerSeq + 1
	timers[#timers + 1] = { at = when, seq = timerSeq, fn = fn }
end

local function Fire(event, ...) World.Fire(event, ...) end

local function Refill()
	if #server.hidden == 0 then return end
	At(World.clock + 0.5, function()
		while #server.hidden > 0 and #server.letters < INBOX_MAX do
			table.insert(server.letters, table.remove(server.hidden, 1))
		end
		Fire("MAIL_INBOX_UPDATE")
	end)
end

local function Fail(action, itemID)
	server.failures[#server.failures + 1] = action.kind
	Fire("UI_ERROR_MESSAGE", 0, "Internal mail database error.")
	Fire("MAIL_FAILED", itemID)
end

local function Succeed(letter, itemID)
	if letter.money == 0 and next(letter.items) == nil and not letter.text then
		table.remove(server.letters, IndexOf(letter))
	end
	Fire("MAIL_SUCCESS", itemID)
	Fire("MAIL_INBOX_UPDATE")
	Refill()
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
		server.gold = server.gold + letter.money
		letter.money = 0
		return Succeed(letter)
	elseif action.kind == "item" then
		local item = letter.items[action.slot]
		if not item then return Fail(action) end
		if server.unique[item.id] or server.free == 0 then return Fail(action, item.id) end
		server.free = server.free - 1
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
local MAIL_ERROR = L["Stopped: the game reported a mail error."]

---------------------------------------------------------------------------
-- 1. Lots of mail, a slow server: everything in one go
---------------------------------------------------------------------------
local function LotsOfMail()
	local expected = 0
	for i = 1, 35 do
		Letter({ sender = "Auction House", subject = "Auction successful: Linen Cloth", money = 1000 + i, ah = true })
		expected = expected + 1000 + i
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
		late[i] = Letter({ sender = "Auction House", subject = "Auction successful: Wool Cloth", money = 2000 + i, ah = true }, true)
		expected = expected + 2000 + i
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
Check(Said(MAIL_ERROR) == 0 and Said(REFUSED) == 0, "Open all, slow server: no error line")

---------------------------------------------------------------------------
-- 2. Without C_Mail.IsCommandPending: the inbox itself is waited for
---------------------------------------------------------------------------
Fresh()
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
Check(Said(MAIL_ERROR) == 0, "a refused item: the run does not stop on it")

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

---------------------------------------------------------------------------
-- 7. Open (n): only the ticked letters
---------------------------------------------------------------------------
Fresh()
local all = {}
for i = 1, 6 do
	all[i] = Letter({ sender = "Brakka", subject = "Letter " .. i, money = 10 * i, text = true,
		items = { [1] = { id = LINEN, name = "Linen Cloth" }, [3] = { id = WOOL, name = "Wool Cloth" } } })
end
M:Open({ 5, 4, 2 })
Check(Finish(), "Open (n): the run ends by itself")
Check(server.overlap == 0 and #server.failures == 0, "Open (n): no overlapping actions, no MAIL_FAILED")
Check(server.gold == 50 + 40 + 20 and #server.bag == 6, "Open (n): gold and items of the three ticked letters")
local untouched = true
for _, i in ipairs({ 1, 3, 6 }) do
	if all[i].money == 0 or next(all[i].items) == nil then untouched = false end
end
Check(untouched, "Open (n): the other letters keep their gold and items")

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
