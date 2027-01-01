-- Offline test for the spells EldoUI names per class: a rank that isn't
-- listed, an ID of a spell the class doesn't have, a tick count or a school
-- of another game version.
-- Run from the repository root:
--   lua5.1 tools/classdata/test_class_spells.lua
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua) and
-- gives the character one spell book after another. As on WoW: Forever, the
-- book knows only the highest rank of a spell, and the names, ranks, tick
-- counts and schools below are the client's (tables of build 1.60.1.71619).
-- Checked:
--   * class setups: Shaman (shield and imbue of every rank and per role,
--     Healing Wave in the macro), Druid (Claw, cat page for melee only,
--     Moonfire for Balance);
--   * Shaman cooldown bar: the off hand follows the main hand, an icon
--     without a pick takes the one cast last, else the role's;
--   * reminders: the last rank of Deadly Poison, a healer's blessing and
--     aura, a tank's seal;
--   * Priest and Druid interrupts, the Druid's Feral Charge in the mobility
--     row, Prayer of Mending's own auras, the channel ticks, and the school
--     a cast effect takes.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/classdata/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end
local function Same(got, want, what)
	Check(got == want, ("%s: %s, wanted %s"):format(what, tostring(got), tostring(want)))
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
World.Install()

---------------------------------------------------------------------------
-- The spell book
---------------------------------------------------------------------------
local NAMES = {
	[324] = "Lightning Shield", [325] = "Lightning Shield", [905] = "Lightning Shield", [945] = "Lightning Shield",
	[8134] = "Lightning Shield", [10431] = "Lightning Shield", [10432] = "Lightning Shield", [408510] = "Water Shield",
	[408511] = "Water Shield",
	[8017] = "Rockbiter Weapon", [8018] = "Rockbiter Weapon", [16316] = "Rockbiter Weapon",
	[8024] = "Flametongue Weapon", [8027] = "Flametongue Weapon", [16342] = "Flametongue Weapon",
	[8033] = "Frostbrand Weapon", [16356] = "Frostbrand Weapon",
	[8232] = "Windfury Weapon", [8235] = "Windfury Weapon", [16362] = "Windfury Weapon",
	[16188] = "Nature's Swiftness", [331] = "Healing Wave", [25357] = "Healing Wave",
	[768] = "Cat Form", [1082] = "Claw", [16942] = "Sharpened Claws", [8921] = "Moonfire", [9835] = "Moonfire",
	[16979] = "Feral Charge (Bear)", [1238122] = "Feral Charge", [1850] = "Dash", [15487] = "Silence",
	[401859] = "Prayer of Mending", [401877] = "Prayer of Mending", [1240848] = "Prayer of Mending", [1240849] = "Prayer of Mending",
	[19740] = "Blessing of Might", [25291] = "Blessing of Might", [19742] = "Blessing of Wisdom", [25290] = "Blessing of Wisdom",
	[465] = "Devotion Aura", [10293] = "Devotion Aura", [19746] = "Concentration Aura",
	[20154] = "Seal of Righteousness", [20293] = "Seal of Righteousness", [1311649] = "Seal of Fury", [20423] = "Seal of Fury",
	[2835] = "Deadly Poison", [25347] = "Deadly Poison V",
}
local class, known, offHand = "WARRIOR", {}, false
local function Book(newClass, ...)
	class, known = newClass, {}
	for index = 1, select("#", ...) do known[select(index, ...)] = true end
	World.clock = World.clock + 60
end
-- The highest known rank of a name, as the game's own lookup by name.
local function ByName(name)
	for id in pairs(known) do
		if NAMES[id] == name then return id end
	end
end
rawset(_G, "UnitClass", function(unit) if unit == "player" then return class:sub(1, 1) .. class:sub(2):lower(), class, 1 end end)
rawset(C_SpellBook, "IsSpellKnown", function(id) return known[id] or false end)
rawset(C_SpellBook, "IsSpellInSpellBook", function(id) return known[id] or false end)
rawset(C_Spell, "GetSpellName", function(id) return NAMES[id] end)
rawset(C_Spell, "GetSpellTexture", function(id) return NAMES[id] and "icon:" .. NAMES[id] or nil end)
rawset(C_Spell, "GetSpellInfo", function(spell)
	local id = type(spell) == "string" and ByName(spell) or type(spell) == "number" and spell or nil
	if id and NAMES[id] then return { name = NAMES[id], spellID = id, iconID = id } end
end)
rawset(C_Item, "GetItemInfoInstant", function() return 1, "", "", "", 1, Enum.ItemClass.Weapon end)
rawset(_G, "GetInventoryItemID", function(_, slot) return slot == 17 and offHand and 100 or nil end)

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

