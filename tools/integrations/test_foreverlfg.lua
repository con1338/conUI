-- Offline test for ForeverLFG's whispers in other words and in the reader's
-- language (EldoUI/Modules/IntegrationsForeverLFG.lua). Run from the
-- repository root:
--   lua5.1 tools/integrations/test_foreverlfg.lua
-- Asked for on 27.12.2026: the whisper ForeverLFG's "Write" button opens is
-- the same text every time and always English. Wanted: another wording each
-- time, and German or English by the player it goes to (English when that
-- is not known), without a change to ForeverLFG that an update undoes.
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua)
-- next to a model of ForeverLFG, written after what 0.9.47 does, not its
-- code:
--   * ForeverLFGCharacterDB holds leaderWhisperLanguage and the three text
--     templates, read at the click; a template that is no string means its
--     default text;
--   * its list is a nameless frame in LFGBrowseFrame with a ScrollBox and a
--     selectionBehavior; a row has resultID and ForeverLFGContact (the
--     button), which it gets after the row is there; the classic layout has
--     one button under the list, with ForeverLFGMarks;
--   * a text that still stands there for a player is kept, also when a
--     whisper to somebody else was opened in between; "({role})" goes
--     without a role; a player already written to gets an empty whisper. In
--     the first and the last case ForeverLFG reads no template.
-- Checked: ForeverLFG's settings are the same after a click, also when its
-- click fails; the wording changes and comes round; every text has its
-- placeholders, fits a whisper and reads well without a role; a text of the
-- player's own stays; the language from a search (one, several, two at
-- once, too late, refused by the game), from chat and whispers (Danish,
-- Dutch and others are not German), from Shift-click, which also renews an
-- untouched text and keeps a changed one, and then keeps no language
-- either; names with and without realm; what is saved is bounded; secret values; the switches; no errors.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/integrations/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end
local function Equal(got, want, what)
	Check(got == want, ("%s: got %s, want %s"):format(what, tostring(got), tostring(want)))
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
for _, name in ipairs({ "EldoUI_Locale_deDE" }) do World.AddAddon(name) end
World.Install()

-- A value the game keeps secret.
local SECRET = setmetatable({}, { __tostring = function() error("a secret was read") end })
rawset(_G, "issecretvalue", function(value) return value == SECRET end)

local clock, shift, combat, size = 1000, false, false, 0
rawset(_G, "GetTime", function() return clock end)
rawset(_G, "IsShiftKeyDown", function() return shift end)
rawset(_G, "InCombatLockdown", function() return combat end)
rawset(_G, "GetNumGroupMembers", function() return size end)
rawset(_G, "GetNormalizedRealmName", function() return "MyRealm" end)

