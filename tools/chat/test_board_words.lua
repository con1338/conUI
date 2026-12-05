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
-- "Brauche Hilfe bei Quest", "Suche Tank Schild", guild adverts: no offer,
-- no group post; "Biete Heiler für Strat", "Biete 20g für ...": no sale;
-- "5k": no coin). The English lines gave the same results before the
-- German words came (the files of 028acb1), except two that are better
-- now: "LFM RFC need 1 tank" finds the tank (a count before a role), and
-- "LFM Scholo need dd" style lines find the damage role.
-- Then one check for each German word (a line that only that word makes
-- what it is), and a run as a German client: the game's own craft names
-- (C_Spell) and coin words (SILVER_AMOUNT) stubbed in German.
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
	{ "Kaufen: Lederverarbeitung Muster", "nil" },
	{ "suche noch Leinenstoff", "nil" },
	{ "Verkaufen Kupfererz 20 Kupfer", "sell|nil|20 Kupfer|Kupfererz" },
	{ "VK Kupferbarren 1g 20s", "sell|nil|1g 20s|Kupferbarren" },
	{ "Biete Heiler für Strat", "nil" },
	{ "Biete Tank für Dungeons, PST", "nil" },
	{ "Biete 20g für Arkanitbarren", "nil" },
	{ "Biete VZ an", "service|1|nil|VZ an" },
	{ "Kaufen Leute ein?", "nil" },
	{ "Suche Alchimist für Transmutation", "service|6|nil|Alchimist für Transmutation" },
	{ "VK Alchi Transmute", "service|6|nil|Alchi Transmute" },
	{ "Suche VZler für Kreuzfahrer", "service|1|nil|VZler für Kreuzfahrer" },
	{ "Suche Ingi für Reparaturbot", "service|7|nil|Ingi für Reparaturbot" },
	{ "Biete 20 Gold für Leinenstoff", "nil" },
	{ "Biete Schlossknacken, Trinkgeld gern", "service|2|nil|Schlossknacken, Trinkgeld gern" },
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
	{ "Suche Tank Schild", "nil" },
	{ "Suche Heal Trank", "nil" },
	{ "Suche DD Gear", "nil" },
	{ "Suche Tank Rüstung für Krieger", "nil" },
	{ "Suche Schaden Verzauberung für Waffe", "nil" },
	{ "Suche Heiler für unsere Gilde, MC und BWL", "nil" },
	{ "Suchen Heiler und DDs für unsere Raidgilde", "nil" },
	{ "Suchen noch einen Tank für Strat", "stratholme|tank" },
	{ "Suche noch 2 DD für BRD", "brd|damage" },
	{ "LFM Strat brauche noch nen Heiler", "stratholme|healer" },
	{ "LFM BRD brauchen 1 Tank und 2 DD", "brd|damage,tank" },
	{ "2x DD gesucht für Scholo", "scholomance|damage" },
	{ "Heiler gesucht für BRT", "brd|healer" },
	{ "Heiler gesucht", "nil" },
	{ "Heiler sucht Gruppe für BRT", "brd|" },
	{ "LFM HdW brauchen Heiler", "wailing|healer" },
	{ "LFM Kloster Bib suchen Tank", "scarlet|tank" },
	{ "LFM UBRS fehlt noch Heiler", "brs|healer" },
	{ "Suche Gruppe für Kloster", "scarlet|" },
	{ "LFM DB Nord brauchen DD", "diremaul|damage" },
	{ "Gildenwerbung: Suche Heiler für BRT", "nil" },
	{ "Suchen Tank für Quest in Tanaris quests", "quests|tank" },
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
-- English lines that read better since the German words came: a count
-- before a role, and "dd" as a role.
local ENGLISH_BETTER = {
	{ "LFM RFC need 1 tank", "ragefire|tank" },
	{ "LFM Scholo need dd", "scholomance|damage" },
	{ "LF1M BRD need dd", "brd|damage" },
	{ "LFM ZG need dds", "zg|damage" },
}
Run("German trade", GERMAN_TRADE, Trade)
Run("English group (better)", ENGLISH_BETTER, Group)
Run("German group", GERMAN_GROUP, Group)
Run("English trade", ENGLISH_TRADE, Trade)
Run("English group", ENGLISH_GROUP, Group)
-- One check per German word: a line that is what it is only through it.
local function Each(label, words, line, want, read)
	for _, word in ipairs(words) do
		local text = line:gsub("WORD", word)
		local expect = type(want) == "function" and want(word) or want
		local got = read(text)
		if got == expect then passed = passed + 1 else
			failed = failed + 1
			print(("FAIL word %s %q: %q: got %s, want %s"):format(label, word, text, got, expect))
		end
	end
end
Each("trade sell", { "VK", "Verkaufe", "Verkaufen", "Verkauf", "Biete" }, "WORD Leinenstoff 5s", "sell|nil|5s|Leinenstoff", Trade)
Each("trade buy", { "Kaufe" }, "WORD Leinenstoff 5s", "buy|nil|5s|Leinenstoff", Trade)
local SERVICE_WORDS = {
	{ 1, { "Verzauberkunst", "Verzauberung", "Verzauberungen", "Verzauberer", "VZ", "VZler" } },
	{ 2, { "Schlossknacken", "Schlossknacker" } },
	{ 3, { "Schneiderei", "Schneider" } },
	{ 4, { "Lederverarbeitung", "Lederverarbeiter" } },
	{ 5, { "Schmiedekunst", "Schmied" } },
	{ 6, { "Alchimie", "Alchimist", "Alchi", "Alchemie" } },
	{ 7, { "Ingenieurskunst", "Ingenieur", "Ingi" } },
	{ 8, { "Kochkunst" } },
}
for _, def in ipairs(SERVICE_WORDS) do
	Each("trade service " .. def[1], def[2], "Biete WORD an", function(word) return ("service|%d|nil|%s an"):format(def[1], word) end, Trade)
