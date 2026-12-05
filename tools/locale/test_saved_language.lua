-- Offline test for a saved language whose pack is gone
-- (EldoUI/Core/Locale.lua, DiscoverPacks and E:AvailableLanguages;
-- EldoUI/Core/Config.lua, E:LanguageChoices and E:SettleLanguageChoice).
-- Run from the repository root:
--   lua5.1 tools/locale/test_saved_language.lua
-- conUI ships English and German only: EldoUI's Danish pack
-- (EldoUI_Locale_daDK) was removed. A player who picked Dansk earlier still
-- has "daDK" saved, and an old EldoUI_Locale_daDK folder may still sit in
-- the AddOns folder until they delete it.
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua)
-- with the folders of this repository and "daDK" saved as the language.
-- Checked: the German pack is found and offered, Danish is not (no pack,
-- no table); the texts are English and E:GetLanguage() is "enUS" from the
-- start (Core/Locale.lua, E:SetLanguage), so no Danish date, font or
-- keyboard rule applies; the saved choice becomes English at the log-in;
-- German still loads; no errors. And an old EldoUI_Locale_daDK folder
-- left in the AddOns folder (an empty stand-in, also one that names its
-- language in its TOC) is not taken for a pack either: conUI offers English
-- and German only (E.localeNames). The German pack is found in the same
-- scan, so the check is not empty.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/locale/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
Check(World.AddAddon("EldoUI_Locale_deDE"), "the German pack is in the repository")
Check(not World.AddAddon("EldoUI_Locale_daDK"), "the Danish pack is not in the repository")
World.Install()

-- Saved by an earlier version: Dansk picked under General > EldoUI language.
rawset(_G, "EldoUIDB", { global = { locale = { language = "daDK" } } })

World.phase = "load"
World.LoadAddOn("EldoUI")
local E = World.addons.EldoUI.ns
local L = E.L

local function Has(list, code)
	for _, value in ipairs(list) do if value == code then return true end end
	return false
end

local packs = E:LocalePacks(true)
Check(packs.deDE == "EldoUI_Locale_deDE", "the German pack is found")
Check(packs.daDK == nil, "no Danish pack is found")
local available = E:AvailableLanguages()
Check(Has(available, "deDE"), "German can be picked")
Check(not Has(available, "daDK"), "Danish can't be picked")
Check(not World.loaded.EldoUI_Locale_daDK, "nothing Danish loaded")
Check(L["Who"] == "Who" and L["Close"] == "Close", "the texts are English")
Check(E:GetLanguage() == "enUS", "the session is English from the start (got " .. tostring(E:GetLanguage()) .. ")")

World.phase = "PLAYER_LOGIN"
World.loggedIn = true
World.Fire("PLAYER_LOGIN")
World.phase = "PLAYER_ENTERING_WORLD"
World.Fire("PLAYER_ENTERING_WORLD", true, false)
World.phase = "timers"
World.RunTimers(5)
World.phase = "test"

local values = E:LanguageChoices()
Check(values.deDE == "Deutsch", "the language choices offer Deutsch")
Check(values.daDK == nil, "the language choices don't offer Dansk")
Check(EldoUIDB.global.locale.language == "enUS",
	"the saved Danish choice became English (got " .. tostring(EldoUIDB.global.locale.language) .. ")")
Check(L["Who"] == "Who", "the texts stay English")
Check(E:GetLanguage() == "enUS", "and stays English after the log-in (got " .. tostring(E:GetLanguage()) .. ")")
-- A German client still gets German without a saved choice of its own:
-- the guard is only for a picked language that is not the client's.
World.locale = "deDE"
E:SetLanguage("deDE")
Check(E:GetLanguage() == "deDE" and L["Close"] ~= "Close", "German still works (" .. tostring(L["Close"]) .. ")")
World.locale = "enUS"
E:SetLanguage("enUS")

-- An old Danish folder still in the AddOns folder is no pack.
World.addons.EldoUI_Locale_daDK = { name = "EldoUI_Locale_daDK", meta = {}, files = {}, demand = true }
table.insert(World.addonList, "EldoUI_Locale_daDK")
World.addons.EldoUI_OldLanguages = { name = "EldoUI_OldLanguages", meta = { ["X-EldoUI-Locale"] = "daDK, frFR" }, files = {}, demand = true }
table.insert(World.addonList, "EldoUI_OldLanguages")
packs = E:LocalePacks(true)
Check(packs.deDE == "EldoUI_Locale_deDE", "the German pack is found in the same scan")
Check(packs.daDK == nil and packs.frFR == nil, "an old EldoUI_Locale_daDK folder or a TOC naming daDK is no pack")
Check(not Has(E:AvailableLanguages(), "daDK"), "and Danish still can't be picked")
values = E:LanguageChoices()
Check(values.daDK == nil and values.deDE == "Deutsch", "the choices stay English and Deutsch")
E:SetLanguage("daDK")
Check(E:GetLanguage() == "enUS", "a saved daDK with the old folder present is English (got " .. tostring(E:GetLanguage()) .. ")")
Check(not World.loaded.EldoUI_Locale_daDK, "the old Danish folder is not loaded")
E:SetLanguage("enUS")

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for index = 1, math.min(#errors, 20) do print("  " .. errors[index]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
