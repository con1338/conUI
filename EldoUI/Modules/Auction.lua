-- EldoUI Auction House: Shopping List, Quick Sell, Cancel Undercut and Sniper tabs added
-- to the game's auction window, in the EldoUI look, plus a price database built
-- from the player's searches (EldoUI's tabs and the game's own Buy tab) and
-- full scans, crafting costs and
-- disenchant values in the tooltip.
--
-- Blizzard element "auction-house": EldoUI only changes the
-- auction window when the player ticks "Let EldoUI change this" under
-- Blizzard UI:
--   skin     EldoUI look for Blizzard's own screens (reload to undo)
--   move     mover and scale for the window
--   improve  EldoUI's Shopping List / Quick Sell / Cancel Undercut / Sniper tabs and the
--            tab the window opens on
-- Saved prices and the tooltip lines don't change Blizzard's window, so they
-- follow this module's own switches.
--
-- Rules this module keeps (the auction house is protected on Forever):
--   * Every Post, Buy and Cancel comes from one click or key press of the
--     player, one action per press. Nothing is queued to act later, nothing
--     buys, bids, confirms or posts on its own. Buying happens in Blizzard's
--     own buy screen, except on the Sniper tab: there a click on Buy, or the
--     key "Sniper: confirm, buy or scan", does one purchase step (a
--     commodity takes two presses: ask for the price, then confirm it), and
--     a click on Post posts one bought item.
--   * The auction house is asked for data when the player presses
--     Search / Scan / Full scan / Refresh, clicks an item to sell or presses
--     the Sniper key with nothing to confirm or buy. The one
--     exception is the Sniper: after the player's Start click it searches
--     its watched items by itself, one at a time and no faster than its
--     interval, only while the auction window stays open (it stops when the
--     window closes or the player clicks Stop). Every request waits for the
--     game's throttle (AUCTION_HOUSE_THROTTLED_SYSTEM_READY), and the
--     Sniper waits while a search of the player's own is under way. A full
--     scan is one C_AuctionHouse.ReplicateItems() call, which Blizzard
--     allows once every 15 minutes.
--   * Blizzard's window is never reparented or given new fields; EldoUI's
--     panel lies on top of it while one of its tabs is open. Only then are
--     the few Blizzard screens it replaces put away (NATIVE_SCREENS: the
--     Buy, Sell and Auctions screens and the window title), one by one, and
--     each comes back exactly as it was when a Blizzard tab is picked, the
--     window closes or the Improve switch goes off.
--
-- WoW: Forever uses the modern auction house (C_AuctionHouse, Buy / Sell /
-- Auctions tabs) with 2 / 8 / 24 hour durations and copper-exact prices.
-- Blizzard_AuctionHouseUI loads on Forever ("mainline" game type with a
-- Camelot data file); the classic AuctionFrame does not exist there, so
-- EldoUI has no classic auction house path.
-- Written from scratch for EldoUI; no code, text or media from other addons.
local _, E = ...
local L = E.L
local DEFAULT_TREND_THRESHOLD = 15
local Deals = {}

local M = E:NewModule("Auction", {
	title = "Auction House",
	desc = "Shopping lists, quick selling with price checks, canceling, a sniper for watched items, full scans, crafting costs and a price database for the auction house.",
	category = "Items & Economy",
	conflicts = { "Auctionator", "aux-addon" },
	frames = { "EldoUI_AuctionPanel", "EldoUI_AuctionTabRail" },
	movers = { "EldoUI_AuctionWindow" },
	blizzard = { "auction-house" },
	savedKeys = { "profile.modules.Auction", "EldoUIDB.auction" },
	optionsPage = "module:Auction",
	presets = { "Clean", "Compact", "Large", "Ledger", "Overview", "Standard" },
	defaults = {
		undercutMode = "percent",   -- "percent" or "fixed"
		undercutPercent = 0,        -- percent below the lowest price
		undercutFixed = 1,          -- copper below the lowest price
		duration = 2,               -- 1 short, 2 medium, 3 long
		dealPercent = 20,
		dealGold = 0,
		dealQuality = "any",
		dealClass = "any",
		dealUsable = false,
		watchAlert = "chat",
		-- Sniper tab
		snipeInterval = 5,          -- seconds between two sniper searches (at least 2)
		snipePercent = 80,          -- the limit a new sniper target starts with: percent of the usual price
		snipeSessionGold = 100,     -- gold the sniper may spend until you reset it or reload
		snipeSound = true,
		snipeFlash = true,
		snipeLock = 0.5,            -- seconds before the key may buy a new or changed hit (0 = off)
		snipeRelist = "lowest",     -- offer to post bought items: lowest (just under the cheapest listing), usual, off
		-- Crafting Profit tab
		craftMinMargin = 20,        -- a good plan earns at least this percent of what it costs
		craftMinSilver = 20,        -- and at least this much silver per crafted item
		craftMaxCrafts = 5,         -- the most crafts one plan counts with
		craftOwnUse = true,         -- your bags and bank count (off: the plan counts as if you had nothing)
		craftOwnFree = false,       -- your own materials cost nothing (off: their market value)
		craftInterval = 2,          -- seconds between two searches of a profit check (at least 2)
		-- AH Comparison tab
		compareMinMargin = 20,      -- a good row earns at least this percent of what it costs
		compareMinSilver = 20,      -- and at least this much silver per unit
		compareMaxQty = 20,         -- the most units of one item on a buy list
		compareMaxGold = 100,       -- the most gold one buy list may cost (at its highest prices)
		compareMaxAge = 24,         -- hours: older prices of the other house are not current
		compareCheckAge = 60,       -- minutes: a check's (or full scan's) listings count this long, also after the window closed
		compareUnsure = false,      -- buy also without a usual price there, and weapons and armor
		compareCandidates = 40,     -- the most items one check searches
		compareInterval = 2,        -- seconds between two searches of a check (at least 2)
		exportScans = false,        -- keep each full scan as JSON for your own website (EldoUIAuctionExport)
		-- Prices from a price server (EldoUI_MarketData, written by a program on your PC)
		marketData = true,          -- read them; off: only your own prices count
		serverDealPercent = 70,     -- a server bargain lies at or under this percent of its usual price
		serverDealDays = 5,         -- and has at least this many daily lows
		serverDealGold = 2,         -- and a usual unit price of at least this much gold
		tooltipHints = true,        -- the server's pattern hints as Pattern rows in the tooltip
		underprice = 40,
		rememberPrice = true,       -- use your last posted price when nobody else sells the item
		defaultTab = "none",        -- open on this EldoUI tab, stored as: none, Shopping, Selling, Cancelling, Sniper, Crafting, Compare (spelling: ok)
		tooltip = true,
		tooltipUsual = true,
		tooltipTrend = true,
		tooltipVendorNote = true,
		trendThreshold = DEFAULT_TREND_THRESHOLD,
		tooltipVendor = true,
		tooltipDisenchant = true,
		knownTint = true,           -- tint recipes, mounts, pets and toys you already have
		tooltipCrafting = true,
		craftingPrices = true,      -- remember recipes when a profession window is open
		-- Look (style presets set these)
		rowHeight = 20,
		iconSize = 36,
		fontSize = 13,
		zebra = true,
		headerAccent = true,
		moneyStyle = "general",     -- general (Fonts and text > Money) / icons / letters / short
	},
})

local floor, max, min = math.floor, math.max, math.min
local AH = C_AuctionHouse
local auctionVisit = 0
-- Changes each time the auction window opens or closes (the Sniper's runs
-- belong to one visit).
function M.Visit() return auctionVisit end
local RECENT_MAX = 30
local HISTORY_DAYS, WEEK_DAYS = 14, 7
local MIN_USUAL_DAYS = 3
local POST_HISTORY_MAX = 100
local IS_FOREVER = (function()
	local build = select(4, GetBuildInfo())
	return build and build >= 16000 and build < 20000
end)()
-- Duration index (what the API takes) -> hours, for the labels.
local DURATION_HOURS = IS_FOREVER and { 2, 8, 24 } or { 12, 24, 48 }

local TABS = { "Shopping", "Selling", "Cancelling", "Sniper", "Crafting", "Compare" }
-- Names that say what each tab adds next to Blizzard's Buy, Sell and
-- Auctions tabs; the keys stay the stored ones.
local TAB_TITLES = E:TranslateValues({ Shopping = E.Key("Shopping List"), Selling = E.Key("Quick Sell"), Cancelling = E.Key("Cancel Undercut"),
	Sniper = E.Key("Sniper"), Crafting = E.Key("Crafting Profit"), Compare = E.Key("AH Comparison") })


---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------
local function Call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

-- Returns every result of the function, or nil when it is missing or
-- fails. All of them: GetReplicateItemInfo has 18 (buyout is the 10th,
-- the item ID the 17th).
local function Results(ok, ...)
	if ok then return ... end
end

local function Get(fn, ...)
	if type(fn) ~= "function" then return nil end
	return Results(pcall(fn, ...))
end

local IsSecret = E.Secret

-- Forever's own auction house shows the required level of weapons and
-- armor instead of their item level (the game's AuctionHouse_
-- ShouldUseRequiredLevel). EldoUI's lists follow it when the game says so.
local function UsesRequiredLevel()
	local fn = _G.AuctionHouse_ShouldUseRequiredLevel
	if type(fn) ~= "function" or not (AH and AH.GetItemKeyRequiredLevel) then return false end
	local ok, use = pcall(fn)
	return ok and use == true
end

-- The level shown after an item's name: the required level (true as the
-- second value) or the item level. Nil for commodities and items without
-- one.
local function ItemKeyLevel(itemKey, commodity)
	if commodity or type(itemKey) ~= "table" then return nil end
	if UsesRequiredLevel() then
		local info = Get(AH.GetItemKeyInfo, itemKey)
		if type(info) == "table" and info.isEquipment == false then return nil end
		local level = Get(AH.GetItemKeyRequiredLevel, itemKey)
		if IsSecret(level) or type(level) ~= "number" or level <= 0 then return nil end
		return level, true
	end
	local level = itemKey.itemLevel
	if IsSecret(level) or type(level) ~= "number" or level <= 1 then return nil end
	return level, false
end

-- An item key's tooltip: the game's sample link first (it carries random
-- suffix stats such as "of the Bear"), else the item key with its
-- required level.
local function SetItemKeyTooltip(tooltip, itemKey)
	if type(itemKey) ~= "table" then return end
	local link = Get(AH and AH.GetItemKeySampleLink, itemKey)
	if not IsSecret(link) and type(link) == "string" and link ~= "" and tooltip.SetHyperlink then
		if Call(tooltip.SetHyperlink, tooltip, link) then return end
	end
	if tooltip.SetItemKey then
		local required = Get(AH and AH.GetItemKeyRequiredLevel, itemKey)
		Call(tooltip.SetItemKey, tooltip, itemKey.itemID, itemKey.itemLevel, itemKey.itemSuffix, required)
	elseif itemKey.itemID then
		tooltip:SetItemByID(itemKey.itemID)
	end
end

local function AHReady()
	if not AH or not AH.IsThrottledMessageSystemReady then return true end
	local ok, ready = pcall(AH.IsThrottledMessageSystemReady)
	return not ok or ready
end

local function PriceSorts()
	local order = Enum.AuctionHouseSortOrder
	if not order then return {} end
	return { { sortOrder = order.Price, reverseSort = false } }
end

local function QualityColor(quality)
	if quality and C_Item.GetItemQualityColor then
		local r, g, b = C_Item.GetItemQualityColor(quality)
		if r then return r, g, b end
	end
	local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
	if color then return color.r, color.g, color.b end
	return 1, 1, 1
end

local function KeyString(itemKey)
	return ("%d:%d:%d:%d"):format(itemKey.itemID or 0, itemKey.itemLevel or 0, itemKey.itemSuffix or 0, itemKey.battlePetSpeciesID or 0)
end

-- Price database key: the item ID, or "p<species>" for caged battle pets.
local function DBKey(itemID, speciesID)
	if speciesID and speciesID > 0 then return "p" .. speciesID end
	return itemID
end

local function DBKeyFromItemKey(itemKey)
	return DBKey(itemKey.itemID, itemKey.battlePetSpeciesID)
end

local function DBKeyFromLink(link, itemID)
	local species = type(link) == "string" and link:match("battlepet:(%d+)")
	if species then return "p" .. species end
	return itemID or (link and Get(C_Item.GetItemInfoInstant, link))
end

local function IsPrice(price)
	return not IsSecret(price) and type(price) == "number" and price > 0 and price < math.huge
end

local function VendorPrice(item)
	if IsSecret(item) or not item then return 0 end
	local price = select(11, Get(C_Item.GetItemInfo, item))
	return IsPrice(price) and price or 0
end

-- Money in the Money style (Fonts and text page), or the window's own choice.
local function Money(copper)
	if not copper then return "" end
	return E:FormatMoney(floor(copper + 0.5), M.db and M.db.moneyStyle)
end

local function TimeLeft(seconds)
	if not seconds then return "" end
	if seconds >= 3600 then return L["%dh"]:format(floor(seconds / 3600 + 0.5)) end
	if seconds >= 60 then return L["%dm"]:format(floor(seconds / 60 + 0.5)) end
	return L["%ds"]:format(seconds)
end

local function Today()
	return floor(time() / 86400)
end

---------------------------------------------------------------------------
-- Saved data: EldoUIDB.auction
--   prices[realm][key] = { l = last price, m = lowest of the kept days,
--                          t = time of the last price, d = { [day] = price } }
--   posted[realm][key] = your last posted unit price
--   history[realm]     = { { i = key, p = price, q = quantity, t = time } }
--   packed[realm]      = prices, posted and history of another auction
--                        house as one packed string (below)
--   lists              = { { name = "...", terms = { "..." } } }
--   recent             = { "term", ... }   newest first, at most 30
--   favourites        = { [itemID] = true }
--   watch[key]        = the watch list: a target price in copper, or a
--                       table with the Sniper's settings (Deals.Rule)
--   chars[charKey]     = { counts = { [itemID] = listed }, updated = time }
--   recipes[itemID]    = crafting costs (below)
--   known[charKey][profession] = { at = time, recipes = { [recipeID] =
--                        { name, out = item made, n = average made,
--                          r = { { id, count } } } } }: the recipes each
--                        character knows, for the Crafting Profit tab
--   vendorItems[itemID] = true: the player buys it at a vendor (Crafting
--                        Profit never puts it on a buy list)
--   fullScan, fullScanInfo[realm] = the last full scan and when it ran
-- EldoUIAuctionExport[realm] (its own saved variable, only with "Save full
-- scans for a website" on) = the last whole full scan of each house as
-- JSON text, which a program on your PC sends to your own website after
-- the game wrote the file (section "Website export" below).
-- The Profession Planner adds shopping lists to `lists`; the Alts window
-- and the bags read `chars`. Store() fills a missing part and never
-- replaces one that is there.
---------------------------------------------------------------------------
E:RegisterStore("auction", { owner = "Auction",
	shape = "prices, posted and history per realm (other auction houses packed); lists, recent searches, favorites, recipes and watch targets; chars and known recipes per character" })
-- Its title, shown translated: L["Full scans for your website"]
E:RegisterStore("EldoUIAuctionExport", { savedVariable = "EldoUIAuctionExport", owner = "Auction", title = "Full scans for your website",
	shape = "the last whole full scan of each auction house as JSON text, while Save full scans for a website is on" })

local function Store()
	EldoUIDB.auction = EldoUIDB.auction or {}
	local store = EldoUIDB.auction
	store.prices = store.prices or {}
	store.posted = store.posted or {}
	store.history = store.history or {}
	store.lists = store.lists or {}
	store.recent = store.recent or {}
	store.favourites = store.favourites or {}
	store.watch = store.watch or {}
	store.chars = store.chars or {}
	store.packed = store.packed or {}
	store.vendorItems = store.vendorItems or {}
	return store
end
M.Store = Store

-- Continue using the existing regional and named-market keys. Only a
-- confirmed ruleset or a readable legacy realm can own saved prices.
local legacySource, legacyRealm, house
-- The market of a house kind ("Alliance", "Horde", "Neutral"); nil: the
-- house of this visit, else the player's faction.
local function MarketOf(kind)
	local normalized = E.PlainCall(GetNormalizedRealmName)
	local realm = type(normalized) == "string" and normalized ~= "" and normalized or E:ReadableRealmName()
	if E.PlainCall(RegionalUniqueNamesEnabled) == true or (E:IsForeverClient() and not realm) then
		local ruleset = E:KnownRulesetName()
		if not ruleset then return end
		realm = "Region-" .. ruleset
	else
		if not realm then return end
		if realm ~= legacySource then
			local connected = E.PlainCall(C_AutoComplete and C_AutoComplete.GetAutoCompleteRealms)
			local first
			if type(connected) == "table" and (not canaccesstable or canaccesstable(connected)) then
				for _, entry in ipairs(connected) do
					local name = E.Plain(entry)
					if type(name) == "string" and name ~= "" and (not first or name < first) then first = name end
				end
			end
			legacySource, legacyRealm = realm, first or realm
		end
		realm = legacyRealm
	end
	local faction = kind or house or E.PlainCall(UnitFactionGroup, "player")
	if faction ~= "Alliance" and faction ~= "Horde" and faction ~= "Neutral" then return end
	return ("%s - %s"):format(realm, faction)
end
local function RealmKey() return MarketOf() end

-- A visit needs a readable auctioneer faction. Away from the auction
-- house the player's faction still selects the saved market. The goblin
-- auctioneers of the neutral houses (Booty Bay, Gadgetzan, Everlook)
-- belong to no faction group: the game answers a plain nil for them, not
-- "Neutral". Read as "Unknown", the neutral house had no market, so the
-- full scan said it wasn't available and no price was saved there (seen
-- in the game on 09.12.2026). Only a failed call or a secret answer stays
-- "Unknown".
local NEUTRAL_CUT, FACTION_CUT = 0.15, 0.05
local function ReadHouse()
	if E.PlainCall(UnitExists, "npc") ~= true then return "Unknown" end
	if type(UnitFactionGroup) ~= "function" then return "Unknown" end
	local ok, faction = pcall(UnitFactionGroup, "npc")
	if not ok or IsSecret(faction) then return "Unknown" end
	if faction == nil or faction == "Neutral" then return "Neutral" end
	if faction == "Alliance" or faction == "Horde" then return faction end
	return "Unknown"
end
M.ReadHouse = ReadHouse
function M.SetHouse(kind)
	house = kind
end
function M.House()
	if house == "Neutral" or house == "Unknown" then return house end
	return "faction"
end
-- The share of a sale the house keeps.
function M.HouseCut()
	if house == "Unknown" then return end
	return house == "Neutral" and NEUTRAL_CUT or FACTION_CUT
end
-- The two houses of a visit (AH Comparison): this one and the other one,
-- as house kinds ("Alliance", "Horde" or "Neutral"). The other house of a
-- neutral one is the player's faction's. Nil away from the auction house
-- or when the auctioneer's faction can't be read.
function M.Houses()
	if house ~= "Alliance" and house ~= "Horde" and house ~= "Neutral" then return end
	if house ~= "Neutral" then return house, "Neutral" end
	local faction = E.PlainCall(UnitFactionGroup, "player")
	if faction ~= "Alliance" and faction ~= "Horde" then return end
	return house, faction
end
M.MarketOf = MarketOf

---------------------------------------------------------------------------
-- Other auction houses, packed. Only the auction house of the character
-- on hand is read, so every other one is kept as one packed string
-- (packed[houseKey]) instead of thousands of small tables the game reads
-- at each login. A house is unpacked the first time its data is asked
-- for. With the Auction module off, the current house is packed at
-- logout as well. A string that can't be read leaves that house empty;
-- a client without the packing calls keeps the plain tables.
---------------------------------------------------------------------------
local PACK_PREFIX = "EUP1:"
local PACK_PARTS = { p = "prices", o = "posted", h = "history" }

local function Codec()
	local util = C_EncodingUtil
	local method = Enum.CompressionMethod and Enum.CompressionMethod.Deflate
	if util and method and util.SerializeCBOR and util.DeserializeCBOR and util.CompressString
		and util.DecompressString and util.EncodeBase64 and util.DecodeBase64 then
		return util, method
	end
end

local function UnpackHouse(key)
	local store = Store()
	local text = store.packed[key]
	if text == nil then return end
	local util, method = Codec()
	if not util then return end
	store.packed[key] = nil
	local ok, data = pcall(function()
		if type(text) ~= "string" or text:sub(1, #PACK_PREFIX) ~= PACK_PREFIX then error("unknown format") end
		return util.DeserializeCBOR(util.DecompressString(util.DecodeBase64(text:sub(#PACK_PREFIX + 1)), method))
	end)
	if not ok or type(data) ~= "table" then return end
	for short, part in pairs(PACK_PARTS) do
		local value = data[short]
		if type(value) == "table" then
			local target = store[part][key]
			if type(target) ~= "table" then
				store[part][key] = value
			elseif part == "history" then
				-- Newest first: what was posted since comes before the packed list.
				for _, entry in ipairs(value) do target[#target + 1] = entry end
				while #target > POST_HISTORY_MAX do table.remove(target) end
			else
				for item, entry in pairs(value) do
					if target[item] == nil then target[item] = entry end
				end
			end
		end
	end
end

local function PackHouse(key)
	local util, method = Codec()
	if not util or type(key) ~= "string" then return false end
	UnpackHouse(key)
	local store = Store()
	local data, any = {}, false
	for short, part in pairs(PACK_PARTS) do
		local value = store[part][key]
		if type(value) == "table" and next(value) ~= nil then data[short], any = value, true end
	end
	if not any then
		for _, part in pairs(PACK_PARTS) do store[part][key] = nil end
		return false
	end
	local ok, text = pcall(function()
		return PACK_PREFIX .. util.EncodeBase64(util.CompressString(util.SerializeCBOR(data), method))
	end)
	if not ok or type(text) ~= "string" then return false end
	store.packed[key] = text
	for _, part in pairs(PACK_PARTS) do store[part][key] = nil end
	return true
end

-- Houses other than this one that still have plain tables.
local function UnpackedOthers()
	local store, here, list, seen = Store(), RealmKey(), {}, {}
	if not here then return list end
	for _, part in pairs(PACK_PARTS) do
		for key, value in pairs(store[part]) do
			if key ~= here and not seen[key] and type(value) == "table" then
				seen[key] = true
				list[#list + 1] = key
			end
		end
	end
	table.sort(list)
	return list
end

-- One house per frame, so a login never stalls on a large one.
local function PackOthers(now)
	local list = UnpackedOthers()
	if now then
		for _, key in ipairs(list) do PackHouse(key) end
		return
	end
	local index = 0
	local function Step()
		index = index + 1
		if list[index] == nil then return end
		PackHouse(list[index])
		C_Timer.After(0, Step)
	end
	Step()
end

local function PriceDB(key)
	key = key or RealmKey()
	if not key then return end
	local prices = Store().prices
	UnpackHouse(key)
	prices[key] = prices[key] or {}
	return prices[key]
end

local function PostedDB(key)
	key = key or RealmKey()
	if not key then return end
	local posted = Store().posted
	UnpackHouse(key)
	posted[key] = posted[key] or {}
	return posted[key]
end

local function PostHistory(key)
	key = key or RealmKey()
	if not key then return end
	local history = Store().history
	UnpackHouse(key)
	history[key] = history[key] or {}
	return history[key]
end

M.RealmKey, M.PackHouse, M.UnpackHouse, M.PackOthers = RealmKey, PackHouse, UnpackHouse, PackOthers

---------------------------------------------------------------------------
-- Server prices (Modules/MarketData.lua): a read-only layer in front of
-- the saved prices. A program on the PC writes EldoUI_MarketData\Data.lua
-- from a price server; it loads with a login or /reload. Reading code asks
-- M.Server.View(market) instead of PriceDB(market) and gets, per key, the
-- saved record merged with the server's (MarketData.Merge): the newer last
-- price wins (a price of your own seen after the server's scan stays
-- yours), each day's low is the lower of both. Nothing of it is ever
-- written: SavePrice and the packing only see PriceDB, so the saved
-- variables hold what your own searches and scans brought, no more. Only
-- item IDs have server data; a caged pet ("p<species>") never does. With
-- "Prices from the server" off, PriceView is PriceDB.
---------------------------------------------------------------------------
-- (A field of M, not a local: this file's main function is at Lua 5.1's
-- limit of 200 locals and its registers.)
M.Server = {
	MD = E.MarketData,
	OLD = 3 * 3600,                                 -- seconds; older server data get a warning
	merged = setmetatable({}, { __mode = "k" }),    -- own record -> { server, merged }
	views = {},
}

function M.Server.On()
	return M.Server.MD ~= nil and M.db ~= nil and M.db.marketData ~= false and M.Server.MD.Ready()
end
M.ServerOn = M.Server.On

-- The saved prices of a market as they are, without making an empty table.
function M.Server.Own(market)
	if type(market) ~= "string" then return end
	UnpackHouse(market)
	local db = Store().prices[market]
	if type(db) == "table" and (not canaccesstable or canaccesstable(db)) then return db end
end

function M.Server.Record(market, key)
	local db = M.Server.Own(market)
	local own = db and db[key]
	local server = M.Server.On() and M.Server.MD.Record(market, key)
	if not server then return own end
	if IsSecret(own) or type(own) ~= "table" or (canaccesstable and not canaccesstable(own)) then return server end
	-- A server time ahead of this PC's clock doesn't beat your own price;
	-- once the clock passes it, the merge is made again.
	local now = time()
	local future = M.Server.MD.Future(server, now)
	local cached = M.Server.merged[own]
	if cached and cached.server == server and cached.future == future then return cached.merged end
	local merged = M.Server.MD.Merge(own, server, now)
	M.Server.merged[own] = { server = server, merged = merged, future = future }
	return merged
end

-- The prices reading code sees: the saved ones, or, with server data for
-- that market, a read-only table that merges them key by key. Its pairs()
-- is empty: PriceKeys lists the keys.
function M.Server.View(key)
	key = key or RealmKey()
	if not key then return end
	if not M.Server.On() or not M.Server.MD.House(key) then return PriceDB(key) end
	local view = M.Server.views[key]
	if not view then
		view = setmetatable({}, {
			__index = function(_, item) return M.Server.Record(key, item) end,
			__newindex = function() error("server prices are read-only") end,
		})
		M.Server.views[key] = view
	end
	return view
end

-- Every key with a price at a market: saved ones first, then the server's.
function M.Server.Keys(market)
	market = market or RealmKey()
	local keys, seen = {}, {}
	for key in pairs(M.Server.Own(market) or {}) do
		keys[#keys + 1] = key
		seen[key] = true
	end
	if M.Server.On() then
		for _, id in ipairs(M.Server.MD.Keys(market)) do
			if not seen[id] then keys[#keys + 1] = id end
		end
	end
	return keys
end
M.PriceView, M.PriceKeys = M.Server.View, M.Server.Keys

-- Loads EldoUI_MarketData once (out of combat; at login that is in the
-- loading screen, which takes the few milliseconds the file needs). Off,
-- missing or empty: conUI uses only its own prices.
function M:LoadMarketData()
	if not M.Server.MD or not self.db or self.db.marketData == false then return end
	local before = M.Server.MD.Status()
	if before and before ~= "combat" then return end
	local started = debugprofilestop and debugprofilestop()
	local status = M.Server.MD.Load()
	if status == "combat" and not self.marketDataRetry then
		self.marketDataRetry = {}
		E:RegisterEvent("PLAYER_REGEN_ENABLED", function()
			E:UnregisterEvent("PLAYER_REGEN_ENABLED", M.marketDataRetry)
			M.marketDataRetry = nil
			M:LoadMarketData()
		end, self.marketDataRetry)
		return
	end
	if started then self.marketDataLoadMs = debugprofilestop() - started end
	wipe(M.Server.views)
	local sniper = M.pages and M.pages.Sniper
	if status == "ok" and sniper and sniper.Refresh then sniper:Refresh() end
end

-- "12 min ago", "2 h ago", "3 days ago".
function M.AgoText(age)
	if age < 3600 then return L["%d min ago"]:format(floor(age / 60)) end
	if age < 2 * 86400 then return L["%d h ago"]:format(floor(age / 3600)) end
	local days = floor(age / 86400)
	return E:Plural(days, "%d day ago", "%d days ago"):format(days)
end

-- "Server data: as of 21:37 (2 h ago)" for a market (nil: none), and
-- whether they are older than M.Server.OLD.
function M.MarketDataText(market)
	if not M.Server.On() then return end
	local at = M.Server.MD.At(market or RealmKey())
	if not at then return end
	if at > time() + M.Server.MD.AHEAD then
		return L["Server data: as of %s (ahead of your clock)"]:format(E:When(at)), true
	end
	local age = max(0, time() - at)
	return L["Server data: as of %s (%s)"]:format(E:When(at), M.AgoText(age)), age > M.Server.OLD
end

-- The options page's line about the data file.
M.Server.STATUS = {
	missing = E.Key("The folder EldoUI_MarketData is missing. It comes with EldoUI: put it next to the EldoUI folder in Interface\\AddOns."),
	disabled = E.Key("EldoUI_MarketData is switched off in the addon list."),
	failed = E.Key("EldoUI_MarketData could not load."),
	empty = E.Key("No server prices yet: the program on your PC hasn't written EldoUI_MarketData\\Data.lua (or wrote no auction house)."),
	old = E.Key("The server's prices are in a format this EldoUI doesn't read. Update EldoUI or the program on your PC."),
	bad = E.Key("The server's price file can't be read."),
	combat = E.Key("The server's prices load after combat."),
}
function M.MarketDataStatusText()
	if not M.db or M.db.marketData == false then return L["Off: only your own prices count."] end
	local status = M.Server.MD and M.Server.MD.Status()
	if status == "ok" then
		local lines = {}
		for _, house in ipairs(M.Server.MD.Houses()) do
			lines[#lines + 1] = L["%s: %d items, as of %s"]:format(house.key, house.count or 0, E:ShortDate(house.at))
		end
		if M.marketDataLoadMs then lines[#lines + 1] = L["Read at login in %d ms."]:format(math.ceil(M.marketDataLoadMs)) end
		return table.concat(lines, "\n")
	end
	if status and M.Server.STATUS[status] then return L[M.Server.STATUS[status]] end
	return L["The server's prices load with the next /reload."]
end

-- This house has server data (and they are on).
function M.ServerHouse()
	return M.Server.On() and M.Server.MD.House(RealmKey()) ~= nil
end

-- The server's last-scan lowest unit price of a key at this house: price
-- (nil: not listed then, or no line for it) and whether the house has
-- server data at all.
function M.ServerLowest(key)
	if not M.ServerHouse() then return nil, false end
	return M.Server.MD.Lowest(RealmKey(), key), true
end

-- Logout: with the module off, this house is packed too (the module
-- on keeps it as it is, for the next visit). The website export leaves
-- the file when the module or its switch is off.
function M.PackAtLogout()
	local market = RealmKey()
	if market and not M.active then PackHouse(market) end
	if M.WriteWaitingExports then M.WriteWaitingExports() end
	if not (M.active and M.db and M.db.exportScans) then EldoUIAuctionExport = nil end
end

-- These run whether the module is on or off.
do
	local packer = {}
	E:RegisterEvent("PLAYER_ENTERING_WORLD", function()
		E:UnregisterEvent("PLAYER_ENTERING_WORLD", packer)
		C_Timer.After(5, function() PackOthers() end)
	end, packer)
	E:RegisterEvent("PLAYER_LOGOUT", function() M.PackAtLogout() end, packer)
end

-- The Data section's size line: this house's prices and the packed ones.
function M.SavedPricesText()
	local store, here = Store(), RealmKey()
	local size = E.Characters and E.Characters.Size
	local plain, packed = 0, 0
	if size and here then
		for _, part in pairs(PACK_PARTS) do plain = plain + size(E.Characters, store[part][here]) end
	end
	for _, text in pairs(store.packed) do
		if type(text) == "string" then packed = packed + #text end
	end
	return L["Saved prices take about %d KB for this realm and faction and %d KB, packed, for the others."]:format(
		math.floor(plain / 1024 + 0.5), math.floor(packed / 1024 + 0.5))
end

-- Store this only in memory. Old records can be packed, cleared or replaced
-- without keeping their summaries alive.
local priceHistory = setmetatable({}, { __mode = "k" })

local function PriceHistory(record)
	if IsSecret(record) or type(record) ~= "table" or (canaccesstable and not canaccesstable(record)) then return end
	local day = Today()
	local saved = priceHistory[record]
	if saved and saved.day == day then return saved end
	local lows = record.d
	if IsSecret(lows) or type(lows) ~= "table" or (canaccesstable and not canaccesstable(lows)) then return end

	local prices, daily = {}, {}
	for ago = 0, HISTORY_DAYS - 1 do
		local price = lows[day - ago]
		if IsPrice(price) then
			prices[#prices + 1] = price
			if ago < WEEK_DAYS then daily[ago + 1] = price end
		end
	end
	saved = { day = day, count = #prices, daily = daily }
	if saved.count >= MIN_USUAL_DAYS then
		table.sort(prices)
		local low = prices[floor((saved.count + 1) / 2)]
		local high = prices[floor(saved.count / 2) + 1]
		saved.usual = floor(low + (high - low) / 2 + 0.5)
	end
	if daily[1] and daily[2] and daily[3] then
		saved.recentLow = min(daily[1], daily[2], daily[3])
		saved.recentHigh = max(daily[1], daily[2], daily[3])
	end
	priceHistory[record] = saved
	return saved
end

M.priceListeners = setmetatable({}, { __mode = "k" })

function M:RegisterPriceListener(owner, callback)
	if owner ~= nil then self.priceListeners[owner] = type(callback) == "function" and callback or nil end
end

-- units: other sellers' units listed with this price (a full scan or a
-- search of the item), for the AH Comparison's competition column. A price
-- saved without them (a Buy tab search) clears the old count, so a count
-- always belongs to the time t.
local function SavePrice(key, price, market, units)
	if not key or not IsPrice(price) then return end
	local db = PriceDB(market)
	if not db then return end
	local record = db[key] or {}
	db[key] = record
	local today = Today()
	record.l, record.t = price, time()
	record.n = type(units) == "number" and units >= 0 and units < math.huge and floor(units) or nil
	if type(record.d) ~= "table" then record.d = {} end
	local current = record.d[today]
	if not IsPrice(current) or price < current then record.d[today] = price end
	local lowest
	for day, value in pairs(record.d) do
		if type(day) == "number" and day <= today - HISTORY_DAYS then
			record.d[day] = nil
		elseif type(day) == "number" and day <= today and IsPrice(value) and (not lowest or value < lowest) then
			lowest = value
		end
	end
	record.m = lowest or price
	priceHistory[record] = nil
	M.Server.merged[record] = nil
	for _, callback in pairs(M.priceListeners) do
		local ok, err = pcall(callback, key)
		if not ok then geterrorhandler()(err) end
	end
end
M.SavePrice = SavePrice -- for the offline tests (tools/marketdata/auction_smoke.lua)

-- Lowest price per key seen in one search, saved together.
local function SaveBatch(batch, market)
	if not market then return end
	for key, price in pairs(batch) do SavePrice(key, price, market) end
end

-- A full scan brings tens of thousands of prices: they are written a few
-- hundred per frame so the game never stalls. Whatever is still waiting
-- is written at once on logout.
local SAVES_PER_FRAME = 500
-- The scan's own price tables wait in a queue as they are (the close frame
-- copies nothing); saveKey is the last key written of the first one.
local saveQueue, saveKey = {}, nil
local saveNext = false               -- a step is scheduled
local neutralPack

local function PackClosedNeutral()
	local request = neutralPack
	if not request or not request.ready or saveQueue[1] then return end
	neutralPack = nil
	local currentKey = RealmKey()
	if currentKey and currentKey ~= request.key then PackHouse(request.key) end
end

local function ScheduleNeutralPack(key)
	local request = { key = key }
	neutralPack = request
	C_Timer.After(1, function()
		if neutralPack ~= request then return end
		request.ready = true
		PackClosedNeutral()
	end)
end

local function SaveSome(limit)
	while limit > 0 do
		local queued = saveQueue[1]
		if not queued then return true end
		local key, price = next(queued.batch, saveKey)
		if key == nil then
			table.remove(saveQueue, 1)
			saveKey = nil
		else
			SavePrice(key, price, queued.market, queued.units and queued.units[key])
			saveKey = key
			limit = limit - 1
		end
	end
	return saveQueue[1] == nil
end

local function SaveStep()
	saveNext = false
	if not SaveSome(SAVES_PER_FRAME) then
		saveNext = true
		C_Timer.After(0, SaveStep)
	elseif neutralPack and neutralPack.ready then
		-- Keep the final price slice and packing on separate frames.
		C_Timer.After(0, PackClosedNeutral)
	end
end

-- Takes the tables over: nothing may change them afterwards. units[key]:
-- other sellers' units of the item (optional).
local function QueueBatch(batch, market, units)
	if not market or not next(batch) then return end
	saveQueue[#saveQueue + 1] = { batch = batch, market = market, units = units }
	if not saveNext then
		saveNext = true
		C_Timer.After(0, SaveStep)
	end
end

-- Writes every queued price now (on logout).
function M:FlushPrices()
	SaveSome(math.huge)
end

-- True while prices of a full scan are still being written.
function M:IsSavingPrices()
	return saveQueue[1] ~= nil
end

function M:GetPrice(key)
	local db = key and M.Server.View()
	local record = db and db[key]
	return record and record.l, record
end

-- What the current market's saved prices say about an item ID, or nil
-- without any: usual (the median of the daily lows, from MIN_USUAL_DAYS
-- days), last (the last price), days (days with a price among the kept
-- HISTORY_DAYS), at (time of the last price). For the gold farm guide.
function M:GetPriceInfo(itemID)
	if type(itemID) ~= "number" or IsSecret(itemID) then return end
	local db = M.Server.View()
	local record = db and db[itemID]
	if IsSecret(record) or type(record) ~= "table" or (canaccesstable and not canaccesstable(record)) then return end
	local history = PriceHistory(record)
	local last = record.l
	if not IsPrice(last) then return end
	return { usual = history and history.usual, last = last, days = history and history.count or 0,
		at = type(record.t) == "number" and record.t or nil }
end

-- Does the current market have any saved price (a search or a scan)?
function M:HasPrices()
	local db = M.Server.Own(RealmKey())
	return (db ~= nil and next(db) ~= nil) or (M.Server.On() and M.Server.MD.House(RealmKey()) ~= nil) or false
end

-- Unit value from the current market's saved daily lows.
function M:GetUsualPrice(link, itemID)
	if IsSecret(link) or IsSecret(itemID) then return end
	if itemID ~= nil and type(itemID) ~= "number" then return end
	local key = DBKeyFromLink(type(link) == "string" and link or nil, itemID)
	if IsSecret(key) then return end
	if type(key) ~= "string" and (type(key) ~= "number" or not (key > 0 and key < math.huge) or key % 1 ~= 0) then return end
	local db = M.Server.View()
	local history = db and PriceHistory(db[key])
	return history and history.usual
end

---------------------------------------------------------------------------
-- Disenchant values
-- What disenchanting an item gives, by quality, item level and armor or
-- weapon, written down from the game's public disenchanting rules for
-- classic-era items (not copied from any addon). The value is the expected
-- worth of those materials at your saved auction prices: chance x average
-- amount x price, summed. Without a saved price for any of the materials
-- no value shows. Plugins may still set M.GetDisenchantValue to their own.
---------------------------------------------------------------------------
local MAT = {
	strangeDust = 10940, soulDust = 11083, visionDust = 11137, dreamDust = 11176, illusionDust = 16204,
	lesserMagic = 10938, greaterMagic = 10939, lesserAstral = 10998, greaterAstral = 11082,
	lesserMystic = 11134, greaterMystic = 11135, lesserNether = 11174, greaterNether = 11175,
	lesserEternal = 16202, greaterEternal = 16203,
	smallGlimmering = 10978, largeGlimmering = 11084, smallGlowing = 11138, largeGlowing = 11139,
	smallRadiant = 11177, largeRadiant = 11178, smallBrilliant = 14343, largeBrilliant = 14344,
	nexus = 20725,
}

-- Uncommon armor: { up to item level, dust, dust min, dust max, essence, ess min, ess max, shard, dust %, essence %, shard % }
-- Weapons swap the dust and essence chances.
local UNCOMMON = {
	{ 15, MAT.strangeDust, 1, 2, MAT.lesserMagic, 1, 2, nil, 80, 20, 0 },
	{ 20, MAT.strangeDust, 2, 3, MAT.greaterMagic, 1, 2, MAT.smallGlimmering, 75, 20, 5 },
	{ 25, MAT.strangeDust, 4, 6, MAT.lesserAstral, 1, 2, MAT.smallGlimmering, 75, 15, 10 },
	{ 30, MAT.soulDust, 1, 2, MAT.greaterAstral, 1, 2, MAT.largeGlimmering, 75, 20, 5 },
	{ 35, MAT.soulDust, 2, 5, MAT.lesserMystic, 1, 2, MAT.smallGlowing, 75, 20, 5 },
	{ 40, MAT.visionDust, 1, 2, MAT.greaterMystic, 1, 2, MAT.largeGlowing, 75, 20, 5 },
	{ 45, MAT.visionDust, 2, 5, MAT.lesserNether, 1, 2, MAT.smallRadiant, 75, 20, 5 },
	{ 50, MAT.dreamDust, 1, 2, MAT.greaterNether, 1, 2, MAT.largeRadiant, 75, 20, 5 },
	{ 55, MAT.dreamDust, 2, 5, MAT.lesserEternal, 1, 2, MAT.smallBrilliant, 75, 20, 5 },
	{ 60, MAT.illusionDust, 1, 2, MAT.greaterEternal, 1, 2, MAT.largeBrilliant, 75, 20, 5 },
	{ 65, MAT.illusionDust, 2, 5, MAT.greaterEternal, 2, 3, MAT.largeBrilliant, 75, 20, 5 },
}

-- Rare: one shard; epic: shards or Nexus Crystals. { up to item level, { { item, %, min, max } } }
local RARE = {
	{ 25, { { MAT.smallGlimmering, 100, 1, 1 } } },
	{ 30, { { MAT.largeGlimmering, 100, 1, 1 } } },
	{ 35, { { MAT.smallGlowing, 100, 1, 1 } } },
	{ 40, { { MAT.largeGlowing, 100, 1, 1 } } },
	{ 45, { { MAT.smallRadiant, 100, 1, 1 } } },
	{ 50, { { MAT.largeRadiant, 100, 1, 1 } } },
	{ 55, { { MAT.smallBrilliant, 100, 1, 1 } } },
	{ 65, { { MAT.largeBrilliant, 99.5, 1, 1 }, { MAT.nexus, 0.5, 1, 1 } } },
}
local EPIC = {
	{ 45, { { MAT.smallRadiant, 100, 2, 4 } } },
	{ 50, { { MAT.largeRadiant, 100, 2, 4 } } },
	{ 55, { { MAT.smallBrilliant, 100, 2, 4 } } },
	{ 60, { { MAT.nexus, 100, 1, 1 } } },
	{ 80, { { MAT.nexus, 100, 1, 2 } } },
}

-- The first Epic armor and weapon bands in ItemDisenchantLoot (1.60.1.71139) start at item level 40.
local FOREVER_EPIC_MIN_LEVEL = 40

local function Band(list, level)
	for _, band in ipairs(list) do
		if level <= band[1] then return band end
	end
end

-- { { itemID, chance (0-1), average amount } } for a quality, item level
-- and armor (false) or weapon (true), or nil: the rule without the game's
-- item cache, for data that already knows these three (the gold farm guide,
-- LootGuide/Gold.lua).
function M:DisenchantResultsFor(quality, level, isWeapon)
	if quality ~= 2 and quality ~= 3 and quality ~= 4 then return nil end
	if type(level) ~= "number" or level < 5 then return nil end
	if quality == 4 and level < FOREVER_EPIC_MIN_LEVEL and E:IsForeverClient() then return nil end
	local out = {}
	if quality == 2 then
		local band = Band(UNCOMMON, level)
		if not band then return nil end
		local dustChance, essenceChance = band[9], band[10]
		if isWeapon then dustChance, essenceChance = essenceChance, dustChance end
		out[#out + 1] = { band[2], dustChance / 100, (band[3] + band[4]) / 2 }
		out[#out + 1] = { band[5], essenceChance / 100, (band[6] + band[7]) / 2 }
		if band[8] and band[11] > 0 then out[#out + 1] = { band[8], band[11] / 100, 1 } end
	else
		local band = Band(quality == 3 and RARE or EPIC, level)
		if not band then return nil end
		for _, result in ipairs(band[2]) do
			out[#out + 1] = { result[1], result[2] / 100, (result[3] + result[4]) / 2 }
		end
	end
	return out
end

-- { { itemID, chance (0-1), average amount } } for an item, or nil.
function M:DisenchantResults(item)
	if IsSecret(item) or not item then return nil end
	local _, _, quality, baseLevel, _, _, _, _, _, _, _, classID = E.PlainCallEach(C_Item.GetItemInfo, item)
	if quality ~= 2 and quality ~= 3 and quality ~= 4 then return nil end
	if classID ~= Enum.ItemClass.Armor and classID ~= Enum.ItemClass.Weapon then return nil end
	-- Items the game never disenchants (Modules/BagActions/Data.lua).
	local never = E.BagActionsData and E.BagActionsData.noDisenchant
	if never and never[E.PlainCall(C_Item.GetItemInfoInstant, item)] then return nil end
	local level = baseLevel
	if C_Item.GetDetailedItemLevelInfo then
		local ok, detailed = pcall(C_Item.GetDetailedItemLevelInfo, item)
		if not ok or IsSecret(detailed) then return nil end
		if type(detailed) == "number" and detailed > 0 then level = detailed end
	end
	return self:DisenchantResultsFor(quality, level, classID == Enum.ItemClass.Weapon)
end

-- Expected copper from disenchanting, at your saved auction prices.
function M:GetDisenchantValue(item)
	local results = self:DisenchantResults(item)
	if not results then return nil end
	local value, known = 0, false
	for _, result in ipairs(results) do
		local price = self:GetPrice(result[1])
		if price then
			value = value + result[2] * result[3] * price
			known = true
		end
	end
	return known and floor(value + 0.5) or nil
end

---------------------------------------------------------------------------
-- Crafting costs: recipes are remembered while a profession window is
-- open (EldoUIDB.auction.recipes[itemID] = { name, n = average made,
-- r = { [reagentID] = amount } }). A reagent costs its saved auction price
-- or what a vendor charges (remembered by the Merchant module), whichever
-- is lower.
---------------------------------------------------------------------------
local function Recipes()
	local store = Store()
	store.recipes = store.recipes or {}
	return store.recipes
end

local function ReagentCost(itemID)
	local ah = M:GetPrice(itemID)
	local vendor = EldoUIDB.vendorBuy and EldoUIDB.vendorBuy[itemID]
	if ah and vendor then return min(ah, vendor) end
	return ah or vendor
end

-- Cost of one crafted item, whether every reagent had a price, the recipe.
function M:GetCraftingCost(itemID, selectedRecipe)
	local recipe = selectedRecipe or (itemID and Recipes()[itemID])
	if not recipe then return nil end
	local cost, complete = 0, true
	for reagent, amount in pairs(recipe.r or {}) do
		local price = ReagentCost(reagent)
		if price then cost = cost + price * amount else complete = false end
	end
	return floor(cost / max(recipe.n or 1, 1) + 0.5), complete, recipe
end

-- The profession a recipe belongs to (its name), for the known recipes.
local function ProfessionOf(recipeID)
	local info = Get(C_TradeSkillUI.GetProfessionInfoByRecipeID, recipeID)
	if type(info) == "table" then
		local name = E.Plain(info.parentProfessionName) or E.Plain(info.professionName)
		if type(name) == "string" and name ~= "" then return name end
	end
	local base = Get(C_TradeSkillUI.GetBaseProfessionInfo)
	local name = type(base) == "table" and E.Plain(base.professionName)
	return type(name) == "string" and name ~= "" and name or "?"
end

-- The recipes one scan found learned replace this character's recipes of
-- those professions (a recipe unlearned since then drops out).
local function SaveKnown(found)
	if not next(found) or not E.charKey then return end
	local store = Store()
	store.known = type(store.known) == "table" and store.known or {}
	local mine = type(store.known[E.charKey]) == "table" and store.known[E.charKey] or {}
	store.known[E.charKey] = mine
	for profession, recipes in pairs(found) do mine[profession] = { at = time(), recipes = recipes } end
	local page = M.pages and M.pages.Crafting
	if page and page.frame then page:Refresh() end
end

local recipeScan
function M:ScanRecipes()
	local TS = C_TradeSkillUI
	if not self.active or not self.db.craftingPrices or not TS or not TS.GetRecipeSchematic then return end
	if TS.IsNPCCrafting and Get(TS.IsNPCCrafting) then return end
	if TS.IsTradeSkillLinked and Get(TS.IsTradeSkillLinked) then return end
	-- A guild member's profession (the guild roster's View) is not yours.
	if TS.IsTradeSkillGuild and Get(TS.IsTradeSkillGuild) then return end
	local ids = Get(TS.GetAllRecipeIDs) or Get(TS.GetFilteredRecipeIDs)
	if type(ids) ~= "table" or #ids == 0 then return end
	if recipeScan then
		-- The same list again (the window updates): the scan goes on. Another
		-- profession's list: the half-done scan is dropped (nothing of it is
		-- saved) and the new list is scanned from its start.
		local old = recipeScan.ids
		if #old == #ids and old[1] == ids[1] and old[#old] == ids[#ids] then
			recipeScan.ids = ids
		else
			recipeScan.ids, recipeScan.index, recipeScan.known = ids, 0, {}
		end
		return
	end
	recipeScan = { ids = ids, index = 0, known = {} }
	local basic = Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
	local itemType = Enum.TradeskillRecipeType and Enum.TradeskillRecipeType.Item
	local function Step()
		local scan = recipeScan
		if not scan then return end
		local recipes = Recipes()
		for _ = 1, 40 do
			scan.index = scan.index + 1
			local recipeID = scan.ids[scan.index]
			if not recipeID then
				recipeScan = nil
				SaveKnown(scan.known)
				return
			end
			local info = Get(TS.GetRecipeInfo, recipeID)
			local schematic = (not info or info.learned ~= false) and Get(TS.GetRecipeSchematic, recipeID, false)
			if schematic and schematic.outputItemID and (not itemType or schematic.recipeType == nil or schematic.recipeType == itemType) then
				local reagents, any = {}, false
				for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
					local first = slot.reagents and slot.reagents[1]
					if first and first.itemID and slot.required ~= false and (not basic or slot.reagentType == nil or slot.reagentType == basic) then
						reagents[first.itemID] = (reagents[first.itemID] or 0) + (slot.quantityRequired or 1)
						any = true
					end
				end
				if any then
					local low = schematic.quantityMin or 1
					local high = math.max(schematic.quantityMax or low, low)
					local made = (low + high) / 2
					recipes[schematic.outputItemID] = { name = schematic.name, n = made, r = reagents, t = time() }
					if info and info.learned ~= false then
						local profession = ProfessionOf(recipeID)
						scan.known[profession] = scan.known[profession] or {}
						local list = {}
						for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
							local first = slot.reagents and slot.reagents[1]
							if first and first.itemID and reagents[first.itemID] then
								list[#list + 1] = { id = first.itemID, count = slot.quantityRequired or 1 }
							end
						end
						-- min: what one craft makes for sure (the plans count with it); max for show.
						scan.known[profession][recipeID] = { name = schematic.name, out = schematic.outputItemID, n = made, min = low, max = high, r = list }
					end
				end
			end
		end
		C_Timer.After(0, Step)
	end
	Step()
end

-- A profession this character no longer has (unlearned): its recipes go
-- from known. The names the game gives (GetProfessionInfo) are kept per
-- character (EldoUIDB.auction.profs[character]); a profession of known
-- goes only when the last kept read named it and this read does not. A
-- name that never matches the profession window's (ProfessionOf: another
-- spelling, a profession GetProfessions does not list) is never removed.
-- A read without any name changes nothing. Returns how many went.
function M:PruneKnown()
	if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" or not E.charKey then return end
	local have, any = {}, false
	local slots = { Get(GetProfessions) }
	for index = 1, 5 do
		local slot = slots[index]
		if slot then
			local name = E.Plain((Get(GetProfessionInfo, slot)))
			if type(name) == "string" and name ~= "" then have[name], any = true, true end
		end
	end
	if not any then return end
	local store = Store()
	store.profs = type(store.profs) == "table" and store.profs or {}
	local before = type(store.profs[E.charKey]) == "table" and store.profs[E.charKey] or {}
	store.profs[E.charKey] = have
	local mine = type(store.known) == "table" and store.known[E.charKey]
	if type(mine) ~= "table" then return 0 end
	local removed = 0
	for profession in pairs(mine) do
		if before[profession] and not have[profession] then
			mine[profession] = nil
			removed = removed + 1
		end
	end
	return removed
end

---------------------------------------------------------------------------
-- Theme: everything EldoUI draws here re-applies on accent / style changes
---------------------------------------------------------------------------
local themed = {}
local function Themed(fn)
	themed[#themed + 1] = fn
	fn()
end

local function Accent()
	local c = E.media.accentColor
	return c[1], c[2], c[3]
end

local function AccentTexture(texture, alpha)
	Themed(function()
		local r, g, b = Accent()
		texture:SetColorTexture(r, g, b, alpha or 1)
	end)
	return texture
end

-- Every font string remembers its size so a font change re-applies at once.
local fontStrings = setmetatable({}, { __mode = "k" })

local function ApplyFont(text, size, header)
	if header then
		E:SetHeaderFont(text, size)
	else
		E:SetFont(text, size)
	end
end

local function Text(parent, size, justify, header)
	size = size or (M.db and M.db.fontSize) or 13
	local text = E:CreateText(parent, size, justify or "LEFT")
	if header then ApplyFont(text, size, true) end
	fontStrings[text] = { size = size, header = header }
	return text
end

-- A button's own label, registered like Text().
local function Label(button, size, header)
	local text = button:CreateFontString(nil, "OVERLAY")
	ApplyFont(text, size, header)
	fontStrings[text] = { size = size, header = header }
	text:SetPoint("CENTER")
	button:SetFontString(text)
	return text
end

-- Secondary text (captions, empty lists, column titles).
local function Grey(text)
	text:SetTextColor(unpack(E.tokens.text.secondary))
	return text
end

local function Abbreviate(number)
	if not number then return "" end
	if number >= 10000 then return E:FormatNumber(number) end
	if BreakUpLargeNumbers then return BreakUpLargeNumbers(number) end
	return tostring(number)
end

---------------------------------------------------------------------------
-- Widgets: the shared kit (E.UIKit), so the auction window's buttons,
-- inputs, scroll bars, tabs and tooltips look and react like every other
-- EldoUI window.
---------------------------------------------------------------------------
local Kit = E.UIKit

-- A vertical scroll bar in the kit look. onValue(value) gets whole steps.
local function ScrollBar(parent, onValue)
	local bar = Kit.ScrollBar(parent, onValue)
	bar:ClearAllPoints()
	return bar
end

-- A kit button. kind "primary" is the one main action of a page (Post).
-- The kit's button; `large` gives the footer height (height.buttonLarge),
-- every other button is height.button (DESIGN.md 3: never a typed height).
local function Button(parent, label, width, large, kind)
	return Kit.Button(parent, label, { width = width, large = large and true or nil, kind = kind == "primary" and "primary" or nil,
		size = E.tokens.size.body })
end

local function Tooltip(frame, title, body)
	Kit.Tooltip(frame, title, body)
end

local function Input(parent, width, numeric)
	return Kit.Input(parent, { width = width, numeric = numeric })
end

-- Row buttons: "x" is the kit's row delete (it turns the bad color on
-- hover), "copy" a kit icon button with the copy glyph. button.tip is read
-- when the tooltip shows, so a row can change it per item.
local function Glyph(parent, kind, size)
	local button
	if kind == "x" then
		button = Kit.RemoveButton(parent, nil, nil, nil, size)
	else
		button = Kit.IconButton(parent, size or 16, "copy")
	end
	Kit.Tooltip(button, nil, function(tooltip)
		if button.tip then Kit.TipTitle(tooltip, button.tip) end
	end)
	return button
end

local strips = {}

-- EldoUI's own bottom tabs (E:SkinTabs, boxed): gray text, the open one
-- in accent text on a tinted box with a 2 px accent underline.
local function PaintTab(tab, selected)
	tab.eldoSelected = selected
end

-- Small tab strip inside a page (Kit.TabStrip). defs = { { key =, label = } };
-- onSelect(key).
local function TabStrip(parent, defs, onSelect)
	local list = {}
	for index, def in ipairs(defs) do list[index] = { key = def.key, label = L[def.label] } end
	local strip = Kit.TabStrip(parent, list, onSelect, { edge = "BOTTOM" })
	strips[#strips + 1] = strip
	return strip
end

---------------------------------------------------------------------------
-- List view: a sortable table with a header, virtual rows and a thin
-- scroll bar. spec = {
--   columns = { { key, title, width | flex, justify, text(item) -> s, r, g, b,
--                 icon(item) -> fileID, sort(item) -> value } },
--   header = true, onClick(item, button, row), onEnter(item, row),
--   setupRow(row), updateRow(row, item), isSelected(item), empty = "text" }
---------------------------------------------------------------------------
local ListView = {}
local views = {}

-- Item row hooks: other modules mark EldoUI's auction rows and
-- Selling grid buttons (Appearances' collected mark) without touching this
-- file. fn(holder, item, kind): holder is a frame covering the item icon,
-- item a link or item ID (nil: the row shows no item now, hide the mark),
-- kind "shopping", "selling", "cancelling" or "crafting". Each hook runs in
-- a pcall; an error goes to the error log.
M.itemRowHooks = {}
function M:RegisterItemRowHook(key, fn)
	self.itemRowHooks[key] = type(fn) == "function" and fn or nil
	self:RefreshItemRows()
end

function M.ItemOfEntry(entry)
	if type(entry) ~= "table" then return nil end
	return entry.link or entry.itemLink or entry.hyperlink or (type(entry.itemKey) == "table" and entry.itemKey.itemID) or entry.itemID
end

function M.RunItemRowHooks(holder, item, kind)
	if not holder then return end
	for key, fn in pairs(M.itemRowHooks) do
		local ok, err = pcall(fn, holder, item, kind)
		if not ok then geterrorhandler()(("EldoUI Auction item row hook %s: %s"):format(tostring(key), tostring(err))) end
	end
end

-- Repaint every row and grid button, e.g. when a hook's own data changed.
function M:RefreshItemRows()
	for _, view in ipairs(views) do
		if view.rows and view:IsShown() then view:Refresh() end
	end
	if self.RefreshSellingGrid then self:RefreshSellingGrid() end
end

local function CreateListView(parent, spec)
	local view = CreateFrame("Frame", nil, parent)
	for k, v in pairs(ListView) do view[k] = v end
	view.spec, view.items, view.shown, view.rows, view.offset = spec, {}, {}, {}, 0
	view.headerHeight = spec.header and 20 or 0
	view:EnableMouseWheel(true)
	view:SetScript("OnMouseWheel", function(self, delta) self:ScrollBy(-delta * 3) end)
	-- These views get their size from anchors. A view opened from a hidden
	-- page needs its row geometry as soon as the parent is visible.
	view:SetScript("OnShow", ListView.Layout)
	view:SetScript("OnSizeChanged", ListView.Layout)

	if spec.header then
		view.header = CreateFrame("Frame", nil, view)
		view.header:SetPoint("TOPLEFT")
		view.header:SetPoint("TOPRIGHT", -8, 0)
		view.header:SetHeight(view.headerHeight)
		view.header.bg = view.header:CreateTexture(nil, "BACKGROUND")
		view.header.bg:SetAllPoints()
		view.header.line = view.header:CreateTexture(nil, "ARTWORK")
		view.header.line:SetPoint("BOTTOMLEFT")
		view.header.line:SetPoint("BOTTOMRIGHT")
		view.header.line:SetHeight(E.pixel)
		Themed(function()
			local r, g, b = Accent()
			if M.db.headerAccent then
				view.header.bg:SetColorTexture(r * 0.25, g * 0.25, b * 0.25, 0.6)
				view.header.line:SetColorTexture(r, g, b, 0.9)
			else
				view.header.bg:SetColorTexture(unpack(E.tokens.track))
				view.header.line:SetColorTexture(unpack(E.tokens.edge.window))
			end
		end)
		view.headers = {}
		for index, column in ipairs(spec.columns) do
			local button = CreateFrame("Button", nil, view.header)
			button:SetHeight(view.headerHeight)
			button.text = Text(button, 12, column.justify or "LEFT")
			button.text:SetPoint("LEFT", 4, 0)
			button.text:SetPoint("RIGHT", -4, 0)
			button.text:SetText(column.title and L[column.title] or "")
			Grey(button.text)
			if column.sort then
				button:SetScript("OnClick", function() view:SortBy(index) end)
				local hover = E:SkinHoverPress(button)
				hover:SetColorTexture(1, 1, 1, E.tokens.hover.row)
			end
			if column.tip then Tooltip(button, L[column.title], L[column.tip]) end
			view.headers[index] = button
		end
	end
	-- Thin lines between the columns (spec.separators), above the rows'
	-- stripes and down to the last filled row; clicks go through.
	if spec.separators then
		view.grid = CreateFrame("Frame", nil, view)
		view.grid:SetAllPoints()
		view.grid:SetFrameLevel(view:GetFrameLevel() + 6)
		view.lines = {}
		for index = 2, #spec.columns do
			local line = view.grid:CreateTexture(nil, "OVERLAY")
			line:SetWidth(E.pixel)
			Themed(function() line:SetColorTexture(unpack(E.tokens.edge.divider)) end)
			view.lines[index] = line
		end
	end

	local bar = ScrollBar(view, function(value)
		if view.syncing then return end
		view.offset = value
		view:Refresh()
	end)
	bar:SetPoint("TOPRIGHT", 0, -view.headerHeight)
	bar:SetPoint("BOTTOMRIGHT")
	view.bar = bar

	view.empty = Text(view, 13, "CENTER")
	view.empty:SetPoint("CENTER", 0, -view.headerHeight / 2)
	Grey(view.empty)
	views[#views + 1] = view
	return view
end

function ListView:ColumnLayout(width)
	local fixed, flex = 0, 0
	-- A width may be a function (a column that grows with the list text).
	local function Width(column)
		local w = column.width
		if type(w) == "function" then w = w() end
		return tonumber(w) or 80
	end
	for _, column in ipairs(self.spec.columns) do
		if column.flex then flex = flex + 1 else fixed = fixed + Width(column) end
	end
	local rest = max(40, width - fixed)
	local x, out = 0, {}
	for index, column in ipairs(self.spec.columns) do
		local w = column.flex and rest / max(flex, 1) or Width(column)
		out[index] = { x = x, w = w }
		x = x + w
	end
	return out
end

function ListView:CreateRow()
	local spec = self.spec
	local row = CreateFrame("Button", nil, self)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.stripe = row:CreateTexture(nil, "BACKGROUND")
	row.stripe:SetAllPoints()
	row.selectedTex = row:CreateTexture(nil, "BACKGROUND", nil, 1)
	row.selectedTex:SetAllPoints()
	AccentTexture(row.selectedTex, E.tokens.pressed)
	row.selectedTex:Hide()
	local hover = row:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, E.tokens.hover.row)
	row.cells = {}
	for index, column in ipairs(spec.columns) do
		local cell = { }
		if column.icon then
			cell.icon = row:CreateTexture(nil, "ARTWORK")
			E:TrimIcon(cell.icon)
			-- The frame item row hooks draw on (one per row, over its icon).
			if not row.itemIcon then
				row.itemIcon = CreateFrame("Frame", nil, row)
				row.itemIcon:SetAllPoints(cell.icon)
			end
		end
		cell.text = Text(row, M.db.fontSize, column.justify or "LEFT")
		row.cells[index] = cell
	end
	row:SetScript("OnClick", function(button, mouse)
		if button.item and spec.onClick then spec.onClick(button.item, mouse, button) end
	end)
	row:SetScript("OnEnter", function(button)
		if button.item and spec.onEnter then spec.onEnter(button.item, button) end
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	if spec.setupRow then spec.setupRow(row) end
	return row
end

function ListView:Layout()
	local width, height = E.Plain(self:GetWidth()), E.Plain(self:GetHeight())
	if type(width) ~= "number" or type(height) ~= "number" or width < 10 or height < 10 then return end
	local rowHeight = M.db.rowHeight
	local count = max(1, floor((height - self.headerHeight) / rowHeight))
	local columns = self:ColumnLayout(width - 8)
	for index, line in pairs(self.lines or {}) do
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", self, "TOPLEFT", floor(columns[index].x + 0.5), 0)
	end
	if self.headers then
		for index, button in ipairs(self.headers) do
			button:ClearAllPoints()
			button:SetPoint("LEFT", self.header, "LEFT", columns[index].x, 0)
			button:SetWidth(columns[index].w)
		end
	end
	for i = 1, max(count, #self.rows) do
		local row = self.rows[i]
		if i <= count then
			if not row then
				row = self:CreateRow()
				self.rows[i] = row
			end
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 0, -self.headerHeight - (i - 1) * rowHeight)
			row:SetPoint("TOPRIGHT", self, "TOPRIGHT", -8, -self.headerHeight - (i - 1) * rowHeight)
			row:SetHeight(rowHeight)
			for index, cell in ipairs(row.cells) do
				local c = columns[index]
				local left = c.x + 4
				if cell.icon then
					local size = rowHeight - 4
					cell.icon:SetSize(size, size)
					cell.icon:ClearAllPoints()
					cell.icon:SetPoint("LEFT", row, "LEFT", left, 0)
					left = left + size + 4
				end
				cell.text:ClearAllPoints()
				cell.text:SetPoint("LEFT", row, "LEFT", left, 0)
				cell.text:SetWidth(max(10, c.x + c.w - left - 4))
				E:SetFont(cell.text, M.db.fontSize)
			end
			if self.spec.layoutRow then self.spec.layoutRow(row, columns) end
		elseif row then
			row:Hide()
		end
	end
	self.visible = count
	self:Refresh()
end

function ListView:SetItems(items)
	self.items = items or {}
	self:ApplySort()
	self:Refresh()
end

-- Drop a closed view's model without sorting, laying out or repainting it.
function ListView:ReleaseItems()
	self.items, self.shown, self.offset, self.emptyText = {}, {}, 0, nil
	for _, row in ipairs(self.rows) do row.item = nil end
end

function ListView:SortBy(index)
	if self.sortIndex == index then
		self.sortDesc = not self.sortDesc
	else
		self.sortIndex, self.sortDesc = index, false
	end
	self:ApplySort()
	self:Refresh()
end

function ListView:ApplySort()
	local column = self.sortIndex and self.spec.columns[self.sortIndex]
	local list = {}
	for i, item in ipairs(self.items) do list[i] = item end
	if column and column.sort then
		local desc = self.sortDesc
		local values = {}
		for _, item in ipairs(list) do values[item] = column.sort(item) end
		table.sort(list, function(a, b)
			local va, vb = values[a], values[b]
			if va == vb then return false end
			if va == nil then return false end
			if vb == nil then return true end
			if type(va) ~= type(vb) then va, vb = tostring(va), tostring(vb) end
			if desc then return va > vb end
			return va < vb
		end)
	end
	self.shown = list
	if self.headers then
		for index, button in ipairs(self.headers) do
			local title = L[self.spec.columns[index].title or ""]
			if index == self.sortIndex then title = title .. (self.sortDesc and "  v" or "  ^") end
			button.text:SetText(title)
		end
	end
end

function ListView:ScrollBy(delta)
	self.offset = self.offset + delta
	self:Refresh()
end

function ListView:Refresh()
	local count = self.visible or 0
	local total = #self.shown
	local maxOffset = max(0, total - count)
	self.offset = min(max(self.offset, 0), maxOffset)
	self.syncing = true
	self.bar:SetMinMaxValues(0, maxOffset)
	self.bar:SetValue(self.offset)
	self.syncing = false
	self.bar:SetShown(maxOffset > 0)
	local spec = self.spec
	for i = 1, count do
		local row = self.rows[i]
		local item = self.shown[self.offset + i]
		if row then
			row.item = item
			if item then
				for index, column in ipairs(spec.columns) do
					local cell = row.cells[index]
					local text, r, g, b = "", 1, 1, 1
					if column.text then text, r, g, b = column.text(item) end
					cell.text:SetText(text or "")
					cell.text:SetTextColor(r or 1, g or 1, b or 1)
					if cell.icon then
						local icon = column.icon(item)
						cell.icon:SetTexture(icon)
						cell.icon:SetShown(icon ~= nil)
						local tr, tg, tb
						if column.tint then tr, tg, tb = column.tint(item) end
						cell.icon:SetVertexColor(tr or 1, tg or 1, tb or 1)
					end
				end
				local stripe = M.db.zebra and (self.offset + i) % 2 == 0
				row.stripe:SetColorTexture(1, 1, 1, stripe and 0.03 or 0)
				row.selectedTex:SetShown(spec.isSelected and spec.isSelected(item) or false)
				if spec.updateRow then spec.updateRow(row, item) end
				if row.itemIcon and next(M.itemRowHooks) then
					M.RunItemRowHooks(row.itemIcon, M.ItemOfEntry(item), spec.itemKind or "shopping")
				end
				row:Show()
			else
				if row.itemIcon and next(M.itemRowHooks) then M.RunItemRowHooks(row.itemIcon, nil, spec.itemKind or "shopping") end
				row:Hide()
			end
		end
	end
	self.empty:SetShown(total == 0 and (self.emptyText or spec.empty) ~= nil)
	self.empty:SetText(self.emptyText or spec.empty or "")
	if self.lines then
		local filled = min(count, max(0, total - self.offset))
		local height = self.headerHeight + filled * M.db.rowHeight
		for _, line in pairs(self.lines) do
			line:SetHeight(max(1, height))
			line:SetShown(filled > 0)
		end
	end
end

function ListView:SetEmptyText(text)
	self.emptyText = text
	self:Refresh()
end

---------------------------------------------------------------------------
-- Throttle: requests wait for the game's "ready" signal in the order of
-- the clicks, one per signal (or per half-second check). None is dropped:
-- a request a newer click made pointless checks that itself when its turn
-- comes (a newer item search, a closed visit) and sends nothing. Nothing
-- repeats on its own.
---------------------------------------------------------------------------
local waiter, poll = {}, nil -- waiter: the waiting requests, oldest first

local function RunWaiter()
	if waiter[1] and AHReady() then
		local fn = table.remove(waiter, 1)
		fn()
	end
	if not waiter[1] and poll then
		poll:Cancel()
		poll = nil
	end
end

local function WhenReady(fn)
	if not waiter[1] and AHReady() then
		fn()
		return
	end
	waiter[#waiter + 1] = fn
	M:SetStatus(L["Waiting for the auction house..."])
	-- The ready event is the main signal; a slow check covers a missed one.
	if not poll then poll = C_Timer.NewTicker(0.5, RunWaiter) end
end

-- Takes every waiting request out, or only `fn` (its deadline passed).
local function ClearWaiter(fn)
	if fn then
		for index, waiting in ipairs(waiter) do
			if waiting == fn then table.remove(waiter, index) break end
		end
		if waiter[1] then return end
	end
	wipe(waiter)
	if poll then poll:Cancel(); poll = nil end
end

---------------------------------------------------------------------------
-- Item price search (one item): used by Selling and by the Canceling
-- undercut check. done(list) gets { price, quantity, own, itemLevel }
-- sorted by price, or nil when the search failed.
---------------------------------------------------------------------------
local itemSearch
local othersLowest = {}   -- item -> market and lowest price from other sellers
function M.OtherLowest(key)
	local record = othersLowest[key]
	return record and record.market == RealmKey() and record.price or nil
end

-- Other sellers' units in a search row: a commodity row less your own
-- units, an item auction all or nothing (one seller each).
local function OthersUnits(entry)
	local quantity = tonumber(entry.quantity) or 0
	if entry.owned ~= nil then return max(0, quantity - entry.owned) end
	return entry.own and 0 or quantity
end

local function FinishItemSearch(list)
	local request = itemSearch
	itemSearch = nil
	if not request then return end
	if list then
		table.sort(list, function(a, b) return a.price < b.price end)
		local key = request.dbKey
		othersLowest[key] = nil
		if request.market and request.market == RealmKey() then
			local units = 0
			for _, entry in ipairs(list) do units = units + OthersUnits(entry) end
			if list[1] then SavePrice(key, list[1].price, request.market, units) end
			for _, entry in ipairs(list) do
				if OthersUnits(entry) > 0 then
					othersLowest[key] = { market = request.market, price = entry.price }
					break
				end
			end
		end
	end
	request.done(list)
end

local function CollectCommodity(itemID)
	local list = {}
	local count = Get(AH.GetNumCommoditySearchResults, itemID) or 0
	for index = 1, count do
		local info = Get(AH.GetCommoditySearchResultInfo, itemID, index)
		if info and info.unitPrice then
			list[#list + 1] = {
				price = info.unitPrice,
				quantity = info.quantity or 0,
				own = (info.numOwnerItems or 0) > 0 or info.containsOwnerItem or false,
				-- The game puts sellers of one price in one row: your own units
				-- of it (all of them when it only says the row holds some).
				owned = tonumber(info.numOwnerItems) or (info.containsOwnerItem and (info.quantity or 0)) or 0,
				auctionID = info.auctionID,
			}
		end
	end
	return list
end

-- Searches in the game's own Buy tab are remembered too: EldoUI reads the
-- results the game already sent and asks the auction house for nothing.
local function SaveBrowsePrices(results)
	local tracked = Deals.nativePending or Deals.nativeSearch
	local market = RealmKey()
	if not market or not tracked or tracked.market ~= market or not Deals.ReadableTable(results) then return end
	local batch = {}
	for _, result in ipairs(results) do
		if Deals.ReadableTable(result) and IsPrice(result.minPrice) then
			local itemKey = Deals.ItemKey(result.itemKey)
			local key = itemKey and DBKeyFromItemKey(itemKey)
			if key and (not batch[key] or result.minPrice < batch[key]) then batch[key] = result.minPrice end
		end
	end
	SaveBatch(batch, market)
end

-- The lowest price of an item list from the game's own buy screen.
local function SaveLowest(key, list)
	local request = Deals.nativeItemSearch
	if not request or request.key ~= key or not request.market or request.market ~= RealmKey() then return end
	local lowest
	for _, entry in ipairs(list or {}) do
		if not lowest or entry.price < lowest then lowest = entry.price end
	end
	if lowest then SavePrice(key, lowest, request.market) end
end

local function CollectItems(itemKey)
	local list = {}
	local count = Get(AH.GetNumItemSearchResults, itemKey) or 0
	for index = 1, count do
		local info = Get(AH.GetItemSearchResultInfo, itemKey, index)
		if info and info.buyoutAmount and info.buyoutAmount > 0 then
			local level = info.itemKey and info.itemKey.itemLevel
			if (not level or level == 0) and info.itemLink and C_Item.GetDetailedItemLevelInfo then
				level = C_Item.GetDetailedItemLevelInfo(info.itemLink)
			end
			list[#list + 1] = {
				price = info.buyoutAmount,
				quantity = info.quantity or 1,
				own = info.containsOwnerItem or false,
				itemLevel = level,
				auctionID = info.auctionID,
				link = info.itemLink,
			}
		end
	end
	return list
end

function M:SearchItem(itemKey, commodity, done)
	local request = { itemKey = itemKey, itemID = itemKey.itemID, commodity = commodity, done = done,
		dbKey = DBKeyFromItemKey(itemKey), market = RealmKey() }
	if itemSearch then
		local old = itemSearch
		itemSearch = nil
		old.done(nil)
	end
	itemSearch = request
	-- Gives up after a while (no answer, or a newer request took the turn).
	C_Timer.After(15, function()
		if itemSearch == request then FinishItemSearch(nil) end
	end)
	WhenReady(function()
		if itemSearch ~= request then return end
		request.sending = true
		local ok
		if commodity then
			ok = Call(AH.SendSearchQuery, itemKey, PriceSorts(), true)
		else
			ok = Call(AH.SendSellSearchQuery, itemKey, PriceSorts(), true)
			if not ok then ok = Call(AH.SendSearchQuery, itemKey, PriceSorts(), true) end
		end
		request.sending = nil
		if not ok then return FinishItemSearch(nil) end
		request.sent = true
	end)
end

-- Is a search's answer for this search? The item, the pet species (every
-- caged pet is item 82800), and the level and suffix when the search named
-- them.
local function SameItemKey(searched, got)
	if type(searched) ~= "table" or type(got) ~= "table" or searched.itemID ~= got.itemID then return false end
	if (searched.battlePetSpeciesID or 0) ~= (got.battlePetSpeciesID or 0) then return false end
	if (searched.itemLevel or 0) ~= 0 and searched.itemLevel ~= got.itemLevel then return false end
	if (searched.itemSuffix or 0) ~= 0 and searched.itemSuffix ~= got.itemSuffix then return false end
	return true
end

-- A search of the player's own is on its way or waits for the throttle,
-- or a full scan is asked for or read: the Sniper lets it go first.
local function SearchBusy()
	return itemSearch ~= nil or waiter[1] ~= nil or (M.FullScanBusy ~= nil and M:FullScanBusy() == true)
end

---------------------------------------------------------------------------
-- Panel on top of Blizzard's auction window
---------------------------------------------------------------------------
local Shopping, Selling, Cancelling, Sniper, Crafting, Compare = {}, {}, {}, {}, {}, {}
Shopping.deals = Deals
local pages = { Shopping = Shopping, Selling = Selling, Cancelling = Cancelling, Sniper = Sniper, Crafting = Crafting, Compare = Compare }
M.pages = pages
local HEADER, FOOTER, PAD = 28, 26, 8
-- The dark rail behind the window's bottom tabs reaches this far past them.
local RAIL_PAD = 2

-- The status line at the panel's foot. owner names who wrote it ("selling"
-- for the price check of the item in the sell slot), so that part can take
-- its own text away again without wiping a scan or a post message.
-- The whole status line as a tooltip of `tip` (the frame over it) while
-- the line is cut; else no tooltip of its own. A field, not a local: the
-- file's main chunk is at Lua's limit of 200 locals.
function M.StatusTip(tip)
	local text = M.panel and M.panel.status
	if not text then return end
	if not (text.IsTruncated and E.PlainCall(text.IsTruncated, text) == true) then
		if GameTooltip:IsOwned(tip) then GameTooltip:Hide() end
		return
	end
	GameTooltip:SetOwner(tip, "ANCHOR_TOP")
	GameTooltip:AddLine(text:GetText(), Kit.TEXT[1], Kit.TEXT[2], Kit.TEXT[3], true)
	GameTooltip:Show()
end

function M:SetStatus(text, owner)
	if not self.panel then return end
	self.panel.status:SetText(text or "")
	self.statusOwner = text and text ~= "" and owner or nil
	-- The pointer rests on the line: its tooltip follows the new text
	-- (the full scan's percent changes while you read it).
	local tip = self.panel.statusTip
	if tip and tip:IsVisible() and tip:IsMouseOver() then M.StatusTip(tip) end
end

function M:ClearStatus(owner)
	if self.panel and self.statusOwner == owner then self:SetStatus("") end
end

function M:UpdateMoney()
	if self.panel and self.panel:IsShown() then self.panel.money:SetText(Money(GetMoney())) end
end

local function BlizzardTabs()
	return AuctionHouseFrame and AuctionHouseFrame.Tabs or {}
end

-- The dark base of EldoUI's panel and of the tab rail: the skin's backdrop,
-- darker and fully opaque, so nothing behind shows through.
local function BaseColor()
	local r, g, b = unpack(E.media.backdropColor)
	return r * 0.6, g * 0.6, b * 0.6, 1
end

---------------------------------------------------------------------------
-- Blizzard's screens under EldoUI's pages. While Shopping, Selling or
-- Canceling is open, the Blizzard screens they replace are put away one by
-- one (never their children, never the whole window), and each is noted.
-- Going back to a Blizzard tab, closing the window or turning Improve off
-- shows exactly the noted ones again. When Blizzard itself picks a screen
-- (its own tab or the buy screen) and that changes its display mode, it
-- has just set every screen, so only the title and close button come back.
-- Asked for the mode it already shows, Blizzard sets no screen at all
-- (SetDisplayMode returns at once, Blizzard_AuctionHouseFrame.lua): its Sell
-- tab while an item still sits in its sell slot, or a bag item clicked on
-- Quick Sell. Then the noted screens come back too (F22: the Sell tab came
-- back empty, seen in the game on 16.11.2026).
---------------------------------------------------------------------------
local NATIVE_SCREENS = { "SearchBar", "CategoriesList", "BrowseResultsFrame", "ItemBuyFrame", "CommoditiesBuyFrame",
	"ItemSellFrame", "ItemSellList", "CommoditiesSellFrame", "CommoditiesSellList", "AuctionsFrame",
	"WoWTokenResults", "WoWTokenSellFrame" }
local NATIVE_CHROME = { "TitleContainer", "TitleText", "CloseButton" }
local putAway = {} -- frame -> "screen" or "chrome"
local modeAway     -- Blizzard's display mode when the first of them was put away

local function Protected(frame)
	return InCombatLockdown() and E.FrameCheck(frame, "IsProtected") and true or false
end

local function DisplayMode()
	local ahf = AuctionHouseFrame
	return ahf and ahf.GetDisplayMode and ahf:GetDisplayMode() or nil
end

local function PutAway(frame, kind)
	if type(frame) ~= "table" or putAway[frame] or not frame.IsShown or not frame:IsShown() then return end
	-- A protected frame can't change in combat: it stays as it is.
	if Protected(frame) then return end
	if next(putAway) == nil then modeAway = DisplayMode() end
	putAway[frame] = kind
	frame:Hide()
end

function M:HideNative()
	local ahf = AuctionHouseFrame
	if not ahf then return end
	for _, key in ipairs(NATIVE_SCREENS) do PutAway(ahf[key], "screen") end
	for _, key in ipairs(NATIVE_CHROME) do PutAway(ahf[key], "chrome") end
end

-- blizzardShown: Blizzard has just chosen its screens; leave those to it.
function M:RestoreNative(blizzardShown)
	for frame, kind in pairs(putAway) do
		putAway[frame] = nil
		if not (blizzardShown and kind == "screen") then
			if Protected(frame) then
				E:RunOutOfCombat(function() frame:Show() end)
			else
				frame:Show()
			end
		end
	end
	modeAway = nil
end

-- After Blizzard's SetDisplayMode (hooked in SetupAuctionHouse): its
-- screens are its own again. Only a new display mode means Blizzard has
-- shown them itself.
function M:OnBlizzardDisplayMode()
	local same = next(putAway) ~= nil and DisplayMode() == modeAway
	self:HidePanel(not same)
end

-- The Blizzard frames put away right now (a copy).
function M:NativeHidden()
	local copy = {}
	for frame, kind in pairs(putAway) do copy[frame] = kind end
	return copy
end

function M:CreatePanel()
	local ahf = AuctionHouseFrame
	local panel = CreateFrame("Frame", "EldoUI_AuctionPanel", ahf)
	panel:SetAllPoints(ahf)
	panel:SetFrameLevel(ahf:GetFrameLevel() + 100)
	panel:EnableMouse(true)
	panel:Hide()
	-- An opaque base so Blizzard's screen underneath never shows through.
	panel.base = panel:CreateTexture(nil, "BACKGROUND", nil, -8)
	panel.base:SetPoint("TOPLEFT", 2, -2)
	panel.base:SetPoint("BOTTOMRIGHT", -2, 2)
	Themed(function() panel.base:SetColorTexture(BaseColor()) end)
	panel.skin = CreateFrame("Frame", nil, panel)
	panel.skin:SetAllPoints()
	panel.skin:SetFrameLevel(panel:GetFrameLevel() + 1)
	E:SetPanelTemplate(panel.skin)
	local content = CreateFrame("Frame", nil, panel)
	content:SetAllPoints()
	content:SetFrameLevel(panel:GetFrameLevel() + 2)
	panel.content = content

	panel.title = Text(content, 16, "LEFT", true)
	panel.title:SetPoint("TOPLEFT", 12, -6)
	panel.accent = AccentTexture(content:CreateTexture(nil, "ARTWORK"))
	panel.accent:SetPoint("TOPLEFT", E.pixel, -HEADER + 4)
	panel.accent:SetPoint("TOPRIGHT", -E.pixel, -HEADER + 4)
	panel.accent:SetHeight(E.pixel * 2)

	local close = CreateFrame("Button", nil, content, "UIPanelCloseButtonNoScripts")
	close:SetSize(22, 22)
	close:SetPoint("TOPRIGHT", -3, -3)
	close:SetScript("OnClick", function() HideUIPanel(AuctionHouseFrame) end)
	if E.SkinCloseButton then Call(E.SkinCloseButton, E, close) end
	panel.close = close

	panel.money = Text(content, 13, "LEFT")
	panel.money:SetPoint("BOTTOMLEFT", PAD + 2, 8)
	-- The status line ends at your gold: a long message is cut with "..."
	-- instead of running out of the window over the gold (seen in the game
	-- on 09.12.2026 with the full scan's message in German). Pointing at a
	-- cut message shows all of it; clicks go through to what lies under it.
	panel.status = Text(content, 13, "RIGHT")
	panel.status:SetPoint("BOTTOMRIGHT", -PAD - 2, 8)
	panel.status:SetPoint("BOTTOMLEFT", panel.money, "BOTTOMRIGHT", 12, 0)
	panel.status:SetWordWrap(false)
	Grey(panel.status)
	local statusTip = CreateFrame("Frame", nil, content)
	statusTip:SetAllPoints(panel.status)
	statusTip:SetMouseMotionEnabled(true)
	if statusTip.SetMouseClickEnabled then statusTip:SetMouseClickEnabled(false) end
	statusTip:SetScript("OnEnter", M.StatusTip)
	statusTip:SetScript("OnLeave", GameTooltip_Hide)
	panel.statusTip = statusTip

	-- Page area between header and footer.
	panel.body = CreateFrame("Frame", nil, content)
	panel.body:SetPoint("TOPLEFT", PAD, -HEADER - 4)
	panel.body:SetPoint("BOTTOMRIGHT", -PAD, FOOTER)
	self.panel = panel

	for _, name in ipairs(TABS) do
		local page = pages[name]
		page.frame = CreateFrame("Frame", nil, panel.body)
		page.frame:SetAllPoints()
		page.frame:Hide()
		page:Create(page.frame)
	end
end

---------------------------------------------------------------------------
-- The window's bottom tabs: Blizzard's Buy / Sell / Auctions (when the
-- window has the EldoUI look) and EldoUI's Shopping / Selling / Canceling
-- share one look, the kit's boxed tab (the box, edge, hover and press of
-- the kit's buttons, the open tab tinted with the accent underline), on
-- one opaque rail so the world never shows through or between them.
---------------------------------------------------------------------------
local navHooked = setmetatable({}, { __mode = "k" })

-- The kit's button edge: the accent on hover, back to the tab's own on leave.
local function NavHover(tab)
	if navHooked[tab] then return end
	local parts = E:GetSkin(tab, "tab")
	if not (parts and parts.bg and parts.bg.SetBackdropBorderColor) then return end
	navHooked[tab] = true
	tab:HookScript("OnEnter", function(self)
		if not self.IsEnabled or self:IsEnabled() then parts.bg:SetBackdropBorderColor(Kit.Accent()) end
	end)
	tab:HookScript("OnLeave", function() parts.bg:SetBackdropBorderColor(unpack(E.media.borderColor)) end)
end

local function StyleNav(list, isSelected)
	E:SkinTabs(list, { edge = "BOTTOM", boxed = true, owner = AuctionHouseFrame, isSelected = isSelected })
	for _, tab in ipairs(list) do NavHover(tab) end
end

-- Blizzard's tabs: none is open while an EldoUI page is.
local function NativeSelected()
	if M.current then return false end
end

function M:CreateTabs()
	local ahf = AuctionHouseFrame
	local blizzard = BlizzardTabs()
	local anchor = blizzard[#blizzard]
	self.tabs = {}
	local previous
	for _, name in ipairs(TABS) do
		local tab = CreateFrame("Button", "EldoUI_AuctionTab" .. name, ahf)
		tab:SetHeight(anchor and anchor:GetHeight() or 30)
		Label(tab, 13)
		tab:SetText(TAB_TITLES[name])
		if previous then
			tab:SetPoint("LEFT", previous, "RIGHT", 4, 0)
		elseif anchor then
			tab:SetPoint("LEFT", anchor, "RIGHT", 4, 0)
		else
			tab:SetPoint("TOPLEFT", ahf, "BOTTOMLEFT", 12, 2)
		end
		previous = tab
		tab.pageName = name
		tab:SetScript("OnClick", function() M:ShowPage(name) end)
		-- A tab that shows its short name says its full name on hover.
		tab:HookScript("OnEnter", function(self)
			if not self.eldoFullTitle then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.eldoFullTitle)
			GameTooltip:Show()
		end)
		tab:HookScript("OnLeave", function(self) if self.eldoFullTitle then GameTooltip:Hide() end end)
		self.tabs[name] = tab
	end
	local list = {}
	for _, name in ipairs(TABS) do list[#list + 1] = self.tabs[name] end
	StyleNav(list, function(tab) return tab.eldoSelected end)
	self:FitTabs()

	local rail = CreateFrame("Frame", "EldoUI_AuctionTabRail", ahf)
	E:SetTemplate(rail)
	Themed(function() rail:SetBackdropColor(BaseColor()) end)
	rail:Hide()
	self.rail = rail
end

-- Each EldoUI tab is as wide as its label needs, at every text size. When
-- the row would pass the window's right edge (large text, a longer
-- language), the tabs first lose some padding, then their labels step down
-- a size, then they take their short names (the full name in the tab's
-- tooltip), stepping down again until the last tab ends inside the window.
-- The size measured is the size drawn: the tabs' own font objects (the
-- skin's, which a hover or a click puts back on the label) get the same
-- size, so a label never grows past its tab.
do -- the tab fit's own locals
local TAB_TEXT, TAB_TEXT_MIN, TAB_FULL_MIN = 13, 9, 12
-- Shorter names for a narrow row (a long language, large text); the full
-- name then shows in the tab's tooltip.
local TAB_SHORT = E:TranslateValues({ Shopping = E.Key("Shopping"), Selling = E.Key("Quick Sell"), Cancelling = E.Key("Undercuts"),
	Sniper = E.Key("Sniper"), Crafting = E.Key("Make"), Compare = E.Key("Compare") })

-- Tab fit: begin
-- The plan for one row: items = { { full = text, short = text } }, room in
-- pixels, measure(text, size) -> width. Returns { size, short (true: the
-- short names), widths = { ... }, total }. Tries, in order: full names at
-- the full size with wide padding, then with narrow padding down to
-- TAB_FULL_MIN, then the short names down to TAB_TEXT_MIN. The last try
-- stands when nothing fits.
function M.TabPlan(items, room, measure)
	local function Try(size, pad, least, short)
		local widths, total = {}, 0
		for index, item in ipairs(items) do
			local text = short and item.short or item.full
			local width = max(least, math.ceil(measure(text, size)) + pad)
			widths[index] = width
			total = total + width
		end
		total = total + 4 * max(0, #items - 1)
		return { size = size, short = short, widths = widths, total = total }
	end
	local plan = Try(TAB_TEXT, 30, 90, false)
	if not room or plan.total <= room then return plan end
	for size = TAB_TEXT, TAB_FULL_MIN, -1 do
		plan = Try(size, 16, 0, false)
		if plan.total <= room then return plan end
	end
	for size = TAB_TEXT, TAB_TEXT_MIN, -1 do
		plan = Try(size, 16, 0, true)
		if plan.total <= room then return plan end
	end
	return plan
end
-- Tab fit: end

-- A label's width at a size. A font string that has not drawn yet can
-- measure 0: then an estimate of about half the size per letter.
local function MeasureLabel(label, text, size)
	ApplyFont(label, size)
	label:SetText(text)
	local width = E.Plain(label:GetStringWidth())
	if type(width) ~= "number" or width < 1 then
		local letters = select(2, tostring(text):gsub("[^\128-\191]", ""))
		width = letters * size * 0.55
	end
	return width
end

-- The tab's own font objects at `size`: copies of the skin's (their color
-- and face), so the size the plan measured stays when a hover or click
-- puts a font object back on the label.
local tabFonts = {}
local function SizedTabFonts(tab, size)
	tab.eldoFonts = tab.eldoFonts or {
		normal = E.PlainCall(tab.GetNormalFontObject, tab), highlight = E.PlainCall(tab.GetHighlightFontObject, tab),
		disabled = E.PlainCall(tab.GetDisabledFontObject, tab),
	}
	for kind, setter in pairs({ normal = "SetNormalFontObject", highlight = "SetHighlightFontObject", disabled = "SetDisabledFontObject" }) do
		local original = tab.eldoFonts[kind]
		if original and original.GetFont and tab[setter] then
			local key = kind .. size
			local font = tabFonts[key]
			if not font then
				font = CreateFont("EldoUI_AuctionTabFont_" .. key)
				tabFonts[key] = font
			end
			Call(font.CopyFontObject, font, original)
			local path, _, flags = original:GetFont()
			if path then Call(font.SetFont, font, path, size, flags or "") end
			Call(tab[setter], tab, font)
		end
	end
end

function M:FitTabs()
	local list = {}
	for _, name in ipairs(TABS) do
		local tab = self.tabs and self.tabs[name]
		local label = tab and tab:GetFontString()
		if label then list[#list + 1] = { tab = tab, label = label, full = TAB_TITLES[name], short = TAB_SHORT[name] } end
	end
	if #list == 0 then return end
	local ahf, first = AuctionHouseFrame, list[1].tab
	local left, right = first:GetLeft(), ahf and ahf:GetRight()
	local room = left and right and (right - 4 - left) or nil
	local plan = M.TabPlan(list, room, function(text, size) return MeasureLabel(list[1].label, text, size) end)
	for index, item in ipairs(list) do
		local text = plan.short and item.short or item.full
		SizedTabFonts(item.tab, plan.size)
		ApplyFont(item.label, plan.size)
		item.tab:SetText(text)
		item.tab:SetWidth(plan.widths[index])
		item.tab.eldoFullTitle = text ~= item.full and item.full or nil
	end
end
end

-- The bottom tabs in their row, left to right: Blizzard's when they have
-- the EldoUI look, then EldoUI's.
function M:NavTabs()
	local list = {}
	if self.skinned then
		for _, tab in ipairs(BlizzardTabs()) do
			if tab:IsShown() then list[#list + 1] = tab end
		end
	end
	for _, name in ipairs(TABS) do
		local tab = self.tabs and self.tabs[name]
		if tab and tab:IsShown() then list[#list + 1] = tab end
	end
	return list
end

-- The rail spans the first to the last tab and the tallest of them, and
-- sits under every tab's box.
function M:LayoutRail()
	local rail = self.rail
	if not rail then return end
	local list = self:NavTabs()
	local own = self.tabs and self.tabs.Shopping
	if not (own and own:IsShown()) or #list == 0 then
		rail:Hide()
		return
	end
	local tallest, lowest = 0, math.huge
	for _, tab in ipairs(list) do
		tallest = max(tallest, tab:GetHeight() or 0)
		lowest = min(lowest, tab:GetFrameLevel())
	end
	local first, last = list[1], list[#list]
	-- The tabs sit centered on one line, so a shorter tab has room above and below.
	local up = (tallest - (first:GetHeight() or 0)) / 2
	local down = (tallest - (last:GetHeight() or 0)) / 2
	rail:ClearAllPoints()
	rail:SetPoint("TOPLEFT", first, "TOPLEFT", -RAIL_PAD, RAIL_PAD + up)
	rail:SetPoint("BOTTOMRIGHT", last, "BOTTOMRIGHT", RAIL_PAD, -RAIL_PAD - down)
	-- Under the tabs' boxes, which sit one level under their tab.
	rail:SetFrameLevel(max(lowest - 2, 0))
	rail:Show()
end

-- The tab look painted last: "<EldoUI page>|<Blizzard tab>". The tabs
-- repaint only when it changes (or after a theme or text size change,
-- force), and not while the window is hidden: then the next show paints.
local paintedTabs

function M:UpdateTabStates(force)
	for name, tab in pairs(self.tabs or {}) do
		PaintTab(tab, self.current == name)
	end
	local ahf = AuctionHouseFrame
	if not (ahf and ahf:IsShown()) then
		paintedTabs = nil
		return
	end
	local key = (self.current or "") .. "|" .. tostring(ahf.selectedTab)
	if key == paintedTabs and not force then return end
	paintedTabs = key
	-- Blizzard's tabs only change look; their selection state is left alone.
	for index, tab in ipairs(BlizzardTabs()) do
		if self.current then
			Call(PanelTemplates_DeselectTab, tab)
		elseif AuctionHouseFrame.selectedTab == index then
			Call(PanelTemplates_SelectTab, tab)
		end
	end
	if E.UpdateTabs then Call(E.UpdateTabs, E) end
end

function M:ShowPage(name)
	if not self.panel or not pages[name] then return end
	self.current = name
	for pageName, page in pairs(pages) do page.frame:SetShown(pageName == name) end
	self.panel.title:SetText(("%s|r  %s"):format(E.color .. (E.brand or "EldoUI"), TAB_TITLES[name]))
	self.panel:Show()
	self:HideNative()
	-- The sell slot's price line belongs to the Selling page.
	if name ~= "Selling" then self:ClearStatus("selling") end
	self:UpdateMoney()
	self:UpdateTabStates()
	self:UpdateScanButton()
	if pages[name].OnShow then pages[name]:OnShow() end
end

-- blizzardShown: Blizzard has just picked one of its own screens.
function M:HidePanel(blizzardShown)
	if not self.panel then return end
	self.panel:Hide()
	self:RestoreNative(blizzardShown)
	if self.current then
		self.lastPage, self.lastHide = self.current, GetTime()
		self.current = nil
		self:UpdateTabStates()
	end
	Deals:UpdateNativeSell(AuctionHouseFrame)
end

local function Allowed(action)
	return M.active and E:BlizzardAllowed("auction-house", action)
end

-- The game's gamepad interface walks the window's buttons with its
-- controller cursor, so EldoUI's tabs and pages step aside while it is on
-- and come back with the mouse interface: the game's own screens stay.
-- The look, the window position and the saved prices stay.
local function Additions()
	return not E:GamepadUIActive()
end

-- EldoUI look for Blizzard's own screens ("Skin"; a reload undoes it).
function M:SkinAuctionHouse()
	if self.skinned or not Allowed("skin") or not AuctionHouseFrame then return end
	self.skinned = true
	if E.SkinPanel then Call(E.SkinPanel, E, AuctionHouseFrame) end
	if E.SkinTabs then Call(StyleNav, BlizzardTabs(), NativeSelected) end
end

-- EldoUI's tabs and panel ("Improve"). The hooks stay once made and check
-- the switch each time they run.
do
	local native = setmetatable({}, { __mode = "k" })

	local function UpdateWarning(frame, warning)
		local ahf = AuctionHouseFrame
		local message
		if ahf and (frame == ahf.ItemSellFrame or frame == ahf.CommoditiesSellFrame)
			and Allowed("improve") and Additions() and not E:StandsBack(M, "tabs")
			and not M.current and E.PlainCall(frame.IsVisible, frame) == true then
			local location = E.PlainCall(frame.GetItem, frame)
			if Deals.ReadableTable(location) then
				local key = Deals.ItemKey(E.PlainCall(AH.GetItemKeyFromItem, location))
				local price
				if frame == ahf.ItemSellFrame then
					local bid, buyout = E.PlainCallAll(frame.GetPrice, frame)
					price = IsPrice(buyout) and buyout or bid
				else
					price = E.PlainCall(frame.GetUnitPrice, frame)
				end
				if key then message = Deals:Warning(DBKeyFromItemKey(key), price) end
			end
		end
		warning:SetText(message or "")
	end

	function Deals:UpdateNativeSell(ahf)
		if not ahf then return end
		for _, field in ipairs({ "ItemSellFrame", "CommoditiesSellFrame" }) do
			local frame = ahf[field]
			local warning = frame and native[frame]
			if warning then UpdateWarning(frame, warning) end
		end
	end

	function Deals:HookNativeSell(ahf)
		if InCombatLockdown() then
			E:RunOutOfCombat(function()
				if ahf == AuctionHouseFrame and Allowed("improve") then Deals:HookNativeSell(ahf) end
			end)
			return
		end
		for _, field in ipairs({ "ItemSellFrame", "CommoditiesSellFrame" }) do
			local frame = ahf[field]
			if E:SkinUsable(frame) and not native[frame] and type(frame.UpdatePostState) == "function"
				and E:SkinUsable(frame.PostButton) and not E.FrameCheck(frame, "IsProtected") and not E.FrameCheck(frame.PostButton, "IsProtected") then
				local warning = Text(frame, 11, "CENTER")
				warning:SetPoint("TOP", frame.PostButton, "BOTTOM", 0, -5)
				warning:SetWidth(320)
				warning:SetTextColor(E:TokenColor("warn"))
				native[frame] = warning
				hooksecurefunc(frame, "UpdatePostState", function() UpdateWarning(frame, warning) end)
				-- The deposit Blizzard's own sell screen shows teaches Crafting
				-- Profit the deposit's share (items only; read, never posted).
				if field == "ItemSellFrame" and type(frame.UpdateDeposit) == "function" then
					hooksecurefunc(frame, "UpdateDeposit", function(self)
						local location = Get(self.GetItem, self)
						local itemID = location and Get(C_Item.GetItemID, location)
						M:LearnDeposit(itemID, Get(self.GetDuration, self), Get(self.GetQuantity, self) or 1, Get(self.GetDepositAmount, self),
							location and Get(C_Item.GetItemLink, location))
					end)
				end
				frame:HookScript("OnShow", function() UpdateWarning(frame, warning) end)
				frame:HookScript("OnHide", function() warning:SetText("") end)
				UpdateWarning(frame, warning)
			end
		end
	end
end

function M:SetupAuctionHouse()
	if self.attached or not AuctionHouseFrame or not Allowed("improve") then return end
	self.attached = true
	self:CreatePanel()
	self:CreateTabs()
	-- Blizzard showing one of its own screens (its tabs, or the buy screen
	-- opened from a result) hides EldoUI's panel.
	if AuctionHouseFrame.SetDisplayMode then
		hooksecurefunc(AuctionHouseFrame, "SetDisplayMode", function() M:OnBlizzardDisplayMode() end)
	end
	for _, tab in ipairs(BlizzardTabs()) do
		tab:HookScript("OnClick", function() M:HidePanel(); M.lastPage = nil end)
	end
	-- A bag item clicked while EldoUI's Quick Sell tab was open goes to EldoUI's sell slot.
	if AuctionHouseFrame.SetPostItem then
		hooksecurefunc(AuctionHouseFrame, "SetPostItem", function(_, location)
			if not (Allowed("improve") and Additions() and location) then return end
			if M.current == "Selling" then
				-- Blizzard kept its screen: the panel is still open.
				Selling:SelectLocation(location)
			elseif M.lastPage == "Selling" and M.lastHide == GetTime() and not M.current then
				-- Blizzard switched to its Sell screen because of this very click.
				M:ShowPage("Selling")
				Selling:SelectLocation(location)
			end
		end)
	end
	if type(AuctionHouseFrame.SendBrowseQuery) == "function" then
		hooksecurefunc(AuctionHouseFrame, "SendBrowseQuery", function(frame)
			if frame == AuctionHouseFrame and M.active and not Deals.shoppingSearch then
				Deals.nativePending, Deals.nativeSearch = Deals:NewResults(), nil
			end
		end)
	end
	Deals:HookNativeSell(AuctionHouseFrame)
	AuctionHouseFrame:HookScript("OnHide", function(frame)
		if frame ~= AuctionHouseFrame then return end
		auctionVisit = auctionVisit + 1
		M:HidePanel()
		M.lastPage = nil
	end)
	-- On every show the tabs fit the window again (its first show places
	-- them), and tabs left unpainted while it was away are painted.
	AuctionHouseFrame:HookScript("OnShow", function()
		if not M.active then return end
		Deals:UpdateNativeSell(AuctionHouseFrame)
		M:FitTabs()
		if not paintedTabs then M:UpdateTabStates() end
	end)
	self:UpdateShown()
end

-- An auction addon with its own screens and price lines: EldoUI's tabs and
-- its price line stand back while it runs (Data/Competitors.lua);
-- the saved prices, the look and the window position stay.
function M:OnStandBack()
	self:UpdateShown()
end

function M:UpdateShown()
	if not self.tabs then return end
	local on = Allowed("improve") and Additions() and not E:StandsBack(self, "tabs")
	for _, tab in pairs(self.tabs) do tab:SetShown(on) end
	if not on then
		Deals.nativePending, Deals.nativeSearch = nil, nil
		self:HidePanel()
	end
	self:LayoutRail()
	Deals:UpdateNativeSell(AuctionHouseFrame)
end

-- Tour help: EldoUI's tabs beside Blizzard's, shown once per account.
local function FirstTab()
	local tab = M.tabs and M.tabs[TABS[1]]
	if tab and tab:IsVisible() then return tab end
end

E.Tour:Register("auction:tabs", {
	form = "spot", word = "auction",
	offer = function(_, force)
		if not FirstTab() then return false end
		return E.Tour:Spot("auction:tabs", {
			force = force, target = FirstTab,
			title = L["EldoUI's auction tabs"],
			text = L["Shopping List, Quick Sell, Cancel Undercut and Sniper are EldoUI's tabs, next to the game's Buy, Sell and Auctions. Every post, purchase and cancel is one click or key press of yours."],
		})
	end,
	replay = function(def)
		if not FirstTab() then
			E:Print(L["This help shows while the auction house is open with EldoUI's tabs."])
			return
		end
		def.offer(def, true)
	end,
})

M.window = E:EconomyWindow({
	id = "auction-house",
	key = "auctionHouse",
	frame = function() return AuctionHouseFrame end,
	mover = "EldoUI_AuctionWindow",
	title = "Auction House",
	point = { "TOPLEFT", "UIParent", "TOPLEFT", 20, -150 },
})

function M:ApplyBlizzard()
	if not self.active or not AuctionHouseFrame then return end
	self:SkinAuctionHouse()
	self.window:Apply()
	self:SetupAuctionHouse()
	self:UpdateShown()
end

function M:RestoreBlizzard()
	self.window:Restore()
	self:UpdateShown()
end

E:RegisterBlizzardHandler("auction-house", {
	owner = "Auction",
	apply = function() M:ApplyBlizzard() end,
	undo = function() M:RestoreBlizzard() end,
	reload = { skin = true },
	install = { skin = true, improve = true },
	-- v0.5.0 added EldoUI's tabs (and skinned the window) when the module was on.
	legacy = function() return M.db and M.db.enabled end,
})

---------------------------------------------------------------------------
-- Deals and watch targets share the price database's item identity.
---------------------------------------------------------------------------
do
	local function ReadableTable(value)
		return not IsSecret(value) and type(value) == "table" and (not canaccesstable or canaccesstable(value))
	end
	Deals.ReadableTable = ReadableTable

	local function Whole(value, lowest)
		return not IsSecret(value) and type(value) == "number" and value >= lowest and value < math.huge and floor(value) == value
	end
	Deals.Whole = Whole

	function Deals.ItemKey(key)
		if not ReadableTable(key) or not Whole(key.itemID, 1) then return end
		local level, suffix, species = E.Plain(key.itemLevel), E.Plain(key.itemSuffix), E.Plain(key.battlePetSpeciesID)
		if IsSecret(key.itemLevel) or IsSecret(key.itemSuffix) or IsSecret(key.battlePetSpeciesID) then return end
		if (level ~= nil and not Whole(level, 0)) or (suffix ~= nil and not Whole(suffix, -math.huge))
			or (species ~= nil and not Whole(species, 0)) then return end
		return { itemID = key.itemID, itemLevel = level or 0, itemSuffix = suffix or 0, battlePetSpeciesID = species or 0 }
	end

	function Deals:Usual(key, db)
		db = db or M.Server.View()
		local history = key and db and PriceHistory(db[key])
		return history and history.usual
	end

	function Deals:Warning(key, price)
		local threshold = M.db.underprice
		if not Whole(threshold, 1) or threshold > 99 or not IsPrice(price) then return end
		local usual = self:Usual(key)
		if usual and price <= usual * (100 - threshold) / 100 then
			return L["Well below the usual price (%s)"]:format(Money(usual))
		end
	end

	function Deals:WatchTargets()
		local targets = Store().watch
		if ReadableTable(targets) then return targets end
	end

	function Deals:NewResults()
		return { market = RealmKey(), rows = {}, hits = {} }
	end

	local function ScanKey(itemID, link)
		local species = link and (link:match("^battlepet:(%d+)") or link:match("|Hbattlepet:(%d+)"))
		if species then
			local number = tonumber(species)
			if Whole(number, 1) then return { itemID = itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = number } end
		end
		if itemID == 82800 then return end
		local class = E.Plain(select(6, Get(C_Item.GetItemInfoInstant, link or itemID)))
		if not Whole(class, 0) then return end
		-- The replicate row's level is the required level on Forever. Read
		-- the actual variant from the optional link for armor and weapons.
		local level, suffix = 0, 0
		local payload = link and (link:match("|Hitem:([^|]+)") or link:match("^item:(.+)$"))
		local classes = Enum.ItemClass or {}
		if class == classes.Weapon or class == classes.Armor then
			if not payload then return end
			level = E.PlainCall(C_Item.GetDetailedItemLevelInfo, link)
			if not Whole(level, 1) then return end
		end
		if payload then
			local field = payload:match("^%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:([^:]*)")
			if field == "" then field = "0" end
			if field then
				suffix = tonumber(field)
				if not Whole(suffix, -math.huge) then return end
			elseif level > 0 then
				return
			end
		end
		return { itemID = itemID, itemLevel = level, itemSuffix = suffix, battlePetSpeciesID = 0 }
	end

	function Deals:ScanRow(key, id, name, icon, quality, usable, count, buyout, link, usual)
		name, icon, usable = E.Plain(name), E.Plain(icon), E.Plain(usable)
		return {
			key = key, itemID = id, name = type(name) == "string" and name or nil,
			link = link, icon = icon, quality = Whole(quality, 0) and quality or nil,
			usable = usable == true, quantity = count, buyout = buyout, price = buyout / count, usual = usual,
		}
	end

	function Deals:BrowseRow(results, result, entry)
		if not ReadableTable(result) then return end
		local key, price = Deals.ItemKey(result.itemKey), result.minPrice
		if not key or not IsPrice(price) then return end
		local id = DBKeyFromItemKey(key)
		local old = results.rows[id]
		if old and old.price <= price then return end
		local link = E.Plain(result.appearanceLink)
		results.rows[id] = {
			key = id, itemID = key.itemID, itemKey = key, price = price,
			quantity = Whole(result.totalQuantity, 0) and result.totalQuantity or nil,
			link = type(link) == "string" and link or nil,
			name = entry and E.Plain(entry.name), quality = entry and E.Plain(entry.quality), icon = entry and E.Plain(entry.icon),
		}
	end

	function Deals:Describe(row)
		if row.buyout and not row.itemKey then row.itemKey = ScanKey(row.itemID, row.link) end
		if row.name and row.icon and Whole(row.quality, 0) then return end
		local item = row.itemKey and E.PlainCall(AH.GetItemKeyInfo, row.itemKey)
		if ReadableTable(item) then
			local name, quality, icon = E.Plain(item.itemName), E.Plain(item.quality), E.Plain(item.iconFileID)
			row.name = row.name or (type(name) == "string" and name or nil)
			row.icon = row.icon or icon
			row.quality = row.quality or (Whole(quality, 0) and quality or nil)
		end
		if not row.name or not row.icon or not row.quality then
			local name, _, quality, _, _, _, _, _, _, icon = E.PlainCallEach(C_Item.GetItemInfo, row.link or row.itemID)
			row.name = row.name or (type(name) == "string" and name or nil)
			row.icon = row.icon or icon
			row.quality = row.quality or (Whole(quality, 0) and quality or nil)
		end
	end

	function Deals:Name(row)
		return row.name or L["Item %s"]:format(row.itemID)
	end

	function Deals:Notify(results, row)
		local mode = E.Plain(M.db.watchAlert)
		if mode ~= "chat" and mode ~= "toast" then return end
		if results.hits[row.key] then return end
		local target = self:Target(row.key)
		if not target or row.price > target then return end
		results.hits[row.key] = true
		self:Describe(row)
		local text = L["%s is at or below your target."]:format(self:Name(row))
		if mode == "toast" then
			M:PushAlert({ title = L["Auction watch list"], text = text, icon = row.icon, options = { page = "module:Auction", key = "watchAlert" } })
		else
			M:Print(text)
		end
	end

	function Deals:FinishResults(results, field)
		if not results or not results.market or results.market ~= RealmKey() then return end
		self.completions = (self.completions or 0) + 1
		results.order = self.completions
		self[field] = results
		if not Allowed("improve") or not Additions() or E:StandsBack(M, "tabs") then return end
		local targets = self:WatchTargets()
		for key in pairs(targets or {}) do
			local row = results.rows[key]
			if row then self:Notify(results, row) end
		end
		if self:Live() then self:Refresh() end
	end

	function Deals:OnNativeBrowse(added, results)
		if not self.nativePending and not (added and self.nativeSearch) then return end
		local search = self.nativePending or self.nativeSearch
		if not ReadableTable(results) or not search.market or search.market ~= RealmKey() then return end
		if not added then wipe(search.rows) end
		for _, result in ipairs(results) do self:BrowseRow(search, result) end
		if not added then
			self.nativePending = nil
			self.nativeSearch = search
		end
		self:FinishResults(search, "search")
	end
end

---------------------------------------------------------------------------
-- Full scan: one click = one C_AuctionHouse.ReplicateItems() request,
-- which Blizzard allows once every 15 minutes. The answer is read in
-- small steps so the game doesn't stall, and the lowest unit buyout of
-- every item is saved like a search result.
---------------------------------------------------------------------------
local FULL_SCAN_COOLDOWN = 15 * 60
local fullScan -- { requested = true } or { index, count, batch } while reading

local FULL_SCAN_ANSWER_WAIT = 120 -- seconds from the click until a request without an answer ends

-- A full scan is asked for or read: the Sniper and the profit checks wait.
function M:FullScanBusy()
	return fullScan ~= nil
end

-- A full scan is asked for and has no answer yet (at most until its
-- deadline): the Sniper starts no purchase step meanwhile. Reading the
-- answer is local; buying may go on then.
function M:FullScanPending()
	return fullScan ~= nil and fullScan.requested == true
end

local function LastFullScan()
	local store = Store()
	store.fullScan = store.fullScan or {}
	return store.fullScan[RealmKey()]
end

function M:FullScanWait()
	local last = LastFullScan()
	if not last then return 0 end
	return max(0, FULL_SCAN_COOLDOWN - (time() - last))
end

local function ScanSupported()
	return AH and AH.ReplicateItems ~= nil and AH.GetNumReplicateItems ~= nil and not fullScan
end

function M:CanFullScan()
	return ScanSupported() and RealmKey() ~= nil
end

function M:FullScan()
	if not ScanSupported() then return end
	-- A Sniper purchase step still open (a price to confirm, a purchase
	-- without its answer): the scan waits for the player's next click.
	if Sniper:PurchaseOpen() then
		self:SetStatus(L["A Sniper purchase is still open: buy or cancel it first, then click Full scan again."])
		return
	end
	local market = RealmKey()
	if not market then
		self:SetStatus(L["The full scan isn't available right now."])
		return
	end
	local wait = self:FullScanWait()
	if wait > 0 then
		self:SetStatus(L["A full scan is possible again in %d min."]:format(math.ceil(wait / 60)))
		return
	end
	local requested = { requested = true, market = market }
	fullScan = requested
	-- The deadline counts from the click: a request still waiting for the
	-- throttle or for its answer then ends, so nothing (the buttons, the
	-- Sniper, the checks) waits for it any longer.
	local send
	C_Timer.After(FULL_SCAN_ANSWER_WAIT, function()
		if fullScan ~= requested then return end
		fullScan = nil
		ClearWaiter(send)
		M:SetStatus(requested.sent and L["The full scan got no answer from the game server. Its button shows when you can try again."]
			or L["The full scan could not be sent: the auction house stayed busy."])
		M:UpdateScanButton()
	end)
	send = function()
		if fullScan ~= requested then return end
		if requested.market ~= RealmKey() or Sniper:PurchaseOpen() then
			fullScan = nil
			if requested.market == RealmKey() then
				M:SetStatus(L["A Sniper purchase is still open: buy or cancel it first, then click Full scan again."])
			end
			M:UpdateScanButton()
			return
		end
		if Call(AH.ReplicateItems) then
			requested.sent = true
			local store = Store()
			store.fullScan = store.fullScan or {}
			store.fullScan[requested.market] = time()
			M:SetStatus(L["Full scan requested. The auction house sends every listing; this can take a moment."])
		else
			fullScan = nil
			M:SetStatus(L["The full scan isn't available right now."])
		end
		M:UpdateScanButton()
	end
	WhenReady(send)
	self:UpdateScanButton()
end

-- What the last full scan saved: { at, items, partial } (partial: the
-- auction house closed before the scan was read to the end).
function M:LastFullScanInfo()
	local info = Store().fullScanInfo
	return info and info[RealmKey()]
end

---------------------------------------------------------------------------
-- Website export (Save full scans for a website): each whole full scan
-- is kept as one JSON text in EldoUIAuctionExport[market], the newest
-- of each house. An addon can't send anything or write a file; the game
-- writes the saved file at a reload, logout or exit, and a program on
-- the player's PC sends the text on from there. So after a scan the
-- reload question offers to write it now (a secure /reload button: one
-- click of the player, never an automatic reload).
--   {"v":1,"house":"<market>","kind":"Neutral","at":<unix time>,
--    "listings":<rows read>,
--    "items":[[itemID,"name" or null,quality or null,lowest unit buyout,
--              units listed,listings],...]}
-- Units and listings count every seller, you too. Caged battle pets
-- (keys "p<species>") are left out.
---------------------------------------------------------------------------
do -- the website export's own locals
	local EXPORT_VERSION = 1

	local function JSONText(text)
		return '"' .. text:gsub('[%c"\\]', function(c)
			if c == '"' then return '\\"' end
			if c == "\\" then return "\\\\" end
			return ("\\u%04x"):format(c:byte())
		end) .. '"'
	end
	M.JSONText = JSONText

	-- A scan's counts while it is read (nil: the switch is off).
	function M.NewScanExport()
		if not (M.db and M.db.exportScans) then return nil end
		return { units = {}, offers = {}, names = {}, quality = {} }
	end

	-- One listing of the scan with a unit buyout: `count` units of `key`.
	function M.CountExport(export, key, name, quality, count)
		if type(key) ~= "number" then return end
		export.units[key] = (export.units[key] or 0) + count
		export.offers[key] = (export.offers[key] or 0) + 1
		if export.names[key] == nil and type(name) == "string" and name ~= "" and not IsSecret(name) then
			export.names[key] = name
			if type(quality) == "number" and not IsSecret(quality) then export.quality[key] = quality end
		end
	end

	-- The JSON text of a whole scan: `batch` holds the lowest unit buyout
	-- of each item (as saved), `export` the counts above.
	function M.ScanExportText(market, at, listings, batch, export)
		local keys = {}
		for key, price in pairs(batch) do
			if type(key) == "number" and type(price) == "number" then keys[#keys + 1] = key end
		end
		table.sort(keys)
		local rows = {}
		for index, key in ipairs(keys) do
			local name, quality = export.names[key], export.quality[key]
			rows[index] = ("[%.0f,%s,%s,%.0f,%.0f,%.0f]"):format(key, name and JSONText(name) or "null",
				quality and ("%.0f"):format(quality) or "null", batch[key], export.units[key] or 0, export.offers[key] or 0)
		end
		return ('{"v":%d,"house":%s,"kind":%s,"at":%.0f,"listings":%.0f,"items":[%s]}'):format(EXPORT_VERSION,
			JSONText(market), JSONText(market:match(" %- (%a+)$") or ""), at, listings or 0, table.concat(rows, ","))
	end

	-- Names the scan's rows didn't carry: the game names a replicate row
	-- only when it has seen the item before (a third of a scan can come
	-- without). First the client's cache, then conUI's loot data (its
	-- German names on a German client, its English ones on an English
	-- client). The rest is asked from the game; what arrives before the
	-- reload goes in then (PackAtLogout writes the text again).
	local waiting = {} -- market -> { at, listings, batch, export, missing = { [itemID] = true }, changed }

	local function KnownName(id)
		local items = C_Item
		local name, _, quality = Get(items and items.GetItemInfo, id)
		if type(name) == "string" and name ~= "" and not IsSecret(name) then
			return name, (type(quality) == "number" and not IsSecret(quality)) and quality or nil
		end
		local LD = rawget(_G, "EldoUI_LootData")
		if type(LD) ~= "table" then return end
		local packed = type(LD.items) == "table" and LD.items[id]
		local english, level
		if type(packed) == "string" then english, level = packed:match("^([^|]*)|(%d*)") end
		local own = type(LD.L) == "table" and type(LD.L.items) == "table" and LD.L.items[id]
		if type(own) == "string" and own ~= "" then return own, tonumber(level) end
		local locale = Get(GetLocale)
		if english and english ~= "" and type(locale) == "string" and locale:sub(1, 2) == "en" then return english, tonumber(level) end
	end
	M.KnownName = KnownName

	local function FillNames(market, at, listings, batch, export)
		local missing, asked = {}, 0
		for key in pairs(batch) do
			if type(key) == "number" and export.names[key] == nil then
				local name, quality = KnownName(key)
				if name then
					export.names[key], export.quality[key] = name, quality
				elseif asked < 3000 then
					missing[key] = true
					asked = asked + 1
					Call(C_Item and C_Item.RequestLoadItemDataByID, key)
				end
			end
		end
		waiting[market] = asked > 0 and { at = at, listings = listings, batch = batch, export = export, missing = missing } or nil
	end

	-- GET_ITEM_INFO_RECEIVED and ITEM_DATA_LOAD_RESULT: a name a kept scan
	-- waits for.
	function M.OnExportItemInfo(itemID)
		if next(waiting) == nil or type(itemID) ~= "number" or IsSecret(itemID) then return end
		for _, wait in pairs(waiting) do
			if wait.missing[itemID] then
				local name, quality = KnownName(itemID)
				if name then
					wait.export.names[itemID], wait.export.quality[itemID] = name, quality
					wait.missing[itemID] = nil
					wait.changed = true
				end
			end
		end
	end

	-- Logout or reload: the kept scans again, with the names that came.
	function M.WriteWaitingExports()
		for market, wait in pairs(waiting) do
			if wait.changed and type(EldoUIAuctionExport) == "table" and EldoUIAuctionExport[market] then
				local ok, text = pcall(M.ScanExportText, market, wait.at, wait.listings, wait.batch, wait.export)
				if ok and type(text) == "string" then EldoUIAuctionExport[market] = text end
			end
			waiting[market] = nil
		end
	end

	-- Keeps a whole scan for the website and asks for the reload that
	-- writes it to the saved file. The batch stays as it is (QueueBatch
	-- only reads it), so the text can be built again at the reload.
	function M.SaveScanExport(scan)
		local market = scan.results and scan.results.market
		if not (scan.export and market) then return end
		local at = time()
		pcall(FillNames, market, at, scan.count, scan.batch, scan.export)
		local ok, text = pcall(M.ScanExportText, market, at, scan.count, scan.batch, scan.export)
		if not ok or type(text) ~= "string" then return end
		if type(EldoUIAuctionExport) ~= "table" then EldoUIAuctionExport = {} end
		EldoUIAuctionExport[market] = text
		E:ShowReloadPrompt(L["The full scan is saved for your website. It reaches the saved file at the next reload, logout or exit: reload now to send it."])
	end
end

-- Saves what a scan read (all of it, or the part read so far).
local function FinishScan(scan, partial)
	local items = scan.items or 0
	QueueBatch(scan.batch, scan.results.market, scan.units)
	local store = Store()
	store.fullScanInfo = store.fullScanInfo or {}
	store.fullScanInfo[scan.results.market] = { at = time(), items = items, partial = partial or nil }
	if not partial then
		Deals:FinishResults(scan.results, "scan")
		-- The listings of this visit for the AH Comparison (a whole scan only).
		if scan.depth then Compare:OnScanDepth(scan.results.market, scan.depth) end
		-- Only a whole scan goes to the website: a part would look like
		-- items that sold out.
		M.SaveScanExport(scan)
	end
	return items
end

local function ReadReplicate()
	local scan = fullScan
	if not scan then return end
	if scan.results.market ~= RealmKey() then
		fullScan = nil
		M:UpdateScanButton()
		return
	end
	local last = min(scan.count - 1, scan.index + 499)
	for index = scan.index, last do
		local name, icon, count, quality, usable, _, _, _, _, buyout, _, _, _, owner, _, _, itemID =
			Get(AH.GetReplicateItemInfo, index)
		if Deals.Whole(itemID, 1) and Deals.Whole(buyout, 1) and Deals.Whole(count, 1) then
			local link
			if itemID == 82800 then link = E.PlainCall(AH.GetReplicateItemLink, index) end
			local key = DBKeyFromLink(type(link) == "string" and link or nil, itemID)
			local unit = floor(buyout / count)
			local known = scan.batch[key]
			if unit > 0 and (not known or unit < known) then
				if not known then scan.items = scan.items + 1 end
				scan.batch[key] = unit
			end
			if scan.export and unit > 0 then M.CountExport(scan.export, key, name, quality, count) end
			-- Other sellers' units (the competition) and, for the AH
			-- Comparison's candidates, their listings of this visit. The
			-- owner can be nil for a row the game has not filled yet (and
			-- may carry a realm suffix): such a row of yours then counts as
			-- another seller's. That only makes the competition look a
			-- little larger; the Sniper never buys your own listings (its
			-- live search marks them), so no gold is at stake.
			local own = scan.me ~= nil and E.Plain(owner) == scan.me
			if not own and unit > 0 then
				scan.units[key] = (scan.units[key] or 0) + count
				local depth = scan.depth
				if depth and scan.depthKeys[key] then
					local flat = depth[key]
					if not flat then flat = {}; depth[key] = flat end
					flat[#flat + 1] = unit
					flat[#flat + 1] = count
				end
			end
			-- Neither the deal list nor the watch alert needs items that
			-- haven't been priced before or added to the watch list.
			local previous = scan.results.rows[key]
			if not previous or previous.price > buyout / count then
				local usual = Deals:Usual(key, scan.baseline)
				if (usual and usual > buyout / count) or scan.targets[key] then
					if itemID ~= 82800 then link = E.PlainCall(AH.GetReplicateItemLink, index) end
					scan.results.rows[key] = Deals:ScanRow(key, itemID, name, icon, quality, usable, count, buyout,
						type(link) == "string" and link or nil, usual)
				end
			end
		end
	end
	scan.index = last + 1
	if scan.index >= scan.count then
		local items = FinishScan(scan)
		fullScan = nil
		local text = L["Full scan done: %s listings, prices for %s items saved."]:format(Abbreviate(scan.count), Abbreviate(items))
		-- On the Sniper tab: its limits in percent of the usual price follow.
		if M.current == "Sniper" then text = text .. " " .. L["The usual prices and the Sniper's percent limits include it now."] end
		M:SetStatus(text)
		M:UpdateScanButton()
		return
	end
	M:SetStatus(L["Reading the full scan: %d%%"]:format(floor(scan.index / scan.count * 100)))
	C_Timer.After(0, function() if fullScan == scan then ReadReplicate() end end)
end

function M:OnReplicateList()
	if not fullScan or not fullScan.requested then return end
	if fullScan.market ~= RealmKey() then
		fullScan = nil
		self:UpdateScanButton()
		return
	end
	local count = E.PlainCall(AH.GetNumReplicateItems)
	if not Deals.Whole(count, 0) then count = 0 end
	local results = Deals:NewResults()
	results.market = fullScan.market
	local depthKeys = Compare:DepthKeys(results.market)
	local me = E.PlainCall(UnitName, "player")
	fullScan = { index = 0, count = count, batch = {}, items = 0, results = results, units = {},
		me = type(me) == "string" and me or nil, depthKeys = depthKeys, depth = depthKeys and {} or nil,
		baseline = M.Server.View(results.market), targets = Deals:WatchTargets() or {}, export = M.NewScanExport() }
	if count == 0 then
		fullScan = nil
		Deals:FinishResults(results, "scan")
		self:SetStatus(L["The full scan returned no listings."])
		self:UpdateScanButton()
		return
	end
	ReadReplicate()
end

-- Stops a scan. A scan that was being read keeps the prices read so far
-- (the listings can't be read once the auction house is closed).
function M:StopFullScan()
	local scan = fullScan
	fullScan = nil
	if scan and scan.batch and next(scan.batch) then FinishScan(scan, true) end
	self:UpdateScanButton()
end

-- The full scan buttons of the Shopping List, Sniper and AH Comparison
-- tabs: one click is one M:FullScan. The label shows the minutes left of
-- the 15-minute lock; while a scan is asked for or read the buttons are
-- grey. A slow ticker updates the minutes while the window is open (it
-- only redraws the labels and asks the auction house for nothing).
do -- the full scan buttons' own locals
local scanButtons, scanTicker = {}, nil

function M:FullScanButton(parent, width)
	local button = Button(parent, L["Full scan"], width or 100)
	button:SetScript("OnClick", function() M:FullScan() end)
	button:HookScript("OnEnter", function(b)
		GameTooltip:SetOwner(b, "ANCHOR_TOP")
		GameTooltip:AddLine(L["Full scan"])
		GameTooltip:AddLine(L["Asks the auction house once for every listing and saves the lowest price of each item. Blizzard allows one full scan every 15 minutes."], Kit.TEXT[1], Kit.TEXT[2], Kit.TEXT[3], true)
		GameTooltip:AddLine(L["Not the Sniper's scan, which searches only the items you watch."], E:TokenColor("secondary", true))
		local wait = M:FullScanWait()
		if wait > 0 then GameTooltip:AddLine(L["Possible again in %d min."]:format(math.ceil(wait / 60)), E:TokenColor("warn")) end
		if fullScan then GameTooltip:AddLine(L["A full scan is under way."], E:TokenColor("warn")) end
		local last = M:LastFullScanInfo()
		if last and last.partial then
			GameTooltip:AddLine(L["The last full scan stopped when the auction house closed. The prices read until then are saved."], E:TokenColor("secondary", true))
		end
		GameTooltip:Show()
	end)
	button:HookScript("OnLeave", GameTooltip_Hide)
	scanButtons[#scanButtons + 1] = button
	self:UpdateScanButton()
	return button
end

-- "Full scan", or "Full scan (12 min)" while the lock lasts.
function M:FullScanLabel()
	local wait = self:FullScanWait()
	if wait > 0 then return L["Full scan (%d min)"]:format(math.ceil(wait / 60)) end
	return L["Full scan"]
end

function M:UpdateScanButton()
	local label, enabled = self:FullScanLabel(), ScanSupported() and true or false
	for _, button in ipairs(scanButtons) do
		button:SetText(label)
		button:SetEnabled(enabled)
	end
	local frame = AuctionHouseFrame
	local open = frame ~= nil and E.PlainCall(frame.IsShown, frame) == true
	if open and #scanButtons > 0 and self:FullScanWait() > 0 then
		if not scanTicker then scanTicker = C_Timer.NewTicker(20, function() M:UpdateScanButton() end) end
	elseif scanTicker then
		scanTicker:Cancel()
		scanTicker = nil
	end
end
end

---------------------------------------------------------------------------
-- Shopping
---------------------------------------------------------------------------
local function NewShoppingVisit()
	return { results = {}, byKey = {}, queue = {}, terms = {}, searching = false }
end
local shop = NewShoppingVisit()

function Shopping:ReleaseVisit()
	shop = NewShoppingVisit()
	if self.results then self.results:ReleaseItems() end
	if Deals.dealList then Deals.dealList:ReleaseItems() end
end

-- Results you already know (recipes, mounts, pets, toys) get
-- a green icon. What counts as known is what the game reports.
local function KnownTint(entry)
	if not M.db.knownTint or not E.IsItemKnown then return nil end
	local item = entry.link or (entry.itemKey and entry.itemKey.itemID)
	if item and E:IsItemKnown(item) then return unpack(E.knownTint) end
	-- Characters module: recipes one of your characters can learn.
	if item and E.AltRecipeTint then return E:AltRecipeTint(item) end
end

local function Lists() return Store().lists end
local function Recent() return Store().recent end

local function AddRecent(term)
	local list = Recent()
	for i = #list, 1, -1 do
		if list[i]:lower() == term:lower() then table.remove(list, i) end
	end
	table.insert(list, 1, term)
	while #list > RECENT_MAX do table.remove(list) end
end

local function ResolveEntry(entry)
	local info = E.PlainCall(AH.GetItemKeyInfo, entry.itemKey)
	local name = Deals.ReadableTable(info) and E.Plain(info.itemName)
	if type(name) == "string" then
		entry.name, entry.quality, entry.icon, entry.commodity = name, E.Plain(info.quality), E.Plain(info.iconFileID), E.Plain(info.isCommodity)
		entry.pending = nil
	else
		local itemName, _, quality, _, _, _, _, _, _, icon = E.PlainCallEach(C_Item.GetItemInfo, entry.itemKey.itemID)
		entry.name = itemName or entry.name or L["Item %s"]:format(entry.itemKey.itemID)
		entry.quality = quality or entry.quality
		entry.icon = icon or entry.icon or (C_Item.GetItemIconByID and C_Item.GetItemIconByID(entry.itemKey.itemID))
		entry.pending = true
	end
end

-- Exact searches ("Iron Ore" in quotes) keep only that exact name.
local function MatchesTerm(entry)
	if not entry.exact then return true end
	if entry.pending then return true end
	return entry.name and entry.name:lower() == entry.exact:lower()
end

local function RecipeTerms(itemID, recipe)
	local terms = {}
	local function Add(id)
		local name = C_Item.GetItemInfo(id)
		if name then
			terms[#terms + 1] = '"' .. name .. '"'
		elseif C_Item.RequestLoadItemDataByID then
			C_Item.RequestLoadItemDataByID(id)
		end
	end
	Add(itemID)
	for reagent in pairs(recipe.r or {}) do Add(reagent) end
	return terms
end

function Shopping:Rebuild()
	local list = {}
	for _, entry in ipairs(shop.results) do
		if MatchesTerm(entry) then list[#list + 1] = entry end
	end
	self.results:SetItems(list)
	if #list == 0 then
		self.results:SetEmptyText(shop.searching and L["Searching..."] or (shop.done and L["Nothing found."] or L["Type a search term, or pick a shopping list."]))
	else
		self.results:SetEmptyText(nil)
	end
	self.more:SetShown(Deals.view and Deals.view.selected == "results" and shop.single and shop.done
		and not Get(AH.HasFullBrowseResults) and #shop.results > 0)
end

function Shopping:AddBrowseResults(results, exact)
	local batch = {}
	for _, result in ipairs(Deals.ReadableTable(results) and results or {}) do
		local itemKey = Deals.ReadableTable(result) and Deals.ItemKey(result.itemKey)
		if itemKey then
			local id = KeyString(itemKey)
			local entry = shop.byKey[id]
			if not entry then
				entry = { itemKey = itemKey, exact = exact }
				shop.byKey[id] = entry
				shop.results[#shop.results + 1] = entry
			end
			entry.browse = result
			entry.price = IsPrice(result.minPrice) and result.minPrice or nil
			entry.available = Deals.Whole(result.totalQuantity, 0) and result.totalQuantity or nil
			entry.own = E.Plain(result.containsOwnerItem) == true
			ResolveEntry(entry)
			local key = DBKeyFromItemKey(itemKey)
			if entry.price and (not batch[key] or entry.price < batch[key]) then batch[key] = entry.price end
		end
	end
	local resultsMarket = shop.dealResults and shop.dealResults.market
	if resultsMarket and resultsMarket == RealmKey() then SaveBatch(batch, resultsMarket) end
	self:Rebuild()
end

function Deals:FinishShopping()
	local results = shop.dealResults
	if not results then return end
	-- Exact names can be unresolved just after the browse event. Wait for
	-- the item data before including or announcing those rows.
	wipe(results.rows)
	for _, entry in ipairs(shop.results) do
		if (not entry.exact or not entry.pending) and MatchesTerm(entry) then self:BrowseRow(results, entry.browse, entry) end
	end
	self:FinishResults(results, "search")
end

local function SendNextTerm()
	local term = table.remove(shop.queue, 1)
	if not term then
		shop.searching = false
		Deals.shoppingSearch = nil
		shop.done = true
		Shopping.searchButton:Enable()
		M:SetStatus(L["%d results."]:format(#Shopping.results.shown))
		Shopping:Rebuild()
		Deals:FinishShopping()
		return
	end
	WhenReady(function()
		if not shop.searching then return end
		local exact = term:match('^"(.*)"$')
		shop.current = { term = term, exact = exact }
		M:SetStatus(shop.total > 1 and L["Searching %d / %d: %s"]:format(shop.total - #shop.queue, shop.total, term) or L["Searching: %s"]:format(term))
		local ok = Call(AH.SendBrowseQuery, {
			searchString = exact or term,
			sorts = PriceSorts(),
			filters = {},
			itemClassFilters = {},
		})
		if not ok then SendNextTerm() end
	end)
end

-- Search one term, or every term of a list. Started by a click; each term
-- waits for the throttle before it is sent.
function Shopping:Search(terms, single)
	local clean = {}
	for _, term in ipairs(terms) do
		term = strtrim(term or "")
		if term ~= "" then clean[#clean + 1] = term end
	end
	if #clean == 0 then return end
	wipe(shop.results)
	wipe(shop.byKey)
	Deals.selected = nil
	if Deals.quickAdd then Deals.quickAdd:Disable() end
	shop.dealResults = Deals:NewResults()
	Deals.nativePending, Deals.nativeSearch = nil, nil
	shop.queue = clean
	shop.total = #clean
	shop.single = single
	shop.searching = true
	Deals.shoppingSearch = true
	shop.done = false
	if single then
		AddRecent(clean[1])
		if self.side.selected == "recent" then self:RefreshSide() end
	end
	self:Rebuild()
	SendNextTerm()
end

-- UPDATED brings the full result list, ADDED the extra page of "Load more".
function Shopping:OnBrowseResults(added)
	if not shop.current then return end
	local results = added or Get(AH.GetBrowseResults)
	self:AddBrowseResults(results, shop.current.exact)
	if shop.searching then
		if not added then
			shop.last, shop.current = shop.current, nil
			SendNextTerm()
		end
	else
		shop.last, shop.current = shop.current, nil
		M:SetStatus(L["%d results."]:format(#self.results.shown))
		self:Rebuild()
		Deals:FinishShopping()
	end
end

function Shopping:OnBrowseFailure()
	if not shop.searching then return end
	M:SetStatus(L["The auction house did not answer. Try again."])
	shop.current = nil
	SendNextTerm()
end

-- Opens Blizzard's own buy screen for the item.
local function OpenBuy(entry)
	local result = entry.browse
	if not Deals.ReadableTable(result) or not IsPrice(result.minPrice) then return end
	local key = Deals.ItemKey(result.itemKey)
	if not key or not AuctionHouseFrame or not AuctionHouseFrame.SelectBrowseResult then
		M:Print(L["Use Blizzard's Buy tab for this item."])
		return
	end
	-- The native mode setter returns early for the already-selected Buy
	-- mode. Restore its frames before it runs so they also show in that case.
	M:HidePanel()
	if not Call(AuctionHouseFrame.SelectBrowseResult, AuctionHouseFrame, { itemKey = key, minPrice = result.minPrice }) then
		M:Print(L["Use Blizzard's Buy tab for this item."])
	end
end

do
	local function ResultKey(entry)
		local key = entry.key or (entry.itemKey and DBKeyFromItemKey(entry.itemKey))
		if key ~= 82800 then return key end
	end

	function Deals.IsWatchHit(entry)
		local target = Deals:Target(ResultKey(entry))
		return target and IsPrice(entry.price) and entry.price <= target
	end

	local function WatchHit(entry)
		if Deals.IsWatchHit(entry) then
			return L["Target met"], E:TokenColor("good")
		end
		return ""
	end

	local function SetItemTip(row, entry)
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		if entry.link and GameTooltip.SetHyperlink then
			Call(GameTooltip.SetHyperlink, GameTooltip, entry.link)
		elseif entry.itemKey then
			SetItemKeyTooltip(GameTooltip, entry.itemKey)
		elseif entry.itemID then
			GameTooltip:SetItemByID(entry.itemID)
		else
			GameTooltip:AddLine(Deals:Name(entry))
		end
	end

	local function ResultTip(entry, row)
		SetItemTip(row, entry)
		if entry.buyout then
			GameTooltip:AddLine(L["Stack buyout: %s"]:format(Money(entry.buyout)), E:TokenColor("secondary"))
		else
			GameTooltip:AddLine(L["Available counts the whole group, including listings above the shown price."], E:TokenColor("secondary", true))
		end
		GameTooltip:Show()
	end

	local function ItemColumn()
		return { key = "name", title = "Name", flex = true, icon = function(row) return row.icon end,
			text = function(row) return Deals:Name(row), QualityColor(row.quality) end,
			sort = function(row) return Deals:Name(row):lower() end }
	end

	local function PriceColumn(key, label)
		return { key = key, title = label, width = 118, justify = "RIGHT",
			text = function(row) return IsPrice(row[key]) and Money(row[key]) or "" end,
			sort = function(row) return row[key] end }
	end

	local function DealMatches(row, usual)
		if not usual or row.price >= usual then return end
		local saved = usual - row.price
		local percent, gold = M.db.dealPercent, M.db.dealGold
		if not Deals.Whole(percent, 0) then percent = 20 end
		if not Deals.Whole(gold, 0) then gold = 0 end
		if saved * 100 < usual * percent or saved < gold * 10000 then return end
		if Deals.Whole(M.db.dealQuality, 0) then
			Deals:Describe(row)
			if row.quality ~= M.db.dealQuality then return end
		end
		if Deals.Whole(M.db.dealClass, 0) then
			local item = row.link or row.itemID
			local _, _, _, _, _, class = E.PlainCallEach(C_Item.GetItemInfoInstant, item)
			if class ~= M.db.dealClass then return end
		end
		if E.Plain(M.db.dealUsable) == true then
			local usable = row.usable
			if usable == nil then usable = E.PlainCall(C_Item.IsUsableItem, row.link or row.itemID) end
			if usable ~= true then return end
		end
		return saved * 100 / usual
	end

	function Deals:RebuildDeals()
		local results = self.search
		if self.source.selected == "scan" then results = self.scan end
		local display = {}
		if results and results.market and results.market == RealmKey() then
			local prices = M.Server.View(results.market)
			for key, row in pairs(results.rows) do
				local usual = row.usual
				if self.source.selected ~= "scan" then usual = self:Usual(key, prices) end
				local saving = DealMatches(row, usual)
				if saving then
					self:Describe(row)
					row.usual, row.saving = usual, saving
					display[#display + 1] = row
				end
			end
		end
		self.dealList:SetItems(display)
	end

	function Deals:RebuildWatch()
		local display = {}
		local market = RealmKey()
		local search = market and self.search and self.search.market == market and self.search
		local scan = market and self.scan and self.scan.market == market and self.scan
		if search and scan and scan.order > search.order then search, scan = scan, search end
		for key in pairs(self:WatchTargets() or {}) do
			local rule = self.Rule(key)
			if rule then
				local target = self:Target(key)
				local itemID = self.Whole(key, 1) and key
				local species = not IsSecret(key) and type(key) == "string" and tonumber(key:match("^p(%d+)$"))
				if not itemID and self.Whole(species, 1) then itemID = 82800 end
				if itemID then
					local recent = search and search.rows[key] or scan and scan.rows[key]
					local row = {
						key = key, itemID = itemID, target = target, rule = rule, price = recent and recent.price,
						itemKey = recent and recent.itemKey or (species and { itemID = itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = species }),
						link = recent and recent.link, name = recent and recent.name,
						icon = recent and recent.icon, quality = recent and recent.quality,
					}
					self:Describe(row)
					display[#display + 1] = row
				end
			end
		end
		self.watchList:SetItems(display)
	end

	function Deals:Refresh()
		if not self.view then return end
		local key = self.view.selected
		Shopping.sideFrame:SetShown(key == "results")
		Shopping.results:SetShown(key == "results")
		self.quickAdd:SetShown(key == "results")
		self.quickAdd:SetEnabled(self.selected ~= nil)
		self.dealPage:SetShown(key == "deals")
		self.watchPage:SetShown(key == "watch")
		if key ~= "results" then Shopping.box:ClearFocus() end
		if key == "deals" then self:RebuildDeals() end
		if key == "watch" then self:RebuildWatch() end
		Shopping:Rebuild()
	end

	function Deals:Live()
		return Allowed("improve") and Additions() and M.current == "Shopping"
			and M.panel and M.panel:IsVisible() and not E:StandsBack(M, "tabs")
	end

	function Deals:Edit(entry)
		if not self:Live() then return end
		local key = ResultKey(entry)
		if not key then return end
		local editor = self.editor
		editor.key, editor.targets = key, self:WatchTargets()
		if not editor.targets then return end
		if not entry.itemID then entry.itemID = entry.itemKey.itemID end
		self:Describe(entry)
		editor.title:SetText(L["Target for %s"]:format(self:Name(entry)))
		editor.amount:SetValue(self:Target(key) or 0)
		editor:Show()
		editor.amount.boxes[1]:SetFocus()
		editor.amount.boxes[1]:HighlightText()
	end

	function Deals:SaveTarget()
		local editor = self.editor
		if not editor:IsVisible() or not self:Live() or editor.targets ~= self:WatchTargets() then return end
		local price = editor.amount:GetValue()
		if not self.Whole(price, 1) then return end
		-- A fixed price; the Sniper's other settings for the item stay.
		local rule = self.Rule(editor.key) or {}
		rule.fixed, rule.percent = price, nil
		self:SetRule(editor.key, rule)
		editor:Hide()
		self.view:Select("watch")
	end

	function Deals:RemoveTarget(row)
		if not self:Live() then return end
		local targets = self:WatchTargets()
		if not targets then return end
		targets[row.key] = nil
		Sniper.hits[row.key] = nil
		self:Refresh()
	end

	function Deals:WatchCursor()
		if not self:Live() then return end
		local kind, id, link = E.PlainCallEach(GetCursorInfo)
		if kind ~= "item" or not self.Whole(id, 1) then return end
		link = type(link) == "string" and link or nil
		local key = DBKeyFromLink(link, id)
		if id == 82800 and key == id then return end
		self:Edit({ key = key, itemID = id, link = link })
	end

	function Deals:ClickResult(entry, mouse, row)
		if mouse ~= "RightButton" then return end
		self.selected = entry
		self.quickAdd:Enable()
		Shopping.results:Refresh()
		Kit.ContextMenu(row, function(_, menu)
			menu:CreateButton(L["Set watch price"], function()
				if row.item == entry then Deals:Edit(entry) end
			end)
			menu:CreateButton(L["Open in Buy"], function()
				if row.item == entry then Deals:Open(entry) end
			end)
		end)
		return true
	end

	function Deals:Open(row)
		if not Deals:Live() then return end
		if row.browse then OpenBuy(row); return end
		self:Describe(row)
		local info = row.itemKey and E.PlainCall(AH.GetItemKeyInfo, row.itemKey)
		if not IsPrice(row.price) or not Deals.ReadableTable(info) or type(E.Plain(info.isCommodity)) ~= "boolean" then
			M:Print(L["Use Blizzard's Buy tab for this item."])
			return
		end
		OpenBuy({ browse = { itemKey = row.itemKey, minPrice = floor(row.price + 0.5) } })
	end

	local function CreateEditor(frame)
		local editor = CreateFrame("Frame", nil, frame)
		editor:SetSize(345, 94)
		editor:SetPoint("TOPRIGHT", 0, -32)
		editor:SetFrameLevel(frame:GetFrameLevel() + 12)
		editor:EnableMouse(true)
		E:SetPanelTemplate(editor)
		editor.title = Text(editor, 13, "LEFT", true)
		editor.title:SetPoint("TOPLEFT", 10, -8)
		editor.title:SetPoint("TOPRIGHT", -10, -8)
		editor.amount = Deals.MoneyInput(editor, function() end)
		editor.amount:SetPoint("TOPLEFT", 10, -34)
		local save = Button(editor, L["Save target"], 130, false, "primary")
		save:SetPoint("BOTTOMLEFT", 10, 8)
		save:SetScript("OnClick", function() Deals:SaveTarget() end)
		local cancel = Button(editor, L["Cancel"], 110)
		cancel:SetPoint("LEFT", save, "RIGHT", 6, 0)
		cancel:SetScript("OnClick", function() editor:Hide() end)
		for _, box in ipairs(editor.amount.boxes) do
			box:SetScript("OnEnterPressed", function() Deals:SaveTarget() end)
			box:SetScript("OnEscapePressed", function() editor:Hide() end)
		end
		editor:SetScript("OnHide", function()
			for _, box in ipairs(editor.amount.boxes) do box:ClearFocus() end
			editor.key, editor.targets = nil, nil
		end)
		editor:Hide()
		Deals.editor, editor.save = editor, save
	end

	function Deals:Create(frame)
		self.view = TabStrip(frame, { { key = "results", label = "Results" }, { key = "deals", label = "Deals" },
			{ key = "watch", label = "Auction watch list" } }, function() Deals:Refresh() end)
		self.view.tabs[1]:SetPoint("TOPLEFT", 0, -30)
		local dealPage = CreateFrame("Frame", nil, frame)
		dealPage:Hide()
		dealPage:SetPoint("BOTTOMRIGHT")
		-- Under the tabs, which grow with Large text.
		local function Place() dealPage:SetPoint("TOPLEFT", 0, -36 - Kit.TabHeight()) end
		Place()
		E:RegisterThemed(dealPage, Place)
		self.dealPage = dealPage
		self.source = TabStrip(dealPage, { { key = "search", label = "Last search" }, { key = "scan", label = "Last full scan" } },
			function() Deals:RebuildDeals() end)
		self.source.tabs[1]:SetPoint("TOPLEFT")
		self.source:Select("search", true)
		self.dealList = CreateListView(dealPage, {
			header = true,
			columns = {
				ItemColumn(),
				PriceColumn("usual", E.Key("Usual price")),
				PriceColumn("price", "Unit price"),
				{ title = "Quantity", width = 65, justify = "RIGHT",
					text = function(row) return row.quantity and Abbreviate(row.quantity) or "?" end,
					sort = function(row) return row.quantity end },
				{ title = "Savings", width = 80, justify = "RIGHT",
					text = function(row) return ("%d%%"):format(floor(row.saving)) end,
					sort = function(row) return row.saving end },
				{ width = 122, text = WatchHit },
			},
			onClick = function(row, mouse, button)
				if not Deals:ClickResult(row, mouse, button) then Deals:Open(row) end
			end,
			onEnter = ResultTip,
			empty = L["No deals match this view."],
		})
		self.dealList:SetPoint("TOPLEFT", 0, -30)
		self.dealList:SetPoint("BOTTOMRIGHT")
		self.dealList.sortIndex, self.dealList.sortDesc = 5, true

		local watchPage = CreateFrame("Frame", nil, frame)
		watchPage:Hide()
		watchPage:SetPoint("TOPLEFT", 0, -60)
		watchPage:SetPoint("BOTTOMRIGHT")
		self.watchPage = watchPage
		local add = Button(watchPage, L["Drop an item to watch"], 218)
		add:SetPoint("TOPLEFT")
		add:SetScript("OnClick", function() Deals:WatchCursor() end)
		add:SetScript("OnReceiveDrag", function() Deals:WatchCursor() end)
		self.add = add
		self.watchList = CreateListView(watchPage, {
			header = true,
			columns = { ItemColumn(),
				{ key = "target", title = E.Key("Target price"), width = 118, justify = "RIGHT",
					text = function(row) return Deals.LimitText(row.rule, row.target) end, sort = function(row) return row.target or 0 end },
				PriceColumn("price", "Last seen"),
				{ width = 122, text = WatchHit }, { width = 30 } },
			setupRow = function(row)
				row.remove = Glyph(row, "x", 16)
				row.remove.tip = L["Remove from watch list"]
				row.remove:SetPoint("RIGHT", -6, 0)
				row.remove:SetScript("OnClick", function() if row.item then Deals:RemoveTarget(row.item) end end)
			end,
			onClick = function(row) Deals:Edit(row) end,
			onEnter = function(entry, row) SetItemTip(row, entry); GameTooltip:Show() end,
			empty = L["No auction targets yet."],
		})
		self.watchList:SetPoint("TOPLEFT", 0, -30)
		self.watchList:SetPoint("BOTTOMRIGHT")
		self.watchList.sortIndex = 1

		self.quickAdd = Button(frame, L["Watch item"], 168)
		self.quickAdd:SetPoint("BOTTOMLEFT", Shopping.results, "BOTTOMLEFT", 0, -26)
		self.quickAdd:SetScript("OnClick", function()
			if Deals.selected then Deals:Edit(Deals.selected) end
		end)
		Tooltip(self.quickAdd, L["Watch item"], L["Right-click a result to select it or to set its target price."])
		CreateEditor(frame)
		frame:HookScript("OnHide", function() Deals.editor:Hide() end)
		self.view:Select("results")
	end
end

-- Shopping lists side panel: lists (with their terms when selected) or recent searches.
function Shopping:SelectedList()
	local lists = Lists()
	return lists[self.listIndex or 0]
end

function Shopping:RefreshSide()
	local items = {}
	if self.side.selected == "lists" then
		for index, list in ipairs(Lists()) do
			items[#items + 1] = { kind = "list", list = list, index = index }
			if index == self.listIndex then
				for termIndex, term in ipairs(list.terms) do
					items[#items + 1] = { kind = "term", term = term, list = list, termIndex = termIndex }
				end
			end
		end
		self.sideList:SetEmptyText(#items == 0 and L["No shopping lists yet. Click New."] or nil)
	elseif self.side.selected == "crafting" then
		for itemID, recipe in pairs(Recipes()) do
			local cost, complete = M:GetCraftingCost(itemID)
			local value = M:GetPrice(itemID)
			items[#items + 1] = { kind = "recipe", itemID = itemID, recipe = recipe, cost = cost, complete = complete,
				profit = (value and cost and complete) and (value - cost) or nil }
		end
		table.sort(items, function(a, b)
			if (a.profit ~= nil) ~= (b.profit ~= nil) then return a.profit ~= nil end
			if a.profit and b.profit and a.profit ~= b.profit then return a.profit > b.profit end
			return (a.recipe.name or "") < (b.recipe.name or "")
		end)
		self.sideList:SetEmptyText(#items == 0 and L["Open a profession window once and its recipes show here."] or nil)
	else
		for index, term in ipairs(Recent()) do items[#items + 1] = { kind = "recent", term = term, index = index } end
		self.sideList:SetEmptyText(#items == 0 and L["No recent searches."] or nil)
	end
	self.sideList:SetItems(items)
	local list = self:SelectedList()
	self.searchList:SetEnabled(list ~= nil and #list.terms > 0)
	self.renameButton:SetEnabled(list ~= nil)
	self.exportButton:SetEnabled(list ~= nil)
	self.searchList:SetShown(self.side.selected == "lists")
	self.listButtons:SetShown(self.side.selected == "lists")
end

-- Another module wrote EldoUIDB.auction.lists (the Profession Planner's
-- "Send to Shopping"): an open side list shows it at once.
function M:ListsChanged()
	local frame = Shopping.frame
	if Shopping.sideList and frame and frame:IsVisible() then Shopping:RefreshSide() end
end

-- One shopping list by name, made or replaced (the Profession Planner's
-- "Send to Shopping"). terms: a list of search texts. Other lists are
-- left as they are.
function M:SetShoppingList(name, terms)
	if type(name) ~= "string" or name == "" then return end
	terms = type(terms) == "table" and terms or {}
	local lists = Lists()
	for _, list in ipairs(lists) do
		if list.name == name then
			list.terms = terms
			self:ListsChanged()
			return
		end
	end
	lists[#lists + 1] = { name = name, terms = terms }
	self:ListsChanged()
end

local function UniqueName(base)
	local taken = {}
	for _, list in ipairs(Lists()) do taken[list.name] = true end
	local name, n = base, 2
	while taken[name] do name = ("%s %d"):format(base, n); n = n + 1 end
	return name
end

function Shopping:NewList(name, terms)
	local lists = Lists()
	lists[#lists + 1] = { name = UniqueName(name), terms = terms or {} }
	self.listIndex = #lists
	self.side:Select("lists")
end

function Shopping:AddTerm(term)
	term = strtrim(term or "")
	if term == "" then return end
	local list = self:SelectedList()
	if not list then
		self:NewList(L["Shopping list"])
		list = self:SelectedList()
	end
	for _, existing in ipairs(list.terms) do
		if existing:lower() == term:lower() then return end
	end
	list.terms[#list.terms + 1] = term
	M:SetStatus(L["Added \"%s\" to %s."]:format(term, list.name))
	self:RefreshSide()
end

-- Inline name box for New / Rename.
function Shopping:AskName(title, initial, onSave)
	local ask = self.ask
	ask.label:SetText(title)
	ask.box:SetText(initial or "")
	ask.onSave = onSave
	ask:Show()
	ask.box:SetFocus()
	ask.box:HighlightText()
end

function Shopping:Export()
	local list = self:SelectedList()
	if not list then return end
	local lines = { "EldoUI shopping list: " .. list.name } -- no-L: Import below reads this header in every language
	for _, term in ipairs(list.terms) do lines[#lines + 1] = term end
	if E.ShowCopyBox then
		E:ShowCopyBox(L["Export: %s"]:format(list.name), L["One search term per line. Press Ctrl+C to copy; others paste it under Import."], table.concat(lines, "\n"))
	end
end

function Shopping:Import()
	if not E.ShowPasteBox then return end
	E:ShowPasteBox(L["Import a shopping list"], L["Paste a list (one search term per line) and click Save."], function(text)
		local name, terms = nil, {}
		for line in tostring(text or ""):gmatch("[^\r\n]+") do
			line = strtrim(line)
			local header = line:match("^EldoUI shopping list:%s*(.+)$")
			if header then
				name = header
			elseif line ~= "" and #terms < 500 then
				terms[#terms + 1] = E:Utf8Sub(line, 120)
			end
		end
		if #terms == 0 then return M:Print(L["Nothing to import."]) end
		Shopping:NewList(name or L["Imported"], terms)
		M:Print(L["Imported %d search terms."]:format(#terms))
	end)
end

-- Load more results (a click): the next page of the single search shown.
-- The request waits for the throttle; when its turn comes it sends nothing
-- if a newer search started meanwhile (or the visit ended), so the pages of
-- two searches never mix.
function Shopping:LoadMore()
	if not shop.single or shop.searching or not shop.last then return end
	local last, visit = shop.last, M.Visit()
	WhenReady(function()
		if shop.searching or not shop.single or shop.last ~= last or M.Visit() ~= visit then return end
		shop.current = last
		if Call(AH.RequestMoreBrowseResults) then
			M:SetStatus(L["Loading more..."])
		end
	end)
end

function Shopping:Create(frame)
	local SIDE = 236

	-- Search bar
	local label = Text(frame, 14, "LEFT", true)
	label:SetPoint("TOPLEFT", 2, -4)
	label:SetText(L["Search"])
	local box = Input(frame, 260)
	box:SetPoint("LEFT", label, "RIGHT", 8, 0)
	box:SetScript("OnEnterPressed", function(b)
		b:ClearFocus()
		Shopping:Search({ b:GetText() }, true)
	end)
	self.box = box
	local search = Button(frame, L["Search"], 90)
	search:SetPoint("LEFT", box, "RIGHT", 8, 0)
	search:SetScript("OnClick", function() Shopping:Search({ box:GetText() }, true) end)
	Tooltip(search, L["Search"], L["Put a term in quotes (\"Iron Ore\") for an exact name."])
	self.searchButton = search
	local add = Button(frame, L["Add to list"], 100)
	add:SetPoint("LEFT", search, "RIGHT", 4, 0)
	add:SetScript("OnClick", function() Shopping:AddTerm(box:GetText()) end)
	Tooltip(add, L["Add to list"], L["Adds the search term to the selected shopping list."])
	local scan = M:FullScanButton(frame, 130)
	scan:SetPoint("LEFT", add, "RIGHT", 4, 0)
	self.scanButton = scan

	-- Side: lists / recent
	local side = CreateFrame("Frame", nil, frame)
	side:SetPoint("TOPLEFT", 0, -60)
	side:SetPoint("BOTTOMLEFT", 0, 0)
	side:SetWidth(SIDE)
	self.sideFrame = side
	self.side = TabStrip(side, { { key = "lists", label = "Lists" }, { key = "recent", label = "Recent" }, { key = "crafting", label = "Crafting" } },
		function() Shopping:RefreshSide() end)
	self.side.tabs[1]:SetPoint("TOPLEFT", 0, 0)

	self.listButtons = CreateFrame("Frame", nil, side)
	self.listButtons:SetPoint("BOTTOMLEFT")
	self.listButtons:SetPoint("BOTTOMRIGHT")
	self.sideWidth = SIDE
	local new = Button(self.listButtons, L["New"], 50)
	new:SetScript("OnClick", function()
		Shopping:AskName(L["New list name"], UniqueName(L["Shopping list"]), function(name) Shopping:NewList(name) end)
	end)
	local rename = Button(self.listButtons, L["Rename"], 50)
	rename:SetScript("OnClick", function()
		local list = Shopping:SelectedList()
		if list then Shopping:AskName(L["Rename list"], list.name, function(name) list.name = name; Shopping:RefreshSide() end) end
	end)
	self.renameButton = rename
	local export = Button(self.listButtons, L["Export"], 50)
	export:SetScript("OnClick", function() Shopping:Export() end)
	self.exportButton = export
	local import = Button(self.listButtons, L["Import"], 50)
	import:SetScript("OnClick", function() Shopping:Import() end)
	self.listButtonRow = { new, rename, export, import }
	self:LayoutListButtons()

	local searchList = Button(side, L["Search list"], SIDE)
	searchList:SetPoint("BOTTOMLEFT", self.listButtons, "TOPLEFT", 0, 4)
	searchList:SetScript("OnClick", function()
		local list = Shopping:SelectedList()
		if list then Shopping:Search(list.terms, false) end
	end)
	Tooltip(searchList, L["Search list"], L["Searches every term of the selected list, one after the other."])
	self.searchList = searchList

	local function RowButtons(row)
		row.copy = Glyph(row, "copy", 16)
		row.copy:SetPoint("RIGHT", -24, 0)
		row.delete = Glyph(row, "x", 16)
		row.delete:SetPoint("RIGHT", -4, 0)
		row.copy:SetScript("OnClick", function()
			local item = row.item
			if not item then return end
			if item.kind == "list" then
				local terms = {}
				for i, term in ipairs(item.list.terms) do terms[i] = term end
				Shopping:NewList(L["%s copy"]:format(item.list.name), terms)
			elseif item.kind == "term" then
				Shopping.box:SetText(item.term)
				Shopping.box:SetFocus()
			elseif item.kind == "recipe" then
				local terms = RecipeTerms(item.itemID, item.recipe)
				if #terms > 0 then Shopping:NewList(item.recipe.name or L["Recipe"], terms) end
			else
				Shopping:AddTerm(item.term)
			end
		end)
		row.delete:SetScript("OnClick", function()
			local item = row.item
			if not item then return end
			if item.kind == "list" then
				-- A whole list asks first; the question names it and its size.
				local list = item.list
				local count = #list.terms
				E:ShowConfirm({ title = L["Delete list"], accept = E:GameText(DELETE, L["Delete"]), danger = true,
					text = E:Plural(count, "Delete the shopping list %s and its %d search?", "Delete the shopping list %s and its %d searches?"):format(list.name, count)
						.. " " .. L["This can't be undone."],
					onAccept = function()
						local lists = Lists()
						for index = #lists, 1, -1 do
							if lists[index] == list then table.remove(lists, index) end
						end
						Shopping.listIndex = nil
						Shopping:RefreshSide()
						if M.panel then E.UIKit.Toast(M.panel, L["Deleted the shopping list %s."]:format(list.name)) end
					end })
				return
			elseif item.kind == "term" then
				table.remove(item.list.terms, item.termIndex)
			elseif item.kind == "recipe" then
				Recipes()[item.itemID] = nil
			else
				table.remove(Recent(), item.index)
			end
			Shopping:RefreshSide()
		end)
	end
	self.sideList = CreateListView(side, {
		columns = { { key = "name", flex = true, text = function(item)
			if item.kind == "list" then
				local open = Shopping.listIndex == item.index
				local r, g, b = 1, 1, 1
				if open then r, g, b = Accent() end
				return ("%s " .. E:TextHex("secondary") .. "(%d)|r"):format(item.list.name, #item.list.terms), r, g, b
			elseif item.kind == "term" then
				return "    " .. item.term, 0.85, 0.85, 0.88
			elseif item.kind == "recipe" then
				local name = item.recipe.name or C_Item.GetItemInfo(item.itemID) or L["Item %s"]:format(item.itemID)
				if item.profit then
					local sign = item.profit >= 0 and E:TextHex("good") .. "+" or E:TextHex("bad") .. "-"
					return ("%s  %s%s|r"):format(name, sign, Money(math.abs(item.profit)))
				end
				return name .. "  " .. E:TextHex("secondary") .. "?|r"
			end
			return item.term
		end } },
		setupRow = RowButtons,
		updateRow = function(row, item)
			row.copy.tip = item.kind == "list" and L["Copy list"] or item.kind == "term" and L["Copy to the search box"]
				or item.kind == "recipe" and L["Make a shopping list of its reagents"] or L["Add to the selected list"]
			row.delete.tip = item.kind == "list" and L["Delete list"] or item.kind == "recipe" and L["Forget this recipe"] or L["Remove"]
			row.cells[1].text:SetWidth(max(10, row:GetWidth() - 52))
		end,
		isSelected = function(item) return item.kind == "list" and item.index == Shopping.listIndex end,
		onClick = function(item, mouse)
			if item.kind == "list" then
				if Shopping.listIndex == item.index and mouse == "LeftButton" then
					Shopping.listIndex = nil
				else
					Shopping.listIndex = item.index
				end
				if mouse == "RightButton" then Shopping:Search(item.list.terms, false) end
				Shopping:RefreshSide()
			elseif item.kind == "recipe" then
				local terms = RecipeTerms(item.itemID, item.recipe)
				if #terms > 0 then Shopping:Search(terms, false) end
			else
				Shopping.box:SetText(item.term)
				Shopping:Search({ item.term }, true)
			end
		end,
		onEnter = function(item, row)
			if item.kind == "recipe" then
				GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
				GameTooltip:AddLine(item.recipe.name or L["Recipe"])
				for reagent, amount in pairs(item.recipe.r or {}) do
					local price = ReagentCost(reagent)
					GameTooltip:AddDoubleLine(("%d x %s"):format(amount, C_Item.GetItemInfo(reagent) or L["Item %s"]:format(reagent)),
						price and Money(price * amount) or "?", 1, 1, 1, 1, 1, 1)
				end
				if item.cost then E.UIKit.TipPair(GameTooltip, L["Cost per item"], Money(item.cost) .. (item.complete and "" or " +?")) end
				local value = M:GetPrice(item.itemID)
				if value then E.UIKit.TipPair(GameTooltip, L["Auction price"], Money(value)) end
				E:TooltipHint(GameTooltip, { L["Click"], L["search the item and its reagents"] })
				GameTooltip:Show()
				return
			end
			if item.kind ~= "list" then return end
			GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
			GameTooltip:AddLine(item.list.name)
			E:TooltipHint(GameTooltip, { L["Click"], L["show its terms"] }, { L["Right-click"], L["search the whole list"] })
			GameTooltip:Show()
		end,
	})
	self.sideList:SetPoint("TOPLEFT", 0, -28)
	self.sideList:SetPoint("BOTTOMRIGHT", searchList, "TOPRIGHT", 0, 4)

	-- Name box overlay
	local ask = CreateFrame("Frame", nil, side)
	ask:SetPoint("TOPLEFT", self.sideList, "TOPLEFT", 0, 0)
	ask:SetPoint("TOPRIGHT", self.sideList, "TOPRIGHT", 0, 0)
	ask:SetHeight(64)
	ask:SetFrameLevel(self.sideList:GetFrameLevel() + 10)
	ask:EnableMouse(true)
	E:SetPanelTemplate(ask)
	ask.label = Text(ask, 13, "LEFT")
	ask.label:SetPoint("TOPLEFT", 8, -6)
	ask.box = Input(ask, SIDE - 16)
	ask.box:SetPoint("TOPLEFT", 8, -24)
	ask.box:SetMaxLetters(40)
	ask.box:SetScript("OnEnterPressed", function(b)
		local name = strtrim(b:GetText() or "")
		ask:Hide()
		if name ~= "" and ask.onSave then ask.onSave(name) end
	end)
	ask.box:SetScript("OnEscapePressed", function() ask:Hide() end)
	ask.hint = Text(ask, 11, "LEFT")
	ask.hint:SetPoint("TOPLEFT", ask.box, "BOTTOMLEFT", 0, -2)
	ask.hint:SetText(L["Enter saves, Esc cancels"])
	Grey(ask.hint)
	ask:Hide()
	self.ask = ask

	-- Results
	local results = CreateListView(frame, {
		header = true, itemKind = "shopping",
		columns = {
			{ key = "price", title = "Price", width = 140, justify = "RIGHT",
				text = function(e) return e.price and Money(e.price) or "" end,
				sort = function(e) return e.price or math.huge end },
			{ key = "name", title = "Name", flex = true, icon = function(e) return e.icon end,
				tint = KnownTint,
				text = function(e)
					local name = e.name or ""
					if e.shownLevel == nil then
						local level, required = ItemKeyLevel(e.itemKey, e.commodity)
						e.shownLevel, e.shownRequired = level or false, required
					end
					local level = e.shownLevel
					if level then
						local levelText = e.shownRequired and L["(req. level %d)"]:format(level) or ("(%d)"):format(level)
						name = name .. " " .. E:TextHex("secondary") .. levelText .. "|r"
					end
					if Deals.IsWatchHit(e) then name = E:TextHex("good") .. L["Target met"] .. "|r · " .. name end
					if e.own then name = name .. " " .. E:TextHex("good") .. "*|r" end
					local r, g, b = QualityColor(e.quality)
					return name, r, g, b
				end,
				sort = function(e) return (e.name or ""):lower() end },
			{ key = "available", title = "Available", width = 90, justify = "RIGHT",
				text = function(e) return e.available and Abbreviate(e.available) or "?" end,
				sort = function(e) return e.available or 0 end },
		},
		isSelected = function(entry) return entry == Deals.selected end,
		onClick = function(entry, mouse, row)
			if Deals:ClickResult(entry, mouse, row) then return end
			if mouse == "LeftButton" and IsModifiedClick("CHATLINK") then
				local link = select(2, C_Item.GetItemInfo(entry.itemKey.itemID))
				if link then E:InsertLink(link) end
				return
			end
			OpenBuy(entry)
		end,
		onEnter = function(entry, row)
			GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
			SetItemKeyTooltip(GameTooltip, entry.itemKey)
			GameTooltip:AddLine(" ")
			E:TooltipHint(GameTooltip, { L["Click"], L["open it in Blizzard's buy screen"] })
			E:TooltipHint(GameTooltip, { L["Right-click"], L["Set watch price"] })
			GameTooltip:Show()
		end,
		empty = L["Type a search term, or pick a shopping list."],
	})
	results:SetPoint("TOPLEFT", side, "TOPRIGHT", 12, 0)
	results:SetPoint("BOTTOMRIGHT", 0, 28)
	results.sortIndex = 1
	self.results = results

	local more = Button(frame, L["Load more results"], 160)
	more:SetPoint("BOTTOM", results, "BOTTOM", 0, -26)
	more:SetScript("OnClick", function() Shopping:LoadMore() end)
	more:Hide()
	self.more = more

	Deals:Create(frame)
	self.side:Select("lists")
end

-- New / Rename / Export / Import under the side list: one row while every
-- label fits whole, each button as wide as its label plus an even share of
-- the rest; two rows of two when they don't (long translations, Large text).
function Shopping:LayoutListButtons()
	local holder, row = self.listButtons, self.listButtonRow
	if not (holder and row) then return end
	local total, gap = self.sideWidth, 4
	local needs, sum = {}, 0
	for index, button in ipairs(row) do
		local label = button:GetFontString()
		-- The kit's label sits 6 px inside each edge.
		needs[index] = math.ceil(label and label:GetStringWidth() or 40) + 12
		sum = sum + needs[index]
	end
	local perRow = (sum + gap * (#row - 1) <= total) and #row or 2
	local rows = math.ceil(#row / perRow)
	local height = row[1]:GetHeight()
	for first = 1, #row, perRow do
		local last = min(first + perRow - 1, #row)
		local used = 0
		for index = first, last do used = used + needs[index] end
		local extra = max(0, total - used - gap * (last - first)) / (last - first + 1)
		local line = (first - 1) / perRow
		local x = 0
		for index = first, last do
			local button = row[index]
			local width = floor(needs[index] + extra)
			button:ClearAllPoints()
			button:SetWidth(width)
			button:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", x, (rows - 1 - line) * (height + gap))
			x = x + width + gap
		end
	end
	holder:SetHeight(rows * height + (rows - 1) * gap)
end

function Shopping:OnShow()
	self:RefreshSide()
	Deals:Refresh()
	if Deals.view.selected == "results" then self.box:SetFocus() end
end

---------------------------------------------------------------------------
-- Selling
---------------------------------------------------------------------------
local sell = { entries = {}, order = {} }

local function IsFavourite(itemID) return Store().favourites[itemID] == true end

local function ItemLocationFor(bag, slot)
	if not ItemLocation or not ItemLocation.CreateFromBagAndSlot then return nil end
	return ItemLocation:CreateFromBagAndSlot(bag, slot)
end

local function CanSell(location, info)
	if info.isBound then return false end
	if AH.IsSellItemValid then
		local ok, valid = pcall(AH.IsSellItemValid, location, false)
		if ok then return valid end
	end
	return true
end

-- Bag items that can go on the auction house, one entry per item
-- (stackables per item ID, gear per exact link), with their total count.
local function ScanBags()
	local entries, byKey = {}, {}
	local bags = E.BagCache
	for _, bag in ipairs(bags:BagIDs({ reagent = true })) do
		for slot = 1, bags:NumSlots(bag) do
			local info = bags:Info(bag, slot)
			if info and info.itemID and info.hyperlink then
				local location = ItemLocationFor(bag, slot)
				if location and CanSell(location, info) then
					local _, _, _, _, _, _, _, maxStack, _, _, _, classID = C_Item.GetItemInfo(info.hyperlink)
					local stackable = (maxStack or 1) > 1
					local key = stackable and ("i" .. info.itemID) or info.hyperlink
					local entry = byKey[key]
					if not entry then
						entry = {
							key = key, itemID = info.itemID, link = info.hyperlink, icon = info.iconFileID,
							quality = info.quality, count = 0, bag = bag, slot = slot,
							classID = classID or select(6, C_Item.GetItemInfoInstant(info.itemID)) or 15,
							name = C_Item.GetItemInfo(info.hyperlink) or "",
						}
						byKey[key] = entry
						entries[#entries + 1] = entry
					end
					entry.count = entry.count + (info.stackCount or 1)
				end
			end
		end
	end
	return entries, byKey
end

local function ClassName(classID)
	local name = Get(C_Item.GetItemClassInfo, classID) or (GetItemClassInfo and Get(GetItemClassInfo, classID))
	return name or E:GameText(MISCELLANEOUS, L["Other"])
end

function Selling:RebuildGrid()
	local entries, byKey = ScanBags()
	sell.byKey = byKey
	local groups, byClass = {}, {}
	local favourites = { title = L["Favorites"], items = {} }
	for _, entry in ipairs(entries) do
		if IsFavourite(entry.itemID) then
			favourites.items[#favourites.items + 1] = entry
		else
			local group = byClass[entry.classID]
			if not group then
				group = { title = ClassName(entry.classID), classID = entry.classID, items = {} }
				byClass[entry.classID] = group
				groups[#groups + 1] = group
			end
			group.items[#group.items + 1] = entry
		end
	end
	table.sort(groups, function(a, b) return a.classID < b.classID end)
	table.insert(groups, 1, favourites)
	local function ByQuality(a, b)
		if (a.quality or 0) ~= (b.quality or 0) then return (a.quality or 0) > (b.quality or 0) end
		return a.name < b.name
	end
	sell.order = {}
	for _, group in ipairs(groups) do
		table.sort(group.items, ByQuality)
		for _, entry in ipairs(group.items) do sell.order[#sell.order + 1] = entry end
	end
	self.groups = groups
	self:LayoutGrid()
	-- The selected item may have moved or been posted.
	if sell.entry then
		local fresh = byKey[sell.entry.key]
		if fresh then
			sell.entry.count, sell.entry.bag, sell.entry.slot = fresh.count, fresh.bag, fresh.slot
			sell.location = ItemLocationFor(fresh.bag, fresh.slot)
			self:UpdateDetails()
		else
			self:ClearItem()
		end
	end
end

function Selling:GridButton(index)
	self.buttons = self.buttons or {}
	local button = self.buttons[index]
	if button then return button end
	button = CreateFrame("Button", nil, self.gridChild)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	E:SetTemplate(button)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetPoint("TOPLEFT", E.pixel, -E.pixel)
	button.icon:SetPoint("BOTTOMRIGHT", -E.pixel, E.pixel)
	E:TrimIcon(button.icon)
	button.count = Text(button, 12, "RIGHT")
	button.count:SetPoint("BOTTOMRIGHT", -2, 2)
	button.selected = AccentTexture(button:CreateTexture(nil, "OVERLAY"), E.tokens.pressed)
	button.selected:SetAllPoints(button.icon)
	local hover = button:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints(button.icon)
	hover:SetColorTexture(1, 1, 1, E.tokens.hover.hud)
	button:SetScript("OnClick", function(b, mouse)
		local entry = b.entry
		if not entry then return end
		if mouse == "RightButton" then
			local favs = Store().favourites
			favs[entry.itemID] = not favs[entry.itemID] or nil
			Selling:RebuildGrid()
		elseif IsModifiedClick("CHATLINK") then
			E:InsertLink(entry.link)
		else
			Selling:SelectEntry(entry)
		end
	end)
	button:SetScript("OnEnter", function(b)
		if not b.entry then return end
		GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
		GameTooltip:SetBagItem(b.entry.bag, b.entry.slot)
		GameTooltip:AddLine(" ")
		E:TooltipHint(GameTooltip, { L["Right-click"], IsFavourite(b.entry.itemID) and L["remove from Favorites"] or L["add to Favorites"] })
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	self.buttons[index] = button
	return button
end

function Selling:GroupHeader(index)
	self.headers = self.headers or {}
	local header = self.headers[index]
	if header then return header end
	header = CreateFrame("Frame", nil, self.gridChild)
	header:SetHeight(20)
	header.bg = header:CreateTexture(nil, "BACKGROUND")
	header.bg:SetAllPoints()
	Themed(function()
		local r, g, b = Accent()
		header.bg:SetColorTexture(r * 0.25, g * 0.25, b * 0.25, M.db.headerAccent and 0.6 or 0.25)
	end)
	header.text = Text(header, 13, "LEFT")
	header.text:SetPoint("LEFT", 4, 0)
	self.headers[index] = header
	return header
end

function M.RefreshSellingGrid()
	if Selling.grid and Selling.grid:IsVisible() then Selling:LayoutGrid() end
end

function Selling:LayoutGrid()
	if not self.groups then return end
	local width = self.grid:GetWidth() - 8
	if width < 40 then return end
	local size = M.db.iconSize
	local gap = 4
	local columns = max(1, floor((width + gap) / (size + gap)))
	local y, buttonIndex, headerIndex = 0, 0, 0
	for _, group in ipairs(self.groups) do
		headerIndex = headerIndex + 1
		local header = self:GroupHeader(headerIndex)
		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", 0, -y)
		header:SetWidth(width)
		header.text:SetText(("%s " .. E:TextHex("secondary") .. "(%d)|r"):format(group.title, #group.items))
		header:Show()
		y = y + 22
		for i, entry in ipairs(group.items) do
			buttonIndex = buttonIndex + 1
			local button = self:GridButton(buttonIndex)
			local column = (i - 1) % columns
			local row = floor((i - 1) / columns)
			button:SetSize(size, size)
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", column * (size + gap), -(y + row * (size + gap)))
			button.entry = entry
			button.icon:SetTexture(entry.icon)
			button.count:SetText(entry.count > 1 and entry.count or "")
			local r, g, b = 0, 0, 0
			if entry.quality and entry.quality >= 2 then r, g, b = QualityColor(entry.quality) end
			button:SetBackdropBorderColor(r, g, b, 1)
			button.selected:SetShown(sell.entry ~= nil and sell.entry.key == entry.key)
			if next(M.itemRowHooks) then M.RunItemRowHooks(button, M.ItemOfEntry(entry), "selling") end
			button:Show()
		end
		local rows = math.ceil(#group.items / columns)
		y = y + rows * (size + gap) + 4
	end
	for i = buttonIndex + 1, #(self.buttons or {}) do self.buttons[i]:Hide(); self.buttons[i].entry = nil end
	for i = headerIndex + 1, #(self.headers or {}) do self.headers[i]:Hide() end
	self.gridChild:SetSize(width, max(y, 1))
	local range = max(0, y - self.grid:GetHeight())
	self.gridBar:SetMinMaxValues(0, range)
	self.gridBar:SetShown(range > 0)
	if self.grid:GetVerticalScroll() > range then self.grid:SetVerticalScroll(range) end
end

-- Unit price after the undercut, never below the vendor price.
local function Undercut(price, itemID)
	local db = M.db
	local value
	if db.undercutMode == "fixed" then
		value = price - (db.undercutFixed or 0)
	else
		value = floor(price * (100 - (db.undercutPercent or 0)) / 100)
	end
	local floorPrice = max(1, VendorPrice(itemID))
	return max(value, floorPrice)
end

function Selling:SelectLocation(location)
	if not location or not location.GetBagAndSlot then return end
	local bag, slot = location:GetBagAndSlot()
	if not bag then return end
	self:RebuildGrid()
	local info = C_Container.GetContainerItemInfo(bag, slot)
	if not info then return end
	for _, entry in ipairs(sell.order) do
		if entry.key == "i" .. info.itemID or entry.key == info.hyperlink then
			return self:SelectEntry(entry)
		end
	end
end

-- No item in the sell slot: nothing of the last item stays on screen (its
-- quantity, price, deposit, total and listing line), and a price check
-- still on its way for it is dropped when it answers. Remembered prices
-- stay saved.
function Selling:ClearItem()
	sell.entry, sell.location, sell.itemKey, sell.results = nil, nil, nil, nil
	sell.request = (sell.request or 0) + 1
	self.quantity:SetText("")
	self.price:Clear()
	M:ClearStatus("selling")
	self:UpdateDetails()
	self:LayoutGrid()
	self:RefreshRight()
end

function Selling:SelectEntry(entry)
	local location = ItemLocationFor(entry.bag, entry.slot)
	if not location or not C_Item.DoesItemExist(location) then
		return self:RebuildGrid()
	end
	sell.entry, sell.location, sell.results = entry, location, nil
	sell.request = (sell.request or 0) + 1
	local request = sell.request
	sell.dbKey = DBKeyFromLink(entry.link, entry.itemID)
	sell.itemKey = Get(AH.GetItemKeyFromItem, location) or (AH.MakeItemKey and AH.MakeItemKey(entry.itemID)) or { itemID = entry.itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
	local status = Get(AH.GetItemCommodityStatus, location)
	local enum = Enum.ItemCommodityStatus
	if enum and status == enum.Commodity then
		sell.commodity = true
	elseif enum and status == enum.Item then
		sell.commodity = false
	else
		sell.commodity = entry.key:sub(1, 1) == "i"
	end
	-- Starting values until the price check answers.
	self.quantity:SetNumber(self:PostLimit())
	local rememberedPrices = M.db.rememberPrice and PostedDB()
	local start = (rememberedPrices and rememberedPrices[sell.dbKey]) or M:GetPrice(sell.dbKey)
	self.price:SetValue(start or 0)
	self:UpdateDetails()
	self:LayoutGrid()
	self:RefreshRight()
	-- The price check: the click on the item is the player's request.
	M:SetStatus(L["Checking prices..."], "selling")
	M:SearchItem(sell.itemKey, sell.commodity, function(list)
		-- An answer for an item that left the slot (cleared, posted or
		-- another item picked since) changes nothing.
		if sell.request ~= request or sell.entry ~= entry then return end
		-- The price line shows only on the Selling page.
		local function Status(text)
			if M.current == "Selling" then M:SetStatus(text, "selling") end
		end
		if not list then
			Status(L["Price check failed. Click the item to try again."])
			return
		end
		sell.results = list
		local lowest = list[1]
		if lowest then
			self.price:SetValue(lowest.own and lowest.price or Undercut(lowest.price, entry.itemID))
			Status(L["%d listings. Lowest %s."]:format(#list, Money(lowest.price)))
		else
			local posted = M.db.rememberPrice and PostedDB()
			local suggestion = posted and posted[sell.dbKey]
			-- A new suggestion should only replace the price this search supplied.
			if not suggestion and self.price:GetValue() == (start or 0) then
				local _, record = M:GetPrice(sell.dbKey)
				local history = PriceHistory(record)
				suggestion = history and history.usual
			end
			if suggestion then self.price:SetValue(suggestion) end
			Status(L["Nobody sells this item right now."])
		end
		self:UpdateDetails()
		self:RefreshRight()
	end)
end

function Selling:PostLimit()
	if not sell.entry then return 0 end
	local count = sell.location and Get(AH.GetAvailablePostCount, sell.location)
	return count or sell.entry.count or 1
end

function Selling:Duration()
	return M.selectedDuration or M.db.duration or 2
end

function Selling:Deposit(quantity)
	if not sell.location or quantity < 1 then return 0 end
	local deposit
	if sell.commodity then
		deposit = Get(AH.CalculateCommodityDeposit, sell.entry.itemID, self:Duration(), quantity)
	else
		deposit = Get(AH.CalculateItemDeposit, sell.location, self:Duration(), quantity)
		-- Crafting Profit learns the deposit's share of the vendor price.
		if deposit and sell.entry then
			M:LearnDeposit(sell.entry.itemID, self:Duration(), quantity, deposit, sell.entry.link)
		end
	end
	return deposit or 0
end

function Selling:UpdateDetails()
	local entry = sell.entry
	if entry then
		self.slot.icon:SetTexture(entry.icon)
		local r, g, b = QualityColor(entry.quality)
		self.slot:SetBackdropBorderColor(r, g, b, 1)
		self.name:SetText(entry.name)
		self.name:SetTextColor(r, g, b)
	else
		self.slot.icon:SetTexture(nil)
		self.slot:SetBackdropBorderColor(unpack(E.media.borderColor))
		self.name:SetText(L["Pick an item from your bags"])
		Grey(self.name)
	end
	local quantity = self.quantity:GetNumber() or 0
	local price = self.price:GetValue()
	local cut = M.HouseCut()
	local receive = cut and math.floor(price * (1 - cut))
	if entry then
		self.deposit:SetText(L["Deposit: %s"]:format(Money(self:Deposit(quantity))))
		local total = Money(price * quantity)
		self.total:SetText(receive and L["Total: %s, you receive %s"]:format(total, Money(receive * quantity))
			or L["Total: %s"]:format(total))
	else
		-- Nothing to sell: no deposit or total to show.
		self.deposit:SetText("")
		self.total:SetText("")
	end
	local vendor = entry and VendorPrice(entry.itemID) or 0
	local vendorWarning = entry and price > 0 and receive and receive < vendor and L["Below the vendor price"]
	local usualWarning = entry and Deals:Warning(DBKeyFromLink(entry.link, entry.itemID), price)
	self.warning:SetText(vendorWarning and E:TextHex("bad") .. vendorWarning .. "|r" or "")
	self.usualWarning:SetText(usualWarning or "")
	for index, button in ipairs(self.durations) do
		local on = index == self:Duration()
		button.on = on
		local text = button:GetFontString()
		if on then text:SetTextColor(E:TokenColor("accent")) else Grey(text) end
		if button.mark then button.mark:SetShown(on) end
	end
	local ready = entry ~= nil and quantity > 0 and price > 0 and AHReady()
	self.post:SetEnabled(ready)
	self.skip:SetEnabled(#sell.order > 0)
	self.maxButton:SetEnabled(entry ~= nil)
end

-- Your last price and the posting history (Quick Sell and the Sniper).
local function RememberPost(market, key, price, quantity)
	if not market or market ~= RealmKey() then return end
	PostedDB(market)[key] = price
	local history = PostHistory(market)
	table.insert(history, 1, { i = key, p = price, q = quantity, t = time() })
	while #history > POST_HISTORY_MAX do table.remove(history) end
end

-- One post per click.
function Selling:Post()
	local entry, location = sell.entry, sell.location
	if not entry or not location or not C_Item.DoesItemExist(location) then
		M:SetStatus(L["The item moved. Pick it again."])
		return self:RebuildGrid()
	end
	local quantity = min(self.quantity:GetNumber() or 0, self:PostLimit())
	local price = self.price:GetValue()
	if quantity < 1 or price < 1 then return end
	if not AHReady() then
		M:SetStatus(L["The auction house is busy. Click Post again in a moment."])
		return
	end
	local duration = self:Duration()
	local market = RealmKey()
	local ok, result
	if sell.commodity then
		ok, result = pcall(AH.PostCommodity, location, duration, quantity, price)
		-- Lets Blizzard's own confirmation dialog finish a post the game wants confirmed.
		local frame = AuctionHouseFrame and AuctionHouseFrame.CommoditiesSellFrame
		if ok and result and frame and frame.CachePendingPost then Call(frame.CachePendingPost, frame, location, duration, quantity, price) end
	else
		ok, result = pcall(AH.PostItem, location, duration, quantity, nil, price)
		local frame = AuctionHouseFrame and AuctionHouseFrame.ItemSellFrame
		if ok and result and frame and frame.CachePendingPost then Call(frame.CachePendingPost, frame, location, duration, quantity, nil, price) end
	end
	if not ok then
		M:SetStatus(L["Posting failed."])
		E:Debug("Auction post:", result)
		return
	end
	RememberPost(market, sell.dbKey, price, quantity)
	-- Posted in the house an AH Comparison purchase was for: it leaves that list.
	Compare:OnPosted(market, sell.dbKey, quantity)
	self.post:Disable()
	self:ClearItem()
	M:SetStatus(L["Posted %d x %s at %s each."]:format(quantity, entry.name, Money(price)))
end

-- Skip: the next item in the grid (selecting it checks its price, as a click does).
function Selling:Skip()
	if #sell.order == 0 then return end
	local nextIndex = 1
	if sell.entry then
		for index, entry in ipairs(sell.order) do
			if entry.key == sell.entry.key then nextIndex = index % #sell.order + 1; break end
		end
	end
	self:SelectEntry(sell.order[nextIndex])
end

function Selling:RefreshRight()
	local mode = self.right.selected
	local items = {}
	local key = sell.dbKey
	if not sell.entry then
		self.priceList:SetEmptyText(L["Pick an item to see its prices."])
	elseif mode == "current" then
		for _, entry in ipairs(sell.results or {}) do items[#items + 1] = entry end
		self.priceList:SetEmptyText(sell.results and L["No listings."] or L["Checking prices..."])
	elseif mode == "history" then
		local _, record = M:GetPrice(key)
		for day, price in pairs(record and record.d or {}) do items[#items + 1] = { day = day, price = price } end
		self.historyList:SetEmptyText(L["No saved prices yet. Search or scan to collect them."])
	else
		for _, entry in ipairs(PostHistory() or {}) do
			if entry.i == key then items[#items + 1] = { time = entry.t, price = entry.p, quantity = entry.q } end
		end
		self.yoursList:SetEmptyText(L["You haven't posted this item with EldoUI yet."])
	end
	self.priceList:SetShown(mode == "current")
	self.historyList:SetShown(mode == "history")
	self.yoursList:SetShown(mode == "yours")
	local view = mode == "current" and self.priceList or mode == "history" and self.historyList or self.yoursList
	view:SetItems(sell.entry and items or {})
end

function Deals.MoneyInput(parent, onChange)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(196, 22)
	local boxes = {}
	local coins = { "Interface\\MoneyFrame\\UI-GoldIcon", "Interface\\MoneyFrame\\UI-SilverIcon", "Interface\\MoneyFrame\\UI-CopperIcon" }
	local widths = { 80, 38, 38 }
	local previous
	for index = 1, 3 do
		local box = Input(holder, widths[index], true)
		box:SetMaxLetters(index == 1 and 7 or 2)
		box:SetJustifyH("RIGHT")
		box:SetTextInsets(4, 16, 0, 0)
		if previous then box:SetPoint("LEFT", previous, "RIGHT", 4, 0) else box:SetPoint("LEFT") end
		local coin = box:CreateTexture(nil, "OVERLAY")
		coin:SetSize(12, 12)
		coin:SetPoint("RIGHT", -3, 0)
		coin:SetTexture(coins[index])
		box:HookScript("OnTextChanged", function(_, user) if user then onChange() end end)
		boxes[index] = box
		previous = box
	end
	Kit.TabOrder(boxes[1], boxes[2], boxes[3])
	function holder:GetValue()
		return (boxes[1]:GetNumber() or 0) * 10000 + (boxes[2]:GetNumber() or 0) * 100 + (boxes[3]:GetNumber() or 0)
	end
	function holder:SetValue(copper)
		copper = floor(copper or 0)
		boxes[1]:SetText(floor(copper / 10000))
		boxes[2]:SetText(floor(copper / 100) % 100)
		boxes[3]:SetText(copper % 100)
	end
	-- Empty boxes: no price at all (reads as 0).
	function holder:Clear()
		for _, box in ipairs(boxes) do box:SetText("") end
	end
	holder.boxes = boxes
	return holder
end

-- Columns of the current prices on the Quick Sell tab. Where the game shows
-- required levels, every row of one item shares it, so there is no level
-- column (the same as Blizzard's own sell list).
function M.PriceColumns()
	local columns = {
		{ title = "Unit price", width = 150, justify = "RIGHT", text = function(e) return Money(e.price) end, sort = function(e) return e.price end },
		{ title = "Available", width = 90, justify = "RIGHT", text = function(e) return Abbreviate(e.quantity) end, sort = function(e) return e.quantity end },
	}
	if not UsesRequiredLevel() then
		columns[#columns + 1] = { title = "Item level", width = 80, justify = "RIGHT", text = function(e) return e.itemLevel and e.itemLevel > 0 and e.itemLevel or "" end, sort = function(e) return e.itemLevel or 0 end }
	end
	columns[#columns + 1] = { title = "Yours", flex = true, justify = "CENTER", text = function(e) if e.own then return E:GameText(YES, L["Yes"]), 0.4, 0.87, 0.4 end return "" end }
	return columns
end

function Selling:Create(frame)
	local TOP = 132
	-- Sell slot and name
	local slot = CreateFrame("Button", nil, frame)
	slot:SetSize(48, 48)
	slot:SetPoint("TOPLEFT", 2, -8)
	E:SetTemplate(slot)
	slot.icon = slot:CreateTexture(nil, "ARTWORK")
	slot.icon:SetPoint("TOPLEFT", E.pixel, -E.pixel)
	slot.icon:SetPoint("BOTTOMRIGHT", -E.pixel, E.pixel)
	E:TrimIcon(slot.icon)
	slot:SetScript("OnEnter", function(b)
		if not sell.entry then return end
		GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
		GameTooltip:SetBagItem(sell.entry.bag, sell.entry.slot)
		GameTooltip:Show()
	end)
	slot:SetScript("OnLeave", GameTooltip_Hide)
	slot:SetScript("OnClick", function() Selling:ClearItem() end)
	self.slot = slot
	self.name = Text(frame, 16, "LEFT", true)
	self.name:SetPoint("BOTTOMLEFT", slot, "TOPRIGHT", 8, -20)
	self.name:SetWidth(260)

	local onChange = function() Selling:UpdateDetails() end
	local qLabel = Text(frame, 13, "RIGHT")
	qLabel:SetPoint("TOPLEFT", slot, "BOTTOMLEFT", 0, -10)
	qLabel:SetText(L["Quantity"])
	self.quantity = Input(frame, 60, true)
	self.quantity:SetPoint("LEFT", qLabel, "RIGHT", 8, 0)
	self.quantity:SetScript("OnTextChanged", function(_, user) if user then onChange() end end)
	self.maxButton = Button(frame, L["Max"], 44)
	self.maxButton:SetPoint("LEFT", self.quantity, "RIGHT", 4, 0)
	self.maxButton:SetScript("OnClick", function()
		Selling.quantity:SetNumber(Selling:PostLimit())
		onChange()
	end)
	local pLabel = Text(frame, 13, "RIGHT")
	pLabel:SetPoint("LEFT", self.maxButton, "RIGHT", 12, 0)
	pLabel:SetText(L["Unit price"])
	self.price = Deals.MoneyInput(frame, onChange)
	self.price:SetPoint("LEFT", pLabel, "RIGHT", 8, 0)
	self.warning = Text(frame, 11, "LEFT")
	self.warning:SetPoint("TOPLEFT", self.price, "BOTTOMLEFT", 0, -3)
	self.usualWarning = Text(frame, 11, "LEFT")
	self.usualWarning:SetPoint("TOPLEFT", self.warning, "BOTTOMLEFT", 0, -2)
	self.usualWarning:SetTextColor(E:TokenColor("warn"))

	-- Duration
	local dLabel = Text(frame, 13, "LEFT")
	dLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 340, -8)
	dLabel:SetText(L["Duration"])
	self.durations = {}
	for index, hours in ipairs(DURATION_HOURS) do
		local button = Button(frame, L["%dh"]:format(hours), 44)
		if index == 1 then button:SetPoint("LEFT", dLabel, "RIGHT", 8, 0) else button:SetPoint("LEFT", self.durations[index - 1], "RIGHT", 4, 0) end
		button.mark = AccentTexture(button:CreateTexture(nil, "OVERLAY"))
		button.mark:SetPoint("BOTTOMLEFT", E.pixel, E.pixel)
		button.mark:SetPoint("BOTTOMRIGHT", -E.pixel, E.pixel)
		button.mark:SetHeight(E.pixel * 2)
		button:SetScript("OnClick", function()
			M.selectedDuration = index
			onChange()
		end)
		self.durations[index] = button
	end

	-- Deposit / total and the Post / Skip buttons on the right.
	self.deposit = Text(frame, 13, "RIGHT")
	self.deposit:SetPoint("TOPRIGHT", 0, -8)
	self.total = Text(frame, 13, "RIGHT")
	self.total:SetPoint("TOPRIGHT", self.deposit, "BOTTOMRIGHT", 0, -6)
	self.skip = Button(frame, L["Skip"], 72, true)
	self.skip:SetPoint("TOPRIGHT", 0, -56)
	self.skip:SetScript("OnClick", function() Selling:Skip() end)
	Tooltip(self.skip, L["Skip"], L["Selects the next item and checks its price."])
	self.post = Button(frame, L["Post"], 140, true, "primary")
	self.post:SetPoint("RIGHT", self.skip, "LEFT", -8, 0)
	self.post:SetScript("OnClick", function() Selling:Post() end)
	Tooltip(self.post, L["Post"], L["Puts this item on the auction house. One click, one post."])

	-- Bag grid on the left
	local grid = CreateFrame("ScrollFrame", nil, frame)
	grid:SetPoint("TOPLEFT", 0, -TOP)
	grid:SetPoint("BOTTOMLEFT", 0, 0)
	grid:SetWidth(258)
	grid:EnableMouseWheel(true)
	self.grid = grid
	self.gridChild = CreateFrame("Frame", nil, grid)
	self.gridChild:SetSize(250, 1)
	grid:SetScrollChild(self.gridChild)
	local bar = ScrollBar(frame, function(value) grid:SetVerticalScroll(value) end)
	bar:SetPoint("TOPLEFT", grid, "TOPRIGHT", 1, 0)
	bar:SetPoint("BOTTOMLEFT", grid, "BOTTOMRIGHT", 1, 0)
	grid:SetScript("OnMouseWheel", function(_, delta)
		local low, high = bar:GetMinMaxValues()
		bar:SetValue(min(high, max(low, bar:GetValue() - delta * (M.db.iconSize + 4))))
	end)
	grid:SetScript("OnSizeChanged", function() Selling:LayoutGrid() end)
	self.gridBar = bar

	-- Prices on the right
	local right = CreateFrame("Frame", nil, frame)
	right:SetPoint("TOPLEFT", grid, "TOPRIGHT", 12, 0)
	right:SetPoint("BOTTOMRIGHT")
	self.right = TabStrip(right, { { key = "current", label = "Current prices" }, { key = "history", label = "Price history" }, { key = "yours", label = "Your history" } },
		function() Selling:RefreshRight() end)
	self.right.tabs[1]:SetPoint("BOTTOMLEFT", 0, 0)

	-- The lists end above the tabs, which grow with Large text.
	local views = {}
	local function Place(view) view:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, Kit.TabHeight() + 4) end
	E:RegisterThemed(right, function()
		for _, view in ipairs(views) do Place(view) end
	end)
	local function Area(view)
		view:SetPoint("TOPLEFT", right, "TOPLEFT", 0, 0)
		Place(view)
		views[#views + 1] = view
		return view
	end
	self.priceList = Area(CreateListView(right, {
		header = true, itemKind = "selling",
		columns = M.PriceColumns(),
		onClick = function(e)
			if not sell.entry then return end
			Selling.price:SetValue(e.own and e.price or Undercut(e.price, sell.entry.itemID))
			Selling:UpdateDetails()
		end,
		onEnter = function(_, row)
			E.UIKit.AnchorTooltip(row)
			E.UIKit.TooltipHint(GameTooltip, { L["Click"], L["use this price (minus your undercut)"] })
			GameTooltip:Show()
		end,
	}))
	self.priceList.sortIndex = 1
	self.historyList = Area(CreateListView(right, {
		header = true, itemKind = "selling",
		columns = {
			{ title = "Day", flex = true, text = function(e) return E:WeekdayName(date("*t", e.day * 86400).wday, true) .. " " .. E:ShortDay(e.day * 86400) end, sort = function(e) return -e.day end },
			{ title = "Lowest price", width = 160, justify = "RIGHT", text = function(e) return Money(e.price) end, sort = function(e) return e.price end },
		},
	}))
	self.historyList.sortIndex = 1
	self.yoursList = Area(CreateListView(right, {
		header = true, itemKind = "selling",
		columns = {
			{ title = "Posted", flex = true, text = function(e) return E:ShortDate(e.time) end, sort = function(e) return -e.time end },
			{ title = "Quantity", width = 80, justify = "RIGHT", text = function(e) return e.quantity end, sort = function(e) return e.quantity end },
			{ title = "Unit price", width = 150, justify = "RIGHT", text = function(e) return Money(e.price) end, sort = function(e) return e.price end },
		},
	}))
	self.yoursList.sortIndex = 1
	self.right:Select("current", true)
	self:UpdateDetails()
end

function Selling:OnShow()
	self:RebuildGrid()
	self:UpdateDetails()
	self:RefreshRight()
end

---------------------------------------------------------------------------
-- Canceling
---------------------------------------------------------------------------
local owned = { list = {} }

local function IsSold(info)
	local enum = Enum.AuctionStatus
	return enum and info.status == enum.Sold
end

-- Per-character listed counts for other modules (Bags tooltip).
local function SaveCounts(list)
	local chars = Store().chars
	local entry = chars[E.charKey] or {}
	chars[E.charKey] = entry
	entry.counts = {}
	for _, auction in ipairs(list) do
		if not auction.sold then
			local id = auction.itemKey.itemID
			entry.counts[id] = (entry.counts[id] or 0) + (auction.quantity or 1)
		end
	end
	entry.updated = time()
end

function Cancelling:Update()
	local list = {}
	local count = Get(AH.GetNumOwnedAuctions) or 0
	for index = 1, count do
		local info = Get(AH.GetOwnedAuctionInfo, index)
		if info and info.itemKey then
			local entry = {
				auctionID = info.auctionID, itemKey = info.itemKey, link = info.itemLink,
				quantity = info.quantity or 1, price = info.buyoutAmount, bid = info.bidAmount,
				timeLeft = info.timeLeftSeconds, sold = IsSold(info), key = DBKeyFromItemKey(info.itemKey),
			}
			ResolveEntry(entry)
			list[#list + 1] = entry
		end
	end
	owned.list = list
	SaveCounts(list)
	self:Refresh()
end

-- Undercut: a lower price from someone else in your last scan.
local function Undercutted(entry)
	if entry.sold or not entry.price then return false end
	local lowest = M.OtherLowest(entry.key)
	if not lowest then
		local last = M:GetPrice(entry.key)
		lowest = last
	end
	return lowest ~= nil and lowest < entry.price
end

function Cancelling:Refresh()
	if not self.list then return end
	self.list:SetItems(owned.list)
	self.list:SetEmptyText(owned.queried and L["You have no auctions."] or L["Click Refresh to load your auctions."])
end

-- One query of your auctions per click. A query that still waits for the
-- throttle stands for a second click too (a refresh asks once).
function Cancelling:Query()
	owned.queried = true
	local visit = M.Visit()
	if owned.queryWaiting == visit then return end
	owned.queryWaiting = visit
	WhenReady(function()
		owned.queryWaiting = nil
		if M.Visit() ~= visit then return end
		if Call(AH.QueryOwnedAuctions, PriceSorts()) or Call(AH.QueryOwnedAuctions, {}) then
			M:SetStatus(L["Loading your auctions..."])
		end
	end)
end

-- One click scans the price of each item you have listed, one at a time.
function Cancelling:ScanPrices()
	local seen, todo = {}, {}
	for _, entry in ipairs(owned.list) do
		if not entry.sold and not seen[entry.key] then
			seen[entry.key] = true
			todo[#todo + 1] = entry
		end
	end
	if #todo == 0 then return end
	self.scanButton:Disable()
	local index = 0
	local function NextItem()
		index = index + 1
		local entry = todo[index]
		if not entry or not M.current then
			Cancelling.scanButton:Enable()
			M:SetStatus(L["Price scan finished."])
			Cancelling:Refresh()
			return
		end
		M:SetStatus(L["Scanning %d / %d: %s"]:format(index, #todo, entry.name or "?"))
		local commodity = entry.commodity
		if commodity == nil then commodity = (select(8, C_Item.GetItemInfo(entry.itemKey.itemID)) or 1) > 1 end
		M:SearchItem(entry.itemKey, commodity, function()
			Cancelling:Refresh()
			NextItem()
		end)
	end
	NextItem()
end

function Cancelling:Create(frame)
	local refresh = Button(frame, L["Refresh"], 100)
	refresh:SetPoint("TOPLEFT", 0, -2)
	refresh:SetScript("OnClick", function() Cancelling:Query() end)
	local scan = Button(frame, L["Scan prices"], 110)
	scan:SetPoint("LEFT", refresh, "RIGHT", 4, 0)
	scan:SetScript("OnClick", function(_, mouse) if not E:IsOptionsLinkClick(scan, mouse) then Cancelling:ScanPrices() end end)
	Tooltip(scan, L["Scan prices"], L["Checks the current price of each item you have listed, so undercut auctions are marked."])
	E:BindOptionsLink(scan, { page = "module:Auction" })
	self.scanButton = scan
	local legend = Text(frame, 12, "LEFT")
	legend:SetPoint("LEFT", scan, "RIGHT", 12, 0)
	legend:SetText(L["%s = someone listed it cheaper in your last scan."]:format(E:TextHex("bad") .. L["Undercut"] .. "|r"))
	Grey(legend)

	self.list = CreateListView(frame, {
		header = true, itemKind = "cancelling",
		columns = {
			{ title = "Item", flex = true, icon = function(e) return e.icon end,
				text = function(e) local r, g, b = QualityColor(e.quality); return e.name or "", r, g, b end,
				sort = function(e) return (e.name or ""):lower() end },
			{ title = "Qty", width = 50, justify = "RIGHT", text = function(e) return e.quantity end, sort = function(e) return e.quantity end },
			{ title = "Unit price", width = 140, justify = "RIGHT", text = function(e) return e.price and Money(e.price) or (e.bid and Money(e.bid) or "") end,
				sort = function(e) return e.price or 0 end },
			{ title = "Time left", width = 70, justify = "RIGHT", text = function(e) return e.sold and "" or TimeLeft(e.timeLeft) end,
				sort = function(e) return e.timeLeft or 0 end },
			{ title = "Status", width = 90, justify = "CENTER", text = function(e)
				if e.sold then return L["Sold"], 0.4, 0.87, 0.4 end
				if Undercutted(e) then return L["Undercut"], 1, 0.4, 0.33 end
				return "", 1, 1, 1
			end, sort = function(e) return e.sold and 2 or (Undercutted(e) and 0 or 1) end },
			{ title = "", width = 80 },
		},
		setupRow = function(row)
			row.cancel = Button(row, L["Cancel"], 70)
			row.cancel:SetScript("OnClick", function(b)
				local entry = row.item
				if not entry or entry.sold or not entry.auctionID then return end
				-- One cancel per click.
				local ok = Call(AH.CancelAuction, entry.auctionID)
				if ok then
					entry.cancelled = true
					b:Disable()
					M:SetStatus(L["Canceled %s."]:format(entry.name or L["auction"]))
				end
			end)
			row.cancel:HookScript("OnEnter", function(b)
				local entry = row.item
				if not entry or not entry.auctionID then return end
				GameTooltip:SetOwner(b, "ANCHOR_LEFT")
				GameTooltip:AddLine(L["Cancel this auction"])
				local cost = Get(AH.GetCancelCost, entry.auctionID)
				if cost and cost > 0 then GameTooltip:AddLine(L["Cost: %s"]:format(Money(cost)), unpack(Kit.TEXT)) end
				GameTooltip:Show()
			end)
			row.cancel:HookScript("OnLeave", GameTooltip_Hide)
		end,
		layoutRow = function(row, columns)
			local c = columns[#columns]
			row.cancel:ClearAllPoints()
			row.cancel:SetPoint("LEFT", row, "LEFT", c.x + 4, 0)
			row.cancel:SetHeight(max(16, M.db.rowHeight - 4))
		end,
		updateRow = function(row, entry)
			local can = not entry.sold and not entry.cancelled and entry.auctionID ~= nil
			if can and AH.CanCancelAuction then can = Get(AH.CanCancelAuction, entry.auctionID) ~= false end
			row.cancel:SetShown(not entry.sold)
			row.cancel:SetEnabled(can or false)
		end,
		onEnter = function(entry, row)
			GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
			if entry.link then GameTooltip:SetHyperlink(entry.link) else GameTooltip:SetItemByID(entry.itemKey.itemID) end
			local lowest = M.OtherLowest(entry.key) or M:GetPrice(entry.key)
			if lowest then
				GameTooltip:AddLine(" ")
				GameTooltip:AddDoubleLine(L["Lowest seen"], Money(lowest), 0.6, 0.8, 1, 1, 1, 1)
			end
			GameTooltip:Show()
		end,
	})
	self.list:SetPoint("TOPLEFT", 0, -28)
	self.list:SetPoint("BOTTOMRIGHT")
	self.list.sortIndex = 1
end

function Cancelling:OnShow()
	self:Refresh()
	-- Opening the tab is the player's click; load the list once per visit.
	if not owned.loadedThisVisit then
		owned.loadedThisVisit = true
		self:Query()
	end
end

---------------------------------------------------------------------------
-- Sniper: watched items with a price limit, searched one after another
-- while the player runs it, the listings under the limit as hits to buy,
-- and bought items offered to post again.
--   * Searching by itself is all the Sniper adds to the rules at the top:
--     only after the player's Start click, only while the auction window
--     of that visit is open (it stops when the window closes), one search
--     at a time, at most one every snipeInterval seconds, only when the
--     game's throttle is ready and no search of the player's own waits.
--   * One key (Key Bindings: "Sniper: confirm, buy or scan") and the large
--     button run Sniper:Press, one action per press, in this order: confirm
--     a commodity whose price was checked; else buy the best hit; else
--     search the next item, when the throttle allows. A row's Buy button
--     runs Sniper:Step for its hit, and Post posts one bought item. No timer
--     or event buys, confirms or posts. A timer or event only cancels.
--   * A new or changed hit can only be bought after a short lock
--     (snipeLock, 0.5 s to start), so a press meant as a search never buys
--     what turned up a moment before; a press in the lock does nothing.
--   * Hits come from the watched items with Snipe on and from buy lists
--     other parts of EldoUI hand in (M:SetBuyList: item, units, highest
--     unit price). Both go through the same press, lock and price check.
--   * A commodity is two presses: the first asks the auction house for a
--     price (StartCommoditiesPurchase); the second confirms it
--     (ConfirmCommoditiesPurchase), and only when the price the auction
--     house sent (COMMODITY_PRICE_UPDATED) is not above what the search
--     showed, the limit and the budgets. Otherwise the purchase is
--     canceled at once. An item is one press: PlaceBid with its buyout,
--     which never costs more than the search showed.
--   * Nothing is bought above the item's limit, its most units, its most
--     gold or the session's gold (Budget, checked at every step).
---------------------------------------------------------------------------
do -- the Sniper's own locals end with its page
	-- Sniper core: begin
	local SNIPE_MIN_INTERVAL = 2      -- seconds; the game allows 100 searches a minute
	local SNIPE_TIMEOUT = 10          -- seconds a price quote may take to answer
	local SNIPE_BUY_WAIT = 30         -- seconds a purchase may take to answer
	local SNIPE_LATE = 120            -- seconds a purchase that ran out still takes its late answer
	local SNIPE_QUOTE_WAIT = 60       -- seconds a checked price waits for its confirming press
	local SNIPE_PET = 82800           -- the item ID of every caged battle pet
	local SNIPE_LOCK_MAX = 5          -- seconds; the longest key lock for new hits
	local SNIPE_QUIET = 3             -- seconds after a quote ended (canceled, ran out, another one started) before the next
	-- AUCTION_HOUSE_SHOW_ERROR codes about a bid: only these end an item
	-- purchase on its way as failed (SnipeBidError). Looked up by name in
	-- the game's Enum.AuctionHouseError; the numbers (Blizzard's, live) only
	-- when this client has no such enum. A name the enum lacks is no bid
	-- error here: the purchase then waits for its answer or its time.
	local SNIPE_BID_ERRORS = { NotEnoughMoney = 0, HigherBid = 1, BidIncrement = 2, BidOwn = 3, ItemNotFound = 4,
		RestrictedAccountTrial = 5, HasRestriction = 6, MinBid = 11, DoubleBid = 23, ItemNotAvailable = 25, SelfFound = 27 }
	local function SnipeBidError(code)
		code = tonumber(E.Plain(code))
		if not code then return false end
		local enum = type(Enum) == "table" and Enum.AuctionHouseError
		for name, fallback in pairs(SNIPE_BID_ERRORS) do
			local value = fallback
			if type(enum) == "table" then value = tonumber(enum[name]) end
			if value == code then return true end
		end
		return false
	end

	-- store.watch[key]: a number is a target price in copper (the watch
	-- list's own form); a table { p = copper, pct = percent of the usual
	-- price, qty = most units to buy, spend = most copper to spend, snipe =
	-- true } adds the Sniper's settings. Exactly one of p and pct is set.
	function Deals.Rule(key)
		local targets = key ~= nil and Deals:WatchTargets()
		local value = targets and targets[key]
		if Deals.Whole(value, 1) then return { fixed = value } end
		if not Deals.ReadableTable(value) then return end
		local percent = value.pct
		local rule = {
			fixed = Deals.Whole(value.p, 1) and value.p or nil,
			percent = Deals.Whole(percent, 1) and percent <= 100 and percent or nil,
			maxQty = Deals.Whole(value.qty, 1) and value.qty or nil,
			maxSpend = Deals.Whole(value.spend, 1) and value.spend or nil,
			snipe = value.snipe == true,
		}
		if rule.percent then rule.fixed = nil end
		if not rule.fixed and not rule.percent then return end
		return rule
	end

	-- The price limit in copper: the fixed price, or the percentage of the
	-- usual price (nil while the item has no usual price yet).
	function Deals:Target(key)
		local rule = Deals.Rule(key)
		if not rule then return end
		if rule.fixed then return rule.fixed end
		local usual = self:Usual(key)
		if not IsPrice(usual) then return end
		local limit = floor(usual * rule.percent / 100)
		if limit >= 1 then return limit end
	end

	-- Saves a rule (as Deals.Rule returns it); nil removes the item. A plain
	-- target price stays the watch list's number.
	function Deals:SetRule(key, rule)
		local targets = self:WatchTargets()
		if not targets or key == nil then return end
		if not rule or not (rule.fixed or rule.percent) then
			targets[key] = nil
		elseif rule.fixed and not rule.percent and not rule.maxQty and not rule.maxSpend and not rule.snipe then
			targets[key] = rule.fixed
		else
			targets[key] = {
				p = not rule.percent and rule.fixed or nil, pct = rule.percent,
				qty = rule.maxQty, spend = rule.maxSpend, snipe = rule.snipe or nil,
			}
		end
	end

	-- "1g 20s", or "80 % (1g 20s)" for a percentage of the usual price.
	function Deals.LimitText(rule, limit)
		if not rule then return "" end
		if rule.percent then
			local text = L["%d %% of usual"]:format(rule.percent)
			if limit then return ("%s (%s)"):format(text, Money(limit)) end
			return text
		end
		return limit and Money(limit) or ""
	end

	Sniper.hits = {}      -- [key] = the item's last search: what a press would buy
	Sniper.bought = {}    -- [key] = { qty, spend } since login or Reset limits
	Sniper.spent = 0      -- copper spent since login or Reset limits
	Sniper.offers = {}    -- bought items to post again, oldest first
	Sniper.lists = {}     -- [source] = buy list of another part of EldoUI (SetList)
	Sniper.cursor = 0
	Sniper.sent = {}      -- purchases sent to the auction house, still without an answer
	Sniper.inMail = {}    -- purchases bought this session: { itemID, quantity, at }
	Sniper.listCount = 0  -- buy list generations: each list's orders get IDs of their own

	function Sniper.Interval()
		local seconds = M.db.snipeInterval
		if type(seconds) ~= "number" or seconds ~= seconds then seconds = 5 end
		return max(SNIPE_MIN_INTERVAL, seconds)
	end

	-- Seconds a new or changed hit waits before a press may buy it.
	function Sniper.Lock()
		local seconds = M.db.snipeLock
		if type(seconds) ~= "number" or seconds ~= seconds then seconds = 0.5 end
		return min(SNIPE_LOCK_MAX, max(0, seconds))
	end

	function Sniper.SessionLimit()
		local gold = M.db.snipeSessionGold
		if not Deals.Whole(gold, 1) then gold = 100 end
		return gold * 10000
	end

	-- Copper the session may still spend: its gold limit and the gold you carry.
	function Sniper:SessionCopper()
		local copper = self.SessionLimit() - self.spent
		local money = E.PlainCall(GetMoney)
		if type(money) == "number" then copper = min(copper, money) end
		return max(0, copper)
	end

	-- What may still be bought of one watched item: units (nil = no unit
	-- limit) and copper (its own gold limit, the session's and your gold).
	function Sniper:Budget(key, rule)
		local bought = self.bought[key] or { qty = 0, spend = 0 }
		local copper = self:SessionCopper()
		if rule.maxSpend then copper = min(copper, rule.maxSpend - bought.spend) end
		local units = rule.maxQty and max(0, rule.maxQty - bought.qty) or nil
		return units, max(0, copper)
	end

	-- The limit and budgets of a search target or hit: limit, units, copper.
	-- A watched item: its price limit and Budget. A buy list order: its
	-- highest unit price, the units still to buy and the session's copper.
	-- Nil when it may not be bought now.
	function Sniper:Limits(target)
		local order = target.order
		if order then
			if order.removed or self.lists[order.source] ~= order.list or order.bought >= order.quantity then return end
			if not self.InScope(order.list) then return end
			return order.maxUnit, order.quantity - order.bought, self:SessionCopper()
		end
		local rule = Deals.Rule(target.key)
		local limit = rule and rule.snipe and Deals:Target(target.key)
		if not limit then return end
		return limit, self:Budget(target.key, rule)
	end

	-- A watch list key as a search: the item (or caged pet), its item key and
	-- whether it is a commodity (nil while the game doesn't know yet).
	function Sniper.Target(key)
		local itemID = Deals.Whole(key, 1) and key or nil
		local species = not itemID and type(key) == "string" and tonumber(key:match("^p(%d+)$")) or nil
		if not itemID and not Deals.Whole(species, 1) then return end
		local target = { id = key, key = key, itemID = itemID or SNIPE_PET, species = species }
		target.itemKey = { itemID = target.itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = species or 0 }
		if species then
			target.commodity = false
		else
			local info = E.PlainCall(AH.GetItemKeyInfo, target.itemKey)
			local commodity = Deals.ReadableTable(info) and E.Plain(info.isCommodity)
			if type(commodity) == "boolean" then
				target.commodity = commodity
			else
				local stack = select(8, E.PlainCallEach(C_Item.GetItemInfo, target.itemID))
				if Deals.Whole(stack, 1) then target.commodity = stack > 1 end
			end
		end
		return target
	end

	-- A buy list order as a search target (its hits are "o:<source>:<n>").
	function Sniper.OrderTarget(order)
		local target = Sniper.Target(order.itemID)
		if not target then return end
		target.id, target.order, target.name = "o:" .. order.id, order, order.name
		return target
	end

	-- A buy list holds here: it has no scope, or its scope is this auction
	-- house and this visit.
	function Sniper.InScope(list)
		local scope = list and list.scope
		if not scope then return true end
		return scope.market == RealmKey() and scope.visit == M.Visit()
	end

	-- What the Sniper searches, in a fixed order: the watched items with
	-- Snipe on ({ key }), then the open orders of the buy lists ({ order }).
	function Sniper:Targets()
		local keys, list = {}, {}
		for key in pairs(Deals:WatchTargets() or {}) do
			local rule = Deals.Rule(key)
			if rule and rule.snipe then keys[#keys + 1] = key end
		end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		for _, key in ipairs(keys) do list[#list + 1] = { key = key } end
		local sources = {}
		for source in pairs(self.lists) do sources[#sources + 1] = source end
		table.sort(sources)
		for _, source in ipairs(sources) do
			for _, order in ipairs(self.lists[source]) do
				if order.bought < order.quantity and self.InScope(order.list) then list[#list + 1] = { order = order } end
			end
		end
		return list
	end

	-- Hot: the server's last scan of this house (M.ServerLowest) listed the
	-- watched item at or under its limit. Buy list orders, caged pets and
	-- every item while this house has no server data count as hot.
	function Sniper.Hot(target, limit)
		if target.order or type(target.key) ~= "number" or not M.ServerLowest then return true end
		local lowest, known = M.ServerLowest(target.key)
		if not known then return true end
		return lowest ~= nil and lowest <= limit
	end

	Sniper.COLD_EVERY = 4             -- with server data: every 4th search is an item the server shows above its limit

	-- The next item to search, round the list; items without a limit yet (no
	-- usual price) or whose kind the game doesn't know yet wait their turn.
	-- With server data for this house the hot items come first: of every
	-- Sniper.COLD_EVERY searches one goes to the others (round their own
	-- list), since the server's prices are an hour or more old and a cheap
	-- listing may have come since. Without hot items the others take every
	-- turn, without others the hot ones do.
	function Sniper:NextTarget()
		local list = self:Targets()
		local sorted = M.ServerHouse and M.ServerHouse()
		local function Pick(field, wantHot)
			for _ = 1, #list do
				self[field] = (self[field] or 0) % #list + 1
				local entry = list[self[field]]
				local target
				if entry.order then target = self.OrderTarget(entry.order) else target = self.Target(entry.key) end
				local limit = target and target.commodity ~= nil and self:Limits(target)
				if limit and (wantHot == nil or self.Hot(target, limit) == wantHot) then return target end
			end
		end
		if not sorted then return Pick("cursor") end
		self.round = (self.round or 0) + 1
		if self.round % Sniper.COLD_EVERY == 0 then return Pick("coldCursor", false) or Pick("cursor", true) end
		return Pick("cursor", true) or Pick("coldCursor", false)
	end

	-- Another part of EldoUI hands in what it wants bought (M:SetBuyList).
	-- orders = { { itemID, quantity, maxUnit (copper), name (optional) }, ... };
	-- it replaces the source's list, nil or {} clears it. Invalid orders are
	-- left out. Returns the orders kept, each with .bought (units bought).
	-- scope (optional) = { market, visit }: the list holds only at that
	-- auction house in that visit (the AH Comparison's); elsewhere its orders
	-- are neither searched nor bought.
	function Sniper:SetList(source, orders, scope)
		if type(source) ~= "string" or source == "" then return end
		local prefix = "o:" .. source .. ":"
		for id in pairs(self.hits) do
			if type(id) == "string" and id:sub(1, #prefix) == prefix then self.hits[id] = nil end
		end
		local purchase = self.purchase
		if purchase and type(purchase.id) == "string" and purchase.id:sub(1, #prefix) == prefix then self:Forget(purchase.id) end
		for _, old in ipairs(self.lists[source] or {}) do old.removed = true end
		self.listCount = self.listCount + 1
		local generation = self.listCount
		local list = {}
		for _, order in ipairs(type(orders) == "table" and orders or {}) do
			if type(order) == "table" and Deals.Whole(order.itemID, 1) and Deals.Whole(order.quantity, 1) and Deals.Whole(order.maxUnit, 1) then
				list[#list + 1] = {
					source = source, list = list, id = ("%s:%d:%d"):format(source, generation, #list + 1),
					itemID = order.itemID, quantity = order.quantity, maxUnit = order.maxUnit,
					name = type(order.name) == "string" and order.name or nil, bought = 0, spent = 0,
				}
			end
		end
		if type(scope) == "table" then list.scope = { market = scope.market, visit = scope.visit } end
		self.lists[source] = #list > 0 and list or nil
		self:Refresh()
		return self.lists[source]
	end

	-- What one press would buy from a search's rows (sorted by price, as
	-- M:SearchItem returns them), within the limit and the budgets. Rows of
	-- your own never count. Commodities: the cheapest units, row by row, the
	-- way the auction house sells them; quantity, total and the highest unit
	-- price taken. Items: the one auction with the lowest unit price whose
	-- buyout fits. hit.available counts what lies under the limit (units, or
	-- auctions); hit.blocked: something lies under it, but a limit or your
	-- gold stops the purchase. Nil when nothing lies under the limit.
	function Sniper.Evaluate(target, list, limit, units, copper)
		local hit = {
			id = target.id or target.key, key = target.key, order = target.order,
			itemID = target.itemID, itemKey = target.itemKey, commodity = target.commodity,
			limit = limit, rows = list, available = 0, quantity = 0, total = 0,
			name = target.name, icon = target.icon, quality = target.quality,
		}
		for _, row in ipairs(list or {}) do
			local quantity = row.quantity
			if not row.own and IsPrice(row.price) and Deals.Whole(quantity, 1) then
				if target.commodity then
					if row.price <= limit then
						hit.available = hit.available + quantity
						local take = quantity
						if units then take = min(take, units - hit.quantity) end
						take = min(take, floor((copper - hit.total) / row.price))
						if take > 0 then
							hit.quantity, hit.total, hit.unit = hit.quantity + take, hit.total + take * row.price, row.price
						end
					end
				elseif quantity == 1 and row.price <= limit and Deals.Whole(row.auctionID, 1) then
					-- An item auction's buyout is per item (Blizzard's sell screen
					-- fills its per-item price from it). What the game charges for
					-- a stack of more than one is not sure, so stacks are left out.
					hit.available = hit.available + 1
					local unit = row.price
					if (not units or units >= 1) and row.price <= copper and (not hit.unit or unit < hit.unit) then
						hit.quantity, hit.total, hit.unit, hit.auctionID, hit.link = 1, row.price, unit, row.auctionID, row.link
					end
				end
			end
		end
		if hit.available == 0 then return end
		hit.blocked = hit.quantity == 0
		return hit
	end

	-- The auction window of the run's visit is still open.
	function Sniper:Open()
		local frame = AuctionHouseFrame
		return self.visit == M.Visit() and frame ~= nil and E.PlainCall(frame.IsShown, frame) == true
	end

	-- The Sniper's buttons and key work: the window is open with EldoUI's tabs.
	function Sniper:Usable()
		local frame = AuctionHouseFrame
		return M.active and frame ~= nil and E.PlainCall(frame.IsShown, frame) == true and Allowed("improve") and Additions()
			and not E:StandsBack(M, "tabs")
	end

	-- A purchase step is open: a price to confirm, or a purchase sent and
	-- still without its answer (one that ran out no longer counts). A full
	-- scan doesn't start meanwhile.
	function Sniper:PurchaseOpen()
		if self.purchase then return true end
		for _, purchase in ipairs(self.sent) do
			if not purchase.expired then return true end
		end
		return false
	end

	-- Start (a click): searches begin with the next tick.
	function Sniper:Start()
		if self.running or not self:Usable() then return end
		if #self:Targets() == 0 then
			M:SetStatus(L["Add an item and tick Snipe first."])
			return
		end
		self.running, self.visit, self.nextAt, self.searching = true, M.Visit(), 0, nil
		if self.ticker then self.ticker:Cancel() end
		self.ticker = C_Timer.NewTicker(0.5, function() Sniper:Tick() end)
		M:SetStatus(L["Sniper started."])
		self:Tick()
		self:Refresh()
	end

	-- Stop (a click, the window closing, the module going off). An open
	-- price quote is canceled.
	function Sniper:Stop(text)
		if self.ticker then self.ticker:Cancel(); self.ticker = nil end
		local was = self.running
		self.running, self.searching = false, nil
		-- A purchase on its way stays counted (Sniper.sent); its hit goes.
		if self.purchase and self.purchase.state == "buying" then self.hits[self.purchase.id] = nil end
		self:DropPurchase()
		if was and text then M:SetStatus(text) end
		self:Refresh()
	end

	function Sniper:Tick()
		if not self.running then return end
		if not self:Open() then return self:Stop(L["Sniper stopped: the auction house closed."]) end
		if self.purchase or self.searching or SearchBusy() or not AHReady() then return end
		if GetTime() < (self.nextAt or 0) then return end
		local target = self:NextTarget()
		if target then self:Search(target) end
	end

	-- One search (the running Sniper's tick, or a press).
	function Sniper:Search(target, pressed)
		self.visit = M.Visit()
		self.nextAt = GetTime() + self.Interval()
		self.lastSearch = GetTime()
		target.pressed = pressed
		self.searching = target
		self.searches = (self.searches or 0) + 1
		M:SearchItem(target.itemKey, target.commodity, function(list) Sniper:OnResults(target, list) end)
		self:Refresh()
	end

	-- The press's search: the next item, only when the throttle allows (the
	-- game's, a search under way, and SNIPE_MIN_INTERVAL since the last one).
	function Sniper:CanScan()
		return not self.searching and not SearchBusy() and AHReady() and GetTime() >= (self.lastSearch or -math.huge) + SNIPE_MIN_INTERVAL
	end

	function Sniper:Scan()
		if not self:CanScan() then
			M:SetStatus(L["Waiting for the auction house's throttle..."])
			return
		end
		local target = self:NextTarget()
		if not target then
			M:SetStatus(L["Nothing to search: tick Snipe for an item first."])
			return
		end
		self:Search(target, true)
		local row = { itemID = target.itemID, itemKey = target.itemKey, name = target.name }
		Deals:Describe(row)
		M:SetStatus(L["Searching %s..."]:format(Deals:Name(row)))
	end

	function Sniper:OnResults(target, list)
		if self.searching == target then self.searching = nil end
		if not (self.running or target.pressed) or not self:Open() or not list then return self:Refresh() end
		local id = target.id
		-- A hit with a purchase on its way keeps the rows it was priced from.
		if self.purchase and self.purchase.id == id then return end
		local old = self.hits[id]
		local limit, units, copper = self:Limits(target)
		if not limit then
			self.hits[id] = nil
			return self:Refresh()
		end
		local hit = self.Evaluate(target, list, limit, units, copper)
		if hit then
			hit.seen = GetTime()
			Deals:Describe(hit)
			self:SetReady(hit, old)
		end
		self.hits[id] = hit
		if target.order then self:OrderSeen(target, hit, list) end
		self:Notify(hit, old)
		self:Refresh()
	end

	-- The cheapest unit price others list in a search's rows (sorted by
	-- price), as the Sniper could buy it: commodities, and item auctions
	-- of one item each. Nil when none.
	function Sniper.Cheapest(target, list)
		for _, row in ipairs(list or {}) do
			if not row.own and IsPrice(row.price) and Deals.Whole(row.quantity, 1)
				and (target.commodity or row.quantity == 1) then
				return row.price
			end
		end
	end

	-- A buy list order's search found nothing at or under its price (its
	-- data were saved prices or listings that changed since): the order
	-- keeps what the search saw, order.miss = { at, cheapest } (cheapest nil:
	-- others list none), shown on its row. Chat and the status line say it
	-- once, and again only when it changes from too dear to not listed or
	-- back. A search that finds it in reach clears it.
	function Sniper:OrderSeen(target, hit, list)
		local order = target.order
		if hit then
			order.miss = nil
			return
		end
		local cheapest = self.Cheapest(target, list)
		local old = order.miss
		local market = RealmKey()
		order.miss = { at = GetServerTime and GetServerTime() or time(), cheapest = cheapest, market = market }
		if old and old.market == market and (old.cheapest == nil) == (cheapest == nil) then return end
		local name = Deals:Name({ name = order.name or Get(C_Item.GetItemNameByID, order.itemID), itemID = order.itemID })
		local text = cheapest and L["Buy list: %s is listed from %s each now, over its most of %s."]:format(name, Money(cheapest), Money(order.maxUnit))
			or L["Buy list: others don't list %s at this auction house now."]:format(name)
		M:Print(text)
		M:SetStatus(text)
	end

	-- A hit that is new, or would buy something else than before, waits
	-- Sniper.Lock() seconds before a press may buy it.
	function Sniper:SetReady(hit, old)
		local same = old and old.blocked == hit.blocked and old.quantity == hit.quantity and old.total == hit.total
			and old.auctionID == hit.auctionID
		if same then
			hit.ready = old.ready
			return
		end
		local lock = self.Lock()
		hit.ready = GetTime() + lock
		if lock > 0 then C_Timer.After(lock, function() Sniper:Refresh() end) end
	end

	-- Sound, flash and the watch list's alert, for a hit that is new or
	-- better than the one before.
	function Sniper:Notify(hit, old)
		if not hit or hit.blocked then return end
		if old and not old.blocked and old.unit <= hit.unit and old.quantity >= hit.quantity then return end
		if M.db.snipeSound ~= false and type(PlaySound) == "function" and SOUNDKIT then
			Call(PlaySound, SOUNDKIT.RAID_WARNING or SOUNDKIT.READY_CHECK, "Master")
		end
		if M.db.snipeFlash ~= false then
			if type(FlashClientIcon) == "function" then Call(FlashClientIcon) end
			self:Flash()
		end
		local mode = E.Plain(M.db.watchAlert)
		if mode ~= "chat" and mode ~= "toast" then return end
		local text
		if hit.commodity then
			text = L["Sniper: %d × %s at up to %s each."]:format(hit.quantity, Deals:Name(hit), Money(hit.unit))
		else
			text = L["Sniper: %s for %s."]:format(Deals:Name(hit), Money(hit.total))
		end
		if mode == "toast" then
			M:PushAlert({ title = L["Sniper"], text = text, icon = hit.icon, options = { page = "module:Auction", key = "watchAlert" } })
		else
			M:Print(text)
		end
	end

	-- The hits, best first: buyable before blocked, then the lowest price
	-- against the limit.
	function Sniper:HitList()
		local list = {}
		for _, hit in pairs(self.hits) do list[#list + 1] = hit end
		table.sort(list, function(a, b)
			if a.blocked ~= b.blocked then return not a.blocked end
			local ra, rb = (a.unit or a.limit) / a.limit, (b.unit or b.limit) / b.limit
			if ra ~= rb then return ra < rb end
			return tostring(a.id) < tostring(b.id)
		end)
		return list
	end

	function Sniper:NextHit()
		for _, hit in ipairs(self:HitList()) do
			if not hit.blocked then return hit end
		end
	end

	-- Forgets one target (a watched key or "o:<order id>"), after a click
	-- that removed it: its hit goes, and its price quote that is not yet
	-- confirmed is canceled. A purchase already sent runs to its end and is
	-- counted. Buys nothing.
	function Sniper:Forget(id)
		self.hits[id] = nil
		local purchase = self.purchase
		if purchase and purchase.id == id and purchase.state ~= "buying" then self:DropPurchase() end
	end

	-- A buy list order bought in full leaves its list with a line in chat; the
	-- last one says the list is done (and what comes next, M:BuyListDone).
	function Sniper:OrderDone(order)
		local list = self.lists[order.source]
		if not list or order.removed then return end
		local name = order.name or Get(C_Item.GetItemNameByID, order.itemID) or ("#" .. order.itemID)
		self:RemoveOrder(order)
		M:Print(L["Buy list: %d × %s done."]:format(order.bought, name))
		if not self.lists[order.source] then M:BuyListDone(order.source) end
	end

	-- Takes one order off its buy list (a click). It is no longer searched,
	-- shown as a hit or bought. Returns true when it was on a list.
	function Sniper:RemoveOrder(order)
		local list = type(order) == "table" and self.lists[order.source]
		if not list then return false end
		for index, entry in ipairs(list) do
			if entry == order then
				table.remove(list, index)
				order.removed = true
				self:Forget("o:" .. order.id)
				if #list == 0 then self.lists[order.source] = nil end
				self:Refresh()
				return true
			end
		end
		return false
	end

	-- Ends an open purchase; a price quote not yet confirmed is canceled.
	-- A purchase already sent ("buying") stays in Sniper.sent: its money is
	-- reserved and its answer, or its time running out, still settles it.
	-- A quote's end starts a quiet moment: a late price is not taken for
	-- the next quote. foreign: another quote replaced it (nothing to cancel).
	function Sniper:DropPurchase(foreign)
		local purchase = self.purchase
		if not purchase then return end
		self.purchase = nil
		if purchase.state ~= "buying" and purchase.commodity then
			if not foreign then Call(AH.CancelCommoditiesPurchase) end
			self.quietUntil = GetTime() + SNIPE_QUIET
		end
	end

	-- Reserves a purchase as it is sent: the units and copper count at once
	-- (for the item, its buy list order and the session) and stay counted
	-- unless the purchase clearly fails.
	function Sniper:Reserve(purchase, sign)
		sign = sign or 1
		local order = purchase.hit.order
		if order then
			order.bought, order.spent = order.bought + sign * purchase.quantity, order.spent + sign * purchase.total
		else
			local entry = self.bought[purchase.key] or { qty = 0, spend = 0 }
			self.bought[purchase.key] = entry
			entry.qty, entry.spend = entry.qty + sign * purchase.quantity, entry.spend + sign * purchase.total
		end
		self.spent = self.spent + sign * purchase.total
	end

	-- A purchase on its way: kept until its answer, its failure or its time.
	function Sniper:Send(purchase)
		purchase.state, purchase.started = "buying", GetTime()
		self:Reserve(purchase)
		self.sent[#self.sent + 1] = purchase
		self:Expire(purchase, SNIPE_BUY_WAIT)
	end

	function Sniper:IsSent(purchase)
		for _, entry in ipairs(self.sent) do
			if entry == purchase then return true end
		end
	end

	-- The first purchase on its way that fits (an item: its auction ID).
	function Sniper:SentFor(commodity, auctionID)
		for index, purchase in ipairs(self.sent) do
			if purchase.commodity == commodity and (commodity or auctionID == nil or purchase.auctionID == auctionID) then return purchase, index end
		end
	end

	function Sniper:Unsend(purchase)
		for index, entry in ipairs(self.sent) do
			if entry == purchase then table.remove(self.sent, index) return true end
		end
	end

	-- A purchase on its way is settled: bought (it stays counted), or failed
	-- (its reservation is given back). keep: it stays in Sniper.sent (it ran
	-- out and may still get its late answer).
	function Sniper:Settle(purchase, bought, keep)
		if not keep then self:Unsend(purchase) end
		if self.purchase == purchase then self.purchase = nil end
		if not bought then self:Reserve(purchase, -1) return end
		-- Bought: on its way in the mail until the mailbox is looked at.
		-- (The character store's clock: the time of its last mailbox look.)
		local now = GetServerTime and GetServerTime() or time()
		purchase.mail = { itemID = purchase.itemID, quantity = purchase.quantity, at = now }
		self.inMail[#self.inMail + 1] = purchase.mail
		local order = purchase.hit.order
		-- The AH Comparison keeps what its buy list bought, for the other house.
		if order and M.OnBuyListBought then M:OnBuyListBought(order, purchase, true) end
		if order and order.bought >= order.quantity then self:OrderDone(order) end
	end

	-- A purchase step that waits too long for its answer ends (canceling
	-- needs no press of the player). A purchase sent without an answer may
	-- still have gone through: its price counts as spent, so the limits hold.
	function Sniper:Expire(purchase, seconds, text)
		local state = purchase.state
		C_Timer.After(seconds, function()
			if purchase.state ~= state then return end
			if state == "buying" then
				if purchase.settled or not Sniper:IsSent(purchase) then return end
				-- Counted as bought, and still first in line for a late answer
				-- (Sniper.sent is in the order sent), so that answer can't be
				-- taken for a later purchase's.
				purchase.settled, purchase.expired = true, true
				Sniper:Settle(purchase, true, true)
				C_Timer.After(SNIPE_LATE, function() Sniper:Unsend(purchase) end)
				M:SetStatus(L["The purchase got no answer. Its price counts as spent so your limits hold."])
				return Sniper:Refresh()
			end
			if Sniper.purchase ~= purchase then return end
			Sniper:DropPurchase()
			M:SetStatus(text)
			Sniper:Refresh()
		end)
	end

	-- One press: the next purchase step. chosen: the hit of a row's Buy button.
	function Sniper:Step(chosen)
		if not self:Usable() then return end
		local purchase = self.purchase
		if purchase then
			if chosen and chosen.id ~= purchase.id then
				M:SetStatus(L["Finish or cancel the open purchase first."])
			elseif purchase.state == "confirm" then
				self:Confirm()
			elseif purchase.state == "quote" then
				M:SetStatus(L["Waiting for the auction house's price..."])
			else
				M:SetStatus(L["Waiting for the purchase..."])
			end
			return
		end
		local hit = chosen or self:NextHit()
		if not hit then
			M:SetStatus(L["No sniper hit to buy."])
			return
		end
		self:Buy(hit)
	end

	-- What the next press of the key does: "confirm", "wait" (a purchase is
	-- on its way), "buy" (the best hit), "locked" (the best hit is new: the
	-- press does nothing yet) or "scan"; and the purchase or hit concerned.
	function Sniper:NextAction()
		local purchase = self.purchase
		if purchase then return purchase.state == "confirm" and "confirm" or "wait", purchase end
		local hit = self:NextHit()
		if hit then return GetTime() < (hit.ready or 0) and "locked" or "buy", hit end
		return "scan"
	end

	-- One press of the key or the large button: exactly one of confirm, buy
	-- or search, or nothing (a purchase or the lock waits, or the throttle).
	function Sniper:Press()
		if not self:Usable() then return end
		local action = self:NextAction()
		if action == "confirm" or action == "wait" then
			self:Step()
		elseif action == "buy" or action == "locked" then
			self:Buy(self:NextHit())
		else
			self:Scan()
		end
	end

	-- The first step: the hit again with today's limit and budgets, then a
	-- price quote (commodity) or the purchase (item).
	function Sniper:Buy(hit)
		if GetTime() < (hit.ready or 0) then
			M:SetStatus(L["A new hit: wait a moment before buying it."])
			return
		end
		local limit, units, copper = self:Limits(hit)
		if not limit then
			self.hits[hit.id] = nil
			M:SetStatus(L["This item has no price limit now."])
			return self:Refresh()
		end
		local fresh = self.Evaluate(hit, hit.rows, limit, units, copper)
		if fresh then fresh.seen, fresh.ready = hit.seen, hit.ready end
		self.hits[hit.id] = fresh
		if not fresh or fresh.blocked then
			M:SetStatus(fresh and L["A limit stops this purchase (the item's, the session's or your gold)."]
				or L["Nothing is under the limit any more."])
			return self:Refresh()
		end
		-- Today's limits and budgets would buy something else than the hit
		-- showed (Reset limits, more gold, a new limit): this press buys
		-- nothing; the hit shows what it would buy now, behind a new lock.
		if fresh.quantity ~= hit.quantity or fresh.total ~= hit.total or fresh.auctionID ~= hit.auctionID or hit.blocked then
			self:SetReady(fresh, nil)
			M:SetStatus(L["The hit changed: check it and press again."])
			return self:Refresh()
		end
		if not AHReady() then
			M:SetStatus(L["The auction house is busy. Press again in a moment."])
			return
		end
		-- A full scan waits for its answer: no new quote or bid meanwhile.
		if M.FullScanPending and M:FullScanPending() then
			M:SetStatus(L["Full scan under way: press again when it has its answer."])
			return
		end
		local name = Deals:Name(fresh)
		local purchase = { id = fresh.id, key = fresh.key, hit = fresh, itemID = fresh.itemID, quantity = fresh.quantity, limit = limit,
			commodity = fresh.commodity, expected = fresh.total, started = GetTime() }
		if fresh.commodity then
			-- A moment after the last quote ended, so its late price is not taken for this one.
			if GetTime() < (self.quietUntil or 0) then
				M:SetStatus(L["The auction house is busy. Press again in a moment."])
				return
			end
			self.startingQuote = true
			local ok = Call(AH.StartCommoditiesPurchase, fresh.itemID, fresh.quantity, math.ceil(fresh.total / fresh.quantity))
			self.startingQuote = nil
			if not ok then
				M:SetStatus(L["The purchase could not start."])
				return
			end
			purchase.state = "quote"
			self.purchase = purchase
			M:SetStatus(L["Asking the auction house for the price of %d × %s..."]:format(fresh.quantity, name))
			self:Expire(purchase, SNIPE_TIMEOUT, L["The auction house sent no price. Nothing was bought."])
		else
			if not Call(AH.PlaceBid, fresh.auctionID, fresh.total) then
				M:SetStatus(L["The purchase could not start."])
				return
			end
			purchase.auctionID, purchase.total = fresh.auctionID, fresh.total
			self.purchase = purchase
			self:Send(purchase)
			M:SetStatus(L["Buying %s for %s..."]:format(name, Money(fresh.total)))
		end
		self:Refresh()
	end

	-- A commodity quote was started (a post-hook on StartCommoditiesPurchase).
	-- Not the Sniper's own: the auction house now prices that one, so the
	-- Sniper's quote is dropped (nothing to cancel) and its price not taken.
	function Sniper:OnQuoteStarted()
		if self.startingQuote then return end
		local purchase = self.purchase
		self.quietUntil = GetTime() + SNIPE_QUIET
		if purchase and purchase.state ~= "buying" then
			self:DropPurchase(true)
			M:SetStatus(L["Another purchase started: the Sniper's price check is dropped."])
			self:Refresh()
		end
	end

	-- COMMODITY_PRICE_UPDATED: the auction house's price for the open quote,
	-- or (waiting for the press) a newer one. The event names no quote, so
	-- a price is taken only when it fits the quote's units (total about
	-- units x unit price) and not in the quiet moment after another quote.
	-- Above the search's total, the limit or a budget: canceled at once.
	function Sniper:OnPriceUpdated(unit, total)
		local purchase = self.purchase
		if not purchase or (purchase.state ~= "quote" and purchase.state ~= "confirm") then return end
		if GetTime() < (self.quietUntil or 0) then return end
		unit, total = E.Plain(unit), E.Plain(total)
		if IsPrice(unit) and IsPrice(total) and math.abs(unit * purchase.quantity - total) > purchase.quantity then return end
		local limit, units, copper = self:Limits(purchase.hit)
		local why
		if not IsPrice(unit) or not IsPrice(total) then
			why = L["The auction house sent no price. Nothing was bought."]
		elseif total > purchase.expected or unit > purchase.limit or (limit and unit > limit) then
			why = L["The price went up to %s (%s each). Purchase canceled."]:format(Money(total), Money(unit))
		elseif not limit or total > copper or (units and purchase.quantity > units) then
			why = L["A limit stops this purchase (the item's, the session's or your gold)."]
		end
		if why then
			self:DropPurchase()
			self.hits[purchase.id] = nil
			M:SetStatus(why)
			return self:Refresh()
		end
		local again = purchase.state == "confirm"
		purchase.state, purchase.total, purchase.unit = "confirm", total, unit
		if again then return self:Refresh() end
		M:SetStatus(L["Price checked: %d × %s for %s. Press again to buy."]:format(purchase.quantity, Deals:Name(purchase.hit), Money(total)))
		if M.db.snipeFlash ~= false then self:Flash() end
		self:Expire(purchase, SNIPE_QUOTE_WAIT, L["The price offer ran out. Nothing was bought."])
		self:Refresh()
	end

	-- The second step of a commodity: confirms the checked price.
	function Sniper:Confirm()
		local purchase = self.purchase
		if not purchase or purchase.state ~= "confirm" then return end
		local left = E.PlainCall(AH.GetQuoteDurationRemaining)
		if type(left) == "number" and left <= 0 then
			self:DropPurchase()
			M:SetStatus(L["The price offer ran out. Nothing was bought."])
			return self:Refresh()
		end
		-- The checked price against today's limit and budgets once more.
		local limit, units, copper = self:Limits(purchase.hit)
		if limit and purchase.unit > limit then
			self:DropPurchase()
			self.hits[purchase.id] = nil
			M:SetStatus(L["The price went up to %s (%s each). Purchase canceled."]:format(Money(purchase.total), Money(purchase.unit)))
			return self:Refresh()
		end
		if not limit or purchase.total > copper or (units and purchase.quantity > units) then
			self:DropPurchase()
			M:SetStatus(L["A limit stops this purchase (the item's, the session's or your gold)."])
			return self:Refresh()
		end
		if not Call(AH.ConfirmCommoditiesPurchase, purchase.itemID, purchase.quantity) then
			self:DropPurchase()
			M:SetStatus(L["The purchase could not start."])
			return self:Refresh()
		end
		self:Send(purchase)
		M:SetStatus(L["Buying %d × %s for %s..."]:format(purchase.quantity, Deals:Name(purchase.hit), Money(purchase.total)))
		self:Refresh()
	end

	-- COMMODITY_PRICE_UNAVAILABLE: the open quote got no price.
	function Sniper:OnQuoteFailed()
		local purchase = self.purchase
		if not purchase or not purchase.commodity or purchase.state == "buying" then return end
		self:DropPurchase()
		self.hits[purchase.id] = nil
		M:SetStatus(L["The purchase failed. Nothing was bought."])
		self:Refresh()
	end

	-- COMMODITY_PURCHASE_FAILED (commodity) or AUCTION_HOUSE_SHOW_ERROR (an
	-- item, with its error code): a purchase on its way failed and its
	-- reservation is given back. For an item only an error about the bid
	-- counts (SNIPE_BID_ERRORS): other errors (a post, a search) leave it
	-- waiting for its answer or its time.
	function Sniper:OnPurchaseFailed(commodity, code)
		if commodity then
			local purchase = self.purchase
			if purchase and purchase.commodity and purchase.state ~= "buying" then return self:OnQuoteFailed() end
		elseif not SnipeBidError(code) then
			return
		end
		local purchase = self:SentFor(commodity)
		if not purchase then return end
		if purchase.expired then return self:LateAnswer(purchase, false) end
		self:Settle(purchase, false)
		self.hits[purchase.id] = nil
		M:SetStatus(L["The purchase failed. Nothing was bought."])
		self:Refresh()
	end

	-- The late answer to a purchase that ran out (counted as bought): it
	-- leaves Sniper.sent. Bought: nothing changes. Failed: its reservation
	-- and its mail note are given back.
	function Sniper:LateAnswer(purchase, bought)
		self:Unsend(purchase)
		purchase.expired = nil
		if bought then return end
		self:Reserve(purchase, -1)
		for index, entry in ipairs(self.inMail) do
			if entry == purchase.mail then table.remove(self.inMail, index) break end
		end
		local order = purchase.hit.order
		if order and M.OnBuyListBought then M:OnBuyListBought(order, purchase, false) end
		M:SetStatus(L["A purchase that got no answer failed after all: its price no longer counts as spent."])
		self:Refresh()
	end

	-- COMMODITY_PURCHASE_SUCCEEDED (commodity) or AUCTION_HOUSE_PURCHASE_COMPLETED
	-- (auctionID): a purchase on its way arrived; it is already counted.
	function Sniper:OnPurchased(commodity, auctionID)
		local purchase = self:SentFor(commodity, not commodity and auctionID or nil)
		if not purchase or (not commodity and purchase.auctionID ~= auctionID) then return end
		if purchase.expired then return self:LateAnswer(purchase, true) end
		purchase.settled = true
		self:Settle(purchase, true)
		self.hits[purchase.id] = nil
		self.nextAt = 0
		M:SetStatus(L["Bought %d × %s for %s."]:format(purchase.quantity, Deals:Name(purchase.hit), Money(purchase.total)))
		self:Offer(purchase)
		self:Refresh()
	end

	-- Reset limits (a click): the session's spending starts again.
	function Sniper:ResetLimits()
		wipe(self.bought)
		self.spent = 0
		for key, hit in pairs(self.hits) do
			if hit.blocked then self.hits[key] = nil end
		end
		self:Refresh()
	end

	---------------------------------------------------------------------------
	-- Posting again: an offer after each purchase, with Quick Sell's price
	-- rules, shown only while it pays after the house's cut and the deposit.
	---------------------------------------------------------------------------
	-- The unit price to post at: just under the cheapest listing left after
	-- the purchase ("lowest", Quick Sell's undercut), or the usual price
	-- ("usual"); each falls back to the other.
	function Sniper.RelistPrice(purchase, mode)
		local hit = purchase.hit
		local left = purchase.commodity and purchase.quantity or 0
		local lowest
		for _, row in ipairs(hit.rows or {}) do
			local others = OthersUnits(row)
			if others > 0 and IsPrice(row.price) and Deals.Whole(row.quantity, 1) then
				if purchase.commodity then
					-- The purchase took the cheapest rows without units of yours
					-- (Evaluate skips those); another seller's units in a row with
					-- yours still undercut you.
					local rest = others
					if not row.own then
						rest = row.quantity - left
						left = max(0, left - row.quantity)
					end
					if rest > 0 and (not lowest or row.price < lowest) then lowest = row.price end
				elseif row.auctionID ~= purchase.auctionID then
					-- An item auction's buyout is per item.
					if not lowest or row.price < lowest then lowest = row.price end
				end
			end
		end
		local usual = Deals:Usual(purchase.key)
		if not IsPrice(usual) then usual = nil end
		local under = lowest and Undercut(floor(lowest), purchase.itemID)
		if mode == "usual" then return usual or under end
		return under or usual
	end

	-- The share of a sale the house keeps; an unknown house counts as neutral
	-- (the larger cut), so an offer is never too hopeful.
	function Sniper.Cut()
		return M.HouseCut() or 0.15
	end

	-- Gain of posting `quantity` units at `price` each, of an offer that cost
	-- `cost` for `bought` units: what the sale brings after the cut, less the
	-- deposit and the share of the cost.
	function Sniper.Profit(price, quantity, cost, bought, deposit, cut)
		return floor(price * quantity * (1 - cut)) - deposit - floor(cost * quantity / bought + 0.5)
	end

	function Sniper:Offer(purchase)
		-- A buy list's items are wanted, not for selling again.
		if purchase.hit.order then return end
		local mode = M.db.snipeRelist
		if mode ~= "lowest" and mode ~= "usual" then return end
		local price = self.RelistPrice(purchase, mode)
		if not IsPrice(price) then return end
		local hit = purchase.hit
		self.offers[#self.offers + 1] = {
			key = purchase.key, itemID = purchase.itemID, commodity = purchase.commodity, link = hit.link,
			quantity = purchase.quantity, cost = purchase.total, price = price,
			name = hit.name, icon = hit.icon, quality = hit.quality, market = RealmKey(),
		}
	end

	-- A bag slot with the bought item: the same link for an item, any stack
	-- for a commodity.
	function Sniper.FindInBags(offer)
		for bag = 0, NUM_BAG_SLOTS or 4 do
			for slot = 1, E.PlainCall(C_Container.GetContainerNumSlots, bag) or 0 do
				local info = E.PlainCall(C_Container.GetContainerItemInfo, bag, slot)
				if Deals.ReadableTable(info) and info.itemID == offer.itemID and not info.isLocked
					and (offer.commodity or not offer.link or info.hyperlink == offer.link) then
					return ItemLocationFor(bag, slot)
				end
			end
		end
	end

	-- What posting the first offer would do now: location, units, deposit and
	-- profit (location nil while the item isn't in your bags yet).
	function Sniper:OfferState(offer)
		local location = self.FindInBags(offer)
		if not location then return end
		local quantity = offer.quantity
		if offer.commodity then quantity = min(quantity, Get(AH.GetAvailablePostCount, location) or 0) end
		if quantity < 1 then return end
		local duration = M.db.duration or 2
		local deposit
		if offer.commodity then
			deposit = Get(AH.CalculateCommodityDeposit, offer.itemID, duration, quantity)
		else
			deposit = Get(AH.CalculateItemDeposit, location, duration, quantity)
		end
		if type(deposit) ~= "number" then return end
		return { location = location, quantity = quantity, deposit = deposit, duration = duration, unit = offer.price,
			profit = self.Profit(offer.price, quantity, offer.cost, offer.quantity, deposit, self.Cut()) }
	end

	-- Offers that would not pay go away (said once); the first one left is shown.
	function Sniper:CheckOffers()
		local index = 1
		while self.offers[index] do
			local offer = self.offers[index]
			local state = self:OfferState(offer)
			if state and state.profit <= 0 then
				table.remove(self.offers, index)
				M:Print(L["%s: no profit after the house's cut and the deposit, so no offer to post it."]:format(offer.name or L["Item %s"]:format(offer.itemID)))
			else
				offer.state = state
				index = index + 1
			end
		end
	end

	-- One click: posts the first offer.
	function Sniper:Post()
		local offer = self.offers[1]
		if not offer or not self:Usable() then return end
		local state = self:OfferState(offer)
		if not state then
			M:SetStatus(L["The bought item isn't in your bags yet."])
			return
		end
		if state.profit <= 0 then
			table.remove(self.offers, 1)
			M:SetStatus(L["No profit after the house's cut and the deposit. Not posted."])
			return self:Refresh()
		end
		if not AHReady() then
			M:SetStatus(L["The auction house is busy. Click Post again in a moment."])
			return
		end
		local ok, result
		if offer.commodity then
			ok, result = pcall(AH.PostCommodity, state.location, state.duration, state.quantity, state.unit)
			local frame = AuctionHouseFrame and AuctionHouseFrame.CommoditiesSellFrame
			if ok and result and frame and frame.CachePendingPost then
				Call(frame.CachePendingPost, frame, state.location, state.duration, state.quantity, state.unit)
			end
		else
			-- PostItem takes the buyout per item (Blizzard's sell screen: total =
			-- quantity x the price per item).
			ok, result = pcall(AH.PostItem, state.location, state.duration, state.quantity, nil, state.unit)
			local frame = AuctionHouseFrame and AuctionHouseFrame.ItemSellFrame
			if ok and result and frame and frame.CachePendingPost then
				Call(frame.CachePendingPost, frame, state.location, state.duration, state.quantity, nil, state.unit)
			end
		end
		if not ok then
			M:SetStatus(L["Posting failed."])
			E:Debug("Auction sniper post:", result)
			return
		end
		table.remove(self.offers, 1)
		RememberPost(offer.market, offer.key, state.unit, state.quantity)
		M:SetStatus(L["Posted %d x %s at %s each."]:format(state.quantity, offer.name or L["Item %s"]:format(offer.itemID), Money(state.unit)))
		self:Refresh()
	end

	function Sniper:SkipOffer()
		table.remove(self.offers, 1)
		self:Refresh()
	end

	-- The auction window closed: the run stops, hits and an open quote go.
	function Sniper:OnClosed()
		self:Stop(L["Sniper stopped: the auction house closed."])
		wipe(self.hits)
	end
	-- A click on a server bargain (Sniper:BargainClick). Left: the item goes
	-- on the Sniper with the starting limit (an item you watch already keeps
	-- its own), Snipe on, and is searched once now, only when the throttle
	-- allows (CanScan) and no purchase step is open (a price to confirm, a
	-- purchase waiting for its answer): then it waits its turn, which comes
	-- first while the server lists it under its limit. Right: the limit
	-- editor only. Neither buys anything; buying is the press after the search.
	function Sniper:TakeBargain(entry)
		if not self:Usable() or not entry or not Deals.Whole(entry.itemID, 1) then return end
		local rule = Deals.Rule(entry.key)
		if not rule then
			rule = { percent = Deals.Whole(M.db.snipePercent, 1) and min(100, M.db.snipePercent) or 80, snipe = true }
		end
		rule.snipe = true
		Deals:SetRule(entry.key, rule)
		local target = self.Target(entry.key)
		if target and target.commodity ~= nil and self:Limits(target) and not self:PurchaseOpen() and self:CanScan() then
			self:Search(target, true)
			M:SetStatus(L["%s is on the Sniper; searching it now."]:format(Deals:Name(entry)))
		else
			M:SetStatus(L["%s is on the Sniper. It is searched first while the Sniper runs."]:format(Deals:Name(entry)))
		end
		self:Refresh()
	end

	function Sniper:BargainClick(entry, mouse)
		if mouse == "RightButton" then
			if self:Usable() and entry then self:Edit({ key = entry.key, itemID = entry.itemID }) end
		else
			self:TakeBargain(entry)
		end
	end

	-- Sniper core: end

	---------------------------------------------------------------------------
	-- Sniper page: Start/Stop and the session's spending, the watched items
	-- (the watch list, with the Sniper's settings, and the buy lists of other
	-- parts of EldoUI), the hits with a Buy button each, the large button that
	-- shows and does what the next press of the Sniper key does, and the
	-- offer to post a bought item again.
	---------------------------------------------------------------------------
	local function KeyHint()
		local key = E.PlainCall(GetBindingKey, "ELDOUI_AUCTION_SNIPE")
		if type(key) ~= "string" or key == "" then return "" end
		local text = E.PlainCall(GetBindingText, key) or key
		return (" (%s)"):format(text)
	end

	function Sniper:Live()
		return self.frame and self.frame:IsVisible() and self:Usable()
	end

	-- A buy list's source as the player reads it.
	local SOURCE_NAMES = { crafting = E.Key("Crafting Profit"), arbitrage = E.Key("AH Comparison") }
	local function SourceName(source)
		return SOURCE_NAMES[source] and L[SOURCE_NAMES[source]] or source
	end

	-- Pulses the Buy button for a few seconds.
	function Sniper:Flash()
		local glow = self.glow
		if not glow or not self.frame or not self.frame:IsVisible() then return end
		glow.pulse:Stop()
		glow.pulse:Play()
		glow.until_ = GetTime() + 3
		C_Timer.After(3.05, function()
			if glow.until_ and GetTime() >= glow.until_ then glow.pulse:Stop(); glow:SetAlpha(0) end
		end)
	end

	function Sniper:TargetRows()
		local rows = {}
		for _, list in pairs(self.lists) do
			for _, order in ipairs(list) do
				local row = { order = order, key = "o:" .. order.id, itemID = order.itemID, name = order.name,
					itemKey = { itemID = order.itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 } }
				Deals:Describe(row)
				rows[#rows + 1] = row
			end
		end
		for key in pairs(Deals:WatchTargets() or {}) do
			local rule = Deals.Rule(key)
			local target = rule and self.Target(key)
			if target then
				local hit = self.hits[key]
				local row = {
					key = key, itemID = target.itemID, itemKey = target.itemKey, rule = rule, limit = Deals:Target(key),
					bought = self.bought[key], hit = hit, price = hit and hit.unit,
				}
				Deals:Describe(row)
				rows[#rows + 1] = row
			end
		end
		return rows
	end

	-- "200 / 5g": the item's most units and most gold.
	local function MaxText(rule)
		local parts = {}
		if rule.maxQty then parts[#parts + 1] = Abbreviate(rule.maxQty) end
		if rule.maxSpend then parts[#parts + 1] = Money(rule.maxSpend) end
		if #parts == 0 then return L["No limit"] end
		return table.concat(parts, " / ")
	end

	-- The spending on the Hits line: at its right end, or left of Clear
	-- buy list while that shows. Vertically it follows that button either
	-- way, so the line doesn't jump.
	function Sniper:PlaceSession()
		local session, clear = self.session, self.clear
		if not (session and clear) then return end
		local shown = clear:IsShown() and true or false
		if self.sessionBeside == shown then return end
		self.sessionBeside = shown
		session:ClearAllPoints()
		if shown then
			session:SetPoint("RIGHT", clear, "LEFT", -10, 0)
		else
			session:SetPoint("RIGHT", clear, "RIGHT", 0, 0)
		end
	end

	function Sniper:Refresh()
		if not self.frame then return end
		self.start:SetText(self.running and L["Stop sniper"] or L["Start sniper"])
		Kit.SetButtonKind(self.start, self.running and "danger" or "primary")
		local spent = L["Spent %s of %s"]:format(Money(self.spent), Money(self.SessionLimit()))
		self.session:SetText(spent)
		local state
		if self.running and self.searching then
			local row = { itemID = self.searching.itemID, itemKey = self.searching.itemKey }
			Deals:Describe(row)
			state = L["Searching %s..."]:format(Deals:Name(row))
		elseif self.running then
			state = L["Running: a search every %d s."]:format(self.Interval())
		else
			state = L["Stopped."]
		end
		self.state:SetText(state)
		if not self.frame:IsVisible() then return end
		self.targets:SetItems(self:TargetRows())
		self.clear:SetShown(next(self.lists) ~= nil)
		self:PlaceSession()
		-- Server data: their age at the bottom, the bargain list beside Hits.
		local ageText, old = M.MarketDataText()
		self.dataAge:SetText(ageText or "")
		self.dataAge:SetTextColor(E:TokenColor(old and "warn" or "secondary"))
		local server = M.ServerHouse()
		if server then self:UpdateBargains() end
		local bargains = server and self.showBargains
		self.bargainTab:SetShown(server)
		local count = self.bargains and #self.bargains.list
		if bargains then
			self.hitsTitle:SetText(L["Server bargains"])
			self.bargainTab:SetText(L["Hits"])
		else
			self.hitsTitle:SetText(L["Hits"])
			self.bargainTab:SetText(count and L["Server bargains (%d)"]:format(count) or L["Server bargains"])
		end
		self.hitList:SetShown(not bargains)
		self.bargainList:SetShown(bargains or false)
		if bargains then
			self.bargainList:SetItems(self:BargainRows())
		else
			self.hitList:SetItems(self:HitList())
		end
		-- The big button: what the next press (of it or the key) does.
		local action, what = self:NextAction()
		local purchase, label, enabled = self.purchase, nil, true
		if action == "confirm" then
			label = L["Confirm: %d × %s for %s"]:format(what.quantity, Deals:Name(what.hit), Money(what.total))
		elseif action == "wait" then
			label, enabled = what.state == "quote" and L["Checking the price..."] or L["Buying..."], false
		elseif action == "buy" or action == "locked" then
			if what.commodity then
				label = L["Buy: %d × %s for %s"]:format(what.quantity, Deals:Name(what), Money(what.total))
			else
				label = L["Buy: %s for %s"]:format(Deals:Name(what), Money(what.total))
			end
			enabled = action == "buy"
		elseif self:CanScan() then
			label = L["Scan the next item"]
		else
			label, enabled = L["Scan (waiting for the throttle)"], false
		end
		self.buy:SetText(label .. KeyHint())
		self.buy:SetEnabled(enabled and self:Usable() or false)
		if action == "scan" and not enabled then
			-- Shows Scan again as soon as the throttle allows.
			C_Timer.After(0.5, function() if Sniper.frame and Sniper.frame:IsVisible() then Sniper:Refresh() end end)
		end
		self.cancel:SetShown(purchase ~= nil and purchase.state ~= "buying")
		-- The offer to post again.
		self:CheckOffers()
		local offer = self.offers[1]
		local offerState = offer and offer.state
		if offer then
			local name = offer.name or L["Item %s"]:format(offer.itemID)
			if offerState then
				self.offerText:SetText(L["Post %d × %s at %s each: about %s profit after the cut and the deposit."]:format(
					offerState.quantity, name, Money(offerState.unit), Money(offerState.profit)))
			else
				self.offerText:SetText(L["Post %s again at %s each once it is in your bags."]:format(name, Money(offer.price)))
			end
		end
		self.offerBar:SetShown(offer ~= nil)
		self.post:SetEnabled(offerState ~= nil and self:Usable())
		if offer then self.post:SetText(L["Post for %s"]:format(Money(offerState and offerState.unit or offer.price))) end
	end

	function Sniper:ToggleSnipe(row)
		if not self:Usable() or row.order then return end
		local rule = Deals.Rule(row.key)
		if not rule then return end
		rule.snipe = not rule.snipe
		Deals:SetRule(row.key, rule)
		if not rule.snipe then self:Forget(row.key) end
		self:Refresh()
	end

	function Sniper:Remove(row)
		if not self:Usable() then return end
		if row.order then return self:RemoveOrder(row.order) end
		Deals:SetRule(row.key, nil)
		self:Forget(row.key)
		self:Refresh()
	end

	-- Right-click on an item: a buy list order can leave its list or be
	-- marked as bought at a vendor (Crafting Profit then leaves it off); a
	-- watched item can leave the Sniper (its target price stays on the watch
	-- list) or the watch list. Each entry is one click that buys nothing.
	function Sniper:Menu(entry, row)
		if not self:Usable() then return end
		Kit.ContextMenu(row, function(_, menu)
			if entry.order then
				menu:CreateButton(L["Remove from the buy list"], function() Sniper:Remove(entry) end)
				menu:CreateButton(L["Buy at a vendor"], function()
					M:SetVendorItem(entry.order.itemID, true)
					Sniper:Remove(entry)
					local page = M.pages.Crafting
					if page.list then page:Evaluate() end
				end)
			else
				menu:CreateButton(entry.rule.snipe and L["Take out of the Sniper"] or L["Snipe this item"], function() Sniper:ToggleSnipe(entry) end)
				menu:CreateButton(L["Edit the limit"], function() Sniper:Edit(entry) end)
				menu:CreateButton(L["Delete from the watch list"], function() Sniper:Remove(entry) end)
			end
		end)
	end

	-- Clear buy list (a click): every buy list's orders leave the Sniper.
	function Sniper:ClearLists()
		local sources = {}
		for source in pairs(self.lists) do sources[#sources + 1] = source end
		for _, source in ipairs(sources) do self:SetList(source, nil) end
		M:SetStatus(L["Buy lists cleared."])
		self:Refresh()
	end

	-- The editor: the limit (a fixed price or a percentage of the usual
	-- price), the most units and gold for the item and Snipe on or off.
	function Sniper:Edit(row)
		if not self:Live() or row.order then return end
		local editor = self.editor
		local rule = Deals.Rule(row.key) or { percent = M.db.snipePercent or 80, snipe = true }
		editor.key, editor.targets = row.key, Deals:WatchTargets()
		if not editor.targets then return end
		Deals:Describe(row)
		editor.title:SetText(L["Sniper limit for %s"]:format(Deals:Name(row)))
		editor.mode = rule.percent and "percent" or "fixed"
		editor.amount:SetValue(rule.fixed or Deals:Target(row.key) or 0)
		editor.percent:SetText(tostring(rule.percent or M.db.snipePercent or 80))
		editor.maxQty:SetText(rule.maxQty and tostring(rule.maxQty) or "")
		if rule.maxSpend then editor.maxSpend:SetValue(rule.maxSpend) else editor.maxSpend:Clear() end
		editor.snipe:SetChecked(rule.snipe)
		local usual = Deals:Usual(row.key)
		editor.usual:SetText(usual and L["Usual price: %s"]:format(Money(usual)) or L["No usual price yet: search or scan on 3 days first."])
		self:EditorMode()
		editor:Show()
	end

	function Sniper:EditorMode()
		local editor = self.editor
		local percent = editor.mode == "percent"
		Kit.SetButtonSelected(editor.fixedButton, not percent)
		Kit.SetButtonSelected(editor.percentButton, percent)
		editor.amount:SetShown(not percent)
		editor.percent:SetShown(percent)
		editor.percentLabel:SetShown(percent)
	end

	function Sniper:SaveEdit()
		local editor = self.editor
		if not editor:IsVisible() or not self:Live() or editor.targets ~= Deals:WatchTargets() then return end
		local rule = { snipe = editor.snipe:GetChecked() and true or false }
		if editor.mode == "percent" then
			local percent = tonumber(editor.percent:GetText())
			if not Deals.Whole(percent, 1) or percent > 100 then
				M:SetStatus(L["Enter a percentage from 1 to 100."])
				return
			end
			rule.percent = percent
		else
			local price = editor.amount:GetValue()
			if not Deals.Whole(price, 1) then
				M:SetStatus(L["Enter a price limit."])
				return
			end
			rule.fixed = price
		end
		local qty = tonumber(editor.maxQty:GetText())
		rule.maxQty = Deals.Whole(qty, 1) and qty or nil
		local spend = editor.maxSpend:GetValue()
		rule.maxSpend = Deals.Whole(spend, 1) and spend or nil
		Deals:SetRule(editor.key, rule)
		self.hits[editor.key] = nil
		editor:Hide()
		self:Refresh()
	end

	-- An item dropped on the name box (or the box clicked with
	-- an item on the cursor).
	function Sniper:AddCursor()
		if not self:Live() then return end
		local kind, id, link = E.PlainCallEach(GetCursorInfo)
		if kind ~= "item" or not Deals.Whole(id, 1) then
			M:SetStatus(L["Pick up an item from your bags and drop it here."])
			return
		end
		link = type(link) == "string" and link or nil
		local key = DBKeyFromLink(link, id)
		if id == SNIPE_PET and key == id then return end
		ClearCursor()
		self:Edit({ key = key, itemID = id, link = link })
	end

	-- One item for the Sniper (a drop or a pick from the suggestions): the
	-- editor opens with the item's limit, as for a drop.
	function Sniper:AddItem(itemID, link)
		if not self:Live() or not Deals.Whole(itemID, 1) or itemID == SNIPE_PET then return end
		self:Edit({ key = DBKeyFromLink(link, itemID), itemID = itemID, link = link })
	end

	---------------------------------------------------------------------------
	-- Server bargains: items the price server's last scan of this house shows
	-- at or under serverDealPercent % of their usual price (the median of the
	-- server's daily lows), with at least serverDealDays daily lows and a
	-- usual unit price of at least serverDealGold gold. Read from the data
	-- file a few hundred lines per frame. A click puts an item on the Sniper
	-- (percent limit, Snipe on) and searches it once when the throttle
	-- allows; buying stays the Sniper's press after that search, as always.
	---------------------------------------------------------------------------
	Sniper.BARGAIN_STEP, Sniper.BARGAIN_MAX = 250, 200 -- lines read per frame, rows shown

	function Sniper.BargainSettings()
		local db = M.db
		local percent = Deals.Whole(db.serverDealPercent, 1) and min(99, db.serverDealPercent) or 70
		local days = Deals.Whole(db.serverDealDays, 1) and max(MIN_USUAL_DAYS, min(HISTORY_DAYS, db.serverDealDays)) or 5
		local gold = type(db.serverDealGold) == "number" and db.serverDealGold >= 0 and db.serverDealGold or 2
		return percent, days, floor(gold * 10000)
	end

	-- Data or settings changed: the list is read again when it shows.
	function Sniper:ServerChanged()
		self.bargains, self.bargainRun = nil, nil
		if self.frame and self.frame:IsVisible() then self:Refresh() end
	end

	-- Starts reading the list (once per house, data and settings); the
	-- result lands in self.bargains = { key, list }.
	function Sniper:UpdateBargains()
		local market = RealmKey()
		if not (market and M.ServerHouse()) then
			self.bargains, self.bargainRun = nil, nil
			return
		end
		local percent, days, copper = self.BargainSettings()
		local key = table.concat({ market, M.Server.MD.At(market) or 0, percent, days, copper, M.db.marketData and 1 or 0 }, ":")
		if (self.bargains and self.bargains.key == key) or (self.bargainRun and self.bargainRun.key == key) then return end
		local run = { key = key, state = { market = market, percent = percent, minDays = days, minCopper = copper,
			window = HISTORY_DAYS, today = Today(), budget = Sniper.BARGAIN_STEP } }
		self.bargainRun = run
		local function Step()
			if self.bargainRun ~= run then return end
			local done, found = M.Server.MD.Bargains(run.state)
			if not done then return C_Timer.After(0, Step) end
			self.bargainRun = nil
			local list = {}
			local db = M.Server.View(market)
			for _, entry in ipairs(found) do
				-- A price of your own seen after the server's scan wins: an
				-- item since bought out or listed higher drops out.
				local record = db and db[entry.itemID]
				if not (record and not record.server and type(record.t) == "number" and record.t > entry.at
					and IsPrice(record.l) and record.l * 100 > entry.usual * percent) then
					entry.key = entry.itemID
					entry.percentOff = floor((1 - entry.price / entry.usual) * 100 + 0.5)
					list[#list + 1] = entry
				end
			end
			table.sort(list, function(a, b)
				if a.saving ~= b.saving then return a.saving > b.saving end
				return a.itemID < b.itemID
			end)
			for index = #list, Sniper.BARGAIN_MAX + 1, -1 do list[index] = nil end
			self.bargains = { key = key, list = list }
			if self.frame and self.frame:IsVisible() then self:Refresh() end
		end
		Step()
	end

	-- The data file has no names: they come from the game's item cache (in
	-- the client's language). Missing ones are asked for, and the list is
	-- drawn again once, a second later.
	function Sniper:BargainRows()
		local rows, missing = {}, false
		for _, entry in ipairs(self.bargains and self.bargains.list or {}) do
			entry.itemKey = entry.itemKey or { itemID = entry.itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
			Deals:Describe(entry)
			if not entry.name and not entry.asked then
				entry.asked, missing = true, true
				Call(C_Item.RequestLoadItemDataByID, entry.itemID)
			end
			entry.watched = Deals.Rule(entry.key) ~= nil
			rows[#rows + 1] = entry
		end
		if missing then
			C_Timer.After(1, function() if Sniper.showBargains and Sniper.frame and Sniper.frame:IsVisible() then Sniper:Refresh() end end)
		end
		return rows
	end

	function Sniper:ShowBargains(on)
		self.showBargains = on and true or false
		self:Refresh()
	end

	---------------------------------------------------------------------------
	-- Typing an item's name: suggestions from what EldoUI already knows (the
	-- saved prices, the watch list, the known recipes and their materials,
	-- your bags, and on an English client the loot data's names). Nothing is
	-- asked of the auction house while typing. The index is built when the
	-- box gets focus (at most once a minute), not on each key.
	---------------------------------------------------------------------------
	-- Item suggest: begin
	local SUGGEST_MIN, SUGGEST_MAX = 3, 12
	local FOLD = { ["\195\164"] = "a", ["\195\132"] = "a", ["\195\182"] = "o", ["\195\150"] = "o",
		["\195\188"] = "u", ["\195\156"] = "u", ["\195\159"] = "ss" }

	-- A name for comparing: lower case, umlauts as plain letters, ß as ss.
	function Sniper.Fold(text)
		text = tostring(text or ""):gsub("\195[\132\150\156\164\182\188\159]", FOLD)
		return (text:lower():gsub("^%s+", ""):gsub("%s+$", ""))
	end

	-- Letters (not bytes) of a text.
	local function Letters(text)
		return select(2, text:gsub("[^\128-\191]", ""))
	end

	-- entries = { { id, name, quality } } -> the index (each with its folded name).
	function Sniper.NameIndex(entries)
		local index, seen = {}, {}
		for _, entry in ipairs(entries) do
			if entry.id and type(entry.name) == "string" and entry.name ~= "" and not seen[entry.id] then
				seen[entry.id] = true
				index[#index + 1] = { id = entry.id, name = entry.name, quality = entry.quality, fold = Sniper.Fold(entry.name) }
			end
		end
		table.sort(index, function(a, b) return a.fold < b.fold end)
		return index
	end

	-- Up to `most` items for a text of at least 3 letters: names that start
	-- with it first, then names that hold it, each in name order.
	function Sniper.Suggest(index, text, most)
		local query = Sniper.Fold(text)
		if Letters(query) < SUGGEST_MIN then return {} end
		most = most or SUGGEST_MAX
		local first, inside = {}, {}
		for _, entry in ipairs(index or {}) do
			local at = entry.fold:find(query, 1, true)
			if at == 1 then
				first[#first + 1] = entry
				if #first >= most then break end
			elseif at and #inside < most then
				inside[#inside + 1] = entry
			end
		end
		for _, entry in ipairs(inside) do
			if #first >= most then break end
			first[#first + 1] = entry
		end
		return first
	end
	-- Item suggest: end

	-- The items EldoUI knows by name now; names the game has not loaded
	-- yet are asked for (a few hundred at most) and come with the next build.
	function Sniper:Names()
		local now = GetTime()
		if self.names and now - (self.namesAt or 0) < 60 then return self.names end
		local ids, seen, asked = {}, {}, 0
		local function Add(id)
			if Deals.Whole(id, 1) and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
		end
		for _, key in ipairs(M.Server.Keys()) do Add(key) end
		for key in pairs(Deals:WatchTargets() or {}) do Add(key) end
		for _, professions in pairs(type(Store().known) == "table" and Store().known or {}) do
			for _, profession in pairs(type(professions) == "table" and professions or {}) do
				for _, recipe in pairs(type(profession.recipes) == "table" and profession.recipes or {}) do
					Add(recipe.out)
					for _, reagent in ipairs(recipe.r or {}) do Add(reagent.id) end
				end
			end
		end
		for bag = 0, NUM_BAG_SLOTS or 4 do
			for slot = 1, Get(C_Container.GetContainerNumSlots, bag) or 0 do
				local info = Get(C_Container.GetContainerItemInfo, bag, slot)
				if type(info) == "table" then Add(E.Plain(info.itemID)) end
			end
		end
		local entries = {}
		for _, id in ipairs(ids) do
			local name = Get(C_Item.GetItemNameByID, id)
			if name then
				entries[#entries + 1] = { id = id, name = name, quality = Get(C_Item.GetItemQualityByID, id) }
			elseif asked < 300 then
				asked = asked + 1
				Call(C_Item.RequestLoadItemDataByID, id)
			end
		end
		-- The loot data's names are English: only on an English client.
		local LD = rawget(_G, "EldoUI_LootData")
		local locale = E.PlainCall(GetLocale) or ""
		if locale:sub(1, 2) == "en" and LD and type(LD.items) == "table" then
			for id, packed in pairs(LD.items) do
				if not seen[id] and type(packed) == "string" then
					local name, quality = packed:match("^([^|]*)|(%d*)")
					if name and name ~= "" then entries[#entries + 1] = { id = id, name = name, quality = tonumber(quality) } end
				end
			end
		end
		self.names, self.namesAt = Sniper.NameIndex(entries), now
		return self.names
	end

	-- The suggestion list under the box: icon, name in its quality color;
	-- the arrow keys move, Enter or a click picks.
	local function CreateSuggest(frame, box)
		local list = CreateFrame("Frame", nil, frame)
		list:SetFrameLevel(frame:GetFrameLevel() + 20)
		list:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -2)
		list:SetWidth(300)
		E:SetPanelTemplate(list)
		list:EnableMouse(true)
		list:Hide()
		list.rows = {}
		for index = 1, SUGGEST_MAX do
			local row = CreateFrame("Button", nil, list)
			row:SetHeight(18)
			row:SetPoint("TOPLEFT", 4, -4 - (index - 1) * 18)
			row:SetPoint("TOPRIGHT", -4, -4 - (index - 1) * 18)
			row.icon = row:CreateTexture(nil, "ARTWORK")
			row.icon:SetSize(16, 16)
			row.icon:SetPoint("LEFT")
			E:TrimIcon(row.icon)
			row.text = Text(row, 12, "LEFT")
			row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
			row.text:SetPoint("RIGHT")
			row.mark = row:CreateTexture(nil, "BACKGROUND")
			row.mark:SetAllPoints()
			AccentTexture(row.mark, E.tokens.pressed)
			row:SetScript("OnClick", function() if row.entry then Sniper:PickSuggestion(row.entry) end end)
			row:SetScript("OnEnter", function() list.selected = index; Sniper:PaintSuggest() end)
			list.rows[index] = row
		end
		return list
	end

	function Sniper:PaintSuggest()
		local list = self.suggest
		for index, row in ipairs(list.rows) do
			local entry = list.entries and list.entries[index]
			row.entry = entry
			if entry then
				row.icon:SetTexture(Get(C_Item.GetItemIconByID, entry.id))
				row.text:SetText(entry.name)
				row.text:SetTextColor(QualityColor(entry.quality))
				row.mark:SetShown(index == list.selected)
				row:Show()
			else
				row:Hide()
			end
		end
	end

	-- The box's text changed: the suggestions for it (none under 3 letters).
	function Sniper:UpdateSuggest(text)
		local list = self.suggest
		list.entries = Sniper.Suggest(self:Names(), text, SUGGEST_MAX)
		list.selected = list.entries[1] and 1 or nil
		list:SetHeight(8 + #list.entries * 18)
		list:SetShown(#list.entries > 0)
		self:PaintSuggest()
	end

	function Sniper:MoveSuggest(step)
		local list = self.suggest
		local count = #(list.entries or {})
		if count == 0 then return end
		list.selected = ((list.selected or 0) - 1 + step) % count + 1
		self:PaintSuggest()
	end

	function Sniper:PickSuggestion(entry)
		self.suggest:Hide()
		self.search:SetText("")
		self.search:ClearFocus()
		if entry then self:AddItem(entry.id) end
	end

	local function CreateSniperEditor(frame)
		local editor = CreateFrame("Frame", nil, frame)
		editor:SetSize(380, 214)
		editor:SetPoint("TOPRIGHT", 0, -32)
		editor:SetFrameLevel(frame:GetFrameLevel() + 12)
		editor:EnableMouse(true)
		E:SetPanelTemplate(editor)
		editor.title = Text(editor, 13, "LEFT", true)
		editor.title:SetPoint("TOPLEFT", 10, -8)
		editor.title:SetPoint("TOPRIGHT", -10, -8)
		editor.fixedButton = Button(editor, L["Fixed price"], 120)
		editor.fixedButton:SetPoint("TOPLEFT", 10, -30)
		editor.fixedButton:SetScript("OnClick", function() editor.mode = "fixed"; Sniper:EditorMode() end)
		editor.percentButton = Button(editor, L["% of usual price"], 150)
		editor.percentButton:SetPoint("LEFT", editor.fixedButton, "RIGHT", 4, 0)
		editor.percentButton:SetScript("OnClick", function() editor.mode = "percent"; Sniper:EditorMode() end)
		editor.amount = Deals.MoneyInput(editor, function() end)
		editor.amount:SetPoint("TOPLEFT", 10, -60)
		editor.percent = Input(editor, 60, true)
		editor.percent:SetMaxLetters(3)
		editor.percent:SetPoint("TOPLEFT", 10, -60)
		editor.percentLabel = Text(editor, 12, "LEFT")
		editor.percentLabel:SetPoint("LEFT", editor.percent, "RIGHT", 6, 0)
		editor.percentLabel:SetText(L["% of the usual price"])
		editor.usual = Grey(Text(editor, 12, "LEFT"))
		editor.usual:SetPoint("TOPLEFT", 10, -86)
		editor.usual:SetPoint("TOPRIGHT", -10, -86)
		local qtyLabel = Text(editor, 12, "LEFT")
		qtyLabel:SetPoint("TOPLEFT", 10, -110)
		qtyLabel:SetText(L["Most units"])
		editor.maxQty = Input(editor, 70, true)
		editor.maxQty:SetMaxLetters(6)
		editor.maxQty:SetPoint("TOPLEFT", 10, -126)
		local spendLabel = Text(editor, 12, "LEFT")
		spendLabel:SetPoint("TOPLEFT", 100, -110)
		spendLabel:SetText(L["Most gold for this item"])
		editor.maxSpend = Deals.MoneyInput(editor, function() end)
		editor.maxSpend:SetPoint("TOPLEFT", 100, -126)
		Tooltip(editor.maxQty, L["Most units"], L["Leave empty for no limit. Counts what the Sniper bought since you logged in or reset the limits."])
		editor.snipe = Kit.Check(editor, L["Snipe this item"])
		editor.snipe:SetPoint("TOPLEFT", 8, -154)
		local save = Button(editor, L["Save"], 110, false, "primary")
		save:SetPoint("BOTTOMLEFT", 10, 8)
		save:SetScript("OnClick", function() Sniper:SaveEdit() end)
		local cancel = Button(editor, L["Cancel"], 110)
		cancel:SetPoint("LEFT", save, "RIGHT", 6, 0)
		cancel:SetScript("OnClick", function() editor:Hide() end)
		local boxes = { editor.percent, editor.maxQty }
		for _, box in ipairs(editor.amount.boxes) do boxes[#boxes + 1] = box end
		for _, box in ipairs(editor.maxSpend.boxes) do boxes[#boxes + 1] = box end
		for _, box in ipairs(boxes) do
			box:SetScript("OnEnterPressed", function() Sniper:SaveEdit() end)
			box:SetScript("OnEscapePressed", function() editor:Hide() end)
		end
		editor:SetScript("OnHide", function()
			for _, box in ipairs(boxes) do box:ClearFocus() end
			editor.key, editor.targets = nil, nil
		end)
		editor:Hide()
		return editor
	end

	function Sniper:Create(frame)
		self.frame = frame
		local start = Button(frame, L["Start sniper"], 130, false, "primary")
		start:SetPoint("TOPLEFT", 0, -2)
		start:SetScript("OnClick", function(_, mouse)
			if E:IsOptionsLinkClick(start, mouse) then return end
			if Sniper.running then Sniper:Stop(L["Sniper stopped."]) else Sniper:Start() end
		end)
		Tooltip(start, L["Start sniper"], L["Searches your items with Snipe on, one after another, while the auction house stays open. It never buys by itself: each purchase step is a click or a key press of yours."])
		E:BindOptionsLink(start, { page = "module:Auction" })
		self.start = start
		-- Type an item's name (suggestions under the box) or drop an item on it.
		local add = Kit.Input(frame, { width = 210, hint = L["Item name, or drop an item"] })
		add:SetPoint("LEFT", start, "RIGHT", 8, 0)
		add:SetScript("OnReceiveDrag", function() Sniper:AddCursor() end)
		add:HookScript("OnMouseDown", function() if E.PlainCall(GetCursorInfo) == "item" then Sniper:AddCursor() end end)
		add:HookScript("OnTextChanged", function(box, userInput) if userInput then Sniper:UpdateSuggest(box:GetText()) end end)
		add:SetScript("OnArrowPressed", function(_, key)
			if key == "UP" then Sniper:MoveSuggest(-1) elseif key == "DOWN" then Sniper:MoveSuggest(1) end
		end)
		add:SetScript("OnEnterPressed", function()
			local list = Sniper.suggest
			Sniper:PickSuggestion(list.entries and list.entries[list.selected or 1])
		end)
		add:SetScript("OnEscapePressed", function(box) Sniper.suggest:Hide(); box:ClearFocus() end)
		add:HookScript("OnEditFocusLost", function()
			C_Timer.After(0.2, function() if Sniper.suggest and not Sniper.search:HasFocus() then Sniper.suggest:Hide() end end)
		end)
		Tooltip(add, L["Add an item"], L["Type at least 3 letters of an item's name and pick it from the list (arrow keys and Enter, or a click), or drop an item from your bags here. The names come from your saved prices, the watch list, your recipes and your bags; nothing is asked of the auction house while you type."])
		self.search = add
		self.suggest = CreateSuggest(frame, add)
		local reset = Kit.Button(frame, { text = L["Reset limits"], minWidth = 90, size = E.tokens.size.body })
		reset:SetPoint("TOPRIGHT", 0, -2)
		reset:SetScript("OnClick", function() Sniper:ResetLimits() end)
		Tooltip(reset, L["Reset limits"], L["Starts the session's spending and each item's most units and gold from zero. A reload does the same."])
		-- The full scan (all listings, every 15 minutes) next to the Sniper's
		-- own buttons; its label says "Full scan", the Sniper's key scans
		-- only the watched items.
		local scanAll = M:FullScanButton(frame, 130)
		scanAll:SetPoint("RIGHT", reset, "LEFT", -6, 0)
		self.fullScan = scanAll

		self.targets = CreateListView(frame, {
			header = true,
			columns = {
				{ key = "name", title = "Name", flex = true, icon = function(row) return row.icon end,
					text = function(row) return Deals:Name(row), QualityColor(row.quality) end,
					sort = function(row) return Deals:Name(row):lower() end },
				{ title = "Limit", width = 150, justify = "RIGHT",
					text = function(row)
						if row.order then return Money(row.order.maxUnit) end
						return Deals.LimitText(row.rule, row.limit)
					end,
					sort = function(row) return row.order and row.order.maxUnit or row.limit or 0 end },
				{ title = "Most", width = 110, justify = "RIGHT",
					text = function(row) return row.order and Abbreviate(row.order.quantity) or MaxText(row.rule) end },
				{ title = "Bought", width = 110, justify = "RIGHT",
					text = function(row)
						local done = row.order and { qty = row.order.bought, spend = row.order.spent } or row.bought
						return done and done.qty > 0 and ("%s · %s"):format(Abbreviate(done.qty), Money(done.spend)) or ""
					end,
					sort = function(row) return row.order and row.order.spent or row.bought and row.bought.spend or 0 end },
				{ title = "Snipe", width = 84, justify = "CENTER",
					text = function(row)
						local miss = row.order and row.order.miss
						if miss and miss.market == RealmKey() then return miss.cheapest and L["too dear"] or L["not listed"], E:TokenColor("warn") end
						if row.order then return L["Buy list"], E:TokenColor("accent") end
						if row.rule.snipe then return E:GameText(YES, L["Yes"]), E:TokenColor("good") end
						return L["Off"], E:TokenColor("secondary")
					end,
					sort = function(row) return row.order and -1 or row.rule.snipe and 0 or 1 end },
				{ width = 30 },
			},
			setupRow = function(row)
				row.remove = Glyph(row, "x", 16)
				row.remove.tip = L["Remove from watch list"]
				row.remove:SetPoint("RIGHT", -6, 0)
				row.remove:SetScript("OnClick", function() if row.item then Sniper:Remove(row.item) end end)
			end,
			updateRow = function(row, entry)
				row.remove.tip = entry.order and L["Remove from the buy list"] or L["Remove from watch list"]
			end,
			onClick = function(entry, mouse, row)
				if mouse == "RightButton" then Sniper:Menu(entry, row) elseif not entry.order then Sniper:Edit(entry) end
			end,
			onEnter = function(entry, row)
				GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
				if entry.itemKey then SetItemKeyTooltip(GameTooltip, entry.itemKey) end
				if entry.order then
					GameTooltip:AddLine(L["On a buy list (%s): up to %d at up to %s each."]:format(SourceName(entry.order.source), entry.order.quantity,
						Money(entry.order.maxUnit)), E:TokenColor("secondary"))
					local miss = entry.order.miss
					if miss and miss.market == RealmKey() then
						GameTooltip:AddLine(miss.cheapest and L["Last search (%s): listed from %s each, over the most of this list."]:format(date("%H:%M", miss.at), Money(miss.cheapest))
							or L["Last search (%s): not listed by others."]:format(date("%H:%M", miss.at)), E:TokenColor("warn"))
					end
					E:TooltipHint(GameTooltip, { L["Right-click"], L["Remove or buy at a vendor"] })
				else
					local lowest, known = M.ServerLowest(entry.key)
					if known and type(entry.key) == "number" then
						local text = lowest and L["Server's last scan: %s"]:format(Money(lowest)) or L["Server's last scan: not listed"]
						local good = lowest and entry.limit and lowest <= entry.limit
						GameTooltip:AddLine(text, E:TokenColor(good and "good" or "secondary"))
					end
					E:TooltipHint(GameTooltip, { L["Click"], L["Edit the limit"] }, { L["Right-click"], L["Snipe off or delete"] })
				end
				GameTooltip:Show()
			end,
			empty = L["Drop an item here, or set a target price on the Shopping List's watch list."],
		})
		self.targets:SetPoint("TOPLEFT", 0, -30)
		self.targets:SetPoint("TOPRIGHT", 0, -30)
		self.targets:SetHeight(170)
		self.targets.sortIndex = 1

		local hitsTitle = Text(frame, 13, "LEFT", true)
		hitsTitle:SetPoint("TOPLEFT", 0, -208)
		hitsTitle:SetText(L["Hits"])
		self.hitsTitle = hitsTitle
		-- Hits or the server's bargains in the same place (only with server data).
		local bargainTab = Kit.Button(frame, { text = L["Server bargains"], minWidth = 90, size = E.tokens.size.body })
		bargainTab:SetPoint("LEFT", hitsTitle, "RIGHT", 10, 0)
		bargainTab:SetScript("OnClick", function() Sniper:ShowBargains(not Sniper.showBargains) end)
		Tooltip(bargainTab, L["Server bargains"], L["Items the price server's last scan of this house shows well under their usual price (Options: Prices from the server). A click on one puts it on the Sniper and searches it once; you buy after that search, with a click or the Sniper key, as always."])
		bargainTab:Hide()
		self.bargainTab = bargainTab
		local clear = Kit.Button(frame, { text = L["Clear buy list"], minWidth = 100, size = E.tokens.size.body })
		clear:SetPoint("TOPRIGHT", 0, -203)
		clear:SetScript("OnClick", function() Sniper:ClearLists() end)
		Tooltip(clear, L["Clear buy list"], L["Takes every order of the buy lists off the Sniper (Crafting Profit's too). An open price check of one is canceled; nothing is bought."])
		clear:Hide()
		self.clear = clear
		-- The Sniper's state and the session's spending sit on the Hits
		-- line, which has room for them. In the top line, between the
		-- item box and the full scan button, the German texts didn't fit
		-- and lay over the box and over each other (seen in the game on
		-- 09.12.2026). The state is cut with "..." rather than run into
		-- the spending; the spending moves left of Clear buy list while
		-- that shows (Sniper:PlaceSession).
		self.session = Text(frame, 12, "RIGHT")
		self.session:SetWordWrap(false)
		self.state = Grey(Text(frame, 12, "LEFT"))
		self.state:SetWordWrap(false)
		self.state:SetPoint("LEFT", bargainTab, "RIGHT", 12, 0)
		self.state:SetPoint("RIGHT", self.session, "LEFT", -12, 0)
		self.sessionBeside = nil
		self:PlaceSession()
		self.hitList = CreateListView(frame, {
			header = true,
			columns = {
				{ key = "name", title = "Name", flex = true, icon = function(row) return row.icon end,
					text = function(row) return Deals:Name(row), QualityColor(row.quality) end },
				{ title = "Unit price", width = 118, justify = "RIGHT", text = function(row) return row.unit and Money(row.unit) or "" end },
				{ title = "Limit", width = 118, justify = "RIGHT", text = function(row) return Money(row.limit) end },
				{ title = "Quantity", width = 70, justify = "RIGHT", text = function(row)
					if row.blocked then return L["Limit"], E:TokenColor("bad") end
					return Abbreviate(row.quantity)
				end },
				{ title = "Total", width = 118, justify = "RIGHT", text = function(row) return row.blocked and "" or Money(row.total) end },
				{ title = "", width = 80 },
			},
			setupRow = function(row)
				row.buy = Button(row, L["Buy"], 70, false, "primary")
				row.buy:SetScript("OnClick", function() if row.item then Sniper:Step(row.item) end end)
			end,
			layoutRow = function(row, columns)
				local c = columns[#columns]
				row.buy:ClearAllPoints()
				row.buy:SetPoint("LEFT", row, "LEFT", c.x + 4, 0)
				row.buy:SetHeight(max(16, M.db.rowHeight - 4))
			end,
			updateRow = function(row, hit)
				row.buy:SetEnabled(not hit.blocked and (not Sniper.purchase or Sniper.purchase.key == hit.key))
			end,
			onEnter = function(hit, row)
				GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
				if hit.link then Call(GameTooltip.SetHyperlink, GameTooltip, hit.link) else SetItemKeyTooltip(GameTooltip, hit.itemKey) end
				GameTooltip:AddLine(L["%d under your limit"]:format(hit.available), E:TokenColor("secondary"))
				GameTooltip:Show()
			end,
			empty = L["No hits. Start the sniper to search your items."],
		})
		self.hitList:SetPoint("TOPLEFT", 0, -226)
		self.hitList:SetPoint("BOTTOMRIGHT", 0, 74)

		self.bargainList = CreateListView(frame, {
			header = true,
			columns = {
				{ key = "name", title = "Name", flex = true, icon = function(row) return row.icon end,
					text = function(row) return Deals:Name(row), QualityColor(row.quality) end,
					sort = function(row) return Deals:Name(row):lower() end },
				{ title = "Server price", width = 118, justify = "RIGHT", text = function(row) return Money(row.price) end,
					sort = function(row) return row.price end },
				{ title = "Usual", width = 118, justify = "RIGHT", text = function(row) return Money(row.usual) end,
					sort = function(row) return row.usual end },
				{ title = "Below", width = 64, justify = "RIGHT", text = function(row) return ("%d %%"):format(row.percentOff) end,
					sort = function(row) return row.percentOff end },
				{ title = "Quantity", width = 70, justify = "RIGHT", text = function(row) return row.units and Abbreviate(row.units) or "" end,
					sort = function(row) return row.units or 0 end },
				{ title = "Snipe", width = 84, justify = "CENTER", text = function(row)
					if row.watched then return L["Watched"], E:TokenColor("good") end
					return L["Add"], E:TokenColor("accent")
				end },
			},
			onClick = function(entry, mouse) Sniper:BargainClick(entry, mouse) end,
			onEnter = function(entry, row)
				GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
				SetItemKeyTooltip(GameTooltip, entry.itemKey)
				GameTooltip:AddLine(L["Server: %s each, %d %% under the usual %s (%d days)."]:format(Money(entry.price), entry.percentOff,
					Money(entry.usual), entry.days), E:TokenColor("secondary"))
				E:TooltipHint(GameTooltip, { L["Click"], L["Snipe and search once"] }, { L["Right-click"], L["Edit the limit"] })
				GameTooltip:Show()
			end,
			empty = L["No server bargains at these settings (Options: Prices from the server)."],
		})
		self.bargainList:SetPoint("TOPLEFT", 0, -226)
		self.bargainList:SetPoint("BOTTOMRIGHT", 0, 74)
		self.bargainList:Hide()

		local buy = Button(frame, L["Scan the next item"], 420, true, "primary")
		buy:SetPoint("BOTTOMLEFT", 0, 2)
		buy:SetScript("OnClick", function() Sniper:Press() end)
		Tooltip(buy, L["Sniper: confirm, buy or scan"], L["Each press does one thing and says it here first: confirm a commodity whose price the auction house sent, else buy the best hit, else search the next item. A new hit can be bought after a short lock. Set the same as a key under Key Bindings > AddOns."])
		local glow = buy:CreateTexture(nil, "OVERLAY")
		glow:SetAllPoints()
		AccentTexture(glow, 0.35)
		glow:SetAlpha(0)
		glow.pulse = glow:CreateAnimationGroup()
		glow.pulse:SetLooping("BOUNCE")
		local fade = glow.pulse:CreateAnimation("Alpha")
		fade:SetFromAlpha(0)
		fade:SetToAlpha(1)
		fade:SetDuration(0.35)
		self.buy, self.glow = buy, glow
		local cancel = Button(frame, L["Cancel"], 100)
		cancel:SetPoint("LEFT", buy, "RIGHT", 6, 0)
		cancel:SetScript("OnClick", function()
			Sniper:DropPurchase()
			M:SetStatus(L["Purchase canceled."])
			Sniper:Refresh()
		end)
		cancel:Hide()
		self.cancel = cancel
		-- How old the server's prices are (empty without server data).
		self.dataAge = Text(frame, 12, "RIGHT")
		self.dataAge:SetWordWrap(false)
		self.dataAge:SetPoint("BOTTOMRIGHT", 0, 10)
		self.dataAge:SetPoint("LEFT", buy, "RIGHT", 112, 0)

		local offerBar = CreateFrame("Frame", nil, frame)
		offerBar:SetPoint("BOTTOMLEFT", 0, 40)
		offerBar:SetPoint("BOTTOMRIGHT", 0, 40)
		offerBar:SetHeight(26)
		self.offerBar = offerBar
		local skip = Button(offerBar, L["Skip"], 70)
		skip:SetPoint("RIGHT")
		skip:SetScript("OnClick", function() Sniper:SkipOffer() end)
		local post = Button(offerBar, L["Post"], 150, false, "primary")
		post:SetPoint("RIGHT", skip, "LEFT", -4, 0)
		post:SetScript("OnClick", function() Sniper:Post() end)
		Tooltip(post, L["Post again"], L["Posts the bought item once, at Quick Sell's price rules and duration. Shown only while it pays after the house's cut and the deposit."])
		self.post = post
		self.offerText = Text(offerBar, 12, "LEFT")
		self.offerText:SetPoint("LEFT")
		self.offerText:SetPoint("RIGHT", post, "LEFT", -8, 0)
		offerBar:Hide()

		self.editor = CreateSniperEditor(frame)
		frame:HookScript("OnHide", function() Sniper.editor:Hide() end)
	end

	function Sniper:OnShow()
		self:Refresh()
	end

	-- The key "Sniper: confirm, buy or scan" (Key Bindings > AddOns > EldoUI):
	-- one press, one action (Sniper:Press).
	function M:SnipeBinding()
		if not self.active then return end
		if not Sniper:Usable() then
			E:Print(L["Open the auction house to use the Sniper."])
			return
		end
		Sniper:Press()
	end

	-- Buy lists of other parts of EldoUI, worked off with the same key:
	--   M:SetBuyList(source, { { itemID = 2772, quantity = 20, maxUnit = 1500, name = "Iron Ore" }, ... })
	-- replaces that source's list (nil or {} clears it) and returns the orders
	-- kept; each order's .bought and .spent grow as the player buys. The
	-- session's gold limit, the lock and the price check apply as for hits.
	function M:SetBuyList(source, orders, scope)
		return Sniper:SetList(source, orders, scope)
	end

	function M:GetBuyList(source)
		return Sniper.lists[source]
	end

	-- For the Crafting Profit tab: the Sniper's tabs work here and now (the
	-- window open with EldoUI's tabs), a search target for an item ID (its
	-- item key and whether it is a commodity, nil while the game doesn't
	-- know), the session's room and raising its gold limit.
	function M:TabsUsable()
		return Sniper:Usable()
	end

	function M.SearchTargetFor(itemID)
		return Sniper.Target(itemID)
	end

	-- { left = copper the session limit still allows, spent, money = the
	-- copper you carry (nil when unknown) }.
	function M:SniperRoom()
		local money = E.PlainCall(GetMoney)
		return { left = max(0, Sniper.SessionLimit() - Sniper.spent), spent = Sniper.spent,
			money = type(money) == "number" and money or nil }
	end

	local SNIPE_SESSION_GOLD_MAX = 10000   -- the top of the option "Sniper gold per session"

	-- Raises "Sniper gold per session" to `gold` (never lowers it, at most the
	-- option's 10000); returns the limit in gold.
	function M:RaiseSniperLimit(gold)
		gold = min(SNIPE_SESSION_GOLD_MAX, math.ceil(tonumber(gold) or 0))
		if gold > Sniper.SessionLimit() / 10000 then self.db.snipeSessionGold = gold end
		Sniper:Refresh()
		return Sniper.SessionLimit() / 10000
	end

	-- Buy list helpers: begin
	-- Units of an item the Sniper bought after `since` (the last look at the
	-- mailbox): in the mail, not yet in the character store's mail count.
	function M:InMail(itemID, since)
		local count = 0
		for _, entry in ipairs(Sniper.inMail) do
			if entry.itemID == itemID and entry.at > (since or 0) then count = count + entry.quantity end
		end
		return count
	end

	-- A whole buy list is bought: a line in chat, for Crafting Profit's with
	-- the next steps.
	function M:BuyListDone(source)
		if source == "crafting" then
			self:Print(L["Buy list done: now get your materials from the bank, smelt or make what comes first, and craft."])
		elseif source == "arbitrage" then
			self:Print(L["Buy list done: your purchases come by mail. Carry them to the other auction house and sell them from the AH Comparison tab."])
		else
			self:Print(L["Buy list done."])
		end
		local page = self.pages and self.pages.Crafting
		if page and page.frame then page:Refresh() end
		local compare = self.pages and self.pages.Compare
		if compare and compare.frame then compare:Refresh() end
	end

	-- Takes every order of one item off a source's buy list (a click that
	-- buys nothing). Returns how many orders left.
	function M:RemoveBuyItem(source, itemID)
		local removed = 0
		for _, order in ipairs({ unpack(Sniper.lists[source] or {}) }) do
			if order.itemID == itemID and Sniper:RemoveOrder(order) then removed = removed + 1 end
		end
		return removed
	end

	-- Items the player buys at a vendor (EldoUIDB.auction.vendorItems):
	-- Crafting Profit counts them at the vendor's price and never puts them
	-- on a buy list. Marking one takes it off the crafting buy list; returns
	-- how many orders left it.
	function M:IsVendorItem(itemID)
		return itemID ~= nil and Store().vendorItems[itemID] == true
	end

	function M:SetVendorItem(itemID, on)
		if not Deals.Whole(itemID, 1) then return 0 end
		Store().vendorItems[itemID] = on and true or nil
		return on and self:RemoveBuyItem("crafting", itemID) or 0
	end
	-- Buy list helpers: end
end

---------------------------------------------------------------------------
-- Crafting Profit: which recipes this character knows pay at the auction
-- house now, how many to make and what to buy (the sums are in
-- Modules/CraftProfit.lua). The rules at the top of this file hold here too:
--   * The recipes are the ones the profession windows showed this
--     character (ScanRecipes keeps them per character and profession).
--   * "Check profit" is a click. The check then searches each product and
--     material once, one at a time, at most one every craftInterval seconds
--     (at least 2), only while the auction window of that visit stays open,
--     only when the game's throttle is ready and no other search waits (the
--     Sniper's and the player's own go first). It stops on Cancel, when the
--     window closes and when the module goes off.
--   * Nothing here buys, bids, confirms, posts or cancels an auction. "Make
--     buy list" hands the plan's purchases to the Sniper's buy list
--     (M:SetBuyList("crafting", ...)): the Sniper's key and buttons buy them,
--     one press each, with its lock, price check and session gold.
--   * Crafting stays a click in the profession window, posting a click on
--     Quick Sell.
---------------------------------------------------------------------------
do -- the Crafting Profit page's own locals end with its page
	-- Crafting profit core: begin
	local CP = E.CraftProfit
	local CRAFT_MIN_INTERVAL = 2      -- seconds between two searches of a check
	local CRAFT_ITEM_WAIT = 10        -- ticks an item the game doesn't know yet may wait before it is skipped
	local BIND_ON_PICKUP, BIND_QUEST = 1, 4
	-- The deposit of an item (not a commodity), as a share of its vendor
	-- price per hour of the auction: measured on Forever, 24 hours = 60 %
	-- (5 Massive Iron Axes, 11248 copper each: 33744 copper). 2 and 8 hours
	-- follow it in a straight line (5 % and 20 %), an estimate until a
	-- deposit the game computes teaches the real share (M:LearnDeposit).
	local DEPOSIT_PER_HOUR = 0.025

	Crafting.results = {}   -- [itemID] = { rows, offers, units }: this visit's searches
	Crafting.list = nil     -- the ranking (CraftProfit.Rank), nil before the first look

	-- The recipes this character knows: { id, name, result, count,
	-- reagents = { { id, count } }, profession }.
	function Crafting:Recipes()
		local known = Store().known
		local mine = type(known) == "table" and known[E.charKey]
		local list = {}
		if type(mine) ~= "table" then return list end
		local professions = {}
		for profession, entry in pairs(mine) do
			if type(entry) == "table" and type(entry.recipes) == "table" then professions[#professions + 1] = profession end
		end
		table.sort(professions, function(a, b) return tostring(a) < tostring(b) end)
		for _, profession in ipairs(professions) do
			local recipes, ids = mine[profession].recipes, {}
			for recipeID in pairs(recipes) do ids[#ids + 1] = recipeID end
			table.sort(ids)
			for _, recipeID in ipairs(ids) do
				local recipe = recipes[recipeID]
				if type(recipe) == "table" and Deals.Whole(recipe.out, 1) and type(recipe.r) == "table" and #recipe.r > 0 then
					-- count: what one craft makes for sure (the least), countMax the
					-- most. A recipe saved before kept only the average (n): its
					-- whole part is the least it makes.
					local least = tonumber(recipe.min) or math.max(1, floor(tonumber(recipe.n) or 1))
					list[#list + 1] = { id = recipeID, name = recipe.name, result = recipe.out, count = least,
						countMax = math.max(tonumber(recipe.max) or least, least), reagents = recipe.r, profession = profession }
				end
			end
		end
		return list
	end

	-- True for an item that binds when picked up (or a quest item): it can't
	-- go on the auction house. Nil while the game doesn't know the item yet.
	function Crafting.Bound(itemID)
		local bind = select(14, E.PlainCallEach(C_Item.GetItemInfo, itemID))
		if type(bind) ~= "number" then
			Call(C_Item.RequestLoadItemDataByID, itemID)
			return nil
		end
		return bind == BIND_ON_PICKUP or bind == BIND_QUEST
	end

	-- Others' listings of one search as CraftProfit rows, cheapest first.
	function Crafting.Listings(list, commodity)
		local rows, offers, units, lowest = {}, 0, 0, nil
		for _, entry in ipairs(list or {}) do
			local quantity = OthersUnits(entry)
			if IsPrice(entry.price) and Deals.Whole(quantity, 1) then
				if commodity then
					rows[#rows + 1] = { unit = entry.price, quantity = quantity }
				elseif quantity == 1 then
					rows[#rows + 1] = { unit = entry.price, quantity = 1, whole = true, price = entry.price }
				end
				-- An item auction of several units (a stack): the Sniper never
				-- buys it, so it is no material to buy; its buyout (per item)
				-- still undercuts a sale.
				if not lowest or entry.price < lowest then lowest = entry.price end
				offers, units = offers + 1, units + quantity
			end
		end
		table.sort(rows, function(a, b) return a.unit < b.unit end)
		return { rows = rows, offers = offers, units = units, lowest = lowest }
	end

	function Crafting.Interval()
		local seconds = M.db.craftInterval
		if type(seconds) ~= "number" or seconds ~= seconds then seconds = CRAFT_MIN_INTERVAL end
		return max(CRAFT_MIN_INTERVAL, seconds)
	end

	-- The auction window of the check's visit is still open.
	function Crafting:Open()
		local frame = AuctionHouseFrame
		return self.visit == M.Visit() and frame ~= nil and E.PlainCall(frame.IsShown, frame) == true
	end

	-- Check profit (a click): the searches begin with the next tick.
	function Crafting:Check()
		if self.running then return end
		if not M:TabsUsable() then
			M:SetStatus(L["Open the auction house to check crafting profit."])
			return
		end
		local recipes = self:Recipes()
		if #recipes == 0 then
			M:SetStatus(L["No known recipes yet: open your profession windows once."])
			return
		end
		self.queue = CP.SearchItems(recipes, Crafting.Bound, CP.SmeltMap(recipes))
		self.index, self.waits, self.retried, self.skipped = 0, {}, {}, 0
		wipe(self.results)
		self.running, self.visit, self.nextAt, self.searching, self.checked = true, M.Visit(), 0, nil, nil
		self.stale, self.checkedAt = false, nil
		if self.ticker then self.ticker:Cancel() end
		self.ticker = C_Timer.NewTicker(0.5, function() Crafting:Tick() end)
		M:SetStatus(L["Checking crafting profit..."])
		self:Tick()
		self:Refresh()
	end

	-- Cancel (a click), the window closing, the module going off.
	function Crafting:Stop(text)
		if self.ticker then self.ticker:Cancel(); self.ticker = nil end
		local was = self.running
		self.running, self.searching = false, nil
		if was and text then M:SetStatus(text) end
		if was and self.index and self.index > 0 then
			self.checkedAt = time()
			self:Evaluate()
		end
		self:Refresh()
	end

	-- The listings of a closed visit are no longer current: the ranking stays
	-- to look at, marked as not current, and buys nothing until the next
	-- check.
	function Crafting:OnClosed()
		self:Stop(L["Profit check stopped: the auction house closed."])
		self.stale = true
	end

	function Crafting:Tick()
		if not self.running then return end
		if not self:Open() then return self:Stop(L["Profit check stopped: the auction house closed."]) end
		if self.searching or SearchBusy() or not AHReady() then return end
		if GetTime() < (self.nextAt or 0) then return end
		local itemID = self.queue[self.index + 1]
		if not itemID then
			self.checked = true
			local unchecked = 0
			for _, recipe in ipairs(self:Recipes()) do
				if not self.results[recipe.result] and not self.Bound(recipe.result) then unchecked = unchecked + 1 end
			end
			return self:Stop(unchecked > 0 and L["Profit check done; %d products could not be searched."]:format(unchecked) or L["Profit check done."])
		end
		local target = M.SearchTargetFor(itemID)
		if not target or target.commodity == nil then
			-- The game doesn't know the item yet: it gets a few ticks, then it is left out.
			self.waits[itemID] = (self.waits[itemID] or 0) + 1
			Call(C_Item.RequestLoadItemDataByID, itemID)
			if self.waits[itemID] < CRAFT_ITEM_WAIT then return end
			self.index = self.index + 1
			self.skipped = self.skipped + 1
			return self:Refresh()
		end
		self.index = self.index + 1
		self.nextAt = GetTime() + self.Interval()
		self.searching = target
		M:SearchItem(target.itemKey, target.commodity, function(list) Crafting:OnResults(target, list) end)
		self:Refresh()
	end

	function Crafting:OnResults(target, list)
		if self.searching == target then self.searching = nil end
		if not self.running or not self:Open() then return end
		if list then
			self.results[target.itemID] = self.Listings(list, target.commodity)
		elseif not self.retried[target.itemID] then
			-- No answer, or a search of the player's own took its turn: once more at the end.
			self.retried[target.itemID] = true
			self.queue[#self.queue + 1] = target.itemID
		end
		self:Refresh()
	end

	-- What a vendor sells the item for (the Merchant module's saved prices).
	function Crafting.VendorBuy(itemID)
		local planner = E.ProfessionPlanner
		local price
		if planner and type(planner.VendorPrice) == "function" then
			price = Get(planner.VendorPrice, planner, itemID)
		else
			price = EldoUIDB.vendorBuy and EldoUIDB.vendorBuy[itemID]
		end
		price = tonumber(price)
		return price and price > 0 and price or nil
	end

	-- This character's bags and bank (the Profession Planner's count without
	-- other characters: what you hold here can go into the craft), counted
	-- once: the game's count with the bank already holds the bank. The
	-- second value is the part in the bags.
	function Crafting.Have(itemID)
		local planner = E.ProfessionPlanner
		local count
		if planner and type(planner.Have) == "function" then
			local _, mine = Get(planner.Have, planner, itemID, { includeBank = true, countAlts = false })
			count = mine
		else
			count = Get(C_Item.GetItemCount, itemID, true)
		end
		count = tonumber(count)
		count = count and count > 0 and count or 0
		local bags = tonumber(Get(C_Item.GetItemCount, itemID, false)) or count
		bags = max(0, min(count, bags))
		-- In the mail: what the last look at the mailbox saw (the character
		-- store) and what the Sniper bought since (M:InMail). Taken from the
		-- mail it is in the bags and no longer in either, so nothing counts twice.
		local mail = 0
		local C = E.Characters
		local me = C and type(C.Get) == "function" and Get(C.Get, C, E.charKey)
		local counts = type(me) == "table" and type(me.counts) == "table" and me.counts[itemID]
		if type(counts) == "table" then mail = tonumber(counts[3]) or 0 end
		mail = mail + M:InMail(itemID, type(me) == "table" and tonumber(me.mailUpdated) or 0)
		return count + mail, bags, mail
	end

	-- The auction duration the sums use: Quick Sell's (the one picked this
	-- visit, else its default), so what is counted is what is posted.
	function Crafting.Duration()
		return M.selectedDuration or M.db.duration or 2
	end

	-- The tab's 2 / 8 / 24 h buttons pick Quick Sell's duration for this
	-- visit too (the default stays on the options page).
	function Crafting:SetDuration(index)
		if not DURATION_HOURS[index] then return end
		M.selectedDuration = index
		if self.list then self:Evaluate() else self:Refresh() end
	end

	-- The deposit's share of the vendor price for a duration at this
	-- auction house (your faction's or a neutral one): the share the game
	-- showed there (learned, EldoUIDB.auction.depositRates[house][duration])
	-- or the estimate. The second value is true for a learned share.
	-- kind: the house kind to read ("faction" or "Neutral"; nil: this house).
	function Crafting.DepositRate(duration, kind)
		local rates = Store().depositRates
		local house = kind or M.House()
		local here = type(rates) == "table" and house and type(rates[house]) == "table" and rates[house]
		local learned = here and tonumber(here[duration])
		if learned and learned >= 0 and learned < 100 then return learned, true end
		return DEPOSIT_PER_HOUR * (DURATION_HOURS[duration] or 8), false
	end

	-- A deposit the game computed for an item to post (Quick Sell's price
	-- check, Blizzard's sell screen): its share of the vendor price of that
	-- very item (its link: an upgraded item has its own) is kept for the
	-- duration at this auction house. Only read, never posts. Returns the share.
	function M:LearnDeposit(itemID, duration, quantity, deposit, link)
		local house = M.House()
		if not (house and house ~= "Unknown") then return end
		if not (Deals.Whole(itemID, 1) and DURATION_HOURS[duration] and Deals.Whole(quantity, 1)) then return end
		if type(deposit) ~= "number" or deposit <= 0 or deposit >= math.huge then return end
		local sell = tonumber((select(11, E.PlainCallEach(C_Item.GetItemInfo, type(link) == "string" and link or itemID))))
		if not sell or sell <= 0 then return end
		local rate = floor(deposit / (sell * quantity) * 10000 + 0.5) / 10000
		local store = Store()
		store.depositRates = type(store.depositRates) == "table" and store.depositRates or {}
		-- The form before the houses: one share per duration, no longer read.
		for old in pairs(DURATION_HOURS) do
			if type(store.depositRates[old]) ~= "table" then store.depositRates[old] = nil end
		end
		store.depositRates[house] = type(store.depositRates[house]) == "table" and store.depositRates[house] or {}
		store.depositRates[house][duration] = rate
		return rate
	end

	-- The deposit of one unit: the game's own for a commodity, else the
	-- vendor price times the share (learned or estimated: the game computes
	-- an item's deposit only for an item in your bags). Second value: true
	-- for an estimate.
	function Crafting.Deposit(itemID)
		local duration = Crafting.Duration()
		local target = M.SearchTargetFor(itemID)
		if target and target.commodity then
			local deposit = Get(AH.CalculateCommodityDeposit, itemID, duration, 1)
			if type(deposit) == "number" and deposit >= 0 and deposit < math.huge then return deposit, false end
		end
		-- select() of an item the game doesn't know yet gives nothing at all.
		local sell = select(11, E.PlainCallEach(C_Item.GetItemInfo, itemID))
		sell = tonumber(sell) or 0
		local rate, learned = Crafting.DepositRate(duration)
		return math.ceil(sell * rate), not learned
	end

	function Crafting.Settings()
		local db = M.db
		local silver = tonumber(db.craftMinSilver) or 20
		return CP.Settings({ minMargin = db.craftMinMargin, minCopper = max(0, silver) * 100, maxCrafts = db.craftMaxCrafts,
			ownUse = db.craftOwnUse ~= false, ownFree = db.craftOwnUse ~= false and db.craftOwnFree or false })
	end

	-- What a ranking was counted with: the plans (their crafts, your own
	-- stock) follow the most crafts and the two own-materials switches,
	-- which the options page can change without the tab. A ranking counted
	-- with others makes no buy list and is counted again.
	function Crafting.SettingsKey(settings)
		settings = settings or Crafting.Settings()
		return table.concat({ settings.maxCrafts, settings.ownUse and 1 or 0, settings.ownFree and 1 or 0 }, ":")
	end

	-- What CraftProfit reads: this visit's listings, the saved usual prices,
	-- vendor prices, your stock and the learned recipes for smelting.
	function Crafting:Context(recipes)
		local smelt = CP.SmeltMap(recipes)
		local cache = {}
		local ctx = {
			settings = self.Settings(),
			cut = M.HouseCut() or CP.UNKNOWN_CUT,
			undercut = function(price, itemID) return Undercut(price, itemID) end,
			deposit = function(itemID) return (self.Deposit(itemID)) end,
			smelt = function(itemID) return smelt[itemID] end,
			bound = self.Bound,
		}
		local stale = self.stale
		function ctx.info(itemID)
			local entry = cache[itemID]
			if entry then return entry end
			local found = self.results[itemID]
			local saved = M:GetPriceInfo(itemID)
			local usual = saved and IsPrice(saved.usual) and saved.usual or nil
			local rows = found and found.rows
			-- Not checked in this visit: the usual price stands in for the
			-- listings, so the ranking can show (as not current).
			if not rows and stale and usual then rows = { { unit = usual, quantity = math.huge } } end
			local have, bags, mail = self.Have(itemID)
			entry = {
				rows = rows, offers = found and found.offers, units = found and found.units, usual = usual,
				lowest = found and found.lowest,
				vendor = self.VendorBuy(itemID), have = have, bags = bags, mail = mail, vendorMarked = M:IsVendorItem(itemID),
				-- Not searched in this check (failed, skipped): its price is not
				-- sure; with the ranking not current, every price is an estimate.
				unchecked = not stale and found == nil or nil,
				name = Get(C_Item.GetItemNameByID, itemID),
			}
			cache[itemID] = entry
			return entry
		end
		return ctx
	end

	-- The ranking from the listings read so far. Up to EVALUATE_STEP
	-- recipes are counted at once; more are counted EVALUATE_STEP per frame,
	-- so opening the tab with many recipes never stalls the game (the old
	-- ranking stays until the new one is done).
	local EVALUATE_STEP = 25
	function Crafting:Evaluate()
		local recipes = self:Recipes()
		local ctx = self:Context(recipes)
		local stale = self.stale and true or false
		local token = {}
		self.evaluating = token
		local list, index = {}, 0
		local function Step()
			if self.evaluating ~= token then return end
			for _ = 1, EVALUATE_STEP do
				index = index + 1
				local recipe = recipes[index]
				if not recipe then
					self.evaluating = nil
					list.stale = stale
					list.settingsKey = self.SettingsKey()
					return self:Ranked(CP.Sort(list))
				end
				list[#list + 1] = CP.Evaluate(ctx, recipe)
			end
			C_Timer.After(0, Step)
		end
		Step()
	end

	-- A new ranking: the selected recipe stays selected.
	function Crafting:Ranked(list)
		local selected = self.selected and self.selected.recipe.id
		self.list = list
		self.selected = nil
		for _, entry in ipairs(list) do
			if entry.recipe.id == selected then self.selected = entry end
		end
		self.selected = self.selected or (list[1] and list[1].status == "good" and list[1]) or nil
		self:SetCrafts(self:Crafts())
	end

	-- The Sniper's room for the buy list that is left: what its open orders
	-- may still cost against the session's gold and the gold you carry.
	function Crafting:Budget()
		local orders = M:GetBuyList("crafting")
		if not orders then return end
		local left = 0
		for _, order in ipairs(orders) do left = left + order.maxUnit * max(0, order.quantity - order.bought) end
		return CP.Budget(left, M:SniperRoom())
	end

	-- The number of crafts picked for the selected recipe: kept per recipe
	-- for the session (in memory only), 1 for a recipe not picked yet.
	Crafting.picked = {}
	function Crafting:Crafts()
		local recipe = self.selected and self.selected.recipe.id
		return recipe and self.picked[recipe] or 1
	end

	-- Picks a number of crafts: 1 up to the most a buy list may have
	-- (CraftProfit.MostChoice), 1 when none may.
	function Crafting:SetCrafts(crafts)
		local most = max(1, CP.MostChoice(self.selected, self.Settings()))
		local recipe = self.selected and self.selected.recipe.id
		if recipe then self.picked[recipe] = min(most, max(1, floor(tonumber(crafts) or 1))) end
		self:Refresh()
	end

	-- The plan a buy list or a pin may use for the picked crafts: good (both
	-- thresholds) or anyway (a profit, also at the highest prices, every
	-- material there), and which of the two. Nil at a loss, with materials
	-- missing, or while the ranking is not current.
	function Crafting:Chosen(entry)
		-- Nothing while a check runs, while the ranking is counted again, or
		-- from a ranking made from saved prices or an earlier visit (the flag
		-- is the list's own: a check that starts does not make it current).
		if not entry or self.stale or self.running or self.evaluating or not self.list or self.list.stale then return end
		if self.list.settingsKey ~= self.SettingsKey() then return end
		return CP.Choice(entry, self:Crafts(), self.Settings())
	end

	-- Make buy list (a click): the plan's auction house purchases go to the
	-- Sniper's buy list, each at most the highest unit price the plan used.
	-- It replaces the buy list of the plan before.
	function Crafting:MakeBuyList(entry)
		local plan = self:Chosen(entry)
		if not plan then return end
		local orders, total, vendor = CP.Orders(plan)
		self.vendor, self.planned = vendor, { recipe = entry.recipe, crafts = plan.crafts, total = total }
		if #orders == 0 then
			M:SetBuyList("crafting", nil)
			M:SetStatus(L["Nothing to buy at the auction house for this plan."])
			return self:Refresh()
		end
		for _, order in ipairs(orders) do
			order.name = order.name or Get(C_Item.GetItemNameByID, order.itemID)
		end
		M:SetBuyList("crafting", orders)
		local budget = self:Budget()
		if budget and budget.sessionShort > 0 then
			M:SetStatus(L["The buy list may cost up to %s, more than the Sniper's session limit still allows (%s short)."]:format(
				Money(total), Money(budget.sessionShort)))
		else
			M:SetStatus(L["Buy list for the Sniper: %d items, at most %s. Buy them with the Sniper key."]:format(#orders, Money(total)))
		end
		self:Refresh()
	end

	-- Raise limit (a click): the Sniper's session gold, just enough for the
	-- buy list that is left.
	function Crafting:RaiseLimit()
		local budget = self:Budget()
		if not (budget and budget.raiseTo) then return end
		local gold = M:RaiseSniperLimit(budget.raiseTo)
		M:SetStatus(L["Sniper gold per session is now %s."]:format(Money(gold * 10000)))
		self:Refresh()
	end

	-- Pin (a click): the recipe with its crafts in the Profession Planner, so
	-- its tracker shows the craft step.
	function Crafting:Pin(entry)
		local plan = self:Chosen(entry)
		if not plan then return end
		local planner = E.ProfessionPlanner
		if not (planner and planner.active and type(planner.Pin) == "function") then
			M:SetStatus(L["The Profession Planner is off."])
			return
		end
		local recipe = entry.recipe
		planner:Pin(recipe.id, plan.crafts, { name = recipe.name, result = recipe.result, count = recipe.count, reagents = recipe.reagents })
		M:SetStatus(L["Pinned in the Profession Planner: %d × %s."]:format(plan.crafts, recipe.name or ("#" .. recipe.id)))
	end

	-- Buy at a vendor (a click in the material's menu): the item is marked,
	-- or the mark taken back. A marked item on the crafting buy list leaves
	-- it at once (nothing is bought by the click), and the ranking is
	-- counted again.
	function Crafting:ToggleVendor(itemID)
		local on = not M:IsVendorItem(itemID)
		local removed = M:SetVendorItem(itemID, on)
		local name = Get(C_Item.GetItemNameByID, itemID) or L["Item %s"]:format(itemID)
		if on then
			M:SetStatus(removed > 0 and L["%s: bought at a vendor from now on, and taken off the buy list."]:format(name)
				or L["%s: bought at a vendor from now on."]:format(name))
		else
			M:SetStatus(L["%s: bought at the auction house again."]:format(name))
		end
		if self.list then self:Evaluate() else self:Refresh() end
	end
	local function CoreItemName(itemID)
		return Get(C_Item.GetItemNameByID, itemID) or L["Item %s"]:format(itemID)
	end

	-- The verb for a material made from another: smelting for Mining's
	-- recipes, making for the rest.
	local function MakeVerb(recipe)
		local profession = recipe and recipe.profession
		return (profession == "Mining" or profession == L["Mining"]) and L["smelt"] or L["make"]
	end

	-- Where a material comes from and what to do, in words: "in bags 3 ·
	-- from the bank 17", "buy 25", "buy at a vendor 2", "buy 10 Heavy Stone
	-- → make 4 (2 spare)".
	function Crafting.SourceText(line)
		local parts = {}
		if line.fromBags and line.fromBags > 0 then parts[#parts + 1] = L["in bags %d"]:format(line.fromBags) end
		if line.fromBank and line.fromBank > 0 then parts[#parts + 1] = L["from the bank %d"]:format(line.fromBank) end
		if line.fromMail and line.fromMail > 0 then parts[#parts + 1] = L["in the mail %d"]:format(line.fromMail) end
		if line.unvalued then parts[#parts + 1] = L["no price: counted 0"] end
		if line.short and line.unchecked then
			parts[#parts + 1] = L["search failed %d"]:format(line.buy)
		elseif line.short then
			parts[#parts + 1] = L["missing %d"]:format(line.buy)
		elseif line.source == "ah" then
			parts[#parts + 1] = L["buy %d"]:format(line.quantity)
		elseif line.source == "vendor" then
			parts[#parts + 1] = L["buy at a vendor %d"]:format(line.buy)
			if line.unpriced then
				parts[#parts + 1] = L["price unknown"]
			elseif line.estimated then
				parts[#parts + 1] = L["estimated"]
			end
		elseif line.source == "smelt" then
			local made = line.crafts * (line.recipe.count or 1)
			local text = L["%s %d (%s)"]:format(MakeVerb(line.recipe), made, line.recipe.name or "?")
			if (line.spare or 0) > 0 then text = text .. " " .. L["%d spare"]:format(line.spare) end
			parts[#parts + 1] = text
		end
		return table.concat(parts, " · ")
	end

	-- What to do after buying, in order: get from the bank, buy (the Sniper,
	-- a vendor), smelt or make first, craft. One line per step.
	function Crafting.Steps(plan, recipe)
		local bank, mailbox, vendor, made = {}, {}, {}, {}
		local function Walk(line)
			local name = line.name or CoreItemName(line.id)
			if (line.fromBank or 0) > 0 then bank[#bank + 1] = ("%d × %s"):format(line.fromBank, name) end
			if (line.fromMail or 0) > 0 then mailbox[#mailbox + 1] = ("%d × %s"):format(line.fromMail, name) end
			if line.source == "vendor" and line.buy > 0 then vendor[#vendor + 1] = ("%d × %s"):format(line.buy, name) end
			for _, sub in ipairs(line.sub or {}) do Walk(sub) end
			if line.source == "smelt" then
				made[#made + 1] = ("%s %d × %s"):format(MakeVerb(line.recipe), line.crafts * (line.recipe.count or 1), name)
			end
		end
		for _, line in ipairs(plan and plan.materials or {}) do Walk(line) end
		local orders = CP.Orders(plan)
		local steps = {}
		if #mailbox > 0 then steps[#steps + 1] = L["Get from the mail: %s"]:format(table.concat(mailbox, ", ")) end
		if #bank > 0 then steps[#steps + 1] = L["Get from the bank: %s"]:format(table.concat(bank, ", ")) end
		if #orders > 0 then steps[#steps + 1] = L["Buy with the Sniper key"] end
		if #vendor > 0 then steps[#steps + 1] = L["Buy at a vendor: %s"]:format(table.concat(vendor, ", ")) end
		for _, text in ipairs(made) do steps[#steps + 1] = text end
		if plan then
			steps[#steps + 1] = L["Craft %d × %s"]:format(plan.crafts, recipe and (recipe.name or CoreItemName(recipe.result)) or "?")
		end
		return steps
	end

	function Crafting:OnShow()
		-- Bags, prices or options may have changed since the last look. Before
		-- the first check of a session the known recipes show at once, from
		-- the saved prices and marked as not current.
		if self.running then return self:Refresh() end
		if not self.list then self.stale = true end
		if self.list or #self:Recipes() > 0 then self:Evaluate() else self:Refresh() end
	end

	-- Why a recipe is not good, short enough for the ranking's column:
	-- "under 20s each", "margin under 20 %", "no profit", "materials
	-- missing", "soulbound", "no price". Nil for a good recipe.
	local REASON_TEXT = {
		soulbound = E.Key("soulbound"), noprice = E.Key("no price"), short = E.Key("materials missing"),
		loss = E.Key("no profit"), risk = E.Key("loss at top prices"),
		margin = E.Key("margin under %d %%"), gold = E.Key("under %s each"),
		unchecked = E.Key("price not checked"), vendorprice = E.Key("vendor price unknown"),
	}
	function Crafting.ReasonText(entry)
		local reason = entry and entry.status ~= "good" and entry.reason
		local text = reason and REASON_TEXT[reason]
		if not text then return end
		local settings = Crafting.Settings()
		if reason == "margin" then return L[text]:format(settings.minMargin) end
		if reason == "gold" then return L[text]:format(Money(settings.minCopper)) end
		return L[text]
	end
	-- Crafting profit core: end

	---------------------------------------------------------------------------
	-- Crafting Profit page: Check profit, the ranking of the known recipes,
	-- the materials of the selected one, and its buy list for the Sniper.
	---------------------------------------------------------------------------
	local LIMIT_TEXT = {
		max = E.Key("Most crafts reached (option Most crafts per recipe)."),
		material = E.Key("More would run out of listed materials."),
		price = E.Key("More would buy dearer listings and miss your thresholds."),
	}

	local function Faded(text) return text, E:TokenColor("secondary") end

	local function ItemName(itemID)
		return Get(C_Item.GetItemNameByID, itemID) or L["Item %s"]:format(itemID)
	end

	local function ItemIcon(itemID)
		return Get(C_Item.GetItemIconByID, itemID)
	end

	local function Percent(margin)
		if margin == math.huge then return "∞" end
		return ("%d %%"):format(floor(margin + 0.5))
	end

	-- The plan's materials as rows; smelted ones with their ore under them.
	local function MaterialRows(plan)
		local rows = {}
		local function Add(line, depth)
			rows[#rows + 1] = { line = line, depth = depth, itemID = line.id }
			for _, sub in ipairs(line.sub or {}) do Add(sub, depth + 1) end
		end
		for _, line in ipairs(plan and plan.materials or {}) do Add(line, 0) end
		return rows
	end

	function Crafting:Create(frame)
		self.frame = frame
		local check = Button(frame, L["Check profit"], 140, false, "primary")
		check:SetPoint("TOPLEFT", 0, -2)
		check:SetScript("OnClick", function()
			if Crafting.running then Crafting:Stop(L["Profit check canceled."]) else Crafting:Check() end
		end)
		Tooltip(check, L["Check profit"], L["Searches the products and materials of the recipes you know, each once, one after another, while the auction house stays open. It never buys: a buy list goes to the Sniper, where each purchase is a press of yours."])
		self.check = check
		self.state = Grey(Text(frame, 12, "LEFT"))
		self.state:SetPoint("LEFT", check, "RIGHT", 10, 0)
		self.state:SetHeight(28)
		self.state:SetWordWrap(true)
		if self.state.SetMaxLines then self.state:SetMaxLines(2) end
		local use = Kit.Check(frame, L["Use your own materials"],
			L["On: what this character has in its bags and bank is used first (your other characters don't count). Off: the plan counts as if you had nothing, so everything goes on the buy list or to the vendor."],
			function(on)
				M.db.craftOwnUse = on
				if Crafting.list then Crafting:Evaluate() else Crafting:Refresh() end
			end)
		use:SetPoint("TOPRIGHT", -200, -2)
		self.use = use
		local own = Kit.Check(frame, L["Count your own materials as free"],
			L["Off: materials in your bags and bank cost what they would sell for. On: they cost nothing, so the profit looks higher than it is."],
			function(on)
				M.db.craftOwnFree = on
				if Crafting.list then Crafting:Evaluate() end
			end)
		own:SetPoint("TOPRIGHT", use, "TOPLEFT", -210, 0)
		self.own = own
		self.state:SetPoint("RIGHT", own, "LEFT", -8, 0)

		self.ranking = CreateListView(frame, {
			header = true, itemKind = "crafting",
			columns = {
				{ key = "name", title = "Recipe", flex = true, icon = function(entry) return ItemIcon(entry.recipe.result) end,
					text = function(entry) return entry.recipe.name or ItemName(entry.recipe.result) end,
					sort = function(entry) return tostring(entry.recipe.name or ""):lower() end },
				{ title = "Crafts", width = 150, justify = "RIGHT",
					text = function(entry)
						if entry.status == "good" then return tostring(entry.plan.crafts), E:TokenColor("good") end
						return Faded(Crafting.ReasonText(entry) or "")
					end,
					sort = function(entry) return entry.status == "good" and entry.plan.crafts or 0 end },
				{ title = "Cost", width = 100, justify = "RIGHT",
					text = function(entry)
						if not entry.plan then return "" end
						if entry.status ~= "good" then return Faded(Money(entry.plan.cost)) end
						return Money(entry.plan.cost)
					end,
					sort = function(entry) return entry.plan and entry.plan.cost or 0 end },
				{ title = "Revenue", width = 100, justify = "RIGHT",
					text = function(entry)
						if not entry.plan then return "" end
						if entry.status ~= "good" then return Faded(Money(entry.plan.revenue)) end
						return Money(entry.plan.revenue)
					end,
					sort = function(entry) return entry.plan and entry.plan.revenue or 0 end },
				{ title = "Profit", width = 100, justify = "RIGHT",
					text = function(entry)
						if not entry.plan then return "" end
						local profit = entry.plan.profit
						local text = profit < 0 and ("-" .. Money(-profit)) or Money(profit)
						if entry.status ~= "good" then return Faded(text) end
						return text, E:TokenColor("good")
					end,
					sort = function(entry) return entry.status == "good" and entry.plan.profit or -math.huge end },
				{ title = "Margin", width = 60, justify = "RIGHT",
					text = function(entry)
						if not entry.plan then return "" end
						if entry.status ~= "good" then return Faded(Percent(entry.plan.margin)) end
						return Percent(entry.plan.margin)
					end,
					sort = function(entry) return entry.plan and entry.plan.margin or -math.huge end },
				{ title = "Listed", width = 78, justify = "RIGHT",
					text = function(entry) return entry.offers and tostring(entry.offers) or "" end,
					sort = function(entry) return entry.offers or -1 end },
			},
			onClick = function(entry)
				Crafting.selected = entry
				Crafting:SetCrafts(Crafting:Crafts())
			end,
			isSelected = function(entry) return entry == Crafting.selected end,
			onEnter = function(entry, row) Crafting:RecipeTooltip(entry, row) end,
			empty = L["Click Check profit to search the products and materials of the recipes you know."],
		})
		self.ranking:SetPoint("TOPLEFT", 0, -30)
		self.ranking:SetPoint("TOPRIGHT", 0, -30)
		self.ranking:SetHeight(150)

		self.title = Text(frame, 13, "LEFT", true)
		self.title:SetPoint("TOPLEFT", 0, -186)
		-- The auction duration the deposit is counted for (Quick Sell's).
		self.durationButtons = {}
		local previous
		for index = #DURATION_HOURS, 1, -1 do
			local button = Button(frame, L["%d h"]:format(DURATION_HOURS[index]), 44)
			if previous then button:SetPoint("RIGHT", previous, "LEFT", -4, 0) else button:SetPoint("TOPRIGHT", 0, -182) end
			button:SetScript("OnClick", function() Crafting:SetDuration(index) end)
			Tooltip(button, L["Auction duration"], L["The deposit is counted for this duration. It is Quick Sell's duration for this visit too."])
			self.durationButtons[index] = button
			previous = button
		end
		self.durationLabel = Grey(Text(frame, 12, "RIGHT"))
		self.durationLabel:SetPoint("RIGHT", previous, "LEFT", -6, 0)
		self.title:SetPoint("RIGHT", self.durationLabel, "LEFT", -8, 0)
		self.title:SetPoint("RIGHT", 0, 0)
		self.materials = CreateListView(frame, {
			header = true, itemKind = "crafting",
			columns = {
				{ title = "Material", flex = true, icon = function(row) return ItemIcon(row.line.id) end,
					text = function(row)
						local name = row.line.name or ItemName(row.line.id)
						if row.depth > 0 then name = "   " .. name end
						if row.line.short then return name, E:TokenColor("bad") end
						return name
					end },
				{ title = "Need", width = 50, justify = "RIGHT", text = function(row) return tostring(row.line.need) end },
				{ title = "Source", width = 310, text = function(row) return Crafting.SourceText(row.line) end },
				{ title = "Up to", width = 90, justify = "RIGHT",
					text = function(row)
						local unit = row.line.maxUnit or row.line.vendorUnit
						return unit and Money(unit) or ""
					end },
				{ title = "Cost", width = 90, justify = "RIGHT", text = function(row) return Money(row.line.cost) end },
			},
			onEnter = function(row, button)
				GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
				Call(GameTooltip.SetItemByID, GameTooltip, row.line.id)
				local line = row.line
				if line.have > 0 then
					GameTooltip:AddLine(M.db.craftOwnFree and L["Your own: counted as free."]
						or L["Your own: counted at %s, what they would sell for."]:format(Money(line.haveValue)), E:TokenColor("secondary"))
				end
				if line.source == "ah" then
					GameTooltip:AddLine(L["Bought from the cheapest listings up: %s in all, the dearest at %s each."]:format(
						Money(line.buyCost), Money(line.maxUnit)), E:TokenColor("secondary"))
				elseif line.source == "vendor" then
					GameTooltip:AddLine(L["Buy at a vendor: not on the buy list."], E:TokenColor("warn"))
					if line.unpriced then
						GameTooltip:AddLine(L["No vendor price known yet: visit a vendor that sells it once."], E:TokenColor("bad"))
					elseif line.estimated then
						GameTooltip:AddLine(L["No vendor price known yet: the auction price stands in as an estimate."], E:TokenColor("secondary"))
					end
				elseif line.source == "smelt" then
					GameTooltip:AddLine(L["Buying the ore and smelting it costs less than buying the bars."], E:TokenColor("secondary"))
				elseif line.short then
					GameTooltip:AddLine(L["Only %d listed at the auction house."]:format(line.available or 0), E:TokenColor("bad"))
				end
				E:TooltipHint(GameTooltip, { L["Right-click"], M:IsVendorItem(line.id) and L["Buy at the auction house"] or L["Buy at a vendor"] })
				GameTooltip:Show()
			end,
			onClick = function(row, mouse, button)
				if mouse ~= "RightButton" then return end
				local itemID = row.line.id
				Kit.ContextMenu(button, function(_, menu)
					menu:CreateButton(M:IsVendorItem(itemID) and L["Buy at the auction house"] or L["Buy at a vendor"], function()
						Crafting:ToggleVendor(itemID)
					end)
				end)
			end,
			empty = L["Pick a recipe to see its materials."],
		})
		self.materials:SetPoint("TOPLEFT", 0, -204)
		self.materials:SetPoint("BOTTOMRIGHT", 0, 112)

		-- Under the list: the steps after buying (up to two lines), the
		-- crafts picker with how far it pays and the buy list's sums, the
		-- estimate note, then the buttons. Nothing is cut off.
		self.steps = Text(frame, 11, "LEFT")
		self.steps:SetPoint("BOTTOMLEFT", 0, 80)
		self.steps:SetPoint("RIGHT", 0, 0)
		self.steps:SetHeight(28)
		self.steps:SetJustifyV("TOP")
		self.steps:SetWordWrap(true)
		if self.steps.SetMaxLines then self.steps:SetMaxLines(2) end
		local fewer = Button(frame, "-", 24)
		fewer:SetPoint("BOTTOMLEFT", 0, 52)
		fewer:SetScript("OnClick", function() Crafting:SetCrafts(Crafting:Crafts() - 1) end)
		Tooltip(fewer, L["Fewer crafts"], L["The buy list, the materials and the sums are for this number of crafts."])
		self.count = Text(frame, 13, "CENTER", true)
		self.count:SetPoint("LEFT", fewer, "RIGHT", 2, 0)
		self.count:SetWidth(30)
		local more = Button(frame, "+", 24)
		more:SetPoint("LEFT", self.count, "RIGHT", 2, 0)
		more:SetScript("OnClick", function() Crafting:SetCrafts(Crafting:Crafts() + 1) end)
		Tooltip(more, L["More crafts"], L["Up to the most crafts that still make a profit, also at the buy list's highest prices."])
		self.fewer, self.more = fewer, more
		self.summary = Text(frame, 12, "LEFT")
		self.summary:SetPoint("LEFT", more, "RIGHT", 10, 0)
		self.summary:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
		self.summary:SetWordWrap(false)
		self.note = Grey(Text(frame, 11, "LEFT"))
		self.note:SetPoint("BOTTOMLEFT", 0, 36)
		self.note:SetPoint("RIGHT", 0, 0)
		self.note:SetWordWrap(true)
		self.note:SetText(L["Profits are estimates: the auction house doesn't say how much sells."])

		local make = Kit.Button(frame, { text = L["Make buy list"], minWidth = 160, large = true, kind = "primary", size = E.tokens.size.body })
		make:SetPoint("BOTTOMLEFT", 0, 2)
		make:SetScript("OnClick", function() Crafting:MakeBuyList(Crafting.selected) end)
		Tooltip(make, L["Make buy list"], L["Hands the materials to buy at the auction house to the Sniper's buy list, each at most the highest unit price this plan counted with. It replaces the buy list of the plan before. Buy them with the Sniper key or the Sniper tab's button, one press each."])
		self.make = make
		local raise = Kit.Button(frame, { text = L["Raise limit"], minWidth = 100, size = E.tokens.size.body })
		raise:SetPoint("LEFT", make, "RIGHT", 6, 0)
		raise:SetScript("OnClick", function() Crafting:RaiseLimit() end)
		Tooltip(raise, L["Raise limit"], L["Raises the Sniper's gold per session just enough for this buy list."])
		raise:Hide()
		self.raise = raise
		local sniper = Kit.Button(frame, { text = L["To the Sniper"], minWidth = 90, size = E.tokens.size.body })
		sniper:SetPoint("BOTTOMRIGHT", 0, 2)
		sniper:SetScript("OnClick", function() M:ShowPage("Sniper") end)
		self.toSniper = sniper
		local pin = Kit.Button(frame, { text = L["Pin in the planner"], minWidth = 110, size = E.tokens.size.body })
		pin:SetPoint("RIGHT", sniper, "LEFT", -6, 0)
		pin:SetScript("OnClick", function() Crafting:Pin(Crafting.selected) end)
		Tooltip(pin, L["Pin in the planner"], L["Pins the recipe with this number of crafts in the Profession Planner: its tracker shows what to buy and when to craft."])
		self.pin = pin
	end

	function Crafting:RecipeTooltip(entry, row)
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		Call(GameTooltip.SetItemByID, GameTooltip, entry.recipe.result)
		local grey = { E:TokenColor("secondary") }
		local revenue = entry.revenue
		if entry.status == "soulbound" then
			GameTooltip:AddLine(L["Soulbound: it can't be sold at the auction house."], E:TokenColor("bad"))
		elseif entry.status == "noprice" then
			GameTooltip:AddLine(L["No sale price: nobody lists it now and it has no usual price yet."], E:TokenColor("bad"))
		elseif entry.status == "unchecked" then
			GameTooltip:AddLine(L["Price not checked: its search failed or was skipped. Its usual price is only shown; no buy list until a check finds it."], E:TokenColor("warn"))
		end
		local recipe = entry.recipe
		if (recipe.countMax or 0) > (recipe.count or 1) then
			GameTooltip:AddLine(L["Makes %d–%d per craft; counted with %d."]:format(recipe.count or 1, recipe.countMax, recipe.count or 1), E:TokenColor("secondary"))
		end
		if entry.plan and entry.plan.unpriced then
			GameTooltip:AddLine(L["A material marked for a vendor has no price yet: visit a vendor that sells it, or take the mark back (right-click it)."], E:TokenColor("warn"))
		end
		if entry.plan and entry.plan.unvalued then
			GameTooltip:AddLine(L["Some of your own stock has no price at all: counted at 0."], E:TokenColor("warn"))
		end
		if revenue then
			GameTooltip:AddLine(L["Sells at %s each: the lower of the cheapest listing after your undercut (%s) and the usual price (%s)."]:format(
				Money(revenue.price), revenue.quick and Money(revenue.quick) or "-", revenue.usual and Money(revenue.usual) or "-"), unpack(grey))
			local _, estimated = self.Deposit(entry.recipe.result)
			GameTooltip:AddLine(L["Less the house's cut (%d %%)."]:format(floor(revenue.cut * 100 + 0.5)), unpack(grey))
			GameTooltip:AddLine((estimated and L["Deposit about %s each for %d h: back with the sale, lost when the auction runs out."]
				or L["Deposit %s each for %d h: back with the sale, lost when the auction runs out."]):format(Money(revenue.deposit),
				DURATION_HOURS[self.Duration()] or 0), unpack(grey))
			if entry.plan and entry.plan.depositWarn then
				GameTooltip:AddLine(L["One round without a sale eats most of the profit."], E:TokenColor("warn"))
			end
			if revenue.offers then
				GameTooltip:AddLine(L["Listed now by others: %d auctions, %d items."]:format(revenue.offers, revenue.units or 0), unpack(grey))
			else
				GameTooltip:AddLine(L["Not searched in this check."], unpack(grey))
			end
		end
		local plan = entry.plan
		if plan and entry.status == "good" then
			GameTooltip:AddLine(L["%d crafts: %s profit, %s each, %s if every purchase costs its highest price."]:format(plan.crafts,
				Money(plan.profit), Money(floor(plan.perUnit)), Money(plan.worstProfit)), E:TokenColor("good"))
			if entry.limit and LIMIT_TEXT[entry.limit] then GameTooltip:AddLine(L[LIMIT_TEXT[entry.limit]], unpack(grey)) end
		elseif plan and entry.status == "unprofitable" then
			local settings = self.Settings()
			GameTooltip:AddLine(L["Misses your thresholds (%s): at least %d %% margin and %s per item."]:format(
				self.ReasonText(entry) or "", settings.minMargin, Money(settings.minCopper)), E:TokenColor("warn"))
			if entry.anyway then
				GameTooltip:AddLine(L["Still a profit: %d crafts for %s (%s if every purchase costs its highest price). Make buy list anyway buys for them."]:format(
					entry.anyway.crafts, Money(entry.anyway.profit), Money(entry.anyway.worstProfit)), E:TokenColor("secondary"))
			end
		end
		GameTooltip:AddLine(L["An estimate: the auction house doesn't say how much sells."], unpack(grey))
		GameTooltip:Show()
	end

	function Crafting:Refresh()
		if not self.frame then return end
		-- Options changed since the ranking was counted: counted again.
		if self.list and not self.evaluating and not self.running and self.frame:IsVisible()
			and self.list.settingsKey ~= self.SettingsKey() then
			return self:Evaluate()
		end
		self.check:SetText(self.running and L["Cancel"] or L["Check profit"])
		Kit.SetButtonKind(self.check, self.running and "danger" or "primary")
		self.check:SetEnabled(self.running or M:TabsUsable())
		local state
		if self.running then
			local total = #(self.queue or {})
			if self.searching then
				state = L["Searching %d of %d: %s..."]:format(self.index, total, ItemName(self.searching.itemID))
			else
				state = L["Searching %d of %d..."]:format(self.index, total)
			end
		elseif self.list and self.stale then
			state = self.checkedAt and L["As of %s, not current: click Check profit."]:format(date("%H:%M", self.checkedAt))
				or L["Saved prices only, not current: click Check profit."]
		elseif self.list then
			local good = 0
			for _, entry in ipairs(self.list) do if entry.status == "good" then good = good + 1 end end
			state = self.checked and L["%d of %d recipes pay."]:format(good, #self.list)
				or L["Partly checked: %d of %d recipes pay."]:format(good, #self.list)
		elseif #self:Recipes() == 0 then
			state = L["No known recipes yet: open your profession windows once."]
		else
			state = L["Not checked in this visit."]
		end
		self.state:SetText(state)
		local ownUse = M.db.craftOwnUse ~= false
		self.use:SetChecked(ownUse)
		self.own:SetChecked(ownUse and M.db.craftOwnFree and true or false)
		self.own:SetEnabledLook(ownUse)
		self.note:SetText(L["Profits are estimates: the auction house doesn't say how much sells."] .. " "
			.. (ownUse and L["Your bags and bank count, your other characters don't."] or L["Your own materials don't count."]))
		if not self.frame:IsVisible() then return end
		self.ranking:SetItems(self.list or {})
		local entry = self.selected
		local crafts = self:Crafts()
		local chosen, kind = self:Chosen(entry)
		local settings = self.Settings()
		local most = entry and CP.MostChoice(entry, settings) or 0
		-- The materials, the steps and the sums are for the picked crafts.
		local plan = entry and (chosen or (entry.plans and entry.plans[crafts]) or entry.plan)
		if entry then
			local name = entry.recipe.name or ItemName(entry.recipe.result)
			self.title:SetText(plan and L["%s: %d crafts"]:format(name, plan.crafts) or name)
			self.materials:SetItems(MaterialRows(plan))
			self.steps:SetText(plan and table.concat(self.Steps(plan, entry.recipe), "  →  ") or "")
		else
			self.title:SetText(L["Materials"])
			self.materials:SetItems({})
			self.steps:SetText("")
		end
		self.count:SetText(tostring(crafts))
		local duration = self.Duration()
		for index, button in pairs(self.durationButtons) do Kit.SetButtonSelected(button, index == duration) end
		local _, learned = self.DepositRate(duration)
		self.durationLabel:SetText((learned and L["Deposit for %d h:"] or L["Deposit for %d h (estimated):"]):format(DURATION_HOURS[duration] or 0))
		self.fewer:SetEnabled(entry ~= nil and crafts > 1)
		self.more:SetEnabled(entry ~= nil and crafts < most)
		-- How far it pays, then the buy list's sums or why there is none.
		local parts = {}
		if entry and entry.status == "good" then
			parts[#parts + 1] = L["pays up to %d"]:format(entry.plan.crafts)
		elseif entry and entry.anyway then
			parts[#parts + 1] = L["profit up to %d"]:format(entry.anyway.crafts)
		end
		if chosen then
			local orders, total, vendor = CP.Orders(chosen)
			if kind == "anyway" then parts[#parts + 1] = L["misses your thresholds: %s"]:format(self.ReasonText(entry) or CP.Reason(chosen, settings) or "") end
			parts[#parts + 1] = L["buy list: %d items, at most %s"]:format(#orders, Money(total))
			if #vendor > 0 then parts[#parts + 1] = L["%d at a vendor"]:format(#vendor) end
			if chosen.deposit > 0 then
				parts[#parts + 1] = (chosen.depositWarn and L["deposit at risk %s each (most of the profit)"] or L["deposit at risk %s each"]):format(Money(chosen.deposit))
			end
		elseif entry and (self.running or self.evaluating) then
			parts[#parts + 1] = L["wait until the check is done"]
		elseif entry and (self.stale or not self.list or self.list.stale) then
			parts[#parts + 1] = L["check profit first"]
		elseif entry then
			parts[#parts + 1] = L["no buy list: %s"]:format(self.ReasonText(entry) or L["materials missing"])
		end
		if plan and plan.unvalued then parts[#parts + 1] = L["own stock without a price, counted at 0"] end
		local budget = self:Budget()
		if budget and budget.sessionShort > 0 then
			parts[#parts + 1] = L["the Sniper's session limit is %s short"]:format(Money(budget.sessionShort))
		elseif budget and budget.moneyShort > 0 then
			parts[#parts + 1] = L["you carry %s too little gold"]:format(Money(budget.moneyShort))
		end
		self.summary:SetText(table.concat(parts, " · "))
		-- At a loss, with materials missing or while not current both stay grey.
		local label
		if kind == "anyway" then
			label = E:Plural(crafts, "Buy list for %d craft anyway", "Buy list for %d crafts anyway"):format(crafts)
		else
			label = E:Plural(crafts, "Make buy list for %d craft", "Make buy list for %d crafts"):format(crafts)
		end
		self.make:SetText(label)
		Kit.RefitButton(self.make)
		self.make:SetEnabled(chosen ~= nil and M:TabsUsable() or false)
		self.raise:SetShown(budget ~= nil and budget.sessionShort > 0)
		self.pin:SetEnabled(chosen ~= nil)
	end

end

---------------------------------------------------------------------------
-- AH Comparison: what is cheaper at this auction house than it sells for at
-- the other one (your faction's house and the neutral one), and the list
-- of what was bought for the other house (the sums are in
-- Modules/Arbitrage.lua). The rules at the top of this file hold here too:
--   * The ranking starts from the saved prices of both houses (a full scan
--     there once is enough to start). "Check now" is a click: it searches
--     the most promising items once each, one at a time, at most one every
--     compareInterval seconds (at least 2), only while the auction window of
--     that visit stays open, only when the game's throttle is ready and no
--     other search waits. It stops on Cancel, when the window closes and when
--     the module goes off. A full scan is the other source of current
--     listings. The last check at each house is saved and a full scan's
--     listings stay in memory: they count for compareCheckAge minutes, also
--     after the window closed (a check also after a reload).
--   * Nothing here buys, bids, confirms, posts or cancels. "Make buy list"
--     hands the good rows to the Sniper's buy list (M:SetBuyList("arbitrage",
--     ...)), each at most its maxUnit: the Sniper's key and buttons buy them,
--     one press each. "Open in Quick Sell" picks the item in Quick Sell (its
--     price check, as a click on the item); posting stays Quick Sell's click.
--   * No buy list from a ranking that is not current (an earlier visit,
--     listings older than compareCheckAge), while a check runs or while
--     the ranking is counted again: the flag is the list's own. Rows that
--     are not good go on it only when the player picks them; from saved
--     prices only picked rows, with up to the most units (the Sniper's own
--     search buys only what is listed at or under their price).
---------------------------------------------------------------------------
do -- the AH Comparison page's own locals end with its page
	-- AH comparison core: begin
	local AR = E.Arbitrage
	-- Money for a narrow table cell, in the same style: rounded to its two
	-- largest coins (7g 83s, 39s 13c), from 100 gold on to the gold (499g).
	-- Negative sums get a minus. The exact sum belongs in the row's tooltip.
	local function MoneyShort(copper)
		if not copper then return "" end
		copper = floor(copper + 0.5)
		local size = copper < 0 and -copper or copper
		if size >= 1000000 then
			size = floor(size / 10000 + 0.5) * 10000
		elseif size >= 10000 then
			size = floor(size / 100 + 0.5) * 100
		end
		local text = E:FormatMoney(size, M.db and M.db.moneyStyle)
		return copper < 0 and ("-" .. text) or text
	end
	local COMPARE_MIN_INTERVAL = 2    -- seconds between two searches of a check
	local COMPARE_ITEM_WAIT = 10      -- ticks an item the game doesn't know yet may wait before it is skipped
	local COMPARE_STEP = 400          -- saved prices counted per frame
	local COMPARE_ROW_STEP = 100      -- ranking rows counted per frame (each a full evaluation)
	local CLASS_WEAPON, CLASS_ARMOR = 2, 4

	Compare.results = {}   -- [itemID] = Compare.Kept(Crafting.Listings): the running (or last) check's searches
	Compare.record = nil   -- that check as it is saved (Compare:CheckOf)
	Compare.depth = nil    -- { visit, market, at, rows = { [key] = { unit, count, ... } } }: the last full scan (in memory only)
	Compare.list = nil     -- the ranking here -> there (Arbitrage.Rank), nil before the first look
	Compare.reverse = nil  -- the ranking there -> here, from saved prices only
	Compare.picked = {}    -- [key] = true: rows the player picked for the buy list
	Compare.planned = {}   -- [itemID] = { from, to }: the markets of the buy list made
	Compare.view = "buy"   -- "buy" (here -> there), "reverse" (there -> here), "sell" (bought for another house)

	function Compare.Settings()
		local db = M.db
		return AR.Settings({
			minMargin = db.compareMinMargin, minCopper = max(0, tonumber(db.compareMinSilver) or 20) * 100,
			maxQty = db.compareMaxQty, maxListCopper = max(0, tonumber(db.compareMaxGold) or 100) * 10000,
			maxAge = max(1, tonumber(db.compareMaxAge) or 24) * 3600, allowUnsure = db.compareUnsure == true,
			candidates = db.compareCandidates, checkAge = max(1, tonumber(db.compareCheckAge) or 60) * 60,
		})
	end

	-- What a ranking was counted with: a ranking counted with other options
	-- (changed on the options page, another profile) makes no buy list and
	-- is counted again.
	function Compare.SettingsKey(settings)
		settings = settings or Compare.Settings()
		return table.concat({ settings.minMargin, settings.minCopper, settings.maxQty, settings.maxListCopper, settings.maxAge,
			settings.allowUnsure and 1 or 0, settings.candidates, settings.checkAge }, ":")
	end

	-- A saved price list of a house for the comparison. The neutral house's,
	-- unpacked while the player is at another house, is packed again when
	-- the auction window closes.
	function Compare.DB(market)
		local db = M.Server.View(market)
		if type(market) == "string" and market ~= RealmKey() and market:match(" %- Neutral$") then Compare.unpackedNeutral = market end
		return db
	end

	function Compare.Interval()
		local seconds = M.db.compareInterval
		if type(seconds) ~= "number" or seconds ~= seconds then seconds = COMPARE_MIN_INTERVAL end
		return max(COMPARE_MIN_INTERVAL, seconds)
	end

	-- The tab's saved data: EldoUIDB.auction.arbitrage.
	function Compare.Arb()
		local store = Store()
		store.arbitrage = type(store.arbitrage) == "table" and store.arbitrage or {}
		return store.arbitrage
	end

	-- The last check at each house is saved (arbitrage.checks[market] = { at
	-- (its start), done (its end), complete (it ran to the end), items =
	-- { [itemID] = { rows, offers, units, lowest, at } } }), so a closed
	-- window or a reload doesn't lose it. Its listings count while it is no
	-- older than compareCheckAge minutes. any: also an older one.
	function Compare:CheckOf(market, any)
		local checks = self.Arb().checks
		local record = type(checks) == "table" and market and checks[market]
		if type(record) ~= "table" or type(record.at) ~= "number" or type(record.items) ~= "table" then return end
		if any or time() - record.at <= self.Settings().checkAge then return record end
	end

	-- A search's listings as a check keeps them: the cheapest rows up to the
	-- largest most units per item (1000 units; item auctions are a unit
	-- each), so the saved check stays small.
	local KEEP_UNITS, KEEP_ROWS = 1000, 1000
	function Compare.Kept(found)
		local rows, units = {}, 0
		for _, row in ipairs(found.rows or {}) do
			if units >= KEEP_UNITS or #rows >= KEEP_ROWS then break end
			rows[#rows + 1] = { unit = row.unit, quantity = row.quantity, whole = row.whole }
			units = units + (row.quantity or 0)
		end
		return { rows = rows, offers = found.offers, units = found.units, lowest = found.lowest, at = found.at }
	end

	-- Units of each item the Sniper bought from this tab's buy lists since
	-- the listings at a house were last read (arbitrage.already[market] =
	-- { [itemID] = units }): a new buy list counts them against the most
	-- units per item, also after the window closed or a reload.
	-- { [itemID] = units } the Sniper bought from this tab's buy lists at
	-- `market` that still count against the most units per item: until the
	-- item's listings are read again (NewListings), and at most the check
	-- age after the last purchase (arb.alreadyAt), so a pick from saved
	-- prices isn't blocked days later. Older counts are dropped.
	function Compare:Already(market)
		local arb = self.Arb()
		local units = type(arb.already) == "table" and market and arb.already[market]
		if type(units) ~= "table" then return {} end
		local times = type(arb.alreadyAt) == "table" and type(arb.alreadyAt[market]) == "table" and arb.alreadyAt[market] or {}
		local age, now, out = self.Settings().checkAge, time(), {}
		for itemID, count in pairs(units) do
			local at = times[itemID]
			if type(count) == "number" and count > 0 and type(at) == "number" and now - at <= age then
				out[itemID] = count
			else
				units[itemID], times[itemID] = nil, nil
			end
		end
		return out
	end

	-- New listings at a house: what was bought before is in them, so it
	-- counts no more. itemID: that item's (a check's search answered); nil:
	-- every item's (a full scan was read). An item a new check has not
	-- searched yet keeps its count: its rows still come from older listings.
	function Compare:NewListings(market, itemID)
		local arb = self.Arb()
		if not market then return end
		for _, map in ipairs({ arb.already, arb.alreadyAt }) do
			if type(map) == "table" then
				if itemID == nil then
					map[market] = nil
				elseif type(map[market]) == "table" then
					map[market][itemID] = nil
				end
			end
		end
	end

	-- The listings a ranking was counted with are all still current: a
	-- check or full scan at its house, and none of the listings its rows
	-- took (list.oldest) older than the check age. A ranking from saved
	-- prices only took no listings: nothing of it grows old.
	function Compare:Current(list)
		if list.source == nil and list.oldest == nil then return true end
		if self:Source(list.market) == nil then return false end
		return not list.oldest or time() - list.oldest <= self.Settings().checkAge
	end

	-- The two markets of this visit: { here, there, hereKind, thereKind }.
	-- Nil away from the auction house or when its faction can't be read.
	function Compare.Markets()
		local hereKind, thereKind = M.Houses()
		if not hereKind then return end
		local here, there = M.MarketOf(hereKind), M.MarketOf(thereKind)
		if not here or not there then return end
		return { here = here, there = there, hereKind = hereKind, thereKind = thereKind }
	end

	-- A saved price as Arbitrage reads it: { lowest, usual, days, at, units }.
	function Compare.Info(db, key)
		local record = db and db[key]
		if IsSecret(record) or type(record) ~= "table" or not IsPrice(record.l) then return end
		local history = PriceHistory(record)
		local units = tonumber(record.n)
		return { lowest = record.l, usual = history and history.usual, days = history and history.count or 0,
			at = type(record.t) == "number" and record.t or nil, units = units }
	end

	-- The deposit of one unit at a house kind ("faction" or "Neutral"): the
	-- game's own for a commodity at this house, else the vendor price times
	-- that house's share (learned or estimated). Second value: an estimate.
	function Compare.Deposit(itemID, houseKind)
		if houseKind == M.House() then return Crafting.Deposit(itemID) end
		local sell = tonumber((select(11, E.PlainCallEach(C_Item.GetItemInfo, itemID)))) or 0
		local rate, learned = Crafting.DepositRate(Crafting.Duration(), houseKind)
		return math.ceil(sell * rate), not learned
	end

	-- What Arbitrage reads for a sale at the house of `kind`.
	function Compare:Context(kind)
		local houseKind = kind == "Neutral" and "Neutral" or "faction"
		return {
			now = time(), settings = self.Settings(), cut = AR.Cut(kind),
			undercut = function(price, itemID) return Undercut(price, itemID) end,
			deposit = function(itemID) return (Compare.Deposit(itemID, houseKind)) end,
		}
	end

	-- One price key stands for every suffix and level of a weapon or armor.
	function Compare.Variants(itemID)
		local classID = select(6, E.PlainCallEach(C_Item.GetItemInfoInstant, itemID))
		return classID == CLASS_WEAPON or classID == CLASS_ARMOR
	end

	function Compare.Name(itemID)
		return Get(C_Item.GetItemNameByID, itemID) or L["Item %s"]:format(itemID)
	end

	-- A ranking row's name: the game's as soon as it knows the item (the
	-- row keeps it, for sorting and the buy list); until then "Item 12345",
	-- and the game is asked for the item once.
	function Compare:ItemName(item)
		local name = Get(C_Item.GetItemNameByID, item.itemID)
		if type(name) == "string" and name ~= "" then
			item.name = name
			return name
		end
		self.namePending = self.namePending or {}
		if not self.namePending[item.itemID] then
			self.namePending[item.itemID] = true
			Call(C_Item.RequestLoadItemDataByID, item.itemID)
		end
		return item.name
	end

	-- GET_ITEM_INFO_RECEIVED or ITEM_DATA_LOAD_RESULT: a name a shown row
	-- waits for. Names that arrive together repaint the list once; a name
	-- still missing then is asked for again.
	function Compare:OnItemInfo(itemID)
		local pending = self.namePending
		if not (pending and pending[itemID]) then return end
		pending[itemID] = nil
		if self.nameQueued then return end
		self.nameQueued = true
		C_Timer.After(0.2, function()
			self.nameQueued = nil
			if self.ranking and self.ranking:IsVisible() then self.ranking:Refresh() end
		end)
	end

	-- A full scan's other sellers' listings ({ unit, count, ... }) as
	-- Crafting Profit's rows: commodities by the unit, items one unit at a
	-- time (a stack of several is competition, never bought).
	function Compare.DepthListings(flat, commodity)
		local list = {}
		for index = 1, #(flat or {}), 2 do list[#list + 1] = { price = flat[index], quantity = flat[index + 1] } end
		table.sort(list, function(a, b) return a.price < b.price end)
		return Crafting.Listings(list, commodity)
	end

	-- A full scan starts at this house: the keys whose listings it keeps for
	-- this visit (the items with a price at the other house). Nil elsewhere.
	function Compare:DepthKeys(market)
		local markets = self.Markets()
		if not markets or market ~= markets.here then return end
		return self.DB(markets.there)
	end

	-- A whole full scan of this visit was read.
	function Compare:OnScanDepth(market, rows)
		local markets = self.Markets()
		if not markets or market ~= markets.here then return end
		self.depth = { visit = M.Visit(), market = market, at = time(), rows = rows }
		self:NewListings(market)
		self.stale = false
		if self.frame then self:Evaluate() end
	end

	-- The last full scan at this house while it is current, or nil. It stays
	-- in memory after the window closed (not after a reload).
	function Compare:ScanHere(market)
		local depth = self.depth
		if depth and depth.market == market and time() - depth.at <= self.Settings().checkAge then return depth end
	end

	-- The current check at this house (Compare:CheckOf): its start, or nil.
	function Compare:CheckHere(market)
		local record = self:CheckOf(market)
		return record and record.at
	end

	-- What was read at this house, for the status line: "check" (a current
	-- check, newer than any scan), "scan" or nil (saved prices only).
	function Compare:Source(market)
		local depth, check = self:ScanHere(market), self:CheckHere(market)
		if check and (not depth or check >= depth.at) then return "check" end
		if depth then return "scan" end
	end

	-- This house's side of one item: { rows, lowest, offers, units, checked }.
	-- Each item takes the newer of the current listings at this house: its
	-- search in the check, or the full scan (where an item the scan did not
	-- see has nothing listed). An item neither read stays on saved prices.
	function Compare:Here(itemID, market, saved)
		local depth = self:ScanHere(market)
		local record = self:CheckOf(market)
		local found, read = record and record.items[itemID] or nil, record and record.at
		if found and depth and (found.at or 0) < depth.at then found = nil end
		if not found and depth then
			local target = M.SearchTargetFor(itemID)
			found, read = self.DepthListings(depth.rows[itemID], target and target.commodity), depth.at
		end
		-- read: when those listings were read (the check's start, the scan's
		-- end); the ranking is current only while all of them are.
		if found then
			return { rows = found.rows, lowest = found.lowest, offers = found.offers, units = found.units, checked = true, read = read }
		end
		-- Not in the current listings (or its search failed): the saved
		-- lowest price stands in, as an estimate, on a buy list only when picked.
		if not saved then return { rows = {}, checked = false } end
		return { rows = { { unit = saved.lowest, quantity = max(1, saved.units or 1) } }, lowest = saved.lowest,
			units = saved.units, checked = false }
	end

	-- The rankings from the saved prices of both houses and this visit's
	-- listings. COMPARE_STEP saved prices are counted per frame, so a large
	-- price list never stalls the game (the old ranking stays until the new
	-- one is done). Also the overview: items with a price and the newest one.
	function Compare:Evaluate()
		-- The window closed in an earlier visit: this one counts afresh.
		if self.stale and self.closedVisit ~= M.Visit() then self.stale = false end
		local markets = self.Markets()
		if not markets then
			self.evaluating, self.list, self.reverse, self.overview = nil, nil, nil, nil
			return self:Refresh()
		end
		local hereDB, thereDB = self.DB(markets.here), self.DB(markets.there)
		local settings = self.Settings()
		local sellThere, sellHere = self:Context(markets.thereKind), self:Context(markets.hereKind)
		local source = self:Source(markets.here)
		local stale = self.stale and true or false
		local visit = M.Visit()
		local token = {}
		self.evaluating = token
		local keys, seen = {}, {}
		for _, key in ipairs(M.Server.Keys(markets.here)) do keys[#keys + 1] = key; seen[key] = true end
		for _, key in ipairs(M.Server.Keys(markets.there)) do
			if not seen[key] then keys[#keys + 1] = key end
		end
		local overview = { here = { items = 0 }, there = { items = 0 } }
		local forward, backward = {}, {}
		local index = 0
		local function Count(side, info)
			if not info then return end
			side.items = side.items + 1
			if info.at and (not side.newest or info.at > side.newest) then side.newest = info.at end
		end
		-- The rows: every item with a profit at the saved prices, the most
		-- promising first (Check now searches the first `candidates` of
		-- them), also counted COMPARE_STEP per frame. Then the two lists.
		local function Ordered(list)
			table.sort(list, function(a, b)
				if a.score ~= b.score then return a.score > b.score end
				return a.key < b.key
			end)
			local out = {}
			for at = 1, #list do out[at] = list[at].key end
			return out
		end
		local function Finish(results, reversed)
			self.evaluating = nil
			local list = AR.Sort(results)
			list.stale, list.visit, list.market, list.there, list.source = stale, visit, markets.here, markets.there, source
			list.settingsKey = self.SettingsKey(settings)
			for _, result in ipairs(list) do
				local read = result.item.here.read
				if read and (not list.oldest or read < list.oldest) then list.oldest = read end
			end
			self.reverse = AR.Sort(reversed)
			self.overview = overview
			-- Picks belong to this house: at another house the ranking starts
			-- without any. Each pick's units and price are counted again with
			-- its row (AR.Pick), from current listings or saved prices.
			if self.pickedMarket ~= markets.here then wipe(self.picked) end
			self.pickedMarket = markets.here
			-- Picks of rows that are gone or can no longer be bought fall away.
			local pickable = {}
			for _, result in ipairs(list) do if AR.Pickable(result) then pickable[result.item.key] = true end end
			for key in pairs(self.picked) do if not pickable[key] then self.picked[key] = nil end end
			self.list = list
			self:Refresh()
		end
		local function Rows()
			local order = Ordered(forward)
			local candidates = {}
			for at = 1, min(#order, settings.candidates) do candidates[at] = order[at] end
			self.candidates = candidates
			-- A check's items stay in the list also when the saved prices
			-- no longer make them a candidate.
			local wanted, added = {}, {}
			local function Want(itemID)
				if added[itemID] or type(itemID) ~= "number" then return end
				added[itemID] = true
				wanted[#wanted + 1] = itemID
			end
			for _, itemID in ipairs(order) do Want(itemID) end
			local record = self:CheckOf(markets.here)
			if record then for itemID in pairs(record.items) do Want(itemID) end end
			local back = Ordered(backward)
			local results, reversed = {}, {}
			local at, total = 0, #wanted + #back
			local function Next()
				if self.evaluating ~= token then return end
				for _ = 1, COMPARE_ROW_STEP do
					at = at + 1
					if at > total then return Finish(results, reversed) end
					if at <= #wanted then
						local itemID = wanted[at]
						local saved = self.Info(hereDB, itemID)
						results[#results + 1] = AR.Evaluate(sellThere, { key = itemID, itemID = itemID, name = self.Name(itemID),
							variants = self.Variants(itemID), here = self:Here(itemID, markets.here, saved), there = self.Info(thereDB, itemID) })
					else
						local itemID = back[at - #wanted]
						local saved = self.Info(thereDB, itemID)
						reversed[#reversed + 1] = AR.Evaluate(sellHere, { key = itemID, itemID = itemID, name = self.Name(itemID),
							variants = self.Variants(itemID), elsewhere = true,
							here = { rows = { { unit = saved.lowest, quantity = max(1, saved.units or 1) } }, units = saved.units },
							there = self.Info(hereDB, itemID) })
					end
				end
				C_Timer.After(0, Next)
			end
			Next()
		end
		local function Step()
			if self.evaluating ~= token then return end
			for _ = 1, COMPARE_STEP do
				index = index + 1
				local key = keys[index]
				if key == nil then return Rows() end
				local here, there = self.Info(hereDB, key), self.Info(thereDB, key)
				Count(overview.here, here)
				Count(overview.there, there)
				if type(key) == "number" then
					local score = AR.Score(sellThere, key, here, there)
					if score then forward[#forward + 1] = { key = key, score = score } end
					score = AR.Score(sellHere, key, there, here)
					if score then backward[#backward + 1] = { key = key, score = score } end
				end
			end
			C_Timer.After(0, Step)
		end
		Step()
	end

	-- The auction window of the check's visit is still open.
	function Compare:Open()
		local frame = AuctionHouseFrame
		return self.visit == M.Visit() and frame ~= nil and E.PlainCall(frame.IsShown, frame) == true
	end

	-- Check now (a click): the candidates' searches begin with the next tick.
	function Compare:Check()
		if self.running then return end
		if not M:TabsUsable() then
			M:SetStatus(L["Open the auction house to compare."])
			return
		end
		local markets = self.Markets()
		if not markets then
			M:SetStatus(L["This auction house's faction can't be read."])
			return
		end
		if self.evaluating or not self.candidates then
			M:SetStatus(L["Still counting the saved prices. Click again in a moment."])
			return
		end
		if #self.candidates == 0 then
			M:SetStatus(L["Nothing to check: no item is cheaper here than it sells for there at the saved prices."])
			return
		end
		self.queue = {}
		for index, itemID in ipairs(self.candidates) do self.queue[index] = itemID end
		self.index, self.waits, self.retried, self.skipped = 0, {}, {}, 0
		-- The new check replaces the one saved for this house.
		local arb = self.Arb()
		arb.checks = type(arb.checks) == "table" and arb.checks or {}
		local record = { at = time(), items = {} }
		arb.checks[markets.here] = record
		self.record, self.results = record, record.items
		self.running, self.visit, self.nextAt, self.searching, self.checked = true, M.Visit(), 0, nil, nil
		self.checkMarket = markets.here
		self.stale, self.checkedAt = false, nil
		if self.ticker then self.ticker:Cancel() end
		self.ticker = C_Timer.NewTicker(0.5, function() Compare:Tick() end)
		M:SetStatus(L["Checking the candidates..."])
		self:Tick()
		self:Refresh()
	end

	-- Cancel (a click), the window closing, the module going off.
	function Compare:Stop(text)
		if self.ticker then self.ticker:Cancel(); self.ticker = nil end
		local was = self.running
		self.running, self.searching = false, nil
		if was and text then M:SetStatus(text) end
		if was and self.record then self.record.done, self.record.complete = time(), self.checked == true end
		if was and self.index and self.index > 0 then self.checkedAt = time() end
		-- Counted again also when nothing was searched yet: the check that
		-- replaced the saved one makes the ranking before it out of date.
		if was and not self.stale then self:Evaluate() end
		self:Refresh()
	end

	-- The window closes: the ranking on screen is of a closed visit and buys
	-- nothing. The check (saved) and the full scan (in memory) stay: the
	-- next visit counts a new ranking with them while they are current. A
	-- neutral house unpacked for the comparison is packed again.
	function Compare:OnClosed()
		self.stale, self.closedVisit = true, M.Visit()
		self:Stop(L["Check stopped: the auction house closed."])
		-- A ranking being counted ends here.
		self.evaluating = nil
		if self.list then self.list.stale = true end
		-- The buy list holds only at this house in this visit: it ends now,
		-- so the Sniper never buys it at another house or a later visit.
		local orders = M:GetBuyList("arbitrage")
		if orders then
			local bought, wanted = 0, 0
			for _, order in ipairs(orders) do bought, wanted = bought + order.bought, wanted + order.quantity end
			M:SetBuyList("arbitrage", nil)
			M:Print(L["AH Comparison buy list ended: %d of %d bought."]:format(bought, wanted))
		end
		local neutral = self.unpackedNeutral
		self.unpackedNeutral = nil
		if neutral and neutral ~= RealmKey() then ScheduleNeutralPack(neutral) end
	end

	function Compare:Tick()
		if not self.running then return end
		if not self:Open() or self.checkMarket ~= RealmKey() then return self:Stop(L["Check stopped: the auction house closed."]) end
		if self.searching or SearchBusy() or not AHReady() then return end
		if GetTime() < (self.nextAt or 0) then return end
		local itemID = self.queue[self.index + 1]
		if not itemID then
			self.checked = true
			local failed = 0
			for _, id in ipairs(self.candidates or {}) do if not self.results[id] then failed = failed + 1 end end
			return self:Stop(failed > 0 and L["Check done; %d items could not be searched."]:format(failed) or L["Check done."])
		end
		local target = M.SearchTargetFor(itemID)
		if not target or target.commodity == nil then
			-- The game doesn't know the item yet: it gets a few ticks, then it is left out.
			self.waits[itemID] = (self.waits[itemID] or 0) + 1
			Call(C_Item.RequestLoadItemDataByID, itemID)
			if self.waits[itemID] < COMPARE_ITEM_WAIT then return end
			self.index = self.index + 1
			self.skipped = self.skipped + 1
			return self:Refresh()
		end
		self.index = self.index + 1
		self.nextAt = GetTime() + self.Interval()
		self.searching = target
		M:SearchItem(target.itemKey, target.commodity, function(list) Compare:OnResults(target, list) end)
		self:Refresh()
	end

	function Compare:OnResults(target, list)
		if self.searching == target then self.searching = nil end
		if not self.running or not self:Open() then return end
		if list then
			local found = Crafting.Listings(list, target.commodity)
			found.at = time()
			self.results[target.itemID] = self.Kept(found)
			self:NewListings(self.checkMarket, target.itemID)
		elseif not self.retried[target.itemID] then
			-- No answer, or a search of the player's own took its turn: once more at the end.
			self.retried[target.itemID] = true
			self.queue[#self.queue + 1] = target.itemID
		end
		self:Refresh()
	end

	-- A buy list may be made from the ranking: counted in this visit at this
	-- house, its listings (if any) still current, no check running, not
	-- being counted. A ranking from saved prices only makes buy lists of
	-- picked rows: the Sniper searches each before it buys.
	function Compare:Usable()
		local list = self.list
		return list ~= nil and not list.stale and not self.stale and not self.running and not self.evaluating
			and list.visit == M.Visit() and list.market == RealmKey()
			and list.settingsKey == self.SettingsKey() and self:Current(list)
	end

	-- Picks a row for the buy list, or takes the pick back (a click). A row
	-- that is not good may be picked too: AR.Pick says what the buy list
	-- takes of it. One that can't be bought says why.
	function Compare:TogglePick(result)
		if not result then return end
		local key = result.item.key
		if self.picked[key] then
			self.picked[key] = nil
			return self:Refresh()
		end
		local name = self:ItemName(result.item) or L["Item %s"]:format(result.item.itemID)
		if not AR.Pickable(result) then
			M:SetStatus(L["%s can't go on a buy list: %s."]:format(name, self.ReasonText(result) or "-"))
			return
		end
		self.picked[key] = true
		if result.status ~= "good" then
			M:SetStatus(L["%s picked: the buy list takes up to %d, at most %s each."]:format(name, result.pick.quantity, Money(result.pick.maxUnit)))
		end
		self:Refresh()
	end

	-- Nothing picked, and no row of the ranking from current listings: a
	-- buy list needs picks (or a check) first.
	function Compare:PickFirst()
		local list = self.list
		if not list or next(self.picked) then return false end
		for _, result in ipairs(list) do
			if result.item.here and result.item.here.checked then return false end
		end
		return true
	end

	function Compare:Budget()
		local orders = M:GetBuyList("arbitrage")
		if not orders then return end
		local left = 0
		for _, order in ipairs(orders) do left = left + order.maxUnit * max(0, order.quantity - order.bought) end
		return E.CraftProfit.Budget(left, M:SniperRoom())
	end

	-- Make buy list (a click): the good rows (the picked ones, when any are
	-- picked) to the Sniper's buy list, each at most its maxUnit, until the
	-- list's most gold. It replaces the AH Comparison's buy list before.
	function Compare:MakeBuyList()
		if not self:Usable() then return end
		local list = self.list
		local orders, total, skipped = AR.Orders(list, self.Settings(), self.picked, self:Already(list.market))
		if #orders == 0 then
			local text = L["No row pays at your thresholds: no buy list."]
			if self:PickFirst() then
				text = L["No row is checked: click the rows the Sniper should buy, or click Check now."]
			elseif skipped > 0 then
				text = L["No picked row fits your most gold per buy list: raise it under Thresholds."]
			elseif next(self.picked) then
				text = L["The picked rows have their most units per item already: what the Sniper bought of them lately still counts."]
			end
			M:SetStatus(text)
			return self:Refresh()
		end
		for _, order in ipairs(orders) do
			self.planned[order.itemID] = { from = list.market, to = list.there }
		end
		M:SetBuyList("arbitrage", orders, { market = list.market, visit = M.Visit() })
		local budget = self:Budget()
		if budget and budget.sessionShort > 0 then
			M:SetStatus(L["The buy list may cost up to %s, more than the Sniper's session limit still allows (%s short)."]:format(
				Money(total), Money(budget.sessionShort)))
		elseif skipped > 0 then
			M:SetStatus(L["Buy list for the Sniper: %d items, at most %s; %d did not fit your most gold per list."]:format(#orders, Money(total), skipped))
		else
			M:SetStatus(L["Buy list for the Sniper: %d items, at most %s. Buy them with the Sniper key."]:format(#orders, Money(total)))
		end
		self:Refresh()
	end

	-- Raise limit (a click): the Sniper's session gold, just enough.
	function Compare:RaiseLimit()
		local budget = self:Budget()
		if not (budget and budget.raiseTo) then return end
		local gold = M:RaiseSniperLimit(budget.raiseTo)
		M:SetStatus(L["Sniper gold per session is now %s."]:format(Money(gold * 10000)))
		self:Refresh()
	end

	-- What was bought for another house (EldoUIDB.auction.arbitrage.bought):
	-- { { i = itemID, q = units, c = unit cost, f = market bought at, to =
	-- market to sell at, t = time } }.
	-- Kept per character (bought[charKey]): another character's purchases
	-- are not in its bags and are not its to post. The list of the first
	-- version (one for the whole account) goes to the character that logs
	-- in first: it was made on one character in the days before, and that
	-- one most likely plays on.
	function Compare.Bought()
		local store = Store()
		store.arbitrage = type(store.arbitrage) == "table" and store.arbitrage or {}
		local all = type(store.arbitrage.bought) == "table" and store.arbitrage.bought or {}
		store.arbitrage.bought = all
		if all[1] ~= nil then
			local old = {}
			for index = #all, 1, -1 do
				if type(all[index]) == "table" then table.insert(old, 1, all[index]) end
				all[index] = nil
			end
			if type(all[E.charKey]) ~= "table" then all[E.charKey] = old end
		end
		local mine = type(all[E.charKey]) == "table" and all[E.charKey] or {}
		all[E.charKey] = mine
		for _, entry in ipairs(mine) do
			if type(entry.s) ~= "number" then entry.s = (tonumber(entry.c) or 0) * (tonumber(entry.q) or 0) end
		end
		return mine
	end

	-- The Sniper bought (or, a late answer, did not buy after all) units of
	-- an order of the AH Comparison's buy list.
	function M:OnBuyListBought(order, purchase, bought)
		if order.source ~= "arbitrage" then return end
		local plan = Compare.planned[order.itemID]
		if not plan or not Deals.Whole(purchase.quantity, 1) then return end
		local entries = Compare.Bought()
		local total = purchase.total or 0
		-- Purchases from the same listings count against the most units per item.
		local arb = Compare.Arb()
		arb.already = type(arb.already) == "table" and arb.already or {}
		local done = type(arb.already[plan.from]) == "table" and arb.already[plan.from] or {}
		arb.already[plan.from] = done
		arb.alreadyAt = type(arb.alreadyAt) == "table" and arb.alreadyAt or {}
		local times = type(arb.alreadyAt[plan.from]) == "table" and arb.alreadyAt[plan.from] or {}
		arb.alreadyAt[plan.from] = times
		if bought then
			AR.AddBought(entries, order.itemID, purchase.quantity, total, plan.from, plan.to, time())
			done[order.itemID] = (done[order.itemID] or 0) + purchase.quantity
			times[order.itemID] = time()
		else
			-- A purchase that failed after all: its own units and copper go.
			AR.TakeBought(entries, order.itemID, purchase.quantity, plan.to, plan.from, total)
			done[order.itemID] = max(0, (done[order.itemID] or 0) - purchase.quantity)
		end
		Compare:Refresh()
	end

	-- Quick Sell posted units of an item in `market`: they leave the list of
	-- what was bought for that house.
	function Compare:OnPosted(market, key, quantity)
		if not market or type(key) ~= "number" or not Deals.Whole(quantity, 1) then return end
		local store = Store().arbitrage
		if not (type(store) == "table" and type(store.bought) == "table") then return end
		if AR.TakeBought(self.Bought(), key, quantity, market) > 0 then self:Refresh() end
	end

	-- Remove (a click): an entry leaves the list (sold, kept, or posted elsewhere).
	function Compare:RemoveBought(entry)
		local entries = Compare.Bought()
		for index, other in ipairs(entries) do
			if other == entry then table.remove(entries, index) break end
		end
		if self.selectedBought == entry then self.selectedBought = nil end
		self:Refresh()
	end

	-- The rows of the Sell here view: each entry with its plan at the house
	-- it goes to (saved prices there), where its units are (bags, bank,
	-- mail) and whether it is for this house.
	function Compare:SellRows()
		local rows, here = {}, RealmKey()
		local markets = self.Markets()
		for _, entry in ipairs(Compare.Bought()) do
			local kind = type(entry.to) == "string" and entry.to:match(" %- (%a+)$")
			local sale = kind and AR.Sale(self:Context(kind), entry.i, self.Info(self.DB(entry.to), entry.i))
			local have, bags, mail = Crafting.Have(entry.i)
			rows[#rows + 1] = { entry = entry, sale = sale, plan = AR.Planned(entry, sale), here = entry.to == here,
				kind = kind, bags = bags, bank = max(0, have - bags - mail), mail = mail, name = self.Name(entry.i),
				usable = markets ~= nil and entry.to == markets.here }
		end
		table.sort(rows, function(a, b)
			if a.here ~= b.here then return a.here end
			return (a.entry.t or 0) > (b.entry.t or 0)
		end)
		return rows
	end

	-- Open in Quick Sell (a click): the item picked in Quick Sell, which
	-- checks its price as a click on the item does. Nothing is posted.
	function Compare:OpenSell(row)
		if not (row and row.entry and row.entry.to == RealmKey()) then return end
		local itemID = row.entry.i
		M:ShowPage("Selling")
		if M.current ~= "Selling" then return end
		Selling:RebuildGrid()
		local found = sell.byKey and sell.byKey["i" .. itemID]
		if not found then
			for _, entry in ipairs(sell.order or {}) do
				if entry.itemID == itemID then found = entry break end
			end
		end
		if not found then
			M:SetStatus((row.mail or 0) > 0 and L["%s is still in the mail: take it from the mailbox first."]:format(row.name)
				or L["%s is not in your bags."]:format(row.name))
			return
		end
		Selling:SelectEntry(found)
	end

	-- House names for the overview and the lists.
	local HOUSE_NAMES = { Neutral = E.Key("the neutral auction house"), Alliance = E.Key("the Alliance auction house"),
		Horde = E.Key("the Horde auction house") }
	function Compare.HouseName(kind)
		local text = HOUSE_NAMES[kind]
		return text and L[text] or L["the other auction house"]
	end

	-- Why a row is not good, short enough for the list's column.
	local REASON_TEXT = {
		noprice = E.Key("no sale price"), nostock = E.Key("nothing listed to buy"), loss = E.Key("no profit"),
		margin = E.Key("margin under %d %%"), gold = E.Key("under %s each"), unchecked = E.Key("not checked"),
		stale = E.Key("prices there too old"), nobasis = E.Key("no usual price there"), variants = E.Key("weapon or armor: variants"),
		elsewhere = E.Key("buy in the other house"),
	}
	function Compare.ReasonText(result)
		local reason = result and result.reason
		local text = reason and REASON_TEXT[reason]
		if not text then return end
		local settings = Compare.Settings()
		if reason == "margin" then return L[text]:format(settings.minMargin) end
		if reason == "gold" then return L[text]:format(Money(settings.minCopper)) end
		return L[text]
	end

	-- How old: "12 min", "3 h", "2 d".
	function Compare.Age(seconds)
		if not seconds then return "-" end
		if seconds < 3600 then return L["%d min"]:format(floor(seconds / 60)) end
		if seconds < 2 * 86400 then return L["%d h"]:format(floor(seconds / 3600)) end
		return L["%d d"]:format(floor(seconds / 86400))
	end

	-- The overview's lines: both houses, then what to do next.
	function Compare:OverviewLines()
		local markets = self.Markets()
		if not markets then return { L["Open the auction house to compare."] } end
		local store, now = Store(), time()
		local settings = self.Settings()
		local lines = {}
		local overview = self.overview or { here = { items = 0 }, there = { items = 0 } }
		for _, side in ipairs({ { "here", markets.here, markets.hereKind }, { "there", markets.there, markets.thereKind } }) do
			local stats = overview[side[1]]
			local scan = type(store.fullScanInfo) == "table" and store.fullScanInfo[side[2]]
			local parts = { (side[1] == "here" and L["Here, %s"] or L["There, %s"]):format(self.HouseName(side[3])) }
			if stats.items > 0 then
				parts[#parts + 1] = L["%d items with a price, the newest %s old"]:format(stats.items, self.Age(stats.newest and now - stats.newest))
			else
				parts[#parts + 1] = L["no prices yet"]
			end
			if type(scan) == "table" and type(scan.at) == "number" then
				parts[#parts + 1] = (scan.partial and L["last full scan %s ago (not to the end)"] or L["last full scan %s ago"]):format(self.Age(now - scan.at))
			else
				parts[#parts + 1] = L["no full scan yet"]
			end
			lines[#lines + 1] = table.concat(parts, " · ")
		end
		local hint
		local there = overview.there
		if self.evaluating and not self.overview then
			hint = L["Counting the saved prices..."]
		elseif there.items == 0 then
			hint = L["Scan once at %s: its prices are what the comparison sells at."]:format(self.HouseName(markets.thereKind))
		elseif not there.newest or now - there.newest > settings.maxAge then
			hint = L["The prices of %s are older than %d h: scan there again for a buy list."]:format(self.HouseName(markets.thereKind),
				floor(settings.maxAge / 3600))
		elseif overview.here.items == 0 then
			hint = L["No prices here yet: run a full scan."]
		elseif not self:Source(markets.here) then
			hint = L["Saved prices only: click the rows the Sniper should buy, or Check now."]
		end
		if hint then lines[#lines + 1] = hint end
		return lines
	end

	function Compare:OnShow()
		if self.running then return self:Refresh() end
		self:Evaluate()
	end
	-- AH comparison core: end

	---------------------------------------------------------------------------
	-- AH Comparison page: Check now and Full scan, the overview of both
	-- houses, the ranking (here -> there, or there -> here from saved
	-- prices) or what was bought for another house, and the buy list.
	---------------------------------------------------------------------------
	local function Faded(text) return text, E:TokenColor("secondary") end

	local function Percent(margin)
		if margin == nil then return "" end
		if margin == math.huge then return "∞" end
		return ("%d %%"):format(floor(margin + 0.5))
	end

	local function Signed(copper)
		if copper == nil then return "" end
		return copper < 0 and ("-" .. Money(-copper)) or Money(copper)
	end

	-- The competition cell: units others listed at the selling house with
	-- its last price ("-" when that price came without a count). How old
	-- that price is and on how many days it had one: the row's tooltip.
	local function Competition(result)
		local sale = result.sale
		if not sale then return "" end
		return sale.units and Abbreviate(sale.units) or "-"
	end

	-- A ranking cell: faded unless the row is good.
	local function Cell(result, text)
		if result.status ~= "good" then return Faded(text) end
		return text
	end

	-- What the buy list takes of a row picked although it is not good (its
	-- Qty and Profit show that, in the picked color), or nil.
	local function PickedAnyway(result)
		if Compare.view == "buy" and result.status ~= "good" and Compare.picked[result.item.key] then return result.pick end
	end

	function Compare:Create(frame)
		self.frame = frame
		local check = Button(frame, L["Check now"], 120, false, "primary")
		check:SetPoint("TOPLEFT", 0, -2)
		check:SetScript("OnClick", function()
			if Compare.running then Compare:Stop(L["Check canceled."]) else Compare:Check() end
		end)
		Tooltip(check, L["Check now"], L["Searches the most promising items of the ranking once each, one after another, while the auction house stays open. It never buys: a buy list goes to the Sniper, where each purchase is a press of yours."])
		self.check = check
		-- The full scan's listings count as this visit's for the comparison.
		local scan = M:FullScanButton(frame, 130)
		scan:SetPoint("LEFT", check, "RIGHT", 6, 0)
		self.scan = scan
		self.state = Grey(Text(frame, 12, "RIGHT"))
		self.state:SetPoint("TOPRIGHT", 0, -8)
		self.state:SetPoint("LEFT", scan, "RIGHT", 10, 0)
		self.state:SetWordWrap(false)

		self.overviewText = Text(frame, 12, "LEFT")
		self.overviewText:SetPoint("TOPLEFT", 0, -34)
		self.overviewText:SetPoint("RIGHT", 0, 0)
		self.overviewText:SetHeight(44)
		self.overviewText:SetJustifyV("TOP")
		self.overviewText:SetWordWrap(true)
		if self.overviewText.SetMaxLines then self.overviewText:SetMaxLines(3) end

		self.viewButtons = {}
		local previous
		for _, def in ipairs({ { "buy", L["Buy here, sell there"] }, { "reverse", L["Buy there, sell here"] }, { "sell", L["Sell here"] } }) do
			-- As wide as its label (the German ones are long).
			local button = Kit.Button(frame, { text = def[2], minWidth = 110, size = E.tokens.size.body })
			if previous then button:SetPoint("LEFT", previous, "RIGHT", 4, 0) else button:SetPoint("TOPLEFT", 0, -82) end
			button:SetScript("OnClick", function()
				Compare.view = def[1]
				Compare:Refresh()
			end)
			self.viewButtons[def[1]] = button
			previous = button
		end
		Tooltip(self.viewButtons.reverse, L["Buy there, sell here"], L["The other direction, from the saved prices of both houses: what to buy at the other house next time. Never a buy list from here."])
		Tooltip(self.viewButtons.sell, L["Sell here"], L["What the Sniper bought from this tab's buy lists, for the house it goes to: open it in Quick Sell there."])
		-- Thresholds: a panel on the tab (the options window opens only from
		-- its own doors, so a plain click can't open it); Ctrl-click opens
		-- the options page, as the options link does everywhere.
		local options = Kit.Button(frame, { text = L["Thresholds"], minWidth = 90, size = E.tokens.size.body })
		options:SetPoint("TOPRIGHT", 0, -82)
		options:SetScript("OnClick", function(_, mouse)
			if E:IsOptionsLinkClick(options, mouse) then return end
			Compare:ToggleThresholds()
		end)
		Tooltip(options, L["Thresholds"], function(tooltip) Compare:ThresholdsTooltip(tooltip) end)
		E:BindOptionsLink(options, { page = "module:Auction", key = "compareMinMargin" })
		self.options = options
		self.thresholds = Grey(Text(frame, 11, "RIGHT"))
		self.thresholds:SetPoint("RIGHT", options, "LEFT", -8, 0)
		self.thresholds:SetPoint("LEFT", previous, "RIGHT", 8, 0)
		self.thresholds:SetWordWrap(false)
		self.panel = self:CreateThresholds(frame, options)

		-- Sums in the cells are rounded to two coins (MoneyShort) so each
		-- fits its column; the row's tooltip has them exact. 80 fits 99g 99s
		-- in coin icons at the list text size 13 (67 px) and grows with it.
		local function Wide(width) return function() return floor(width * max(13, M.db.fontSize or 13) / 13 + 0.5) end end
		local columns = {
			{ key = "name", title = "Item", flex = true, icon = function(result) return Get(C_Item.GetItemIconByID, result.item.itemID) end,
				text = function(result) return Compare:ItemName(result.item) end,
				sort = function(result) return tostring(result.item.name or ""):lower() end },
			{ title = "Qty", width = 38, justify = "RIGHT", tip = "Units a buy list would buy here: from the cheapest listing up to the highest price that still pays, at most your most units per item.",
				text = function(result)
					local pick = PickedAnyway(result)
					if pick then return tostring(pick.quantity), E:TokenColor("warn") end
					return Cell(result, result.quantity > 0 and tostring(result.quantity) or "")
				end,
				sort = function(result) return result.quantity end },
			{ title = "Buy each", width = Wide(80), justify = "RIGHT", tip = "The price per unit here: the average of the units in the Qty column, or the cheapest listing when none pays.",
				text = function(result) return Cell(result, result.unit and MoneyShort(result.unit) or "") end,
				sort = function(result) return result.unit or math.huge end },
			{ title = "Sells net", width = Wide(80), justify = "RIGHT", tip = "What one unit brings at the other house after its cut.",
				text = function(result) return Cell(result, result.net and MoneyShort(result.net) or "") end,
				sort = function(result) return result.net or 0 end },
			{ title = "Profit each", width = Wide(80), justify = "RIGHT",
				text = function(result) return Cell(result, result.perUnit and MoneyShort(floor(result.perUnit)) or "") end,
				sort = function(result) return result.perUnit or -math.huge end },
			{ title = "Profit", width = Wide(80), justify = "RIGHT", tip = "The profit of all units in the Qty column.",
				text = function(result)
					if result.status == "good" then return MoneyShort(result.profit), E:TokenColor("good") end
					local pick = PickedAnyway(result)
					if pick then return MoneyShort(pick.profit), E:TokenColor("warn") end
					return Faded(result.profit and MoneyShort(result.profit) or "")
				end,
				sort = function(result) return result.status == "good" and result.profit or -math.huge end },
			{ title = "Margin", width = 50, justify = "RIGHT",
				text = function(result) return Cell(result, Percent(result.margin)) end,
				sort = function(result) return result.margin or -math.huge end },
			{ title = "Competition", width = Wide(80), justify = "RIGHT", tip = "Units other sellers list at the other house with its last price. How old that price is: point at the row.",
				text = function(result) return Faded(Competition(result)) end,
				sort = function(result) return result.sale and result.sale.units or math.huge end },
			{ title = "Note", width = 112,
				text = function(result)
					if result.status == "good" then
						return Compare.picked[result.item.key] and L["picked"] or L["pays"], E:TokenColor("good")
					end
					-- Picked although it is not good: the buy list takes it anyway.
					if Compare.view == "buy" and Compare.picked[result.item.key] then return L["picked"], E:TokenColor("warn") end
					return Faded(Compare.ReasonText(result) or "")
				end },
		}
		self.ranking = CreateListView(frame, {
			header = true, itemKind = "compare", columns = columns, separators = true,
			onClick = function(result, _, row)
				if Compare.view ~= "buy" then return end
				Compare:TogglePick(result)
				-- The tooltip under the mouse follows the pick.
				if GameTooltip:IsOwned(row) then Compare:RowTooltip(result, row) end
			end,
			isSelected = function(result) return Compare.view == "buy" and Compare.picked[result.item.key] == true end,
			onEnter = function(result, row) Compare:RowTooltip(result, row) end,
			empty = L["No candidates yet: scan both auction houses once, then click Check now."],
		})
		self.ranking:SetPoint("TOPLEFT", 0, -110)
		self.ranking:SetPoint("BOTTOMRIGHT", 0, 60)

		self.bought = CreateListView(frame, {
			header = true, itemKind = "compare", separators = true,
			columns = {
				{ key = "name", title = "Item", flex = true, icon = function(row) return Get(C_Item.GetItemIconByID, row.entry.i) end,
					text = function(row) if row.here then return row.name end return Faded(row.name) end },
				{ title = "Qty", width = 38, justify = "RIGHT", text = function(row) return tostring(row.entry.q) end },
				{ title = "Paid each", width = Wide(80), justify = "RIGHT", text = function(row) return MoneyShort(row.entry.c) end },
				{ title = "Sell at", width = Wide(80), justify = "RIGHT",
					text = function(row) return row.plan and MoneyShort(row.plan.price) or Faded(L["no price"]) end },
				{ title = "Profit", width = Wide(80), justify = "RIGHT",
					text = function(row)
						if not row.plan then return "" end
						if row.plan.profit > 0 then return MoneyShort(row.plan.profit), E:TokenColor("good") end
						return MoneyShort(row.plan.profit), E:TokenColor("bad")
					end },
				{ title = "Where", width = 150,
					text = function(row)
						local parts = {}
						if row.bags > 0 then parts[#parts + 1] = L["in bags %d"]:format(row.bags) end
						if row.bank > 0 then parts[#parts + 1] = L["in the bank %d"]:format(row.bank) end
						if row.mail > 0 then parts[#parts + 1] = L["in the mail %d"]:format(row.mail) end
						if #parts == 0 then return Faded(L["not with this character"]) end
						return table.concat(parts, " · "), row.mail > 0 and row.bags == 0 and E:TokenColor("warn") or nil
					end },
				{ title = "Goes to", width = 160,
					text = function(row)
						if row.here then return L["here"], E:TokenColor("good") end
						return Faded(Compare.HouseName(row.kind))
					end },
			},
			onClick = function(row)
				Compare.selectedBought = row.entry
				Compare:Refresh()
			end,
			isSelected = function(row) return row.entry == Compare.selectedBought end,
			onEnter = function(row, button)
				GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
				Call(GameTooltip.SetItemByID, GameTooltip, row.entry.i)
				local grey = { E:TokenColor("secondary") }
				GameTooltip:AddLine(L["Bought %d at %s each, %s ago."]:format(row.entry.q, Money(row.entry.c), Compare.Age(time() - (row.entry.t or time()))), unpack(grey))
				if row.plan then
					GameTooltip:AddLine(L["Sells at %s each there: %s after the cut, %s profit each."]:format(Money(row.plan.price),
						Money(row.plan.net), Signed(row.plan.perUnit)), unpack(grey))
				end
				if row.mail > 0 then GameTooltip:AddLine(L["Still in the mail: take it from the mailbox first."], E:TokenColor("warn")) end
				GameTooltip:Show()
			end,
			empty = L["Nothing bought for another house yet."],
		})
		self.bought:SetPoint("TOPLEFT", 0, -110)
		self.bought:SetPoint("BOTTOMRIGHT", 0, 60)

		self.summary = Text(frame, 12, "LEFT")
		self.summary:SetPoint("BOTTOMLEFT", 0, 40)
		self.summary:SetPoint("RIGHT", 0, 0)
		self.summary:SetWordWrap(false)
		self.note = Grey(Text(frame, 11, "LEFT"))
		self.note:SetPoint("BOTTOMLEFT", 0, 26)
		self.note:SetPoint("RIGHT", 0, 0)
		self.note:SetWordWrap(false)

		local make = Kit.Button(frame, { text = L["Make buy list"], minWidth = 160, large = true, kind = "primary", size = E.tokens.size.body })
		make:SetPoint("BOTTOMLEFT", 0, 2)
		make:SetScript("OnClick", function() Compare:MakeBuyList() end)
		Tooltip(make, L["Make buy list"], L["Hands the rows that pay to the Sniper's buy list, each at most the highest unit price that still meets both thresholds; when you picked rows, only those. A picked row that misses the thresholds goes at most at its own price; one from saved prices with up to your most units, as the Sniper's own search finds them. Buy them with the Sniper key or the Sniper tab's button, one press each; they come by mail."])
		self.make = make
		local raise = Kit.Button(frame, { text = L["Raise limit"], minWidth = 100, size = E.tokens.size.body })
		raise:SetPoint("LEFT", make, "RIGHT", 6, 0)
		raise:SetScript("OnClick", function() Compare:RaiseLimit() end)
		Tooltip(raise, L["Raise limit"], L["Raises the Sniper's gold per session just enough for this buy list."])
		raise:Hide()
		self.raise = raise
		local sniper = Kit.Button(frame, { text = L["To the Sniper"], minWidth = 90, size = E.tokens.size.body })
		sniper:SetPoint("BOTTOMRIGHT", 0, 2)
		sniper:SetScript("OnClick", function() M:ShowPage("Sniper") end)
		self.toSniper = sniper
		local open = Kit.Button(frame, { text = L["Open in Quick Sell"], minWidth = 140, large = true, kind = "primary", size = E.tokens.size.body })
		open:SetPoint("BOTTOMLEFT", 0, 2)
		open:SetScript("OnClick", function() Compare:OpenSell(Compare:SelectedSellRow()) end)
		Tooltip(open, L["Open in Quick Sell"], L["Picks the item in Quick Sell and checks its price there. Nothing is posted: Post stays your click."])
		self.openSell = open
		local remove = Kit.Button(frame, { text = L["Remove"], minWidth = 90, size = E.tokens.size.body })
		remove:SetPoint("LEFT", open, "RIGHT", 6, 0)
		remove:SetScript("OnClick", function() Compare:RemoveBought(Compare.selectedBought) end)
		Tooltip(remove, L["Remove"], L["Takes the entry off this list (sold, kept or posted elsewhere). What Quick Sell posts here leaves it by itself."])
		self.remove = remove
	end

	-- The Thresholds panel: the AH Comparison's options that decide which
	-- rows pay and how many units a buy list hands the Sniper, set on the
	-- tab. The same saved values and ranges as on the options page (Auction
	-- House > AH Comparison). Save (or Enter) keeps them and the ranking is
	-- counted again; Cancel (or Esc) closes without a change.
	local THRESHOLD_FIELDS = {
		{ key = "compareMinMargin", label = "Least margin", unit = "%", min = 0, max = 500,
			desc = "A row pays only when its profit is at least this share of what it costs here." },
		{ key = "compareMinSilver", label = "Least profit per unit", unit = "silver", min = 0, max = 100000,
			desc = "A row pays only when each unit earns at least this much silver after the other house's cut (100 silver = 1 gold)." },
		{ key = "compareMaxQty", label = "Most units per item for the Sniper", unit = "units", min = 1, max = 1000,
			desc = "The most units of one item Make buy list hands the Sniper. What the Sniper bought of it from this tab's buy lists counts until its listings are read again, at most for Oldest check results after the purchase." },
		{ key = "compareMaxGold", label = "Most gold per buy list", unit = "gold", min = 1, max = 10000,
			desc = "The most one comparison buy list may cost, each unit at its highest price. Rows that don't fit get fewer units or stay out." },
		{ key = "compareMaxAge", label = "Oldest prices of the other house", unit = "h", min = 1, max = 168,
			desc = "The other house's prices older than this are not current: those rows are only shown, never on a buy list." },
		{ key = "compareCheckAge", label = "Oldest check results", unit = "min", min = 5, max = 1440,
			desc = "A check's listings (and a full scan's) count this long for a buy list, also after the auction house closed; a check also after a reload. Older ones: click Check now." },
	}

	function Compare:CreateThresholds(frame, anchor)
		local panel = CreateFrame("Frame", nil, frame)
		panel:SetSize(420, 70 + #THRESHOLD_FIELDS * 28 + 58)
		panel:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
		panel:SetFrameLevel(frame:GetFrameLevel() + 12)
		panel:EnableMouse(true)
		-- Opaque: the ranking under it would show through.
		E:SetPanelTemplate(panel, false, 1)
		local title = Text(panel, 13, "LEFT", true)
		title:SetPoint("TOPLEFT", 10, -8)
		title:SetPoint("TOPRIGHT", -10, -8)
		title:SetText(L["Thresholds of the AH Comparison"])
		panel.boxes = {}
		local order = {}
		for index, field in ipairs(THRESHOLD_FIELDS) do
			local y = -32 - (index - 1) * 28
			local label = Text(panel, 12, "LEFT")
			label:SetPoint("TOPLEFT", 10, y - 5)
			label:SetPoint("RIGHT", panel, "RIGHT", -136, 0)
			label:SetWordWrap(false)
			label:SetText(L[field.label])
			local box = Input(panel, 70, true)
			box:SetMaxLetters(6)
			box:SetPoint("TOPRIGHT", -60, y)
			Tooltip(box, L[field.label], L[field.desc])
			local unit = Grey(Text(panel, 12, "LEFT"))
			unit:SetPoint("LEFT", box, "RIGHT", 6, 0)
			unit:SetText(field.unit == "%" and "%" or L[field.unit])
			panel.boxes[field.key] = box
			order[index] = box
		end
		local unsure = Kit.Check(panel, L["Also without a sure sale price"],
			L["Off: rows without a usual price at the other house (fewer than 3 days of prices), and weapons and armor (one price for every suffix and level), are only shown. On: they may go on the buy list too."])
		unsure:SetPoint("TOPLEFT", 8, -32 - #THRESHOLD_FIELDS * 28)
		panel.unsure = unsure
		local hint = Grey(Text(panel, 11, "LEFT"))
		hint:SetPoint("TOPLEFT", 10, -32 - #THRESHOLD_FIELDS * 28 - 30)
		hint:SetPoint("RIGHT", panel, "RIGHT", -10, 0)
		hint:SetWordWrap(true)
		hint:SetText(L["Items per check and the check interval: Ctrl-click Thresholds for the options page."])
		local save = Button(panel, L["Save"], 110, false, "primary")
		save:SetPoint("BOTTOMLEFT", 10, 8)
		save:SetScript("OnClick", function() Compare:SaveThresholds() end)
		local cancel = Button(panel, L["Cancel"], 110)
		cancel:SetPoint("LEFT", save, "RIGHT", 6, 0)
		cancel:SetScript("OnClick", function() panel:Hide() end)
		for index, box in ipairs(order) do
			box:SetScript("OnEnterPressed", function() Compare:SaveThresholds() end)
			box:SetScript("OnEscapePressed", function() panel:Hide() end)
			box:SetScript("OnTabPressed", function()
				local step = IsShiftKeyDown() and -1 or 1
				order[(index - 1 + step) % #order + 1]:SetFocus()
			end)
		end
		panel:SetScript("OnHide", function()
			for _, box in ipairs(order) do box:ClearFocus() end
		end)
		-- Another tab or a closed window drops what was typed and not saved.
		frame:HookScript("OnHide", function() panel:Hide() end)
		panel:Hide()
		return panel
	end

	-- The panel with the saved values (a click on Thresholds), or closed.
	function Compare:ToggleThresholds()
		local panel = self.panel
		if not panel then return end
		if panel:IsShown() then return panel:Hide() end
		local db = M.db
		for _, field in ipairs(THRESHOLD_FIELDS) do
			local value = tonumber(db[field.key]) or field.min
			panel.boxes[field.key]:SetText(tostring(floor(value)))
		end
		panel.unsure:SetChecked(db.compareUnsure == true)
		panel:Show()
	end

	-- Save: every box must hold a whole number; each is kept in the
	-- option's range. The ranking is counted again with them (Refresh
	-- sees the changed settings), and an open options window shows them.
	function Compare:SaveThresholds()
		local panel = self.panel
		if not (panel and panel:IsShown()) then return end
		local values = {}
		for _, field in ipairs(THRESHOLD_FIELDS) do
			local box = panel.boxes[field.key]
			local value = tonumber(box:GetText())
			if not value or value ~= floor(value) then
				M:SetStatus(L["Enter a whole number for %s."]:format(L[field.label]))
				box:SetFocus()
				return
			end
			values[field.key] = min(field.max, max(field.min, value))
		end
		for key, value in pairs(values) do M.db[key] = value end
		M.db.compareUnsure = panel.unsure:GetChecked() and true or false
		panel:Hide()
		M:SetStatus(M:GetBuyList("arbitrage") and L["Thresholds saved. The buy list made before keeps its units: make it again to use them."]
			or L["Thresholds saved."])
		if E.RefreshConfig then E:RefreshConfig() end
		self:Refresh()
	end

	-- The Thresholds button's tooltip: every value with its name.
	function Compare:ThresholdsTooltip(tooltip)
		local settings = self.Settings()
		local grey = { E:TokenColor("secondary") }
		local values = {
			compareMinMargin = ("%d %%"):format(settings.minMargin),
			compareMinSilver = Money(settings.minCopper),
			compareMaxQty = tostring(settings.maxQty),
			compareMaxGold = Money(settings.maxListCopper),
			compareMaxAge = L["%d h"]:format(floor(settings.maxAge / 3600)),
			compareCheckAge = L["%d min"]:format(floor(settings.checkAge / 60)),
		}
		for _, field in ipairs(THRESHOLD_FIELDS) do
			tooltip:AddDoubleLine(L[field.label], values[field.key], grey[1], grey[2], grey[3], 1, 1, 1)
		end
		tooltip:AddDoubleLine(L["Also without a sure sale price"], settings.allowUnsure and L["On"] or L["Off"], grey[1], grey[2], grey[3], 1, 1, 1)
		tooltip:AddLine(" ")
		tooltip:AddLine(L["Click to change them here."], grey[1], grey[2], grey[3], true)
	end

	-- The Sell here row of the selected entry (nil when none).
	function Compare:SelectedSellRow()
		for _, row in ipairs(self.sellRows or {}) do
			if row.entry == self.selectedBought then return row end
		end
	end

	function Compare:RowTooltip(result, row)
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		Call(GameTooltip.SetItemByID, GameTooltip, result.item.itemID)
		local grey = { E:TokenColor("secondary") }
		local sale = result.sale
		local settings = self.Settings()
		local checked = result.item.here and result.item.here.checked
		if not checked and not result.item.elsewhere and result.sale then
			GameTooltip:AddLine(L["Not in a current check or full scan: the saved lowest price stands in. The Sniper searches it before it buys."], E:TokenColor("warn"))
		end
		if result.reason == "stale" then
			GameTooltip:AddLine(L["The other house's price is older than %d h: scan there again."]:format(floor(settings.maxAge / 3600)), E:TokenColor("warn"))
		elseif result.reason == "nobasis" then
			GameTooltip:AddLine(L["No usual price on the selling side yet (it needs %d days): the sale price is not sure."]:format(MIN_USUAL_DAYS), E:TokenColor("warn"))
		elseif result.reason == "variants" then
			GameTooltip:AddLine(L["Weapons and armor share one price for every suffix and level: the sale price is not sure."], E:TokenColor("warn"))
		elseif result.reason == "elsewhere" then
			GameTooltip:AddLine(L["Bought at the other house, from its saved prices: take it as a hint for your next visit there."], E:TokenColor("secondary"))
		end
		if result.quantity > 0 and checked then
			GameTooltip:AddLine(L["Buys %d from the cheapest listings up: %s in all, the dearest at %s each."]:format(result.quantity,
				Money(result.cost), Money(result.highest or 0)), unpack(grey))
		end
		if result.offers then
			GameTooltip:AddLine(L["Listed now by others: %d auctions, %d items."]:format(result.offers, result.units or 0), unpack(grey))
		end
		if sale then
			GameTooltip:AddLine(L["Sells at %s each: the lower of the cheapest listing after your undercut (%s) and the usual price (%s)."]:format(
				Money(sale.price), sale.quick and Money(sale.quick) or "-", sale.usual and Money(sale.usual) or "-"), unpack(grey))
			GameTooltip:AddLine(L["Less the house's cut (%d %%)."]:format(floor(sale.cut * 100 + 0.5)), unpack(grey))
			GameTooltip:AddLine(L["Deposit about %s each for %d h: back with the sale, lost when the auction runs out."]:format(
				Money(sale.deposit), DURATION_HOURS[Crafting.Duration()] or 0), unpack(grey))
			if sale.deposit > 0 and result.perUnit and sale.deposit >= 0.5 * max(result.perUnit, 0) then
				GameTooltip:AddLine(L["One round without a sale eats most of the profit."], E:TokenColor("warn"))
			end
			GameTooltip:AddLine(L["Selling side: price %s old, %d days with a price, %s listed by others."]:format(Compare.Age(sale.age),
				sale.days or 0, sale.units and tostring(sale.units) or "?"), unpack(grey))
		end
		if result.maxUnit > 0 then
			GameTooltip:AddLine(L["Pays up to %s each (%d %% margin and %s per unit)."]:format(Money(result.maxUnit), settings.minMargin,
				Money(settings.minCopper)), unpack(grey))
		end
		-- A row that is not good goes on the buy list only when picked.
		local pick = result.pick
		if self.view == "buy" and result.status ~= "good" and pick then
			if self.picked[result.item.key] then
				GameTooltip:AddLine(L["Picked: the buy list takes up to %d, at most %s each."]:format(pick.quantity, Money(pick.maxUnit)), E:TokenColor("warn"))
			else
				GameTooltip:AddLine(L["Click to pick it anyway: the buy list takes up to %d, at most %s each."]:format(pick.quantity, Money(pick.maxUnit)), unpack(grey))
			end
		end
		GameTooltip:AddLine(L["An estimate: the auction house doesn't say how much sells."], unpack(grey))
		GameTooltip:Show()
	end

	function Compare:Refresh()
		if not self.frame then return end
		-- Options changed since the ranking was counted (the options page, a
		-- profile): it is counted again; until then it makes no buy list.
		-- So is one whose check or full scan has grown too old meanwhile.
		if self.list and not self.evaluating and not self.running and self.frame:IsVisible() and not self.stale
			and (self.list.settingsKey ~= self.SettingsKey() or self.list.source and not self:Current(self.list)) then
			return self:Evaluate()
		end
		self.check:SetText(self.running and L["Cancel"] or L["Check now"])
		Kit.SetButtonKind(self.check, self.running and "danger" or "primary")
		self.check:SetEnabled(self.running or (M:TabsUsable() and not self.evaluating and self.candidates ~= nil and #self.candidates > 0))
		M:UpdateScanButton()
		local state
		local list = self.list
		if self.running then
			local total = #(self.queue or {})
			if self.searching then
				state = L["Searching %d of %d: %s..."]:format(self.index, total, self.Name(self.searching.itemID))
			else
				state = L["Searching %d of %d..."]:format(self.index, total)
			end
		elseif self.evaluating then
			state = L["Counting..."]
		elseif list and (list.stale or self.stale) then
			state = self.checkedAt and L["As of %s, not current: click Check now."]:format(date("%H:%M", self.checkedAt))
				or L["Not current: click Check now."]
		elseif list and not list.source then
			local old = not self:CheckOf(list.market) and self:CheckOf(list.market, true)
			state = old and L["The check of %s is older than %d min: click Check now."]:format(date("%H:%M", old.at),
				floor(self.Settings().checkAge / 60)) or L["Saved prices only: pick rows with a click, or click Check now."]
		elseif list then
			-- When the listings were read: the check's start, or the full scan.
			local good = 0
			for _, result in ipairs(list) do if result.status == "good" then good = good + 1 end end
			local record = self:CheckOf(list.market, true)
			if list.source == "scan" then
				state = L["%d of %d pay (full scan of %s)."]:format(good, #list, date("%H:%M", self.depth and self.depth.at or time()))
			elseif record and record.complete then
				state = L["%d of %d pay (check of %s)."]:format(good, #list, date("%H:%M", record.at))
			else
				state = L["Partly checked (%s): %d of %d pay."]:format(record and date("%H:%M", record.at) or "-", good, #list)
			end
		end
		self.state:SetText(state or "")
		self.overviewText:SetText(table.concat(self:OverviewLines(), "\n"))
		local settings = self.Settings()
		-- The thresholds in one line; shorter ones (margin, profit, units;
		-- then margin and units) when the view buttons leave too little room. Point at Thresholds
		-- for all of them with their names.
		local summary = self.thresholds
		summary:SetText(L["%d %% · %s each · up to %d · %s a list · %d h"]:format(settings.minMargin, MoneyShort(settings.minCopper),
			settings.maxQty, MoneyShort(settings.maxListCopper), floor(settings.maxAge / 3600)))
		local room = E.Plain(summary:GetWidth())
		if type(room) == "number" and room > 0 and summary:GetStringWidth() > room then
			summary:SetText(L["%d %% · %s each · up to %d units"]:format(settings.minMargin, MoneyShort(settings.minCopper), settings.maxQty))
			if summary:GetStringWidth() > room then summary:SetText(L["margin %d %% · up to %d units"]:format(settings.minMargin, settings.maxQty)) end
		end
		local sellRows = self:SellRows()
		self.sellRows = sellRows
		local forHere = 0
		for _, row in ipairs(sellRows) do if row.here then forHere = forHere + 1 end end
		self.viewButtons.sell:SetText(forHere > 0 and L["Sell here (%d)"]:format(forHere) or L["Sell here"])
		for name, button in pairs(self.viewButtons) do Kit.SetButtonSelected(button, name == self.view) end
		if not self.frame:IsVisible() then return end
		local selling = self.view == "sell"
		self.ranking:SetShown(not selling)
		self.bought:SetShown(selling)
		for _, button in ipairs({ self.make, self.toSniper }) do button:SetShown(not selling) end
		self.openSell:SetShown(selling)
		self.remove:SetShown(selling)
		local budget = self:Budget()
		self.raise:SetShown(not selling and budget ~= nil and budget.sessionShort > 0)
		if selling then
			self.bought:SetItems(sellRows)
			local row = self:SelectedSellRow()
			self.openSell:SetEnabled(row ~= nil and row.here and M:TabsUsable() or false)
			self.remove:SetEnabled(row ~= nil)
			local parts = {}
			if forHere > 0 then parts[#parts + 1] = L["%d bought for this house"]:format(forHere) end
			if #sellRows > forHere then parts[#parts + 1] = L["%d for the other house"]:format(#sellRows - forHere) end
			if row and row.mail > 0 then parts[#parts + 1] = L["still in the mail: take it from the mailbox first"] end
			self.summary:SetText(table.concat(parts, " · "))
			self.note:SetText(L["Posting stays Quick Sell's click; what it posts here leaves this list."])
			return
		end
		-- A new list is sorted once; a pick or a status change only repaints
		-- (thousands of rows: no sort on every click).
		local items = (self.view == "reverse" and self.reverse or list) or {}
		if self.ranking.items ~= items then self.ranking:SetItems(items) else self.ranking:Refresh() end
		local parts = {}
		local usable = self:Usable()
		local orders, total, skipped = {}, 0, 0
		if usable and self.view == "buy" then
			orders, total, skipped = AR.Orders(list, settings, self.picked, self:Already(list.market))
		end
		if self.view == "reverse" then
			parts[#parts + 1] = L["From the saved prices of both houses: buy these at the other house."]
		elseif usable then
			if #orders > 0 then
				parts[#parts + 1] = (next(self.picked) and L["buy list of the picked rows: %d items, at most %s"] or L["buy list: %d items, at most %s"]):format(#orders, Money(total))
				if skipped > 0 then parts[#parts + 1] = L["%d over your most gold per list"]:format(skipped) end
			elseif self:PickFirst() then
				parts[#parts + 1] = L["click the rows the Sniper should buy"]
			else
				parts[#parts + 1] = L["no row pays at your thresholds"]
			end
		elseif self.evaluating and not self.running then
			parts[#parts + 1] = L["Counting..."]
		elseif self.running then
			parts[#parts + 1] = L["wait until the check is done"]
		elseif list then
			parts[#parts + 1] = L["check now first"]
		end
		if budget and budget.sessionShort > 0 then
			parts[#parts + 1] = L["the Sniper's session limit is %s short"]:format(Money(budget.sessionShort))
		elseif budget and budget.moneyShort > 0 then
			parts[#parts + 1] = L["you carry %s too little gold"]:format(Money(budget.moneyShort))
		end
		self.summary:SetText(table.concat(parts, " · "))
		self.note:SetText(L["Profits are estimates: the auction house doesn't say how much sells. Purchases come by mail; carry them to the other house."])
		self.make:SetEnabled(usable and self.view == "buy" and #orders > 0 and M:TabsUsable() or false)
	end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local function SameAuctionVisit(visit, frame)
	return M.active and auctionVisit == visit and frame and frame == AuctionHouseFrame
		and E.PlainCall(frame.IsShown, frame) == true
end

local itemInfoQueued
local function RefreshNames()
	local visit, frame, profile = auctionVisit, AuctionHouseFrame, M.db
	if not house or itemInfoQueued == visit or not SameAuctionVisit(visit, frame) then return end
	itemInfoQueued = visit
	C_Timer.After(0.2, function()
		if itemInfoQueued == visit then itemInfoQueued = nil end
		if M.db ~= profile or not SameAuctionVisit(visit, frame) then return end
		local pending = false
		for _, entry in ipairs(shop.results) do
			if entry.pending then ResolveEntry(entry); pending = true end
		end
		if pending and shop.done and not Deals.nativePending and Deals.search == shop.dealResults then
			Deals:FinishShopping()
		end
		for _, entry in ipairs(owned.list) do if entry.pending then ResolveEntry(entry) end end
		if M.current == "Shopping" then Shopping:Rebuild() end
		if M.current == "Cancelling" then Cancelling:Refresh() end
	end)
end

-- The auction house closes. Searches and the full scan stop here. The
-- panel and Blizzard's put-away screens wait for the window's own hide
-- when it is still on screen: shown under a hidden window, those screens
-- come back without drawing or asking the server anything, instead of
-- refreshing all at once while the window closes.
function M:OnAuctionHouseClosed()
	auctionVisit = auctionVisit + 1
	local visit = auctionVisit
	self:StopFullScan()
	Deals.search, Deals.nativePending, Deals.nativeSearch, Deals.shoppingSearch, Deals.selected = nil, nil, nil, nil, nil
	Deals.nativeItemSearch = nil
	Shopping:ReleaseVisit()
	local neutralKey = house == "Neutral" and RealmKey()
	house = nil
	if neutralKey then ScheduleNeutralPack(neutralKey) end
	ClearWaiter()
	itemSearch = nil
	Sniper:OnClosed()
	Crafting:OnClosed()
	Compare:OnClosed()
	if Shopping.searchButton then Shopping.searchButton:Enable() end
	if Cancelling.scanButton then Cancelling.scanButton:Enable() end
	local ahf = AuctionHouseFrame
	if not (self.attached and ahf and E.PlainCall(ahf.IsShown, ahf) == true) then
		self:HidePanel()
		return
	end
	-- A window still open a frame later (another addon keeping it up)
	-- gets its screens back the usual way.
	C_Timer.After(0, function()
		if SameAuctionVisit(visit, ahf) then self:HidePanel() end
	end)
end

local AH_EVENTS = {
	AUCTION_HOUSE_SHOW = function()
		auctionVisit = auctionVisit + 1
		local visit, frame, profile = auctionVisit, AuctionHouseFrame, M.db
		M.SetHouse(ReadHouse())
		M:ApplyBlizzard()
		owned.loadedThisVisit = false
		if not M.panel or not Allowed("improve") or not Additions() or E:StandsBack(M, "tabs") then return end
		local function StillOpen()
			return M.db == profile and SameAuctionVisit(visit, frame) and Allowed("improve")
				and Additions() and not E:StandsBack(M, "tabs")
		end
		-- The first visit with EldoUI's tabs: a tour help, once the window
		-- has stayed open a moment.
		if not E.Tour:Seen("auction:tabs") then
			C_Timer.After(1, function()
				if StillOpen() then E.Tour:Offer("auction:tabs") end
			end)
		end
		local tab = M.db.defaultTab
		if pages[tab] then
			-- After Blizzard has opened its own first screen.
			C_Timer.After(0, function()
				if StillOpen() and M.db.defaultTab == tab then M:ShowPage(tab) end
			end)
		end
	end,
	AUCTION_HOUSE_CLOSED = function() M:OnAuctionHouseClosed() end,
	-- Gamepad and mouse interface swap: EldoUI's tabs follow.
	INPUT_DEVICE_INTERFACE_TRANSITION = function() M:UpdateShown() end,
	REPLICATE_ITEM_LIST_UPDATE = function() M:OnReplicateList() end,
	PLAYER_LOGOUT = function() M:FlushPrices() end,
	AUCTION_HOUSE_THROTTLED_SYSTEM_READY = function()
		RunWaiter()
		if M.current == "Selling" then Selling:UpdateDetails() end
	end,
	-- EldoUI's own search, or a search in the game's Buy tab (its prices
	-- are remembered for the tooltips as well).
	AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = function()
		if Shopping.results and shop.current then Shopping:OnBrowseResults()
		else
			local results = Get(AH.GetBrowseResults)
			SaveBrowsePrices(results)
			Deals:OnNativeBrowse(false, results)
		end
	end,
	AUCTION_HOUSE_BROWSE_RESULTS_ADDED = function(added)
		if Shopping.results and shop.current and type(added) == "table" then Shopping:OnBrowseResults(added)
		else
			SaveBrowsePrices(added)
			Deals:OnNativeBrowse(true, added)
		end
	end,
	AUCTION_HOUSE_BROWSE_FAILURE = function()
		Shopping:OnBrowseFailure()
		Deals.nativePending = nil
	end,
	COMMODITY_SEARCH_RESULTS_UPDATED = function(itemID)
		if itemSearch and itemSearch.sent and itemSearch.itemID == itemID then
			FinishItemSearch(CollectCommodity(itemID))
		elseif type(itemID) == "number" and not IsSecret(itemID) then
			SaveLowest(DBKey(itemID), CollectCommodity(itemID))
		end
	end,
	ITEM_SEARCH_RESULTS_UPDATED = function(itemKey)
		if itemSearch and itemSearch.sent and SameItemKey(itemSearch.itemKey, itemKey) then
			FinishItemSearch(CollectItems(itemKey))
		elseif type(itemKey) == "table" and type(itemKey.itemID) == "number" then
			SaveLowest(DBKeyFromItemKey(itemKey), CollectItems(itemKey))
		end
	end,
	OWNED_AUCTIONS_UPDATED = function() Cancelling:Update() end,
	-- The Sniper's purchases: the answers to its own steps only.
	COMMODITY_PRICE_UPDATED = function(unit, total) Sniper:OnPriceUpdated(unit, total) end,
	COMMODITY_PRICE_UNAVAILABLE = function() Sniper:OnQuoteFailed() end,
	COMMODITY_PURCHASE_FAILED = function() Sniper:OnPurchaseFailed(true) end,
	COMMODITY_PURCHASE_SUCCEEDED = function() Sniper:OnPurchased(true) end,
	AUCTION_HOUSE_PURCHASE_COMPLETED = function(auctionID) Sniper:OnPurchased(false, auctionID) end,
	AUCTION_HOUSE_SHOW_ERROR = function(code) Sniper:OnPurchaseFailed(false, code) end,
	ITEM_KEY_ITEM_INFO_RECEIVED = RefreshNames,
	-- The AH Comparison's rows and the website export wait for item names
	-- (cheap when none waits).
	GET_ITEM_INFO_RECEIVED = function(itemID) Compare:OnItemInfo(itemID); M.OnExportItemInfo(itemID) end,
	-- The answer to C_Item.RequestLoadItemDataByID: the item's name may
	-- come only with it (GET_ITEM_INFO_RECEIVED can come first, without).
	ITEM_DATA_LOAD_RESULT = function(itemID) Compare:OnItemInfo(itemID); M.OnExportItemInfo(itemID) end,
	AUCTION_HOUSE_POST_WARNING = function()
		M:SetStatus(L["The game asks you to confirm this post."])
	end,
	AUCTION_CANCELED = function()
		if M.current == "Cancelling" then Cancelling:Refresh() end
	end,
	PLAYER_MONEY = function() M:UpdateMoney() end,
	BAG_UPDATE_DELAYED = function()
		if M.current == "Selling" then Selling:RebuildGrid() end
		if M.current == "Sniper" then Sniper:Refresh() end
	end,
}

---------------------------------------------------------------------------
-- Tooltip: "Auction", "Vendor" and "Disenchant" lines
---------------------------------------------------------------------------
-- Prices go into the shared info area (Modules/Tooltip.lua), with the
-- Tooltip module on or off: the auction price joins the "Value" row and
-- the rest gets its own "Auction" section.
-- How old a saved price is: "seen today", "seen 3 days ago". In the
-- secondary text color, dimmer once it is older than the HISTORY_DAYS the
-- price memory keeps.
-- A last price from the server's scan says so, with its age: "(server,
-- 2 h ago)", in the warning color once it is older than M.Server.OLD.
local function PriceAge(record)
	if not (record and type(record.t) == "number") then return "" end
	local age = max(0, time() - record.t)
	local days = floor(age / 86400)
	local text, color
	if record.server and record.t > time() + M.Server.MD.AHEAD then
		-- The server's scan lies ahead of this PC's clock: one of the clocks is wrong.
		text, color = L["server, ahead of your clock"], E.tokens.text.warn
	elseif record.server then
		text = L["server, %s"]:format(M.AgoText(age))
		color = age > M.Server.OLD and E.tokens.text.warn or E.tokens.text.secondary
	else
		text = days == 0 and L["seen today"] or E:Plural(days, "seen %d day ago", "seen %d days ago"):format(days)
	end
	color = color or (days > HISTORY_DAYS and E.tokens.text.dim or E.tokens.text.secondary)
	return (" |cff%02x%02x%02x(%s)|r"):format(color[1] * 255, color[2] * 255, color[3] * 255, text)
end
M.PriceAge = PriceAge
M.ItemKeyLevel = ItemKeyLevel
M.SetItemKeyTooltip = SetItemKeyTooltip
M.UsesRequiredLevel = UsesRequiredLevel

-- Tooltip prices use the tooltips' shared money format, like every other
-- info row; "Prices as" is for the auction window's own lists.
local function TipMoney(copper, count)
	if not copper then return "" end
	return E:TooltipMoney(floor(copper + 0.5), count)
end

local function TooltipPrice(link, id)
	if not M.active or not M.db.tooltip or IsSecret(id) or IsSecret(link) or E:StandsBack(M, "tooltip") then return end
	return M:GetPrice(DBKeyFromLink(link, id))
end

local function PriceTrend(history)
	if not history.recentLow then return "" end
	local threshold = M.db.trendThreshold
	if not IsPrice(threshold) or threshold > 100 then threshold = DEFAULT_TREND_THRESHOLD end
	local margin = history.usual * threshold / 100
	if history.recentLow - history.usual > margin then return " ↑" end
	if history.usual - history.recentHigh > margin then return " ↓" end
	return ""
end

-- The last price, its age and the usual price share one tooltip row.
local function AuctionPriceText(link, id, count)
	local price, record = TooltipPrice(link, id)
	if not IsPrice(price) then return end
	local text = TipMoney(price, count) .. PriceAge(record)
	local history = M.db.tooltipUsual and PriceHistory(record)
	if not history or not history.usual then return text end
	text = text .. " · " .. E:Plural(history.count, "usual %s over %d day", "usual %s over %d days"):format(TipMoney(history.usual), history.count)
	if M.db.tooltipTrend then text = text .. PriceTrend(history) end
	local cut = M.HouseCut()
	if cut and M.db.tooltipVendorNote and VendorPrice(link or id) > floor(history.usual * (1 - cut)) then
		text = text .. " · " .. L["Sell to a vendor"]
	end
	return text
end

local function WeeklyPrices(link, id)
	if not M.db.tooltipUsual then return end
	local price, record = TooltipPrice(link, id)
	local history = IsPrice(price) and PriceHistory(record)
	if not history then return end
	local prices, any = {}, false
	for index = WEEK_DAYS, 1, -1 do
		local low = history.daily[index]
		prices[#prices + 1] = low and E:FormatMoney(low, "letters") or "-"
		any = any or low ~= nil
	end
	if any then return table.concat(prices, " · ") end
end

local function AuctionValueText(link, id, count)
	local text = AuctionPriceText(link, id, count)
	return text and L["AH %s"]:format(text)
end

local function DisenchantValue(link, id)
	if not M.active or not M.db.tooltipDisenchant or type(M.GetDisenchantValue) ~= "function" then return nil end
	local ok, value = pcall(M.GetDisenchantValue, M, link or id)
	if ok and type(value) == "number" and value > 0 then return value end
end

-- "Craft" line: what the reagents of a remembered recipe cost, and the
-- profit at the saved auction price. Prices only, from your own data.
local function CraftingText(link, id)
	if not M.active or not M.db.tooltipCrafting or not M.db.craftingPrices or IsSecret(id) or type(id) ~= "number" then return nil end
	local cost, complete = M:GetCraftingCost(id)
	if not cost or cost <= 0 then return nil end
	local text = TipMoney(cost) .. (complete and "" or " " .. E:TextHex("secondary") .. "+?|r")
	local value = complete and M:GetPrice(DBKeyFromLink(link, id))
	if value then
		local profit = value - cost
		text = text .. (profit >= 0 and "  " .. E:TextHex("good") .. "+" or "  " .. E:TextHex("bad") .. "-") .. TipMoney(math.abs(profit)) .. "|r"
	end
	return text
end

-- "Pattern" rows: the price server's hints for an item at this auction
-- house (MarketData.Hints), from its look back at its own scans. Text
-- only; nothing acts on them. (Fields of M.Server: no locals left here.)
M.Server.WEEKDAYS = { E.Key("Monday"), E.Key("Tuesday"), E.Key("Wednesday"), E.Key("Thursday"), E.Key("Friday"),
	E.Key("Saturday"), E.Key("Sunday") }
M.Server.SELL_IN = { E.Key("buy here, sell in the Alliance auction house (%d %% of the days)"),
	E.Key("buy here, sell in the Horde auction house (%d %% of the days)"),
	E.Key("buy here, sell in the neutral auction house (%d %% of the days)") }

function M.Server.Hints(id)
	if IsSecret(id) or type(id) ~= "number" or not (M.db and M.db.tooltipHints ~= false and M.Server.On()) then return end
	return M.Server.MD.Hints(RealmKey(), id)
end

function M.Server.HintText(hint)
	local kind, a, b = hint.kind, hint.a, hint.b
	local text
	if kind == 1 then
		text = L["buy on %s, sell on %s"]:format(L[M.Server.WEEKDAYS[a]], L[M.Server.WEEKDAYS[b]])
	elseif kind == 2 then
		text = L["buy around %d:00, sell around %d:00 (Berlin time)"]:format(a, b)
	elseif kind == 3 then
		text = L[M.Server.SELL_IN[a]]:format(b)
	elseif kind == 4 then
		text = L["buy under %d %% of the usual price, sell %d h later"]:format(a, b)
	elseif kind == 5 then
		text = L["most sales between %d:00 and %d:00 (Berlin time)"]:format(a, b % 24)
	end
	if not text then return end
	text = text .. " · " .. (hint.verdict == 1 and L["rated strong"] or L["rated medium"])
	local profit = hint.profit and TipMoney(hint.profit)
	if profit and profit ~= "" then text = text .. " · " .. L["on average %s profit per unit"]:format(profit) end
	return text
end

-- Is a vendor price on this tooltip already? The game's own money line, or
-- the Tooltip module's Value row with its vendor piece.
local function TooltipShowsVendor(tooltip)
	if tooltip and (tooltip.shownMoneyFrames or 0) > 0 then return true end
	local tip = E.modules.Tooltip
	return tip and tip.active and tip.db and tip.db.vendorPrice and E:TooltipSectionShown("value") or false
end

local tooltipHooked = false
local function HookTooltips()
	if tooltipHooked then return end
	tooltipHooked = true
	-- One route, whatever the Tooltip module does: the auction price
	-- joins the shared Value row, the rest is the "Auction" section. Both
	-- show as plain rows while the Tooltip module is off.
	E:RegisterTooltipValue("auction", { order = 20, item = function(_, link, id, count) return AuctionValueText(link, id, count) end })
	E:RegisterTooltipSection("auction", { order = 31, title = "Auction",
		desc = "Auction price (when the Value row is off), vendor price where the tooltip has none, disenchant value, crafting cost and the price server's pattern hints from EldoUI's Auction House module.",
		item = function(tooltip, link, id, add, info)
			if not M.active then return end
			if not E:TooltipSectionShown("value") then
				local text = AuctionPriceText(link, id)
				if text then add(L["Auction"], text) end
			end
			if info and E.Plain(info.shift) then
				local week = WeeklyPrices(link, id)
				if week then add(L["Last 7 days"], week) end
			end
			if M.db.tooltipVendor and not TooltipShowsVendor(tooltip) then
				local vendor = VendorPrice(link or id)
				if vendor > 0 then add(L["Vendor"], TipMoney(vendor)) end
			end
			local value = DisenchantValue(link, id)
			if value then add(L["Disenchant"], TipMoney(value)) end
			local craft = CraftingText(link, id)
			if craft then add(L["Craft"], craft) end
			for _, hint in ipairs(M.Server.Hints(id) or {}) do
				local text = M.Server.HintText(hint)
				if text then add(L["Pattern"], text) end
			end
		end })
end
M.HookTooltips = HookTooltips

---------------------------------------------------------------------------
-- Module
---------------------------------------------------------------------------
function Deals:HookMarketRequests()
	if self.marketHooks or not AH then return end
	self.marketHooks = true
	local function CaptureBrowse()
		if M.active and not self.shoppingSearch then
			self.nativePending, self.nativeSearch = self:NewResults(), nil
		end
	end
	for _, method in ipairs({ "SendBrowseQuery", "SearchForFavorites" }) do
		if type(AH[method]) == "function" then hooksecurefunc(AH, method, CaptureBrowse) end
	end
	local function CaptureItemMarket(key)
		if not M.active then return end
		if itemSearch and itemSearch.sending then
			self.nativeItemSearch = nil
		elseif key then
			self.nativeItemSearch = { key = key, market = RealmKey() }
		else
			self.nativeItemSearch = nil
		end
	end
	local function CaptureItem(itemKey)
		local key = self.ItemKey(itemKey)
		CaptureItemMarket(key and DBKeyFromItemKey(key))
	end
	local function CaptureCommodity(itemID)
		itemID = E.Plain(itemID)
		CaptureItemMarket(self.Whole(itemID, 1) and DBKey(itemID))
	end
	-- Loading more results extends the existing query's cache.
	for _, method in ipairs({ "SendSearchQuery", "SendSellSearchQuery", "RefreshItemSearchResults" }) do
		if type(AH[method]) == "function" then hooksecurefunc(AH, method, CaptureItem) end
	end
	if type(AH.RefreshCommoditySearchResults) == "function" then
		hooksecurefunc(AH, "RefreshCommoditySearchResults", CaptureCommodity)
	end
end

function M:OnEnable()
	if AuctionHouseFrame and AuctionHouseFrame:IsShown() then M.SetHouse(ReadHouse()) end
	-- A commodity quote that is not the Sniper's (Blizzard's Buy tab) drops
	-- the Sniper's open quote; a post-hook, it only reads.
	if not self.quoteHooked and type(AH.StartCommoditiesPurchase) == "function" then
		self.quoteHooked = true
		hooksecurefunc(AH, "StartCommoditiesPurchase", function() if M.active then Sniper:OnQuoteStarted() end end)
	end
	HookTooltips()
	Deals:HookMarketRequests()
	self:LoadMarketData()
	-- Events this client doesn't know are skipped instead of failing.
	local valid = C_EventUtils and C_EventUtils.IsEventValid
	for event, handler in pairs(AH_EVENTS) do
		if not valid or Get(valid, event) ~= false then
			local ok = pcall(self.RegisterEvent, self, event, function(_, _, ...) handler(...) end)
			if not ok then self:UnregisterEvent(event) end
		end
	end
	-- Profession windows: remember recipes for crafting costs.
	for _, event in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE" }) do
		if not valid or Get(valid, event) ~= false then
			pcall(self.RegisterEvent, self, event, function() M:ScanRecipes() end)
		end
	end
	-- An unlearned profession: its known recipes go (at login and on a change).
	if not valid or Get(valid, "SKILL_LINES_CHANGED") ~= false then
		pcall(self.RegisterEvent, self, "SKILL_LINES_CHANGED", function() M:PruneKnown() end)
	end
	C_Timer.After(5, function() if M.active then M:PruneKnown() end end)
	-- Forever loads the modern auction house (Blizzard_AuctionHouseUI) on demand.
	E:OnBlizzardAddOn("Blizzard_AuctionHouseUI", function() M:ApplyBlizzard() end)
	-- The Profession Planner fills a shopping list: redraw the side list.
	local planner = E.modules.ProfessionPlanner
	if planner and type(planner.SendToShopping) == "function" and not self.plannerHooked then
		self.plannerHooked = true
		hooksecurefunc(planner, "SendToShopping", function() if M.active then M:ListsChanged() end end)
	end
	self:UpdateShown()
end

function M:OnDisable()
	auctionVisit = auctionVisit + 1
	ClearWaiter()
	self:StopFullScan()
	M.SetHouse(nil)
	Deals.search, Deals.scan, Deals.nativePending, Deals.nativeSearch, Deals.shoppingSearch = nil, nil, nil, nil, nil
	Deals.nativeItemSearch = nil
	Shopping:ReleaseVisit()
	itemSearch = nil
	Sniper:Stop()
	Crafting:Stop()
	Compare:Stop()
	if Shopping.searchButton then Shopping.searchButton:Enable() end
	self:RestoreBlizzard()
end

function M:OnProfileChanged()
	if not self.db then return end
	self:LoadMarketData()
	if Sniper.ServerChanged then Sniper:ServerChanged() end
	for _, fn in ipairs(themed) do pcall(fn) end
	for text, info in pairs(fontStrings) do ApplyFont(text, info.size, info.header) end
	for _, strip in ipairs(strips) do strip:Repaint() end
	if self.tabs then
		self:FitTabs()
		self:UpdateTabStates(true)
	end
	Shopping:LayoutListButtons()
	if Deals:Live() then Deals:Refresh() end
	for _, view in ipairs(views) do view:Layout() end
	if self.current == "Selling" then
		Selling:LayoutGrid()
		Selling:UpdateDetails()
	end
	Sniper:Refresh()
	-- Rankings counted with the other profile's options: counted again.
	Crafting:Refresh()
	Compare:Refresh()
	if self.current then self:UpdateMoney() end
	self:ApplyBlizzard()
	self:UpdateShown()
end

---------------------------------------------------------------------------
-- Options and style presets
---------------------------------------------------------------------------
function Deals.Qualities()
	local values = { any = L["Any quality"] }
	for quality = 0, 8 do
		local label = _G["ITEM_QUALITY" .. quality .. "_DESC"]
		if not IsSecret(label) and type(label) == "string" then values[quality] = label end
	end
	return values
end

function Deals.Classes()
	local values = { any = L["Any item type"] }
	for _, class in pairs(Enum.ItemClass or {}) do
		local label = E.PlainCall(C_Item.GetItemClassInfo, class)
		if type(label) == "string" and label ~= "" then values[class] = label end
	end
	return values
end

M.options = {
	{ type = "description", label = "Adds Shopping List, Quick Sell, Cancel Undercut and Sniper tabs to the auction house. Every post, purchase and cancel is one click or key press of yours, and so is every search, except the Sniper's while you have it running." },
	{ type = "execute", label = "Open Blizzard UI switches", desc = "Choose here whether EldoUI skins, moves or extends Blizzard's auction window (element \"Auction house\").",
		func = function() E:ToggleConfig("blizzard") end },
	{ type = "header", label = "Selling" },
	{ type = "select", key = "undercutMode", label = "Undercut by", desc = "How the Quick Sell tab lowers the cheapest current price. The price never goes below the vendor price.",
		values = { percent = "A percentage", fixed = "A fixed amount" } },
	{ type = "range", key = "undercutPercent", label = "Undercut percentage", unit = "%", min = 0, max = 50, step = 1, zeroText = "Match",
		desc = "How much below the cheapest current price the Quick Sell tab starts.", hidden = function() return M.db.undercutMode ~= "percent" end },
	{ type = "range", key = "undercutFixed", label = "Undercut amount", unit = "copper", min = 0, max = 10000, step = 1, zeroText = "Match",
		desc = "How much below the cheapest current price the Quick Sell tab starts. 100 copper = 1 silver.", hidden = function() return M.db.undercutMode ~= "fixed" end },
	{ type = "select", key = "duration", label = "Default duration", desc = "The duration the Quick Sell tab starts with.",
		values = { [1] = ("Short (%dh)"):format(DURATION_HOURS[1]), [2] = ("Medium (%dh)"):format(DURATION_HOURS[2]), [3] = ("Long (%dh)"):format(DURATION_HOURS[3]) } },
	{ type = "toggle", key = "rememberPrice", label = "Remember your last price", desc = "Starts from the price you last posted the item at, and uses it when nobody else sells the item." },
	{ type = "range", key = "underprice", label = "Low price warning", unit = "%", min = 0, max = 99, step = 1, zeroText = "Off",
		desc = "Warns in Quick Sell and the game's Sell tab when your unit price is this far below the usual price." },
	{ type = "select", key = "defaultTab", label = "Open the auction house on", desc = "Which tab is shown when you talk to an auctioneer.",
		values = { none = "Blizzard's Buy tab", Shopping = "EldoUI Shopping List", Selling = "EldoUI Quick Sell", Cancelling = "EldoUI Cancel Undercut", Sniper = "EldoUI Sniper",
			Crafting = "EldoUI Crafting Profit", Compare = "EldoUI AH Comparison" } },
	{ type = "header", label = "Deals and watch list" },
	{ type = "range", key = "dealPercent", label = "Minimum percentage saved", unit = "%", min = 0, max = 99, step = 1,
		desc = "How far below the usual price an item must be for Deals to show it." },
	{ type = "range", key = "dealGold", label = "Minimum gold saved", min = 0, max = 1000, step = 1,
		desc = "How much gold a deal must save per item. The percentage minimum also applies." },
	{ type = "select", key = "dealQuality", label = "Deal quality", values = Deals.Qualities,
		desc = "Show deals of a chosen item quality." },
	{ type = "select", key = "dealClass", label = "Deal item type", values = Deals.Classes,
		desc = "Show deals of a chosen item type." },
	{ type = "toggle", key = "dealUsable", label = "Only deals I can use",
		desc = "Show a deal only when the game says you can use the item." },
	{ type = "select", key = "watchAlert", label = "Auction watch alerts", values = { chat = "Chat", toast = "Toast", off = "Off" },
		desc = "How to notify you when a search or scan you started, or the Sniper, finds a watched item at your target price or lower." },
	{ type = "header", label = "Sniper" },
	{ type = "description", label = "The Sniper tab searches the items you tick Snipe for while you have it running and the auction house is open, and lists what lies under each item's price limit. It never buys or posts by itself: each purchase step, each post and each search you start with the key is one click or key press of yours (Key Bindings > AddOns > Sniper: confirm, buy or scan)." },
	{ type = "range", key = "snipeInterval", label = "Sniper search interval", unit = "s", min = 2, max = 60, step = 1,
		desc = "Seconds between two sniper searches. Each search also waits for the game's auction house throttle." },
	{ type = "range", key = "snipePercent", label = "Starting limit", unit = "%", min = 1, max = 100, step = 1,
		desc = "The price limit a new sniper item starts with, as a percentage of its usual price. You can change each item's limit to a fixed price." },
	{ type = "range", key = "snipeSessionGold", label = "Sniper gold per session", min = 1, max = 10000, step = 1,
		desc = "The most gold the Sniper spends in all until you click Reset limits or reload." },
	{ type = "range", key = "snipeLock", label = "Lock for new hits", unit = "s", min = 0, max = 5, step = 0.1, zeroText = "Off",
		desc = "A hit that is new or changed can only be bought this long after it shows, so a press meant as a search never buys it by accident. A press in that time does nothing." },
	{ type = "toggle", key = "snipeSound", label = "Sniper sound", desc = "Plays a sound when the Sniper finds a new hit." },
	{ type = "toggle", key = "snipeFlash", label = "Sniper flash", desc = "Flashes the game's taskbar icon and the Buy button when the Sniper finds a new hit or the price of a purchase is checked." },
	{ type = "select", key = "snipeRelist", label = "Offer to post bought items",
		values = { lowest = "Just under the cheapest listing", usual = "At the usual price", off = "Off" },
		desc = "After a purchase, the Sniper offers to post the item again with Quick Sell's undercut and duration, only while it pays after the house's cut and the deposit." },
	{ type = "header", label = "Crafting Profit" },
	{ type = "description", label = "The Crafting Profit tab ranks the recipes this character knows (open each profession window once) by what they earn at the auction house now. Check profit searches their products and materials once each while the auction house is open. Make buy list hands the materials to the Sniper; nothing is bought without a press of yours." },
	{ type = "range", key = "craftMinMargin", label = "Least margin", unit = "%", min = 0, max = 500, step = 1,
		desc = "A plan is good only when its profit is at least this share of what its materials cost." },
	{ type = "range", key = "craftMinSilver", label = "Least profit per item", unit = "silver", min = 0, max = 100000, softMax = 1000, step = 1,
		desc = "A plan is good only when each crafted item earns at least this much silver after the house's cut and the deposit (100 silver = 1 gold). The box takes up to 1000 gold." },
	{ type = "range", key = "craftMaxCrafts", label = "Most crafts per recipe", min = 1, max = 100, step = 1,
		desc = "The most crafts one plan counts with. Fewer when the listed materials run out or dearer listings would miss the two minimums." },
	{ type = "toggle", key = "craftOwnUse", label = "Use your own materials",
		desc = "On: what this character has in its bags and bank is used first (your other characters don't count). Off: the plan counts as if you had nothing, so everything goes on the buy list or to the vendor." },
	{ type = "toggle", key = "craftOwnFree", label = "Count your own materials as free", dependsOn = "craftOwnUse",
		desc = "Off: materials in your bags and bank cost what they would sell for. On: they cost nothing, so the profit looks higher than it is." },
	{ type = "range", key = "craftInterval", label = "Profit check interval", unit = "s", min = 2, max = 30, step = 1,
		desc = "Seconds between two searches of a profit check. Each search also waits for the game's auction house throttle." },
	{ type = "description", label = function()
		local count = 0
		for _ in pairs(Store().vendorItems) do count = count + 1 end
		return L["Materials marked buy at a vendor: %d."]:format(count)
	end },
	{ type = "execute", confirm = true, label = "Reset vendor marks", desc = "Every material you marked buy at a vendor goes back to the auction house.",
		func = function()
			local count = 0
			for _ in pairs(Store().vendorItems) do count = count + 1 end
			wipe(Store().vendorItems)
			M:Print(L["%d vendor marks reset."]:format(count))
		end },
	{ type = "header", label = "AH Comparison" },
	{ type = "description", label = "The AH Comparison tab compares your faction's auction house with the neutral one (Gadgetzan, Booty Bay, Everlook): what is cheaper here than it sells for there after that house's cut. Scan each house once; Check now searches the best candidates while the auction house is open. Make buy list hands them to the Sniper; nothing is bought without a press of yours. Purchases come by mail and are carried to the other house by hand." },
	{ type = "range", key = "compareMinMargin", label = "Least margin (comparison)", unit = "%", min = 0, max = 500, step = 1,
		desc = "A row pays only when its profit is at least this share of what it costs here." },
	{ type = "range", key = "compareMinSilver", label = "Least profit per unit (comparison)", unit = "silver", min = 0, max = 100000, softMax = 1000, step = 1,
		desc = "A row pays only when each unit earns at least this much silver after the other house's cut (100 silver = 1 gold)." },
	{ type = "range", key = "compareMaxQty", label = "Most units per item", min = 1, max = 1000, softMax = 200, step = 1,
		desc = "The most units of one item a comparison buy list buys." },
	{ type = "range", key = "compareMaxGold", label = "Most gold per buy list", min = 1, max = 10000, softMax = 1000, step = 1,
		desc = "The most one comparison buy list may cost, each unit at its highest price. Rows that don't fit get fewer units or stay out." },
	{ type = "range", key = "compareMaxAge", label = "Oldest prices of the other house", unit = "h", min = 1, max = 168, step = 1,
		desc = "The other house's prices older than this are not current: those rows are only shown, never on a buy list." },
	{ type = "range", key = "compareCheckAge", label = "Oldest check results", unit = "min", min = 5, max = 1440, softMax = 240, step = 1,
		desc = "A check's listings (and a full scan's) count this long for a buy list, also after the auction house closed; a check also after a reload. Older ones: click Check now." },
	{ type = "toggle", key = "compareUnsure", label = "Also without a sure sale price",
		desc = "Off: rows without a usual price at the other house (fewer than 3 days of prices), and weapons and armor (one price for every suffix and level), are only shown. On: they may go on the buy list too." },
	{ type = "range", key = "compareCandidates", label = "Items per check", min = 5, max = 200, step = 1,
		desc = "How many of the most promising items Check now searches. The ranking shows every item with a profit at the saved prices." },
	{ type = "range", key = "compareInterval", label = "Comparison check interval", unit = "s", min = 2, max = 30, step = 1,
		desc = "Seconds between two searches of a check. Each search also waits for the game's auction house throttle." },
	{ type = "header", label = "Prices from the server" },
	{ type = "description", label = "A program on your PC (the uploader of your price website) can write the latest prices of every auction house into the folder EldoUI_MarketData. EldoUI reads them at login and after a /reload, since an addon can't read files or the internet while the game runs. Your own prices stay yours: a price you saw after the server's scan wins, and nothing of the server's is saved. Buying stays one click or key press of yours." },
	{ type = "toggle", key = "marketData", label = "Prices from the server",
		desc = "Uses the server's prices for usual prices, the tooltip, Quick Sell, Crafting Profit, AH Comparison, disenchant values, the gold farm guide and the Sniper. Off: only your own prices count (the memory frees at the next reload)." },
	{ type = "description", label = function() return M.MarketDataStatusText() end },
	{ type = "range", key = "serverDealPercent", label = "Server bargains at most", unit = "%", min = 10, max = 95, step = 1, dependsOn = "marketData",
		desc = "The Sniper's Server bargains list shows items the server's last scan has at or under this share of their usual price." },
	{ type = "range", key = "serverDealDays", label = "Server bargains: days of prices", min = 3, max = 14, step = 1, dependsOn = "marketData",
		desc = "A server bargain needs at least this many daily lows, so a usual price of one odd day doesn't count." },
	{ type = "range", key = "serverDealGold", label = "Server bargains: least usual price", unit = "gold", min = 0, max = 1000, softMax = 100, step = 0.5, dependsOn = "marketData",
		desc = "A server bargain's usual unit price is at least this much gold, so small change stays off the list." },
	{ type = "toggle", key = "tooltipHints", label = "Pattern hints in the tooltip", dependsOn = "marketData",
		desc = "The price server can look back at its scans for patterns: a weekday or hour when an item is cheaper, a house where it sells for more, a dip that came back. Those it rates strong or medium show as Pattern rows in the item's tooltip, for this auction house, up to 14 days after the server's look. Hints only: nothing is bought or sold by them, and a pattern of the past can end." },
	{ type = "header", label = "Tooltip" },
	{ type = "toggle", key = "tooltip", label = "Auction price line",
		disabled = function()
			local standing, _, title = E:StandsBack(M, "tooltip")
			return standing and L["Handled by %s. Type %s to choose."]:format(title, E:Highlight("/eui addons")) or nil
		end, desc = "The last price seen on this realm and faction: from your searches in EldoUI's tabs or the game's Buy tab, and from full scans." },
	{ type = "toggle", key = "tooltipUsual", label = "Usual auction price", dependsOn = "tooltip",
		desc = "Shows the middle price of up to 14 daily lows when at least 3 days have prices. Hold Shift for the last 7 days, oldest first. A dash means no saved price." },
	{ type = "toggle", key = "tooltipTrend", label = "Auction price trend", dependsOn = "tooltipUsual",
		desc = "Shows an arrow when all of the last 3 days are above or below the usual price by more than the chosen percentage." },
	{ type = "range", key = "trendThreshold", label = "Auction trend threshold", dependsOn = "tooltipTrend", unit = "%", min = 1, max = 100, step = 1,
		desc = "How far prices must move above or below the usual price before an arrow appears." },
	{ type = "toggle", key = "tooltipVendorNote", label = "Vendor pays more", dependsOn = "tooltipUsual",
		desc = "Adds a note when a vendor pays more than the usual auction price after the auction house takes its share." },
	{ type = "toggle", key = "tooltipVendor", label = "Vendor price line", desc = "Only when the game or EldoUI's tooltip doesn't show it already." },
	{ type = "toggle", key = "tooltipDisenchant", label = "Disenchant value line", desc = "Expected worth of the materials from disenchanting a green, blue or purple item, at your saved auction prices. Shows only once you have prices for those materials." },
	{ type = "toggle", key = "knownTint", label = "Tint items you already know",
		desc = "Recipes, mounts, pets and toys you already have get a green icon in EldoUI's Shopping results." },
	{ type = "toggle", key = "tooltipCrafting", label = "Crafting cost line", dependsOn = "craftingPrices",
		desc = "For items you can craft: what the reagents cost at your saved auction or vendor prices, and the profit at the item's auction price. Needs Remember recipes (Crafting, below)." },
	{ type = "header", label = "Crafting" },
	{ type = "toggle", key = "craftingPrices", label = "Remember recipes", desc = "While a profession window is open, EldoUI notes which reagents each recipe needs and which recipes this character knows. Used by the crafting cost line, the Crafting list in the Shopping List tab and the Crafting Profit tab." },
	{ type = "execute", confirm = true, label = "Forget recipes", desc = "Clears every remembered recipe.", func = function()
		wipe(Recipes())
		Store().known = nil
		M:Print(L["Recipes forgotten."])
	end },
	{ type = "description", label = "Full scan (Shopping List, Sniper and AH Comparison tabs) asks the auction house for every listing at once. The game allows it once every 15 minutes, and it waits while a Sniper purchase is open." },
	{ type = "toggle", key = "exportScans", label = "Save full scans for a website",
		desc = "Keeps the last whole full scan of each auction house in the saved file: every item with its lowest unit price, units and listings. A program on your PC can send it on to a website of your own; an addon can't send anything itself. The game writes the file at a reload, logout or exit, so after each scan EldoUI offers a reload. About 300 KB per house; off removes it at the next logout." },
	{ type = "header", label = "Look" },
	{ type = "range", unit = "px", key = "rowHeight", label = "Row height", min = 16, max = 28, step = 1, desc = "Height of every list row." },
	{ type = "range", unit = "px", key = "iconSize", label = "Bag icon size (Quick Sell)", min = 26, max = 48, step = 1, desc = "Size of the item icons in the Quick Sell tab." },
	{ type = "range", key = "fontSize", label = "List text size", min = 10, max = 16, step = 1, desc = "Text size in the lists." },
	{ type = "toggle", key = "zebra", label = "Striped rows", desc = "A faint tint on every other row." },
	{ less = true, type = "toggle", key = "headerAccent", label = "Accent-tinted column headers", desc = "Column and group headers in a dark tint of the accent color." },
	{ type = "select", key = "moneyStyle", label = "Prices as", desc = "How prices are written in the auction window. \"Use general setting\" follows Fonts and text > Money; tooltips always do.",
		values = function() return E:MoneyStyleValues(true) end },
	{ type = "header", label = "Window" },
	{ type = "execute", label = "Open Windows", testSafe = true,
		desc = "Blizzard's auction window. Its size, dragging and resets are on the Move windows page; where it opens is its mover in move mode.",
		func = function() E:ToggleConfig("windows") end },
	{ type = "header", label = "Data" },
	{ type = "execute", label = "Clear saved prices", desc = "Forgets every saved auction price for this realm and faction.",
		disabled = function() return RealmKey() == nil end,
		func = function()
			local market = RealmKey()
			if not market then return end
			E:ShowConfirm({ title = L["Clear saved prices"], text = L["Forgets every saved auction price for this realm and faction."],
				accept = L["Clear saved prices"], danger = true, onAccept = function()
					E:RunConfigRow(function()
						if market ~= RealmKey() then return end
						wipe(PriceDB(market))
						M:Print(L["Saved prices cleared."])
					end)
				end })
		end },
	{ type = "description", label = function() return M.SavedPricesText() end },
}

-- Crafting Profit's least profit per item was whole gold (craftMinGold)
-- and is silver now (craftMinSilver, 20 silver to start). A value the
-- player saved moves over in silver (0 stays 0); a profile that never
-- changed it gets the new default.
function M.MigrateCraftMinGold(profile)
	local modules = type(profile) == "table" and type(profile.modules) == "table" and profile.modules
	local own = modules and type(modules.Auction) == "table" and modules.Auction
	if not own or own.craftMinGold == nil then return end
	local gold = tonumber(own.craftMinGold)
	own.craftMinGold = nil
	if gold and gold >= 0 and gold < math.huge and own.craftMinSilver == nil then own.craftMinSilver = math.floor(gold * 100 + 0.5) end
end
E:RegisterProfileMigration(M.MigrateCraftMinGold, "Auction:craftMinSilver", 1)

E:RegisterStyles("Auction", {
	{ key = "Standard", title = "Standard", desc = "Balanced rows and accent headers, with prices in your general money style.",
		settings = { rowHeight = 20, iconSize = 36, fontSize = 13, zebra = true, headerAccent = true, moneyStyle = "general" } },
	{ key = "Compact", title = "Compact", desc = "Short rows and small icons: more results on screen.",
		settings = { rowHeight = 16, iconSize = 30, fontSize = 12, zebra = true, headerAccent = true } },
	{ key = "Large", title = "Large", desc = "Tall rows, big icons and larger text.",
		settings = { rowHeight = 24, iconSize = 44, fontSize = 15, zebra = true, headerAccent = true } },
	{ key = "Clean", title = "Clean", desc = "No stripes, neutral headers, quiet look.",
		settings = { rowHeight = 20, iconSize = 34, fontSize = 13, zebra = false, headerAccent = false } },
	{ key = "Ledger", title = "Ledger", desc = "Trader's ledger: striped rows with prices as colored text.",
		settings = { rowHeight = 18, iconSize = 32, fontSize = 13, zebra = true, headerAccent = false, moneyStyle = "letters" } },
	{ key = "Overview", title = "Overview", desc = "The smallest rows and icons: the most results on screen.",
		settings = { rowHeight = 16, iconSize = 28, fontSize = 12, zebra = true, headerAccent = true } },
})
