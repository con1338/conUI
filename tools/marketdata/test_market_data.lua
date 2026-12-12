-- Offline test of the server prices (EldoUI/Modules/MarketData.lua) and
-- the data file EldoUI_MarketData/Data.lua. Run from the repository root:
--   lua5.1 tools/marketdata/test_market_data.lua [Data.lua ...]
-- Checked:
--   * the placeholder that ships with conUI reads as "empty", a newer
--     format as "old", anything else as "bad"
--   * the hand-written fixture (tools/marketdata/fixtures/Data.lua): every
--     field of a record, an item not listed in the last scan, the caged pet
--     item and string keys (pets, never server data), unknown items, a
--     house key that isn't a market key
--   * Merge: the newer last price wins, a tie keeps your own, each day's low
--     is the lower one, neither record changes
--   * the bargain list: thresholds, read in steps the same as at once, old
--     data count fewer days
--   * the byte-exact rules (layout lines, d0 with the scan's price, order,
--     fields) for the example, the sample and every file given
--   * the optional pattern hints (fixtures/hints.lua, from the price
--     server's renderer): every field, a hint line or block that doesn't
--     fit is left out and never changes the status, the 14 days, the most
--     lines a house; their byte-exact rules and broken blocks
--   * a full-size file (3 houses x 7,500 items x 14 days, from
--     make_sample.py) or the files named on the command line (a real one
--     from the price server): it loads, every line becomes a record, and
--     the load time and memory are printed (Lua 5.1 here, not the game)
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/marketdata/") or "./"
local passed, failed = 0, 0
local function Check(name, ok, detail)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL " .. name .. (detail ~= nil and (": " .. tostring(detail)) or ""))
	end
end

-- The companion addon as the game would load it: its toc's file, read when
-- LoadAddOn is called.
local addonFile
C_AddOns = {
	GetAddOnInfo = function(name) if name == "EldoUI_MarketData" and addonFile then return name, "", "", true, nil end end,
	LoadAddOn = function(name)
		if name ~= "EldoUI_MarketData" or not addonFile then return false, "MISSING" end
		local chunk = assert(loadfile(addonFile))
		chunk()
		return true
	end,
}
function InCombatLockdown() return false end

local function NewMD(file)
	addonFile = file
	EldoUI_MarketData = nil
	local E = {}
	assert(loadfile(ROOT .. "EldoUI/Modules/MarketData.lua"))("EldoUI", E)
	return E.MarketData
end

-- The placeholder conUI ships.
do
	local MD = NewMD(ROOT .. "EldoUI_MarketData/Data.lua")
	Check("placeholder: empty", MD.Load() == "empty", MD.Status())
	Check("placeholder: not ready", not MD.Ready() and MD.Record("Region-PvE - Horde", 2589) == nil)
	Check("placeholder: the global is dropped", EldoUI_MarketData == nil)
	MD = NewMD(nil)
	Check("missing addon", MD.Load() == "missing", MD.Status())
	MD = NewMD(nil)
	Check("version 2 is old", MD.Adopt({ version = 2, houses = {} }) == "old")
	Check("not a table is bad", MD.Adopt("x") == "bad")
	Check("no version is bad", MD.Adopt({ houses = {} }) == "bad")
end

-- The fixture.
local DAY, AT = 20432, 1765400400
local MD = NewMD(ROOT .. "tools/marketdata/fixtures/Data.lua")
Check("fixture: ok", MD.Load() == "ok", MD.Status())
local HORDE, NEUTRAL = "Region-PvE - Horde", "Region-PvE - Neutral"
do
	local houses = MD.Houses()
	Check("fixture: two houses (the bad key left out)", #houses == 2 and houses[1].key == HORDE and houses[2].key == NEUTRAL, #houses)
	Check("fixture: made", MD.Made() == 1765400500)
	Check("fixture: at", MD.At(HORDE) == AT and MD.At(NEUTRAL) == 1765396800)
	local r = MD.Record(HORDE, 2589)
	Check("record: last price", r and r.l == 120 and r.t == AT and r.n == 500 and r.o == 12 and r.server == true)
	Check("record: days", r and r.d[DAY] == 110 and r.d[DAY - 1] == 130 and r.d[DAY - 2] == nil and r.d[DAY - 3] == 125)
	Check("record: lowest", r and r.m == 110)
	Check("record: the same table again", MD.Record(HORDE, 2589) == r)
	local unlisted = MD.Record(HORDE, 2772)
	Check("record: not listed in the last scan", unlisted and unlisted.l == 900 and unlisted.t == (DAY - 1) * 86400
		and unlisted.n == nil and unlisted.d[DAY - 2] == 950 and unlisted.m == 900)
	Check("record: Lowest only for the last scan", MD.Lowest(HORDE, 2589) == 120 and MD.Lowest(HORDE, 2772) == nil)
	Check("record: caged pets never", MD.Record(HORDE, 82800) == nil)
	Check("record: string keys never", MD.Record(HORDE, "p1234") == nil and MD.Record(HORDE, "2589") == nil)
	Check("record: unknown item", MD.Record(HORDE, 99999) == nil and MD.Record(HORDE, 1.5) == nil)
	Check("record: unknown market", MD.Record("Region-PvE - Alliance", 2589) == nil)
	Check("record: other house", MD.Record(NEUTRAL, 2589).l == 150)
	local keys = MD.Keys(HORDE)
	table.sort(keys)
	Check("keys: without the pet cage", table.concat(keys, ",") == "2589,2772,4306,14047", table.concat(keys, ","))
end

-- Merge.
do
	local function Copy(t)
		local out = {}
		for k, v in pairs(t) do out[k] = type(v) == "table" and Copy(v) or v end
		return out
	end
	local function Same(a, b)
		for k, v in pairs(a) do
			if type(v) == "table" then if type(b[k]) ~= "table" or not Same(v, b[k]) then return false end
			elseif b[k] ~= v then return false end
		end
		for k in pairs(b) do if a[k] == nil then return false end end
		return true
	end
	local server = MD.Record(HORDE, 2589)
	local serverBefore = Copy(server)
	-- Your own price from after the server's scan stays.
	local newer = { l = 140, t = AT + 600, n = 3, d = { [DAY] = 140, [DAY - 5] = 90 }, m = 90 }
	local newerBefore = Copy(newer)
	local m = MD.Merge(newer, server)
	Check("merge: your newer price wins", m.l == 140 and m.t == AT + 600 and m.n == 3 and not m.server)
	Check("merge: the lower low of each day", m.d[DAY] == 110 and m.d[DAY - 1] == 130 and m.d[DAY - 3] == 125 and m.d[DAY - 5] == 90)
	Check("merge: lowest of all days", m.m == 90)
	Check("merge: your record unchanged", Same(newer, newerBefore))
	Check("merge: the server's record unchanged", Same(server, serverBefore))
	-- An older price of yours: the server's is newer.
	local older = { l = 100, t = AT - 7200, d = { [DAY] = 100 }, m = 100 }
	m = MD.Merge(older, server)
	Check("merge: the server's newer price wins", m.l == 120 and m.t == AT and m.n == 500 and m.server == true)
	Check("merge: your lower low of today stays", m.d[DAY] == 100 and m.m == 100)
	-- A tie keeps your own.
	m = MD.Merge({ l = 99, t = AT, d = {} }, server)
	Check("merge: a tie keeps your own", m.l == 99 and not m.server)
	Check("merge: only one side", MD.Merge(nil, server) == server and MD.Merge(newer, nil) == newer)
	-- A server time ahead of the PC's clock (now) is not trusted to be newer.
	local now = AT - 3600                       -- the PC's clock is an hour behind the server
	local mine = { l = 99, t = now - 60, d = { [DAY] = 99 }, m = 99 }
	m = MD.Merge(mine, server, now)
	Check("future: your price keeps its place", m.l == 99 and m.t == now - 60 and not m.server)
	Check("future: the daily lows still join", m.d[DAY - 1] == 130 and m.d[DAY] == 99)
	m = MD.Merge(mine, server, AT - 120)        -- 2 minutes ahead: within MD.AHEAD, a normal clock difference
	Check("future: two minutes ahead is still newer", m.l == 120 and m.server == true)
	m = MD.Merge(mine, server, AT + 60)         -- the clock caught up: newer, as always
	Check("future: once the clock passes it, the server's newer price wins", m.l == 120 and m.server == true)
	-- A daily low of a day after today is kept but makes no lowest price.
	local ahead = { l = 120, t = AT, d = { [DAY + 1] = 1, [DAY] = 110 }, m = 1, server = true }
	m = MD.Merge({ l = 200, t = AT - 86400, d = { [DAY - 1] = 200 } }, ahead, AT)
	Check("future: tomorrow's low is kept, but not the lowest", m.d[DAY + 1] == 1 and m.m == 110, m.m)
	Check("future: MD.Future", MD.Future({ t = AT + 301 }, AT) and not MD.Future({ t = AT + 300 }, AT) and not MD.Future({ t = AT + 999 }, nil))
end

-- Bargains.
do
	local today = DAY
	local done, list = MD.Bargains({ market = HORDE, percent = 80, minDays = 5, minCopper = 0, window = 14, today = today })
	Check("bargains: done at once", done)
	Check("bargains: 14047 at 75 % of 40000", #list == 1 and list[1].itemID == 14047 and list[1].usual == 40000 and list[1].saving == 10000
		and list[1].days == 6, #list)
	_, list = MD.Bargains({ market = HORDE, percent = 70, minDays = 5, minCopper = 0, today = today })
	Check("bargains: not at 70 %", #list == 0)
	_, list = MD.Bargains({ market = HORDE, percent = 80, minDays = 7, minCopper = 0, today = today })
	Check("bargains: too few days", #list == 0)
	_, list = MD.Bargains({ market = HORDE, percent = 80, minDays = 5, minCopper = 50000, today = today })
	Check("bargains: too cheap", #list == 0)
	-- Ten days later only the 4 newest of the server's days count.
	_, list = MD.Bargains({ market = HORDE, percent = 80, minDays = 5, minCopper = 0, window = 14, today = today + 10 })
	Check("bargains: old data count fewer days", #list == 0)
	_, list = MD.Bargains({ market = HORDE, percent = 80, minDays = 3, minCopper = 0, window = 14, today = today + 11 })
	Check("bargains: 3 days left of old data", #list == 1 and list[1].days == 3, #list)
	-- A file whose day is not today: from yesterday or the day before (the
	-- uploader didn't run, just after midnight UTC), from much older data,
	-- or a day ahead (the PC's clock is behind). The bargain list must
	-- count exactly the days the Auction module counts: the record's lows
	-- (kept under their own UTC days) within today - 13 .. today.
	local record = MD.Record(HORDE, 14047)
	for _, shift in ipairs({ -1, 0, 1, 2, 5, 13, 14 }) do
		local now = today + shift
		local lows = {}
		for ago = 0, 13 do
			local low = record.d[now - ago]
			if low then lows[#lows + 1] = low end
		end
		table.sort(lows)
		local usual
		if #lows > 0 then
			local low, high = lows[math.floor((#lows + 1) / 2)], lows[math.floor(#lows / 2) + 1]
			usual = math.floor(low + (high - low) / 2 + 0.5)
		end
		_, list = MD.Bargains({ market = HORDE, percent = 200, minDays = 1, minCopper = 0, window = 14, today = now })
		local got
		for _, entry in ipairs(list) do if entry.itemID == 14047 then got = entry end end
		Check(("days: today is the file's day %+d, same days as the module"):format(shift),
			(#lows == 0 and got == nil) or (got and got.days == #lows and got.usual == usual),
			("%d days / usual %s, list: %s"):format(#lows, tostring(usual), got and (got.days .. " / " .. got.usual) or "none"))
	end
	Check("days: a record keeps the server's UTC days", record.d[DAY] == 29000 and record.d[DAY - 5] == 39000)

	-- In steps of one line.
	local state, rounds = { market = HORDE, percent = 80, minDays = 5, minCopper = 0, today = today, budget = 1 }, 0
	repeat
		rounds = rounds + 1
		done, list = MD.Bargains(state)
	until done or rounds > 50
	Check("bargains: in steps the same", done and #list == 1 and list[1].itemID == 14047 and rounds >= 5, rounds)
end

-- The byte-exact rules of docs/wiki/auction-market-data.md: a list of
-- what a file breaks (empty: it keeps to them). For the example, the
-- sample and a real file from the price server.
local function Strict(path)
	local problems = {}
	local function Problem(text) if #problems < 10 then problems[#problems + 1] = text end end
	local handle = assert(io.open(path, "rb"))
	local text = handle:read("*a")
	handle:close()
	if text:find("\r", 1, true) then Problem("CR in the file (LF only)") end
	if text:find("[\128-\255]") then Problem("bytes outside ASCII") end
	local first = text:match("^([^\n]*)\n")
	if not (first and first:match("^%-%- EldoUI_MarketData 1 [%w%._%-]+$")) then Problem("line 1: " .. tostring(first)) end
	if not text:match("\n%-%- end\n$") then Problem("the last line is not -- end (or no LF after it)") end
	-- Lines 2 to 6 as the layout has them. Only the placeholder conUI ships
	-- (its tag in line 1, wherever the file lies), which no server writes
	-- and which explains itself in comments, keeps to its own short form.
	local placeholder = first == "-- EldoUI_MarketData 1 placeholder"
	if placeholder then
		if not text:find("\n\thouses = {},\n", 1, true) or text:find("{ key = ", 1, true) then
			Problem("the placeholder has houses")
		end
	else
		local head = { text:match("^[^\n]*\n([^\n]*)\n([^\n]*)\n([^\n]*)\n([^\n]*)\n([^\n]*)\n") }
		local want = { "^EldoUI_MarketData = {$", "^\tversion = 1,$", "^\tmade = [1-9]%d*,$", "^\tdays = 14,$", "^\thouses = {$" }
		for index, pattern in ipairs(want) do
			if not (head[index] and head[index]:match(pattern)) then Problem(("line %d: %s"):format(index + 1, tostring(head[index]))) end
		end
		if not text:match("\n\t},\n}\n%-%- end\n$") then Problem("the end is not TAB}, / } / -- end") end
	end
	if text:find("[=[", 1, true) or text:find("[==[", 1, true) then Problem("another long-bracket level") end
	-- The optional hints block stands between the houses and the end.
	local hintsAt = text:find("\n\thints = {\n", 1, true)
	local hintsText = hintsAt and text:sub(hintsAt + 1)
	text = hintsAt and text:sub(1, hintsAt) or text
	local lastKey
	local houseKeys = {}
	-- (The pattern takes no LF before a house: two houses in a row share
	-- the LF between them, and one taking it would hide the next.)
	local houses, seen = select(2, text:gsub("\n\t\t{ key = ", "")), 0
	for head, data in text:gmatch("\t\t({ key = [^\n]*, data = %[%[)\n(.-)%]%] },\n") do
		seen = seen + 1
		local key, at, day, items = head:match('^{ key = "([^"]+)", at = (%d+), day = (%d+), items = (%d+), data = %[%[$')
		if not key then Problem("house line: " .. head) else
			if not key:match("^.+ %- [AHN]%a+$") then Problem("key: " .. key) end
			if lastKey and key <= lastKey then Problem("houses not in key order: " .. key) end
			lastKey = key
			houseKeys[key] = true
			if tonumber(day) ~= math.floor(tonumber(at) / 86400) then Problem(key .. ": day is not floor(at / 86400)") end
			local count, lastId = 0, nil
			for line in data:gmatch("([^\n]*)\n") do
				count = count + 1
				local id = tonumber(line:match("^(%d+),"))
				if line == "" then Problem(key .. ": an empty line (an empty house is data = [[ LF ]] },)") end
				local fields = select(2, line:gsub(",", ",")) + 1
				if not line:match("^%d+,%d*,%d*,%d*[%d,]*$") or line:match(",$") and fields > 4 then
					Problem(key .. ": line " .. line)
				elseif fields > 18 then
					Problem(key .. ": more than 14 daily lows: " .. line)
				elseif line:match("^0") or line:match(",0%d") then
					Problem(key .. ": leading zero: " .. line)
				elseif id == 82800 then
					Problem(key .. ": the pet cage item 82800")
				elseif lastId and id <= lastId then
					Problem(key .. ": ids not ascending at " .. id)
				else
					-- d0 is the lowest price of day `day`, the last scan included.
					local price, d0 = line:match("^%d+,(%d*),%d*,%d*,?(%d*)")
					if price ~= "" and (d0 == "" or tonumber(d0) > tonumber(price)) then
						Problem(key .. ": d0 missing or above the scan's price: " .. line)
					end
				end
				lastId = id
			end
			if data ~= "" and data:sub(-1) ~= "\n" then Problem(key .. ": data doesn't end in LF") end
			if tonumber(items) ~= count then Problem(("%s: items = %s, lines = %d"):format(key, items, count)) end
		end
	end
	if seen ~= houses then Problem(("%d houses, %d of them in the house form"):format(houses, seen)) end
	if not lastKey and not placeholder then Problem("no house found") end
	if hintsText then
		if placeholder then Problem("the placeholder has hints") end
		-- Only hint entries between TAB hints = { and TAB}, before the end.
		local rest = hintsText:gsub('\t\t{ key = "[^"\n]+", run = %d+, data = %[%[\n[%d,\n]-%]%] },\n', "")
		if rest ~= "\thints = {\n\t},\n}\n-- end\n" then Problem("hints: the block holds something besides hint entries") end
		local entries, seenHints, lastHints = select(2, hintsText:gsub("\n\t\t{ key = ", "")), 0, nil
		-- (No LF before an entry: see the houses above.)
		for key, run, data in hintsText:gmatch('\t\t{ key = "([^"\n]+)", run = (%d+), data = %[%[\n(.-)%]%] },\n') do
			seenHints = seenHints + 1
			if not houseKeys[key] then Problem("hints for a house the file doesn't have: " .. key) end
			if lastHints and key <= lastHints then Problem("hints not in key order: " .. key) end
			lastHints = key
			if run:match("^0") then Problem(key .. ": hints run " .. run) end
			if data == "" then Problem(key .. ": hints without lines (the house is left out then)") end
			local last
			for line in data:gmatch("([^\n]*)\n") do
				local id, kind, a, b, _, profit = line:match("^([1-9]%d*),([1-5]),(%d+),(%d+),([12]),(%d*)$")
				if not id then
					Problem(key .. ": hint line " .. line)
				elseif line:match(",0%d") or profit:match("^0") then
					Problem(key .. ": leading zero or no profit: " .. line)
				else
					local order = { tonumber(id), tonumber(kind), tonumber(a), tonumber(b) }
					-- Sorted by id, kind, a, b; the same four twice is not.
					local before = not last
					for index = 1, last and 4 or 0 do
						if order[index] ~= last[index] then
							before = last[index] < order[index]
							break
						end
					end
					if not before then Problem(key .. ": hint lines not in order (or twice) at " .. line) end
					last = order
				end
			end
		end
		if seenHints ~= entries then Problem(("%d hint entries, %d of them in the hints form"):format(entries, seenHints)) end
	end
	return problems
end

do
	local problems = Strict(ROOT .. "tools/marketdata/fixtures/example.lua")
	Check("strict: the wiki's example keeps the rules", #problems == 0, table.concat(problems, "; "))
	local MDx = NewMD(ROOT .. "tools/marketdata/fixtures/example.lua")
	Check("example: ok", MDx.Load() == "ok" and #MDx.Houses() == 2)
	local r = MDx.Record("Region-PvE - Horde", 2589)
	Check("example: linen", r and r.l == 120 and r.n == 500 and r.o == 12 and r.d[DAY - 3] == 125)
	problems = Strict(ROOT .. "EldoUI_MarketData/Data.lua")
	Check("strict: the placeholder keeps the rules", #problems == 0, table.concat(problems, "; "))
end

-- A file at the uploader's own place (.../EldoUI_MarketData/Data.lua) is
-- checked as strictly as anywhere: only the placeholder's tag in line 1
-- makes the short form.
do
	local dir = os.tmpname()
	os.remove(dir)
	os.execute(("mkdir -p %s/EldoUI_MarketData"):format(dir))
	local at = dir .. "/EldoUI_MarketData/Data.lua"
	local function Put(text)
		local out = assert(io.open(at, "wb"))
		out:write(text)
		out:close()
	end
	local handle = assert(io.open(ROOT .. "tools/marketdata/fixtures/example.lua", "rb"))
	local example = handle:read("*a")
	handle:close()
	Put(example)
	Check("in place: the example keeps the rules there too", #Strict(at) == 0, table.concat(Strict(at), "; "))
	Put((example:gsub("made = %d+,", "made = 0,", 1)))
	Check("in place: made = 0 fails there too", #Strict(at) > 0)
	Put((example:gsub("\n\t\t{ key = .-%]%] },", "")))
	Check("in place: a file without houses fails there too", #Strict(at) > 0)
	handle = assert(io.open(ROOT .. "EldoUI_MarketData/Data.lua", "rb"))
	local placeholder = handle:read("*a")
	handle:close()
	Put((placeholder:gsub("houses = {},", "houses = { { key = \"x - Horde\", at = 1, day = 0, items = 0, data = [[\n]] } },", 1)))
	Check("in place: a placeholder with houses fails", #Strict(at) > 0)
	os.remove(at)
	os.execute(("rm -r %s"):format(dir))
end

-- Houses without items: make_sample --items 0 writes "data = [[" and
-- "]] }," on consecutive lines (the contract's empty house), which keeps
-- the rules and loads; a blank line between them breaks them.
do
	local empty = os.tmpname()
	local ok = os.execute(("python3 %stools/marketdata/make_sample.py %s --items 0 --at %d"):format(ROOT, empty, AT))
	if ok == 0 or ok == true then
		local problems = Strict(empty)
		Check("empty houses: keep the rules", #problems == 0, table.concat(problems, "; "))
		local handle = io.open(empty, "rb")
		local text = handle:read("*a")
		handle:close()
		Check("empty houses: data = [[ LF ]] },", select(2, text:gsub("items = 0, data = %[%[\n%]%] },\n", "")) == 3)
		local MDe = NewMD(empty)
		Check("empty houses: load, no items", MDe.Load() == "ok" and #MDe.Houses() == 3 and #MDe.Keys("Region-PvE - Horde") == 0
			and MDe.Record("Region-PvE - Horde", 2589) == nil)
		local blank = io.open(empty, "wb")
		blank:write((text:gsub("items = 0, data = %[%[\n%]%] },", "items = 0, data = [[\n\n]] },", 1)))
		blank:close()
		problems = Strict(empty)
		Check("empty houses: a blank line breaks the rules", #problems > 0)
		os.remove(empty)
	else
		Check("empty houses: make_sample.py runs", false)
	end
end

-- Pattern hints (optional): fixtures/hints.lua is what the price server's
-- renderer writes (wow-auktionen: tests/fixtures/marketdata-hints.lua).
do
	local file = ROOT .. "tools/marketdata/fixtures/hints.lua"
	local problems = Strict(file)
	Check("hints: the server's file keeps the rules", #problems == 0, table.concat(problems, "; "))
	local MDh = NewMD(file)
	Check("hints: ok", MDh.Load() == "ok", MDh.Status())
	local A, H, N, RUN = "Mal'Ganis.EU - Alliance", HORDE, NEUTRAL, 1796890000
	local list = MDh.Hints(A, 1, RUN + 60)
	Check("hints: weekday and demand for item 1", list and #list == 2
		and list[1].kind == 1 and list[1].a == 2 and list[1].b == 6 and list[1].verdict == 1 and list[1].profit == 12737
		and list[2].kind == 5 and list[2].a == 18 and list[2].b == 22 and list[2].verdict == 2 and list[2].profit == nil)
	list = MDh.Hints(A, 19019, RUN)
	Check("hints: houses", list and #list == 1 and list[1].kind == 3 and list[1].a == 3 and list[1].b == 100 and list[1].profit == 8478)
	list = MDh.Hints(N, 2589, RUN)
	Check("hints: dip", list and #list == 1 and list[1].kind == 4 and list[1].a == 70 and list[1].b == 24 and list[1].verdict == 2)
	Check("hints: none for others", MDh.Hints(A, 2589, RUN) == nil and MDh.Hints(H, 2589, RUN) == nil and MDh.Hints(A, "1", RUN) == nil)
	local run, count = MDh.HintsRun(A)
	Check("hints: run and count", run == RUN and count == 4 and MDh.HintsRun(H) == nil)
	Check("hints: 14 days, not longer", MDh.Hints(A, 1, RUN + 14 * 86400) ~= nil and MDh.Hints(A, 1, RUN + 14 * 86400 + 1) == nil)
	Check("hints: the prices as without", MDh.Record(N, 2589).l == 40 and MDh.Record(A, 4711).d[20797 - 13] == 5)
	local MDx = NewMD(ROOT .. "tools/marketdata/fixtures/example.lua")
	Check("hints: none in a file without", MDx.Load() == "ok" and MDx.Hints(HORDE, 2589, AT) == nil and MDx.HintsRun(HORDE) == nil)

	-- What doesn't fit is left out; the status never changes.
	local MDb = NewMD(nil)
	local house = { key = HORDE, at = AT, day = DAY, items = 1, data = "2589,120,500,12,110\n" }
	local lines = table.concat({
		"2589,1,2,6,1,500",      -- ok
		"2589,1,0,6,1,",         -- no weekday 0
		"2589,1,8,6,1,",         -- or 8
		"2589,2,24,1,1,",        -- no hour 24
		"2589,3,4,50,1,",        -- no house 4
		"2589,3,1,101,1,",       -- over 100 %
		"2589,4,0,24,1,",        -- a dip under 0 %
		"2589,4,70,169,1,",      -- more than a week
		"2589,5,22,24,2,",       -- ok: until midnight
		"2589,6,1,1,1,",         -- no kind 6
		"2589,2,5,20,3,",        -- no verdict 3
		"2589,2,5,20,1,x",       -- not a number
		"2589,2,5,20,1",         -- a field short
		"2589,2,5,20,1,5,6",     -- a field more
		"82800,2,5,20,1,",       -- the pet cage
		"0,2,5,20,1,",           -- no item 0
		"2589,2,5,20,1,0",       -- ok, without a profit
	}, "\n") .. "\n"
	Check("hints: a bad block keeps the status", MDb.Adopt({ version = 1, houses = { house }, hints = {
		{ key = HORDE, run = AT, data = lines },
		{ key = "Region-PvE - Alliance", run = AT, data = "2589,2,5,20,1,\n" },
		{ key = HORDE, run = "x", data = "4711,2,5,20,1,\n" },
		"x",
	} }) == "ok")
	list = MDb.Hints(HORDE, 2589, AT)
	Check("hints: only the lines that fit", list and #list == 3 and list[1].kind == 1 and list[1].profit == 500
		and list[2].kind == 5 and list[2].b == 24 and list[3].kind == 2 and list[3].profit == nil, list and #list)
	Check("hints: none for a house the file doesn't have", MDb.Hints("Region-PvE - Alliance", 2589, AT) == nil)
	Check("hints: an entry without a whole run is left out", MDb.Hints(HORDE, 4711, AT) == nil)
	Check("hints: hints that aren't a table", MDb.Adopt({ version = 1, houses = { house }, hints = "x" }) == "ok"
		and MDb.Hints(HORDE, 2589, AT) == nil and MDb.HintsRun(HORDE) == nil)
	local many = {}
	for id = 1, MDb.HINT_MAX + 100 do many[id] = id .. ",2,5,20,1," end
	MDb.Adopt({ version = 1, houses = { house }, hints = { { key = HORDE, run = AT, data = table.concat(many, "\n") .. "\n" } } })
	Check("hints: at most HINT_MAX lines a house", select(2, MDb.HintsRun(HORDE)) == MDb.HINT_MAX
		and MDb.Hints(HORDE, MDb.HINT_MAX, AT) and MDb.Hints(HORDE, MDb.HINT_MAX + 1, AT) == nil)
	Check("hints: version 2 has none", MDb.Adopt({ version = 2, houses = { house }, hints = { { key = HORDE, run = AT, data = "1,2,5,20,1,\n" } } }) == "old"
		and MDb.Hints(HORDE, 1, AT) == nil)

	-- The byte-exact rules catch broken blocks.
	local handle = assert(io.open(file, "rb"))
	local text = handle:read("*a"):gsub("\r\n", "\n")
	handle:close()
	-- (from nil: the file as it is, which keeps the rules.)
	local function Broken(name, from, to)
		local changed, n = text, 1
		if from then changed, n = text:gsub(from, to, 1) end
		if n ~= 1 then
			Check("hints: " .. name .. " (the change didn't apply)", false)
			return
		end
		local out = os.tmpname()
		local write = assert(io.open(out, "wb"))
		write:write(changed)
		write:close()
		local found = Strict(out)
		if from then
			Check("hints: " .. name .. " breaks the rules", #found > 0)
		else
			Check("hints: " .. name .. " keeps the rules", #found == 0, table.concat(found, "; "))
		end
		os.remove(out)
	end
	Broken("the file with LF")
	Broken("lines out of order", "1,1,2,6,1,12737\n1,5,18,22,2,\n", "1,5,18,22,2,\n1,1,2,6,1,12737\n")
	Broken("a line twice", "4711,2,5,20,1,5811\n", "4711,2,5,20,1,5811\n4711,2,5,20,1,5811\n")
	Broken("a leading zero", "4711,2,5,20", "4711,2,05,20")
	Broken("kind 6", "4711,2,", "4711,6,")
	Broken("a letter", "8478\n", "8478x\n")
	Broken("a house the file doesn't have", '{ key = "Region%-PvE %- Neutral", run', '{ key = "Region-PvE - Other", run')
	Broken("houses after hints", "\t},\n\thints = {\n", "\t},\n\thints = {\n\t},\n\thouses = {\n")
end

-- Full size: a sample of 3 x 7,500 items, or the files given.
local files = {}
for index = 1, #arg do files[#files + 1] = arg[index] end
if #files == 0 then
	local out = os.tmpname()
	local ok = os.execute(("python3 %stools/marketdata/make_sample.py %s --at %d"):format(ROOT, out, AT))
	if ok == 0 or ok == true then files[1] = out else print("make_sample.py did not run; full-size check skipped") end
end
for _, file in ipairs(files) do
	local handle = io.open(file, "rb")
	local size = handle and handle:seek("end")
	if handle then handle:close() end
	collectgarbage("collect")
	local before = collectgarbage("count")
	MD = NewMD(file)
	local started = os.clock()
	local status = MD.Load()
	local loaded = os.clock() - started
	collectgarbage("collect")
	local memory = collectgarbage("count") - before
	Check("full size: loads " .. file, status == "ok", status)
	local problems = Strict(file)
	Check("full size: keeps the byte-exact rules " .. file, #problems == 0, table.concat(problems, "; "))
	local houses = MD.Houses()
	local lines = 0
	started = os.clock()
	for _, house in ipairs(houses) do
		local index = MD.Index(MD.House(house.key))
		local count, bad = 0, 0
		for id in pairs(index) do
			count = count + 1
			if id ~= 82800 and not MD.Record(house.key, id) then bad = bad + 1 end
		end
		lines = lines + count
		Check("full size: " .. house.key .. " lines = items", not house.count or house.count == count, ("%s / %s"):format(count, house.count))
		Check("full size: " .. house.key .. " every line a record", bad == 0, bad)
	end
	local recordTime = os.clock() - started
	started = os.clock()
	local found = 0
	for _, house in ipairs(houses) do
		local _, list = MD.Bargains({ market = house.key, percent = 70, minDays = 5, minCopper = 20000, today = math.floor(house.at / 86400) })
		found = found + #list
	end
	local bargainTime = os.clock() - started
	print(("market data %s: %.0f KB, %d houses, %d items; load %.1f ms, %.0f KB in memory; every record %.0f ms; bargains %.0f ms (%d)")
		:format(file:match("[^/]+$"), (size or 0) / 1024, #houses, lines, loaded * 1000, memory, recordTime * 1000, bargainTime * 1000, found))
	if file ~= arg[1] and not arg[1] then os.remove(file) end
end

print(("Market data: %d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
