-- Offline test: the Loot Sim's WoW: Forever values from builds 1.60.1.71346, 1.60.1.71427 and 1.60.1.71542.
-- Run from the repository root:
--   lua5.1 tools/lootsim/test_forever_values.lua
-- The build changed three talents and abilities the sim plays (issue #49):
--   Hemorrhage (16511): 145 % weapon damage, 210 % with a dagger (100 % and 145 % before). The sim gives the
--     ability its weapon share (mult) and, new, a share with a dagger in the main hand (daggerMult).
--   Lone Wolf (415370, one rank): 15 % more damage without a pet (20 % before).
--   Call of Thunder (16120, one rank): +5 % crit for Lightning Bolt and Chain Lightning (the sim counted 1 %);
--     its new -50 % Mana is in the cost the reader takes from the game.
-- It loads the real sim files (they need nothing of the game) and checks the numbers and that a dagger changes
-- Hemorrhage's damage while other weapons and other abilities keep their share.
-- Build 1.60.1.71427 (issue #61) changes the description of Life Tap: its health leaves out Improved Life Tap, its
-- mana keeps it. The sim reads the health and adds the talent once (20 % at 2/2, not 44 %).
-- Build 1.60.1.71542 (issue #66) gives every rank of Mortal Strike (12294, 21551, 21552, 21553) a new effect, 150 %
-- weapon damage (100 % before), after its flat bonus, and names it first in the description: "deals 150% weapon
-- damage plus 160". The share multiplies the bonus too, as Classic Era's descriptions of Backstab, Ambush and Shred
-- (same effect order) show: 1.5 x (weapon + 160). The sim reads the bonus after the percent, not the first number
-- (that would be the 150), and multiplies it (multBonus); a text it cannot read gets the multiplied fallback, 240.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/lootsim/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL: " .. what)
	end
end
local function Near(got, want, what)
	Check(type(got) == "number" and math.abs(got - want) < 1e-9, ("%s (got %s, want %s)"):format(what, tostring(got), tostring(want)))
end

-- Rng.lua opens the addon with the global EldoUI; the reader only needs its call helper to load.
EldoUI = { PlainCallEach = function() end }
local S = {}
for _, path in ipairs({ "Rng.lua", "Combat.lua", "Data.lua", "Engine.lua", "Reader.lua" }) do
	local chunk = assert(loadfile(ROOT .. "EldoUI_LootSim/" .. path))
	chunk("EldoUI_LootSim", S)
end
local D, Engine, Reader = S.Data, S.Engine, S.Reader

-- Data
local hemo = D.SPELLS.ROGUE.hemorrhage
Near(hemo.mult, 1.45, "Hemorrhage: 145 % weapon damage")
Near(hemo.daggerMult, 2.1, "Hemorrhage: 210 % with a dagger")
Near(D.TALENTS.HUNTER["Lone Wolf"].per, 0.15, "Lone Wolf: 15 % per rank")

local mods = {}
Reader.ApplyTalent(mods, D.TALENTS.SHAMAN["Call of Thunder"], 1)
Near(mods.critChance["spell:lightningBolt"], 5, "Call of Thunder 1/1: +5 % crit for Lightning Bolt")
Near(mods.critChance["spell:chainLightning"], 5, "Call of Thunder 1/1: +5 % crit for Chain Lightning")
mods = {}
Reader.ApplyTalent(mods, D.TALENTS.HUNTER["Lone Wolf"], 1)
Near(mods.special.loneWolf, 0.15, "Lone Wolf 1/1: 15 %")

-- Engine: the base damage an ability rolls before hit and crit (no attack power, a fixed weapon roll).
local function Base(key, kind)
	local sheet = {
		class = "ROGUE", level = 60, ap = 0, crit = 0, hit = 0,
		mh = { min = 100, max = 100, speed = 2, skill = 300, kind = kind },
		spells = { [key] = {} },
	}
	local fight = Engine.New(sheet, nil, { seed = 1 })
	local seen
	function fight:Yellow(_, _, base)
		seen = base
		return "hit"
	end
	Check(fight:Try(key), key .. " with a " .. kind .. " is used")
	return seen
end
Near(Base("hemorrhage", "sword"), 145, "Hemorrhage with a sword: 145 % of the weapon")
Near(Base("hemorrhage", "mace"), 145, "Hemorrhage with a mace: 145 % of the weapon")
Near(Base("hemorrhage", "dagger"), 210, "Hemorrhage with a dagger: 210 % of the weapon")
Near(Base("backstab", "dagger"), 100 * D.SPELLS.ROGUE.backstab.mult + D.SPELLS.ROGUE.backstab.bonus,
	"Backstab keeps its share and bonus (no dagger share of its own)")
Near(Base("sinisterStrike", "dagger"), 100 + D.SPELLS.ROGUE.sinisterStrike.bonus, "Sinister Strike keeps 100 % with a dagger")

-- Life Tap rank 6 (11689, 420 + spirit) with 100 spirit and Improved Life Tap 2/2, as the game writes it since
-- 1.60.1.71427.
local tap = Reader.ParseSpell(D.SPELLS.WARLOCK.lifeTap,
	"Converts 520 Health into 624 Mana for you. Spirit increases the amount converted.", 60)
Near(tap.mana, 520, "Life Tap: the health converted, the first number")
local function Tapped(rank)
	local talents = {}
	if rank > 0 then Reader.ApplyTalent(talents, D.TALENTS.WARLOCK["Improved Life Tap"], rank) end
	local fight = Engine.New({ class = "WARLOCK", level = 60, power = 0, maxPower = 5000, spells = { lifeTap = tap }, mods = talents },
		nil, { seed = 1 })
	Check(fight:Try("lifeTap"), "Life Tap is used with Improved Life Tap " .. rank .. "/2")
	return fight.power
end
Near(Tapped(0), 520, "Life Tap without the talent: 520 mana")
Near(Tapped(2), 624, "Life Tap with Improved Life Tap 2/2: 624 mana, the talent once")

-- Mortal Strike since 1.60.1.71542: the game's description of the top rank (21553) and of rank 2 (21551).
local ms = D.SPELLS.WARRIOR.mortalStrike
Near(ms.mult, 1.5, "Mortal Strike: 150 % weapon damage")
local function MortalStrike(bonus)
	return "A vicious strike that deals 150% weapon damage plus " .. bonus .. " and wounds the target, "
		.. "reducing the effectiveness of any healing by 50% for 10 sec."
end
local rank4 = Reader.ParseSpell(ms, MortalStrike(160), 60)
Near(rank4.bonus, 240, "Mortal Strike rank 4: the bonus after the percent (not the 150), times 1.5")
Check(rank4.parsed == true, "Mortal Strike rank 4: the description is read, not the fallback")
local rank2 = Reader.ParseSpell(ms, MortalStrike(110), 50)
Near(rank2.bonus, 165, "Mortal Strike rank 2: its own bonus, times 1.5")
local unread = Reader.ParseSpell(ms, nil, 60)
Check(unread.parsed == false, "Mortal Strike without a description: the fallback")
Near(unread.bonus, 240, "Mortal Strike's fallback at level 60: 160 times 1.5")
-- French writes a no-break space before "%"; the reader does not see the percent there and takes the fallback.
local french = Reader.ParseSpell(ms, "Une attaque vicieuse qui inflige 150\194\160% des dégâts de l’arme plus 160 et blesse "
	.. "la cible.", 60)
Near(french.bonus, 240, "Mortal Strike in French at level 60: the fallback, 240")
local function Struck(values)
	local sheet = {
		class = "WARRIOR", level = 60, ap = 0, crit = 0, hit = 0, startRage = 100,
		mh = { min = 100, max = 100, speed = 3.6, skill = 300, kind = "sword", twoHand = true },
		spells = { mortalStrike = values },
	}
	local fight = Engine.New(sheet, nil, { seed = 1 })
	local seen
	function fight:Yellow(_, _, base)
		seen = base
		return "hit"
	end
	Check(fight:Try("mortalStrike"), "Mortal Strike is used")
	return seen
end
Near(Struck(rank4), 1.5 * (100 + 160), "Mortal Strike rank 4: 150 % of weapon damage plus 160")
Near(Struck(rank2), 1.5 * (100 + 110), "Mortal Strike rank 2: 150 % of weapon damage plus 110")

print(("%d checks passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
