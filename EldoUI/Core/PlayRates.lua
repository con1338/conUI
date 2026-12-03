-- EldoUI play rates: one session count of the player's own gold, XP, and reputation,
-- read by every place that shows a rate or a time to level (the XP bar
-- tooltip, the Info Bar's Gold per hour, XP per hour and Time to level
-- blocks, and My Adventure's pace), so they always agree.
--
-- The rate is the session's average for its first hour, then the last 60
-- minutes (one count per minute). For the first two minutes there is no
-- rate, so a single kill or sale never reads as a huge one. Only online
-- time counts. The session is kept per character over a reload, and starts
-- again after a log-out longer than the Info Bar's "New session after a
-- log-out of" setting.
--
--   E.PlayRates:Rate("xp" | "money")  per hour, or nil before two minutes
--   E.PlayRates:Rate("reputation", name)  net reputation per hour for the named faction
--   E.PlayRates:OutdoorXPRate()       per hour outside instances, when measured
--   E.PlayRates:TimeToLevel()         seconds to the next level, or nil
--   E.PlayRates:Elapsed()             online seconds in the session
--   E.PlayRates:Basis()               "hour" (the last 60 minutes) or
--                                     "session" (the whole session so far)
--   E.PlayRates:BasisText()           the same as a tooltip text
--   E.PlayRates:BestHour()            the best full hour of net gold
--   E.PlayRates.session               { earned, spent, xp, ... } read only
--   E.PlayRates:Reset()               start the session again
--   E.PlayRates:OnChange(fn)          fn() after a reset or a restart
--
-- Rules (Forever): only the player's own money, XP, and reputation, as the game reports
-- them; every value is checked for a secret before any math. Nothing is
-- posted to chat.
local _, E = ...
local L = E.L

local IsSecret = E.Secret
local HOUR = 3600
local MIN_TIME = 120 -- seconds of play before a rate is shown
local WINDOW = 60    -- minute counts the rate reads once the session is an hour old
local RESUME = 30    -- minutes, when the Info Bar has no setting yet

local Rates = { MIN_TIME = MIN_TIME }
E.PlayRates = Rates

local function Plain(value)
	if IsSecret(value) or type(value) ~= "number" then return nil end
	return value
end

-- session = { elapsed (online seconds before `since`), since (GetTime while
-- counting), earned, spent, xp, minutes = { { at = minute, money, xp } },
-- hours = { [hour] = net money } }
local function NewSession()
	return { elapsed = 0, earned = 0, spent = 0, xp = 0, reputation = {}, minutes = {}, hours = {}, outdoor = {} }
end
Rates.NewSession = NewSession

local watchers = {}
function Rates:OnChange(fn)
	watchers[#watchers + 1] = fn
end

local function Changed()
	for _, fn in ipairs(watchers) do
		local ok, err = pcall(fn)
		if not ok then geterrorhandler()(err) end
	end
end

function Rates:Elapsed()
	local s = self.session
	if not s then return 0 end
	return s.elapsed + (s.since and math.max(GetTime() - s.since, 0) or 0)
end

-- One gain (or loss) into this minute's and this hour's count.
function Rates:Add(money, xp, faction, reputation)
	local s = self.session
	if not s then return end
	local elapsed = self:Elapsed()
	local minute = math.floor(elapsed / 60)
	local last = s.minutes[#s.minutes]
	if not (last and last.at == minute) then
		last = { at = minute, money = 0, xp = 0 }
		table.insert(s.minutes, last)
	end
	last.money, last.xp = last.money + money, last.xp + xp
	if faction then
		last.reputation = last.reputation or {}
		last.reputation[faction] = (last.reputation[faction] or 0) + reputation
	end
	while s.minutes[1] and s.minutes[1].at <= minute - WINDOW do table.remove(s.minutes, 1) end
	if money ~= 0 then
		local hour = math.floor(elapsed / HOUR) + 1
		s.hours[hour] = (s.hours[hour] or 0) + money
	end
end

-- Per hour of the session's average (first hour) or the last 60 minutes;
-- nil before MIN_TIME. field: "money" (net) or "xp".
function Rates:Rate(field, faction)
	local s = self.session
	local elapsed = self:Elapsed()
	if not s or elapsed < MIN_TIME then return nil end
	local from, span = 0, elapsed
	if elapsed > HOUR then
		from = math.floor(elapsed / 60) - (WINDOW - 1)
		span = elapsed - from * 60
	end
	local sum = 0
	for _, entry in ipairs(s.minutes) do
		if entry.at >= from then
			local value = entry[field]
			if field == "reputation" then value = value and value[faction] end
			sum = sum + (value or 0)
		end
	end
	return sum / span * HOUR
end

-- Outdoor time uses the same online-minute window as the shared rates.
-- Keep the numerator and denominator in the same observed area.
local function OutdoorBucket(session, minute)
	local bucket = session.outdoor[minute]
	if not bucket then
		bucket = { seconds = 0, xp = 0 }
		session.outdoor[minute] = bucket
	end
	return bucket
end

local function AddOutdoorTime(session, elapsed)
	local at = session.outdoorAt
	if not at then return end
	local oldest = math.max(0, math.floor(elapsed / 60) - WINDOW + 1)
	if oldest > (session.outdoorOldest or 0) then
		for minute in pairs(session.outdoor) do
			if minute < oldest then session.outdoor[minute] = nil end
		end
		session.outdoorOldest = oldest
	end
	at = math.max(at, oldest * 60)
	while at < elapsed do
		local minute = math.floor(at / 60)
		local stop = math.min(elapsed, (minute + 1) * 60)
		local bucket = OutdoorBucket(session, minute)
		bucket.seconds = bucket.seconds + stop - at
		at = stop
	end
	session.outdoorAt = elapsed
end

function Rates:ReadXPContext()
	local session = self.session
	if not (session and session.since) then return end
	local elapsed = self:Elapsed()
	AddOutdoorTime(session, elapsed)
	session.outdoorAt = E.PlainCall(IsInInstance) == false and elapsed or nil
end

function Rates:OutdoorXPRate()
	local session = self.session
	if not session then return nil end
	self:ReadXPContext()
	local oldest = math.max(0, math.floor(self:Elapsed() / 60) - WINDOW + 1)
	local xp, seconds = 0, 0
	for minute, bucket in pairs(session.outdoor) do
		if minute >= oldest then xp, seconds = xp + bucket.xp, seconds + bucket.seconds end
	end
	if seconds >= MIN_TIME and xp > 0 then return xp * HOUR / seconds end
end

-- What the rate reads: the last hour, or the whole session while it is
-- younger than an hour.
function Rates:Basis()
	return self:Elapsed() > HOUR and "hour" or "session"
end

-- The same, for a tooltip: "the last hour" or "this session, 14 min".
function Rates:BasisText()
	if self:Basis() == "hour" then return L["the last hour"] end
	return L["this session, %s"]:format(E:FormatDuration(self:Elapsed(), "long"))
end

-- Seconds to the next level at the current XP rate, or nil.
function Rates:TimeToLevel()
	local rate = self:Rate("xp")
	local current, maximum = Plain(UnitXP("player")), Plain(UnitXPMax("player"))
	if not (rate and rate > 0 and current and maximum) then return nil end
	return (maximum - current) / rate * HOUR
end

-- The best complete hour of the session (net money), or nil.
function Rates:BestHour()
	local s = self.session
	if not s then return nil end
	local current = math.floor(self:Elapsed() / HOUR) + 1
	local best
	for hour = 1, current - 1 do
		local value = s.hours[hour] or 0
		if not best or value > best then best = value end
	end
	return best
end

-- Starts every session count again: earned, spent, XP and the hours.
function Rates:Reset()
	local counting = self.session and self.session.since ~= nil
	self.session = NewSession()
	if counting then self.session.since = GetTime() end
	self.lastMoney = Plain(GetMoney())
	self:ReadXP()
	self:ReadXPContext()
	Changed()
end

---------------------------------------------------------------------------
-- Money, XP, and reputation
---------------------------------------------------------------------------
function Rates:TrackMoney()
	local money = Plain(GetMoney())
	if not (money and self.session) then return end
	local last = self.lastMoney
	self.lastMoney = money
	if not last or money == last then return end
	local delta = money - last
	if delta > 0 then
		self.session.earned = self.session.earned + delta
	else
		self.session.spent = self.session.spent - delta
	end
	self:Add(delta, 0)
end

local function FactionName(value)
	if not IsSecret(value) and type(value) == "string" and value ~= "" then return value end
end

local function ReputationAmount(value)
	value = not IsSecret(value) and tonumber(value) or nil
	if value and value > -math.huge and value < math.huge and value % 1 == 0 then return value end
end

-- The numeric chat message is the only delta. UPDATE_FACTION also fires for
-- the same gain and for changes that contain no gain, such as watching a faction.
function Rates:TrackReputation(text)
	local s = self.session
	if not s then return end
	local fields = E.ChatParse:Parse("rep", text)
	local name = fields and FactionName(fields.faction)
	if not name then return end
	local loss = ReputationAmount(fields.loss)
	local amount = loss and -math.abs(loss) or ReputationAmount(fields.amount)
	if not amount or amount == 0 then return end
	s.reputation = s.reputation or {}
	s.reputation[name] = (s.reputation[name] or 0) + amount
	self:Add(0, 0, name, amount)
end

local function ReadableTable(value)
	return type(value) == "table" and (not canaccesstable or canaccesstable(value))
end

-- A plain snapshot shared by the two reputation displays. Unreadable
-- progress remains unavailable while a readable faction name can still match gains.
function Rates:WatchedReputation()
	local faction = E.PlainCall(C_Reputation and C_Reputation.GetWatchedFactionData)
	local name = ReadableTable(faction) and FactionName(faction.name)
	if not name then return end
	local id, reaction = Plain(faction.factionID), Plain(faction.reaction)
	local data = {
		name = name, factionID = id, reaction = reaction,
		standing = reaction and _G["FACTION_STANDING_LABEL" .. reaction] or nil,
		currentReactionThreshold = Plain(faction.currentReactionThreshold),
		nextReactionThreshold = Plain(faction.nextReactionThreshold),
		currentStanding = Plain(faction.currentStanding),
	}
	local friendship = id and E.PlainCall(C_GossipInfo and C_GossipInfo.GetFriendshipReputation, id)
	if ReadableTable(friendship) and (Plain(friendship.friendshipFactionID) or 0) > 0 then
		data.currentReactionThreshold = Plain(friendship.reactionThreshold)
		data.currentStanding = Plain(friendship.standing)
		local nextThreshold = friendship.nextThreshold
		data.nextReactionThreshold = Plain(nextThreshold)
		if not IsSecret(nextThreshold) and nextThreshold == nil then data.nextReactionThreshold = data.currentStanding end
		data.standing = FactionName(friendship.reaction) or data.standing
	end
	return data
end

function Rates:ReputationStats(faction)
	local totals = self.session and self.session.reputation or {}
	local name = faction and faction.name
	local rate, seconds
	if name then
		rate = self:Rate("reputation", name)
		local low, high, value = faction.currentReactionThreshold, faction.nextReactionThreshold, faction.currentStanding
		if rate and rate > 0 and low and high and value and value >= low and value < high then
			seconds = (high - value) / rate * HOUR
		end
	end
	return { name = name, gained = name and totals[name] or 0, perHour = rate, seconds = seconds, totals = totals }
end

local function SignedReputation(amount)
	local rounded = math.floor(math.abs(amount) + 0.5)
	local sign = rounded == 0 and "" or (amount < 0 and "-" or "+")
	return sign .. E:FormatNumber(rounded, "full")
end

function Rates:AddReputationTooltip(tooltip, faction)
	if not self.session then return end
	local stats = self:ReputationStats(faction)
	if not stats.name and not next(stats.totals) then return end
	tooltip:AddLine(" ")
	E.UIKit.TipTitle(tooltip, L["This session"])
	if stats.name then
		E.UIKit.TipPair(tooltip, L["Reputation change"], SignedReputation(stats.gained))
		E.UIKit.TipPair(tooltip, L["Per hour"], stats.perHour and SignedReputation(stats.perHour) or "–")
		if stats.seconds then E.UIKit.TipPair(tooltip, L["Time to next standing"], E:FormatDuration(stats.seconds, "long")) end
	end
	local others = {}
	for name in pairs(stats.totals) do if name ~= stats.name then others[#others + 1] = name end end
	table.sort(others)
	for _, name in ipairs(others) do E.UIKit.TipPair(tooltip, name, SignedReputation(stats.totals[name])) end
end

-- The XP reading the next gain is counted from.
function Rates:ReadXP()
	self.lastXP, self.lastXPMax = Plain(UnitXP("player")), Plain(UnitXPMax("player"))
end

-- A drop in XP is a new level: what was left to it plus the new XP.
function Rates:TrackXP()
	if not self.session then return end
	local xp, maximum = Plain(UnitXP("player")), Plain(UnitXPMax("player"))
	if not (xp and maximum) then return end
	local last, lastMax = self.lastXP, self.lastXPMax
	self.lastXP, self.lastXPMax = xp, maximum
	if not (last and lastMax) then return end
	local gained = xp >= last and xp - last or (lastMax - last) + xp
	if gained > 0 then
		self.session.xp = self.session.xp + gained
		self:Add(0, gained)
		self:ReadXPContext()
		local at = self.session.outdoorAt
		if at then
			local bucket = OutdoorBucket(self.session, math.floor(at / 60))
			bucket.xp = bucket.xp + gained
		end
	end
end

---------------------------------------------------------------------------
-- Over a reload: saved per character at log-out
---------------------------------------------------------------------------
E:RegisterPrivate("infoBarSession", {})

local function ResumeLimit()
	local infoBar = E.modules and E.modules.InfoBar
	return (tonumber(infoBar and infoBar.db and infoBar.db.sessionResume) or RESUME) * 60
end

function Rates:Save()
	local store = E:GetPrivate("infoBarSession")
	local s = self.session
	if not (store and s) then return end
	self:ReadXPContext()
	store.session = {
		savedAt = time(), elapsed = math.floor(self:Elapsed()), earned = s.earned, spent = s.spent, xp = s.xp,
		minutes = s.minutes, hours = s.hours, outdoor = s.outdoor, reputation = s.reputation, reputationLocale = GetLocale(),
	}
end

local function RestoreReputation(values)
	local out = {}
	for name, amount in pairs(type(values) == "table" and values or {}) do
		amount = ReputationAmount(amount)
		if FactionName(name) and amount then out[name] = amount end
	end
	return out
end

-- The saved session when the log-out was short enough, else a new one.
function Rates:Restore()
	local store = E:GetPrivate("infoBarSession")
	local saved = store and store.session
	if store then store.session = nil end
	if type(saved) ~= "table" or type(saved.savedAt) ~= "number" or type(saved.elapsed) ~= "number"
		or time() - saved.savedAt > ResumeLimit() then
		return NewSession()
	end
	local s = NewSession()
	local sameLocale = saved.reputationLocale == GetLocale()
	if sameLocale then s.reputation = RestoreReputation(saved.reputation) end
	s.elapsed = math.max(saved.elapsed, 0)
	s.earned, s.spent, s.xp = tonumber(saved.earned) or 0, tonumber(saved.spent) or 0, tonumber(saved.xp) or 0
	for _, entry in ipairs(type(saved.minutes) == "table" and saved.minutes or {}) do
		if type(entry) == "table" and tonumber(entry.at) then
			s.minutes[#s.minutes + 1] = { at = tonumber(entry.at), money = tonumber(entry.money) or 0, xp = tonumber(entry.xp) or 0,
				reputation = sameLocale and entry.reputation and RestoreReputation(entry.reputation) or nil }
		end
	end
	for hour, value in pairs(type(saved.hours) == "table" and saved.hours or {}) do
		if tonumber(hour) and tonumber(value) then s.hours[tonumber(hour)] = tonumber(value) end
	end
	local current = math.floor(s.elapsed / 60)
	for minute, bucket in pairs(type(saved.outdoor) == "table" and saved.outdoor or {}) do
		minute = tonumber(minute)
		if type(bucket) == "table" and minute and minute >= math.max(0, current - WINDOW + 1) and minute <= current
			and math.floor(minute) == minute then
			s.outdoor[minute] = { seconds = math.max(0, math.min(60, tonumber(bucket.seconds) or 0)), xp = math.max(0, tonumber(bucket.xp) or 0) }
		end
	end
	return s
end

-- Counting starts at login whatever modules are on.
function Rates:Enable()
	if not self.session then self.session = self:Restore() end
	self.session.since = GetTime()
	self.lastMoney = Plain(GetMoney())
	self:ReadXP()
	self:ReadXPContext()
	if not self.events then
		self.events = CreateFrame("Frame")
		self.events:SetScript("OnEvent", function(_, event, unit)
			if event == "PLAYER_MONEY" then
				Rates:TrackMoney()
			elseif event == "PLAYER_XP_UPDATE" then
				if unit == nil or unit == "player" then Rates:TrackXP() end
			elseif event == "CHAT_MSG_COMBAT_FACTION_CHANGE" then
				Rates:TrackReputation(unit)
			elseif event == "PLAYER_LOGOUT" then
				Rates:Save()
			else
				Rates:ReadXPContext()
			end
		end)
	end
	for _, event in ipairs({ "PLAYER_MONEY", "PLAYER_XP_UPDATE", "CHAT_MSG_COMBAT_FACTION_CHANGE",
		"PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
		self.events:RegisterEvent(event)
	end
	Changed()
end

-- Stops counting (the clock and the events) until Enable.
function Rates:Disable()
	if self.events then self.events:UnregisterAllEvents() end
	local s = self.session
	if s and s.since then
		AddOutdoorTime(s, self:Elapsed())
		s.outdoorAt = nil
		s.elapsed, s.since = self:Elapsed(), nil
	end
end

E:RegisterEvent("PLAYER_LOGIN", function() Rates:Enable() end, Rates)
