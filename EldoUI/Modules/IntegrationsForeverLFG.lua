-- EldoUI Integrations: ForeverLFG's whispers, worded differently each time
-- and in the language of the player they go to.
--
-- ForeverLFG's "Write" button opens a whisper to a group leader or to a
-- player who looks for a group, with one fixed text in one fixed language.
-- It reads that text and language from its saved settings at the click
-- (ForeverLFGCharacterDB: leaderWhisperLanguage and three text templates,
-- empty as long as the player wrote none). Right before the click
-- (PreClick) EldoUI sets the language and answers for the empty templates;
-- right after it (PostClick) all is ForeverLFG's own again. ForeverLFG does
-- the rest as always: the dungeon names, the roles, the edit box, the
-- marks. The text only waits in the edit box; the player sends it.
--   * ForeverLFG's files and saved settings stay as they are, so an update
--     of it changes nothing here. If one of the names below is gone in a
--     newer release, ForeverLFG's own text comes, without an error.
--   * A text the player wrote in ForeverLFG wins: EldoUI leaves that kind
--     of message (to a leader, to a player) alone.
--   * The texts below are EldoUI's own; nothing is taken from ForeverLFG
--     (its license allows reading its code, not using it elsewhere).
--
-- The language. The game doesn't tell an addon which language a listing's
-- player speaks; only the search takes a language filter. EldoUI writes in
-- German or English and goes by, first one that applies:
--   1. your own pick: Shift-click on "Write" takes the other language, and
--      EldoUI keeps it for that player. A text you changed is not replaced,
--      and then nothing is kept either;
--   2. a sign of German: found in a search for German only, or a German
--      line in a public chat channel or a whisper;
--   3. a sign of another language: found in a search without German, or an
--      English line in chat. That gets English;
--   4. the language set on the options page.
-- Names from searches and picks are saved for the account (KEEP_DAYS);
-- signs from chat last until the next reload. Nothing is searched, sent or
-- answered for the player.
--
-- Checked against the code of ForeverLFG 0.9.45 and 0.9.47 for WoW: Forever 1.60.1.
-- Written from scratch for EldoUI.
local _, E = ...
local L = E.L

local M = E:GetModule("Integrations")
local Plain, PlainCall = E.Plain, E.PlainCall

local KEEP_DAYS = 90       -- a language from a search is forgotten after this
local KEEP_NAMES = 3000    -- at most this many players are saved, the newest
local HEARD_NAMES = 400    -- and this many from chat are kept in a session
local ANSWER_SECONDS = 30  -- a search without an answer by then has none

-- ForeverLFG's settings that hold a text of the player's own.
local LEADER_TEXTS = { "leaderWhisperTemplate" }
local PLAYER_TEXTS = { "recruitDungeonWhisperTemplate", "recruitNoDungeonWhisperTemplate" }

