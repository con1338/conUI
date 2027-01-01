-- EldoUI Loot Guide: the gold farm guide's sums (package 2 of
-- tools/goldguide/BAUPLAN.md). No page here; package 3 shows them.
--
--   LG.Gold:Rank(opts, fn)        the ranked mobs, fn(result); worked out a
--                                 chunk per frame and never in combat, then
--                                 kept until prices, realm, faction, level,
--                                 the enchanters or the options change
--   LG.Gold:RankNow(opts)         the same at once (tests)
--   LG.Gold:Explain(npc, opts)    the sums behind one mob, for its tooltip
--   LG.Gold:ScanState()           whether this market has prices and when the
--                                 last full scan ran
--   LG.Gold:Invalidate()          forget every sum (new data)
--   LG.Gold:SourceText(source)    the words for a price source
--   LG.Gold:HasData()             whether the loot data has Gold.lua in a
--                                 format this file reads
--   LG.Gold:Mob(npc)              name, levels and rank of a ranked mob,
--                                 also one LD.mobs lacks (the creature page)
--   LG.Gold:Zone(mob)             the zone of a mob's camp (the map API)
--   LG.Gold:Farmed()              your Farming sessions (package 5): per zone
--                                 and the pace factor; LG.Gold:ZoneFarmed(zone)
--                                 one zone's
--   LG.Gold:DropCheck(npc)        what Mob and Loot Info saw against the data
--   LG.Gold.LootChance(LD, mob)   the chance a corpse has any loot (P_beute)
--   LG.Gold:RankFish(opts, fn)    fishing (package 6): the fishing areas by
--                                 gold per hour (RankFishNow at once)
--   LG.Gold:ExplainFish(area, opts) the sums behind one fishing area
--   LG.Gold:FishPace()            your casts per hour (your Fishing sessions,
--                                 else the assumption FISH_CASTS)
--   LG.Gold:FishSkill()           your fishing skill, live, with the bonus
--   LG.Gold:HasFish()             whether the loot data has the fishing areas
--   LG.Gold.FishChance(skill, need) the core's chance that a cast catches
--   LG.Gold:MineValues(opts)      mining (the routes of Mining.lua): what one
--                                 vein of each kind is worth with your skill
--   LG.Gold:ExplainMine(name, opts) the sums behind one kind of vein
--   LG.Gold:MineSkill()           your mining skill, live, with the bonus
--   LG.Gold:HasMine()             whether the loot data has the veins (con-8)
--   LG.Gold.MineOpens(low, high, skill, need) the core's opens of one vein
-- When the sums are dropped (new prices, data, level, enchanters, a new pace
-- factor) the bus gets "gold" (LG:Fire), so an open page ranks again; a
-- saved or deleted Farming session also gives "farm" (the measurements), a
-- saved Fishing session "fish".
--
-- opts (all optional): level (the player's), lo and hi (mob level, the mean
-- of its two; default level - 4 to level + 3), allLevels, where ("world" or
-- "instance"), elite (default off), side ("Horde" or "Alliance", default the
-- player's), disenchant (default on), pace (your pace factor, default on;
-- it counts from PACE_SESSIONS sessions), minCamp. For tests also cut (the
-- house cut), factors ({ [quality] = x }: fixed lump factors instead of the
-- ones from your scan) and tempo (a fixed pace factor).
--
-- The data is EldoUI_LootData/Gold.lua (tools/lootdata/gen/gold.py) with
-- WoW: Forever's sell prices, bindings and disenchant bands from
-- Data/ForeverGold.lua. Prices come only from your own auction scans
-- (Auction module): no other source. Everything here is kept in memory only.
local _, E = ...
local LG = E.LootGuide
local L = E.L

local G = {}
LG.Gold = G

local floor, max, min, huge = math.floor, math.max, math.min, math.huge

