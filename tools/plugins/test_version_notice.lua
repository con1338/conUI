-- Offline test for the version notice and the plugin version check
-- (EldoUI/Core/Plugins.lua). Run from the repository root:
--   lua5.1 tools/plugins/test_version_notice.lua
-- From 0.7.5 on conUI has its own version numbers; the EldoUI release it
-- is built on is X-EldoUI-Base in EldoUI/EldoUI.toc (E.eldouiBase). Under
-- EldoUI's prefix "EldoUIVer", EldoUI 0.7.4004 would look newer than conUI
-- 0.7.5, so conUI sends and reads its version under its own prefix only.
-- Plugins name EldoUI versions (X-Min-EldoUI), so E:IsVersionAtLeast checks
-- the base, not 0.7.5 (which reads as older than 0.7.4000).
-- This starts all of EldoUI in the offline game (tools/harness/wow.lua).
-- Checked: E.version and E.eldouiBase come from the .toc; the message goes
-- to the guild under "conUIVer" with conUI's own version, and "EldoUIVer"
-- is neither registered nor sent; through CHAT_MSG_ADDON, "1;0.7.4004;"
-- under EldoUIVer gives no notice, "1;0.7.4;" and "1;0.7.5;" under conUIVer
-- give none, "1;0.7.6;" gives one chat line that names conUI; the check
-- against the base (0.7.4000 yes, 0.7.4004 and 0.7.5000 no), a plugin's
-- minEldoUI against it, its texts naming EldoUI's versions as EldoUI's, the
-- old version without X-EldoUI-Base; conUI's version in the diagnostics and
-- the bug report; the Ready Check Report's version column (only marked conUI
-- versions compared, "-p1" older, EldoUI's grey); no errors.
local ROOT = (arg and arg[0] or ""):match("^(.-)tools/plugins/") or "./"

local passed, failed = 0, 0
local function Check(ok, what)
	if ok then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. what) end
end

local World = dofile(ROOT .. "tools/harness/wow.lua")
World.root = ROOT
World.locale = "enUS"
World.globalNames = dofile(ROOT .. "tools/ci/globals.lua")
assert(World.AddAddon("EldoUI"), "EldoUI/EldoUI.toc not found")
World.Install()

-- Every prefix registered with the game.
local registered = {}
C_ChatInfo.RegisterAddonMessagePrefix = function(prefix)
	registered[prefix] = true
	return nil
end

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

---------------------------------------------------------------------------
-- The versions from the .toc
---------------------------------------------------------------------------
local meta = World.addons.EldoUI.meta
Check(E.version == meta.Version, ("E.version is the .toc's Version (%s, got %s)"):format(tostring(meta.Version), tostring(E.version)))
Check(meta["X-EldoUI-Base"] ~= nil, "EldoUI/EldoUI.toc has X-EldoUI-Base")
Check(E.eldouiBase == meta["X-EldoUI-Base"],
	("E.eldouiBase is the .toc's X-EldoUI-Base (%s, got %s)"):format(tostring(meta["X-EldoUI-Base"]), tostring(E.eldouiBase)))

-- From here on the versions of the release that brought this: conUI 0.7.5
-- on EldoUI 0.7.4003 (the test stays true when the .toc moves on).
E.version, E.eldouiBase = "0.7.5", "0.7.4003"

