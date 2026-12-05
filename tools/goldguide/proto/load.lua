-- Load time and Lua memory of data files: lua5.1 load.lua <file.lua> ...
EldoUI_LootData = { L = {} }
local files = {...}
collectgarbage("collect")
local m0 = collectgarbage("count")
local t0 = os.clock()
for _, f in ipairs(files) do
  local chunk = assert(loadfile(f))
  chunk("EldoUI_LootData", {})
end
local t1 = os.clock()
collectgarbage("collect")
print(string.format("%d Dateien: %.0f ms, %.1f MB Lua-Speicher", #files, (t1 - t0) * 1000, (collectgarbage("count") - m0) / 1024))