-- A local of a module, by its name: looked for in the functions the module
-- offers and the ones those use.
local function Local(module, name)
	local queue, seen = {}, {}
	for _, value in pairs(module) do if type(value) == "function" then queue[#queue + 1] = value end end
	local index = 1
	while queue[index] do
		local fn = queue[index]
		index = index + 1
		if not seen[fn] then
			seen[fn] = true
			for up = 1, 60 do
				local key, value = debug.getupvalue(fn, up)
				if not key then break end
				if key == name and value ~= nil then return value end
				if type(value) == "function" then queue[#queue + 1] = value end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Class setups
---------------------------------------------------------------------------
-- The spell a role's setup puts on the button of a category (bar 1 to 3).
local function Planned(role, category)
	for _, bar in ipairs(E:PremadePlan(role, class).bars) do
		if bar.category == category then return bar.spell, bar.stance end
	end
end
local function Macro(role, name)
	for _, macro in ipairs(E:PremadePlan(role, class).macros) do
		if macro.name == name then return macro.body or "" end
	end
	return ""
end

Book("SHAMAN", 10432, 16362, 16342, 16316, 16188, 25357)
Same(Planned("melee", "defensive"), 10432, "shaman at 60: Lightning Shield, highest rank")
Same(Planned("melee", "utility1"), 16362, "shaman at 60: Windfury Weapon for melee")
Same(Planned("tank", "utility1"), 16362, "shaman at 60: Windfury Weapon for a tank")
Same(Planned("healer", "utility1"), 16342, "shaman at 60: Flametongue Weapon for a healer")
Same(Planned("ranged", "utility1"), 16342, "shaman at 60: Flametongue Weapon for Elemental")
Check(Macro("healer", "EUI Shield"):find("Lightning Shield", 1, true) ~= nil, "shaman at 60: the shield macro casts Lightning Shield")
Check(Macro("healer", "EUI Swift Heal"):find("Healing Wave", 1, true) ~= nil, "shaman at 60: the macro casts Healing Wave after Nature's Swiftness")
Book("SHAMAN", 10432, 408510)
Same(Planned("healer", "defensive"), 408510, "shaman: Water Shield comes first once known")
Book("SHAMAN", 325, 8018)
Same(Planned("healer", "defensive"), 325, "shaman at 16: Lightning Shield, second rank")
Same(Planned("melee", "utility1"), 8018, "shaman at 8: Rockbiter Weapon before the others")
Same(Planned("healer", "utility1"), 8018, "shaman at 8: the same for a healer")

Book("DRUID", 768, 1082, 9835)
local claw, page = Planned("melee", "core1")
Same(claw, 1082, "druid at 20: Claw, first rank")
Same(page, 1, "druid at 20: on the cat page")
Same(Planned("ranged", "core1"), nil, "druid: no cat page for Balance")
Same(Planned("ranged", "core2"), 9835, "druid: Moonfire for Balance")
Same(Planned("healer", "core2"), nil, "druid: no Moonfire for a healer")
-- The key sets name the same spell.
for _, entry in ipairs(E.keybindCategories.classes.DRUID.core1) do
	if entry.page == "cat" then
		Check(tContains(entry.spells, 1082) and not tContains(entry.spells, 16942), "key sets: the cat page's Claw starts with its first rank")
	end
end

---------------------------------------------------------------------------
-- The shaman's cooldown bar
---------------------------------------------------------------------------
local Totems = E.modules.ShamanTotems
local cooldowns = Totems.db.cooldowns
E.db.general.role = "none"
-- shield, main hand, off hand
local function Icons(roleSet)
	cooldowns.roleSet = roleSet
	Totems:ForgetSpells()
	local out = {}
	for _, entry in ipairs(Totems.Cooldowns:Items()) do
		if entry.kind == "shield" then out.shield = entry.item.key
		elseif entry.kind == "imbue" then out[entry.slot == 17 and "off" or "main"] = entry.item.key end
	end
	return out
end
local function Cast(id)
	World.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", id)
end
offHand = true
Book("SHAMAN", 10432, 408510, 16362, 16342, 16316, 16356)
Same(Icons("melee").main, "windfury", "cooldown bar: Windfury for melee")
Same(Icons("melee").off, "windfury", "cooldown bar: the off hand as the main hand")
Same(Icons("melee").shield, "lightning", "cooldown bar: Lightning Shield for melee")
Same(Icons("healer").main, "flametongue", "cooldown bar: Flametongue for a healer")
Same(Icons("healer").shield, "water", "cooldown bar: Water Shield for a healer")
Same(Icons("caster").main, "flametongue", "cooldown bar: Flametongue for a caster")
Same(Icons("caster").shield, "lightning", "cooldown bar: Lightning Shield for a caster")
cooldowns.imbuePick = "frostbrand"
Same(Icons("melee").main, "frostbrand", "cooldown bar: the pick wins")
Same(Icons("melee").off, "frostbrand", "cooldown bar: the off hand follows a pick for the main hand")
cooldowns.imbueOffPick = "rockbiter"
Same(Icons("melee").off, "rockbiter", "cooldown bar: the off hand's own pick")
cooldowns.imbuePick = ""
Totems.active = true
Totems:OnEnable()
Cast(16316)
Same(Icons("melee").main, "windfury", "cooldown bar: casting the off hand's pick leaves the main hand")
Cast(16342)
Same(Icons("melee").main, "flametongue", "cooldown bar: the imbue cast last, any rank")
Cast(408510)
Same(Icons("melee").shield, "water", "cooldown bar: the shield cast last")
Cast(331)
Same(Icons("melee").main, "flametongue", "cooldown bar: another spell changes nothing")
cooldowns.imbueOffPick = ""
Book("SHAMAN", 325, 8018)
Same(Icons("healer").shield, "lightning", "cooldown bar: Lightning Shield while Water Shield is unknown")
Same(Icons("healer").main, "rockbiter", "cooldown bar: Rockbiter while the others are unknown")
offHand = false

---------------------------------------------------------------------------
-- Reminders
---------------------------------------------------------------------------
local Reminders = E.modules.Reminders
local function Slot(key)
	for _, slots in pairs(Reminders.CLASS_BUFFS) do
		for _, slot in ipairs(slots) do if slot.key == key then return slot end end
	end
end
local function Best(key)
	local _, best = Reminders.SlotInfo(Slot(key))
	return best
end
Book("ROGUE", 25347)
Same(Best("ROGUE_POISON"), 25347, "poisons: Deadly Poison V")
for _, line in ipairs(Reminders.POISON_LINES) do
	if line.key == "DEADLY" then Same(line.items[#line.items], 20844, "poisons: the item of Deadly Poison V") end
end
local placed = false
local function Walk(list)
	for _, value in pairs(list) do
		if value == 25347 then placed = true elseif type(value) == "table" then Walk(value) end
	end
end
Walk(E.keybindCategories)
Check(placed, "key sets: Deadly Poison V has its place")

Book("PALADIN", 25291, 25290, 10293, 19746, 20293, 20423)
Reminders.db.lastLines = {}
Same(Best("PALADIN_BLESSING"), 25291, "paladin without a role: Blessing of Might")
E.db.general.role = "healer"
Same(Best("PALADIN_BLESSING"), 25290, "paladin healer: Blessing of Wisdom")
Same(Best("PALADIN_AURA"), 19746, "paladin healer: Concentration Aura")
Same(Best("PALADIN_SEAL"), 20293, "paladin healer: the seal as before")
E.db.general.role = "tank"
Same(Best("PALADIN_SEAL"), 20423, "paladin tank: Seal of Fury")
Same(Best("PALADIN_BLESSING"), 25291, "paladin tank: the blessing as before")
E.db.general.role = "healer"
Reminders:NoteCast(25291)
Same(Best("PALADIN_BLESSING"), 25291, "paladin healer: the blessing cast last comes first")
Book("PALADIN", 19740, 465)
Reminders.db.lastLines = {}
Same(Best("PALADIN_BLESSING"), 19740, "paladin healer without Blessing of Wisdom: Might")
Same(Best("PALADIN_AURA"), 465, "paladin healer without Concentration Aura: Devotion")
E.db.general.role = "none"

---------------------------------------------------------------------------
-- Interrupts, mobility, cues, ticks
---------------------------------------------------------------------------
local Interrupt = Local({ E.modules.UnitFrames.StopInterruptIcons }, "Interrupt")
Check(type(Interrupt) == "function", "cast bars: the interrupt lookup found")
if Interrupt then
	Book("PRIEST", 15487)
	Same(Interrupt(), 15487, "cast bars: a priest's Silence")
	Book("DRUID", 1238122)
	Same(Interrupt(), 1238122, "cast bars: a druid's Feral Charge")
end
local mobility = Local(E.modules.Cooldowns or {}, "MOBILITY") or Local(E.modules.CooldownManager or {}, "MOBILITY")
for _, module in pairs(E.modules) do
	if not mobility then mobility = Local(module, "MOBILITY") end
end
Check(mobility and tContains(mobility.DRUID, 1238122) and not tContains(mobility.DRUID, 16979), "mobility row: the druid's Feral Charge")

Book("PRIEST", 401859)
local Cues = Local(E.modules.ActionBars, "CueTable")
Check(type(Cues) == "function", "spell cues: the table found")
if Cues then
	local ActionBars = E.modules.ActionBars
	local CuesOn = ActionBars.CuesOn
	ActionBars.CuesOn = function() return true end
	local list = Cues({ ids = { ["Prayer of Mending"] = { 401859 } } })["Prayer of Mending"] or {}
	ActionBars.CuesOn = CuesOn
	local ids = list[1] and list[1].ids or {}
	Check(ids[401877] and ids[1240848] and ids[1240849], "spell cues: the auras Prayer of Mending leaves")
end

local Ticks = Local(E.modules.UnitFrames, "ChannelTicks")
Check(type(Ticks) == "function", "cast bars: the tick count found")
for _, case in ipairs({
	{ 5143, "Arcane Missiles", 3 }, { 5144, "Arcane Missiles", 4 }, { 5145, "Arcane Missiles", 5 }, { 25345, "Arcane Missiles", 5 },
	{ 136, "Mend Pet", 5 }, { 13544, "Mend Pet", 5 }, { 10797, "Starshards", 6 }, { 1316697, "Wrack", 6 },
	{ 1260270, "Rapid Regeneration", 5 }, { 402261, "Penance", 2 }, { 1240736, "Penance", 2 }, { 746, "First Aid", 6 },
	{ 3267, "First Aid", 7 }, { 18610, "First Aid", 8 }, { 30020, "First Aid", 10 }, { 15407, "Mind Flay", 3 }, { 10, "Blizzard", 8 },
	{ 133, "Fireball", nil } }) do
	NAMES[case[1]] = case[2]
end
-- The names reach the count through the first rank; read it again.
if Ticks then
	for index = 1, 10 do
		if debug.getupvalue(Ticks, index) == "ticksByName" then debug.setupvalue(Ticks, index, nil) end
	end
	for _, case in ipairs({ { 5143, 3 }, { 5144, 4 }, { 5145, 5 }, { 25345, 5 }, { 136, 5 }, { 13544, 5 }, { 10797, 6 }, { 1316697, 6 },
		{ 1260270, 5 }, { 402261, 2 }, { 1240736, 2 }, { 746, 6 }, { 3267, 7 }, { 18610, 8 }, { 30020, 10 }, { 15407, 3 }, { 10, 8 } }) do
		Same(Ticks(case[1], NAMES[case[1]]), case[2], ("channel ticks: %s (%d)"):format(NAMES[case[1]], case[1]))
	end
	Same(Ticks(133, "Fireball"), nil, "channel ticks: none for a cast")
end

---------------------------------------------------------------------------
-- Cast effects: the school of a spell
---------------------------------------------------------------------------
local CastFX = E.modules.CastFX
local SCHOOLS = {
	arcane = { 2912, 8921, 2782, 1510, 3044, 5116, 1130, 1543, 20736, 6197, 10797, 5143 },
	nature = { 2878, 131, 546, 19801, 2094, 331 },
	frost = { 5394, 5675, 116 },
	shadow = { 1122, 2096, 686 },
	fire = { 401502, 1237313, 412758, 1293813, 133 },
	physical = { 5763, 11400, 458822, 1214168, 2480, 7918, 7919, 19434 },
	holy = { 635, 2050 },
}
for id, name in pairs({ [2912] = "Starfire", [8921] = "Moonfire", [1510] = "Volley", [2480] = "Shoot Bow", [7918] = "Shoot Gun",
	[7919] = "Shoot Crossbow", [14294] = "Volley", [9876] = "Starfire" }) do NAMES[id] = name end
-- Shoot and Volley share an icon in the client.
local Texture = C_Spell.GetSpellTexture
rawset(C_Spell, "GetSpellTexture", function(id)
	if id == 1510 or id == 2480 or id == 7918 or id == 7919 then return 132222 end
	return Texture(id)
end)
CastFX.BuildSpellMaps(true)
for school, ids in pairs(SCHOOLS) do
	for _, id in ipairs(ids) do Same(CastFX.SchoolOf(id), school, "cast effects: the school of " .. (NAMES[id] or id)) end
end
Same(CastFX.SchoolOf(14294, "Volley"), "arcane", "cast effects: a later rank of Volley")
Same(CastFX.SchoolOf(9876, "Starfire"), "arcane", "cast effects: a later rank of Starfire")

for _, err in ipairs(World.errors) do
	failed = failed + 1
	print("FAIL: error at " .. err.phase .. ": " .. err.message)
end
print(("%d of %d checks passed"):format(passed, passed + failed))
os.exit(failed == 0 and 0 or 1)