end
Each("trade coin", { "Silber", "Kupfer" }, "Verkaufe Leinenstoff 5 WORD", function(word) return "sell|nil|5 " .. word .. "|Leinenstoff" end, Trade)
Each("trade biete role", { "Tank", "Heiler", "Heilerin", "Heal", "DD", "DDs", "Schaden" }, "Biete WORD für Strat", "nil", Trade)
Each("group need", { "brauche", "brauchen", "braucht", "benötigt", "benötigen", "suche", "suchen", "sucht", "fehlt", "fehlen" },
	"LFM BFD WORD Heiler", "blackfathom|healer", Group)
Each("group filler", { "noch", "ein", "einen", "eine", "ne", "nen", "2", "2x", "1 x" }, "LFM BFD brauchen WORD Heiler", "blackfathom|healer", Group)
Each("group and/or", { "und", "oder" }, "LFM BFD brauchen Tank WORD Heiler", "blackfathom|healer,tank", Group)
Each("group role", { "Heiler", "Heilerin", "DD", "DDs", "Schaden" }, "LFM BFD brauchen WORD",
	function(word) return (word:find("^Heil") and "blackfathom|healer" or "blackfathom|damage") end, Group)
Each("group seek", { "Suche", "Suchen" }, "WORD noch einen Tank für Strat", "stratholme|tank", Group)
Each("group lfg", { "suche Gruppe", "suche grp" }, "WORD für Strat", "stratholme|", Group)
Each("group guild", { "Gilde", "Raidgilde", "Gildenwerbung", "Mitglieder" }, "Suche Heiler für BRT, WORD", "nil", Group)
local PLACES = {
	{ "ragefire", { "Flammenschlund" } }, { "wailing", { "HdW", "Wehklagen", "Höhlen des Wehklagens" } },
	{ "deadmines", { "VC", "Todesminen" } }, { "shadowfang", { "BSF", "Schattenfang", "Burg Schattenfang" } },
	{ "blackfathom", { "TSG", "Tiefschwarze Grotte" } }, { "stockade", { "Verlies" } }, { "kraul", { "Kral", "KdK" } },
	{ "scarlet", { "Kloster", "Scharlachrote Kloster" } }, { "downs", { "HdK" } }, { "uldaman", { "Uld" } },
	{ "sunken", { "Tempel von Atal'Hakkar" } }, { "brd", { "BRT", "Schwarzfelstiefen" } },
	{ "brs", { "Schwarzfelsspitze", "Untere Schwarzfelsspitze", "Obere Schwarzfelsspitze" } },
	{ "diremaul", { "DB", "Düsterbruch" } }, { "stratholme", { "Strath" } }, { "mc", { "Geschmolzener Kern" } },
	{ "onyxia", { "Onyxias Hort" } }, { "bwl", { "Pechschwingenhort" } }, { "aq20", { "Ruinen von Ahn'Qiraj" } },
	{ "aq40", { "Tempel von Ahn'Qiraj" } },
}
for _, def in ipairs(PLACES) do
	Each("group place " .. def[1], def[2], "LFM WORD brauchen Tank", def[1] .. "|tank", Group)
end

-- A German client: the game's craft names and coin words join the boards'
-- own words (NewState); every line reads the same.
local SPELLS = { [7411] = "Verzauberkunst", [1804] = "Schlossknacken", [3908] = "Schneiderei", [2108] = "Lederverarbeitung",
	[2018] = "Schmiedekunst", [2259] = "Alchimie", [4036] = "Ingenieurskunst", [2550] = "Kochkunst" }
rawset(_G, "C_Spell", rawget(_G, "C_Spell") or {})
local getSpellName = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) return SPELLS[id] end
local amounts = { GOLD_AMOUNT = rawget(_G, "GOLD_AMOUNT"), SILVER_AMOUNT = rawget(_G, "SILVER_AMOUNT"), COPPER_AMOUNT = rawget(_G, "COPPER_AMOUNT") }
rawset(_G, "GOLD_AMOUNT", "%d Gold")
rawset(_G, "SILVER_AMOUNT", "%d Silber")
rawset(_G, "COPPER_AMOUNT", "%d Kupfer")
tradeState = NewState()
local native = 0
for _, words in ipairs(tradeState.services) do
	for _, word in ipairs(words) do if word == "alchimie" or word == "verzauberkunst" then native = native + 1 end end
end
if native >= 2 and tradeState.coins.silber == 2 and tradeState.coins.kupfer == 3 then passed = passed + 1 else
	failed = failed + 1
	print("FAIL German client: the game's craft names and coin words are read")
end
Run("German trade (German client)", GERMAN_TRADE, Trade)
Run("English trade (German client)", ENGLISH_TRADE, Trade)
C_Spell.GetSpellName = getSpellName
for key, value in pairs(amounts) do rawset(_G, key, value) end

print(("board words: %d passed, %d failed (%d German lines, %d English lines)"):format(passed, failed,
	#GERMAN_TRADE + #GERMAN_GROUP, #ENGLISH_TRADE + #ENGLISH_GROUP))
os.exit(failed == 0 and 0 or 1)