---------------------------------------------------------------------------
-- Model of the group finder
---------------------------------------------------------------------------
local results = {}
local searches = 0
local LFG = _G.C_LFGList
rawset(LFG, "Search", function() searches = searches + 1 end)
rawset(LFG, "GetSearchResults", function()
	local ids = {}
	for id in pairs(results) do ids[#ids + 1] = id end
	table.sort(ids)
	return #ids, ids
end)
rawset(LFG, "GetSearchResultInfo", function(id) return results[id] and results[id].info end)
rawset(LFG, "GetSearchResultPlayerInfo", function(id) return results[id] and { lfgRoles = results[id].roles or {} } end)

local browse = CreateFrame("Frame", "LFGBrowseFrame", UIParent)
local initialized = {}
rawset(_G, "ScrollUtil", { AddInitializedFrameCallback = function(box, callback) initialized[#initialized + 1] = { box, callback } end })

local function Listing(id, name, members, roles)
	results[id] = { info = { leaderName = name, numMembers = members or 1, hasSelf = false }, roles = roles }
end

World.phase = "load"
World.LoadAddOn("EldoUI")
local E = World.addons.EldoUI.ns

---------------------------------------------------------------------------
-- Model of ForeverLFG (after 0.9.47)
---------------------------------------------------------------------------
_G.ForeverLFGCharacterDB = { mode = "off", auto = true, recruit = {} }
local db = _G.ForeverLFGCharacterDB
local DEFAULT = { leader = "Hi! Level {level} {class} ({role}).", dungeon = "Group for {dungeons}. Join as {role}?", open = "Group. Join as {role}?" }
local WORDS = {
	enUS = { role = "a healer or DPS", own = "DPS", class = "Mage", dungeon = "Blackfathom Deeps" },
	deDE = { role = "Heiler oder DD", own = "DPS", class = "Magier", dungeon = "Tiefschwarze Grotte" },
}
local ownRole, noDungeon, breaks = true, false, false
local contacted, used = {}, nil
local writes, refuse = 0, nil

-- The game's chat edit box.
local box = CreateFrame("EditBox", "TestEditBox", UIParent)
local boxText, focus = "", nil
rawset(box, "GetText", function() return boxText end)
rawset(box, "SetText", function(_, text) boxText = text end)
rawset(_G, "GetCurrentKeyBoardFocus", function() return focus end)
local target
local parked = {} -- texts that stand for a player while another one's is open
local function CloseBox() boxText, focus, target = "", nil, nil end

local function Write(id)
	local info = results[id].info
	local name, solo = info.leaderName, info.numMembers == 1
	used = nil
	writes = writes + 1
	if refuse and writes >= refuse then return end -- "wait for the search"
	-- It looks for its settings of old at every click, a field that is empty.
	if db.recruitWhisperTemplate ~= nil then error("ForeverLFG found an old setting") end
	if target == name and boxText ~= "" then focus = box return end -- goes on with the text there
	if target and boxText ~= "" then parked[target] = boxText end
	if parked[name] then
		boxText, target, focus, parked[name] = parked[name], name, box, nil
		return
	end
	if contacted[name] then
		boxText, target, focus = "", name, box
		return
	end
	if breaks then error("ForeverLFG broke") end
	local language = WORDS[db.leaderWhisperLanguage or "enUS"]
	local template
	if solo then
		template = noDungeon and (db.recruitNoDungeonWhisperTemplate or DEFAULT.open) or (db.recruitDungeonWhisperTemplate or DEFAULT.dungeon)
	else
		template = db.leaderWhisperTemplate or DEFAULT.leader
		if not ownRole then template = template:gsub(" ?%(%s*{role}%s*%)", "") end
	end
	used = { template = template, language = db.leaderWhisperLanguage }
	local has = false
	for _, on in pairs(results[id].roles or {}) do has = has or on end
	boxText = (template:gsub("{(%a+)}", { dungeons = noDungeon and "" or language.dungeon,
		role = solo and (has and size < 5 and language.role or "") or language.own, class = language.class, level = "24" }))
	target, focus = name, box
end

local function Button(parent)
	local button = CreateFrame("Button", nil, parent)
	local sent = false
	button.ForeverLFGMarks = { Sent = { IsShown = function() return sent end } }
	button.Mark = function(_, on) sent = on end
	return button
end

local list = CreateFrame("Frame", nil, browse)
rawset(list, "ScrollBox", CreateFrame("Frame", nil, list))
local rows, picked = {}, nil
rawset(list.ScrollBox, "ForEachFrame", function(_, fn) for _, row in ipairs(rows) do fn(row) end end)
rawset(list, "selectionBehavior", { GetSelectedElementData = function() return { picked and { data = { resultID = picked } } } end })
local footer = Button(list)
footer:SetScript("OnClick", function() Write(picked) end)

local function Row(id)
	local row = CreateFrame("Frame", nil, list.ScrollBox)
	row.resultID = id
	rows[#rows + 1] = row
	for _, entry in ipairs(initialized) do if entry[1] == list.ScrollBox then entry[2](nil, row) end end
	-- ForeverLFG's own callback comes later: the button is not there yet.
	row.ForeverLFGContact = Button(row)
	row.ForeverLFGContact:SetScript("OnClick", function() Write(row.resultID) end)
	return row.ForeverLFGContact
end

-- As the game does it: the three scripts one after the other.
local function Click(button, withShift)
	shift = withShift or false
	for _, script in ipairs({ "PreClick", "OnClick", "PostClick" }) do
		local fn = button:GetScript(script)
		if fn then pcall(fn, button, "LeftButton") end
	end
	shift = false
	return boxText
end
-- A click that opens a new text.
local function Fresh(button, withShift)
	CloseBox()
	return Click(button, withShift)
end
local function Snapshot()
	return table.concat({ tostring(db.leaderWhisperLanguage), tostring(db.leaderWhisperTemplate),
		tostring(db.recruitDungeonWhisperTemplate), tostring(db.recruitNoDungeonWhisperTemplate) }, "|")
end

-- The game loads the group finder's window later, on demand.
rawset(_G, "LFGBrowseFrame", nil)
World.addons.ForeverLFG = { name = "ForeverLFG", meta = { Title = "ForeverLFG" }, files = {}, demand = false }
table.insert(World.addonList, "ForeverLFG")
World.LoadAddOn("ForeverLFG")

World.phase = "PLAYER_LOGIN"
World.loggedIn = true
World.Fire("PLAYER_LOGIN")
World.phase = "PLAYER_ENTERING_WORLD"
World.Fire("PLAYER_ENTERING_WORLD", true, false)
World.phase = "timers"
World.RunTimers(5)
World.phase = "test"

local M = E.modules.Integrations
Check(M and M.active, "the Integrations module runs")
local X, cfg = M.foreverLFG, M.db.flfg
local TEXTS = X.texts
local names = E:GetGlobal("lfgLanguages").names
Check(cfg.enabled and cfg.variety and cfg.match, "the integration is on by default")
Equal(cfg.language, "enUS", "an unknown language is English by default")

local function Kind(template)
	for language, kinds in pairs(TEXTS) do
		for kind, texts in pairs(kinds) do
			for _, text in ipairs(texts) do if text == template then return language, kind end end
		end
	end
end
local function Refresh()
	M:OnProfileChanged()
	World.RunTimers(3)
end
local function Forget()
	M:ForgetForeverLFGLanguages()
	names = E:GetGlobal("lfgLanguages").names
end
-- One search and its answer. Listings come and go with it.
local function Search(filter, answer)
	_G.C_LFGList.Search(2, 0, 0, filter, false, nil, { 801 })
	if answer ~= false then
		World.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
		World.RunTimers(2)
	end
end
local ALL = { deDE = true, enUS = true, frFR = true }

---------------------------------------------------------------------------
-- The texts
---------------------------------------------------------------------------
local WANTS = { leader = { "{class}", "{level}", "({role})" }, dungeonRole = { "{dungeons}", "{role}" }, dungeon = { "{dungeons}" },
	openRole = { "{role}" }, open = {} }
local LEAST = { leader = 10, dungeonRole = 10, dungeon = 6, openRole = 6, open = 5 }
local LONG = { dungeons = "Scarlet Monastery - Cathedral oder Ausgrabungsstätte: Sumpfland", role = "Tank, Heiler oder DD", class = "Hexenmeister", level = "60" }
for _, language in ipairs({ "enUS", "deDE" }) do
	for kind, wants in pairs(WANTS) do
		local texts, seen = TEXTS[language][kind], {}
		Check(#texts >= LEAST[kind], ("%s %s has %d texts"):format(language, kind, #texts))
		for _, text in ipairs(texts) do
			local left = text
			for _, want in ipairs(wants) do
				local _, count = text:gsub(want:gsub("%p", "%%%0"), "")
				Equal(count, 1, ("%s once in %q"):format(want, text))
				left = left:gsub(want:gsub("%p", "%%%0"), "")
			end
			Check(not left:find("[{}|]"), ("no other placeholder in %q"):format(text))
			Check(not text:find("^%s*/") and not text:find("  ", 1, true), ("clean text %q"):format(text))
			Check(#text:gsub("{(%a+)}", LONG) <= 255, ("fits a whisper: %q"):format(text))
			Check(not seen[text], ("only once: %q"):format(text))
			seen[text] = true
		end
	end
end
-- Every text of a list comes before one comes again, never twice in a row.
do
	local last, twice, complete = nil, false, true
	for _ = 1, 40 do
		local round, count = {}, 0
		for _ = 1, #TEXTS.enUS.open do
			local text = X.NextText("enUS", "open")
			if text == last then twice = true end
			last = text
			if not round[text] then round[text], count = true, count + 1 end
		end
		if count ~= #TEXTS.enUS.open then complete = false end
	end
	Check(not twice, "no text twice in a row")
	Check(complete, "a round has every text")
end

---------------------------------------------------------------------------
-- The click
---------------------------------------------------------------------------
Listing(1, "Anna Berg", 1, { healer = true, dps = true })
Listing(2, "Bert Stein", 3)
Listing(3, "Carl Holz", 1, {})
-- After a /reload the window can show the last results without a search.
local early = Row(3)
rawset(_G, "LFGBrowseFrame", browse)
World.Fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
World.RunTimers(2)
browse:GetScript("OnShow")(browse)
World.RunTimers(2)
Check(early:GetScript("PreClick") ~= nil, "the buttons are found when the window opens, without a search")
Search(ALL)
local anna, bert, carl = Row(1), Row(2), Row(3)
Check(anna:GetScript("PreClick") == nil, "a new row's button is not hooked before ForeverLFG made it")
World.RunTimers(2)
Check(anna:GetScript("PreClick") ~= nil, "and it is hooked a frame later")
local hookedOnce = anna:GetScript("PreClick")
Search(ALL)
Check(anna:GetScript("PreClick") == hookedOnce, "a button is hooked only once")

local before = Snapshot()
local text = Fresh(anna)
local language, kind = Kind(used.template)
Equal(kind, "dungeonRole", "a player with a role gets a text with it")
Equal(language, "enUS", "nothing known: English")
Equal(used.language, "enUS", "ForeverLFG fills in English words")
Check(text:find("Blackfathom Deeps", 1, true) and text:find("a healer or DPS", 1, true), "the text has the dungeon and the role: " .. text)
Equal(Snapshot(), before, "ForeverLFG's settings are its own again after the click")
Fresh(bert)
Equal(select(2, Kind(used.template)), "leader", "a group gets a text to its leader")
Equal(Snapshot(), before, "also after a message to a leader")
Fresh(carl)
Equal(select(2, Kind(used.template)), "dungeon", "a player without a role gets a text without it")
noDungeon = true
Fresh(anna)
Equal(select(2, Kind(used.template)), "openRole", "no dungeon, with a role")
Fresh(carl)
Equal(select(2, Kind(used.template)), "open", "no dungeon and no role")
noDungeon = false
size = 5
Fresh(anna)
Equal(select(2, Kind(used.template)), "dungeon", "your group is full: ForeverLFG names no role")
size = 0
-- ForeverLFG's own filter: it names only roles you look for.
db.mode, db.auto, db.recruit = "recruit", false, { TANK = true }
Fresh(anna)
Equal(select(2, Kind(used.template)), "dungeon", "the filter wants none of the player's roles")
db.recruit = { HEALER = true }
Fresh(anna)
Equal(select(2, Kind(used.template)), "dungeonRole", "the filter wants one of them")
db.mode, db.auto, db.recruit = "off", true, {}

do
	local seen, count, last, twice = {}, 0, nil, false
	for _ = 1, #TEXTS.enUS.leader * 2 do
		local now = Fresh(bert)
		if now == last then twice = true end
		last = now
		if not seen[now] then seen[now], count = true, count + 1 end
	end
	Equal(count, #TEXTS.enUS.leader, "every wording came")
	Check(not twice, "the whisper is never the same twice in a row")
end

-- The classic layout's one button under the list.
picked = 2
Fresh(footer)
Equal(select(2, Kind(used.template)), "leader", "the button under the list writes to the picked row")
picked = nil
pcall(footer:GetScript("PreClick"), footer)
Equal(Snapshot(), before, "nothing picked: nothing changes")

-- ForeverLFG's click fails, or its PostClick never comes.
breaks = true
Fresh(anna)
breaks = false
Equal(Snapshot(), before, "a click that fails leaves the settings alone")
anna:GetScript("PreClick")(anna)
Fresh(bert)
Equal(select(2, Kind(used.template)), "leader", "a click right after one that never ended gets its own text")
Equal(Snapshot(), before, "and gives all back")
anna:GetScript("PreClick")(anna)
Check(Snapshot() ~= before, "between PreClick and PostClick the settings hold EldoUI's text")
World.RunTimers(1)
Equal(Snapshot(), before, "without a PostClick they come back a frame later")
Equal(getmetatable(db), nil, "and nothing answers for them any more")
Check(rawget(db, "recruitDungeonWhisperTemplate") == nil, "no text of EldoUI's is ever saved there")

-- The player's own texts and language in ForeverLFG.
db.leaderWhisperTemplate, db.leaderWhisperLanguage = "Mine {class}", "frFR"
WORDS.frFR = WORDS.enUS
before = Snapshot()
Fresh(bert)
Equal(used.template, "Mine {class}", "a text of the player's own stays")
Equal(used.language, "frFR", "in the language picked in ForeverLFG")
Check(M:ForeverLFGStatus():find("text to group leaders", 1, true), "the options page says so")
Fresh(anna)
Equal(select(2, Kind(used.template)), "dungeonRole", "the other kind of message still gets EldoUI's")
Equal(Snapshot(), before, "both are as the player set them")
db.leaderWhisperTemplate = nil
db.recruitNoDungeonWhisperTemplate = ""
Fresh(anna)
Equal(used.template, DEFAULT.dungeon, "an emptied text counts as the player's own")
db.recruitNoDungeonWhisperTemplate, db.leaderWhisperLanguage = nil, nil
combat = true
Fresh(anna)
Equal(used.template, DEFAULT.dungeon, "in combat nothing is put in")
combat = false

---------------------------------------------------------------------------
-- The language
---------------------------------------------------------------------------
Forget()
Search({ deDE = true, enUS = false })
Equal(searches > 0, true, "the searches are ForeverLFG's and the game's")
text = Fresh(anna)
Equal((Kind(used.template)), "deDE", "found in a search for German only: German")
Check(text:find("Tiefschwarze Grotte", 1, true) and text:find("Heiler oder DD", 1, true), "ForeverLFG fills in German words: " .. text)
Search(ALL)
Fresh(anna)
Equal((Kind(used.template)), "deDE", "still German after a search in all languages")
Listing(4, "Dora Fels", 1, { tank = true })
local dora = Row(4)
World.RunTimers(2)
Fresh(dora)
Equal((Kind(used.template)), "enUS", "someone new in a mixed search: the default")
cfg.language = "deDE"
Fresh(dora)
Equal((Kind(used.template)), "deDE", "the default can be German")
cfg.language = "enUS"
Search({ frFR = true, enUS = true })
cfg.language = "deDE"
Fresh(dora)
Equal((Kind(used.template)), "enUS", "found in a search without German: English, whatever the default")
Search(nil)
Fresh(dora)
Equal((Kind(used.template)), "enUS", "the game's own language choice teaches nothing new")
cfg.language = "enUS"

-- Answers that can't be told apart, or come too late.
Forget()
Search({ deDE = true }, false)
Search(ALL)
Equal(next(names), nil, "two different searches at once: nothing noted")
Search({ deDE = true }, false)
Search({ enUS = true })
Equal(next(names), nil, "German and English at once: nothing noted either")
-- Someone who joins the list of a German search after its answer.
Search({ deDE = true })
names["Dora Fels"] = nil
Fresh(dora)
Equal((Kind(used.template)), "deDE", "a later listing in a German search: German")
Forget()
Fresh(dora)
Equal((Kind(used.template)), "enUS", "forgotten together with the names")
Search({ deDE = true }, false)
clock = clock + 40
World.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
Equal(next(names), nil, "an answer after 40 seconds is not the search's")
Search(ALL, false)
clock = clock + 40
Search({ deDE = true })
Equal(next(names), nil, "a late answer can be for the search before")
-- A search the game refuses: the hook runs all the same, nothing was sent.
for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
	World.Fire(event, "EldoUI", "UNKNOWN()")
	Search(nil, false)
	clock = clock + 6
	Search({ deDE = true })
	Check(names["Anna Berg"] and names["Anna Berg"].l == "deDE", "a refused search doesn't spoil the next one: " .. event)
	Forget()
	clock = clock + 6
end
-- Refused calls that are not the search.
World.Fire("ADDON_ACTION_BLOCKED", "SomeAddon", "CastSpellByName()")
Search({ deDE = true })
Check(names["Anna Berg"] ~= nil, "another call was refused: the search counts")
Forget()
World.Fire("ADDON_ACTION_BLOCKED", "SomeAddon", "UNKNOWN()")
clock = clock + 1
Search({ deDE = true })
Check(names["Anna Berg"] ~= nil, "refused a second before: the search counts")
Search({ enUS = true })
Equal(names["Anna Berg"].l, "deDE", "found in a German search first: German stays")
Forget()
Search({ deDE = true }, false)
World.Fire("ADDON_ACTION_BLOCKED", "EldoUI", "C_LFGList.Search()")
Search({ enUS = true })
Check(names["Anna Berg"] and names["Anna Berg"].l == "deDE", "the answer is for the search that went out")
Forget()
Search({ deDE = true }, false)
World.Fire("LFG_LIST_SEARCH_FAILED")
World.Fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
Equal(next(names), nil, "a failed search says nothing")
Search({ deDE = true }, false)
Search({ deDE = true })
Check(names["Anna Berg"] and names["Anna Berg"].l == "deDE", "two German searches at once: German all the same")

-- Chat.
local function Line(event, message, sender) World.Fire(event, message, sender) end
Forget()
Search(ALL)
Line("CHAT_MSG_CHANNEL", "Heiler sucht Gruppe für BFD", "Anna Berg-MyRealm")
Fresh(anna)
Equal((Kind(used.template)), "deDE", "a German line in chat")
Search({ enUS = true })
Fresh(anna)
Equal((Kind(used.template)), "deDE", "German in chat counts more than an English listing")
Line("CHAT_MSG_WHISPER", "hey, are you still looking for someone?", "Bert Stein")
cfg.language = "deDE"
Search(ALL)
Forget()
Line("CHAT_MSG_WHISPER", "hey, are you still looking for someone?", "Bert Stein")
Fresh(bert)
Equal((Kind(used.template)), "enUS", "an English whisper")
cfg.language = "enUS"
for message, want in pairs({
	["LFM BRD need tank + heal"] = "nil", ["LF1M DPS BFD inv me"] = "nil", ["WTS [Kupferbarren]"] = "nil",
	["Suche noch einen Tank für Gnomeregan"] = "deDE", ["Moin, wer kommt mit RFK?"] = "deDE",
	["2 DD und Heiler gesucht HDW"] = "deDE", ["Looking for a healer, SFK"] = "enUS", ["anyone up for deadmines?"] = "enUS",
	["any guild with room for my priest"] = "enUS", ["|cffffffff|Hitem:1::|h[Trank für die Suche und noch mehr]|h|r 5g"] = "nil",
	["søger gruppe til BFD"] = "nil", ["Ищу группу"] = "nil", [""] = "nil",
	["die die die"] = "nil", ["cherche groupe pour les mortemines"] = "nil",
	-- Shared words don't make German, however many or often.
	["Hej er der nogen der vil med til Deadmines?"] = "nil", ["Hallo er der nogen healer"] = "nil",
	["Hallo, wie wil er mee naar Deadmines?"] = "nil", ["wie heeft er lust in SFK?"] = "nil",
	["Nederlandse gilde zoekt nieuwe spelers!"] = "nil", ["ci sono gilde italiane?"] = "nil",
	["ktoś widział ich w Barrens?"] = "nil", ["har du ein tank"] = "nil", ["servus, caut grup"] = "nil",
	["vil gerne med, mit guild er der"] = "nil", ["an über tank for SFK"] = "nil", ["procuro uns amigos das minas"] = "nil",
	["FÜR BFD TANK"] = "deDE", ["TANK GESUCHT"] = "deDE", ["Deutsche Gilde sucht Member"] = "deDE",
	["Hat jemand Bock auf Kloster"] = "deDE", ["wo finde ich den Flugmeister?"] = "nil",
	["det er ingen hast"] = "nil", ["den eine questen i Westfall"] = "nil", ["any and all with you, danke"] = "enUS",
	["ja klar kein Problem"] = "deDE", ["Guten Abend"] = "deDE", ["bin gleich da"] = "deDE", ["brauch Hilfe"] = "deDE",
}) do
	Equal(tostring(X.LineLanguage(message)), want, ("language of %q"):format(message))
end
Forget()
Line("CHAT_MSG_CHANNEL", "Suche Gruppe für SFK, bin Heiler", "Bert Stein")
Line("CHAT_MSG_CHANNEL", "LFG SFK, anyone still looking for a healer?", "Bert Stein")
Fresh(bert)
Equal((Kind(used.template)), "deDE", "who wrote German stays German after an English line")
Equal(X.LineLanguage(SECRET), nil, "a secret line is not read")
Line("CHAT_MSG_CHANNEL", SECRET, "Anna Berg")
Line("CHAT_MSG_CHANNEL", "Suche Gruppe für BFD", SECRET)
-- Only so many voices are kept.
for index = 1, X.HEARD_NAMES + 5 do Line("CHAT_MSG_CHANNEL", "suche gruppe", "Voice" .. index) end
Equal(select(2, X.LanguageOf("Voice1")), "default", "the first voices went")
Equal(select(2, X.LanguageOf("Voice" .. X.HEARD_NAMES + 5)), "chat", "the last ones stay")

-- Names.
Equal(X.NameKey("Anna Berg-My Realm"), "Anna Berg", "your own realm goes, with or without spaces")
Equal(X.NameKey("Anna Berg-Other Realm"), "Anna Berg-OtherRealm", "another realm stays")
Equal(X.NameKey(""), nil, "no name")
Equal(X.NameKey(SECRET), nil, "a secret name")

---------------------------------------------------------------------------
-- Shift-click
---------------------------------------------------------------------------
Forget()
Search(ALL)
Fresh(anna)
local first = boxText
Equal(Click(anna), first, "a second click keeps the text that stands there")
local german = Click(anna, true)
Equal((Kind(used and used.template)), "deDE", "Shift-click: the other language")
Check(german ~= first and german:find("Tiefschwarze Grotte", 1, true), "it renews the untouched text")
Check(names["Anna Berg"].y, "the pick is saved")
Fresh(anna)
Equal((Kind(used.template)), "deDE", "and holds for the next click")
Search({ enUS = true })
Fresh(anna)
Equal((Kind(used.template)), "deDE", "also after an English search")
Click(anna, true)
Equal((Kind(used.template)), "enUS", "Shift-click again goes back")
Search({ deDE = true })
Equal(names["Anna Berg"].l, "enUS", "a pick of English stays after a German search too")
Search(ALL)
local said = #World.chat
boxText = boxText .. " My own words"
local mine = boxText
Click(anna, true)
Equal(boxText, mine, "a text you changed is never taken away")
Equal(names["Anna Berg"].l, "enUS", "and then the language stays as well")
Check(#World.chat == said + 1 and World.chat[#World.chat]:find("Anna Berg stays", 1, true), "conUI says why")
CloseBox()
boxText, focus, target = "typed by hand", box, "Anna Berg"
Click(anna)
Click(anna, true)
Equal(boxText, "typed by hand", "nor one you typed yourself")
CloseBox()
-- Every kind of text gives way, also one without a placeholder and
-- ForeverLFG's own.
local function Switches(button, name, what)
	Forget()
	parked = {}
	local one = Fresh(button)
	local two = Click(button, true)
	Check(one ~= "" and two ~= "" and two ~= one, what .. ": Shift-click writes a new text")
	Equal(used and used.language, "deDE", what .. ": in German")
	Check(names[name] and names[name].l == "deDE" and names[name].y, what .. ": and keeps German")
	local three = Click(button, true)
	Check(three ~= "" and three ~= two and used and used.language == "enUS", what .. ": the next Shift-click goes back")
	Equal(names[name] and names[name].l, "enUS", what .. ": and keeps English")
	Equal(Snapshot(), "nil|nil|nil|nil", what .. ": ForeverLFG's settings are its own again")
end
Switches(anna, "Anna Berg", "dungeon and role")
Switches(carl, "Carl Holz", "dungeon, no role")
noDungeon = true
Switches(anna, "Anna Berg", "role, no dungeon")
for _ = 1, #TEXTS.enUS.open do Switches(carl, "Carl Holz", "no dungeon, no role") end
noDungeon = false
Switches(bert, "Bert Stein", "group")
cfg.variety = false
Switches(anna, "Anna Berg", "ForeverLFG's text to a player")
Switches(bert, "Bert Stein", "ForeverLFG's text to a leader")
cfg.variety = true
-- Somebody else's whisper was opened in between.
Forget()
first = Fresh(bert)
Click(anna)
Click(bert, true)
Check(boxText ~= first and boxText:find("Magier", 1, true), "Shift-click renews a text that was set aside: " .. boxText)
Equal(names["Bert Stein"].l, "deDE", "with its language")
Click(anna)
Check(boxText:find("Blackfathom Deeps", 1, true), "the other player's text is still there")
-- Already written to: no text, so no pick either.
Forget()
parked, contacted["Anna Berg"] = {}, true
Equal(Fresh(anna, true), "", "a player already written to gets an empty whisper")
Equal(next(names), nil, "Shift-click keeps nothing without a text")
contacted["Anna Berg"] = nil
-- The text gives way, but no new one comes: written to in another way, or
-- ForeverLFG refuses the click.
Forget()
first = Fresh(anna)
contacted["Anna Berg"] = true
Equal(Click(anna, true), first, "written to in another way meanwhile: the old text returns")
contacted["Anna Berg"] = nil
Forget()
first = Fresh(anna)
writes, refuse = 0, 2
Equal(Click(anna, true), first, "ForeverLFG refuses to write again: the old text returns")
Equal(next(names), nil, "and no language is kept")
-- It refuses at once while you type something else.
CloseBox()
refuse, said = 0, #World.chat
local other = CreateFrame("EditBox", "TestOtherEditBox", UIParent)
rawset(other, "GetText", function() return "a line for the guild" end)
rawset(other, "SetText", function() error("another edit box was changed") end)
focus = other
Click(anna, true)
Equal(#World.chat, said, "nothing is said about a line that isn't for this player")
CloseBox()
refuse = nil
-- Somebody else already answers for ForeverLFG's settings.
setmetatable(db, { __index = function() end })
Fresh(anna)
Equal(used.template, DEFAULT.dungeon, "settings with a metatable of another addon are left alone")
Check(getmetatable(db) ~= nil, "and keep it")
setmetatable(db, nil)
-- Without a role ForeverLFG takes the brackets out.
ownRole = false
Fresh(bert)
Check(not boxText:find("()", 1, true) and not boxText:find("{", 1, true), "no empty brackets: " .. boxText)
local plain = boxText
Click(bert, true)
Check(boxText ~= plain and boxText:find("Magier", 1, true), "Shift-click renews that text too")
ownRole = true

---------------------------------------------------------------------------
-- The tooltip
---------------------------------------------------------------------------
local tip, lines, owner = _G.GameTooltip, {}, nil
rawset(tip, "IsOwned", function(_, frame) return frame == owner end)
rawset(tip, "AddLine", function(_, line) lines[#lines + 1] = tostring(line) end)
local function Hover(button)
	wipe(lines)
	owner = button
	button:GetScript("OnEnter")(button)
	return lines[#lines] or ""
end
Forget()
Search({ deDE = true })
Check(Hover(anna):find("German (from a search). Shift-click: in English", 1, true), "the tooltip names the language: " .. Hover(anna))
anna:Mark(true)
Equal(Hover(anna), "", "nothing for a player already written to")
anna:Mark(false)
local hidden = 0
rawset(tip, "Hide", function() hidden = hidden + 1 end)
Fresh(anna)
Equal(hidden, 0, "a click leaves the tooltip alone")
Click(anna, true)
Equal(hidden, 1, "Shift-click takes it away: it names the language from before")
Check(Hover(anna):find("English (your pick). Shift-click: in German", 1, true), "and then it names the new one: " .. Hover(anna))
db.recruitDungeonWhisperTemplate = "Mine"
Equal(Hover(anna), "", "nothing when your own text goes out")
db.recruitDungeonWhisperTemplate = nil

---------------------------------------------------------------------------
-- What is saved
---------------------------------------------------------------------------
Forget()
local today = math.floor(time() / 86400)
names["Old"] = { l = "deDE", d = today - X.KEEP_DAYS - 1 }
names["Old pick"] = { l = "deDE", d = today - X.KEEP_DAYS - 1, y = true }
names["Broken"] = "deDE"
names["Broken too"] = { l = "xx", d = today }
for index = 1, X.KEEP_NAMES + 20 do names["Player" .. index] = { l = "enUS", d = today - (index > X.KEEP_NAMES and 5 or 1) } end
X.Prune()
local count = 0
for _ in pairs(names) do count = count + 1 end
Equal(count, X.KEEP_NAMES, "at most KEEP_NAMES players are saved")
Check(names["Player1"] and not names["Player" .. X.KEEP_NAMES + 20], "the newest stay")
Check(names["Old pick"] ~= nil, "your own picks stay before all others")
Check(not names["Old"] and not names["Broken"] and not names["Broken too"], "old and broken entries go")
Forget()
Equal(next(names), nil, "Forget clears them")
Check(not M:ForeverLFGNoted(), "nothing noted any more")

---------------------------------------------------------------------------
-- Secret listings and the switches
---------------------------------------------------------------------------
Listing(5, SECRET, 1, {})
Listing(6, "Emil Wald", SECRET, {})
local annaRow = anna:GetParent()
annaRow.resultID = 5
pcall(anna:GetScript("PreClick"), anna)
Equal(Snapshot(), "nil|nil|nil|nil", "a secret name: ForeverLFG's own text")
annaRow.resultID = 6
pcall(anna:GetScript("PreClick"), anna)
Equal(Snapshot(), "nil|nil|nil|nil", "a secret group size: the same")
annaRow.resultID = 1
Search({ deDE = true })
Check(names["Emil Wald"] and not names[SECRET], "a search notes the names it can read")
results[5], results[6] = nil, nil

cfg.variety = false
Fresh(anna)
Equal(used.template, DEFAULT.dungeon, "variety off: ForeverLFG's text")
Equal(used.language, "deDE", "still in the player's language")
cfg.variety, cfg.match = true, false
Refresh()
Fresh(anna)
Equal((Kind(used.template)), "enUS", "language off: ForeverLFG's setting (English when unset)")
db.leaderWhisperLanguage = "deDE"
Fresh(anna)
Equal((Kind(used.template)), "deDE", "language off: ForeverLFG is set to German")
db.leaderWhisperLanguage = "frFR"
Fresh(anna)
Equal(used.template, DEFAULT.dungeon, "language off and French: ForeverLFG's text")
db.leaderWhisperLanguage = nil
Forget()
Search({ deDE = true })
Line("CHAT_MSG_CHANNEL", "suche gruppe", "Anna Berg")
Check(not M:ForeverLFGNoted(), "language off: nothing is noted")
Equal(Hover(anna), "", "and the tooltip stays ForeverLFG's")
cfg.match, cfg.enabled = true, false
Refresh()
Fresh(anna)
Equal(used.template, DEFAULT.dungeon, "integration off: ForeverLFG's text")
Search({ deDE = true })
Check(not M:ForeverLFGNoted(), "integration off: nothing is noted")
Check(M:ForeverLFGStatus():find("Integration off", 1, true), "the options page says so")
cfg.enabled = true
Refresh()
Fresh(anna)
Check(Kind(used.template) ~= nil, "on again")
E:SetModuleEnabled("Integrations", false)
World.RunTimers(2)
Fresh(anna)
Equal(used.template, DEFAULT.dungeon, "module off: ForeverLFG's text")
Forget()
Line("CHAT_MSG_CHANNEL", "suche gruppe", "Anna Berg")
Check(not M:ForeverLFGNoted(), "module off: nothing is noted from chat")
E:SetModuleEnabled("Integrations", true)
World.RunTimers(2)
_G.ForeverLFGCharacterDB = nil
Fresh(anna)
Equal(used.template, DEFAULT.dungeon, "a ForeverLFG without these settings keeps its text")

Equal(#World.errors, 0, "no errors")
for _, err in ipairs(World.errors) do print(tostring(type(err) == "table" and (err.message or err[1]) or err)) end
print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
