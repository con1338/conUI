-- Offline test of the words the Trade Board (Modules/Chat/TradeBoard.lua)
-- and the Group Board of the Social module (Modules/Social/GroupBoard.lua)
-- read in other players' chat lines. Run from the repository root:
--   lua5.1 tools/chat/test_board_words.lua
-- (The add-on EldoUI_GroupBoard has its own parser, with German words,
-- tested by tools/groupboard/test_parse.lua.)
-- Both boards knew English and Danish words, the Trade Board also French
-- and Spanish ones, but few German ones; on a German realm players write
-- "VK", "Biete VZ an", "50 Silber", "suche Gruppe", "brauchen noch Heiler
-- und DD". Each line below has the result the board reads from it:
--   Trade Board  kind|service index|price|title, or nil (no offer);
--                services: 1 Enchanting, 2 Lockpicking, 3 Tailoring,
--                4 Leatherworking, 5 Blacksmithing, 6 Alchemy,
--                7 Engineering, 8 Cooking
--   Group Board  activity|roles, or nil (no group post)
-- The German lines include lines that must stay what they are ("Verkaufe
-- Kupferbarren 5s": Kupfer is no coin inside a word; "Suche Gilde",
-- "Brauche Hilfe bei Quest": no offer, no group post; "5k": no coin).
-- The English lines gave the same results before the German words came
-- (checked against the files of 028acb1).
-- The offline game (tools/harness/wow.lua) runs as an English client, so
-- only the boards' own words count (a German client adds the game's craft
-- and coin names on top). The parsers are local functions; the test takes
-- them from the upvalues of the functions that call them.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/chat/") or "./"

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
World.Install()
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

local function Upvalue(fn, name)
	for index = 1, 255 do
		local key, value = debug.getupvalue(fn, index)
		if not key then return end
		if key == name then return value end
	end
end
local Chat = E:GetModule("Chat")
local OfferParts = assert(Upvalue(Chat.ReadTradeLine, "OfferParts"), "TradeBoard.lua: OfferParts")
local NewState = assert(Upvalue(Chat.SyncTradeBoard, "NewState"), "TradeBoard.lua: NewState")
local Parse = assert(Upvalue(Chat.ReadGroupLine, "Parse"), "GroupBoard.lua: Parse")
local tradeState = NewState()

local function Trade(line)
	local _, items, kind, service, price = OfferParts(line, tradeState)
	if not items then return "nil" end
	return ("%s|%s|%s|%s"):format(kind, tostring(service), tostring(price), tostring(items[1].label))
