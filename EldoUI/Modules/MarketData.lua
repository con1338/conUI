-- conUI market data: auction prices from a price server, read from the
-- companion addon EldoUI_MarketData.
--
-- An addon can't read files or the network while the game runs. A program
-- on the player's PC (the uploader of the price website) writes
-- Interface\AddOns\EldoUI_MarketData\Data.lua; the game reads it when the
-- addon loads, so new data arrive with a login or a /reload. conUI ships
-- the folder with an empty placeholder (no houses).
--
-- The file's format is the contract between the two projects
-- (docs/wiki/auction-market-data.md): a global EldoUI_MarketData =
-- { version = 1, made, days, houses = { { key, at, day, items, data } } },
-- optionally with hints = { { key, run, data } } (MD.Hints).
-- Each house's data is ONE long string, one line per item:
--   id,price,units,offers,d0,d1,...
-- price/units/offers: lowest unit buyout, units and listings in the house's
-- last scan (empty when the item wasn't listed then); dK: the lowest price
-- of UTC day (day - K), empty for a day without one. A table literal of
-- hundreds of thousands of numbers would break Lua 5.1's limit of
-- constants per function, so this file cuts the strings itself.
--
-- Pure Lua: this file asks the game for nothing but the companion addon's
-- load, and it never writes saved variables. Server records are read-only
-- tables made on demand (kept while something uses them); the Auction module merges them
-- with the player's own prices (MD.Merge) and never stores them.
-- Written from scratch for conUI.
local _, E = ...
local MD = {}
E.MarketData = MD

local floor, tonumber, type = math.floor, tonumber, type
local find, sub, gmatch = string.find, string.sub, string.gmatch

MD.ADDON = "EldoUI_MarketData"
MD.GLOBAL = "EldoUI_MarketData"
MD.VERSION = 1
MD.PET_CAGE = 82800          -- every caged pet shares this item ID; conUI keys pets as "p<species>"
MD.MAX_DAYS = 60             -- daily lows further back are ignored

-- status: nil (not asked yet), "ok", "empty" (the placeholder or no
-- houses), "missing", "disabled", "failed", "combat", "old" (a version
-- this conUI doesn't read), "bad" (not the expected shape)
-- hints: the optional pattern hints per house key (MD.Hints).
local status, data, houses, hints

local function Whole(value)
	return type(value) == "number" and value >= 0 and value < math.huge and floor(value) == value
end

-- A copy of the house table as this file trusts it, or nil.
local function ReadHouse(raw)
	if type(raw) ~= "table" then return end
	local key, at, day, text = raw.key, raw.at, raw.day, raw.data
	if type(key) ~= "string" or not key:find(" %- ") or not Whole(at) or not Whole(day) or type(text) ~= "string" then return end
	if text ~= "" and sub(text, -1) ~= "\n" then text = text .. "\n" end
	return { key = key, at = at, day = day, count = Whole(raw.items) and raw.items or nil, text = "\n" .. text,
		records = setmetatable({}, { __mode = "v" }), index = nil }
end

-- Pattern hints (optional in format 1, docs/wiki/auction-market-data.md):
-- per house one line per pattern, id,kind,a,b,verdict,profit. Kinds:
-- 1 weekday (a, b: buy and sell day, 1 Monday ... 7 Sunday), 2 hour (a, b:
-- buy and sell hour), 3 houses (a: the house to sell in, 1 Alliance,
-- 2 Horde, 3 neutral; b: percent of the days it held), 4 dip (a: buy under
-- a % of the usual price, b: sell after b hours), 5 demand (a, b: first
-- hour and end of the four hours with the most sales). Hours in Berlin
-- time. verdict 1 strong, 2 medium; profit: the mean profit per unit in
-- the server's backtest, copper after the cut (empty: none). Only hints
-- in range are kept, at most MD.HINT_MAX lines per house; a hints block
-- that doesn't fit is left out and never changes the status.
MD.HINT_MAX = 500
MD.HINT_AGE = 14 * 86400     -- older hints are not shown
local HINT_RANGE = {
	{ 1, 7, 1, 7 },          -- weekday
	{ 0, 23, 0, 23 },        -- hour
	{ 1, 3, 0, 100 },        -- houses
	{ 1, 99, 1, 168 },       -- dip
	{ 0, 23, 0, 24 },        -- demand
}

local function ReadHints(raw)
	if type(raw) ~= "table" then return end
	local key, run, text = raw.key, raw.run, raw.data
	if type(key) ~= "string" or not key:find(" %- ") or not Whole(run) or type(text) ~= "string" then return end
	local byItem, count = {}, 0
	for line in gmatch(text, "[^\n]+") do
		if count >= MD.HINT_MAX then break end
		local id, kind, a, b, verdict, profit = line:match("^(%d+),(%d),(%d+),(%d+),(%d),(%d*)$")
		id, kind, a, b, verdict, profit = tonumber(id), tonumber(kind), tonumber(a), tonumber(b), tonumber(verdict), tonumber(profit)
		local range = kind and HINT_RANGE[kind]
		if range and id >= 1 and id ~= MD.PET_CAGE and a >= range[1] and a <= range[2] and b >= range[3] and b <= range[4]
			and (verdict == 1 or verdict == 2) then
			count = count + 1
			local list = byItem[id]
			if not list then
				list = {}
				byItem[id] = list
			end
			list[#list + 1] = { kind = kind, a = a, b = b, verdict = verdict, profit = profit and profit > 0 and profit or nil }
		end
	end
	if count > 0 then return { key = key, run = run, items = byItem, count = count } end
end

-- Takes the companion addon's table over (and drops the global, so only
-- this copy stays in memory). Returns the status.
function MD.Adopt(raw)
	data, houses, hints = nil, nil, nil
	if type(raw) ~= "table" then
		status = "bad"
		return status
	end
	if raw.version ~= MD.VERSION then
		status = Whole(raw.version) and "old" or "bad"
		return status
	end
	local list = {}
	for _, entry in ipairs(type(raw.houses) == "table" and raw.houses or {}) do
		local house = ReadHouse(entry)
		if house then list[house.key] = house end
	end
	data = { made = Whole(raw.made) and raw.made or nil, days = Whole(raw.days) and raw.days or nil }
	houses = list
	hints = {}
	if type(raw.hints) == "table" then
		for _, entry in ipairs(raw.hints) do
			local house = ReadHints(entry)
			if house and list[house.key] then hints[house.key] = house end
		end
	end
	status = next(list) and "ok" or "empty"
	return status
end

-- Loads EldoUI_MarketData (LoadOnDemand) once and takes its data. Out of
-- combat only; the caller tries again later on "combat".
function MD.Load()
	if status and status ~= "combat" then return status end
	local raw = rawget(_G, MD.GLOBAL)
	if raw == nil then
		if InCombatLockdown and InCombatLockdown() then
			status = "combat"
			return status
		end
		if not (C_AddOns and C_AddOns.GetAddOnInfo and C_AddOns.LoadAddOn) then
			status = "missing"
			return status
		end
		local name, _, _, _, reason = C_AddOns.GetAddOnInfo(MD.ADDON)
		if not name then
			status = "missing"
			return status
		end
		if reason == "DISABLED" or reason == "DEP_DISABLED" then
			status = "disabled"
			return status
		end
		local ok, loaded = pcall(C_AddOns.LoadAddOn, MD.ADDON)
		raw = rawget(_G, MD.GLOBAL)
		if not (ok and loaded) and raw == nil then
			status = "failed"
			return status
		end
	end
	MD.Adopt(raw)
	_G[MD.GLOBAL] = nil
	return status
end

function MD.Status() return status end
function MD.Ready() return status == "ok" end

-- When the server rendered the file (unix seconds), or nil.
function MD.Made() return data and data.made end

-- The house of a market key ("Region-PvE - Horde"), or nil.
function MD.House(market)
	return houses and type(market) == "string" and houses[market] or nil
end

-- Every house: { { key, at, count }, ... } sorted by key.
function MD.Houses()
	local list = {}
	for key, house in pairs(houses or {}) do list[#list + 1] = { key = key, at = house.at, count = house.count } end
	table.sort(list, function(a, b) return a.key < b.key end)
	return list
end

-- When the market's server data were scanned (unix seconds), or nil.
function MD.At(market)
	local house = MD.House(market)
	return house and house.at
end

-- The offset of each item's line in the house text. Built once per house,
-- the first time it is asked for (a few milliseconds for 7,500 items).
local function Index(house)
	local index = house.index
	if index then return index end
	index = {}
	for start, id in gmatch(house.text, "\n()(%d+)") do
		index[tonumber(id)] = start
	end
	house.index = index
	return index
end
MD.Index = Index

-- The fields of one line: id, price, units, offers, then the daily lows
-- (a list with nil gaps, length lows.n).
local function Fields(text, start)
	local stop = find(text, "\n", start, true)
	if not stop then return end
	local line = sub(text, start, stop - 1)
	local values, n = {}, 0
	for field in gmatch(line .. ",", "([^,]*),") do
		n = n + 1
		values[n] = tonumber(field)
	end
	values.n = n
	return values
end

-- A server record in the shape of the Auction module's own price records:
-- { l = last price, t = its time, n = units, o = listings, d = { [day] =
-- low }, m = lowest of the days, server = true }. l and t: the last scan's
-- lowest price; an item that wasn't listed then has its newest daily low
-- at the start of that day instead (and no n). Nil: no data for the key
-- (pets and any key that is not an item ID never have any).
local function Build(house, values)
	local record = { d = {}, server = true }
	local newestDay, newestLow, lowest
	for k = 0, math.min(values.n - 5, MD.MAX_DAYS - 1) do
		local low = values[5 + k]
		if Whole(low) and low > 0 then
			local day = house.day - k
			record.d[day] = low
			if not newestDay then newestDay, newestLow = day, low end
			if not lowest or low < lowest then lowest = low end
		end
	end
	local price = values[2]
	if Whole(price) and price > 0 then
		record.l, record.t = price, house.at
		record.n = Whole(values[3]) and values[3] or nil
		record.o = Whole(values[4]) and values[4] or nil
		local today = floor(house.at / 86400)
		if today == house.day and (not record.d[today] or price < record.d[today]) then record.d[today] = price end
		if not lowest or price < lowest then lowest = price end
	elseif newestDay then
		record.l, record.t = newestLow, newestDay * 86400
	else
		return
	end
	record.m = lowest
	return record
end

function MD.Record(market, key)
	if type(key) ~= "number" or key == MD.PET_CAGE or key < 1 or floor(key) ~= key then return end
	local house = MD.House(market)
	if not house then return end
	local record = house.records[key]
	if record ~= nil then return record or nil end
	local start = Index(house)[key]
	local values = start and Fields(house.text, start)
	record = values and Build(house, values) or false
	house.records[key] = record
	return record or nil
end

-- The last scan's lowest unit price of an item, and when (nil: not listed
-- in the last scan, or no data). For the Sniper's search order.
function MD.Lowest(market, key)
	local record = MD.Record(market, key)
	if record and record.t == MD.At(market) then return record.l, record.t end
end

-- The pattern hints of an item at a market: a list of { kind, a, b,
-- verdict, profit } in the file's order, or nil (none, or the server's
-- run older than MD.HINT_AGE before now). Read-only. Hints only, from the
-- server's look back at its own scans: nothing acts on them.
function MD.Hints(market, key, now)
	if type(key) ~= "number" or not hints or type(market) ~= "string" then return end
	local house = hints[market]
	if not house or house.run < (now or time()) - MD.HINT_AGE then return end
	return house.items[key]
end

-- When the server's pattern run behind a market's hints ran, and how many
-- hints it has (nil: none).
function MD.HintsRun(market)
	local house = hints and type(market) == "string" and hints[market]
	if house then return house.run, house.count end
end

-- Every item ID of a market (for name suggestions), in no order.
function MD.Keys(market)
	local house = MD.House(market)
	if not house then return {} end
	local list = {}
	for id in pairs(Index(house)) do
		if id ~= MD.PET_CAGE then list[#list + 1] = id end
	end
	return list
end

-- One item line read without making a record: price (last scan, or nil),
-- units, the median of the daily lows (with at least minDays of them among
-- the newest `window`), and the number of those days. For the bargain list
-- (MD.Bargains), so 7,500 items don't become 7,500 tables.
local scratch = {}
local function Usual(values, first, last, minDays)
	local count = 0
	for k = first, math.min(values.n - 5, last) do
		local low = values[5 + k]
		if Whole(low) and low > 0 then
			count = count + 1
			scratch[count] = low
		end
	end
	for i = count + 1, #scratch do scratch[i] = nil end
	if count < minDays or count == 0 then return nil, count end
	table.sort(scratch)
	local low = scratch[floor((count + 1) / 2)]
	local high = scratch[floor(count / 2) + 1]
	return floor(low + (high - low) / 2 + 0.5), count
end
MD.Usual = Usual

-- Days between the house's newest day (d0) and `today` (UTC day number):
-- the Auction module counts the HISTORY_DAYS days up to today, so of old
-- data only the newer days count.
local function Shift(house, today)
	return (today or floor(time() / 86400)) - house.day
end

-- Items whose last-scan price is at most `percent` % of their usual price
-- (median of the daily lows, with at least `minDays` days among the last
-- `window` days), whose usual price is at least `minCopper`. Works through
-- `budget` lines per call (nil: all) and returns done, a list so far. Pass
-- the same state table again to go on (spread over frames).
-- state = { market, percent, minDays, minCopper, window, today, budget }
function MD.Bargains(state)
	local house = MD.House(state.market)
	if not house then return true, {} end
	state.found = state.found or {}
	local text, pos = house.text, state.pos or 1
	-- dK is day (house.day - K); the Auction module counts the days
	-- today - (window - 1) .. today. So K runs from -shift (a file from a
	-- PC clock ahead: its newest days lie after today and don't count yet)
	-- to window - 1 - shift (old data: their oldest days have left).
	local shift = Shift(house, state.today)
	local first, last = math.max(0, -shift), (state.window or 14) - 1 - shift
	local budget = state.budget or math.huge
	local percent, minDays, minCopper = state.percent or 70, state.minDays or 5, state.minCopper or 0
	while budget > 0 do
		local start = find(text, "\n", pos, true)
		if not start or start >= #text then
			state.pos = #text + 1
			return true, state.found
		end
		local values = Fields(text, start + 1)
		if not values then
			state.pos = #text + 1
			return true, state.found
		end
		pos = start + 1
		budget = budget - 1
		local id, price = values[1], values[2]
		if last >= first and Whole(id) and id ~= MD.PET_CAGE and Whole(price) and price > 0 then
			local usual, days = Usual(values, first, last, minDays)
			if usual and usual >= minCopper and price * 100 <= usual * percent then
				local found = state.found
				found[#found + 1] = { itemID = id, price = price, units = values[3], offers = values[4], usual = usual, days = days,
					saving = usual - price, at = house.at }
			end
		end
	end
	state.pos = pos
	return false, state.found
end

-- Own record + server record = what the Auction module reads. Neither is
-- changed. The last price (l, t, n) is the newer one's (a tie keeps your
-- own); each day's low is the lower of both; m the lowest of the days up
-- to today. record.server marks a last price that came from the server.
-- now (the PC's time, optional): a server time more than MD.AHEAD seconds
-- after it is not trusted to be newer (a clock is wrong somewhere), so a
-- price of your own keeps its place; daily lows of days after today are
-- kept (they count once their day comes) but don't make m.
MD.AHEAD = 300

function MD.Future(server, now)
	return now ~= nil and type(server) == "table" and (tonumber(server.t) or 0) > now + MD.AHEAD
end

function MD.Merge(own, server, now)
	if type(server) ~= "table" then return own end
	if type(own) ~= "table" then return server end
	local merged = { d = {} }
	local ownTime, serverTime = tonumber(own.t) or 0, tonumber(server.t) or 0
	local serverNewer = serverTime > ownTime and not MD.Future(server, now)
	if type(own.l) ~= "number" or serverNewer then
		merged.l, merged.t, merged.n, merged.o, merged.server = server.l, server.t, server.n, server.o, true
	else
		merged.l, merged.t, merged.n = own.l, own.t, own.n
	end
	if type(own.d) == "table" then
		for day, low in pairs(own.d) do
			merged.d[day] = low
		end
	end
	for day, low in pairs(server.d or {}) do
		local mine = merged.d[day]
		if type(mine) ~= "number" or low < mine then merged.d[day] = low end
	end
	local today = now and floor(now / 86400)
	local lowest
	for day, low in pairs(merged.d) do
		if type(low) == "number" and (not today or day <= today) and (not lowest or low < lowest) then lowest = low end
	end
	merged.m = lowest or merged.l
	return merged
end

-- Test hook: forget everything (the offline tests load several files).
function MD.Reset()
	status, data, houses, hints = nil, nil, nil, nil
end
