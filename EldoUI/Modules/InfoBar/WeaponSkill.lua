-- The Info Bar's native weapon skill ranks and caps.
local _, E = ...
local L = E.L
local M = E.modules.InfoBar

if not (C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID) then return end

-- ItemWeaponSubclass -> SkillLine on WoW: Forever. Shields, fishing
-- poles and unsupported weapon subclasses do not name a weapon skill.
local WEAPON = {
	[0] = 44, [1] = 172, [2] = 45, [3] = 46, [4] = 54, [5] = 160,
	[6] = 229, [7] = 43, [8] = 55, [10] = 136, [13] = 473,
	[15] = 173, [16] = 176, [18] = 226, [19] = 228,
}
local UNARMED, DEFENSE = 162, 95
local remembered = {}
local lastEquipped = {}

local function Skill(id)
	local skillInfo = C_SkillInfo
	local read = type(skillInfo) == "table" and skillInfo.GetSkillLineInfoByID
	if type(read) ~= "function" then return remembered[id], false end
	local ok, line = pcall(read, id)
	if not ok or E:IsSecret(line) or (type(line) == "table" and canaccesstable and not canaccesstable(line)) then
		return remembered[id], false
	end
	if type(line) ~= "table" then
		remembered[id] = nil
		return nil
	end
	local name, rank, cap = E.Plain(line.name), E.Plain(line.rank), E.Plain(line.maxRank)
	if type(name) ~= "string" or type(rank) ~= "number" or type(cap) ~= "number" then
		return remembered[id], false
	end
	if rank <= 0 or cap <= 0 then
		remembered[id] = nil
		return nil
	end
	local skill = remembered[id]
	if not skill or skill.name ~= name or skill.rank ~= rank or skill.cap ~= cap then
		skill = { name = name, rank = rank, cap = cap }
		remembered[id] = skill
	end
	return skill, true
end

local function Equipped()
	local list, seen, hasWeapon = {}, {}, false
	for slot = 16, 18 do
		local ok, item = pcall(GetInventoryItemID, "player", slot)
		if not ok or E:IsSecret(item) then return lastEquipped, false end
		if type(item) == "number" and item > 0 then
			local _, _, _, _, _, class, subclass = E.PlainCallAll(C_Item and C_Item.GetItemInfoInstant, item)
			if type(class) ~= "number" then return lastEquipped, false end
			if class == 2 then
				if type(subclass) ~= "number" then return lastEquipped, false end
				hasWeapon = true
				local id = WEAPON[subclass]
				if id and not seen[id] then
					list[#list + 1], seen[id] = id, true
				end
			end
		end
	end
	if not hasWeapon then list[1] = UNARMED end
	lastEquipped = list
	return list, true
end

local function Value(skill)
	local text = ("%d / %d"):format(skill.rank, skill.cap)
	if skill.rank < skill.cap then
		return E:StatusText("warn", ("%s (-%d)"):format(text, skill.cap - skill.rank))
	end
	return E:StatusText("good", text)
end

local function Tip(tooltip)
	local seen, other = {}, {}
	for _, id in ipairs(Equipped()) do
		local skill = Skill(id)
		if skill then E.UIKit.TipPair(tooltip, skill.name, Value(skill)) end
		seen[id] = true
	end
	for _, id in pairs(WEAPON) do
		if not seen[id] then
			local skill = Skill(id)
			if skill then other[#other + 1] = skill end
		end
	end
	if not seen[UNARMED] then
		local skill = Skill(UNARMED)
		if skill then other[#other + 1] = skill end
	end
	table.sort(other, function(a, b) return a.name < b.name end)
	for _, skill in ipairs(other) do E.UIKit.TipPair(tooltip, skill.name, Value(skill)) end
	local defense = Skill(DEFENSE)
	if defense then E.UIKit.TipPair(tooltip, defense.name, Value(defense)) end
	E.UIKit.TipText(tooltip, L["Below the cap, you miss more often. Hits with that weapon raise its skill."])
end

local function SkillsAvailable()
	return type(ToggleCharacter) == "function" and type(_G.SkillsFrame) == "table"
end

E:RegisterDataText("WeaponSkill", {
	title = "Weapon skill",
	events = { "SKILL_LINES_CHANGED", "PLAYER_EQUIPMENT_CHANGED" },
	text = function()
		for _, id in ipairs(Equipped()) do
			local skill = Skill(id)
			if skill then return M.Label(skill.name .. " ") .. Value(skill) end
		end
		return M.Label(L["Weapon skill"] .. " ") .. M.Value("—")
	end,
	tooltip = Tip,
	hint = function() return SkillsAvailable() and { L["Click"], L["skills list"] } or nil end,
	onClick = function(_, button)
		if button == "LeftButton" and SkillsAvailable() then ToggleCharacter("SkillsFrame", true) end
	end,
})

M.defaults.weaponSkillNotice = false
local Notices = { previous = {}, announced = {} }
local function Watch(self, event)
	local equipped, readable = Equipped()
	if not readable then return end
	local current = {}
	local level = E.PlainCall(UnitLevel, "player")
	local mayNotify = event == "SKILL_LINES_CHANGED" and M.db.weaponSkillNotice
		and type(level) == "number" and level > 0 and not InCombatLockdown()
	for _, id in ipairs(equipped) do
		local skill, fresh = Skill(id)
		local earlier = self.previous[id]
		current[id] = skill
		if mayNotify and fresh and earlier and earlier.cap == skill.cap and earlier.rank < skill.cap
			and skill.rank >= skill.cap and self.announced[id] ~= level then
			self.announced[id] = level
			M:PushAlert({ title = L["Weapon skill"], text = L["%s reached its cap of %d."]:format(skill.name, skill.cap),
				options = { page = "module:InfoBar", key = "weaponSkillNotice" } })
		end
	end
	self.previous = current
end

function Notices:Enable()
	Watch(self)
	E:RegisterEvent("SKILL_LINES_CHANGED", Watch, self)
	E:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", Watch, self)
end

function Notices:Disable()
	E:UnregisterEvent("SKILL_LINES_CHANGED", self)
	E:UnregisterEvent("PLAYER_EQUIPMENT_CHANGED", self)
	self.previous = {}
end

M:AddExtra(Notices)
M.InsertOptions({
	{ type = "toggle", key = "weaponSkillNotice", label = "Weapon skill cap notice",
		desc = "Show a notice when an equipped weapon skill reaches its current cap." },
})