end
local function Group(line)
	local activity, roles = Parse(line)
	if not activity then return "nil" end
	local list = {}
	for role in pairs(roles) do list[#list + 1] = role end
	table.sort(list)
	return activity .. "|" .. table.concat(list, ",")
end

local GERMAN_TRADE = {
	{ "VK Schwarzer Lotus 5g", "sell|nil|5g|Schwarzer Lotus" },
	{ "Verkaufe Kupferbarren 5s", "sell|nil|5s|Kupferbarren" },
	{ "Verkaufe Kupferbarren 50 Silber", "sell|nil|50 Silber|Kupferbarren" },
	{ "Kaufe Leinenstoff 2 Silber 50 Kupfer", "buy|nil|2 Silber 50 Kupfer|Leinenstoff" },
	{ "Biete VZ an, Schlachtgetümmel gegen Trinkgeld", "service|1|nil|VZ an, Schlachtgetümmel gegen Trinkgeld" },
	{ "Suche Verzauberer für Feuerwaffe", "service|1|nil|Verzauberer für Feuerwaffe" },
	{ "Suche Gilde", "nil" },
	{ "Suche Gruppe für BFD", "nil" },
	{ "Biete Schlossknacken an, Kästchen öffnen", "service|2|nil|Schlossknacken an, Kästchen öffnen" },
	{ "VK Schneiderei: Runenstoffbeutel", "service|3|nil|Schneiderei: Runenstoffbeutel" },
	{ "Suche Schmied für Arkanitschnitter", "service|5|nil|Schmied für Arkanitschnitter" },
	{ "Suche Alchemie Transmutation Arkanit", "service|6|nil|Alchemie Transmutation Arkanit" },
	{ "Suche Ingenieur für Reparaturbot", "service|7|nil|Ingenieur für Reparaturbot" },
	{ "Verkaufe Mithrilerz 5k", "sell|nil|nil|Mithrilerz 5k" },
	{ "Biete Kochkunst an", "service|8|nil|Kochkunst an" },
	{ "Brauche Hilfe bei Quest", "nil" },
	{ "Verkaufe Silberbarren 3s", "sell|nil|3s|Silberbarren" },
	{ "verkaufe GROSSEN BRILLANTEN ZAUBERSTAB 20G", "sell|nil|20G|GROSSEN BRILLANTEN ZAUBERSTAB" },
	{ "Kaufen: Lederverarbeitung Muster", "service|4|nil|Lederverarbeitung Muster" },
	{ "suche noch Leinenstoff", "nil" },
	{ "Verkaufen Kupfererz 20 Kupfer", "sell|nil|20 Kupfer|Kupfererz" },
	{ "VK Kupferbarren 1g 20s", "sell|nil|1g 20s|Kupferbarren" },
}
local GERMAN_GROUP = {
	{ "suche Gruppe für BFD", "blackfathom|" },
	{ "Suche Gilde", "nil" },
	{ "Brauche Hilfe bei Quest", "nil" },
	{ "LFM BFD brauchen noch Heiler und DD", "blackfathom|damage,healer" },
	{ "LFM Strat benötigt Tank oder Heiler", "stratholme|healer,tank" },
	{ "Suchen noch Heiler für SM Bib", "scarlet|healer" },
	{ "Suche Tank für BRD", "brd|tank" },
	{ "suche noch Leinenstoff", "nil" },
	{ "LFM ZG suchen DDs", "zg|damage" },
	{ "LFG BFD Heiler", "blackfathom|" },
	{ "LFM UBRS brauchen keinen Heiler mehr, suchen DD", "brs|damage" },
	{ "SUCHE GRUPPE FÜR STRAT", "stratholme|" },
	{ "Suchen Leute für unsere Gilde", "nil" },
	{ "LFM Mara suche einen Heal", "maraudon|healer" },
	{ "LFM BWL brauchen Schaden", "bwl|damage" },
}
local ENGLISH_TRADE = {
	{ "WTS Linen Cloth 5s", "sell|nil|5s|Linen Cloth" },
	{ "WTB Copper Bar 2s 50c", "buy|nil|2s 50c|Copper Bar" },
	{ "LF enchanter crusader", "nil" },
	{ "LF guild", "nil" },
	{ "WTS Lockpicking service", "service|2|nil|Lockpicking service" },
	{ "WTS Copper Ore 50c", "sell|nil|50c|Copper Ore" },
	{ "WTB tailor for runecloth bag", "service|3|nil|tailor for runecloth bag" },
	{ "WTS Arcanite Bar 5k", "sell|nil|nil|Arcanite Bar 5k" },
	{ "selling Black Lotus 3g 50s", "sell|nil|3g 50s|Black Lotus" },
	{ "WTS cooking recipes", "service|8|nil|cooking recipes" },
	{ "WTS Silver Bar 3s", "sell|nil|3s|Silver Bar" },
	{ "LF blacksmith to craft Arcanite Reaper", "service|5|nil|blacksmith to craft Arcanite Reaper" },
	{ "WTB alchemist transmute", "service|6|nil|alchemist transmute" },
	{ "WTS 20 Copper Bar 1g", "sell|nil|nil|20 Copper Bar 1g" },
	{ "hello all", "nil" },
}
local ENGLISH_GROUP = {
	{ "LFM BFD need healer and dps", "blackfathom|damage,healer" },
	{ "LFG strat", "stratholme|" },
	{ "LFM ZG need tank or healer", "zg|healer,tank" },
	{ "LF2M SM need a heal", "scarlet|healer" },
	{ "looking for group BRD", "brd|" },
	{ "LFM UBRS no longer need healer", "brs|" },
	{ "LFM MC gold run", "other|" },
	{ "LFM RFC need 1 tank", "ragefire|" },
	{ "LFM WC need dps", "wailing|damage" },
	{ "LFM strat need one tank and a healer", "stratholme|healer,tank" },
	{ "need a healer for deadmines", "nil" },
	{ "LFG quest help", "quests|" },
}

local passed, failed = 0, 0
local function Run(label, cases, read)
	for _, case in ipairs(cases) do
		local got = read(case[1])
		if got == case[2] then passed = passed + 1 else
			failed = failed + 1
			print(("FAIL %s: %q: got %s, want %s"):format(label, case[1], got, case[2]))
		end
	end
end
Run("German trade", GERMAN_TRADE, Trade)
Run("German group", GERMAN_GROUP, Group)
Run("English trade", ENGLISH_TRADE, Trade)
Run("English group", ENGLISH_GROUP, Group)
print(("board words: %d passed, %d failed (%d German lines, %d English lines)"):format(passed, failed,
	#GERMAN_TRADE + #GERMAN_GROUP, #ENGLISH_TRADE + #ENGLISH_GROUP))
os.exit(failed == 0 and 0 or 1)
