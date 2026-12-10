-- Offline test: the Loot Sim's WoW: Forever values from build 1.60.1.71346.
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

print(("%d checks passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
