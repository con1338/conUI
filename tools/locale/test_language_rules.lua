-- Offline test for the rules that follow the language: what German and
-- English clients get from the date shapes (Core/Dates.lua), the keyboard
-- guess (Data/KeyboardLayouts.lua), plurals, the language choices and flags
-- (Core/Locale.lua, Core/Config.lua), the fonts as Core/Media.lua sets them
-- and as Core/MediaRegistry.lua hands them out, the Wowhead address
-- (Modules/QoL.lua), the weapon masters' names (Modules/Training.lua,
-- MasterName, with Data/Training/Shared.lua) and the Flight Games' word
-- games, also with a Danish mode saved by an earlier version, and how many
-- letters the Loot Guide search counts (Modules/LootGuide/UI/Pages/Search.lua).
-- conUI keeps only German and English (with British English); the values
-- below are what they gave before the other languages were taken out, so a
-- German or English rule lost on the way fails here. Other clients (French,
-- and Korean, whose letters are not Latin) must still start without an
-- error, in English, with conUI's own fonts.
-- Run from the repository root:
--   lua5.1 tools/locale/test_language_rules.lua
-- It starts all of EldoUI in the offline game (tools/harness/wow.lua) once
-- per client, each in its own Lua process.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/locale/") or "./"
local SELF = ROOT .. "tools/locale/test_language_rules.lua"

-- client, saved EldoUI language (nil: none saved)
local RUNS = { { "deDE" }, { "enUS" }, { "enGB" }, { "enUS", "deDE" }, { "deDE", "enUS" }, { "frFR" }, { "koKR" } }

if not arg[1] then
	local lua = arg[-1] or "lua5.1"
	local passed, failed = 0, 0
	for _, run in ipairs(RUNS) do
		local pipe = assert(io.popen(("%s %s %s %s 2>&1"):format(lua, SELF, run[1], run[2] or "-")))
		local text = pipe:read("*a")
		pipe:close()
		io.write(text)
		local p, f = text:match("(%d+) checks passed, (%d+) failed")
		if p then
			passed, failed = passed + tonumber(p), failed + tonumber(f)
		else
			failed = failed + 1
			print("FAIL: the run for " .. run[1] .. " did not finish")
		end
	end
	print(("language rules: %d checks passed, %d failed"):format(passed, failed))
	os.exit(failed == 0 and 0 or 1)
end

local CLIENT, SAVED = arg[1], arg[2] ~= "-" and arg[2] or nil
local passed, failed = 0, 0
local function Is(got, want, what)
	if got == want then
		passed = passed + 1
	else
		failed = failed + 1
		print(("FAIL [%s/%s]: %s (got %s, want %s)"):format(CLIENT, tostring(SAVED), what, tostring(got), tostring(want)))
	end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = CLIENT
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
assert(World.AddAddon("EldoUI_Locale_deDE"), "EldoUI_Locale_deDE not found")
assert(World.AddAddon("EldoUI_Emoji"), "EldoUI_Emoji not found")
World.Install()
-- The fonts as EldoUI's files leave them, before ADDON_LOADED reads the
-- profile's font (Core/Media.lua; the header font is also the default
-- title font of every skin).
local startFont, startHeader
World.afterFiles = function(name, ns)
	if name == "EldoUI" and ns.media then startFont, startHeader = ns.media.font, ns.media.fontHeader end
end
rawset(_G, "EldoUIDB", SAVED and { global = { locale = { language = SAVED } } } or nil)
World.phase = "load"
World.LoadAddOn("EldoUI")
local E = World.addons.EldoUI.ns
local L = E.L
World.phase = "PLAYER_LOGIN"
World.loggedIn = true
World.Fire("PLAYER_LOGIN")
World.phase = "PLAYER_ENTERING_WORLD"
World.Fire("PLAYER_ENTERING_WORLD", true, false)
World.phase = "timers"
World.RunTimers(5)
World.phase = "test"