---------------------------------------------------------------------------
-- The texts (what other players read, so not translated with EldoUI)
---------------------------------------------------------------------------
-- ForeverLFG fills in {class}, {level} and {role} (the player's own) in a
-- message to a leader, {dungeons} and {role} (the reader's: "a healer or
-- DPS", "Heiler oder DD") in one to a player. It takes "({role})" with its
-- brackets out when the player has no role picked, so a leader text has it
-- in just that form. A player without a known role gets a text without one.
local TEXTS = {
	enUS = {
		leader = {
			"Hey! Level {level} {class} ({role}) here. Still got a spot?",
			"Hi, room for one more? {class}, level {level} ({role}).",
			"Hey there! {level} {class} ({role}), would love to join if there's space.",
			"Hiya, still looking for people? {class} {level} ({role}), happy to join.",
			"Hey, inv pls if you still need someone: {class}, {level} ({role}).",
			"Hello! Could you use a level {level} {class} ({role})?",
			"Hey, {class} here, level {level} ({role}). Any room left?",
			"Yo! {level} {class} ({role}) LFG, is your group still open?",
			"Hi there, I'd like to come along. {class}, level {level} ({role}).",
			"Hey! Is there still a slot free? Level {level} {class} ({role}).",
			"Heya, need one more? {level} {class} ({role}) would be up for it.",
			"Hi! Mind if I tag along? {class}, level {level} ({role}).",
		},
		dungeonRole = {
			"Hey! Putting together a run for {dungeons}. Want to come as {role}?",
			"Hi, we're heading to {dungeons} and could use {role}. You in?",
			"Hey, up for {dungeons}? We still need {role}.",
			"Hiya! Forming for {dungeons}, got a spot for {role}. Interested?",
			"Hey there, LFM {dungeons}. Fancy joining as {role}?",
			"Yo, group for {dungeons} is forming. Want in as {role}?",
			"Hi! Saw you're LFG. We're doing {dungeons} and still looking for {role}.",
			"Hey, still looking for a group? We're off to {dungeons} and need {role}.",
			"Hello! Getting a group going for {dungeons}. Would you join as {role}?",
			"Hey! Quick one: {dungeons}, need {role}. Shall I invite you?",
			"Hi there! Room for {role} in our group for {dungeons}. Want an invite?",
			"Heya, want to run {dungeons} with us? We're missing {role}.",
		},
		dungeon = {
			"Hey! Putting together a run for {dungeons}. Want to join?",
			"Hi, we're heading to {dungeons}. You in?",
			"Hey, up for {dungeons}? We've still got room.",
			"Hiya! Forming for {dungeons}. Interested?",
			"Hey there, LFM {dungeons}. Fancy joining?",
			"Hello! Still looking for a group? We're doing {dungeons}.",
			"Heya, want to run {dungeons} with us?",
			"Hi! Saw you're LFG. Getting a group going for {dungeons}, want an invite?",
		},
		openRole = {
			"Hey! Putting a group together. Want to come as {role}?",
			"Hi, we're getting a group going and could use {role}. You in?",
			"Hey, still LFG? We need {role}.",
			"Hiya! Got a spot for {role}. Interested?",
			"Hey there, forming a group right now. Fancy joining as {role}?",
			"Hi! Saw you're LFG. Want to team up? We're missing {role}.",
			"Heya, room for {role} in our group. Want an invite?",
			"Hello! Still looking? We'd take {role}.",
		},
		open = {
			"Hey! Putting a group together. Want to join?",
			"Hi, still looking for a group? We've got room.",
			"Hiya! Forming a group right now. Interested?",
			"Hey there, fancy teaming up?",
			"Hi! Saw you're LFG. Want an invite?",
			"Heya, still LFG? Come join us if you like.",
		},
	},
	deDE = {
		leader = {
			"Hey! {class} Stufe {level} ({role}) hier. Habt ihr noch einen Platz?",
			"Hi, ist bei euch noch was frei? {class}, Stufe {level} ({role}).",
			"Moin! {class}, Stufe {level} ({role}). Noch Platz für einen mehr?",
			"Hallo zusammen! Könnt ihr noch jemanden brauchen? {class}, {level} ({role}).",
			"Hey, sucht ihr noch? {class}, Stufe {level} ({role}), wäre gern dabei.",
			"Servus! {class} {level} ({role}) sucht Anschluss. Passt das bei euch?",
			"Huhu, ich würde gern mitkommen: {class}, Stufe {level} ({role}).",
			"Hey, noch ein Plätzchen frei? {class} {level} ({role}) wäre dabei.",
			"Grüßt euch! Falls noch wer fehlt: {class}, Stufe {level} ({role}).",
			"Hi! {class} {level} ({role}), gern dabei, wenn ihr noch jemanden braucht.",
			"Moin moin, nehmt ihr noch jemanden mit? {class}, Stufe {level} ({role}).",
			"Hey, inv bitte, falls noch Platz ist: {class}, {level} ({role}).",
		},
		dungeonRole = {
			"Hey, wir suchen noch einen {role} für {dungeons}. Lust?",
			"Hi! Ich stelle gerade was für {dungeons} zusammen. Magst du als {role} mit?",
			"Moin! Lust auf {dungeons}? Uns fehlt noch ein {role}.",
			"Hey, suchst du noch? Geht um {dungeons}, ein Platz als {role} wäre frei.",
			"Hallo! Gruppe für {dungeons} ist im Aufbau, {role} fehlt noch. Dabei?",
			"Hey, hättest du Bock auf {dungeons}? Du wärst unser {role}.",
			"Servus! LFM {dungeons}, brauchen noch {role}. Soll ich dich einladen?",
			"Hi, hab gesehen, dass du suchst. Kommst du als {role} mit? Ziel: {dungeons}.",
			"Huhu! Für {dungeons} ist noch ein Platz als {role} frei. Interesse?",
			"Hey, kurze Frage: {dungeons} als {role}, wärst du dabei?",
			"Na, noch auf Gruppensuche? Wir wollen {dungeons} machen und brauchen einen {role}.",
			"Grüß dich! Als Nächstes {dungeons}, ein {role} fehlt uns noch. Kommst du mit?",
		},
		dungeon = {
			"Hey, wir suchen noch Leute für {dungeons}. Lust?",
			"Hi! Ich stelle gerade was für {dungeons} zusammen. Kommst du mit?",
			"Moin! Lust auf {dungeons}? Bei uns ist noch Platz.",
			"Servus! LFM {dungeons}. Soll ich dich einladen?",
			"Huhu! Für {dungeons} ist noch was frei. Interesse?",
			"Hey, noch auf Gruppensuche? Wir wollen {dungeons} machen.",
			"Hallo! Gruppe für {dungeons} ist im Aufbau. Dabei?",
			"Hey, kurze Frage: {dungeons}, wärst du dabei?",
		},
		openRole = {
			"Hey, wir suchen noch einen {role}. Lust?",
			"Hi! Ich stelle gerade eine Gruppe zusammen. Magst du als {role} mit?",
			"Moin! Uns fehlt noch ein {role}. Bist du dabei?",
			"Hey, suchst du noch? Ein Platz als {role} wäre frei.",
			"Servus! Soll ich dich als {role} einladen?",
			"Huhu! Gruppe ist im Aufbau, {role} fehlt noch. Interesse?",
			"Na, noch auf Gruppensuche? Wir brauchen einen {role}.",
			"Hallo! Kommst du als {role} mit uns mit?",
		},
		open = {
			"Hey, wir suchen noch Leute. Lust?",
			"Hi! Ich stelle gerade eine Gruppe zusammen. Kommst du mit?",
			"Moin! Suchst du noch eine Gruppe? Bei uns ist Platz.",
			"Servus! Soll ich dich in die Gruppe einladen?",
			"Huhu! Noch auf Gruppensuche? Komm gern zu uns.",
			"Hey, wollen wir zusammen losziehen?",
		},
	},
}
local OTHER = { enUS = "deDE", deDE = "enUS" }

-- Every text of a list comes once, in a random order, before one comes
-- again; the last of one round is never the first of the next.
local bags = {}
local function NextText(language, kind)
	local list = TEXTS[language][kind]
	local bag = bags[list]
	if not bag then
		bag = { left = {} }
		bags[list] = bag
	end
	local left = bag.left
	local fresh = #left == 0
	if fresh then
		for index = 1, #list do left[index] = index end
	end
	local slot = math.random(#left)
	if fresh and #left > 1 and left[slot] == bag.last then slot = slot % #left + 1 end
	bag.last = table.remove(left, slot)
	return list[bag.last]
end

---------------------------------------------------------------------------
-- What language a chat line is in
---------------------------------------------------------------------------
-- Two points make a language, if the other has fewer. One word only German
-- has is enough. The words it shares with Danish,
-- Dutch and others ("der", "mit", "wie", "lust") add nothing without one, or
-- a Dane would get German. Group finder short forms (LFM, need, tank, inv)
-- say nothing: Germans use them as well.
local function Words(points, text, into)
	for word in text:gmatch("%S+") do into[word] = points end
	return into
end
local GERMAN = Words(1, "mit der das zum zur von bei auch hallo gruppe kann gern gerne wie alles lust ich ein nen uns gilde servus zu du den wo mir da über verk hast eine", Words(2,
	"suche suchen sucht gesucht brauche brauchen braucht für fuer und oder nicht noch einen einem einer wir "
	.. "jemand jemanden heiler bitte danke wer kommt ist moin stufe verkaufe kaufe mich euch habe hab haben jetzt "
	.. "ihr schaden fehlt fehlen auf aber wenn wann dann nur schon dabei zusammen leute platz gibt gibts "
	.. "möchte kein keine mehr hilfe helfen brauch gleich guten abend machen außer bist kannst willst suchst deutsch deutsche deutscher todesminen flammenschlund schattenfang", {}))
local ENGLISH = Words(1, "the and you your with we are have any please who want wants wanna can this that from my our still there "
	.. "more what where when how does just thanks dont needs", Words(2,
	"anyone anybody someone looking selling buying i'm don't it's we're", {}))
local CAPITALS = { ["Ä"] = "ä", ["Ö"] = "ö", ["Ü"] = "ü" } -- lower() leaves these

local function LineLanguage(text)
	text = Plain(text)
	if type(text) ~= "string" then return nil end
	-- A link's name is in this client's language, not the writer's.
	text = text:gsub("|H.-|h.-|h", " "):gsub("|c%x%x%x%x%x%x%x%x", " "):gsub("|r", " "):lower()
	text = text:gsub("\195[\132\150\156]", CAPITALS)
	local german, english, sure = 0, 0, false
	for word in text:gmatch("[%a'\128-\255]+") do
		german = german + (GERMAN[word] or 0)
		english = english + (ENGLISH[word] or 0)
		sure = sure or GERMAN[word] == 2
	end
	if sure and german > english then return "deDE" end
	if english >= 2 and english > german then return "enUS" end
	return nil
end

---------------------------------------------------------------------------
-- Who speaks what
---------------------------------------------------------------------------
-- names[player] = { l = language, d = day noted, y = true for your own pick }
E:RegisterGlobal("lfgLanguages", { names = {} }, {
	title = "Languages of group finder players", share = false,
	desc = "Which players you found in a German or another search, so EldoUI can write to them in German or English.",
})

local heard, heardRing, heardNext = {}, {}, 1 -- from chat, this session
local asked     -- the search under way: { language, at, mixed }
local blockedAt -- when the game last refused an addon's call
local listed    -- the language of the results on screen, when the search says it

local function Today() return math.floor(time() / 86400) end

local function Names()
	local store = E:GetGlobal("lfgLanguages")
	if type(store) ~= "table" then return nil end
	if type(store.names) ~= "table" then store.names = {} end
	return store.names
end

-- One key per player from a listing ("First Last" or "Name-Realm") and from
-- a chat sender ("First Last-Realm"): the realm goes when it is your own.
local function NameKey(name)
	name = Plain(name)
	if type(name) ~= "string" then return nil end
	local short, realm = name:match("^%s*([^%-]+)%-(.+)$")
	if not short then
		short = name:match("^%s*(.-)%s*$")
		return short ~= "" and short or nil
	end
	realm = realm:gsub("[%s%-]", "")
	local own = PlainCall(GetNormalizedRealmName)
	if realm == "" or realm == own then return short end
	return short .. "-" .. realm
end

local function Note(key, language, picked)
	local names = Names()
	if not names then return end
	local old = names[key]
	-- Your pick stays, and German wins over a later search without it.
	if type(old) == "table" and (old.y or old.l == "deDE") and not picked then
		old.d = Today()
		return
	end
	names[key] = { l = language, d = Today(), y = picked and true or nil }
end

-- German wins over English also in chat: Germans write "LFG SFK" lines in
-- English often enough, the others don't write German.
local function Hear(key, language)
	if heard[key] == nil then
		local out = heardRing[heardNext]
		if out then heard[out] = nil end
		heardRing[heardNext] = key
		heardNext = heardNext % HEARD_NAMES + 1
	end
	if heard[key] ~= "deDE" then heard[key] = language end
end

-- Drops what is too old, and the oldest above KEEP_NAMES, your own picks
-- last. Once per login.
local function Prune()
	local names = Names()
	if not names then return end
	local oldest, list = Today() - KEEP_DAYS, {}
	for key, entry in pairs(names) do
		if type(entry) ~= "table" or not TEXTS[entry.l] or type(entry.d) ~= "number" or (entry.d < oldest and not entry.y) then
			names[key] = nil
		else
			list[#list + 1] = key
		end
	end
	if #list <= KEEP_NAMES then return end
	table.sort(list, function(a, b)
		local one, two = names[a], names[b]
		if one.y ~= two.y then return one.y ~= nil end
		if one.d ~= two.d then return one.d > two.d end
		return a < b
	end)
	for index = KEEP_NAMES + 1, #list do names[list[index]] = nil end
end

-- The language to write to this player in, and where it comes from.
local function LanguageOf(key)
	local names = Names()
	local entry = names and names[key]
	if type(entry) ~= "table" or not TEXTS[entry.l] then entry = nil end
	if entry and entry.y then return entry.l, "picked" end
	local found = entry and entry.l
	if found == "deDE" or listed == "deDE" then return "deDE", "search" end
	if heard[key] == "deDE" then return "deDE", "chat" end
	if found or listed then return "enUS", "search" end
	if heard[key] then return "enUS", "chat" end
	return TEXTS[M.db.flfg.language] and M.db.flfg.language or "enUS", "default"
end

---------------------------------------------------------------------------
-- What the searches say
---------------------------------------------------------------------------
-- The filter the search takes: { deDE = true, enUS = false, ... }. German
-- only: German. Any others without German: English. Mixed, or none given
-- (the game's own choice): nothing to learn.
local function FilterLanguage(filter)
	if type(filter) ~= "table" then return nil end
	local german, others = false, false
	for code, on in pairs(filter) do
		if Plain(on) == true then
			if code == "deDE" then german = true else others = true end
		end
	end
	if german ~= others then return german and "deDE" or "enUS" end
end

local function Learning()
	return M:On("flfg") and M.db.flfg.match and true or false
end

local function SearchSent(_, _, _, filter)
	if not Learning() then return end
	local ok, language = pcall(FilterLanguage, filter)
	language = ok and language or nil
	local now = GetTime()
	-- The game refused this one (it says so before this hook runs): nothing
	-- was sent, a search before it still waits for its answer.
	local refused = blockedAt == now
	blockedAt = nil
	if refused then return end
	-- One before it has no answer yet: the next one can be for either, also
	-- when it comes very late.
	asked = { language = language, at = now, mixed = asked and (asked.mixed or asked.language ~= language) or false }
end

local function SearchAnswered()
	local search = asked
	asked, listed = nil, nil
	if not (search and search.language and not search.mixed) or GetTime() - search.at > ANSWER_SECONDS then return end
	listed = search.language
	local _, results = E.PlainCallAll(C_LFGList.GetSearchResults)
	if type(results) ~= "table" then return end
	for _, id in ipairs(results) do
		local info = PlainCall(C_LFGList.GetSearchResultInfo, id)
		if type(info) == "table" and Plain(info.hasSelf) ~= true then
			local key = NameKey(info.leaderName)
			if key then Note(key, listed) end
		end
	end
end

---------------------------------------------------------------------------
-- The click on "Write"
---------------------------------------------------------------------------
local held        -- what EldoUI put in for the click under way, see PutIn
local drafts = {} -- what a click left per player: { box = edit box, text }

local function Settings()
	local db = rawget(_G, "ForeverLFGCharacterDB")
	return type(db) == "table" and db or nil
end

-- Did the player write a text of their own for this kind of message?
local function OwnText(db, solo)
	for _, field in ipairs(solo and PLAYER_TEXTS or LEADER_TEXTS) do
		if type(db[field]) == "string" then return true end
	end
	return false
end

local TEXT_FIELD = {}
for _, fields in ipairs({ LEADER_TEXTS, PLAYER_TEXTS }) do
	for _, field in ipairs(fields) do TEXT_FIELD[field] = true end
end

local function GiveBack()
	local was = held
	if not was then return end
	held = nil
	local db = was.db
	setmetatable(db, nil)
	if db.leaderWhisperLanguage == was.language then db.leaderWhisperLanguage = was.own end
	for field, text in pairs(was.texts) do
		if db[field] == text then db[field] = nil end
	end
end

-- The language goes into its field. The texts are only an answer when
-- ForeverLFG reads one of their fields, which are empty (see OwnText). That
-- tells for sure whether it writes a new text (`read`): it reads none when
-- it goes on with a text that still stands there for this player, or opens
-- an empty whisper because it already wrote to them.
local function PutIn(put)
	local db = put.db
	held, put.own, put.read = put, db.leaderWhisperLanguage, false
	db.leaderWhisperLanguage = put.language
	setmetatable(db, { __index = function(_, field)
		if TEXT_FIELD[field] then put.read = true end
		return put.texts[field]
	end })
	-- In case the click ends before its PostClick.
	C_Timer.After(0, GiveBack)
end

-- The listing a "Write" button writes to: its row's, or the picked row's
-- for the button under the list (ForeverLFG's classic layout).
local function Listing(button)
	local parent = button:GetParent()
	local id = Plain(parent.resultID)
	if type(id) ~= "number" then
		local picked = parent.selectionBehavior
		picked = type(picked) == "table" and PlainCall(picked.GetSelectedElementData, picked)
		local node = type(picked) == "table" and picked[1]
		id = type(node) == "table" and type(node.data) == "table" and Plain(node.data.resultID)
	end
	if type(id) ~= "number" then return nil end
	local info = PlainCall(C_LFGList.GetSearchResultInfo, id)
	if type(info) ~= "table" then return nil end
	local key, members = NameKey(info.leaderName), Plain(info.numMembers)
	if not key or type(members) ~= "number" or members < 1 then return nil end
	return key, members == 1, id
end

-- Will ForeverLFG name a role for this player? It leaves it out without a
-- role in the listing, in a full group, and when its own filter wants none
-- of the player's roles. (With the filter on automatic it doesn't list such
-- players in the first place.)
local ROLES = { tank = "TANK", healer = "HEALER", dps = "DAMAGER" }
local function HasRole(db, id)
	local size = PlainCall(GetNumGroupMembers, LE_PARTY_CATEGORY_HOME)
	if type(size) == "number" and size >= 5 then return false end
	local player = PlainCall(C_LFGList.GetSearchResultPlayerInfo, id, 1)
	local flags = type(player) == "table" and Plain(player.lfgRoles)
	if type(flags) ~= "table" then return false end
	local wanted = db.mode == "recruit" and not db.auto and type(db.recruit) == "table" and db.recruit or nil
	if wanted and not (wanted.TANK or wanted.HEALER or wanted.DAMAGER) then wanted = nil end
	for flag, role in pairs(ROLES) do
		if Plain(flags[flag]) == true and (not wanted or wanted[role]) then return true end
	end
	return false
end

-- The edit box with the keyboard and its text.
local function FocusedText()
	local box = PlainCall(GetCurrentKeyBoardFocus)
	if type(box) ~= "table" or type(box.GetText) ~= "function" then return nil end
	local text = PlainCall(box.GetText, box)
	if type(text) == "string" and text ~= "" then return box, text end
end

local click -- what PutIn got, between PreClick and PostClick

local function BeforeClick(button)
	click = nil
	GiveBack()
	if not M:On("flfg") or InCombatLockdown() then return end
	local db, cfg = Settings(), M.db.flfg
	if not db or getmetatable(db) then return end
	local key, solo, id = Listing(button)
	if not key or OwnText(db, solo) then return end

	local language, picked
	if cfg.match then
		language = LanguageOf(key)
		if IsShiftKeyDown() then language, picked = OTHER[language], true end
	else
		-- ForeverLFG's own pick; EldoUI has texts in two languages only.
		language = db.leaderWhisperLanguage or "enUS"
		if not TEXTS[language] then return end
	end

	local texts = {}
	if cfg.variety and solo then
		local role = HasRole(db, id)
		texts.recruitDungeonWhisperTemplate = NextText(language, role and "dungeonRole" or "dungeon")
		texts.recruitNoDungeonWhisperTemplate = NextText(language, role and "openRole" or "open")
	elseif cfg.variety then
		texts.leaderWhisperTemplate = NextText(language, "leader")
	end
	click = { db = db, key = key, language = language, picked = picked, texts = texts }
	PutIn(click)
end

local function AfterClick(button)
	GiveBack()
	local done = click
	click = nil
	if not done then return end
	local box, text = FocusedText()
	local last = drafts[done.key]
	if done.picked and not done.read and last and box then
		if text == last.text then
			-- The last click's text came back, untouched: it makes room, and
			-- ForeverLFG writes again. If it doesn't, the text returns.
			box:SetText("")
			PutIn(done)
			local ok, err = pcall(button:GetScript("OnClick"), button, "LeftButton", false)
			GiveBack()
			if not ok then geterrorhandler()(err) end
			if not done.read then box:SetText(text) end
			box, text = FocusedText()
		elseif box == last.box then
			M:Print(L["The text that already stands there for %s stays. Empty the edit box, then Shift-click writes one in the other language."]:format(done.key))
		end
	end
	if not done.read then return end
	drafts[done.key] = box and { box = box, text = text } or nil
	if done.picked then
		Note(done.key, done.language, true)
		-- It still names the language from before.
		if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
	end
end

-- One more line on ForeverLFG's tooltip of the button.
local LANGUAGE_NAMES = { enUS = E.Key("English"), deDE = E.Key("German") }
local REASONS = {
	picked = E.Key("your pick"),
	search = E.Key("from a search"),
	chat = E.Key("from chat"),
	default = E.Key("not known, your default"),
}
local function TooltipLine(button)
	if not Learning() or not GameTooltip:IsOwned(button) then return end
	local db = Settings()
	local key, solo = Listing(button)
	if not (db and key) or OwnText(db, solo) then return end
	-- Already written to: ForeverLFG opens an empty whisper.
	local marks = button.ForeverLFGMarks
	if type(marks) == "table" and type(marks.Sent) == "table" and marks.Sent:IsShown() then return end
	local language, reason = LanguageOf(key)
	GameTooltip:AddLine(L["EldoUI writes in %s (%s). Shift-click: in %s."]:format(
		L[LANGUAGE_NAMES[language]], L[REASONS[reason]], L[LANGUAGE_NAMES[OTHER[language]]]), 0.8, 0.8, 0.8, true)
	GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Finding the buttons
---------------------------------------------------------------------------
-- ForeverLFG draws its own list over the group finder's: a nameless frame
-- in LFGBrowseFrame with a ScrollBox, whose rows carry the button as
-- `ForeverLFGContact`. In its classic layout one button under the list
-- does it for the picked row; that one carries `ForeverLFGMarks`.
local hooked = setmetatable({}, { __mode = "k" })  -- buttons and lists hooked once each
local Look

local function HookButton(button)
	if type(button) ~= "table" or hooked[button] or type(button.HookScript) ~= "function" then return end
	hooked[button] = true
	button:HookScript("PreClick", function(self)
		local ok, err = pcall(BeforeClick, self)
		if not ok then GiveBack() geterrorhandler()(err) end
	end)
	button:HookScript("PostClick", function(self) pcall(AfterClick, self) end)
	button:HookScript("OnEnter", function(self) pcall(TooltipLine, self) end)
end

local looking = false
local function LookSoon()
	if looking or not M:On("flfg") then return end
	looking = true
	-- A frame later, when ForeverLFG has put its buttons on new rows.
	C_Timer.After(0, function()
		looking = false
		if M:On("flfg") then pcall(Look) end
	end)
end

Look = function()
	local browse = rawget(_G, "LFGBrowseFrame")
	if type(browse) ~= "table" then return end
	if not hooked[browse] then
		hooked[browse] = true
		browse:HookScript("OnShow", LookSoon)
	end
	for _, list in ipairs({ browse:GetChildren() }) do
		local box = list.ScrollBox
		if type(box) == "table" and list.selectionBehavior and type(box.ForEachFrame) == "function" then
			if not hooked[box] and type(ScrollUtil) == "table" and type(ScrollUtil.AddInitializedFrameCallback) == "function" then
				hooked[box] = true
				ScrollUtil.AddInitializedFrameCallback(box, LookSoon, hooked)
			end
			box:ForEachFrame(function(row) HookButton(row.ForeverLFGContact) end)
			for _, child in ipairs({ list:GetChildren() }) do
				if child.ForeverLFGMarks then HookButton(child) end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Switching it on and off
---------------------------------------------------------------------------
local events = {} -- owner of the handlers below
local REFUSED = { "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }
local listening, searchHooked, pruned = false, false, false

local function ChatLine(_, _, text, sender)
	local language = LineLanguage(text)
	local key = language and NameKey(sender)
	if key then Hear(key, language) end
end

-- The game doesn't always name the call it refused.
local function CallRefused(_, _, _, call)
	call = Plain(call)
	if type(call) == "string" and (call:find("Search", 1, true) or call:find("UNKNOWN", 1, true)) then blockedAt = GetTime() end
end

-- Runs with the integration's setup, when ForeverLFG or the group finder's
-- window loads and after every change on the options page.
function M:SetupForeverLFG()
	local on = self:On("flfg") and true or false
	if on and not pruned then
		pruned = true
		Prune()
	end
	if on and not searchHooked and type(C_LFGList) == "table" and type(C_LFGList.Search) == "function" then
		searchHooked = true
		hooksecurefunc(C_LFGList, "Search", SearchSent)
	end
	if on and not listening then
		listening = true
		E:RegisterEvent("LFG_LIST_SEARCH_RESULTS_RECEIVED", function()
			SearchAnswered()
			LookSoon()
		end, events)
		E:RegisterEvent("LFG_LIST_SEARCH_FAILED", function() asked = nil end, events)
		for _, event in ipairs(REFUSED) do E:RegisterEvent(event, CallRefused, events) end
	elseif not on and listening then
		listening = false
		E:UnregisterEvent("LFG_LIST_SEARCH_RESULTS_RECEIVED", events)
		E:UnregisterEvent("LFG_LIST_SEARCH_FAILED", events)
		for _, event in ipairs(REFUSED) do E:UnregisterEvent(event, events) end
		GiveBack()
		asked, listed = nil, nil
	end
	local chat = on and self.db.flfg.match and true or false
	if chat ~= (events.chat or false) then
		events.chat = chat
		for _, event in ipairs({ "CHAT_MSG_CHANNEL", "CHAT_MSG_WHISPER" }) do
			if chat then E:RegisterEvent(event, ChatLine, events) else E:UnregisterEvent(event, events) end
		end
	end
	LookSoon()
end

-- What it does right now, for the options page.
function M:ForeverLFGStatus()
	if not self:On("flfg") then return L["Integration off: ForeverLFG writes its own texts."] end
	local lines, db = {}, Settings()
	if db and OwnText(db, false) then
		lines[1] = L["You wrote your own text to group leaders in ForeverLFG: it stays. Restore the default text there to get EldoUI's."]
	end
	if db and OwnText(db, true) then
		lines[#lines + 1] = L["You wrote your own text to players in ForeverLFG: it stays. Restore the default text there to get EldoUI's."]
	end
	if self.db.flfg.match then
		local count = { deDE = 0, enUS = 0 }
		for _, entry in pairs(Names() or {}) do
			if type(entry) == "table" and count[entry.l] then count[entry.l] = count[entry.l] + 1 end
		end
		lines[#lines + 1] = L["Players noted so far: %d for German, %d for English."]:format(count.deDE, count.enUS)
	end
	return table.concat(lines, "\n")
end

function M:ForeverLFGNoted()
	return next(Names() or {}) ~= nil or next(heard) ~= nil
end

function M:ForgetForeverLFGLanguages()
	local names = Names()
	if names then wipe(names) end
	wipe(heard)
	wipe(heardRing)
	heardNext, listed = 1, nil
	self:Print(L["Forgotten: the languages of group finder players."])
end

-- For the offline test (tools/integrations/test_foreverlfg.lua).
M.foreverLFG = { texts = TEXTS, LineLanguage = LineLanguage, NameKey = NameKey, LanguageOf = LanguageOf, NextText = NextText,
	KEEP_NAMES = KEEP_NAMES, KEEP_DAYS = KEEP_DAYS, HEARD_NAMES = HEARD_NAMES, Prune = Prune }