-- The time model (BAUPLAN 1.2): a fight against a mob of your level, the
-- level effect, elites, rest, looting, walking.
G.FIGHT = 20             -- seconds against a mob of your level
G.PER_LEVEL = 0.08       -- a fight takes 8 % longer per level the mob is above you
G.MIN_FIGHT = 0.5        -- and never less than half
G.ELITE = 3              -- elites: about three times the health
G.REST = 0.25            -- eating and drinking: a quarter of the fight time
G.LOOT = 5               -- seconds to loot
G.RUN = 7                -- yards per second on foot
G.MIN_WALK = 10          -- yards at least between two kills
G.SOLO_WALK = 120        -- yards for a camp of one spawn
G.MIN_CAMP = 4           -- spawns a camp needs to rank (a single spawn is no farm)
G.TOP = 0.15             -- "Top spots": up to 15 % below the best
G.GOOD = 0.35            -- "Good spots": up to 35 % below the best
-- Prices (BAUPLAN 1.3, the user's decisions 1 and 2)
G.USUAL_DAYS = 3         -- days with a price for the median (the Auction module's MIN_USUAL_DAYS)
G.OLD = 14 * 86400       -- a price older than this is shown as old
G.UNSURE_SHARE = 0.5     -- an item with only 1-2 days of prices is at most half of a kill's worth
G.ONE_ITEM = 0.6         -- a kill whose worth is more than 60 % one item is marked
G.CUT = 0.05             -- the house cut when the Auction module cannot say (the faction house's)
-- The lump factor of a quality: the lower quartile of (net auction price /
-- vendor price) over the items of that quality in your scan. Listings are
-- offers, not sales: the lower quartile is the careful value a sale more
-- likely reaches. Below FACTOR_ITEMS items the quartile hangs on one or two
-- items (with 10 it lies between the 3rd and the 4th cheapest), so the
-- factor stays 1 (vendor price). It is never below 1: the vendor pays that.
G.FACTOR_QUANTILE = 0.25
G.FACTOR_ITEMS = 10
G.CHUNK = 250            -- mobs per frame while ranking
G.PRICE_DELAY = 5        -- seconds new prices are gathered before the sums are dropped
G.ENCHANTING = 333       -- skill line
-- Your own farming (package 5): the Farming bar's sessions and Mob and Loot
-- Info's corpses (BAUPLAN 1.2, "Eichen").
G.PACE_SESSIONS = 3      -- sessions the pace factor needs
G.PACE_LAST = 10         -- the factor is the median of the last this many
G.PACE_KILLS = 10        -- looted corpses a session needs
G.PACE_UNKNOWN = 0.2     -- a session counts while at most this share of its corpses are of creatures Gold.lua lacks
G.PACE_MIN, G.PACE_MAX = 0.3, 2   -- the factor's bounds
G.PACE_STEP = 0.02       -- a new factor less than this (relative) off the one in use is not taken
G.MIN_LOOT_CHANCE = 0.05 -- P_beute never below this (a looted corpse counts at most as 20)
G.CHECK_CORPSES = 50     -- corpses before drops are compared
G.CHECK_RATE = 0.05      -- an item is compared from this expected rate per looted corpse on
G.CHECK_RATIO = 2        -- seen / expected at least this, or at most its inverse
G.CHECK_TAIL = 0.01      -- and the binomial tail below this
-- Fishing (package 6, BAUPLAN 4): a catch's worth x the chance a cast
-- catches x your casts per hour.
G.FISH_CASTS = 300       -- casts per hour assumed until your sessions say (BAUPLAN 4)
G.FISH_SESSIONS = 2      -- sessions your own casts per hour need
G.FISH_MIN_CASTS = 30    -- casts a session needs to count

-- Mining (the mining routes, Mining.lua): a vein's worth x the opens the
-- core gives it with your skill.
G.MINING = 186           -- skill line
G.MINE_RATE = 0.8        -- the core's CONFIG_FLOAT_RATE_MINING_NEXT at 1: 0.8 ^ (4 x uses / max)
-- WoW: Forever's own veins, which the loot data (Classic) lacks: the yield
-- one open gives for sure (gems unknown), opens like the other veins, and
-- the yield's values from Forever's ItemSparse (build 1.60.1.71542:
-- Heavy Thorium Ore sells for 375 copper, quality 1, item level 60).
G.FOREVER_VEINS = {
	["Heavy Thorium Vein"] = { opens = "2:4", drops = "248815:1" },
}
local FOREVER_ITEMS = {
	[248815] = "375:1:60:o:0",
}

local OPEN_WORLD = { [0] = true, [1] = true }
local ARMOR, WEAPON = 4, 2

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------
local function Data()
	local _, _, LD = LG:DataStatus()
	if type(LD) == "table" and LD.goldFormat == 1 and type(LD.goldMobs) == "table" and type(LD.goldItems) == "table"
		and type(LD.goldRefs) == "table" then return LD end
end

function G:HasData()
	return Data() ~= nil
end

-- Whether the loot data has the fishing areas (con-5).
function G:HasFish()
	local LD = Data()
	return LD ~= nil and type(LD.goldFish) == "table"
end

-- The sums were dropped: an open page ranks again.
local function Changed()
	if LG.Fire then LG:Fire("gold") end
end

local headers, refFlats, instanceMaps = {}, {}, nil
local results = {}           -- rank key -> result
local states = {}            -- key -> price state (Key): one per market, options and enchanters
local lastState              -- the state of the last sums (ScanState's deUnsure)
local MAX_STATES = 4         -- more states than this (a market or option switch) start over
local skillSeen              -- the enchanters (SkillKey) the sums last saw
local version = 0            -- raised when prices, enchanters or data change

-- npc -> { npc, minLevel, maxLevel, level, rank, coins, map, x, y, spawns,
-- respawn, walk, horde, alliance, at (where its drops start in the record) }
local function Header(LD, npc)
	local mob = headers[npc]
	if mob ~= nil then return mob or nil end
	local text = LD.goldMobs[npc]
	local lo, hi, rank, coins, map, x, y, n, respawn, walk, sides, at
	if type(text) == "string" then
		lo, hi, rank, coins, map, x, y, n, respawn, walk, sides, at = text:match(
			"^(%d+):(%d+):(%d+)|([%d.]+)|(%d+):(%-?%d+):(%-?%d+):([%d.]+):(%d+):(%d+)|(%a%a)|()")
	end
	if not lo then
		headers[npc] = false
		return nil
	end
	lo, hi = tonumber(lo), tonumber(hi)
	mob = { npc = npc, minLevel = lo, maxLevel = hi, level = (lo + hi) / 2, rank = tonumber(rank),
		coins = tonumber(coins), map = tonumber(map), x = tonumber(x), y = tonumber(y), spawns = tonumber(n),
		respawn = tonumber(respawn), walk = tonumber(walk), horde = sides:sub(1, 1), alliance = sides:sub(2, 2),
		at = at }
	headers[npc] = mob
	return mob
end

-- A ranked mob for the creature page: { npc, name, minLevel, maxLevel,
-- rank, gold = true }. The name is LD.mobs' (LG:Mob) or, for a creature
-- only Gold.lua has, LD.goldNames' through the language pack (L.mobs has
-- their keys too). A way of its own: LG:Mob and its readers stay as they are.
function G:Mob(npc)
	npc = tonumber(npc)
	local LD = Data()
	local mob = LD and npc and Header(LD, npc)
	if not mob then return nil end
	local known = LG.Mob and LG:Mob(npc)
	local english = type(LD.goldNames) == "table" and LD.goldNames[npc] or nil
	local name = known and known.name or (LG.DataName and LG:DataName("mob", npc, english)) or english
	return { npc = npc, name = name, minLevel = mob.minLevel, maxLevel = mob.maxLevel, rank = mob.rank, gold = true,
		known = known ~= nil }
end

-- A drops text, parsed into flat arrays: items { id, ev, ... }, refs
-- { ref, times, ... }, lumps { key, ev, copper, ... } and chances { id,
-- chance, ... } (c<item>: the chance of at least one copy per kill where it
-- differs from ev; con-4). A prefix this file does not know belongs to a
-- later goldFormat 1 addition (skinning, ...): skipped.
local function Parse(text)
	local items, refs, lumps, chances = {}, {}, {}, {}
	for kind, a, b, c in text:gmatch("(%a?)(%w+):([^:,]+):?([^,]*)") do
		if kind == "" then
			items[#items + 1] = tonumber(a)
			items[#items + 1] = tonumber(b)
		elseif kind == "r" then
			refs[#refs + 1] = tonumber(a)
			refs[#refs + 1] = tonumber(b)
		elseif kind == "q" then
			lumps[#lumps + 1] = "q" .. a
			lumps[#lumps + 1] = tonumber(b)
			lumps[#lumps + 1] = tonumber(c)
		elseif kind == "c" then
			chances[#chances + 1] = tonumber(a)
			chances[#chances + 1] = tonumber(b)
		end
	end
	return { items = items, refs = refs, lumps = lumps, chances = chances }
end

-- A reference table: its parsed drops and every item it gives with the
-- tables it rolls (items: id -> ev). Cached; a loop adds nothing.
local EMPTY_REF = { drops = Parse(""), items = {} }
local function Ref(LD, ref, busy)
	local info = refFlats[ref]
	if info then return info end
	busy = busy or {}
	if busy[ref] then return EMPTY_REF end
	busy[ref] = true
	local text = LD.goldRefs[ref]
	local drops = Parse(type(text) == "string" and text or "")
	local items = {}
	local list = drops.items
	for i = 1, #list, 2 do items[list[i]] = (items[list[i]] or 0) + list[i + 1] end
	list = drops.refs
	for i = 1, #list, 2 do
		for id, ev in pairs(Ref(LD, list[i], busy).items) do items[id] = (items[id] or 0) + ev * list[i + 1] end
	end
	busy[ref] = nil
	info = { drops = drops, items = items }
	refFlats[ref] = info
	return info
end

-- item -> { sell, quality, level, kind ("a" | "w" | "o"), bound } with
-- WoW: Forever's sell price, binding and quality where they differ.
local itemCache = {}
local function Item(LD, id)
	local item = itemCache[id]
	if item ~= nil then return item or nil end
	local text = LD.goldItems[id]
	-- The items only fishing gives have a table of their own (con-5), so the
	-- lump factors (Factors: goldItems only) stay the creatures'.
	if text == nil and type(LD.goldFishItems) == "table" then text = LD.goldFishItems[id] end
	-- So do the items only veins give (con-8), and Forever's own vein yields.
	if text == nil and type(LD.goldMineItems) == "table" then text = LD.goldMineItems[id] end
	if text == nil then text = FOREVER_ITEMS[id] end
	local sell, quality, level, kind, bound
	if type(text) == "string" then sell, quality, level, kind, bound = text:match("^(%d+):(%d+):(%d+):(%a):(%d)$") end
	if not sell then
		itemCache[id] = false
		return nil
	end
	item = { sell = tonumber(sell), quality = tonumber(quality), level = tonumber(level), kind = kind,
		bound = bound == "1" }
	local forever = E.ForeverGold and E.ForeverGold.items and E.ForeverGold.items[id]
	if type(forever) == "string" then
		local fsell, fbound, fquality = forever:match("^(%d+):(%d):(%d)$")
		if fsell then item.sell, item.bound, item.quality = tonumber(fsell), fbound == "1", tonumber(fquality) end
	end
	itemCache[id] = item
	return item
end

local function InstanceMaps(LD)
	if instanceMaps then return instanceMaps end
	instanceMaps = {}
	for _, instance in pairs(type(LD.instances) == "table" and LD.instances or {}) do
		if type(instance) == "table" and type(instance.map) == "number" then instanceMaps[instance.map] = true end
	end
	return instanceMaps
end

---------------------------------------------------------------------------
-- Prices: the Auction module (or a stand-in, G:SetPriceSource)
---------------------------------------------------------------------------
local function AuctionSource()
	local A = E.modules and E.modules.Auction
	if not A then return nil end
	return {
		info = function(id) return A.GetPriceInfo and A:GetPriceInfo(id) end,
		any = function() return A.HasPrices and A:HasPrices() or false end,
		cut = function() return A.HouseCut and A.HouseCut() end,
		market = function() return A.RealmKey and A.RealmKey() end,
		lastScan = function() return A.LastFullScanInfo and A:LastFullScanInfo() end,
		disenchant = function(quality, level, isWeapon)
			return A.DisenchantResultsFor and A:DisenchantResultsFor(quality, level, isWeapon)
		end,
	}
end

local priceSource
function G:SetPriceSource(source)
	priceSource = source
	self:Invalidate()
end

local function Prices()
	return priceSource or AuctionSource() or {}
end

local function Now()
	return (priceSource and priceSource.now and priceSource.now()) or time()
end

-- The current character's Enchanting skill, live from the game (nil without it).
local function MyEnchanting()
	if not (GetProfessions and GetProfessionInfo) then return nil end
	local indexes = { E.PlainCallAll(GetProfessions) }
	for slot = 1, 6 do
		local index = indexes[slot]
		if type(index) == "number" then
			local _, _, rank, _, _, _, line = E.PlainCallAll(GetProfessionInfo, index)
			if line == G.ENCHANTING and type(rank) == "number" then return rank end
		end
	end
end

-- The Enchanting skills of your characters on this realm and faction (the
-- ones you can mail to): best, and the current character's own (nil
-- without Enchanting). The current character's comes live from the game;
-- the others' from the saved profession list (record.profs), which the
-- Characters module keeps: a twink counts once it logged in with that
-- module on.
function G:EnchantingSkills()
	local out = { mine = MyEnchanting() }
	out.best = out.mine
	local store = E.Characters
	if not (store and store.Keys and store.Get) then return out end
	local ok, keys = pcall(store.Keys, store, "faction", true)
	if not ok or type(keys) ~= "table" then return out end
	for _, key in ipairs(keys) do
		local record = key ~= E.charKey and store:Get(key)
		local profs = record and type(record.profs) == "table" and record.profs
		for _, entry in pairs(profs or {}) do
			if type(entry) == "table" and entry.line == G.ENCHANTING and type(entry.rank) == "number" then
				out.best = max(out.best or 0, entry.rank)
			end
		end
	end
	return out
end

-- The Enchanting skill an item needs: from Forever's disenchant bands
-- (ItemDisenchantLoot.SkillRequired), or nil when no band holds it (it
-- cannot be disenchanted there). Without the bands any skill will do.
function G.SkillNeeded(quality, level, kind)
	local bands = E.ForeverGold and E.ForeverGold.disenchant
	if type(bands) ~= "table" then return 0 end
	local class = kind == "w" and WEAPON or ARMOR
	for _, band in ipairs(bands) do
		if band[1] == class and band[2] == quality and level >= band[3] and level <= band[4] then return band[5] end
	end
	return nil
end

---------------------------------------------------------------------------
-- The price state: item values, lump factors, disenchanting
---------------------------------------------------------------------------
-- What of the enchanters the sums depend on: whether there is one (and
-- one on hand); the skill itself only while a Forever band asks for one
-- (today every band needs 0, so a skill-up changes nothing).
local bandsChecked, bandsNeedSkill
local function SkillKey(skills)
	local bands = E.ForeverGold and E.ForeverGold.disenchant
	if bandsChecked ~= bands then
		bandsChecked, bandsNeedSkill = bands, false
		for _, band in ipairs(type(bands) == "table" and bands or {}) do
			if (tonumber(band[5]) or 0) > 0 then bandsNeedSkill = true end
		end
	end
	if bandsNeedSkill then return tostring(skills.best) .. "," .. tostring(skills.mine) end
	return (skills.best and "b" or "-") .. (skills.mine and "m" or "-")
end

local function Key(opts, skills)
	local prices = Prices()
	local market = prices.market and prices.market() or "?"
	local factors = ""
	if type(opts.factors) == "table" then
		for q = 0, 5 do factors = factors .. tostring(opts.factors[q] or "-") .. "," end
	end
	return table.concat({ tostring(market), version, tostring(opts.cut or ""), factors,
		tostring(opts.disenchant ~= false), SkillKey(skills) }, "|")
end

local function Skills(opts)
	return opts.disenchant ~= false and G:EnchantingSkills() or {}
end

-- Which price an item gets from the market, before the vendor floor:
-- price, source ("usual" | "unsure"), days, at.
local function MarketPrice(prices, id)
	local info = prices.info and prices.info(id)
	if type(info) ~= "table" or type(info.last) ~= "number" then return nil end
	local days = tonumber(info.days) or 0
	if days >= G.USUAL_DAYS and type(info.usual) == "number" then return info.usual, "usual", days, info.at end
	return info.last, "unsure", days, info.at
end

local function NewState(opts, skills, key)
	local prices = Prices()
	local any = prices.any and prices.any() or false
	local cut = opts.cut or (prices.cut and prices.cut()) or G.CUT
	return { key = key, any = any, cut = cut, prices = prices, items = {}, lumps = {}, de = {},
		skills = skills, fixed = type(opts.factors) == "table" and opts.factors or nil, now = Now() }
end

-- What disenchanting gives, per copy: chance x amount x the material's net
-- price (your scan), or 0 without a price for any of them. Only prices of at
-- least USUAL_DAYS days count: one odd offer for a shard would otherwise lift
-- every item and lump of its band on every mob. A material with only 1-2
-- days of prices counts nothing and is noted in st.deUnsure.
local function DisenchantValue(st, quality, level, kind)
	local key = quality .. kind .. level
	local value = st.de[key]
	if value then return value end
	value = 0
	local results = st.any and st.prices.disenchant and st.prices.disenchant(quality, level, kind == "w")
	for _, result in ipairs(type(results) == "table" and results or {}) do
		local price, source = MarketPrice(st.prices, result[1])
		if price and source == "usual" then
			value = value + result[2] * result[3] * price * (1 - st.cut)
		elseif price then
			st.deUnsure = true
		end
	end
	st.de[key] = value
	return value
end

-- May an item (or lump) count as disenchanted? A green, blue or purple
-- armor or weapon inside a Forever band; a character of yours on this realm
-- and faction with the skill; an item bound on pickup only when the current
-- character itself can do it (it cannot be mailed).
local function CanDisenchant(st, quality, level, kind, bound)
	if quality < 2 or quality > 4 or kind == "o" then return false end
	local need = G.SkillNeeded(quality, level, kind)
	if not need then return false end
	local skill = st.skills.best
	if bound then skill = st.skills.mine end
	return type(skill) == "number" and skill >= need
end

-- An item's worth per copy: { value, vendor, source, days, at, de }.
-- source: "grey", "bound", "vendor" (no auction price), "usual", "unsure",
-- "disenchant"; "none" for an item Gold.lua does not know.
local function ItemWorth(st, LD, id)
	local worth = st.items[id]
	if worth then return worth end
	local item = Item(LD, id)
	if not item then
		worth = { value = 0, vendor = 0, source = "none" }
	elseif item.quality == 0 then
		worth = { value = item.sell, vendor = item.sell, source = "grey" }
	else
		local price, source, days, at
		if not item.bound and st.any then price, source, days, at = MarketPrice(st.prices, id) end
		if price then
			local net = price * (1 - st.cut)
			worth = { value = max(item.sell, net), vendor = item.sell, source = source, days = days, at = at,
				net = net }
		else
			worth = { value = item.sell, vendor = item.sell, source = item.bound and "bound" or "vendor" }
		end
		-- Some items the game never disenchants (Modules/BagActions/Data.lua).
		local never = E.BagActionsData and E.BagActionsData.noDisenchant
		if not (never and never[id]) and CanDisenchant(st, item.quality, item.level, item.kind, item.bound) then
			local de = DisenchantValue(st, item.quality, item.level, item.kind)
			if de > worth.value then
				worth.value, worth.source, worth.de = de, "disenchant", de
			end
		end
	end
	st.items[id] = worth
	return worth
end

-- The lump factor of each quality from your scan (see FACTOR_QUANTILE):
-- { [quality] = { factor, items } }.
local function Factors(st, LD)
	if st.factors then return st.factors end
	local out = {}
	if st.fixed then
		for q = 0, 5 do out[q] = { factor = st.fixed[q] or 1, items = 0, fixed = true } end
		st.factors = out
		return out
	end
	local ratios = {}
	if st.any then
		for id in pairs(LD.goldItems) do
			local item = Item(LD, id)
			if item and item.quality >= 1 and item.sell > 0 and not item.bound then
				local price = MarketPrice(st.prices, id)
				if price then
					local list = ratios[item.quality] or {}
					ratios[item.quality] = list
					list[#list + 1] = price * (1 - st.cut) / item.sell
				end
			end
		end
	end
	for q = 0, 5 do
		local list = ratios[q] or {}
		local factor = 1
		if q >= 1 and #list >= G.FACTOR_ITEMS then
			table.sort(list)
			local at = (#list - 1) * G.FACTOR_QUANTILE + 1
			local low = floor(at)
			local high = min(low + 1, #list)
			factor = list[low] + (list[high] - list[low]) * (at - low)
		end
		out[q] = { factor = max(1, factor), items = #list }
	end
	st.factors = out
	return out
end

-- A lump's worth: vendor copper x the factor of its quality (1 for grey
-- and bound items), or what disenchanting its copies gives when that is more.
local function LumpWorth(st, LD, key)
	local worth = st.lumps[key]
	if worth then return worth end
	local quality, kind, level = key:match("^q(%d)(%a)(%d+)$")
	quality, level = tonumber(quality) or 0, tonumber(level) or 0
	local bound = kind and kind:upper() == kind
	kind = kind and kind:lower() or "o"
	local factors = Factors(st, LD)
	local factor, items = 1, 0
	if quality >= 1 and not bound then factor, items = factors[quality].factor, factors[quality].items end
	worth = { quality = quality, kind = kind, level = level, bound = bound, factor = factor, factorItems = items,
		fixed = factors[quality] and factors[quality].fixed, de = 0 }
	if level > 0 and CanDisenchant(st, quality, level, kind, bound) then
		worth.de = DisenchantValue(st, quality, level, kind)
	end
	st.lumps[key] = worth
	return worth
end

-- The price state for some options. States of other options stay (a
-- creature page's sums with other options than the list's do not drop the
-- list); the rank keys hold the state's key, so lists never mix.
local function State(opts)
	local skills = Skills(opts)
	if opts.disenchant ~= false then skillSeen = SkillKey(skills) end
	local key = Key(opts, skills)
	local st = states[key]
	if not st then
		local count = 0
		for _ in pairs(states) do count = count + 1 end
		if count >= MAX_STATES then
			wipe(states)
			wipe(results)
		end
		st = NewState(opts, skills, key)
		states[key] = st
	end
	return st
end

-- Add the lumps of a drops table and of the tables it rolls into `totals`
-- (key -> worth per kill), times `scale`: each lump the more of vendor x
-- factor and disenchanting, per table. With `detail`, also key -> { ev,
-- copper, de } for the tooltip.
local function AddLumps(st, LD, drops, scale, totals, detail, busy)
	local lumps = drops.lumps
	for i = 1, #lumps, 3 do
		local key, ev, copper = lumps[i], lumps[i + 1], lumps[i + 2]
		local worth = LumpWorth(st, LD, key)
		local byVendor, byDe = copper * worth.factor, ev * worth.de
		totals[key] = (totals[key] or 0) + (byVendor > byDe and byVendor or byDe) * scale
		if detail then
			local had = detail[key] or { ev = 0, copper = 0 }
			detail[key] = had
			had.ev, had.copper = had.ev + ev * scale, had.copper + copper * scale
			if byDe > byVendor then had.de = true end
		end
	end
	local refs = drops.refs
	for i = 1, #refs, 2 do
		local ref = refs[i]
		if not busy[ref] then
			busy[ref] = true
			AddLumps(st, LD, Ref(LD, ref).drops, scale * refs[i + 1], totals, detail, busy)
			busy[ref] = nil
		end
	end
end

local scratchItems, scratchLumps = {}, {}

-- The worth of one kill: total, coins, items (sum), lumps (sum), unsure (how
-- many items have only 1-2 days of prices), top (the share of the most
-- valuable part: one item, or one lump key). The ranking and the tooltip
-- both come here, so their numbers are the same. With `parts`, also the
-- list of every item and lump (most valuable first) and noPrice (single
-- items without an auction price).
-- A fishing area is a "mob" too: its drops text is fish.text, no coins.
local function KillWorth(st, LD, mob, parts)
	local drops = Parse(mob.text or LD.goldMobs[mob.npc]:sub(mob.at))
	local items = parts and {} or scratchItems
	local totals = parts and {} or scratchLumps
	local detail = parts and {} or nil
	local list = drops.items
	for i = 1, #list, 2 do items[list[i]] = (items[list[i]] or 0) + list[i + 1] end
	list = drops.refs
	for i = 1, #list, 2 do
		for id, ev in pairs(Ref(LD, list[i]).items) do items[id] = (items[id] or 0) + ev * list[i + 1] end
	end
	AddLumps(st, LD, drops, 1, totals, detail, {})
	local itemSum, lumpSum, top = 0, 0, 0
	local unsure
	for id, ev in pairs(items) do
		local worth = ItemWorth(st, LD, id)
		itemSum = itemSum + ev * worth.value
		if worth.source == "unsure" then
			unsure = unsure or {}
			unsure[#unsure + 1] = id
		end
	end
	for _, value in pairs(totals) do
		lumpSum = lumpSum + value
		if value > top then top = value end
	end
	local total = mob.coins + itemSum + lumpSum
	-- An item with only 1-2 days of prices counts at most for half of a
	-- kill's worth: never more than everything else together (and never
	-- below its vendor price). In id order, so the sums never depend on
	-- the order of a table.
	local capped = {}
	if unsure then
		table.sort(unsure)
		for _, id in ipairs(unsure) do
			local worth = ItemWorth(st, LD, id)
			local part = items[id] * worth.value
			local cap = max(items[id] * worth.vendor, min(part, (total - part) * G.UNSURE_SHARE / (1 - G.UNSURE_SHARE)))
			if cap < part then
				total = total - part + cap
				capped[id] = cap
			end
		end
	end
	for id, ev in pairs(items) do
		local value = capped[id] or ev * ItemWorth(st, LD, id).value
		if value > top then top = value end
	end
	local result = { total = total, coins = mob.coins, items = itemSum, lumps = lumpSum,
		unsure = unsure and #unsure or 0, top = total > 0 and top / total or 0 }
	if parts then
		local noPrice = 0
		for id, ev in pairs(items) do
			local worth = ItemWorth(st, LD, id)
			if worth.source == "vendor" then noPrice = noPrice + 1 end
			parts[#parts + 1] = { kind = "item", id = id, ev = ev, value = worth.value,
				total = capped[id] or ev * worth.value, capped = capped[id] and true or nil, source = worth.source,
				days = worth.days, at = worth.at, vendor = worth.vendor, net = worth.net }
		end
		for key, value in pairs(totals) do
			local worth, lump = LumpWorth(st, LD, key), detail[key]
			parts[#parts + 1] = { kind = "lump", key = key, ev = lump.ev, copper = lump.copper, total = value,
				quality = worth.quality, lumpKind = worth.kind, band = worth.level, bound = worth.bound,
				factor = worth.factor, factorItems = worth.factorItems, fixed = worth.fixed,
				disenchant = lump.de or nil }
		end
		table.sort(parts, function(a, b)
			if a.total ~= b.total then return a.total > b.total end
			return tostring(a.id or a.key) < tostring(b.id or b.key)
		end)
		result.noPrice = noPrice
	else
		wipe(scratchItems)
		wipe(scratchLumps)
	end
	return result
end

-- Kills per hour (BAUPLAN 1.2): { kph, tempo, cap, limit, fight, cycle, walk }.
-- factor: your pace factor (default 1); it scales the tempo (a mob always
-- there), never the respawn cap.
local function Kills(mob, level, factor)
	local fight = G.FIGHT * max(G.MIN_FIGHT, 1 + G.PER_LEVEL * (mob.level - level))
	if mob.rank == 1 then fight = fight * G.ELITE end
	local walk = mob.spawns > 1 and mob.walk or G.SOLO_WALK
	local cycle = fight * (1 + G.REST) + G.LOOT + max(G.MIN_WALK, walk) / G.RUN
	local tempo = 3600 / cycle * (factor or 1)
	local cap = mob.respawn > 0 and mob.spawns * 3600 / mob.respawn or huge
	return min(tempo, cap), tempo, cap, fight, cycle, walk
end

function G.KillsPerHour(mob, level, factor)
	local kph, tempo, cap, fight, cycle, walk = Kills(mob, level, factor)
	return { kph = kph, tempo = tempo, cap = cap, limit = cap < tempo and "respawn" or "tempo", fight = fight,
		cycle = cycle, walk = walk }
end

-- The chance a corpse has any loot (P_beute). The Farming bar and Mob and
-- Loot Info count a corpse only through its loot window, and a corpse
-- without loot opens none. From con-4 the loot data has it, worked out by
-- the core's rules (LD.goldLoot, only where it is below 1; BAUPLAN 1.2).
-- Older data: a creature with coins always has loot (every creature of
-- Gold.lua with coins has MinLootGold > 0), one without has it with
-- 1 - prod(1 - min(1, ev)) over its items and lumps (references rolled in),
-- as if each dropped on its own. Never below MIN_LOOT_CHANCE.
function G.LootChance(LD, mob)
	if mob.lootChance then return mob.lootChance end
	local chance = 1
	if type(LD.goldLoot) == "table" then
		chance = max(G.MIN_LOOT_CHANCE, tonumber(LD.goldLoot[mob.npc]) or 1)
	elseif mob.coins <= 0 then
		local drops = Parse(LD.goldMobs[mob.npc]:sub(mob.at))
		local items, lumps = {}, {}
		local list = drops.items
		for i = 1, #list, 2 do items[list[i]] = (items[list[i]] or 0) + list[i + 1] end
		-- Ref(...).items holds the items of the tables it rolls already; the
		-- lumps are walked down here.
		list = drops.refs
		for i = 1, #list, 2 do
			for id, ev in pairs(Ref(LD, list[i]).items) do items[id] = (items[id] or 0) + ev * list[i + 1] end
		end
		local function Walk(d, scale, busy)
			local l = d.lumps
			for i = 1, #l, 3 do lumps[l[i]] = (lumps[l[i]] or 0) + l[i + 1] * scale end
			local refs = d.refs
			for i = 1, #refs, 2 do
				local ref = refs[i]
				if not busy[ref] then
					busy[ref] = true
					Walk(Ref(LD, ref).drops, scale * refs[i + 1], busy)
					busy[ref] = nil
				end
			end
		end
		Walk(drops, 1, {})
		local miss = 1
		for _, ev in pairs(items) do miss = miss * (1 - min(1, ev)) end
		for _, ev in pairs(lumps) do miss = miss * (1 - min(1, ev)) end
		chance = max(G.MIN_LOOT_CHANCE, 1 - miss)
	end
	mob.lootChance = chance
	return chance
end

---------------------------------------------------------------------------
-- Options and filters
---------------------------------------------------------------------------
local function PlayerLevel()
	local level = LG.Player and LG:Player() and LG:Player().level
	if type(level) ~= "number" then level = E.PlainCall and E.PlainCall(UnitLevel, "player") end
	return type(level) == "number" and level or 1
end

local function PlayerSide()
	local side = E.PlainCall and E.PlainCall(UnitFactionGroup, "player")
	return side == "Alliance" and "Alliance" or "Horde"
end

-- opts with every default filled in.
function G:Options(opts)
	opts = opts or {}
	local out = {}
	for k, v in pairs(opts) do out[k] = v end
	out.level = tonumber(out.level) or PlayerLevel()
	out.lo = tonumber(out.lo) or out.level - 4
	out.hi = tonumber(out.hi) or out.level + 3
	out.where = out.where == "instance" and "instance" or "world"
	out.elite = out.elite == true
	out.side = out.side == "Alliance" and "Alliance" or (out.side == "Horde" and "Horde" or PlayerSide())
	out.minCamp = tonumber(out.minCamp) or G.MIN_CAMP
	out.pace = out.pace ~= false
	-- Your pace factor is part of each rank key: a new one ranks again.
	out.tempo = tonumber(out.tempo) or (out.pace and G:PaceFactor()) or 1
	return out
end

-- Does a mob pass the filters?
function G.Passes(LD, mob, opts)
	if mob.rank ~= 0 and not (mob.rank == 1 and opts.elite) then return false end
	local seen = opts.side == "Alliance" and mob.alliance or mob.horde
	if seen ~= "h" and seen ~= "n" then return false end
	if not opts.allLevels and (mob.level < opts.lo or mob.level > opts.hi) then return false end
	if opts.where == "world" then
		if not OPEN_WORLD[mob.map] then return false end
	elseif not InstanceMaps(LD)[mob.map] then
		return false
	end
	return mob.spawns >= opts.minCamp
end

local function RankKey(st, opts)
	return table.concat({ st.key, opts.level, opts.lo, opts.hi, tostring(opts.allLevels), opts.where,
		tostring(opts.elite), opts.side, opts.minCamp, opts.tempo }, "|")
end

-- A ranked mob: npc, mob (its record: minLevel, maxLevel, level, rank, map,
-- x, y, spawns, respawn, walk, coins), perKill, unsure, oneItem, kph, tempo,
-- cap, limit ("tempo" | "respawn"), fight, cycle, gph, group.
local function Entry(st, LD, mob, opts)
	local worth = KillWorth(st, LD, mob)
	local perKill, unsure, top = worth.total, worth.unsure, worth.top
	local kph, tempo, cap, fight, cycle = Kills(mob, opts.level, opts.tempo)
	return { npc = mob.npc, mob = mob, perKill = perKill, unsure = unsure, oneItem = top > G.ONE_ITEM or nil,
		kph = kph, tempo = tempo, cap = cap, limit = cap < tempo and "respawn" or "tempo", fight = fight,
		cycle = cycle, gph = perKill * kph }
end

local function Finish(st, list, opts, key)
	table.sort(list, function(a, b)
		if a.gph ~= b.gph then return a.gph > b.gph end
		return a.npc < b.npc
	end)
	local best = list[1] and list[1].gph or 0
	for _, entry in ipairs(list) do
		if best > 0 and entry.gph >= best * (1 - G.TOP) then
			entry.group = "top"
		elseif best > 0 and entry.gph >= best * (1 - G.GOOD) then
			entry.group = "good"
		end
	end
	lastState = st
	return { key = key, entries = list, options = opts, noScan = not st.any, factors = Factors(st, Data()),
		cut = st.cut, enchanting = st.skills.best, at = st.now }
end

---------------------------------------------------------------------------
-- Ranking
---------------------------------------------------------------------------
function G:RankNow(opts)
	local LD = Data()
	if not LD then return nil end
	opts = self:Options(opts)
	local st = State(opts)
	lastState = st
	local key = RankKey(st, opts)
	if results[key] then return results[key] end
	local list = {}
	for npc in pairs(LD.goldMobs) do
		local mob = Header(LD, npc)
		if mob and G.Passes(LD, mob, opts) then list[#list + 1] = Entry(st, LD, mob, opts) end
	end
	local result = Finish(st, list, opts, key)
	results[key] = result
	return result
end

-- Ranking a chunk per frame: requests wait in a queue and run one after
-- another, in the order asked, in a single chain of timers (never more than
-- CHUNK mobs in one frame, whatever is asked meanwhile). Asking again for
-- options already queued adds the callback to that request; every callback
-- gets the result for the options it asked for. New prices or data while a
-- request runs start it over with the new sums; in combat the chain waits.
local queue = {}
local scheduled = false
local Step

local function Schedule(delay)
	if scheduled then return end
	scheduled = true
	C_Timer.After(delay or 0, Step)
end

local function Serve(callbacks, result)
	for _, fn in ipairs(callbacks) do
		local ok, err = pcall(fn, result)
		if not ok then geterrorhandler()(err) end
	end
end

function Step()
	scheduled = false
	local current = queue[1]
	if not current then return end
	if InCombatLockdown() then
		Schedule(1)
		return
	end
	local LD = Data()
	if not LD then
		local waiting = queue
		queue = {}
		for _, request in ipairs(waiting) do Serve(request.callbacks, nil) end
		return
	end
	local st = State(current.opts)
	local fish = current.kind == "fish"
	local key = fish and G.FishKey(st, current.opts) or RankKey(st, current.opts)
	if current.key ~= key or current.version ~= version or not current.ids then
		if results[key] then
			table.remove(queue, 1)
			Serve(current.callbacks, results[key])
			if queue[1] then Schedule(0) end
			return
		end
		current.key, current.version, current.next, current.list = key, version, 1, {}
		current.ids = {}
		for id in pairs(fish and (type(LD.goldFish) == "table" and LD.goldFish or {}) or LD.goldMobs) do
			current.ids[#current.ids + 1] = id
		end
		table.sort(current.ids)
	end
	local ids, done = current.ids, 0
	while current.next <= #ids and done < G.CHUNK do
		if fish then
			local area = G.FishHeader(LD, ids[current.next])
			if area then current.list[#current.list + 1] = G.FishEntry(st, LD, area, current.opts) end
		else
			local mob = Header(LD, ids[current.next])
			if mob and G.Passes(LD, mob, current.opts) then current.list[#current.list + 1] = Entry(st, LD, mob, current.opts) end
		end
		current.next = current.next + 1
		done = done + 1
	end
	if current.next <= #ids then
		Schedule(0)
		return
	end
	local result = fish and G.FinishFish(st, current.list, current.opts, key) or Finish(st, current.list, current.opts, key)
	results[key] = result
	table.remove(queue, 1)
	Serve(current.callbacks, result)
	if queue[1] then Schedule(0) end
end

-- The ranked mobs: fn(result) now when they are known, else after a few
-- frames (fn(nil) when the loot data goes away meanwhile). result = {
-- entries = { { npc, gph, perKill, kph, group, ... } }, noScan, factors,
-- cut, enchanting, options }. Returns the result when known.
local function Ask(kind, opts, key, fn)
	if results[key] then
		if fn then fn(results[key]) end
		return results[key]
	end
	for _, request in ipairs(queue) do
		if request.key == key then
			if fn then request.callbacks[#request.callbacks + 1] = fn end
			return nil
		end
	end
	queue[#queue + 1] = { kind = kind, opts = opts, key = key, version = version, callbacks = { fn } }
	Schedule(0)
	return nil
end
G.Ask = Ask

function G:Rank(opts, fn)
	local LD = Data()
	if not LD then return nil end
	opts = self:Options(opts)
	local st = State(opts)
	lastState = st
	return Ask("mobs", opts, RankKey(st, opts), fn)
end

function G:Status()
	local current = queue[1]
	if current then return "working", current.ids and current.next - 1 or 0, current.ids and #current.ids or 0 end
	return next(results) and "ready" or "none"
end

-- The sums behind one mob: the entry, the per-kill parts (most valuable
-- first; items with their price source, days and time, lumps with their
-- factor and how many items of your scan made it), the time model.
function G:Explain(npc, opts)
	local LD = Data()
	local mob = LD and Header(LD, npc)
	if not mob then return nil end
	opts = self:Options(opts)
	local st = State(opts)
	lastState = st
	local parts = {}
	local worth = KillWorth(st, LD, mob, parts)
	local entry = Entry(st, LD, mob, opts)
	entry.parts, entry.items, entry.lumps, entry.noPrice = parts, worth.items, worth.lumps, worth.noPrice
	entry.coins, entry.walk = mob.coins, G.KillsPerHour(mob, opts.level, opts.tempo).walk
	-- The tooltip's sums and the ranking's are the same numbers.
	entry.perKill, entry.gph = worth.total, worth.total * entry.kph
	entry.share = worth.top
	entry.noScan = not st.any
	entry.model = { fight = G.FIGHT, perLevel = G.PER_LEVEL, elite = mob.rank == 1 and G.ELITE or nil, rest = G.REST,
		loot = G.LOOT, run = G.RUN }
	entry.cut = st.cut
	entry.deUnsure = st.deUnsure
	-- The age of the oldest auction price among the three most valuable drops.
	local oldest, counted = nil, 0
	for _, part in ipairs(parts) do
		if counted >= 3 then break end
		counted = counted + 1
		if part.at and (not oldest or part.at < oldest) then oldest = part.at end
	end
	entry.priceAt = oldest
	entry.priceOld = oldest and st.now - oldest > G.OLD or nil
	-- Your own farming: the pace factor, your sessions in the camp's zone and
	-- what Mob and Loot Info saw (the line, its tooltip and the creature
	-- page show these same numbers).
	local farmed = self:Farmed()
	entry.pace = { factor = opts.tempo, on = opts.pace, value = farmed.pace.value, sessions = farmed.pace.sessions,
		applies = farmed.pace.applies, median = farmed.pace.median, bounded = farmed.pace.bounded }
	entry.zone = self:Zone(mob)
	entry.farmed = entry.zone and farmed.zones[entry.zone] or nil
	entry.lootChance = G.LootChance(LD, mob)
	entry.drops = self:DropCheck(npc)
	return entry
end

---------------------------------------------------------------------------
-- Your own farming (package 5): the Farming bar's sessions next to the
-- sums, your pace factor, and what Mob and Loot Info saw
---------------------------------------------------------------------------
-- The zone of a mob's camp: the client's map API for the open world (the
-- name the Farming bar saves its sessions under: both are the map's own
-- name in the client's language), the instance's name inside one.
local zoneNames = {}
function G:Zone(mob)
	local known = zoneNames[mob.npc]
	if known ~= nil then return known or nil end
	local name
	if OPEN_WORLD[mob.map] then
		local uiMapID = LG.MapPosition and LG:MapPosition({ map = mob.map, x = mob.x, y = mob.y })
		name = uiMapID and LG:MapName(uiMapID)
		-- The map API may fail for a moment: asked again next time.
		if not name then return nil end
	else
		local key = LG.InstanceForMap and LG:InstanceForMap(mob.map)
		name = key and LG:InstanceName(key)
	end
	zoneNames[mob.npc] = name or false
	return name
end

-- The Farming bar's saved sessions (FarmSessions.zones[zone] = { record,
-- ... }), read only, also while that module is off.
local function Sessions()
	local global = E.global
	local store = type(global) == "table" and global.FarmSessions
	local zones = type(store) == "table" and store.zones
	return type(zones) == "table" and zones or nil
end

local function Median(list)
	local sorted = {}
	for i, v in ipairs(list) do sorted[i] = v end
	table.sort(sorted)
	local n = #sorted
	if n % 2 == 1 then return sorted[(n + 1) / 2] end
	return (sorted[n / 2] + sorted[n / 2 + 1]) / 2
end

-- One session's pace: how long the model takes for the kills behind its
-- corpses (a looted corpse is 1 / P_beute kills, at the session's level, with
-- the respawn cap) / how long the session took. nil when it does not count:
-- under PACE_KILLS corpses, or more than PACE_UNKNOWN of them of creatures
-- Gold.lua lacks (also those beyond the MAX_NPCS the session names).
local function SessionPace(LD, r, seconds)
	seconds = seconds or tonumber(r.d) or 0
	if seconds <= 0 then return nil end
	local named, unknown, hours = 0, 0, 0
	for npc, count in pairs(r.n) do
		npc, count = tonumber(npc), tonumber(count)
		if npc and count and count > 0 then
			named = named + count
			local mob = Header(LD, npc)
			if mob then
				hours = hours + count / G.LootChance(LD, mob) / Kills(mob, r.lv)
			else
				unknown = unknown + count
			end
		end
	end
	local total = max(named, tonumber(r.k) or 0)
	unknown = unknown + (total - named)
	if total < G.PACE_KILLS or unknown > total * G.PACE_UNKNOWN or hours <= 0 then return nil end
	return hours / (seconds / 3600)
end
G.SessionPace = SessionPace

-- Your sessions, this character's only (class, level and gear make the
-- pace): { zones = { [zone] = { sessions, seconds, money, gph, kills,
-- killSeconds, kph } }, pace = { list (the factors of the sessions that
-- count, newest first, at most PACE_LAST), sessions, applies, median, value
-- (within PACE_MIN..PACE_MAX), bounded (value is not the median), used (the
-- factor the sums use: value, or the one before while value is less than
-- PACE_STEP off it) } }. money is the Farming bar's: looted gold
-- plus its own item value (its price source, before any house cut). Read
-- once and kept until a session is saved or deleted (or new loot data).
local farmed
local paceUsed           -- { char, value }: the pace factor the sums use (PACE_STEP)
function G:Farmed()
	local char = E.charKey
	if farmed and farmed.char == char then return farmed end
	local out = { char = char, zones = {}, pace = { list = {}, sessions = 0, applies = false } }
	local LD = Data()
	local candidates = {}
	for zone, list in pairs(Sessions() or {}) do
		if type(zone) == "string" and type(list) == "table" then
			for _, r in ipairs(list) do
				local seconds = type(r) == "table" and r.c == char and tonumber(r.d)
				if seconds and seconds > 0 then
					local z = out.zones[zone]
					if not z then
						z = { sessions = 0, seconds = 0, money = 0, kills = 0, killSeconds = 0 }
						out.zones[zone] = z
					end
					z.sessions, z.seconds = z.sessions + 1, z.seconds + seconds
					z.money = z.money + (tonumber(r.g) or 0) + (tonumber(r.v) or 0)
					local kills = tonumber(r.k)
					if kills then z.kills, z.killSeconds = z.kills + kills, z.killSeconds + seconds end
					if LD and type(r.lv) == "number" and type(r.n) == "table" then
						candidates[#candidates + 1] = { r = r, t = tonumber(r.t) or 0, d = seconds }
					end
				end
			end
		end
	end
	for _, z in pairs(out.zones) do
		z.gph = z.money * 3600 / z.seconds
		z.kph = z.killSeconds > 0 and z.kills * 3600 / z.killSeconds or nil
	end
	table.sort(candidates, function(a, b)
		if a.t ~= b.t then return a.t > b.t end
		return a.d > b.d
	end)
	local pace = out.pace
	for _, candidate in ipairs(candidates) do
		if #pace.list >= G.PACE_LAST then break end
		local factor = SessionPace(LD, candidate.r, candidate.d)
		if factor then pace.list[#pace.list + 1] = factor end
	end
	pace.sessions = #pace.list
	pace.applies = pace.sessions >= G.PACE_SESSIONS
	if pace.sessions > 0 then
		pace.median = Median(pace.list)
		pace.value = min(G.PACE_MAX, max(G.PACE_MIN, pace.median))
		pace.bounded = pace.value ~= pace.median or nil
	end
	-- The factor the sums use: a new one only from PACE_STEP off the one in
	-- use, so a session that moves it a little keeps the lists.
	if pace.applies then
		if not (paceUsed and paceUsed.char == char and math.abs(pace.value / paceUsed.value - 1) < G.PACE_STEP) then
			paceUsed = { char = char, value = pace.value }
		end
		pace.used = paceUsed.value
	else
		paceUsed = nil
	end
	farmed = out
	return out
end

-- The pace factor the sums use, or nil while it does not count yet.
function G:PaceFactor()
	local pace = self:Farmed().pace
	return pace.applies and pace.used or nil
end

-- One zone's sessions (Farmed().zones[zone]) or nil.
function G:ZoneFarmed(zone)
	return zone and self:Farmed().zones[zone] or nil
end

-- P(X >= x) (upper) or P(X <= x) for X ~ Binomial(n, q), summed exactly
-- (log factorials, so a few thousand corpses neither overflow nor vanish).
local logFact = { [0] = 0 }
local function LogFact(n)
	for i = #logFact + 1, n do logFact[i] = logFact[i - 1] + math.log(i) end
	return logFact[n]
end

function G.BinomialTail(x, n, q, upper)
	if q <= 0 then return (upper and x > 0) and 0 or 1 end
	if q >= 1 then return (upper or x >= n) and 1 or 0 end
	local lq, lr, lf = math.log(q), math.log(1 - q), LogFact(n)
	local sum = 0
	for j = upper and x or 0, upper and n or x do
		sum = sum + math.exp(lf - LogFact(j) - LogFact(n - j) + j * lq + (n - j) * lr)
	end
	return min(1, sum)
end

G.SEEN_ITEMS = 40        -- Mob and Loot Info keeps the 40 most frequent items of a creature

-- What Mob and Loot Info saw from a creature against the data, or nil
-- without any corpse there (or with that module off): { corpses, lootChance,
-- compared (how many items and coins were compared), coins = { seen,
-- expected, off }, items = { { id, drops, seen, expected, chance, tail, off }
-- }, off }. Corpses only count with loot, so the rate the data expects per
-- looted corpse is chance / P_beute. The chance of an item the drops name
-- singly (here or in a reference) is its chance of at least one copy per
-- kill (c<item>, else its expected copies, at most 1): from con-4 the loot
-- data has it for every such item; older data has none, so only the coins
-- are compared. From CHECK_CORPSES corpses: an item expected in at least
-- CHECK_RATE of the corpses is off when seen / expected is at least
-- CHECK_RATIO (or at most its inverse) and the binomial tail is below
-- CHECK_TAIL; the coins when their mean is CHECK_RATIO off. A note only:
-- nothing here changes the sums.
function G:DropCheck(npc)
	local LD = Data()
	local mob = LD and Header(LD, npc)
	if not (mob and LG.SeenItems) then return nil end
	local seen, corpses, copper = LG:SeenItems(npc)
	corpses = tonumber(corpses) or 0
	if type(seen) ~= "table" or corpses <= 0 then return nil end
	local chance = G.LootChance(LD, mob)
	local out = { corpses = corpses, lootChance = chance, items = {}, compared = 0 }
	copper = tonumber(copper)
	if copper then
		out.coins = { seen = copper / corpses, expected = mob.coins / chance }
		if corpses >= G.CHECK_CORPSES and mob.coins > 0 then
			local ratio = out.coins.seen / out.coins.expected
			out.coins.off = (ratio >= G.CHECK_RATIO or ratio <= 1 / G.CHECK_RATIO) or nil
			out.compared = out.compared + 1
		end
	end
	if corpses >= G.CHECK_CORPSES and type(LD.goldLoot) == "table" then
		local drops = Parse(LD.goldMobs[npc]:sub(mob.at))
		local chances = {}
		local list = drops.items
		for i = 1, #list, 2 do chances[list[i]] = (chances[list[i]] or 0) + list[i + 1] end
		list = drops.refs
		for i = 1, #list, 2 do
			for id, ev in pairs(Ref(LD, list[i]).items) do chances[id] = (chances[id] or 0) + ev * list[i + 1] end
		end
		for id, ev in pairs(chances) do chances[id] = min(1, ev) end
		list = drops.chances
		for i = 1, #list, 2 do chances[list[i]] = list[i + 1] end
		local kept = 0
		for _ in pairs(seen) do kept = kept + 1 end
		for id, itemChance in pairs(chances) do
			local expected = min(1, itemChance / chance)
			-- An item missing from a full list may have been dropped from it.
			local count = tonumber(seen[id]) or (kept < G.SEEN_ITEMS and 0 or nil)
			if count and expected >= G.CHECK_RATE then
				local rate = count / corpses
				local tail
				if rate >= expected * G.CHECK_RATIO then
					tail = G.BinomialTail(count, corpses, expected, true)
				elseif rate <= expected / G.CHECK_RATIO then
					tail = G.BinomialTail(count, corpses, expected, false)
				end
				out.items[#out.items + 1] = { id = id, drops = count, seen = rate, expected = expected,
					chance = itemChance, tail = tail, off = tail and tail < G.CHECK_TAIL or nil }
			end
		end
		out.compared = out.compared + #out.items
		table.sort(out.items, function(a, b)
			if (a.off or false) ~= (b.off or false) then return a.off == true end
			local da = math.abs(math.log(max(a.seen, 1e-9) / a.expected))
			local db = math.abs(math.log(max(b.seen, 1e-9) / b.expected))
			if da ~= db then return da > db end
			return a.id < b.id
		end)
	end
	local off = out.coins and out.coins.off or false
	for _, item in ipairs(out.items) do off = off or item.off == true end
	out.off = off or nil
	return out
end

---------------------------------------------------------------------------
-- Fishing (package 6, BAUPLAN 4): what a cast brings in each fishing area
-- of LD.goldFish, with the core's chance on your skill and your own casts
-- per hour
---------------------------------------------------------------------------
-- area -> { area, zone (0 for a zone), need (the skill the core takes
-- there; nil: none, the core goes on with 0), text (drops per catch), coins }
local fishHeaders = {}
function G.FishHeader(LD, area)
	local fish = fishHeaders[area]
	if fish ~= nil then return fish or nil end
	local text = type(LD.goldFish) == "table" and LD.goldFish[area]
	local zone, need, drops
	if type(text) == "string" then zone, need, drops = text:match("^(%d+)|(%-?%d*)|(.*)$") end
	if not zone then
		fishHeaders[area] = false
		return nil
	end
	fish = { area = area, zone = tonumber(zone), need = tonumber(need), text = drops, coins = 0 }
	fishHeaders[area] = fish
	return fish
end

-- The chance that a cast catches (mangos-classic src/game/Entities/
-- GameObject.cpp, GameObject::Use, GAMEOBJECT_TYPE_FISHINGNODE): chance =
-- skill - need + 5, a roll of 1 to 100, a catch when skill >= need and
-- chance >= roll; an area without a skill counts as 0. Below the need
-- nothing is caught, at the need 5 %, from need + 95 on every cast.
function G.FishChance(skill, need)
	skill, need = tonumber(skill), tonumber(need) or 0
	if not skill or skill < need then return 0 end   -- no skill: Fishing not learned
	return min(1, max(0, skill - need + 5) / 100)
end

-- Your fishing skill, live: { rank, bonus (pole, lure, gear: the
-- profession's skill modifier, also below 0), total } or nil without
-- Fishing. The core rolls with the skill and both of its bonuses and keeps
-- only the sum at 0 or more (Player::GetSkill, Player.cpp: value + perm +
-- temp bonus, then std::max(0, value)).
function G:FishSkill()
	local fishing = E.Fishing
	if not (fishing and fishing.FishingSkill) then return nil end
	local rank, _, bonus = fishing:FishingSkill()
	if type(rank) ~= "number" then return nil end
	bonus = tonumber(bonus) or 0
	return { rank = rank, bonus = bonus, total = max(0, rank + bonus) }
end

-- Your casts per hour from the Fishing module's saved sessions (this
-- character's): the median of the sessions with at least FISH_MIN_CASTS
-- casts, from FISH_SESSIONS of them; else the assumption FISH_CASTS.
-- { value, own (true: from your sessions), sessions (that count), missing
-- (sessions still to go), off (the Fishing module is off and saves none),
-- list (their casts per hour, newest first),
-- catchRate, catchCasts (catches / casts over every saved session, for
-- information only) }. Kept until a session is saved.
local fishPace
function G:FishPace()
	local char = E.charKey
	if fishPace and fishPace.char == char then return fishPace end
	local out = { char = char, list = {}, sessions = 0 }
	local fishing = E.Fishing
	local saved = fishing and fishing.Sessions and fishing:Sessions() or nil
	out.off = not (fishing and fishing.active) or nil   -- the Fishing module off: it saves no sessions
	local casts, catches = 0, 0
	for i = #(type(saved) == "table" and saved or {}), 1, -1 do
		local r = saved[i]
		local c, seconds = type(r) == "table" and tonumber(r.casts), type(r) == "table" and tonumber(r.seconds)
		if c and c > 0 then
			casts, catches = casts + c, catches + (tonumber(r.catches) or 0)
			if c >= G.FISH_MIN_CASTS and seconds and seconds > 0 then out.list[#out.list + 1] = c * 3600 / seconds end
		end
	end
	out.sessions = #out.list
	out.own = out.sessions >= G.FISH_SESSIONS
	out.missing = max(0, G.FISH_SESSIONS - out.sessions)
	out.value = out.own and Median(out.list) or G.FISH_CASTS
	if casts > 0 then out.catchRate, out.catchCasts = catches / casts, casts end
	fishPace = out
	return out
end

-- Fishing options: skill (default your live skill; nil without Fishing:
-- then nothing ranks), casts (default FishPace), disenchant, and for tests
-- cut and factors.
function G:FishOptions(opts)
	opts = opts or {}
	local out = {}
	for k, v in pairs(opts) do out[k] = v end
	if tonumber(out.skill) then
		out.skill = tonumber(out.skill)
	else
		local skill = self:FishSkill()
		out.skill = skill and skill.total or nil
	end
	out.casts = tonumber(out.casts) or self:FishPace().value
	return out
end

function G.FishKey(st, opts)
	return table.concat({ st.key, "fish", tostring(opts.skill), opts.casts }, "|")
end

-- A ranked area: area, fish (its record), perCatch, chance, perCast, cph,
-- gph, unsure, oneItem.
function G.FishEntry(st, LD, fish, opts)
	local worth = KillWorth(st, LD, fish)
	local chance = G.FishChance(opts.skill, fish.need)
	return { area = fish.area, fish = fish, perCatch = worth.total, chance = chance, perCast = worth.total * chance,
		cph = opts.casts, gph = worth.total * chance * opts.casts, unsure = worth.unsure,
		oneItem = worth.top > G.ONE_ITEM or nil }
end

-- entries: the areas where a cast catches something to sell (chance and
-- worth above 0), best first, in the groups of the mobs; below: the areas
-- under your skill (chance 0), the lowest need first; nothing: the areas
-- whose table has nothing to sell for a player without the quest (quest
-- fish only), by area. Neither of the last two ranks. Without Fishing
-- (noSkill) nothing ranks.
function G.FinishFish(st, list, opts, key)
	local ranked, below, nothing = {}, {}, {}
	for _, entry in ipairs(list) do
		if entry.perCatch <= 0 then
			nothing[#nothing + 1] = entry
		elseif entry.chance > 0 then
			ranked[#ranked + 1] = entry
		else
			below[#below + 1] = entry
		end
	end
	table.sort(nothing, function(a, b) return a.area < b.area end)
	table.sort(ranked, function(a, b)
		if a.gph ~= b.gph then return a.gph > b.gph end
		return a.area < b.area
	end)
	table.sort(below, function(a, b)
		local na, nb = a.fish.need or 0, b.fish.need or 0
		if na ~= nb then return na < nb end
		if a.perCatch ~= b.perCatch then return a.perCatch > b.perCatch end
		return a.area < b.area
	end)
	local best = ranked[1] and ranked[1].gph or 0
	for _, entry in ipairs(ranked) do
		if best > 0 and entry.gph >= best * (1 - G.TOP) then
			entry.group = "top"
		elseif best > 0 and entry.gph >= best * (1 - G.GOOD) then
			entry.group = "good"
		end
	end
	lastState = st
	return { key = key, kind = "fish", entries = ranked, below = below, nothing = nothing, options = opts,
		noScan = not st.any, noSkill = opts.skill == nil, skill = opts.skill, casts = opts.casts, cut = st.cut,
		at = st.now }
end

function G:RankFishNow(opts)
	local LD = Data()
	if not LD then return nil end
	opts = self:FishOptions(opts)
	local st = State(opts)
	lastState = st
	local key = G.FishKey(st, opts)
	if results[key] then return results[key] end
	local list = {}
	for area in pairs(type(LD.goldFish) == "table" and LD.goldFish or {}) do
		local fish = G.FishHeader(LD, area)
		if fish then list[#list + 1] = G.FishEntry(st, LD, fish, opts) end
	end
	local result = G.FinishFish(st, list, opts, key)
	results[key] = result
	return result
end

-- The fishing areas, a chunk per frame and never in combat, as Rank.
function G:RankFish(opts, fn)
	local LD = Data()
	if not LD then return nil end
	opts = self:FishOptions(opts)
	local st = State(opts)
	lastState = st
	return Ask("fish", opts, G.FishKey(st, opts), fn)
end

-- The name of an area in the client's language (AreaTable through the map
-- API), or nil.
function G:AreaName(area)
	local name = area and C_Map and C_Map.GetAreaInfo and E.PlainCall(C_Map.GetAreaInfo, area)
	if type(name) ~= "string" or name == "" then return nil end
	return name
end

-- Your catches in an area from the catch log (the account's): a subzone's
-- spot, or a zone without the spots that are fishing areas of their own.
-- nil when the names are not known.
local subAreas
function G:FishCatches(area)
	local LD = Data()
	local fish = LD and G.FishHeader(LD, area)
	if not fish then return nil end
	local log = E.GetGlobal and E:GetGlobal("FishingLog")
	local zones = type(log) == "table" and type(log.zones) == "table" and log.zones or {}
	local function Count(record) return type(record) == "table" and tonumber(record.catches) or 0 end
	if fish.zone ~= 0 then
		local zoneName, spot = self:AreaName(fish.zone), self:AreaName(area)
		if not (zoneName and spot) then return nil end
		local z = zones[zoneName]
		return Count(type(z) == "table" and type(z.spots) == "table" and z.spots[spot])
	end
	local name = self:AreaName(area)
	if not name then return nil end
	local z = zones[name]
	local total = Count(z)
	if not subAreas then
		subAreas = {}
		for id in pairs(LD.goldFish) do
			local sub = G.FishHeader(LD, id)
			if sub and sub.zone ~= 0 then
				local list = subAreas[sub.zone] or {}
				subAreas[sub.zone] = list
				list[#list + 1] = id
			end
		end
	end
	local spots = type(z) == "table" and type(z.spots) == "table" and z.spots or {}
	for _, id in ipairs(subAreas[area] or {}) do
		local spot = self:AreaName(id)
		if spot and spot ~= name then total = total - Count(spots[spot]) end
	end
	return max(0, total)
end

-- The sums behind one fishing area: the entry, the parts of a catch (most
-- valuable first), the chance with your skill and the need, the casts per
-- hour and where they come from, your catches there, the prices' age.
function G:ExplainFish(area, opts)
	local LD = Data()
	local fish = LD and G.FishHeader(LD, area)
	if not fish then return nil end
	opts = self:FishOptions(opts)
	local st = State(opts)
	lastState = st
	local parts = {}
	local worth = KillWorth(st, LD, fish, parts)
	local entry = G.FishEntry(st, LD, fish, opts)
	entry.parts, entry.noPrice, entry.share = parts, worth.noPrice, worth.top
	entry.skill, entry.need = opts.skill, fish.need
	entry.pace = self:FishPace()
	entry.noScan, entry.cut, entry.deUnsure = not st.any, st.cut, st.deUnsure
	local oldest, counted = nil, 0
	for _, part in ipairs(parts) do
		if counted >= 3 then break end
		counted = counted + 1
		if part.at and (not oldest or part.at < oldest) then oldest = part.at end
	end
	entry.priceAt = oldest
	entry.priceOld = oldest and st.now - oldest > G.OLD or nil
	entry.catches = self:FishCatches(area)
	return entry
end

---------------------------------------------------------------------------
-- Mining (the mining routes of Mining.lua): what one vein of each kind of
-- LD.goldMine brings, with the opens the core gives it on your skill
---------------------------------------------------------------------------
-- name -> { name, low, high (the vein's min and max success opens), text
-- (drops per open), coins, forever (one of Forever's own veins: G.FOREVER_VEINS) }
local mineHeaders = {}
function G.MineHeader(LD, name)
	local vein = mineHeaders[name]
	if vein ~= nil then return vein or nil end
	local text = type(LD.goldMine) == "table" and LD.goldMine[name]
	local forever = G.FOREVER_VEINS[name]
	if type(text) ~= "string" and forever then text = forever.opens .. "|" .. forever.drops end
	local low, high, drops
	if type(text) == "string" then low, high, drops = text:match("^(%d+):(%d+)|(.*)$") end
	if not low then
		mineHeaders[name] = false
		return nil
	end
	vein = { name = name, low = tonumber(low), high = tonumber(high), text = drops, coins = 0,
		forever = (type(LD.goldMine) ~= "table" or LD.goldMine[name] == nil) and forever ~= nil or nil }
	mineHeaders[name] = vein
	return vein
end

-- The opens one vein gives in the mean (mangos-classic src/game/Loot/
-- LootMgr.cpp, Loot::Release, a chest with minSuccessOpens and
-- maxSuccessOpens): after each open the core counts a use; below `low`
-- uses the vein is filled again for sure, from `high` uses it is gone, in
-- between it is filled again with 100 x 0.8 ^ (4 x uses / high) + skill /
-- (need + 25) percent (need: the vein's lock skill, the skill it needs).
function G.MineOpens(low, high, skill, need)
	low, high = tonumber(low) or 1, tonumber(high) or 1
	if low < 1 or high <= low then return 1 end   -- no min uses (data4 0): the core opens it once
	local bonus = (tonumber(skill) or 0) / ((tonumber(need) or 175) + 25)
	local opens, alive = 1, 1
	for uses = 1, high - 1 do
		local again = 1
		if uses >= low then again = min(1, G.MINE_RATE ^ (4 * uses / high) + bonus / 100) end
		alive = alive * again
		opens = opens + alive
	end
	return opens
end

-- Your mining skill, live: { rank, bonus (gear, the profession's skill
-- modifier), total } or nil without Mining.
function G:MineSkill()
	if not (GetProfessions and GetProfessionInfo) then return nil end
	local indexes = { E.PlainCallAll(GetProfessions) }
	for slot = 1, 6 do
		local index = indexes[slot]
		if type(index) == "number" then
			local _, _, rank, _, _, _, line, bonus = E.PlainCallAll(GetProfessionInfo, index)
			if line == G.MINING and type(rank) == "number" then
				bonus = tonumber(bonus) or 0
				return { rank = rank, bonus = bonus, total = max(0, rank + bonus) }
			end
		end
	end
end

-- Whether the loot data has the veins (con-8).
function G:HasMine()
	local LD = Data()
	return LD ~= nil and type(LD.goldMine) == "table"
end

-- The required skill of a vein (E.NodeSkill, Gathering/Skill.lua), or nil.
local function VeinNeed(name)
	local info = E.NodeSkill and E.NodeSkill.byName and E.NodeSkill.byName[name]
	return info and info.kind == "ore" and info.rank or nil
end
G.VeinNeed = VeinNeed

-- The worth of one vein: { name, perOpen, opens, perNode, need, unsure,
-- top, forever }. skill: the mining skill of the opens (nil: none learned).
local function VeinEntry(st, LD, vein, skill)
	local worth = KillWorth(st, LD, vein)
	local need = VeinNeed(vein.name)
	local opens = G.MineOpens(vein.low, vein.high, skill, need)
	return { name = vein.name, perOpen = worth.total, opens = opens, perNode = worth.total * opens, need = need,
		unsure = worth.unsure, top = worth.top, forever = vein.forever }
end

-- Mining options: skill (default your live skill; nil without Mining),
-- disenchant (default on; nothing a vein gives is disenchanted), and for
-- tests cut and factors.
function G:MineOptions(opts)
	local out = {}
	for k, v in pairs(opts or {}) do out[k] = v end
	if tonumber(out.skill) then
		out.skill = tonumber(out.skill)
	else
		local skill = self:MineSkill()
		out.skill = skill and skill.total or nil
	end
	return out
end

-- name -> VeinEntry for every vein of the data (and Forever's own), and the
-- price key they were worked out with (key): Mining.lua plans again when
-- it changes. Kept until the prices, the data or the skill change.
local mineValues
function G:MineValues(opts)
	local LD = Data()
	if not LD then return nil end
	opts = self:MineOptions(opts)
	local st = State(opts)
	local key = table.concat({ st.key, "mine", tostring(opts.skill) }, "|")
	if mineValues and mineValues.key == key then return mineValues end
	local out = { key = key, veins = {}, skill = opts.skill, noScan = not st.any, cut = st.cut, at = st.now }
	local names = {}
	for name in pairs(type(LD.goldMine) == "table" and LD.goldMine or {}) do names[name] = true end
	for name in pairs(G.FOREVER_VEINS) do names[name] = true end
	for name in pairs(names) do
		local vein = G.MineHeader(LD, name)
		if vein then out.veins[name] = VeinEntry(st, LD, vein, opts.skill) end
	end
	mineValues = out
	return out
end

-- The sums behind one kind of vein: its entry, the parts of one open (most
-- valuable first), the prices' age.
function G:ExplainMine(name, opts)
	local LD = Data()
	local vein = LD and G.MineHeader(LD, name)
	if not vein then return nil end
	opts = self:MineOptions(opts)
	local st = State(opts)
	local parts = {}
	local worth = KillWorth(st, LD, vein, parts)
	local entry = VeinEntry(st, LD, vein, opts.skill)
	entry.parts, entry.noPrice, entry.share = parts, worth.noPrice, worth.top
	entry.low, entry.high, entry.skill = vein.low, vein.high, opts.skill
	entry.noScan, entry.cut = not st.any, st.cut
	local oldest, counted = nil, 0
	for _, part in ipairs(parts) do
		if counted >= 3 then break end
		counted = counted + 1
		if part.at and (not oldest or part.at < oldest) then oldest = part.at end
	end
	entry.priceAt = oldest
	entry.priceOld = oldest and st.now - oldest > G.OLD or nil
	return entry
end

-- { state = "none" | "prices", market, at, items, partial, deUnsure }:
-- whether this realm and faction has saved prices, the last full scan, and
-- whether the current sums left out a disenchant material with only 1-2
-- days of prices.
function G:ScanState()
	local prices = Prices()
	local any = prices.any and prices.any() or false
	local scan = prices.lastScan and prices.lastScan()
	return { state = any and "prices" or "none", market = prices.market and prices.market() or nil,
		at = type(scan) == "table" and scan.at or nil, items = type(scan) == "table" and scan.items or nil,
		partial = type(scan) == "table" and scan.partial or nil, deUnsure = lastState and lastState.deUnsure or nil }
end

local SOURCES = {
	usual = function() return L["auction, median of 14 days"] end,
	unsure = function() return L["auction, unsure"] end,
	vendor = function() return L["no auction price"] end,
	grey = function() return L["grey: vendor price"] end,
	bound = function() return L["bound: vendor price"] end,
	disenchant = function() return L["Disenchant"] end,
	lump = function() return L["vendor price"] end,
	noScan = function()
		return L["No auction scan yet: the values are vendor prices. A full scan at the auction house makes them more accurate."]
	end,
	top = function() return L["Top spots"] end,
	deDays = function() return L["Disenchant value from 3 days of prices"] end,
	good = function() return L["Good spots"] end,
}

-- The words for a price source (Explain's parts: usual, unsure, vendor,
-- grey, bound, disenchant; lump), a group (top, good), the hint without a
-- scan (noScan) or the note that disenchanting waits for 3 days of material
-- prices (deDays; Explain's and ScanState's deUnsure).
function G:SourceText(source)
	local text = SOURCES[source]
	return text and text() or nil
end

---------------------------------------------------------------------------
-- Keeping the sums fresh
---------------------------------------------------------------------------
-- New data: forget everything, decoded records included.
function G:Invalidate()
	version = version + 1
	lastState, instanceMaps, farmed, fishPace, subAreas, mineValues = nil, nil, nil, nil, nil, nil
	wipe(zoneNames)
	wipe(fishHeaders)
	wipe(mineHeaders)
	wipe(states)
	wipe(results)
	wipe(headers)
	wipe(refFlats)
	wipe(itemCache)
	Changed()
end

-- Prices, enchanters: the sums go, the decoded records stay.
local function PricesChanged()
	version = version + 1
	lastState, mineValues = nil, nil
	wipe(states)
	wipe(results)
	Changed()
end
G.PricesChanged = PricesChanged

local pricesPending = false
local function OnPrice()
	if pricesPending then return end
	pricesPending = true
	C_Timer.After(G.PRICE_DELAY, function()
		pricesPending = false
		PricesChanged()
	end)
end
G.OnPrice = OnPrice

-- A Farming session saved or deleted: the measurements again ("farm", the
-- page paints its notes); the lists only when the pace factor they use
-- changed (it is part of their key).
local function OnFarm()
	local before = farmed and farmed.pace.applies and farmed.pace.used or nil
	farmed = nil
	if not LG.active then return end
	if LG.Fire then LG:Fire("farm") end
	local after = G:PaceFactor()
	if after ~= before then
		-- The lists of the old factor go; those of the model (tempo 1, the
		-- switch off) stay.
		for key, result in pairs(results) do
			if result.options.tempo ~= 1 then results[key] = nil end
		end
		Changed()
	end
end
G.OnFarm = OnFarm

-- A Fishing session saved: "fish" (the page paints its head and notes); the
-- fishing lists only when your casts per hour changed (part of their key).
local function OnFish()
	local before = fishPace and fishPace.value or nil
	fishPace = nil
	if not LG.active then return end
	if LG.Fire then LG:Fire("fish") end
	if G:FishPace().value ~= before then
		for key, result in pairs(results) do
			if result.kind == "fish" then results[key] = nil end
		end
		Changed()
	end
end
G.OnFish = OnFish

-- The fishing skill (with pole and lure) is part of each fishing list's
-- key: a new one tells an open page to rank again.
local fishSkillSeen
local function FishSkillMaybeChanged()
	local skill = G:FishSkill()
	local total = skill and skill.total or 0
	if fishSkillSeen == nil then
		fishSkillSeen = total
		return
	end
	if total == fishSkillSeen then return end
	fishSkillSeen = total
	if LG.active then Changed() end
end
G.FishSkillMaybeChanged = FishSkillMaybeChanged

-- Mob and Loot Info recorded corpses: "seen" with the creatures (the page
-- fills their lines again; the sums stay).
G.seen = {}
local function OnSeen(npcs)
	if not LG.active then return end
	for npc in pairs(type(npcs) == "table" and npcs or {}) do G.seen[npc] = true end
	if LG.Fire then LG:Fire("seen") end
end
G.OnSeen = OnSeen

local function MobInfo()
	return E.GetModule and E:GetModule("MobInfo")
end

function LG:OnDisableGold()
	local farming = E.Farming
	if farming and farming.UnregisterCallback then farming:UnregisterCallback(G) end
	local fishing = E.Fishing
	if fishing and fishing.UnregisterCallback then fishing:UnregisterCallback(G) end
	local mobInfo = MobInfo()
	if mobInfo and mobInfo.UnregisterCallback then mobInfo:UnregisterCallback(G) end
	farmed, fishPace, fishSkillSeen = nil, nil, nil
end

function LG:OnEnableGold()
	-- The Farming bar's sessions (it does not know the Loot Guide).
	local farming = E.Farming
	if farming and farming.RegisterCallback then farming:RegisterCallback(G, OnFarm) end
	-- The Fishing module's sessions (it does not know the Loot Guide either).
	local fishing = E.Fishing
	if fishing and fishing.RegisterCallback then fishing:RegisterCallback(G, OnFish) end
	fishSkillSeen = nil
	FishSkillMaybeChanged()
	-- Mob and Loot Info's new corpses (the drop check of their lines).
	local mobInfo = MobInfo()
	if mobInfo and mobInfo.RegisterCallback then mobInfo:RegisterCallback(G, OnSeen) end
	local A = E.modules and E.modules.Auction
	if A and A.RegisterPriceListener then A:RegisterPriceListener(G, OnPrice) end
	-- The level (the fight time and the level filter) is part of each rank key;
	-- a new level drops the old lists.
	self:Listen("PLAYER_LEVEL_UP", "gold", function()
		wipe(results)
		Changed()
	end)
	-- A profession change can change what disenchanting counts. The
	-- enchanters (SkillKey) are part of each sum's key, so a list made before
	-- is never reused; the lists are dropped and the page told only when they
	-- really changed (an enchanter came or went; the skill only while a band
	-- asks for one). The game's event and the Characters module's "Updated"
	-- (it saves a twink's professions a moment later) both end here, so one
	-- change is one new list.
	local function SkillsMaybeChanged()
		if skillSeen == nil or SkillKey(G:EnchantingSkills()) == skillSeen then return end
		skillSeen = nil
		lastState = nil
		wipe(states)
		wipe(results)
		Changed()
	end
	G.SkillsMaybeChanged = SkillsMaybeChanged
	self:Listen("SKILL_LINES_CHANGED", "gold", function()
		SkillsMaybeChanged()
		FishSkillMaybeChanged()
	end)
	-- A pole put on or off, a lure applied or run out: whether the client
	-- sends SKILL_LINES_CHANGED then is not known offline, so the fishing
	-- skill is compared here too (one comparison).
	self:Listen("PLAYER_EQUIPMENT_CHANGED", "goldfish", FishSkillMaybeChanged)
	self:Listen("UNIT_INVENTORY_CHANGED", "goldfish", function(_, unit)
		if unit == "player" then FishSkillMaybeChanged() end
	end)
	local store = E.Characters
	if store and store.RegisterCallback then
		store.RegisterCallback(G, "Updated", function(_, _, section)
			if section == "professions" or section == "login" or section == "skip" then SkillsMaybeChanged() end
		end)
	end
	self:On("gold", function(changed)
		if changed.data then G:Invalidate() end
	end)
end