-- What each run shows: the language EldoUI speaks and the client's.
local language = SAVED or ((CLIENT == "enUS" or CLIENT == "enGB") and "enUS" or CLIENT)
local german = language == "deDE"
Is(E:GetLanguage(), language, "the language in use")
Is(L["Close"], german and "Schließen" or "Close", "the texts")

-- The language choices: English and Deutsch, each with its flag.
local values, order = E:LanguageChoices()
Is(table.concat(order, ","), "enUS,deDE", "the language choices")
Is(values.deDE, "Deutsch", "Deutsch is offered by its own name")
Is(values.enUS, "English (US)", "English is offered")
local flag, left, _, top = E:LocaleFlag("deDE")
Is(("%s %s %s"):format(tostring(flag), tostring(left), tostring(top)), "Interface\\AddOns\\EldoUI_Emoji\\Sheets\\emoji2 0.75 0.65625", "the German flag")
flag, left, _, top = E:LocaleFlag("enUS")
Is(("%s %s %s"):format(tostring(flag), tostring(left), tostring(top)), "Interface\\AddOns\\EldoUI_Emoji\\Sheets\\emoji2 0.4375 0.84375", "the English flag")
if SAVED then Is(EldoUIDB.global.locale.language, SAVED, "the saved choice stays") end

-- Dates: German reads the day first, both put a comma after the weekday.
-- The names come from the game while EldoUI speaks the client's language
-- (the offline game has English ones), else from EldoUI's translation.
local STAMP = 1781000000 -- 9 June 2026, a Tuesday
local june, tuesday = E:MonthName(6), E:WeekdayName(3)
if german then
	Is(E:ShortDay(STAMP, true), ("9. %s 2026"):format(E:MonthName(6, true)), "short date, German order")
	Is(E:LongDay(STAMP, true, true), ("%s, 9. %s 2026"):format(tuesday, june), "long date, German order")
	if CLIENT ~= "deDE" then
		Is(E:LongDay(STAMP, true, true), "Dienstag, 9. Juni 2026", "long date in EldoUI's German")
		Is(E:MonthName(7, true), "Juli", "a month of four letters stays whole")
	end
else
	Is(E:ShortDay(STAMP, true), ("%s 9, 2026"):format(E:MonthName(6, true)), "short date, English order")
	Is(E:LongDay(STAMP, true, true), ("%s, %s 9, 2026"):format(tuesday, june), "long date, English order")
	if language == "enUS" then Is(june .. "/" .. tuesday, "June/Tuesday", "English names") end
end

-- The keyboard guess comes from the client.
local KEYBOARD = { deDE = "de", enGB = "uk", enUS = "us", frFR = "us", koKR = "us" }
Is(E:KeyboardLanguageGuess(), KEYBOARD[CLIENT], "the keyboard guess")
Is(E:KeyboardGuess(), KEYBOARD[CLIENT], "the keyboard in use without a choice")
Is(E.keyboardLayouts.nordic ~= nil and E.keyboardLayouts.fr ~= nil, true, "the Nordic and French layouts can still be chosen")

-- Plurals: one for exactly 1.
for n, form in pairs({ [0] = "other", [1] = "one", [2] = "other", [21] = "other", [1.5] = "other", [-1] = "one" }) do
	Is(E:PluralCategory(n), form, "plural form of " .. n)
end
Is(E:Plural(1, "%d item", "%d items"), german and "%d Gegenstand" or "%d item", "plural text for 1")
Is(E:Plural(2, "%d item", "%d items"), german and "%d Gegenstände" or "%d items", "plural text for 2")

