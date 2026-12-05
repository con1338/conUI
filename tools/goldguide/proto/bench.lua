-- Rank every mob of a draft Gold.lua (size.py, variant compact): lua5.1 bench.lua <Gold_compact.lua>
EldoUI_LootData = { L = {} }
assert(loadfile(arg[1] or "Gold_compact.lua"))()
local LD = EldoUI_LootData
local QF = { [0] = 1, 1, 3, 4, 4, 1 }
local function price(id)
  local s = LD.sell[id]; if type(s) == "string" then return tonumber(s:match("%d+")) end
  return s or 0
end
local refCache = {}
local function value(list)
  local v = 0
  local gold, resp, rest = list:match("^(%d+)|(%d+)|(.*)$")
  if gold then v = tonumber(gold) else rest = list end
  for kind, id, ev in rest:gmatch("([rqg]?)(%d*%.?%d*):([%d%.e%-%+]+)") do
    ev = tonumber(ev)
    if kind == "r" then
      id = tonumber(id)
      local rv = refCache[id]
      if not rv then rv = value(LD.goldRefs[id] or ""); refCache[id] = rv end
      v = v + ev * rv
    elseif kind == "q" then
      v = v + ev * QF[tonumber(id)]
    elseif kind == "" and id ~= "" then
      v = v + ev * price(tonumber(id))
    end
  end
  return v
end
local t0 = os.clock()
local rows = {}
for npc, rec in pairs(LD.goldMobs) do rows[#rows + 1] = { npc, value(rec) } end
table.sort(rows, function(a, b) return a[2] > b[2] end)
print(string.format("%d Mobs bewertet und sortiert: %.1f ms", #rows, (os.clock() - t0) * 1000))
