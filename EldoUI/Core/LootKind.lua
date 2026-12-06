-- EldoUI loot kind: is the open loot window a corpse's loot, or what your
-- own skinning, mining, herb gathering or pick pocketing gave?
--
--   E:LootFromGathering()   true while the loot window follows such a cast
--
-- The Farming bar and Mob and Loot Info count a creature source of a loot
-- window as a looted corpse. Skinning a corpse (also an empty one) opens a
-- loot window with the same creature GUID, and so do mining or herb
-- gathering a creature and pick pocketing a living one; those windows are
-- not a corpse's loot. Only your own successful casts of these spells count
-- (UNIT_SPELLCAST_SUCCEEDED for "player"); a hidden spell ID counts as none.
-- The mark holds for the next loot window within GATHER_WINDOW seconds and
-- ends when that window closes.
local _, E = ...

local GATHER_WINDOW = 5
-- Classic Era ranks and WoW: Forever's own (SkillLineAbility 1.60.1.71309:
-- skill lines 393 Skinning, 186 Mining, 182 Herbalism), and Pick Pocket.
local GATHER_SPELLS = {
	[8613] = true, [8617] = true, [8618] = true, [10768] = true,                  -- Skinning
	[1240952] = true, [1240963] = true, [1240974] = true, [1240987] = true,
	[2575] = true, [2576] = true, [3564] = true, [10248] = true,                  -- Mining
	[1235230] = true, [1240951] = true, [1240962] = true, [1240973] = true, [1240986] = true,
	[2366] = true, [2368] = true, [3570] = true, [11993] = true, [1235236] = true, -- Herb Gathering
	[921] = true,                                                                 -- Pick Pocket
}
E.GATHER_SPELLS = GATHER_SPELLS

local castAt          -- GetTime() of the last such cast, until a loot window closes
local open = false    -- a loot window that followed one is open

local function Recent()
	return castAt ~= nil and GetTime() - castAt <= GATHER_WINDOW
end

function E:LootFromGathering()
	return open or Recent()
end

local owner = {}
E:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player", function(_, _, unit, _, spellID)
	spellID = E.Plain(spellID)
	if E.Plain(unit) == "player" and GATHER_SPELLS[spellID] then castAt = GetTime() end
end, owner)
local function Opened()
	if Recent() then open = true end
end
E:RegisterEvent("LOOT_READY", Opened, owner)
E:RegisterEvent("LOOT_OPENED", Opened, owner)
E:RegisterEvent("LOOT_CLOSED", function()
	open, castAt = false, nil
end, owner)