local printed = {}
local Print = E.Print
E.Print = function(self, ...)
	local parts = {}
	for index = 1, select("#", ...) do parts[#parts + 1] = tostring((select(index, ...))) end
	printed[#printed + 1] = table.concat(parts, " ")
	return Print(self, ...)
end

---------------------------------------------------------------------------
-- Sending: conUI's own prefix, conUI's own version
---------------------------------------------------------------------------
local sent = {}
local SendComm = E.SendComm
E.SendComm = function(self, prefix, payload, channel, target, opts)
	sent[#sent + 1] = { prefix = prefix, payload = payload, channel = channel, raw = type(opts) == "table" and opts.raw }
	return SendComm(self, prefix, payload, channel, target, opts)
end
local IsInGuild = rawget(_G, "IsInGuild")
rawset(_G, "IsInGuild", function() return true end)

Check(E:AnnounceVersions() == true, "the version goes out to the guild")
Check(#sent == 1, ("one message (got %d)"):format(#sent))
local message = sent[1] or {}
Check(message.prefix == "conUIVer", ("under the prefix conUIVer (got %s)"):format(tostring(message.prefix)))
Check(type(message.prefix) == "string" and #message.prefix <= 16, "the prefix has at most 16 characters")
Check(message.channel == "GUILD", ("to the guild (got %s)"):format(tostring(message.channel)))
Check(type(message.payload) == "string" and message.payload:find("^1;0%.7%.5;") ~= nil,
	("in EldoUI's format with conUI's own version, \"1;0.7.5;...\" (got %s)"):format(tostring(message.payload)))
Check(message.raw == true, "as one plain message")
Check(E:GetVersionMessage():find("^1;0%.7%.5;") ~= nil, "E:GetVersionMessage() starts with 1;0.7.5;")
Check(registered.conUIVer == true, "conUIVer is registered with the game")
Check(registered.EldoUIVer == nil, "EldoUIVer is not registered")
for _, entry in ipairs(sent) do
	Check(entry.prefix ~= "EldoUIVer", "nothing is sent under EldoUIVer")
end
rawset(_G, "IsInGuild", IsInGuild)
E.SendComm = SendComm

---------------------------------------------------------------------------
-- Receiving, the way the game hands it over (CHAT_MSG_ADDON)
---------------------------------------------------------------------------
local function Hear(prefix, text, sender)
	World.Fire("CHAT_MSG_ADDON", prefix, text, "GUILD", sender or "Other-Realm")
end

Hear("EldoUIVer", "1;0.7.4004;", "Eldoplayer-Realm")
Check(E:GetNewerVersionSeen() == nil, "EldoUI 0.7.4004 under EldoUIVer: no notice")
Hear("EldoUIVer", "1;0.7.4003-p1;", "Oldcon-Realm")
Check(E:GetNewerVersionSeen() == nil, "conUI 0.7.4003-p1 under EldoUIVer: no notice")
Hear("conUIVer", "1;0.7.4;")
Check(E:GetNewerVersionSeen() == nil, "0.7.4 under conUIVer: no notice (older)")
Hear("conUIVer", "1;0.7.5;")
Check(E:GetNewerVersionSeen() == nil, "0.7.5 under conUIVer: no notice (the same)")
Check(#printed == 0, ("no chat line so far (got %d: %s)"):format(#printed, tostring(printed[1])))

Hear("conUIVer", "1;0.7.6;")
Check(E:GetNewerVersionSeen() == "0.7.6", ("0.7.6 under conUIVer: a notice (got %s)"):format(tostring(E:GetNewerVersionSeen())))
Check(#printed == 1, ("one chat line (got %d)"):format(#printed))
local line = printed[1] or ""
Check(line:find("conUI", 1, true) and line:find("0.7.6", 1, true) and line:find("0.7.5", 1, true) and not line:find("EldoUI", 1, true),
	("the line names conUI, 0.7.6 and 0.7.5 (got %s)"):format(line))
Hear("EldoUIVer", "1;0.7.4005;", "Eldoplayer-Realm")
Check(E:GetNewerVersionSeen() == "0.7.6", "EldoUIVer after a notice: still 0.7.6")

---------------------------------------------------------------------------
-- The plugin version check against the EldoUI base
---------------------------------------------------------------------------
Check(E:IsVersionAtLeast("0.7.4000") == true, "IsVersionAtLeast(\"0.7.4000\") on EldoUI 0.7.4003: true")
Check(E:IsVersionAtLeast("0.7.4003") == true, "IsVersionAtLeast(\"0.7.4003\"): true")
Check(E:IsVersionAtLeast("0.7.2001") == true, "IsVersionAtLeast(\"0.7.2001\") (the Group Board's X-Min-EldoUI): true")
Check(E:IsVersionAtLeast("0.7.4004") == false, "IsVersionAtLeast(\"0.7.4004\"): false")
Check(E:IsVersionAtLeast("0.7.5000") == false, "IsVersionAtLeast(\"0.7.5000\"): false")

printed = {}
local fits = E:RegisterPlugin("TestPluginOld", { version = "1.0", minEldoUI = "0.7.2001" })
Check(fits.tooOld == false, "a plugin that needs EldoUI 0.7.2001 fits")
local needs = E:RegisterPlugin("TestPluginNew", { version = "1.0", minEldoUI = "0.7.4004" })
Check(needs.tooOld == true, "a plugin that needs EldoUI 0.7.4004 is too new")
line = printed[1] or ""
Check(#printed == 1 and line:find("needs EldoUI 0.7.4004 or newer", 1, true)
	and line:find("this conUI is built on EldoUI 0.7.4003", 1, true) and not line:find("conUI 0.7.4004", 1, true),
	("its chat line names the EldoUI versions as EldoUI's (got %s)"):format(line))
-- The Plugins page shows its rows through L again (Core/Config.lua): the
-- EldoUI versions keep their name there too.
local L = E.L
local fact = L["Needs %s or newer."]:format("EldoUI 0.7.4004")
Check(E:Translate(fact) == "Needs EldoUI 0.7.4004 or newer.", ("the page row, shown: %s"):format(tostring(E:Translate(fact))))
local warning = L["This EldoUI is built on %s, older than the plugin needs."]:format("EldoUI 0.7.4003")
Check(E:Translate(warning) == "This conUI is built on EldoUI 0.7.4003, older than the plugin needs.",
	("the page warning, shown: %s"):format(tostring(E:Translate(warning))))

---------------------------------------------------------------------------
-- conUI's version where players and reports read it
---------------------------------------------------------------------------
Check(E:VersionLabel() == "conUI 0.7.5 (EldoUI 0.7.4003)", ("E:VersionLabel() (got %s)"):format(tostring(E:VersionLabel())))
local diag = table.concat(E:GetDiagnosticsLines(), "\n")
Check(diag:find("conUI: 0.7.5 (EldoUI 0.7.4003), profile", 1, true) ~= nil, "diagnostics: conUI's version and the EldoUI base")
Check(diag:find("Newer conUI seen: 0.7.6", 1, true) ~= nil, "diagnostics: the newer conUI seen")
Check(not diag:find("EldoUI: v", 1, true), "diagnostics: no \"EldoUI: v0.7.5\"")
local report = E.errors:FormatIssue({ kind = "Lua error", addon = "EldoUI", count = 1, message = "x", version = "0.7.5" })
Check(report:find("| conUI | 0.7.5 |", 1, true) and report:find("| Built on | EldoUI 0.7.4003 |", 1, true),
	("bug report: conUI 0.7.5, built on EldoUI 0.7.4003 (got %s)"):format(report:match("| [^\n]*0%.7[^\n]*") or "?"))

---------------------------------------------------------------------------
-- Ready Check Report: only conUI versions from 0.7.5 on are compared
---------------------------------------------------------------------------
local RR = E.ReadyReport
Check(RR.SharedVersion() == "conUI-0.7.5", ("the version shared from the Ready Check Report (got %s)"):format(tostring(RR.SharedVersion())))
local VersionText = RR.VersionText
local function Plain(text) return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local warn = E:StatusText("warn", "x")
local function IsWarn(text, version) return text == E:StatusText("warn", version) end
Check(warn ~= "x", "the warn color is a color")
Check(VersionText({ version = "conUI-0.7.5" }) == "0.7.5", "conUI 0.7.5 next to 0.7.5: plain")
Check(VersionText({ version = "conUI-0.7.6" }) == "0.7.6", "conUI 0.7.6: plain")
Check(IsWarn(VersionText({ version = "conUI-0.7.4" }), "0.7.4"), "conUI 0.7.4: orange (older)")
Check(IsWarn(VersionText({ version = "0.7.4003-p1" }), "0.7.4003-p1"), "conUI 0.7.4003-p1: orange (older)")
local eldo = VersionText({ version = "0.7.4004" })
Check(Plain(eldo) == "0.7.4004" and eldo ~= "0.7.4004" and not IsWarn(eldo, "0.7.4004"), ("EldoUI 0.7.4004: grey, not compared (got %s)"):format(eldo))

-- A .toc without X-EldoUI-Base (conUI 0.7.4003-p1): Core/Init.lua sets the
-- base to the version itself.
E.version, E.eldouiBase = "0.7.4003-p1", "0.7.4003-p1"
Check(E:IsVersionAtLeast("0.7.4000") == true and E:IsVersionAtLeast("0.7.4004") == false,
	"without a base: the version itself (0.7.4003-p1)")
Check(E:VersionLabel() == "conUI 0.7.4003-p1", ("without a base: E:VersionLabel() (got %s)"):format(tostring(E:VersionLabel())))

local errors = {}
for _, entry in ipairs(World.errors) do errors[#errors + 1] = ("[%s] %s"):format(entry.phase, entry.message:match("^[^\n]*")) end
Check(#errors == 0, "no errors (" .. #errors .. ")")
for index = 1, math.min(#errors, 20) do print("  " .. errors[index]) end

print(("%d checks passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