-- Fonts: EldoUI's own fonts on German and English clients.
local FONTS = "Interface\\AddOns\\EldoUI\\Media\\Fonts\\"
Is(startFont, FONTS .. "BarlowCondensed-SemiBold.ttf", "the font Core/Media.lua sets")
Is(startHeader, FONTS .. "Rajdhani-Bold.ttf", "the header font Core/Media.lua sets")
Is(E.media.font, FONTS .. "BarlowCondensed-SemiBold.ttf", "the default font")
Is(E.media.fontHeader, FONTS .. "Rajdhani-Bold.ttf", "the header font")
Is(E:SkinTitleFont(), FONTS .. "Rajdhani-Bold.ttf", "the window title font")
Is(E:FetchMedia("font", "Orbitron"), FONTS .. "Orbitron-Bold.ttf", "Orbitron is itself")
Is(E:FetchMedia("font", "Barlow"), FONTS .. "Barlow-Medium.ttf", "an EldoUI font is itself")
E.db.general.worldFont = "Barlow"
E:UpdateWorldFonts()
Is(_G.UNIT_NAME_FONT, FONTS .. "Barlow-Medium.ttf", "the picked name font over heads")

-- Wowhead: German page on a German client, English elsewhere.
local Q = E:GetModule("QoL")
Q.db.wowheadLanguage = "auto"
Is(Q.WowheadURL("item", 19019), CLIENT == "deDE" and "https://www.wowhead.com/classic/de/item=19019" or "https://www.wowhead.com/classic/item=19019", "Wowhead, game language")
Q.db.wowheadLanguage = "de"
Is(Q.WowheadURL("item", 19019), "https://www.wowhead.com/classic/de/item=19019", "Wowhead, German picked")

-- Weapon masters: the English name on every client (there are no German
-- ones), as the Training module shows it.
local MasterName = E:GetModule("Training").MasterName
local masters, named = 0, 0
for _, weapon in pairs(E.TrainingData.weapons or {}) do
	for _, trainers in pairs(weapon.trainers) do
		for _, trainer in ipairs(trainers) do
			masters = masters + 1
			local english = trainer.names.enUS
			if type(english) == "string" and english ~= "" and MasterName and MasterName(trainer) == english then named = named + 1 end
		end
	end
end
Is(masters > 0 and named == masters, true, "every weapon master shows the English name (" .. named .. " of " .. masters .. ")")

-- Flight Games: the English word games, the daily word first.
local FG = E.FlightGames
local words, hunt = FG.gameByKey.words, FG.gameByKey.wordhunt
local function Keys(def)
	local list = {}
	for _, mode in ipairs(def.modes) do list[#list + 1] = mode.key .. ":" .. mode.lang end
	return table.concat(list, ",")
end
Is(Keys(words), "daily:en,free:en", "Daily Word plays English, daily first")
Is(Keys(hunt), "en:en,enbig:en", "Word Hunt plays English")
Is(#FG.WordsData.en, 5321, "the English word list is whole")

-- A Danish mode saved by an earlier version: the first English mode, and
-- the game starts in it.
FG.db.modes = { words = "dadaily", wordhunt = "dabig" }
Is(FG:ModeOf("words").key, "daily", "a saved Danish Daily Word mode gives the English daily word")
Is(FG:ModeOf("wordhunt").key, "en", "a saved Danish Word Hunt mode gives the first English mode")
for _, key in ipairs({ "words", "wordhunt" }) do
	local before = #World.errors
	FG:Select(key)
	if FG.state == "ready" then FG:Begin() end
	Is(FG.game and FG.game.mode and FG.game.mode.lang, "en", key .. " starts in English")
	Is(#World.errors, before, key .. " starts without an error")
end

-- Loot Guide search: three letters typed start it, spaces left out, an
-- umlaut one letter.
local LG = E.LootGuide
for text, count in pairs({ abc = 3, ["a b"] = 2, ["Äxt"] = 3, ab = 2, ["  ab  "] = 2, ["Öl!"] = 3 }) do
	Is(LG:SearchLength(text), count, "search length of '" .. text .. "'")
end

Is(#World.errors, 0, "no errors")
for index = 1, math.min(#World.errors, 10) do print("  " .. World.errors[index].message:match("^[^\n]*")) end
print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
