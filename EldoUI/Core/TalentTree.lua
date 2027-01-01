-- The player's talent tree: WoW: Forever gives each class one
-- specialization of its own name, so the game's specialization calls never
-- tell Arms from Protection. The tree with the most points does.
--
--   E:TalentTree()   -> index, name, icon, points of the tree with the most
--                       points in the talent group in use; nil without a
--                       point (or while the game gives no talents). The index
--                       counts the trees from the left, 1 to 3, as Data/
--                       StatWeights.lua does; the name is the game's.
--   E:TalentRole()   -> "melee", "ranged", "healer" or "tank": what that tree
--                       is for (E.roleTalentTrees), nil without a point
--
-- The result is kept until talents change: nameplates ask for it often.
-- Written from scratch for EldoUI.
local _, E = ...

local Number = function(value)
	value = E.Plain(value)
	return type(value) == "number" and value or nil
end
local Call = E.PlainCall

local RETRY = 5 -- seconds before looking again when no point was found
local known     -- { index, name, icon, points } of the last reading
local emptyAt   -- when the last reading found nothing

-- The displayed trees of the class, left to right: group ID -> tree. The
-- game lists them with an order of its own; the place of their talents is
-- what the talent window shows, so that decides.
local function ReadTrees()
	local traits, talents = C_Traits, C_ClassTalents
	if not (traits and talents) then return nil end
	local config = Number(Call(talents.GetActiveConfigID))
	if not config then return nil end
	local spec = PlayerUtil and Number(Call(PlayerUtil.GetCurrentSpecID))
	local treeID = spec and Number(Call(talents.GetTraitTreeForSpec, spec))
	if not treeID then
		local info = Call(traits.GetConfigInfo, config)
		treeID = type(info) == "table" and type(info.treeIDs) == "table" and Number(info.treeIDs[1])
	end
	if not treeID then return nil end
	local nodes, display = Call(traits.GetTreeNodes, treeID), Call(traits.GetGroupDisplayInfoByTreeID, treeID)
	if type(nodes) ~= "table" or type(display) ~= "table" then return nil end
	local trees, byGroup = {}, {}
	for _, info in ipairs(display) do
		local group = type(info) == "table" and Number(info.groupID)
		if group then
			local tree = { name = E.Plain(info.displayName), icon = E.Plain(info.icon), order = Number(info.orderIndex) or #trees + 1, points = 0 }
			trees[#trees + 1], byGroup[group] = tree, tree
		end
	end
	for _, nodeID in ipairs(nodes) do
		local info = Call(traits.GetNodeInfo, config, nodeID)
		for _, id in ipairs(type(info) == "table" and info.groupIDs or {}) do
			local tree = Number(id) and byGroup[id]
			if tree then
				local x = Number(info.posX)
				if x and (not tree.x or x < tree.x) then tree.x = x end
				tree.points = tree.points + (Number(info.ranksPurchased) or 0)
				break
			end
		end
	end
	table.sort(trees, function(a, b)
		if a.x and b.x and a.x ~= b.x then return a.x < b.x end
		return a.order < b.order
	end)
	return trees
end

function E:TalentTree()
	if not known then
		local now = GetTime()
		if emptyAt and now - emptyAt < RETRY and now >= emptyAt then return nil end
		local best
		for index, tree in ipairs(ReadTrees() or {}) do
			if tree.points > 0 and (not best or tree.points > best.points) then best, tree.index = tree, index end
		end
		if not best then
			emptyAt = now
			return nil
		end
		known = best
	end
	local name = known.name
	return known.index, type(name) == "string" and name ~= "" and name or nil, known.icon, known.points
end

function E:TalentRole()
	local index = self:TalentTree()
	local _, class = UnitClass("player")
	local roles = index and self.roleTalentTrees[E.Plain(class) or ""]
	return roles and roles[index] or nil
end

-- The core's own handler runs before every module's, so nobody who hears
-- the same event reads the old tree.
local function Forget()
	known, emptyAt = nil, nil
end
for _, event in ipairs({ "TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_LIST_UPDATED", "PLAYER_TALENT_UPDATE",
	"CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED" }) do
	E:RegisterEvent(event, Forget, E)
end
